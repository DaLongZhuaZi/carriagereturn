#!/usr/bin/env python3
"""Fast parameter scan for the paper lamp field (subsampled, block-average model).

For each (rx, ry, power) solve peak so the top-left 4x3 block B diff is -8, then
report the block pattern and the min/max |diff|.  The final choice is re-checked
with the full-pixel simulator (lamp-paper-sim.py measure).
"""
import importlib.util
import sys

import numpy as np

spec = importlib.util.spec_from_file_location('sim', 'tools/lamp-paper-sim.py')
sim = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sim)

STEP = 4


def prep(dev):
    s = sim.Sim(dev)
    x0, y0, x1, y1 = s.bbox
    off = s.off[y0:y1:STEP, x0:x1:STEP]
    ys, xs = np.mgrid[y0:y1:STEP, x0:x1:STEP].astype(np.float64)
    dx = xs - sim.HOOK_X * s.params['w']
    dy = ys - sim.HOOK_Y * s.params['h']
    # block id per subsample
    bid = ((xs - x0) * 4 // (x1 - x0)).astype(int) + 4 * ((ys - y0) * 3 // (y1 - y0)).astype(int)
    return s, dx, dy, off[..., 2], bid


def eval_fast(dx, dy, offB, bid, rx, ry, peak, power):
    r = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2)
    m = np.clip(1.0 - r, 0.0, 1.0) ** power
    a = peak * m
    Lb = 96.0 + 90.0 * np.power(m, 0.55)
    d = a * (Lb - offB)
    out = [float(d[bid == k].mean()) for k in range(12)]
    return out


def solve_peak(dx, dy, offB, bid, rx, ry, power, target=-8.0):
    lo, hi = 0.02, 1.0
    for _ in range(14):
        mid = (lo + hi) / 2
        f = eval_fast(dx, dy, offB, bid, rx, ry, mid, power)
        if -f[0] < -target:  # tl weaker than target
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


for dev in ('tablet', 'phone'):
    s, dx, dy, offB, bid = prep(dev)
    print('==', dev)
    cands = []
    for rx in range(1200, 4001, 100):
        for ry in range(800, 2801, 100):
            for power in (0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2):
                peak = solve_peak(dx, dy, offB, bid, rx, ry, power)
                f = eval_fast(dx, dy, offB, bid, rx, ry, peak, power)
                tl = f[0]
                mn = min(f)
                if mn > -2.0 or not (-12.0 <= tl <= -4.0) or mn < -14.0:
                    continue
                # monotone-ish: top-left should be among the strongest two of row0/col0
                cands.append((min(-v for v in f), -max(-v for v in f), rx, ry, power, peak, f))
    # rank by coverage (min |diff|) then by not too strong
    cands.sort(key=lambda t: (-t[0], -t[1]))
    for c in cands[:8]:
        print(f' min|d|={c[0]:.2f} max|d|={-c[1]:.2f} rx={c[2]} ry={c[3]} p={c[4]:.1f} peak={c[5]:.3f}')
        print('   ', [round(v, 2) for v in c[6]])
    print(' candidates', len(cands))
