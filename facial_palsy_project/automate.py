#!/usr/bin/env python3
"""End-to-end automation for the domain-robust facial-palsy screening model.

    prepare faces -> manifest -> train -> evaluate -> export ONNX + TorchScript
    -> deploy to backend + mobile -> backend serving smoke test

Run with the project venv:  .venv/bin/python automate.py
"""
import argparse
import json
import os
import random
import shutil
import subprocess
import sys
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parent
REPO_ROOT = PROJECT_DIR.parent
SCRIPTS = PROJECT_DIR / "scripts"
OUTPUTS = PROJECT_DIR / "outputs"
FACES_INDEX = PROJECT_DIR / "data" / "faces" / "faces_index.csv"
FFHQ_DIR = PROJECT_DIR / "data" / "ffhq_normal"

ONNX_OUT = OUTPUTS / "screening_efficientnet_b0.onnx"
PTL_OUT = OUTPUTS / "screening_efficientnet_b0.ptl"
BACKEND_MODEL_DIRS = [
    REPO_ROOT / "backend" / "ml" / "models",
    REPO_ROOT / "backend" / "dist" / "ml" / "models",
]
MOBILE_ASSET = REPO_ROOT / "mobile" / "android" / "app" / "src" / "main" / "assets" / "screening_efficientnet_b0.ptl"
SMOKE_DIR = REPO_ROOT / "backend" / "scripts" / "_smoke"

PY = sys.executable


def banner(text):
    print("\n" + "=" * 72 + f"\n>> {text}\n" + "=" * 72, flush=True)


def run_py(script, *args):
    cmd = [PY, str(SCRIPTS / script), *map(str, args)]
    print("$", " ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=str(PROJECT_DIR), check=True)


def step_prepare(force):
    banner("1/8  Prepare faces (detect + crop + harvest backgrounds)")
    n_crops = len(list((PROJECT_DIR / "data" / "faces").rglob("*.jpg"))) if FACES_INDEX.exists() else 0
    if FACES_INDEX.exists() and n_crops > 15000 and not force:
        print(f"[skip] face crops already present ({n_crops} jpg, index exists)")
        return
    run_py("prepare_faces.py", *(["--overwrite"] if force else []))


def step_ffhq():
    banner("0/8  Ensure FFHQ normal images")
    n = len(list(FFHQ_DIR.glob("ffhq_*.png")))
    if n >= 2000:
        print(f"[skip] FFHQ present ({n} images)")
        return
    run_py("download_ffhq.py", "--output", str(FFHQ_DIR), "--count", "2000")


def step_manifest():
    banner("2/8  Build patient-level manifest")
    run_py("build_manifest_robust.py")


def step_train(args):
    banner(f"3/8  Train EfficientNet-B0 (domain-robust, {args.epochs} epochs)")
    run_py("train_robust.py", "--epochs", args.epochs, "--batch-size", args.batch_size,
           "--num-workers", args.num_workers, "--weight-decay", args.weight_decay,
           "--label-smoothing", args.label_smoothing, "--select", args.select)


def step_evaluate(num_workers):
    banner("4/8  Evaluate (scene / face-only / serving-parity)")
    run_py("evaluate_robust.py", "--num-workers", num_workers)


def step_export():
    banner("5/8  Export ONNX (single file) + TorchScript Lite")
    run_py("export_onnx.py")  # primary (backend) — must succeed
    try:
        run_py("export_torchscript_lite.py", "--weights", str(OUTPUTS / "best_model_binary.pth"), "--output", str(PTL_OUT))
    except subprocess.CalledProcessError as exc:
        print(f"[warn] TorchScript Lite (.ptl mobile) export failed ({exc}); "
              f"backend ONNX path is unaffected. Mobile asset will keep its previous .ptl.")


def step_deploy():
    banner("6/8  Deploy ONNX -> backend, PTL -> mobile")
    if not ONNX_OUT.exists():
        raise SystemExit(f"[error] missing {ONNX_OUT}")
    for d in BACKEND_MODEL_DIRS:
        d.mkdir(parents=True, exist_ok=True)
        dst = d / ONNX_OUT.name
        sidecar = dst.with_suffix(dst.suffix + ".data")
        if sidecar.exists():
            sidecar.unlink()
            print(f"[clean] removed stale sidecar {sidecar}")
        shutil.copy2(ONNX_OUT, dst)
        print(f"[deploy] {dst} ({dst.stat().st_size/1e6:.1f} MB)")
    if PTL_OUT.exists():
        MOBILE_ASSET.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(PTL_OUT, MOBILE_ASSET)
        print(f"[deploy] {MOBILE_ASSET} ({MOBILE_ASSET.stat().st_size/1e6:.1f} MB)")


def step_build_smoke(n_per_class):
    banner("7/8  Build serving smoke samples (held-out test split)")
    import pandas as pd
    from PIL import Image

    df = pd.read_csv(OUTPUTS / "manifest_robust.csv")
    test = df[df["split"] == "test"]
    rng = random.Random(42)
    if SMOKE_DIR.exists():
        shutil.rmtree(SMOKE_DIR)
    SMOKE_DIR.mkdir(parents=True, exist_ok=True)

    samples = []
    normals = test[test["label"] == "Normal"]["src_path"].tolist()
    rng.shuffle(normals)
    for i, src in enumerate(normals[:n_per_class]):
        dst = SMOKE_DIR / f"normal_{i:03d}.png"
        try:
            Image.open(src).convert("RGB").save(dst)
            samples.append({"path": str(dst), "label": "normal"})
        except Exception:
            pass

    patients = test[test["label"] == "Patient"]["src_path"].tolist()
    rng.shuffle(patients)
    for i, src in enumerate(patients[:n_per_class]):
        dst = SMOKE_DIR / f"patient_{i:03d}.jpg"  # bmp -> jpg full frame (serving sees jpeg)
        try:
            Image.open(src).convert("RGB").save(dst, "JPEG", quality=92)
            samples.append({"path": str(dst), "label": "patient"})
        except Exception:
            pass

    (SMOKE_DIR / "manifest.json").write_text(json.dumps(samples, indent=2))
    print(f"[ok] smoke samples: {sum(s['label']=='normal' for s in samples)} normal, "
          f"{sum(s['label']=='patient' for s in samples)} patient -> {SMOKE_DIR}")


def step_smoke():
    banner("8/8  Backend serving smoke test (false-positive verification)")
    cmd = ["node", "scripts/screening_smoke_test.js",
           str(SMOKE_DIR / "manifest.json"),
           str(BACKEND_MODEL_DIRS[0] / ONNX_OUT.name)]
    print("$", " ".join(cmd), flush=True)
    result = subprocess.run(cmd, cwd=str(REPO_ROOT / "backend"))
    return result.returncode == 0


def main():
    parser = argparse.ArgumentParser(description="Automate domain-robust screening retrain + deploy")
    parser.add_argument("--epochs", type=int, default=10)
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--num-workers", type=int, default=8)
    parser.add_argument("--force-prep", action="store_true")
    parser.add_argument("--skip-train", action="store_true", help="redeploy from existing weights")
    parser.add_argument("--smoke-n", type=int, default=60)
    parser.add_argument("--weight-decay", type=float, default=1e-4)
    parser.add_argument("--label-smoothing", type=float, default=0.05)
    parser.add_argument("--select", choices=["loss", "auc"], default="loss")
    args = parser.parse_args()

    step_ffhq()
    step_prepare(args.force_prep)
    step_manifest()
    if not args.skip_train:
        step_train(args)
    step_evaluate(args.num_workers)
    step_export()
    step_deploy()
    step_build_smoke(args.smoke_n)
    ok = step_smoke()

    banner("DONE")
    print(f"ONNX  -> {BACKEND_MODEL_DIRS[0] / ONNX_OUT.name}")
    print(f"PTL   -> {MOBILE_ASSET}")
    print(f"Report-> {OUTPUTS / 'classification_report.txt'}")
    if not ok:
        print("\n[WARNING] serving smoke test did NOT meet the specificity target. See output above.")
        sys.exit(1)
    print("\n[SUCCESS] Domain-robust screening model trained, deployed, and verified.")


if __name__ == "__main__":
    main()
