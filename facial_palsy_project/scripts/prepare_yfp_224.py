#!/usr/bin/env python3
import argparse
from pathlib import Path

from PIL import Image, ImageOps
from tqdm import tqdm


REGIONS = ("Eye", "Eyebrow", "Mouth")
IMAGE_SUFFIXES = {".bmp", ".png", ".jpg", ".jpeg"}


def iter_images(region_root: Path):
    for path in region_root.rglob("*"):
        if path.is_file() and path.suffix.lower() in IMAGE_SUFFIXES:
            yield path


def main() -> int:
    parser = argparse.ArgumentParser(description="Convert raw YFP images to 224x224 JPG")
    parser.add_argument("--input", default="data/raw_yfp")
    parser.add_argument("--output", default="data/yfp_224")
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    input_root = Path(args.input)
    output_root = Path(args.output)
    missing = [region for region in REGIONS if not (input_root / region).exists()]
    if missing:
        raise SystemExit(f"[error] missing YFP region directories: {missing}")

    total = 0
    failed = []
    for region in REGIONS:
        region_root = input_root / region
        images = list(iter_images(region_root))
        converted = 0
        skipped = 0
        for src in tqdm(images, desc=f"convert {region}"):
            rel = src.relative_to(region_root)
            dst = output_root / region / rel.with_suffix(".jpg")
            if dst.exists() and not args.overwrite:
                skipped += 1
                continue
            dst.parent.mkdir(parents=True, exist_ok=True)
            try:
                with Image.open(src) as image:
                    image = ImageOps.exif_transpose(image).convert("RGB")
                    image = image.resize((224, 224), Image.Resampling.BILINEAR)
                    image.save(dst, "JPEG", quality=90, optimize=True)
                converted += 1
            except Exception as exc:
                failed.append((str(src), str(exc)[:120]))

        total += converted + skipped
        print(f"{region}: converted={converted} skipped={skipped} source={len(images)}")

    if failed:
        print("[warn] failed images:")
        for path, error in failed[:50]:
            print(f"  {path}: {error}")
    if total == 0:
        raise SystemExit("[error] no YFP images were converted or found")

    print(f"[ok] total YFP 224 images ready: {total}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
