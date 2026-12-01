# -*- coding: utf-8 -*-
"""2020s 素材缺口批：证据拼图（铭牌五机 / 主题页 2020s 两卡 A/B）。

用法：python -I tools/_2020s_gap_montage.py tablet|phone
输出：
  docs/evidence/audit/2020s-gap-nameplates-<dev>-B.png
  docs/evidence/audit/2020s-gap-theme-parts-2020s-<dev>-AB.png
"""
import json
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']

st = json.load(open(os.path.join(EVID, '2020s-gap-shots-state-%s.json' % DEV), encoding='utf-8'))
gate = json.load(open(os.path.join(EVID, '2020s-gap-gate-%s.json' % DEV), encoding='utf-8'))

# ---- 铭牌五机拼图：按 A/B 差异并集扩边裁切 ----
bb = gate['typing_nameplate_union_bbox']
x0, y0, x1, y1 = bb
pad_x, pad_y = 90, 55
crop = (max(0, x0 - pad_x), max(0, y0 - pad_y), x1 + pad_x, y1 + pad_y)
w, h = crop[2] - crop[0], crop[3] - crop[1]
canvas = Image.new('RGB', (w, h * len(MACHINES)), (18, 18, 18))
draw = ImageDraw.Draw(canvas)
for i, m in enumerate(MACHINES):
    im = Image.open(os.path.join(SHOTS, st['bTyping'][m]['shot'])).crop(crop)
    canvas.paste(im, (0, i * h))
    draw.text((4, i * h + 4), m, fill=(255, 235, 120))
out1 = os.path.join(EVID, '2020s-gap-nameplates-%s-B.png' % DEV)
canvas.save(out1)
print('[out]', out1, canvas.size)

# ---- 主题页 2020s 两卡 A/B 拼图 ----
boxes = gate['theme']['2020s']['clusters_over30']
boxes = sorted(boxes, key=lambda b: b[1])
tiles = []
for b in boxes:
    bx0, by0, bx1, by1 = b
    pad = 16
    c = (max(0, bx0 - pad), max(0, by0 - pad), bx1 + pad, by1 + pad)
    a = Image.open(os.path.join(SHOTS, st['aThemeParts']['2020s'])).crop(c)
    bb2 = Image.open(os.path.join(SHOTS, st['bThemeParts']['2020s'])).crop(c)
    tiles.append((c, a, bb2))
cw = max(t[1].size[0] for t in tiles) * 2 + 12
ch = sum(max(t[1].size[1], t[2].size[1]) for t in tiles) + 12 * len(tiles) + 24
canvas2 = Image.new('RGB', (cw, ch), (18, 18, 18))
draw2 = ImageDraw.Draw(canvas2)
y = 24
for i, (c, a, bb2) in enumerate(tiles):
    canvas2.paste(a, (0, y))
    canvas2.paste(bb2, (max(t[1].size[0] for t in tiles) + 12, y))
    draw2.text((4, y - 18), 'A (改动前)' if i == 0 else 'A (改动前)', fill=(255, 235, 120))
    draw2.text((max(t[1].size[0] for t in tiles) + 16, y - 18), 'B (本批)', fill=(255, 235, 120))
    y += max(a.size[1], bb2.size[1]) + 12
out2 = os.path.join(EVID, '2020s-gap-theme-parts-2020s-%s-AB.png' % DEV)
canvas2.save(out2)
print('[out]', out2, canvas2.size)
