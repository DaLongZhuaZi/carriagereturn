#!/usr/bin/env python3
"""Generate the unified pull-chain light field (2026-11-29 lamp-pool-unified batch).

Why pre-rendered PNGs instead of ArkUI radialGradient:
    Batch 40 found that radialGradient / .blur() render as bright yellow blocks on
    the real device (docs/designs/26-增补-6-批40.md). All soft light in this repo
    is therefore pre-rendered and layered as PNG.

Design (user 2026-11-29 18:14): the white top light and the warm hook pool are ONE
light field, not two stacked pools. Canvas-sized RGBA images, one pair per aspect:

  lid field (`lamp-field-v1.png` / `-wide.png`)
    * white top glow  = the previous lid-sheen alpha map (pure white), so the sampled
      top-band colour (cream 1950s: 229,220,203 at y150 middle) is preserved;
    * warm hook pool  = elliptical radial centred on the chain mount (30*xk, 46*yk),
      same colour ramp / falloff exponent as the old lamp-glow-warm.png but enlarged:
        rx = 0.625 * W
        ry = 800px (tablet 1600x2560) / 1030px (phone 1224x2776)
      so the empty-paper top edge (598px / 725px below the mount) sits at ~70% of
      the light spot.
    * composite order: warm over white (same as the old lid layer order), then the
      whole image is gated by one lampOn opacity (80ms on / 260ms off).

  paper field (`lamp-field-paper-v1.png` / `-wide.png`)
    * warm radial only, same colour ramp as the lid pool, spot widened to cover the
      WHOLE paper (user 2026-11-29 20:29: the paper effect was not obvious enough;
      the old rx/ry let the light die out at r~1000px while the paper reaches
      r~1370/1270px, so the right/bottom half got nothing):
        wide:  rx=2000px, ry=1800px, peak 0.3545, power 1.40
        phone: rx=2000px, ry=1800px, peak 0.3742, power 1.40
      peak solved so the empty-paper top-left 4x3 block B diff is -9 (inside the
      required [-12,-4] band); flatter exponent keeps the far corner visible.
    * canvas-sized and screen-aligned (paper-local origin = paper's screen offset),
      clipped to the paper by PaperPanel26; same lampOn opacity.
    * simulated on the measured lamp-off frames (tools/lamp-paper-sim.py):
      every one of the 12 blocks B diff <= -5.7, far-corner alpha 0.062/0.078,
      so the whole paper is visibly warm with a smooth top-left -> bottom-right falloff.

Output (RGBA, canvas-sized):
    entry/src/main/resources/rawfile/ui-parts/lamp-field-v1.png            1224x2776
    entry/src/main/resources/rawfile/ui-parts/lamp-field-v1-wide.png       1600x2560
    entry/src/main/resources/rawfile/ui-parts/lamp-field-paper-v1.png      1224x2776
    entry/src/main/resources/rawfile/ui-parts/lamp-field-paper-v1-wide.png 1600x2560

Usage:
    python tools/make-lamp-field.py
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "entry/src/main/resources/rawfile/ui-parts"

# Hook normalised position on the canvas (30 / 362.7, 46 / 822.5).
HOOK_X = 30.0 / 362.7
HOOK_Y = 46.0 / 822.5

# Warm-pool colour ramp (same as the old lamp-glow-warm.png).
CORE = np.array([255.0, 232.0, 186.0])
RIM = np.array([242.0, 178.0, 96.0])
# Lid pool falloff exponent (unchanged since the lamp-pool-unified batch).
FALLOFF_POWER = 2.35
COLOUR_POWER = 0.55

# (output name, canvas W, H, warm rx, warm ry, peak alpha, falloff power, sheen source or None)
VARIANTS = [
    ("lamp-field-v1.png", 1224, 2776, 765.0, 1030.0, 0.75, FALLOFF_POWER, "lid-sheen-v2.png"),
    ("lamp-field-v1-wide.png", 1600, 2560, 1000.0, 800.0, 0.75, FALLOFF_POWER, "lid-sheen-v2-wide.png"),
    ("lamp-field-paper-v1.png", 1224, 2776, 2000.0, 1800.0, 0.3742, 1.40, None),
    ("lamp-field-paper-v1-wide.png", 1600, 2560, 2000.0, 1800.0, 0.3545, 1.40, None),
]


def build_field(w: int, h: int, rx: float, ry: float, peak: float,
                power: float, sheen_name: str | None) -> Image.Image:
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
    dx = xs - HOOK_X * w
    dy = ys - HOOK_Y * h
    r = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2)
    mask = np.clip(1.0 - r, 0.0, 1.0) ** power

    blend = (mask ** COLOUR_POWER)[..., None]
    warm_rgb = RIM + (CORE - RIM) * blend
    warm_a = mask * peak

    if sheen_name is None:
        out_a = warm_a
        out_rgb = warm_rgb.copy()
    else:
        sheen = Image.open(OUT_DIR / sheen_name).convert("RGBA")
        if sheen.size != (w, h):
            raise SystemExit(f"sheen size {sheen.size} != canvas {(w, h)}")
        sheen_a = np.array(sheen)[..., 3].astype(np.float64) / 255.0
        # Warm over white sheen (alpha-over), matching the old Lid26 layer order.
        out_a = warm_a + sheen_a * (1.0 - warm_a)
        safe = np.maximum(out_a, 1e-6)
        out_rgb = (warm_rgb * warm_a[..., None]
                   + 255.0 * sheen_a[..., None] * (1.0 - warm_a[..., None])) / safe[..., None]

    out_rgb[out_a < 1e-6] = 0.0
    rgba = np.dstack([out_rgb, out_a * 255.0]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, w, h, rx, ry, peak, power, sheen_name in VARIANTS:
        im = build_field(w, h, rx, ry, peak, power, sheen_name)
        path = OUT_DIR / name
        im.save(path, optimize=True)
        a = np.array(im)[..., 3]
        y, x = np.unravel_index(a.argmax(), a.shape)
        print(f"{name} {im.size} {path.stat().st_size} B alpha_max={a.max()} at ({x},{y})")


if __name__ == "__main__":
    main()
