#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""keycap-shape-audit.py — 键帽形体量测（2026-12-02 键帽形体修正批）。

量测口径（全部基于 PNG 像素，非脚本参数）：
  · 键帽剪影：alpha>0.3 的实心区域（排除 0.09 强度的接触影）。
  · 圆柱机「顶面占比」：剪影最宽行（宽度达 max-1 的第一行）以上面积 ÷ 剪影总面积；
    「柱体占比」= 1 − 顶面占比。顶面高度占比同法按行数统计，供交叉核对。
  · 方键「帽宽」：顶面亮面（亮度阈值见 --lum-th）在剪影内 bbox 宽度；帽宽占画布宽比例。
  · 键距/间隙：按 KeyGrid 五行键宽表（内置两份：before 22.4/33.6，after 22.5/34.2）算
    rowW=362.7−2×12=338.7vp 的行内均分 gap；帽占键距 = 帽宽比例×键宽 ÷ (键宽+gap)。

Usage:
  python -I tools/keycap-shape-audit.py                 # 量当前 rawfile/ui-parts
  python -I tools/keycap-shape-audit.py --dir DIR      # 量指定目录
  python -I tools/keycap-shape-audit.py --json out.json
"""
import argparse
import json
import os
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DIR = ROOT / 'entry/src/main/resources/rawfile/ui-parts'
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
ROUND = ['1920s', '1930s', '1950s']

# KeyGrid 五行键宽（before=main 496bbe7；after=本批）。Q 行 12 键（Tab＋11 字母）。
ROWS = {
    'before': {
        'digit': [21.6] * 12 + [43.2],
        'q': [33.6] + [22.4] * 11,
        'a': [31] + [17.25] * 13 + [41.4],
        'z': [47] + [21.17] * 10 + [47],
    },
    'after': {
        'digit': [21.6] * 12 + [43.2],
        'q': [35.0] + [23.3] * 11,
        'a': [31] + [17.25] * 13 + [41.4],
        'z': [47] + [21.17] * 10 + [47],
    },
}
ROW_W = 362.7 - 2 * 12


def load(path):
    im = Image.open(path).convert('RGBA')
    a = np.asarray(im, dtype=np.float32)
    return im, a[..., :3], a[..., 3] / 255.0


def silhouette(al):
    sil = al > 0.3
    ys, xs = np.where(sil)
    return sil, int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def round_metrics(rgb, sil, top, bottom):
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    widths = np.array([len(np.where(sil[y])[0]) for y in range(top, bottom + 1)])
    wmax = widths.max()
    split = top + int(np.where(widths >= wmax - 1)[0][0])
    upper = sil[:split + 1].sum()
    total = sil.sum()
    return {
        'topAreaPct': round(100.0 * upper / total, 1),
        'bodyAreaPct': round(100.0 * (1.0 - upper / total), 1),
        'topHeightPct': round(100.0 * (split - top + 1) / (bottom - top + 1), 1),
        'splitY': int(split), 'capW': int(wmax), 'capH': int(bottom - top + 1),
        'faceLumMax': round(float(lum[sil].max()), 1),
    }


def square_metrics(rgb, sil, lum_th=180):
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    face = (lum > lum_th) & sil
    fy, fx = np.where(face)
    return {
        'faceW': int(fx.max() - fx.min() + 1),
        'faceH': int(fy.max() - fy.min() + 1),
        'facePctCanvas': round(100.0 * (fx.max() - fx.min() + 1) / 503, 1),
    }


def gap_table(face_pct_canvas, widths):
    out = {}
    for name, ws in widths.items():
        n = len(ws)
        gap = (ROW_W - sum(ws)) / (n - 1) if n > 1 else 0.0
        w = ws[1] if name in ('q', 'a', 'z') else ws[0]
        face = face_pct_canvas / 100.0 * w
        pitch = w + gap
        out[name] = {
            'sumW': round(sum(ws), 2),
            'gapVp': round(gap, 2),
            'pitchVp': round(pitch, 2),
            'capPctPitch': round(100.0 * face / pitch, 1),
            'gapPctPitch': round(100.0 * (1.0 - face / pitch), 1),
        }
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--dir', default=str(DEFAULT_DIR))
    ap.add_argument('--json', default='')
    ap.add_argument('--lum-th', type=float, default=180.0)
    args = ap.parse_args()
    d = Path(args.dir)
    result = {'dir': str(d), 'machines': {}}
    for m in MACHINES:
        p = d / f'cap3d-{m}-matte.png'
        im, rgb, al = load(p)
        sil, x0, y0, x1, y1 = silhouette(al)
        rec = {
            'file': p.name, 'canvas': list(im.size),
            'silW': int(x1 - x0 + 1), 'silH': int(y1 - y0 + 1),
            'silWPctCanvas': round(100.0 * (x1 - x0 + 1) / im.size[0], 1),
            'silHPctCanvas': round(100.0 * (y1 - y0 + 1) / im.size[1], 1),
        }
        if m in ROUND:
            rec.update(round_metrics(rgb, sil, y0, y1))
        else:
            rec.update(square_metrics(rgb, sil, args.lum_th))
            rec['gapBefore'] = gap_table(rec['facePctCanvas'], ROWS['before'])
            rec['gapAfter'] = gap_table(rec['facePctCanvas'], ROWS['after'])
        result['machines'][m] = rec
    text = json.dumps(result, ensure_ascii=False, indent=2)
    print(text)
    if args.json:
        Path(args.json).write_text(text + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
