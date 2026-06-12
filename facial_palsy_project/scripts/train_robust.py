#!/usr/bin/env python3
"""Train the domain-robust EfficientNet-B0 facial-palsy screening classifier.

Model recipe follows model.skill.md (EfficientNet-B0, 224x224, Adam 1e-4,
CrossEntropy with class weights, ReduceLROnPlateau, no horizontal flip). The
DATA is the difference: faces are composited into randomised scenes so the
background/framing shortcut is removed and the model must learn facial cues.
"""
import argparse
import json
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd
import torch
import torch.nn as nn
import torch.optim as optim
from sklearn.metrics import accuracy_score, roc_auc_score
from torch.utils.data import DataLoader
from torchvision import models

sys.path.insert(0, str(Path(__file__).resolve().parent))
import robust_common as rc  # noqa: E402
from robust_dataset import SceneDataset  # noqa: E402

NUM_CLASSES = 2
LEARNING_RATE = 1e-4


def create_model():
    model = models.efficientnet_b0(weights=models.EfficientNet_B0_Weights.IMAGENET1K_V1)
    in_features = model.classifier[1].in_features
    model.classifier[1] = nn.Linear(in_features, NUM_CLASSES)
    return model


def class_weights(train_df, device):
    counts = train_df["label_id"].value_counts().to_dict()
    if 0 not in counts or 1 not in counts:
        raise SystemExit(f"[error] train split missing a class: {counts}")
    total = counts[0] + counts[1]
    weights = [total / (NUM_CLASSES * counts[label]) for label in (0, 1)]
    print(f"train class counts={counts} weights={weights}")
    return torch.tensor(weights, dtype=torch.float32, device=device)


def train_one_epoch(model, loader, criterion, optimizer, device, scaler):
    model.train()
    total_loss, all_preds, all_labels = 0.0, [], []
    for images, labels in loader:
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
        all_preds.extend(outputs.argmax(1).detach().cpu().tolist())
        all_labels.extend(labels.detach().cpu().tolist())
    return total_loss / len(loader.dataset), accuracy_score(all_labels, all_preds)


@torch.no_grad()
def evaluate(model, loader, criterion, device):
    model.eval()
    total_loss, all_preds, all_labels, all_probs = 0.0, [], [], []
    for images, labels in loader:
        images = images.to(device, non_blocking=True)
        labels = labels.to(device, non_blocking=True)
        outputs = model(images)
        loss = criterion(outputs, labels)
        total_loss += loss.item() * images.size(0)
        all_probs.extend(torch.softmax(outputs, 1)[:, 1].cpu().tolist())
        all_preds.extend(outputs.argmax(1).cpu().tolist())
        all_labels.extend(labels.cpu().tolist())
    acc = accuracy_score(all_labels, all_preds)
    try:
        auc = roc_auc_score(all_labels, all_probs)
    except ValueError:
        auc = float("nan")
    return total_loss / len(loader.dataset), acc, auc


def main():
    parser = argparse.ArgumentParser(description="Train domain-robust screening model")
    parser.add_argument("--manifest", default=str(Path(__file__).resolve().parent.parent / "outputs" / "manifest_robust.csv"))
    parser.add_argument("--output-dir", default=str(Path(__file__).resolve().parent.parent / "outputs"))
    parser.add_argument("--bg-dir", default=str(Path(__file__).resolve().parent.parent / "data" / "faces" / "_bg"))
    parser.add_argument("--epochs", type=int, default=10)
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--num-workers", type=int, default=4)
    parser.add_argument("--cpu", action="store_true")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--weight-decay", type=float, default=1e-4)
    parser.add_argument("--label-smoothing", type=float, default=0.05)
    parser.add_argument("--select", choices=["loss", "auc"], default="loss",
                        help="checkpoint selection metric (val_loss generalises better with few patients)")
    args = parser.parse_args()

    torch.manual_seed(args.seed)
    np.random.seed(args.seed)

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    if device.type != "cuda":
        print("CUDA is unavailable. Training will be slow. Check PyTorch CUDA installation.")
        if not args.cpu:
            raise SystemExit("Re-run with --cpu to allow CPU training.")
    if device.type == "cuda":
        torch.cuda.manual_seed_all(args.seed)
        print(f"device=cuda ({torch.cuda.get_device_name(0)})")

    bg_pool = rc.load_bg_pool(args.bg_dir)
    print(f"background pool: {len(bg_pool)} patches")

    df = pd.read_csv(args.manifest)
    train_df = df[df["split"] == "train"].copy()
    val_df = df[df["split"] == "val"].copy()
    print(f"train={len(train_df)} val={len(val_df)} test={(df['split']=='test').sum()}")

    train_loader = DataLoader(
        SceneDataset(train_df, bg_pool, train=True),
        batch_size=args.batch_size, shuffle=True,
        num_workers=args.num_workers, pin_memory=device.type == "cuda", drop_last=True,
    )
    val_loader = DataLoader(
        SceneDataset(val_df, bg_pool, train=False),
        batch_size=args.batch_size, shuffle=False,
        num_workers=args.num_workers, pin_memory=device.type == "cuda",
    )

    model = create_model().to(device)
    # label smoothing + weight decay regularise the tiny-patient-identity regime
    # (only ~16 patient identities -> the backbone otherwise memorises them in 1 epoch)
    criterion = nn.CrossEntropyLoss(weight=class_weights(train_df, device), label_smoothing=args.label_smoothing)
    optimizer = optim.Adam(model.parameters(), lr=LEARNING_RATE, weight_decay=args.weight_decay)
    scheduler = optim.lr_scheduler.ReduceLROnPlateau(optimizer, mode="min", factor=0.5, patience=2)
    scaler = torch.amp.GradScaler("cuda") if device.type == "cuda" else None

    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    best_model_path = output_dir / "best_model_binary.pth"
    best_metric = np.inf if args.select == "loss" else -np.inf
    best_val_auc, history = -np.inf, []

    for epoch in range(args.epochs):
        started = time.time()
        train_loss, train_acc = train_one_epoch(model, train_loader, criterion, optimizer, device, scaler)
        val_loss, val_acc, val_auc = evaluate(model, val_loader, criterion, device)
        scheduler.step(val_loss)
        elapsed = time.time() - started
        history.append({
            "epoch": epoch + 1, "train_loss": train_loss, "train_acc": train_acc,
            "val_loss": val_loss, "val_acc": val_acc, "val_auc": val_auc,
            "lr": optimizer.param_groups[0]["lr"], "seconds": elapsed,
        })
        pd.DataFrame(history).to_csv(output_dir / "training_history.csv", index=False)
        best_val_auc = max(best_val_auc, val_auc if not np.isnan(val_auc) else -np.inf)
        metric = val_loss if args.select == "loss" else (val_auc if not np.isnan(val_auc) else -np.inf)
        improved = metric < best_metric if args.select == "loss" else metric > best_metric
        if improved:
            best_metric = metric
            torch.save(model.state_dict(), best_model_path)
            print(f"  [checkpoint] saved (best {args.select}={metric:.4f})")
        print(f"Epoch {epoch+1:02d}/{args.epochs} train_loss={train_loss:.4f} acc={train_acc:.3f} "
              f"| val_loss={val_loss:.4f} acc={val_acc:.3f} auc={val_auc:.3f} "
              f"lr={optimizer.param_groups[0]['lr']:.1e} {elapsed:.0f}s")

    if not best_model_path.exists():
        torch.save(model.state_dict(), best_model_path)
    with (output_dir / "training_metadata.json").open("w") as fp:
        json.dump({
            "model": "efficientnet_b0", "image_size": rc.INPUT_SIZE,
            "classes": ["Normal", "Patient"], "best_val_auc": best_val_auc,
            "select": args.select, "best_val_metric": best_metric,
            "weight_decay": args.weight_decay, "label_smoothing": args.label_smoothing,
            "approach": "domain-robust scene compositing", "epochs": args.epochs,
            "batch_size": args.batch_size,
        }, fp, indent=2)
    print(f"[ok] best model saved: {best_model_path} "
          f"(select={args.select} best_metric={best_metric:.4f} best_val_auc={best_val_auc:.4f})")


if __name__ == "__main__":
    main()
