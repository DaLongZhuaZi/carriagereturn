#!/usr/bin/env python3
"""Paper-side lamp field simulator / tuner (2026-11-29 fix/lamp-paper-full-cover).

The paper light is a pre-rendered RGBA PNG (`lamp-field-paper-v1(-wide).png`) drawn
canvas-aligned inside PaperPanel26 and clipped to the paper.  This tool:

  1. Rebuilds the same field formula as tools/make-lamp-field.py;
  2. Composites it over the *measured lamp-off* screenshot (paper texture included);
  3. Reports the 4x3 block B-channel diffs and compares them with the measured
     lamp-on frame, so the model is calibrated before tuning;
  4. Grid-searches (rx, ry, peak, exponent) for a field that covers the whole
     paper (every block B diff <= -2, top-left in [-12,-4], no hard edge).

Usage:
    python tools/lamp-paper-sim.py measure     # current build vs simulation
    python tools/lamp-paper-sim.py tune        # grid search for new params
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "docs" / "shots"

# Canvas + hook (same constants as make-lamp-field.py).
HOOK_X = 30.0 / 362.7
HOOK_Y = 46.0 / 822.5

CORE = np.array([255.0, 232.0, 186.0])
RIM = np.array([242.0, 178.0, 96.0])
COLOUR_POWER = 0.55

# Current build parameters (2026-11-29 lamp-pool-unified).
CURRENT = {
    "tablet": dict(w=1600, h=2560, rx=1000.0, ry=1050.0, peak=0.85, power=2.35),
    "phone": dict(w=1224, h=2776, rx=800.0, ry=1200.0, peak=0.90, power=2.35),
}

# Measured empty-paper bboxes from `uitest dumpLayout` (p35_paper).
PAPER = {
    "tablet": (315, 741, 1285, 897),
    "phone": (241, 880, 983, 1076),
}


def field_at(dx: np.ndarray, dy: np.ndarray,
             rx: float, ry: float, peak: float, power: float):
    """Alpha (0..1) and warm rgb for hook-relative offsets."""
    r = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2)
    mask = np.clip(1.0 - r, 0.0, 1.0) ** power
    blend = (mask ** COLOUR_POWER)[..., None]
    rgb = RIM + (CORE - RIM) * blend
    return mask * peak, rgb


def load(dev: str, kind: str) -> np.ndarray:
    return np.array(Image.open(SHOTS / f"_s1_{dev}_{kind}.png").convert("RGB")).astype(np.float64)


def block_grid(bbox):
    x0, y0, x1, y1 = bbox
    for r in range(3):
        for c in range(4):
            xs = x0 + (x1 - x0) * c // 4
            xe = x0 + (x1 - x0) * (c + 1) // 4
            ys = y0 + (y1 - y0) * r // 3
            ye = y0 + (y1 - y0) * (r + 1) // 3
            yield r, c, xs, xe, ys, ye


def block_stats(diff: np.ndarray, bbox) -> list[list[float]]:
    out = [[0.0] * 4 for _ in range(3)]
    for r, c, xs, xe, ys, ye in block_grid(bbox):
        out[r][c] = round(float(diff[ys:ye, xs:xe, 2].mean()), 2)
    return out


class Sim:
    """Pre-computed paper crop + hook offsets for one device."""

    def __init__(self, dev: str):
        self.dev = dev
        self.bbox = PAPER[dev]
        self.params = CURRENT[dev]
        self.off = load(dev, "off")
        x0, y0, x1, y1 = self.bbox
        self.sub = self.off[y0:y1, x0:x1]
        ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float64)
        self.dx = xs - HOOK_X * self.params["w"]
        self.dy = ys - HOOK_Y * self.params["h"]
        self.local_bbox = (0, 0, x1 - x0, y1 - y0)

    def diff(self, rx: float, ry: float, peak: float, power: float) -> np.ndarray:
        a, rgb = field_at(self.dx, self.dy, rx, ry, peak, power)
        a8 = np.round(a * 255.0) / 255.0
        return a8[..., None] * rgb + (1.0 - a8[..., None]) * self.sub - self.sub

    def evaluate(self, rx: float, ry: float, peak: float, power: float) -> dict:
        d = self.diff(rx, ry, peak, power)
        blocks = block_stats(d, self.local_bbox)
        flat = [v for row in blocks for v in row]
        lum = self.sub.mean(axis=2) + d.mean(axis=2)
        best_lum = 0.0
        for r, c, xs, xe, ys, ye in block_grid(self.local_bbox):
            best_lum = max(best_lum, float(lum[ys:ye, xs:xe].mean()))
        return dict(blocks=blocks, flat=flat, best_lum=best_lum)


def measure() -> None:
    for dev in ("tablet", "phone"):
        s = Sim(dev)
        p = s.params
        actual = load(dev, "on") - load(dev, "off")
        sim = s.diff(p["rx"], p["ry"], p["peak"], p["power"])
        print(f"== {dev} canvas {p['w']}x{p['h']} rx={p['rx']} ry={p['ry']} peak={p['peak']} p={p['power']}")
        print("  actual 4x3 B:", block_stats(actual, s.bbox))
        # sim is a crop; measure it with the local bbox
        print("  sim    4x3 B:", block_stats(sim, s.local_bbox))
        errs = []
        for r, c, xs, xe, ys, ye in block_grid(s.bbox):
            errs.append(abs(float(actual[ys:ye, xs:xe, 2].mean() - sim[ys - s.bbox[1]:ye - s.bbox[1], xs - s.bbox[0]:xe - s.bbox[0], 2].mean())))
        print(f"  mean |block B err| = {np.mean(errs):.2f}  max = {np.max(errs):.2f}")
        on_lum = load(dev, "on").mean(axis=2)
        best = max(float(on_lum[ys:ye, xs:xe].mean()) for _, _, xs, xe, ys, ye in block_grid(s.bbox))
        print(f"  brightest ON block mean luminance = {best:.1f}")


def tune() -> None:
    for dev in ("tablet", "phone"):
        s = Sim(dev)
        print(f"== tune {dev} canvas {s.params['w']}x{s.params['h']}")
        best = None
        for rx in (1200, 1400, 1600, 1800, 2000, 2300, 2600, 3000):
            for ry in (800, 950, 1100, 1250, 1400, 1600, 1900, 2200):
                for power in (0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2):
                    for peak in (0.30, 0.40, 0.50, 0.60, 0.70, 0.80):
                        r = s.evaluate(float(rx), float(ry), float(peak), float(power))
                        f = r["flat"]
                        tl = f[0]
                        if min(f) > -2.0 or not (-12.0 <= tl <= -4.0) or r["best_lum"] > 250.0 or min(f) < -12.0:
                            continue
                        score = min(-v for v in f) + (1.0 - abs(tl + 8.0) / 4.0) * 0.5
                        if best is None or score > best[0]:
                            best = (score, (rx, ry, peak, power), r)
        if best is None:
            print("  no candidate satisfies all constraints")
            continue
        score, (rx, ry, peak, power), r = best
        print(f"  best score={score:.2f} rx={rx} ry={ry} peak={peak:.2f} power={power:.2f}")
        print("   blocks:", r["blocks"])
        print(f"   min |diff|={min(-v for v in r['flat']):.2f} brightest block lum={r['best_lum']:.1f}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "measure"
    if cmd == "measure":
        measure()
    elif cmd == "tune":
        tune()
    else:
        raise SystemExit("usage: lamp-paper-sim.py [measure|tune]")
