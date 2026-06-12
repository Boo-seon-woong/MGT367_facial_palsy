#!/usr/bin/env python3
import argparse
import random
import re
from pathlib import Path

import pandas as pd


REGIONS = ("Eye", "Eyebrow", "Mouth")
IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".bmp"}
EXCLUDED_PATIENTS = {9, 14}
SEED = 42
PATIENT_RE = re.compile(r"(\d+)_(?:Mi|M\.S|M|S)_(?:eye|eyebrow|mouth)", re.IGNORECASE)


def extract_patient_number(filename: str):
    name = Path(filename).stem
    match = PATIENT_RE.search(name)
    if not match:
        return None
    digits = match.group(1)
    return int(digits) if len(digits) <= 2 else int(digits[-2:])


def is_augmented(filename: str) -> bool:
    lowered = filename.lower()
    return any(token in lowered for token in ("rotated", "translated", "noisy", "cropped"))


def iter_images(root: Path):
    return sorted(
        path for path in root.rglob("*")
        if path.is_file() and path.suffix.lower() in IMAGE_SUFFIXES
    )


def collect_patient_records(yfp_root: Path):
    records = []
    failed_names = []
    for region in REGIONS:
        region_root = yfp_root / region
        if not region_root.exists():
            raise SystemExit(f"[error] missing YFP 224 region: {region_root}")
        for image in iter_images(region_root):
            patient_id = extract_patient_number(image.name)
            if patient_id is None:
                failed_names.append(image.name)
                continue
            if patient_id in EXCLUDED_PATIENTS:
                continue
            records.append({
                "filepath": str(image.resolve()),
                "filename": image.name,
                "source": "YFP",
                "region": region,
                "patient_id": patient_id,
                "original_severity": image.parent.name,
                "label": "Patient",
                "label_id": 1,
                "is_augmented": is_augmented(image.name),
            })

    if not records:
        print("[error] patient extraction failed. Sample filenames:")
        for name in failed_names[:50]:
            print(f"  {name}")
        raise SystemExit("[error] zero Patient images")
    if failed_names:
        print(f"[warn] skipped {len(failed_names)} YFP files with unmatched names")
        for name in failed_names[:20]:
            print(f"  {name}")
    return records


def collect_normal_records(ffhq_root: Path):
    records = []
    for index, image in enumerate(iter_images(ffhq_root)):
        records.append({
            "filepath": str(image.resolve()),
            "filename": image.name,
            "source": "FFHQ",
            "region": "Full",
            "patient_id": -(index + 1),
            "original_severity": "Normal",
            "label": "Normal",
            "label_id": 0,
            "is_augmented": False,
        })
    if not records:
        raise SystemExit("[error] zero Normal images. Run scripts/download_ffhq.py first")
    return records


def make_split(df: pd.DataFrame, val_ratio=0.2, test_ratio=0.2, seed=SEED):
    rng = random.Random(seed)
    df = df.copy()

    patient_ids = sorted(df[df["label"] == "Patient"]["patient_id"].unique().tolist())
    rng.shuffle(patient_ids)
    n_total = len(patient_ids)
    n_test = max(1, int(n_total * test_ratio))
    n_val = max(1, int(n_total * val_ratio))

    test_pids = set(patient_ids[:n_test])
    val_pids = set(patient_ids[n_test:n_test + n_val])
    train_pids = set(patient_ids[n_test + n_val:])

    normal_idx = df[df["label"] == "Normal"].index.tolist()
    rng.shuffle(normal_idx)
    n_normal = len(normal_idx)
    n_test_normal = max(1, int(n_normal * test_ratio))
    n_val_normal = max(1, int(n_normal * val_ratio))
    test_normal = set(normal_idx[:n_test_normal])
    val_normal = set(normal_idx[n_test_normal:n_test_normal + n_val_normal])

    def assign(row):
        if row["label"] == "Patient":
            if row["patient_id"] in test_pids:
                return "test"
            if row["patient_id"] in val_pids:
                return "val"
            return "train"
        if row.name in test_normal:
            return "test"
        if row.name in val_normal:
            return "val"
        return "train"

    df["split"] = df.apply(assign, axis=1)

    print(f"train patient IDs: {sorted(train_pids)}")
    print(f"val patient IDs:   {sorted(val_pids)}")
    print(f"test patient IDs:  {sorted(test_pids)}")
    print("\ncounts by split/label:")
    print(df.groupby(["split", "label"]).size().unstack(fill_value=0))

    for split in ("train", "val", "test"):
        labels = set(df[df["split"] == split]["label"].tolist())
        if labels != {"Normal", "Patient"}:
            raise SystemExit(f"[error] split {split} does not contain both classes: {labels}")
    return df


def main() -> int:
    parser = argparse.ArgumentParser(description="Build binary training manifest")
    parser.add_argument("--yfp-root", default="data/yfp_224")
    parser.add_argument("--ffhq-root", default="data/ffhq_normal")
    parser.add_argument("--output", default="outputs/manifest_binary.csv")
    args = parser.parse_args()

    patient_records = collect_patient_records(Path(args.yfp_root))
    normal_records = collect_normal_records(Path(args.ffhq_root))
    df = pd.DataFrame(patient_records + normal_records)
    df = make_split(df)

    output_path = Path(args.output)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(output_path, index=False)
    print(f"[ok] manifest saved: {output_path} ({len(df)} rows)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
