#!/usr/bin/env python3
import argparse
from pathlib import Path

import torch
import torch.nn as nn
from torch.utils.mobile_optimizer import optimize_for_mobile
from torchvision import models


def build_model(num_classes: int):
    model = models.efficientnet_b0(weights=None)
    in_features = model.classifier[1].in_features
    model.classifier[1] = nn.Linear(in_features, num_classes)
    return model


def load_state_dict(weights_path: Path):
    checkpoint = torch.load(weights_path, map_location="cpu")
    if isinstance(checkpoint, dict) and "state_dict" in checkpoint:
        return checkpoint["state_dict"]
    return checkpoint


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Export EfficientNet-B0 screening model to TorchScript Lite",
    )
    parser.add_argument("--weights", default="outputs/best_model_binary.pth")
    parser.add_argument("--output", default="outputs/screening_efficientnet_b0.ptl")
    parser.add_argument("--num-classes", type=int, default=2)
    args = parser.parse_args()

    weights_path = Path(args.weights)
    output_path = Path(args.output)
    output_path.parent.mkdir(parents=True, exist_ok=True)

    model = build_model(args.num_classes)
    model.load_state_dict(load_state_dict(weights_path), strict=True)
    model.eval()

    dummy = torch.randn(1, 3, 224, 224)
    with torch.no_grad():
      traced = torch.jit.trace(model, dummy)
      optimized = optimize_for_mobile(traced)
      optimized._save_for_lite_interpreter(str(output_path))

    print(f"[ok] TorchScript Lite saved: {output_path}")
    print("input: float32 [1,3,224,224] NCHW, ImageNet normalized RGB")
    print("output: logits [1,2] -> softmax -> [P(Normal), P(Patient)]")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
