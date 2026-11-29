#!/usr/bin/env python3
"""Stage 1 evidence for fix/lamp-paper-full-cover (2026-11-29).

Prints, for both devices:
  * empty-paper bbox (from uitest dumpLayout) and paper geometry;
  * the CURRENT paper-light 4x3 block B diffs measured on device
    (_s1_<dev>_on/off.png) and the simulator's reproduction of them;
  * radial decay of the current paper light (measured B diff + field alpha);
  * the simulated NEW field (wider rx/ry, flatter exponent, same colour ramp)
    with its 4x3 block diffs, alpha at the paper corners, and constraint check.

Redirect to docs/evidence/audit/lamp-paper-stage1-measure.txt.
"""
import importlib.util

import numpy as np
from PIL import Image

spec = importlib.util.spec_from_file_location('sim', 'tools/lamp-paper-sim.py')
sim = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sim)

NEW = {
    'tablet': dict(rx=2000.0, ry=1800.0, peak=0.3545, power=1.4),
    'phone': dict(rx=2000.0, ry=1800.0, peak=0.3742, power=1.4),
}


def radial(dev, s, diff, rx, ry, peak, power):
    x0, y0, x1, y1 = s.bbox
    w = s.params['w']
    h = s.params['h']
    hookx, hooky = sim.HOOK_X * w, sim.HOOK_Y * h
    ys, xs = np.mgrid[y0:y1, x0:x1]
    r = np.sqrt((xs - hookx) ** 2 + (ys - hooky) ** 2)
    rr = np.sqrt(((xs - hookx) / rx) ** 2 + ((ys - hooky) / ry) ** 2)
    m = np.clip(1 - rr, 0, 1) ** power
    print(f'  hook=({hookx:.1f},{hooky:.1f})  paper far corner r={r.max():.0f}px')
    for lo, hi in ((0, 500), (500, 600), (600, 700), (700, 800), (800, 900),
                   (900, 1000), (1000, 1100), (1100, 1250), (1250, 1500)):
        mm = (r >= lo) & (r < hi)
        if mm.sum() == 0:
            continue
        print(f'   r{lo:>4}-{hi:<4} n={int(mm.sum()):>5}  Bdiff mean={diff[mm].mean():6.2f}  alpha mean={peak * m[mm].mean():.4f}  alpha min={peak * m[mm].min():.4f}')


def main() -> None:
    print('lamp-paper-full-cover stage 1 measurement (2026-11-29)')
    print('frames: docs/shots/_s1_<dev>_on.png (lamp on) / _s1_<dev>_off.png (lamp off)')
    print('state: bm clean -n com.dlzz.carriagereturn -d, empty paper, default 1920s, Courier Prime, lamp on')
    print()
    for dev in ('tablet', 'phone'):
        s = sim.Sim(dev)
        x0, y0, x1, y1 = s.bbox
        p = s.params
        print(f'== {dev} canvas {p["w"]}x{p["h"]} paper bbox ({x0},{y0})-({x1},{y1}) '
              f'{x1 - x0}x{y1 - y0}px')
        actual = sim.load(dev, 'on') - sim.load(dev, 'off')
        print('  current params: rx=%.0f ry=%.0f peak=%.2f power=%.2f' % (p['rx'], p['ry'], p['peak'], p['power']))
        print('  current 4x3 block B diff (measured):', sim.block_stats(actual, s.bbox))
        simdiff = s.diff(p['rx'], p['ry'], p['peak'], p['power'])
        print('  current 4x3 block B diff (sim):     ', sim.block_stats(simdiff, s.local_bbox))
        print('  radial decay (current, measured B diff / field alpha):')
        radial(dev, s, actual[y0:y1, x0:x1, 2], p['rx'], p['ry'], p['peak'], p['power'])
        print()
        n = NEW[dev]
        r = s.evaluate(n['rx'], n['ry'], n['peak'], n['power'])
        print('  NEW params: rx=%.0f ry=%.0f peak=%.4f power=%.2f' % (n['rx'], n['ry'], n['peak'], n['power']))
        print('  NEW 4x3 block B diff (sim):         ', r['blocks'])
        flat = r['flat']
        print('  min |diff| = %.2f  max |diff| = %.2f  brightest ON block mean lum = %.1f'
              % (min(-v for v in flat), max(-v for v in flat), r['best_lum']))
        print('  checks: all blocks <= -2:', all(v <= -2.0 for v in flat),
              '| top-left in [-12,-4]:', -12.0 <= flat[0] <= -4.0,
              '| brightest block lum <= 250:', r['best_lum'] <= 250.0)
        nd = s.diff(n['rx'], n['ry'], n['peak'], n['power'])
        print('  radial (NEW, simulated B diff / field alpha):')
        radial(dev, s, nd[..., 2], n['rx'], n['ry'], n['peak'], n['power'])
        # Paper corner alphas.
        w, h = p['w'], p['h']
        hookx, hooky = sim.HOOK_X * w, sim.HOOK_Y * h
        print('  NEW alpha at paper corners:')
        for label, (x, y) in (('TL', (x0, y0)), ('TR', (x1 - 1, y0)),
                              ('BL', (x0, y1 - 1)), ('BR', (x1 - 1, y1 - 1))):
            rr = np.sqrt(((x - hookx) / n['rx']) ** 2 + ((y - hooky) / n['ry']) ** 2)
            print(f'   {label} ({x},{y}) r={rr:.3f} alpha={n["peak"] * max(0.0, 1 - rr) ** n["power"]:.4f}')
        print()


if __name__ == '__main__':
    main()
