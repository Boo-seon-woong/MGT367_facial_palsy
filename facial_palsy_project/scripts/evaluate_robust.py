#!/usr/bin/env python3
"""Evaluate the domain-robust screening model.

Three views of the held-out test split:
  1. Scene      : composited scenes (in-distribution accuracy / AUC).
  2. Face-only  : face crop, no background -> confirms the model uses the FACE
                  (the old model collapsed here; that was the whole bug).
  3. Raw-squash : ORIGINAL image squashed to 224 -> mirrors backend/mobile
                  serving. Reports the real-world Normal false-positive rate and
                  Patient sensitivity that the user actually cares about.
"""
import argparse
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
import seaborn as sns  # noqa: E402
import torch  # noqa: E402
import torch.nn as nn  # noqa: E402
from sklearn.metrics import (  # noqa: E402
    accuracy_score, classification_report, confusion_matrix, log_loss, roc_auc_score,
)
from torch.utils.data import DataLoader  # noqa: E402
from torchvision import models  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
import robust_common as rc  # noqa: E402
from robust_dataset import FaceOnlyDataset, RawSquashDataset, SceneDataset  # noqa: E402

PROJECT_DIR = Path(__file__).resolve().parent.parent


def create_model():
    model = models.efficientnet_b0(weights=None)
    model.classifier[1] = nn.Linear(model.classifier[1].in_features, 2)
    return model


@torch.no_grad()
def run(model, loader, device):
    model.eval()
    labels, preds, probs = [], [], []
    for images, batch_labels in loader:
        images = images.to(device, non_blocking=True)
        out = model(images)
        probs.extend(torch.softmax(out, 1)[:, 1].cpu().tolist())
        preds.extend(out.argmax(1).cpu().tolist())
        labels.extend(batch_labels.tolist())
    return np.array(labels), np.array(preds), np.array(probs)


def main():
    parser = argparse.ArgumentParser(description="Evaluate domain-robust screening model")
    parser.add_argument("--manifest", default=str(PROJECT_DIR / "outputs" / "manifest_robust.csv"))
    parser.add_argument("--weights", default=str(PROJECT_DIR / "outputs" / "best_model_binary.pth"))
    parser.add_argument("--output-dir", default=str(PROJECT_DIR / "outputs"))
    parser.add_argument("--bg-dir", default=str(PROJECT_DIR / "data" / "faces" / "_bg"))
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--num-workers", type=int, default=4)
    parser.add_argument("--cpu", action="store_true")
    args = parser.parse_args()

    out_dir = Path(args.output_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    device = torch.device("cuda" if torch.cuda.is_available() and not args.cpu else "cpu")
    df = pd.read_csv(args.manifest)
    test_df = df[df["split"] == "test"].copy().reset_index(drop=True)
    if test_df.empty:
        raise SystemExit("[error] empty test split")
    bg_pool = rc.load_bg_pool(args.bg_dir)

    model = create_model().to(device)
    model.load_state_dict(torch.load(args.weights, map_location=device))

    def loader(ds):
        return DataLoader(ds, batch_size=args.batch_size, shuffle=False,
                          num_workers=args.num_workers, pin_memory=device.type == "cuda")

    # 1) Scene (in-distribution)
    labels, preds, probs = run(model, loader(SceneDataset(test_df, bg_pool, train=False)), device)
    acc = accuracy_score(labels, preds)
    auc = roc_auc_score(labels, probs)
    loss = log_loss(labels, np.c_[1 - probs, probs], labels=[0, 1])
    report = classification_report(labels, preds, target_names=["Normal", "Patient"], digits=3)
    cm = confusion_matrix(labels, preds)
    print(f"[Scene]  Accuracy={acc:.4f}  AUC={auc:.4f}  Loss={loss:.4f}")
    print(report)

    test_df["pred"] = preds
    test_df["prob_patient"] = probs
    test_df["correct"] = test_df["pred"] == test_df["label_id"]
    test_df.to_csv(out_dir / "test_predictions.csv", index=False)

    # 2) Face-only (background-robustness)
    f_labels, f_preds, _ = run(model, loader(FaceOnlyDataset(test_df)), device)
    fo = pd.DataFrame({"label": f_labels, "pred": f_preds,
                       "sev": test_df["original_severity"].str.lower().values})
    fo_norm = (fo[fo.label == 0]["pred"] == 0).mean()
    fo_pat = (fo[fo.label == 1]["pred"] == 1).mean()
    mild = fo[(fo.label == 1) & (fo.sev.str.contains("mild"))]
    fo_mild = (mild["pred"] == 1).mean() if len(mild) else float("nan")
    print(f"[Face-only] Normal acc={fo_norm:.3f}  Patient acc={fo_pat:.3f}  Mild-patient acc={fo_mild:.3f}")

    # 3) Raw-squash (serving parity) — the real-world metric
    r_labels, r_preds, r_probs = run(model, loader(RawSquashDataset(test_df)), device)
    spec = (r_preds[r_labels == 0] == 0).mean()      # Normal specificity
    sens = (r_preds[r_labels == 1] == 1).mean()      # Patient sensitivity
    fp_rate = 1.0 - spec
    print(f"[Raw-squash / SERVING] Normal specificity={spec:.3f}  "
          f"Normal FALSE-POSITIVE rate={fp_rate:.3f}  Patient sensitivity={sens:.3f}")

    # threshold sweep on the serving distribution (specificity vs sensitivity)
    norm_p = r_probs[r_labels == 0]
    pat_p = r_probs[r_labels == 1]
    print("[Serving threshold sweep]  thr  specificity  sensitivity  balanced")
    for thr in (0.5, 0.6, 0.7, 0.8, 0.9):
        sp = float((norm_p < thr).mean())
        se = float((pat_p >= thr).mean())
        print(f"                           {thr:.2f}    {sp:6.3f}      {se:6.3f}     {(sp+se)/2:.3f}")

    # confusion matrix + training curve
    fig, ax = plt.subplots(figsize=(6, 5))
    sns.heatmap(cm, annot=True, fmt="d", cmap="Blues",
                xticklabels=["Normal", "Patient"], yticklabels=["Normal", "Patient"], ax=ax)
    ax.set_title("Test Confusion Matrix (Scene)")
    ax.set_xlabel("Predicted")
    ax.set_ylabel("True")
    fig.tight_layout()
    fig.savefig(out_dir / "confusion_matrix.png", dpi=140)
    plt.close(fig)

    hist_path = out_dir / "training_history.csv"
    if hist_path.exists():
        h = pd.read_csv(hist_path)
        fig, ax = plt.subplots(figsize=(8, 5))
        ax.plot(h["epoch"], h["train_acc"], marker="o", label="Train acc")
        ax.plot(h["epoch"], h["val_acc"], marker="s", label="Val acc")
        ax.plot(h["epoch"], h["val_auc"], marker="^", linestyle="--", label="Val AUC")
        ax.set_xlabel("Epoch"); ax.set_ylabel("Score"); ax.set_title("Training Curve")
        ax.grid(True, alpha=0.3); ax.legend(); fig.tight_layout()
        fig.savefig(out_dir / "training_curve.png", dpi=140)
        plt.close(fig)

    with (out_dir / "classification_report.txt").open("w") as fp:
        fp.write(f"[Scene] Accuracy={acc:.4f} AUC={auc:.4f} Loss={loss:.4f}\n\n{report}\n")
        fp.write(f"[Face-only] Normal={fo_norm:.3f} Patient={fo_pat:.3f} Mild={fo_mild:.3f}\n")
        fp.write(f"[Serving] specificity={spec:.3f} FP_rate={fp_rate:.3f} sensitivity={sens:.3f}\n")

    print("\n===== SUMMARY =====")
    print(f"  Real-world Normal false-positive rate : {fp_rate*100:.1f}%  (was ~100% before)")
    print(f"  Real-world Patient sensitivity        : {sens*100:.1f}%")
    print(f"  Uses the FACE (mild-patient face-only) : {fo_mild*100:.1f}%  (old model collapsed here)")
    print(f"[ok] evaluation artifacts saved to {out_dir}")


if __name__ == "__main__":
    main()
