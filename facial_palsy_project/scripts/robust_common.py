#!/usr/bin/env python3
"""Shared utilities for the domain-robust facial-palsy screening pipeline.

The original pipeline learned a *background / framing* shortcut: YFP patient
images are wide clinical photos (face + room background) while FFHQ normals are
tight aligned portraits. A CNN trivially separates those domains (val AUC = 1.0
from epoch 1) without ever looking at the face, so real full-frame selfies (which
look like the clinical domain) get flagged as Patient.

This module removes that shortcut by presenting BOTH classes across the same
distribution of face scales / framings / backgrounds. The face is the only thing
correlated with the label, so the model is forced to learn facial cues.

Key idea: detect+crop the face from every image (Haar, no network needed), then
at training time composite each face crop into a randomised 224x224 "scene" whose
background is drawn from a shared pool — including REAL background patches
harvested from the YFP clinical photos. Both classes get clinical-looking
backgrounds, so background no longer predicts the label.
"""
import glob
import os
import random

import cv2
import numpy as np

IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
IMAGENET_STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)
INPUT_SIZE = 224
CROP_SIZE = 256
FACE_MARGIN = 1.7


# --------------------------------------------------------------------------- #
# Face detection (OpenCV Haar — bundled with opencv, no downloads / network)
# --------------------------------------------------------------------------- #
_CASCADES = None


def _cascades():
    global _CASCADES
    if _CASCADES is None:
        base = cv2.data.haarcascades
        _CASCADES = (
            cv2.CascadeClassifier(base + "haarcascade_frontalface_default.xml"),
            cv2.CascadeClassifier(base + "haarcascade_frontalface_alt2.xml"),
        )
    return _CASCADES


def detect_face_bbox(rgb):
    """Return (x, y, w, h) of the largest detected frontal face, or None.

    Detection runs on a downscaled copy for speed; the bbox is scaled back.
    """
    h, w = rgb.shape[:2]
    scale = 1.0
    max_dim = max(h, w)
    if max_dim > 640:
        scale = 640.0 / max_dim
        small = cv2.resize(rgb, (int(w * scale), int(h * scale)))
    else:
        small = rgb
    gray = cv2.equalizeHist(cv2.cvtColor(small, cv2.COLOR_RGB2GRAY))
    sh, sw = gray.shape[:2]
    min_side = int(min(sh, sw) * 0.06)
    default, alt = _cascades()
    for casc, sf, neighbors in ((default, 1.1, 5), (alt, 1.1, 4), (default, 1.05, 3)):
        faces = casc.detectMultiScale(gray, sf, neighbors, minSize=(min_side, min_side))
        if len(faces) > 0:
            x, y, bw, bh = max(faces, key=lambda f: f[2] * f[3])
            return (int(x / scale), int(y / scale), int(bw / scale), int(bh / scale))
    return None


def face_square_crop(rgb, bbox, margin=FACE_MARGIN, out=CROP_SIZE):
    """Square crop centred on the face (reflect-padded if it spills over)."""
    h, w = rgb.shape[:2]
    if bbox is None:
        side = int(min(w, h) * 0.9)
        cx, cy = w // 2, h // 2
        x0, y0 = cx - side // 2, cy - side // 2
        x1, y1 = x0 + side, y0 + side
    else:
        x, y, bw, bh = bbox
        cx, cy = x + bw / 2.0, y + bh / 2.0
        side = max(bw, bh) * margin
        x0, y0 = int(cx - side / 2), int(cy - side / 2)
        x1, y1 = int(cx + side / 2), int(cy + side / 2)

    pad_l, pad_t = max(0, -x0), max(0, -y0)
    pad_r, pad_b = max(0, x1 - w), max(0, y1 - h)
    if pad_l or pad_t or pad_r or pad_b:
        rgb = cv2.copyMakeBorder(rgb, pad_t, pad_b, pad_l, pad_r, cv2.BORDER_REFLECT)
        x0 += pad_l
        x1 += pad_l
        y0 += pad_t
        y1 += pad_t
    crop = rgb[y0:y1, x0:x1]
    if crop.size == 0:
        crop = rgb
    return cv2.resize(crop, (out, out), interpolation=cv2.INTER_AREA)


def harvest_background_patches(rgb, bbox, size=CROP_SIZE, max_patches=2):
    """Extract background patches from a wide photo, avoiding the face box."""
    h, w = rgb.shape[:2]
    if bbox is None:
        return []
    fx, fy, fw, fh = bbox
    patch = int(min(h, w) * 0.45)
    if patch < 48:
        return []
    candidates = [
        (0, 0), (w - patch, 0), (0, h - patch), (w - patch, h - patch),  # corners
        ((w - patch) // 2, 0), ((w - patch) // 2, h - patch),            # top/bottom mid
    ]
    out = []
    for x0, y0 in candidates:
        x0 = max(0, min(x0, w - patch))
        y0 = max(0, min(y0, h - patch))
        x1, y1 = x0 + patch, y0 + patch
        # reject if it overlaps the face box meaningfully
        ox = max(0, min(x1, fx + fw) - max(x0, fx))
        oy = max(0, min(y1, fy + fh) - max(y0, fy))
        if ox * oy > 0.15 * patch * patch:
            continue
        crop = rgb[y0:y1, x0:x1]
        if crop.size == 0:
            continue
        out.append(cv2.resize(crop, (size, size), interpolation=cv2.INTER_AREA))
        if len(out) >= max_patches:
            break
    return out


# --------------------------------------------------------------------------- #
# Scene compositing — randomised background + framing, identical for both classes
# --------------------------------------------------------------------------- #
def load_bg_pool(bg_dir, limit=800):
    files = sorted(glob.glob(os.path.join(bg_dir, "*.jpg")))[:limit]
    pool = []
    for f in files:
        img = cv2.imread(f)
        if img is not None:
            pool.append(cv2.cvtColor(img, cv2.COLOR_BGR2RGB))
    return pool


def _random_background(rng, size, bg_pool, blur_source):
    kind = rng.random()
    if bg_pool and kind < 0.60:
        bg = bg_pool[rng.randrange(len(bg_pool))]
        bg = cv2.resize(bg, (size, size))
        if rng.random() < 0.5:
            bg = cv2.GaussianBlur(bg, (0, 0), rng.uniform(1.0, 4.0))
        return bg.copy()
    if kind < 0.78:
        col = np.array([rng.randint(0, 255) for _ in range(3)], dtype=np.uint8)
        return np.full((size, size, 3), col, dtype=np.uint8)
    if kind < 0.90 and blur_source is not None:
        bg = cv2.resize(blur_source, (size, size))
        return cv2.GaussianBlur(bg, (0, 0), rng.uniform(5.0, 10.0))
    base = np.full((size, size, 3), rng.randint(40, 200), dtype=np.uint8)
    noise = np.random.RandomState(rng.randint(0, 2**31 - 1)).normal(0, 26, (size, size, 3))
    return np.clip(base.astype(np.float32) + noise, 0, 255).astype(np.uint8)


def _ellipse_alpha(h, w, feather=0.16):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    r = np.sqrt(((xx - cx) / (0.5 * w)) ** 2 + ((yy - cy) / (0.5 * h)) ** 2)
    a = np.clip((1.0 - (r - (1.0 - feather)) / feather), 0.0, 1.0)
    return a.astype(np.float32)


def render_scene(face_crop, rng, bg_pool):
    """Composite a face crop into a randomised 224x224 scene.

    Randomises face scale (tight zoom .. small-with-lots-of-background), aspect
    (mimics fill-resize squashing at inference), rotation, position and
    background. The SAME distribution is applied to both classes.
    """
    s = INPUT_SIZE
    scale = rng.uniform(0.42, 1.12)
    aspect = rng.uniform(0.82, 1.22)
    fw = max(24, int(s * scale))
    fh = max(24, int(s * scale * aspect))
    face = cv2.resize(face_crop, (fw, fh))

    angle = rng.uniform(-7.0, 7.0)
    rot = cv2.getRotationMatrix2D((fw / 2.0, fh / 2.0), angle, 1.0)
    face = cv2.warpAffine(face, rot, (fw, fh), borderMode=cv2.BORDER_REFLECT)
    alpha = _ellipse_alpha(fh, fw)

    canvas = _random_background(rng, s, bg_pool, face_crop).astype(np.float32)

    cx = int(s / 2 + rng.uniform(-0.18, 0.18) * s)
    cy = int(s / 2 + rng.uniform(-0.16, 0.16) * s)
    x0, y0 = cx - fw // 2, cy - fh // 2

    # destination/source overlap (clip face that spills off-canvas)
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(s, x0 + fw), min(s, y0 + fh)
    if dx1 <= dx0 or dy1 <= dy0:
        out = canvas
    else:
        sx0, sy0 = dx0 - x0, dy0 - y0
        sx1, sy1 = sx0 + (dx1 - dx0), sy0 + (dy1 - dy0)
        a = alpha[sy0:sy1, sx0:sx1, None]
        canvas[dy0:dy1, dx0:dx1] = (
            a * face[sy0:sy1, sx0:sx1].astype(np.float32)
            + (1.0 - a) * canvas[dy0:dy1, dx0:dx1]
        )
        out = canvas
    return np.clip(out, 0, 255).astype(np.uint8)


def color_jitter(rgb, rng, brightness=0.15, contrast=0.15, saturation=0.10):
    img = rgb.astype(np.float32)
    img *= 1.0 + rng.uniform(-brightness, brightness)
    mean = img.mean(axis=(0, 1), keepdims=True)
    img = (img - mean) * (1.0 + rng.uniform(-contrast, contrast)) + mean
    gray = img.mean(axis=2, keepdims=True)
    img = gray + (img - gray) * (1.0 + rng.uniform(-saturation, saturation))
    return np.clip(img, 0, 255).astype(np.uint8)


def to_chw_tensor(rgb):
    """uint8 HxWx3 RGB -> float32 CxHxW, ImageNet-normalised (matches serving)."""
    img = rgb.astype(np.float32) / 255.0
    img = (img - IMAGENET_MEAN) / IMAGENET_STD
    return np.ascontiguousarray(img.transpose(2, 0, 1))


def load_rgb(path):
    img = cv2.imread(path, cv2.IMREAD_COLOR)
    if img is None:
        from PIL import Image  # bmp / odd formats fallback
        img = cv2.cvtColor(np.array(Image.open(path).convert("RGB")), cv2.COLOR_RGB2BGR)
    return cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
