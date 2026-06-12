#!/usr/bin/env python3
"""Detect + crop faces from raw YFP clinical photos and FFHQ normals.

Outputs aligned square face crops under ``data/faces/{Patient,Normal}/...`` plus
a shared pool of real background patches harvested from the YFP clinical photos
(``data/faces/_bg``). Those patches later sit behind BOTH classes during scene
compositing, which is what breaks the background/framing shortcut.

Idempotent: existing crops are skipped unless ``--overwrite`` is given.
"""
import argparse
import csv
import os
import sys
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path

import cv2

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import robust_common as rc  # noqa: E402

SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_DIR = SCRIPT_DIR.parent
REPO_ROOT = PROJECT_DIR.parent

PATIENT_REGIONS = [
    ("Eye", REPO_ROOT / "archive" / "Eye" / "Eye"),
    ("Eyebrow", REPO_ROOT / "archive" / "Eyebrow" / "Eyebrow"),
    ("Mouth", REPO_ROOT / "archive" / "Mouth" / "Mouth"),
]
FFHQ_DIR = PROJECT_DIR / "data" / "ffhq_normal"
FACES_DIR = PROJECT_DIR / "data" / "faces"
BG_DIR = FACES_DIR / "_bg"
INDEX_CSV = FACES_DIR / "faces_index.csv"
IMAGE_SUFFIXES = {".bmp", ".png", ".jpg", ".jpeg"}


def crop_one(task):
    src, dst, source, region, severity, label_id = task
    if os.path.exists(dst):
        return (dst, src, source, region, severity, label_id, "cached")
    try:
        rgb = rc.load_rgb(src)
    except Exception:
        return None
    bbox = rc.detect_face_bbox(rgb)
    crop = rc.face_square_crop(rgb, bbox)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    cv2.imwrite(dst, cv2.cvtColor(crop, cv2.COLOR_RGB2BGR), [cv2.IMWRITE_JPEG_QUALITY, 92])
    return (dst, src, source, region, severity, label_id, "ok" if bbox is not None else "centercrop")


def gather_patient_tasks():
    tasks = []
    for region, root in PATIENT_REGIONS:
        if not root.exists():
            raise SystemExit(f"[error] missing patient region dir: {root}")
        for path in sorted(root.rglob("*")):
            if path.suffix.lower() not in IMAGE_SUFFIXES:
                continue
            severity = path.parent.name
            dst = FACES_DIR / "Patient" / region / severity / (path.stem + ".jpg")
            tasks.append((str(path), str(dst), "YFP", region, severity, 1))
    return tasks


def gather_normal_tasks():
    tasks = []
    for path in sorted(FFHQ_DIR.glob("*.png")):
        dst = FACES_DIR / "Normal" / (path.stem + ".jpg")
        tasks.append((str(path), str(dst), "FFHQ", "Full", "Normal", 0))
    return tasks


def harvest_backgrounds(patient_tasks, target=800, stride=24):
    BG_DIR.mkdir(parents=True, exist_ok=True)
    existing = sorted(BG_DIR.glob("*.jpg"))
    if len(existing) >= target:
        print(f"[ok] background pool already present: {len(existing)} patches")
        return
    saved = len(existing)
    sample = patient_tasks[::stride]
    for src, *_ in sample:
        if saved >= target:
            break
        try:
            rgb = rc.load_rgb(src)
        except Exception:
            continue
        bbox = rc.detect_face_bbox(rgb)
        for patch in rc.harvest_background_patches(rgb, bbox):
            cv2.imwrite(str(BG_DIR / f"bg_{saved:05d}.jpg"),
                        cv2.cvtColor(patch, cv2.COLOR_RGB2BGR),
                        [cv2.IMWRITE_JPEG_QUALITY, 90])
            saved += 1
            if saved >= target:
                break
    print(f"[ok] background pool harvested: {saved} patches")


def main():
    parser = argparse.ArgumentParser(description="Detect+crop faces and harvest backgrounds")
    parser.add_argument("--workers", type=int, default=min(8, (os.cpu_count() or 4)))
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    FACES_DIR.mkdir(parents=True, exist_ok=True)
    patient_tasks = gather_patient_tasks()
    normal_tasks = gather_normal_tasks()
    print(f"patient images: {len(patient_tasks)} | normal images: {len(normal_tasks)}")
    if not patient_tasks or not normal_tasks:
        raise SystemExit("[error] missing patient or normal source images")

    harvest_backgrounds(patient_tasks)

    all_tasks = patient_tasks + normal_tasks
    if args.overwrite:
        all_tasks = [t for t in all_tasks]  # crop_one re-checks existence; overwrite handled below
        for t in all_tasks:
            try:
                if os.path.exists(t[1]):
                    os.remove(t[1])
            except OSError:
                pass

    rows = []
    found = centercrop = cached = 0
    with ProcessPoolExecutor(max_workers=args.workers) as ex:
        futures = [ex.submit(crop_one, t) for t in all_tasks]
        for i, fut in enumerate(as_completed(futures), 1):
            res = fut.result()
            if res is None:
                continue
            rows.append(res)
            status = res[6]
            found += status == "ok"
            centercrop += status == "centercrop"
            cached += status == "cached"
            if i % 2000 == 0:
                print(f"  cropped {i}/{len(all_tasks)} (face={found} center={centercrop} cached={cached})")

    with open(INDEX_CSV, "w", newline="") as fp:
        writer = csv.writer(fp)
        writer.writerow(["crop_path", "src_path", "source", "region", "severity", "label_id", "status"])
        writer.writerows(rows)

    n_patient = sum(1 for r in rows if r[5] == 1)
    n_normal = sum(1 for r in rows if r[5] == 0)
    print(f"[ok] crops: patient={n_patient} normal={n_normal} | face_detected={found} "
          f"centercrop_fallback={centercrop} cached={cached}")
    print(f"[ok] index: {INDEX_CSV}")
    if n_patient == 0 or n_normal == 0:
        raise SystemExit("[error] one class has zero crops")


if __name__ == "__main__":
    main()
