#!/usr/bin/env python3
import argparse
from pathlib import Path

from datasets import load_dataset
from tqdm import tqdm


def main() -> int:
    parser = argparse.ArgumentParser(description="Download FFHQ normal images")
    parser.add_argument("--output", default="data/ffhq_normal")
    parser.add_argument("--count", type=int, default=2000)
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    output_dir = Path(args.output)
    output_dir.mkdir(parents=True, exist_ok=True)

    existing = sorted(output_dir.glob("ffhq_*.png"))
    if len(existing) >= args.count and not args.overwrite:
        print(f"[ok] FFHQ already present: {len(existing)} images")
        return 0

    dataset = load_dataset("bitmind/ffhq-256", split="train", streaming=True)
    saved = 0
    for sample in tqdm(dataset, total=args.count, desc="download FFHQ"):
        if saved >= args.count:
            break
        image = sample.get("image")
        if image is None:
            continue
        target = output_dir / f"ffhq_{saved:05d}.png"
        if target.exists() and not args.overwrite:
            saved += 1
            continue
        image.convert("RGB").save(target)
        saved += 1

    if saved == 0:
        raise SystemExit("[error] no FFHQ images were saved")
    print(f"[ok] FFHQ images ready: {saved}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
