#!/usr/bin/env python3
import argparse
import json
import time
from pathlib import Path

import numpy as np
import pandas as pd
import torch
import torch.nn as nn
import torch.optim as optim
from PIL import Image
from sklearn.metrics import accuracy_score, roc_auc_score
from torch.utils.data import DataLoader, Dataset
from torchvision import models, transforms
from tqdm import tqdm


IMAGE_SIZE = 224
NUM_CLASSES = 2
LEARNING_RATE = 1e-4
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]


class FacialDataset(Dataset):
    def __init__(self, df: pd.DataFrame, transform=None):
        self.df = df.reset_index(drop=True)
        self.transform = transform

    def __len__(self):
        return len(self.df)

    def __getitem__(self, index):
        row = self.df.iloc[index]
        with Image.open(row["filepath"]) as image:
            image = image.convert("RGB")
        if self.transform:
            image = self.transform(image)
        return image, int(row["label_id"])


def build_transforms():
    train_transform = transforms.Compose([
        transforms.Resize((IMAGE_SIZE, IMAGE_SIZE)),
        transforms.ColorJitter(brightness=0.15, contrast=0.15, saturation=0.10),
        transforms.RandomRotation(degrees=5),
        transforms.ToTensor(),
        transforms.Normalize(mean=IMAGENET_MEAN, std=IMAGENET_STD),
    ])
    eval_transform = transforms.Compose([
        transforms.Resize((IMAGE_SIZE, IMAGE_SIZE)),
        transforms.ToTensor(),
        transforms.Normalize(mean=IMAGENET_MEAN, std=IMAGENET_STD),
    ])
    return train_transform, eval_transform


def create_model(num_classes=NUM_CLASSES):
    weights = models.EfficientNet_B0_Weights.IMAGENET1K_V1
    model = models.efficientnet_b0(weights=weights)
    num_features = model.classifier[1].in_features
    model.classifier[1] = nn.Linear(num_features, num_classes)
    return model


def create_loaders(df: pd.DataFrame, batch_size: int, num_workers: int):
    train_transform, eval_transform = build_transforms()
    train_df = df[df["split"] == "train"].copy()
    val_df = df[df["split"] == "val"].copy()
    test_df = df[df["split"] == "test"].copy()

    train_loader = DataLoader(
        FacialDataset(train_df, transform=train_transform),
        batch_size=batch_size,
        shuffle=True,
        num_workers=num_workers,
        pin_memory=torch.cuda.is_available(),
    )
    val_loader = DataLoader(
        FacialDataset(val_df, transform=eval_transform),
        batch_size=batch_size,
        shuffle=False,
        num_workers=num_workers,
        pin_memory=torch.cuda.is_available(),
    )
    test_loader = DataLoader(
        FacialDataset(test_df, transform=eval_transform),
        batch_size=batch_size,
        shuffle=False,
        num_workers=num_workers,
        pin_memory=torch.cuda.is_available(),
    )
    return train_loader, val_loader, test_loader, train_df, val_df, test_df


def class_weights(train_df: pd.DataFrame, device):
    counts = train_df["label_id"].value_counts().to_dict()
    if 0 not in counts or 1 not in counts:
        raise SystemExit(f"[error] train split missing a class: {counts}")
    total = counts[0] + counts[1]
    weights = [total / (NUM_CLASSES * counts[label]) for label in (0, 1)]
    print(f"class counts train={counts}, weights={weights}")
    return torch.tensor(weights, dtype=torch.float32, device=device)


def train_one_epoch(model, loader, criterion, optimizer, device, scaler):
    model.train()
    total_loss = 0.0
    all_preds = []
    all_labels = []
    progress = tqdm(loader, desc="train", leave=False)
    for images, labels in progress:
        images = images.to(device, non_blocking=True)
        labels = labels.to(device, non_blocking=True)
        optimizer.zero_grad(set_to_none=True)

        if scaler is not None:
            with torch.amp.autocast("cuda"):
                outputs = model(images)
                loss = criterion(outputs, labels)
            scaler.scale(loss).backward()
            scaler.step(optimizer)
            scaler.update()
        else:
            outputs = model(images)
            loss = criterion(outputs, labels)
            loss.backward()
            optimizer.step()

        total_loss += loss.item() * images.size(0)
        preds = outputs.argmax(dim=1)
        all_preds.extend(preds.detach().cpu().numpy().tolist())
        all_labels.extend(labels.detach().cpu().numpy().tolist())
        progress.set_postfix(loss=f"{loss.item():.4f}")

    return total_loss / len(loader.dataset), accuracy_score(all_labels, all_preds)


@torch.no_grad()
def evaluate(model, loader, criterion, device, desc="eval"):
    model.eval()
    total_loss = 0.0
    all_preds = []
    all_labels = []
    all_probs = []
    for images, labels in tqdm(loader, desc=desc, leave=False):
        images = images.to(device, non_blocking=True)
        labels = labels.to(device, non_blocking=True)
        outputs = model(images)
        loss = criterion(outputs, labels)
        probs = torch.softmax(outputs, dim=1)[:, 1]
        preds = outputs.argmax(dim=1)

        total_loss += loss.item() * images.size(0)
        all_preds.extend(preds.cpu().numpy().tolist())
        all_labels.extend(labels.cpu().numpy().tolist())
        all_probs.extend(probs.cpu().numpy().tolist())

    acc = accuracy_score(all_labels, all_preds)
    try:
        auc = roc_auc_score(all_labels, all_probs)
    except ValueError:
        auc = float("nan")
    return total_loss / len(loader.dataset), acc, auc


def run_training(args, batch_size: int):
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    df = pd.read_csv(args.manifest)
    train_loader, val_loader, test_loader, train_df, val_df, test_df = create_loaders(
        df,
        batch_size=batch_size,
        num_workers=args.num_workers,
    )

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    if device.type != "cuda" and not args.cpu:
        raise SystemExit("CUDA is unavailable. Training will be slow. Re-run with --cpu to allow CPU training.")
    print(f"device={device}, batch_size={batch_size}, train={len(train_df)}, val={len(val_df)}, test={len(test_df)}")

    model = create_model(NUM_CLASSES).to(device)
    criterion = nn.CrossEntropyLoss(weight=class_weights(train_df, device))
    optimizer = optim.Adam(model.parameters(), lr=LEARNING_RATE)
    scheduler = optim.lr_scheduler.ReduceLROnPlateau(
        optimizer,
        mode="min",
        factor=0.5,
        patience=2,
    )
    scaler = torch.amp.GradScaler("cuda") if device.type == "cuda" else None

    best_auc = -np.inf
    history = []
    best_model_path = output_dir / "best_model_binary.pth"

    for epoch in range(args.epochs):
        started = time.time()
        train_loss, train_acc = train_one_epoch(model, train_loader, criterion, optimizer, device, scaler)
        val_loss, val_acc, val_auc = evaluate(model, val_loader, criterion, device, desc="val")
        scheduler.step(val_loss)
        elapsed = time.time() - started

        row = {
            "epoch": epoch + 1,
            "train_loss": train_loss,
            "train_acc": train_acc,
            "val_loss": val_loss,
            "val_acc": val_acc,
            "val_auc": val_auc,
            "lr": optimizer.param_groups[0]["lr"],
            "seconds": elapsed,
            "batch_size": batch_size,
        }
        history.append(row)
        pd.DataFrame(history).to_csv(output_dir / "training_history.csv", index=False)

        if not np.isnan(val_auc) and val_auc > best_auc:
            best_auc = val_auc
            torch.save(model.state_dict(), best_model_path)

        print(
            f"Epoch {epoch + 1:02d}/{args.epochs} "
            f"train_loss={train_loss:.4f} train_acc={train_acc:.3f} "
            f"val_loss={val_loss:.4f} val_acc={val_acc:.3f} val_auc={val_auc:.3f} "
            f"lr={optimizer.param_groups[0]['lr']:.2e} time={elapsed:.1f}s"
        )

    if not best_model_path.exists():
        torch.save(model.state_dict(), best_model_path)

    with (output_dir / "training_metadata.json").open("w", encoding="utf-8") as fp:
        json.dump(
            {
                "model": "efficientnet_b0",
                "image_size": IMAGE_SIZE,
                "classes": ["Normal", "Patient"],
                "best_val_auc": best_auc,
                "batch_size": batch_size,
                "epochs": args.epochs,
                "manifest": str(Path(args.manifest).resolve()),
            },
            fp,
            ensure_ascii=False,
            indent=2,
        )
    print(f"[ok] best model saved: {best_model_path} (best_val_auc={best_auc:.4f})")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Train EfficientNet-B0 binary facial palsy classifier")
    parser.add_argument("--manifest", default="outputs/manifest_binary.csv")
    parser.add_argument("--output-dir", default="outputs")
    parser.add_argument("--epochs", type=int, default=10)
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--num-workers", type=int, default=2)
    parser.add_argument("--cpu", action="store_true")
    args = parser.parse_args()

    batch_sizes = [args.batch_size]
    for fallback in (32, 16):
        if fallback < args.batch_size:
            batch_sizes.append(fallback)

    last_error = None
    for batch_size in batch_sizes:
        try:
            return run_training(args, batch_size)
        except RuntimeError as exc:
            last_error = exc
            if "out of memory" not in str(exc).lower():
                raise
            print(f"[warn] CUDA OOM at batch_size={batch_size}; retrying smaller batch")
            if torch.cuda.is_available():
                torch.cuda.empty_cache()

    raise last_error


if __name__ == "__main__":
    raise SystemExit(main())
