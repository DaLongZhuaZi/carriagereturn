#!/usr/bin/env python3
"""Generate the two lamp-glow textures for the pull-chain light (2026-11-29 batch).

Why pre-rendered PNGs instead of ArkUI radialGradient:
    Batch 40 found that radialGradient / .blur() render as bright yellow blocks on
    the real device (docs/designs/26-增补-6-批40.md). All soft light in this repo
    is therefore pre-rendered and layered as PNG.

Output (1024x1024 RGBA, radial alpha falls to 0 at the edge):
    entry/src/main/resources/rawfile/ui-parts/lamp-glow-warm.png
    entry/src/main/resources/rawfile/ui-parts/lamp-glow-cool.png

Usage:
    python tools/make-lamp-glow.py
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 1024
OUT_DIR = Path(__file__).resolve().parent.parent / "entry/src/main/resources/rawfile/ui-parts"


def radial_mask(size: int, radius_x: float, radius_y: float, power: float) -> np.ndarray:
    """Elliptical radial falloff in [0, 1]; 1 at center, 0 at/after the radius."""
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float64)
    cx = cy = (size - 1) / 2.0
    r = np.sqrt(((xs - cx) / (radius_x * size)) ** 2 + ((ys - cy) / (radius_y * size)) ** 2)
    t = np.clip(1.0 - r, 0.0, 1.0)
    return t ** power


def make_warm() -> Image.Image:
    """Warm pool: bright amber core -> transparent edge, slightly wider than tall."""
    mask = radial_mask(SIZE, 0.50, 0.40, 2.35)
    # Color ramps from a hot core to a softer amber at the rim.
    core = np.array([255.0, 232.0, 186.0])
    rim = np.array([242.0, 178.0, 96.0])
    blend = (mask ** 0.55)[..., None]
    rgb = rim + (core - rim) * blend
    alpha = mask * 168.0
    rgba = np.dstack([rgb, alpha]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def make_cool() -> Image.Image:
    """Cool shade: blue-grey shadow falling off to transparent."""
    mask = radial_mask(SIZE, 0.52, 0.44, 2.20)
    core = np.array([10.0, 22.0, 48.0])
    rim = np.array([22.0, 36.0, 62.0])
    blend = (mask ** 0.60)[..., None]
    rgb = rim + (core - rim) * blend
    alpha = mask * 150.0
    rgba = np.dstack([rgb, alpha]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    warm_path = OUT_DIR / "lamp-glow-warm.png"
    cool_path = OUT_DIR / "lamp-glow-cool.png"
    make_warm().save(warm_path, optimize=True)
    make_cool().save(cool_path, optimize=True)
    for p in (warm_path, cool_path):
        with Image.open(p) as im:
            print(f"{p.name} {im.size} {p.stat().st_size} B")


if __name__ == "__main__":
    main()
