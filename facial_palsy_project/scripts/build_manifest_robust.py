#!/usr/bin/env python3
"""Build the training manifest from aligned face crops (patient-level split).

Reads ``data/faces/faces_index.csv`` (produced by prepare_faces.py) and writes
``outputs/manifest_robust.csv`` with both the crop path (for scene training) and
the original source path (for serving-parity evaluation).
"""
import argparse
import csv
import random
import re
from pathlib import Path

import pandas as pd

SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_DIR = SCRIPT_DIR.parent
INDEX_CSV = PROJECT_DIR / "data" / "faces" / "faces_index.csv"
OUTPUT_CSV = PROJECT_DIR / "outputs" / "manifest_robust.csv"

EXCLUDED_PATIENTS = {9, 14}
SEED = 42
PATIENT_RE = re.compile(r"(\d+)_(?:Mi|M\.S|M|S)_(?:eye|eyebrow|mouth)", re.IGNORECASE)


def extract_patient_number(filename: str):
    match = PATIENT_RE.search(Path(filename).stem)
    if not match:
        return None
    digits = match.group(1)
    return int(digits) if len(digits) <= 2 else int(digits[-2:])


def make_split(df, val_ratio=0.2, test_ratio=0.2, seed=SEED):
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
    n_test_n = max(1, int(n_normal * test_ratio))
    n_val_n = max(1, int(n_normal * val_ratio))
    test_normal = set(normal_idx[:n_test_n])
    val_normal = set(normal_idx[n_test_n:n_test_n + n_val_n])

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
    print("counts by split/label:")
    print(df.groupby(["split", "label"]).size().unstack(fill_value=0))
    for split in ("train", "val", "test"):
        labels = set(df[df["split"] == split]["label"].tolist())
        if labels != {"Normal", "Patient"}:
            raise SystemExit(f"[error] split {split} missing a class: {labels}")
    return df


def main():
    parser = argparse.ArgumentParser(description="Build robust manifest from face crops")
    parser.add_argument("--index", default=str(INDEX_CSV))
    parser.add_argument("--output", default=str(OUTPUT_CSV))
    args = parser.parse_args()

    records = []
    failed = []
    normal_counter = 0
    with open(args.index, newline="") as fp:
        for row in csv.DictReader(fp):
            label_id = int(row["label_id"])
            if label_id == 1:
                pid = extract_patient_number(Path(row["crop_path"]).name)
                if pid is None:
                    failed.append(Path(row["crop_path"]).name)
                    continue
                if pid in EXCLUDED_PATIENTS:
                    continue
                records.append({
                    "filepath": row["crop_path"],
                    "src_path": row["src_path"],
                    "filename": Path(row["crop_path"]).name,
                    "source": row["source"],
                    "region": row["region"],
                    "patient_id": pid,
                    "original_severity": row["severity"],
                    "label": "Patient",
                    "label_id": 1,
                })
            else:
                normal_counter += 1
                records.append({
                    "filepath": row["crop_path"],
                    "src_path": row["src_path"],
                    "filename": Path(row["crop_path"]).name,
                    "source": row["source"],
                    "region": "Full",
                    "patient_id": -normal_counter,
                    "original_severity": "Normal",
                    "label": "Normal",
                    "label_id": 0,
                })

    if failed:
        print(f"[warn] {len(failed)} patient crops failed patient-id extraction, e.g. {failed[:10]}")
    df = pd.DataFrame(records)
    n_pat = (df["label"] == "Patient").sum()
    n_norm = (df["label"] == "Normal").sum()
    print(f"records: patient={n_pat} normal={n_norm} patients={df[df.label=='Patient']['patient_id'].nunique()}")
    if n_pat == 0 or n_norm == 0:
        raise SystemExit("[error] zero images in a class")

    df = make_split(df)
    out = Path(args.output)
    out.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(out, index=False)
    print(f"[ok] manifest saved: {out} ({len(df)} rows)")


if __name__ == "__main__":
    main()
