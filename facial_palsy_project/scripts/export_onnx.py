#!/usr/bin/env python3
"""Export best_model_binary.pth to a SINGLE-FILE ONNX for the backend.

The previously deployed model split its weights into a sidecar
``screening_efficientnet_b0.onnx.data`` (16 MB); if that sidecar is not copied
alongside the graph the model loads with no weights. This export always
consolidates everything into one file so deployment can never lose the weights.

torch 2.11 defaults to the dynamo exporter (opset >= 18, may externalise
weights), so we prefer the classic exporter and fall back to dynamo, then
force-embed the weights regardless of which path ran.

Contract (matches backend/src/infrastructure/ml/onnxScreeningModel.js):
  input  'input'  float32 [N,3,224,224] ImageNet-normalised RGB, NCHW
  output 'logits' float32 [N,2]  (class 0 = Normal, class 1 = Patient)
"""
import argparse
from pathlib import Path

import numpy as np
import onnx
import torch
import torch.nn as nn
from torchvision import models

PROJECT_DIR = Path(__file__).resolve().parent.parent


def build_model():
    model = models.efficientnet_b0(weights=None)
    model.classifier[1] = nn.Linear(model.classifier[1].in_features, 2)
    return model


def export_graph(model, dummy, output, opset):
    common = dict(
        input_names=["input"], output_names=["logits"],
        dynamic_axes={"input": {0: "batch"}, "logits": {0: "batch"}},
        do_constant_folding=True,
    )
    try:
        torch.onnx.export(model, dummy, str(output), opset_version=opset,
                          export_params=True, dynamo=False, **common)
        return "classic"
    except Exception as exc:  # noqa: BLE001 - fall back to dynamo exporter
        print(f"[warn] classic exporter failed ({type(exc).__name__}: {str(exc)[:120]}); trying dynamo")
        for sc in (output, output.with_suffix(output.suffix + ".data")):
            if sc.exists():
                sc.unlink()
        torch.onnx.export(model, dummy, str(output), opset_version=max(opset, 18), **common)
        return "dynamo"


def main():
    parser = argparse.ArgumentParser(description="Export screening model to single-file ONNX")
    parser.add_argument("--weights", default=str(PROJECT_DIR / "outputs" / "best_model_binary.pth"))
    parser.add_argument("--output", default=str(PROJECT_DIR / "outputs" / "screening_efficientnet_b0.onnx"))
    parser.add_argument("--opset", type=int, default=17)
    args = parser.parse_args()

    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    sidecar = output.with_suffix(output.suffix + ".data")
    for stale in (output, sidecar):
        if stale.exists():
            stale.unlink()

    model = build_model()
    state = torch.load(args.weights, map_location="cpu")
    if isinstance(state, dict) and "state_dict" in state:
        state = state["state_dict"]
    model.load_state_dict(state, strict=True)
    model.eval()

    dummy = torch.randn(1, 3, 224, 224)
    with torch.no_grad():
        ref = model(dummy).numpy()

    path = export_graph(model, dummy, output, args.opset)

    # consolidate into a single self-contained file (embed any external weights)
    m = onnx.load(str(output))  # loads sidecar weights into the proto if present
    if sidecar.exists() or any(i.data_location == onnx.TensorProto.EXTERNAL for i in m.graph.initializer):
        onnx.save_model(m, str(output), save_as_external_data=False)
        if sidecar.exists():
            sidecar.unlink()
        m = onnx.load(str(output))
    onnx.checker.check_model(m)
    if sidecar.exists() or any(i.data_location == onnx.TensorProto.EXTERNAL for i in m.graph.initializer):
        raise SystemExit("[error] ONNX still has external weights after consolidation")

    # numeric parity vs onnxruntime (the runtime the backend uses)
    try:
        import onnxruntime as ort
        sess = ort.InferenceSession(str(output), providers=["CPUExecutionProvider"])
        ort_out = sess.run(["logits"], {"input": dummy.numpy().astype(np.float32)})[0]
        diff = float(np.abs(ort_out - ref).max())
        print(f"     torch/onnxruntime max abs diff: {diff:.2e}")
        if diff > 1e-3:
            raise SystemExit(f"[error] ONNX numeric parity failed (max abs diff {diff:.2e})")
    except ImportError:
        print("     (onnxruntime not installed; numeric parity skipped — backend smoke validates)")

    size_mb = output.stat().st_size / (1024 * 1024)
    print(f"[ok] ONNX saved: {output} ({size_mb:.1f} MB, single file, {path} exporter)")
    print("     input 'input' [N,3,224,224] -> output 'logits' [N,2] (0=Normal,1=Patient)")


if __name__ == "__main__":
    main()
