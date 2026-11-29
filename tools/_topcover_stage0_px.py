"""阶段 0 像素量测：strikeX 对账 / 纸左缘 / 色带条 y / 螺丝可见性。

用法：python -I tools/_topcover_stage0_px.py <png> <device> <out.txt>
device: tablet|phone（决定 px/vp 与已知几何）
"""
import os
import sys
from PIL import Image

DENSITY = {'tablet': 2.375, 'phone': 3.375}   # px per vp（win px / stage vp）


def runs(vals, cond, minlen=1):
    out = []
    start = -1
    for i, v in enumerate(vals):
        ok = cond(v)
        if ok and start < 0:
            start = i
        elif not ok and start >= 0:
            if i - start >= minlen:
                out.append((start, i - 1))
            start = -1
    if start >= 0 and len(vals) - start >= minlen:
        out.append((start, len(vals) - 1))
    return out


def main():
    png, device, out = sys.argv[1], sys.argv[2], sys.argv[3]
    d = DENSITY[device]
    im = Image.open(png).convert('RGB')
    W, H = im.size
    px = im.load()
    lines = []
    def P(*a):
        s = ' '.join(str(x) for x in a)
        print(s)
        lines.append(s)

    P('# image', png, W, H, 'density', d)

    # 1) 纸矩形：逐行统计奶油纸色像素数（纸 R>G>B；机身绿/灰不满足 R>G+8）
    def cream(c):
        return c[0] > 160 and c[0] > c[1] + 8 and c[1] >= c[2]

    paper_rows = []
    for y in range(H):
        n = 0
        for x in range(0, W, 2):
            if cream(px[x, y]):
                n += 1
        paper_rows.append(n)
    pruns = runs(paper_rows, lambda n: n > W * 0.22, minlen=60)
    # 合并被纸面折痕/纹理暗纹打断的相邻行段（间隔 ≤60px 视为同一张纸）
    merged = []
    for a, b2 in pruns:
        if merged and a - merged[-1][1] <= 60:
            merged[-1] = (merged[-1][0], b2)
        else:
            merged.append((a, b2))
    P('# paper rows vruns(px)=', pruns, 'merged=', merged)
    b = None
    if merged:
        vb = max(merged, key=lambda r: r[1] - r[0])
        P('# paper top/bottom px=', vb, 'vp=', round(vb[0] / d, 2), round((vb[1] + 1) / d, 2))
        # 取「最长单段奶油连续段」最大的行，避开拉链珠等纸外米色件
        best_row = -1
        best_run = (0, 0)
        for y in range(vb[0], vb[1] + 1):
            segs = runs([1 if cream(px[x, y]) else 0 for x in range(W)], lambda v: v == 1, minlen=200)
            if segs:
                s = max(segs, key=lambda r: r[1] - r[0])
                if s[1] - s[0] > best_run[1] - best_run[0]:
                    best_run = s
                    best_row = y
        if best_row >= 0:
            b = best_run
            P('# paper left/right at y=%d px=' % best_row, b, 'vp=', round(b[0] / d, 2), round((b[1] + 1) / d, 2))

    # 2) 纸内文本行带（暗像素）——只扫纸矩形内
    x0, x1 = (b[0] + 12, b[1] - 12) if b else (0, W - 1)
    ytop, ybot = (vb[0] + 4, vb[1] - 4) if pruns else (0, H - 1)
    dark_rows = []
    for y in range(ytop, ybot + 1):
        n = 0
        for x in range(x0, x1, 2):
            r, g, bl = px[x, y]
            if r < 95 and g < 95 and bl < 95:
                n += 1
        dark_rows.append(n)
    bands = runs(dark_rows, lambda n: n >= 2, minlen=3)
    bands = [(a + ytop, b + ytop) for a, b in bands]
    P('# text bands (y0,y1,h) px:', [(a, b, b - a + 1) for a, b in bands])

    # 3) 最后一条文本带 → 字符连通列
    if bands:
        y0, y1 = bands[-1]
        colhit = []
        for x in range(x0, x1):
            n = 0
            for y in range(y0, y1 + 1):
                r, g, bl = px[x, y]
                if r < 95 and g < 95 and bl < 95:
                    n += 1
            colhit.append(1 if n >= 1 else 0)
        comps = runs(colhit, lambda v: v == 1, minlen=1)
        glyphs = [(x0 + a, x0 + b) for a, b in comps]
        P('# last band y=%d..%d components(px)=' % (y0, y1), glyphs)
        P('# components vp(left,right,w):', [(round(a / d, 2), round((b + 1) / d, 2), round((b + 1 - a) / d, 2)) for a, b in glyphs])

    # 4) 色带条：红色像素行（纸区底部）
    red_rows = []
    for y in range(H):
        n = 0
        for x in range(W // 4, 3 * W // 4, 3):
            r, g, bl = px[x, y]
            if r > 110 and r > g + 35 and r > bl + 35:
                n += 1
        red_rows.append(n)
    rbands = runs(red_rows, lambda n: n >= 10, minlen=2)
    P('# red ribbon bands (y0,y1,h,maxcount) px:', [(a, b, b - a + 1, max(red_rows[a:b + 1])) for a, b in rbands])
    P('# red ribbon vp:', [(round(a / d, 2), round((b + 1) / d, 2)) for a, b in rbands])

    # 5) 螺丝采样：Lid26 4 颗（cx=24/338, cy=390/470，乘 sx/sy）
    sx = {'tablet': 673.7 / 362.7, 'phone': 1.0}[device]
    sy = {'tablet': 1077.9 / 822.5, 'phone': 1.0}[device]
    P('# screw sampling sx=%.4f sy=%.4f' % (sx, sy))
    for cy in (390, 470):
        for cx in (24, 338):
            X = int(round(cx * sx * d))
            Y = int(round(cy * sy * d))
            if 0 <= X < W and 0 <= Y < H:
                s = [0, 0, 0]
                n = 0
                for yy in range(max(0, Y - 5), min(H, Y + 6)):
                    for xx in range(max(0, X - 5), min(W, X + 6)):
                        r, g, bl = px[xx, yy]
                        s[0] += r; s[1] += g; s[2] += bl; n += 1
                ref = [0, 0, 0]
                m = 0
                for yy in range(max(0, Y - 5), min(H, Y + 6)):
                    for xx in range(max(0, X + 20), min(W, X + 31)):
                        r, g, bl = px[xx, yy]
                        ref[0] += r; ref[1] += g; ref[2] += bl; m += 1
                P('# screw (%d,%d)px vp(%s,%s) meanRGB=(%d,%d,%d) ref+20px=(%d,%d,%d)' % (
                    X, Y, cx, cy, s[0] // n, s[1] // n, s[2] // n, ref[0] // m, ref[1] // m, ref[2] // m))

    # 6) 指针灰线（#8f8f92）在纸内：找灰色竖线列
    grey_cols = {}
    for y in range(ytop, ybot + 1):
        for x in range(x0, x1):
            r, g, bl = px[x, y]
            if abs(r - g) < 8 and abs(g - bl) < 8 and 120 < r < 180:
                grey_cols.setdefault(x, 0)
                grey_cols[x] += 1
    tall = sorted([(x, n) for x, n in grey_cols.items() if n >= 10])
    P('# grey tall columns in paper (x,count):', tall)

    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')
    print('# wrote', out)


if __name__ == '__main__':
    main()
