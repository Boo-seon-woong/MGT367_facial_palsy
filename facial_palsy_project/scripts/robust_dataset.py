#!/usr/bin/env python3
"""Torch datasets for the domain-robust pipeline.

- SceneDataset    : face crop -> randomised 224 scene (training + scene eval)
- FaceOnlyDataset : face crop -> 224, no background (background-robustness check)
- RawSquashDataset: ORIGINAL image -> 224 squash (mirrors backend/mobile serving)
"""
import os
import random
import sys

import cv2
import numpy as np
import torch
from torch.utils.data import Dataset

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import robust_common as rc  # noqa: E402


class SceneDataset(Dataset):
    def __init__(self, df, bg_pool, train, seed=42):
        self.df = df.reset_index(drop=True)
        self.bg = bg_pool
        self.train = train
        self.seed = seed

    def __len__(self):
        return len(self.df)

    def __getitem__(self, index):
        row = self.df.iloc[index]
        face = rc.load_rgb(row["filepath"])
        if self.train:
            rng = random.Random()
        else:
            rng = random.Random((self.seed * 1000003 + index) & 0x7FFFFFFF)
        scene = rc.render_scene(face, rng, self.bg)
        if self.train:
            scene = rc.color_jitter(scene, rng)
        return torch.from_numpy(rc.to_chw_tensor(scene)), int(row["label_id"])


class FaceOnlyDataset(Dataset):
    """Aligned face crop, no scene/background — to verify the model uses the face."""

    def __init__(self, df):
        self.df = df.reset_index(drop=True)

    def __len__(self):
        return len(self.df)

    def __getitem__(self, index):
        row = self.df.iloc[index]
        face = rc.load_rgb(row["filepath"])
        face = cv2.resize(face, (rc.INPUT_SIZE, rc.INPUT_SIZE))
        return torch.from_numpy(rc.to_chw_tensor(face)), int(row["label_id"])


class RawSquashDataset(Dataset):
    """Original image squashed to 224 — mirrors backend(sharp fill)/mobile serving."""

    def __init__(self, df, src_col="src_path"):
        self.df = df.reset_index(drop=True)
        self.src_col = src_col

    def __len__(self):
        return len(self.df)

    def __getitem__(self, index):
        row = self.df.iloc[index]
        path = row[self.src_col] if isinstance(row[self.src_col], str) and row[self.src_col] else row["filepath"]
        img = rc.load_rgb(path)
        img = cv2.resize(img, (rc.INPUT_SIZE, rc.INPUT_SIZE))  # fit='fill' squash
        return torch.from_numpy(rc.to_chw_tensor(img)), int(row["label_id"])
