#!/usr/bin/env python3
import argparse
from pathlib import Path

import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns
import torch
import torch.nn as nn
from PIL import Image
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    log_loss,
    roc_auc_score,
)
from torch.utils.data import DataLoader, Dataset
from torchvision import models, transforms
from tqdm import tqdm


IMAGE_SIZE = 224
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]


class FacialDataset(Dataset):
    def __init__(self, df: pd.DataFrame, transform):
        self.df = df.reset_index(drop=True)
        self.transform = transform

    def __len__(self):
        return len(self.df)

    def __getitem__(self, index):
        row = self.df.iloc[index]
        with Image.open(row["filepath"]) as image:
            image = image.convert("RGB")
        return self.transform(image), int(row["label_id"])


def create_model():
    model = models.efficientnet_b0(weights=None)
    num_features = model.classifier[1].in_features
    model.classifier[1] = nn.Linear(num_features, 2)
    return model


@torch.no_grad()
def predict(model, loader, device):
    model.eval()
    preds = []
    labels = []
    probs = []
    for images, batch_labels in tqdm(loader, desc="test"):
        images = images.to(device, non_blocking=True)
        outputs = model(images)
        batch_probs = torch.softmax(outputs, dim=1)[:, 1]
        batch_preds = outputs.argmax(dim=1)
        preds.extend(batch_preds.cpu().numpy().tolist())
        labels.extend(batch_labels.numpy().tolist())
        probs.extend(batch_probs.cpu().numpy().tolist())
    return labels, preds, probs


def plot_training_curve(history_path: Path, output_path: Path):
    if not history_path.exists():
        return
    history = pd.read_csv(history_path)
    fig, ax = plt.subplots(figsize=(8, 5))
    ax.plot(history["epoch"], history["train_acc"], marker="o", label="Train acc")
    ax.plot(history["epoch"], history["val_acc"], marker="s", label="Val acc")
    ax.plot(history["epoch"], history["val_auc"], marker="^", linestyle="--", label="Val AUC")
    ax.set_xlabel("Epoch")
    ax.set_ylabel("Score")
    ax.set_title("Training Curve")
    ax.grid(True, alpha=0.3)
    ax.legend()
    fig.tight_layout()
    fig.savefig(output_path, dpi=140)
    plt.close(fig)


def main() -> int:
    parser = argparse.ArgumentParser(description="Evaluate binary screening classifier")
    parser.add_argument("--manifest", default="outputs/manifest_binary.csv")
    parser.add_argument("--weights", default="outputs/best_model_binary.pth")
    parser.add_argument("--output-dir", default="outputs")
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--num-workers", type=int, default=2)
    parser.add_argument("--cpu", action="store_true")
    args = parser.parse_args()

    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    df = pd.read_csv(args.manifest)
    test_df = df[df["split"] == "test"].copy().reset_index(drop=True)
    if test_df.empty:
        raise SystemExit("[error] empty test split")

    transform = transforms.Compose([
        transforms.Resize((IMAGE_SIZE, IMAGE_SIZE)),
        transforms.ToTensor(),
        transforms.Normalize(mean=IMAGENET_MEAN, std=IMAGENET_STD),
    ])
    loader = DataLoader(
        FacialDataset(test_df, transform),
        batch_size=args.batch_size,
        shuffle=False,
        num_workers=args.num_workers,
        pin_memory=torch.cuda.is_available(),
    )

    device = torch.device("cuda" if torch.cuda.is_available() and not args.cpu else "cpu")
    model = create_model().to(device)
    state_dict = torch.load(args.weights, map_location=device)
    model.load_state_dict(state_dict)

    labels, preds, probs = predict(model, loader, device)
    acc = accuracy_score(labels, preds)
    auc = roc_auc_score(labels, probs)
    loss = log_loss(labels, [[1 - p, p] for p in probs], labels=[0, 1])
    report = classification_report(labels, preds, target_names=["Normal", "Patient"], digits=3)
    cm = confusion_matrix(labels, preds)

    print(f"Test Accuracy: {acc:.4f}")
    print(f"Test AUC:      {auc:.4f}")
    print(f"Test Loss:     {loss:.4f}")
    print(report)

    test_df["pred"] = preds
    test_df["prob_patient"] = probs
    test_df["correct"] = test_df["pred"] == test_df["label_id"]
    test_df.to_csv(output_dir / "test_predictions.csv", index=False)

    patient_df = test_df[test_df["label"] == "Patient"]
    for patient_id in sorted(patient_df["patient_id"].unique()):
        patient_rows = patient_df[patient_df["patient_id"] == patient_id]
        print(
            f"patient {int(patient_id):3d}: n={len(patient_rows):4d}, "
            f"acc={patient_rows['correct'].mean():.4f}, "
            f"mean_prob_patient={patient_rows['prob_patient'].mean():.4f}"
        )
    normal_df = test_df[test_df["label"] == "Normal"]
    print(f"normal: n={len(normal_df):4d}, acc={normal_df['correct'].mean():.4f}")

    fig, ax = plt.subplots(figsize=(6, 5))
    sns.heatmap(
        cm,
        annot=True,
        fmt="d",
        cmap="Blues",
        xticklabels=["Normal", "Patient"],
        yticklabels=["Normal", "Patient"],
        ax=ax,
    )
    ax.set_title("Test Confusion Matrix")
    ax.set_xlabel("Predicted")
    ax.set_ylabel("True")
    fig.tight_layout()
    fig.savefig(output_dir / "confusion_matrix.png", dpi=140)
    plt.close(fig)

    plot_training_curve(output_dir / "training_history.csv", output_dir / "training_curve.png")
    with (output_dir / "classification_report.txt").open("w", encoding="utf-8") as fp:
        fp.write(f"Test Accuracy: {acc:.4f}\n")
        fp.write(f"Test AUC:      {auc:.4f}\n")
        fp.write(f"Test Loss:     {loss:.4f}\n\n")
        fp.write(report)

    print(f"[ok] evaluation artifacts saved to {output_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
