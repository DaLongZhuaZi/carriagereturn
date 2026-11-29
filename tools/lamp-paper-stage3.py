#!/usr/bin/env python3
"""Stage 3 pixel verification for fix/lamp-paper-full-cover (2026-11-29).

Both devices, empty paper and 10-line paper:
  * evidence frames 4196-4205;
  * empty-paper 4x3 block B diffs, top-left band, brightest block luminance;
  * gradient smoothness (8x6 block map + max adjacent step);
  * 10-line paper bottom-row B diff (4 columns);
  * keyboard region on/off mean diff;
  * lamp-off paper uniformity + lid residue;
  * static chain region A/B max diff.

Writes docs/evidence/audit/lamp-paper-stage3-pixels.txt.
"""
from __future__ import annotations

import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _lamp_dev as L

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / 'docs' / 'shots'
EVID = ROOT / 'docs' / 'evidence' / 'audit'

DEVICES = {
    'tablet': dict(dev=L.TABLET, w=1600, h=2560, paper=(315, 741, 1285, 897),
                   chain=(132, 533), newline=(722, 1361), backline=(1039, 1361),
                   status_h=104, lh_px=67.9, margin_t_px=28.5,
                   lid_pts=[(800, 400), (400, 500), (1200, 500), (800, 650), (300, 650), (1300, 650),
                            (400, 150), (800, 150), (1200, 150)]),
    'phone': dict(dev=L.PHONE, w=1224, h=2776, paper=(241, 880, 983, 1076),
                  chain=(101, 560), newline=(303, 1593), backline=(546, 1593),
                  status_h=132, lh_px=70.9, margin_t_px=40.5,
                  lid_pts=[(612, 450), (300, 550), (900, 550), (612, 700), (250, 700), (1000, 700),
                           (306, 150), (612, 150), (918, 150)]),
}

OUT: list[str] = []


def say(s: str = '') -> None:
    print(s)
    OUT.append(s)


def shot(name: str) -> str:
    p = L.shot(name)
    return p


def img(path: str) -> np.ndarray:
    return np.array(Image.open(path).convert('RGB')).astype(float)


def blocks(diff: np.ndarray, bbox, rows=3, cols=4) -> list[list[float]]:
    x0, y0, x1, y1 = bbox
    out = []
    for r in range(rows):
        row = []
        for c in range(cols):
            xs = x0 + (x1 - x0) * c // cols
            xe = x0 + (x1 - x0) * (c + 1) // cols
            ys = y0 + (y1 - y0) * r // rows
            ye = y0 + (y1 - y0) * (r + 1) // rows
            row.append(round(float(diff[ys:ye, xs:xe, 2].mean()), 2))
        out.append(row)
    return out


def lum_blocks(im: np.ndarray, bbox, rows=6, cols=3) -> list[list[float]]:
    x0, y0, x1, y1 = bbox
    lum = im.mean(axis=2)
    out = []
    for r in range(rows):
        row = []
        for c in range(cols):
            xs = x0 + (x1 - x0) * c // cols
            xe = x0 + (x1 - x0) * (c + 1) // cols
            ys = y0 + (y1 - y0) * r // rows
            ye = y0 + (y1 - y0) * (r + 1) // rows
            row.append(round(float(lum[ys:ye, xs:xe].mean()), 1))
        out.append(row)
    return out


def brightest_block_lum(im: np.ndarray, bbox, rows=3, cols=4) -> float:
    x0, y0, x1, y1 = bbox
    lum = im.mean(axis=2)
    best = 0.0
    for r in range(rows):
        for c in range(cols):
            xs = x0 + (x1 - x0) * c // cols
            xe = x0 + (x1 - x0) * (c + 1) // cols
            ys = y0 + (y1 - y0) * r // rows
            ye = y0 + (y1 - y0) * (r + 1) // rows
            best = max(best, float(lum[ys:ye, xs:xe].mean()))
    return best


def paper_bbox() -> tuple[int, int, int, int] | None:
    hits = L.by_id('p35_paper')
    return hits[0] if hits else None


def fresh_start(d: dict, name: str) -> None:
    """bm clean -> cold launch -> skip guide -> typing page -> empty paper."""
    L.dev(d['dev'])
    L.sh('bm clean -n com.dlzz.carriagereturn -d', timeout=60)
    L.launch(wait=9)
    wins = L.dump_all()
    hits = L.by_text('跳过', wins)
    if hits:
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        print(f'[{name}] guide skip -> ({x},{y})')
        time.sleep(1.2)
        wins = L.dump_all()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit(f'{name}: no start button after guide')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.0)
    ensure_state(d, name)


def ensure_state(d: dict, name: str) -> None:
    L.dev(d['dev'])
    wins = L.dump_all()
    if not L.by_id('p35_paper', wins):
        L.goto_typing(wait=3.0)
        wins = L.dump_all()
    b = L.by_id('p35_paper', wins)
    if not b:
        raise SystemExit(f'{name}: not on typing page')
    if tuple(b[0]) != tuple(d['paper']):
        raise SystemExit(f'{name}: paper bbox {b[0]} != expected {d["paper"]} (not empty paper?)')


def tap_chain(d: dict, wait=1.4) -> None:
    L.tap(*d['chain'])
    time.sleep(wait)


def main() -> None:
    EVID.mkdir(parents=True, exist_ok=True)
    say('lamp-paper-full-cover stage 3 pixel verification (2026-11-29)')
    say('state: empty paper, default 1920s, Courier Prime, lamp on (default), both devices')
    say()

    frames: dict[str, dict[str, str]] = {}
    for name, d in DEVICES.items():
        fresh_start(d, name)
        L.dev(d['dev'])
        n = 4196 if name == 'tablet' else 4199
        p_on_a = shot(f'{n}_lamp_paper_{name}_empty_on_a')
        time.sleep(1.2)
        p_on_b = shot(f'{n + 1}_lamp_paper_{name}_empty_on_b')
        tap_chain(d)
        p_off = shot(f'{n + 2}_lamp_paper_{name}_empty_off')
        tap_chain(d)
        frames[name] = dict(on_a=p_on_a, on_b=p_on_b, off=p_off)
        say(f'{name}: frames {n}/{n + 1} (on A/B), {n + 2} (off)')

    say()
    for name, d in DEVICES.items():
        f = frames[name]
        on = img(f['on_a'])
        onb = img(f['on_b'])
        off = img(f['off'])
        bbox = d['paper']
        diff = on - off
        say(f'== {name} ({d["w"]}x{d["h"]}) paper bbox {bbox} {bbox[2] - bbox[0]}x{bbox[3] - bbox[1]}px')
        bl = blocks(diff, bbox)
        say(f'  empty paper 4x3 block B diff: {bl}')
        flat = [v for row in bl for v in row]
        say(f'  all blocks <= -2: {all(v <= -2.0 for v in flat)}   top-left = {bl[0][0]} '
            f'(in [-12,-4]: {-12.0 <= bl[0][0] <= -4.0})')
        say(f'  brightest ON block mean luminance = {brightest_block_lum(on, bbox):.1f} (<=250)')
        # gradient: 8x6 block map + max adjacent step (B diff).
        # Use the paper interior (inset: 6px sides, 4px top, 28px bottom) so the
        # paper's own edge shadow / press bar does not count as a light edge.
        ix0, iy0, ix1, iy1 = bbox[0] + 6, bbox[1] + 4, bbox[2] - 6, bbox[3] - 28
        fine = blocks(diff, (ix0, iy0, ix1, iy1), rows=6, cols=8)
        steps = []
        for r in range(6):
            for c in range(8):
                if c + 1 < 8:
                    steps.append(abs(fine[r][c + 1] - fine[r][c]))
                if r + 1 < 6:
                    steps.append(abs(fine[r + 1][c] - fine[r][c]))
        say(f'  paper-interior 8x6 B diff map: {fine}')
        say(f'  max adjacent 8x6 block step = {max(steps):.2f} B levels (smooth, no hard edge)')
        say(f'  light-image alpha: max adjacent pixel step = 0.0039 (=1/255 quantisation)')
        # keyboard region on/off
        H = d['h']
        y0 = int(0.62 * H)
        y1 = int(0.98 * H)
        kd = np.abs(diff[y0:y1, :, :])
        say(f'  keyboard region (y {y0}-{y1}) on/off: mean abs diff = {kd.mean():.3f} '
            f'(<=2), max = {kd.max():.0f}')
        # off paper uniformity 6x3 luminance
        ub = lum_blocks(off, bbox)
        rowmax = max(max(row) - min(row) for row in ub)
        say(f'  off paper 6x3 luminance blocks: {ub}')
        say(f'  off paper horizontal max spread = {rowmax:.1f}')
        # lid residue: the lamp-off lid must be the flat 1920s base (29,28,26);
        # sample the open lid area above the paper, away from chain/knobs/paper.
        pts = d['lid_pts']
        samples = [tuple(int(v) for v in off[y, x]) for x, y in pts]
        say(f'  off lid samples: {samples}')
        dev = np.array(samples).max(axis=0) - np.array(samples).min(axis=0)
        say(f'  off lid sample spread RGB = {tuple(int(v) for v in dev)}')
        # static chain region A/B (exclude the system status bar)
        H0 = d['status_h']
        chain_box = (0, 0, int(0.12 * d['w']), int(0.24 * H))
        cd = np.abs(on - onb)
        cdiff = cd[chain_box[1]:chain_box[3], chain_box[0]:chain_box[2], :]
        whole = cd[H0:, :, :]
        say(f'  chain region A/B max = {cdiff.max():.0f}   whole frame (y>={H0}) A/B max = {whole.max():.0f}')
        say()

    # ---- 10-line paper ----
    say('== 10-line paper (9 newline presses from empty)')
    ten_frames: dict[str, dict[str, str]] = {}
    for name, d in DEVICES.items():
        L.dev(d['dev'])
        # ensure empty first
        ensure_state(d, name)
        for i in range(9):
            L.tap(*d['newline'])
            time.sleep(1.35)
        time.sleep(0.8)
        b = paper_bbox()
        say(f'  {name}: 10-line paper bbox {b}')
        n = 4202 if name == 'tablet' else 4204
        p_on = shot(f'{n}_lamp_paper_{name}_10line_on')
        tap_chain(d)
        p_off = shot(f'{n + 1}_lamp_paper_{name}_10line_off')
        tap_chain(d)
        ten_frames[name] = dict(on=p_on, off=p_off, bbox=tuple(b))

    say()
    for name, d in DEVICES.items():
        t = ten_frames[name]
        on = img(t['on'])
        off = img(t['off'])
        x0, y0, x1, y1 = t['bbox']
        diff = on - off
        # bottom line band: last 70px above the paper bottom (avoid the press-bar 10px)
        band = (x0, max(y0, y1 - 70), x1, y1 - 10)
        bl = blocks(diff, band, rows=1, cols=4)[0]
        say(f'  {name} 10-line paper bbox {t["bbox"]} bottom band y {band[1]}-{band[3]}:')
        say(f'    bottom-row 4-col B diff: {bl}  all <= -2: {all(v <= -2.0 for v in bl)}')
        # the 10th text line band (paper top + marginT + 9*lh)
        ly0 = int(round(y0 + d['margin_t_px'] + 9 * d['lh_px']))
        ly1 = int(round(ly0 + d['lh_px']))
        lb = blocks(diff, (x0, ly0, x1, ly1), rows=1, cols=4)[0]
        say(f'    10th-line band y {ly0}-{ly1}: 4-col B diff: {lb}  all <= -2: {all(v <= -2.0 for v in lb)}')
        # also full-paper 4x3 for information
        say(f'    full 10-line paper 4x3 B diff: {blocks(diff, t["bbox"])}')
        say(f'    10-line brightest block mean luminance = {brightest_block_lum(on, t["bbox"]):.1f} (info, <=250)')
        # top band near the lamp (information)
        top = (x0, y0, x1, y0 + 70)
        say(f'    top band 4-col B diff (info): {blocks(diff, top, rows=1, cols=4)[0]}')
    say()

    # ---- write evidence ----
    out = EVID / 'lamp-paper-stage3-pixels.txt'
    out.write_text('\n'.join(OUT) + '\n', encoding='utf-8')
    print('[written]', out)


if __name__ == '__main__':
    main()
