#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""keycap-shape-sample-sheet.py — 键帽形体修正批样品对照图（2026-12-02）。

输入目录需有：cap3d-<machine>-before.png（改动前）与 cap3d-<machine>-matte.png（样品）。
输出：sample-<machine>-sheet.png（单机：原尺寸前后 + 平板/手机实际键距行模拟）
      sample-comparison.png（1930s／1960s 两机总览）

行模拟口径与 KeyGrid 一致：
  · 平板 px/vp=1600/673.7，kx=673.7/362.7；手机 px/vp=1224/362.7，kx=1。
  · before：Q 行键宽 22.4vp、Tab 33.6vp、gap 5.34vp、字母 12fp；
    after：Q 行键宽 23.3vp、Tab 35.0vp、gap 4.31vp、字母 13×kx fp（特殊键 7×kx）。
  · 键帽图按 p.w × 27.6×kx 拉伸贴入（与 ImageFit.Fill 同）。
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / 'entry/src/main/resources/rawfile/font/CourierPrime-Regular.ttf'
BG = (26, 22, 19)
LABEL = (235, 228, 214)


def render_row(machine, cap_path, device, new, n=6):
    pxvp = 1600 / 673.7 if device == 'tablet' else 1224 / 362.7
    kx = 673.7 / 362.7 if device == 'tablet' else 1.0
    slot_w = (23.3 if new else 22.4) * kx
    pitch = ((23.3 + 4.31) if new else (22.4 + 5.34)) * kx
    H = int(34.5 * kx * pxvp) + 30
    W = int(pitch * (n - 1) * pxvp + slot_w * pxvp + 40)
    canvas = Image.new('RGB', (W, H), BG)
    x = 20.0
    big = ImageFont.truetype(str(FONT), int(round((13 * kx if new else 12) * pxvp)))
    small = ImageFont.truetype(str(FONT), int(round((7 * kx if new else 7) * pxvp)))
    draw = ImageDraw.Draw(canvas)
    labels = ['TAB', 'Q', 'W', 'E', 'R', 'T']
    tcy = {'1930s': 233, '1960s': 196}[machine]
    for i in range(n):
        wpx = int(slot_w * pxvp)
        hpx = int(27.6 * kx * pxvp)
        img = Image.open(cap_path).convert('RGBA').resize((wpx, hpx), Image.LANCZOS)
        canvas.paste(img, (int(x), 15), img)
        fy = int(15 + tcy / 512 * hpx)
        draw.text((int(x + wpx / 2), fy), labels[i], font=(small if i == 0 else big), fill=(24, 24, 24), anchor='mm')
        x += pitch * pxvp
    return canvas


def labeled(img, title, font, color=LABEL):
    pad = 8
    out = Image.new('RGB', (img.width, img.height + 34), (40, 40, 40))
    out.paste(img, (0, 34))
    d = ImageDraw.Draw(out)
    d.text((pad, 8), title, font=font, fill=color)
    return out


def machine_sheet(machine, sample_dir, title_font, small_font):
    before = Image.open(sample_dir / f'cap3d-{machine}-before.png').convert('RGBA')
    after = Image.open(sample_dir / f'cap3d-{machine}-matte.png').convert('RGBA')

    def bg(img):
        b = Image.new('RGBA', img.size, (60, 60, 60, 255))
        b.alpha_composite(img)
        return b.convert('RGB')

    left1 = labeled(bg(before), 'BEFORE  asset 503x512', small_font)
    left2 = labeled(bg(after), 'AFTER  asset 503x512', small_font)
    rows = []
    for device, dev_label in [('tablet', 'TABLET ROW'), ('phone', 'PHONE ROW')]:
        b = render_row(machine, sample_dir / f'cap3d-{machine}-before.png', device, False)
        a = render_row(machine, sample_dir / f'cap3d-{machine}-matte.png', device, True)
        rows.append(labeled(b, dev_label + '  BEFORE', small_font))
        rows.append(labeled(a, dev_label + '  AFTER', small_font))
    lw = left1.width + left2.width + 12
    rw = max(r.width for r in rows)
    top = 46
    H = max(left1.height, sum(r.height for r in rows) + 10) + top
    canvas = Image.new('RGB', (lw + rw + 20, H), (16, 16, 16))
    d = ImageDraw.Draw(canvas)
    d.text((10, 10), f'{machine} — keycap shape sample', font=title_font, fill=(255, 255, 255))
    canvas.paste(left1, (10, top))
    canvas.paste(left2, (10 + left1.width + 8, top))
    y = top
    for r in rows:
        canvas.paste(r, (lw + 10, y))
        y += r.height + 6
    return canvas


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--dir', default=str(ROOT / 'docs/evidence/audit/keycap-shape-sample'))
    args = ap.parse_args()
    d = Path(args.dir)
    title_font = ImageFont.truetype(str(ROOT / 'entry/src/main/resources/rawfile/font/NotoSerifSC-wght.ttf'), 30)
    small_font = ImageFont.truetype(str(ROOT / 'entry/src/main/resources/rawfile/font/NotoSerifSC-wght.ttf'), 18)
    sheets = []
    for m in ['1930s', '1960s']:
        s = machine_sheet(m, d, title_font, small_font)
        s.save(d / f'sample-{m}-sheet.png')
        sheets.append(s)
    W = max(s.width for s in sheets)
    H = sum(s.height for s in sheets) + 20
    comp = Image.new('RGB', (W, H), (8, 8, 8))
    y = 0
    for s in sheets:
        comp.paste(s, (0, y))
        y += s.height + 20
    comp.save(d / 'sample-comparison.png')
    print('wrote', d)


if __name__ == '__main__':
    main()
