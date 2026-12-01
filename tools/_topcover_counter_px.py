"""顶盖计数器右移批：双机五机型像素验收。

对 docs/evidence/audit/topcover-counter-<dev>-state.json 里的每机型 A 图检查：
  ① 计数器左缘与中央半椭圆凹槽右缘无交叠：
     - 屏幕边缘检测（y=0.25/0.28/0.30H 三行，窄窗 0.780–0.794W）测得左缘应 ≈0.790W；
     - 左缘必须 > 凹槽极右点 0.775W（render_panel 椭圆 50%W+27.5%W）+0.008W 余量；
     - 凹槽与计数器之间 x 0.775–0.787W、y 0.25–0.30H 的屏幕像素须与面板 PNG 同分数
       一致（max 通道差 ≤12）——证明该带是裸面板，计数器未压到凹槽。
  ② 计数器右缘在盖板内：右缘测得 ≈0.960W 且 ≤0.972W（盖板外沿 98%、镀铬环内沿 ≈97.4%）；
     x 0.966–0.972W 带须与面板 PNG 一致（≤12）。
  ③ 无其他件移位：顶盖区（去计数器带）与滚花轮区 vs 上一批同机型实拍（4340–4351）
     mean<0.5 且 >30 像素占比 ≤0.01%；铭牌/拨片取样中位差 ≤6；红线顶带同上判据。

用法：python -I tools/_topcover_counter_px.py [all|tablet|phone]
输出：docs/evidence/audit/topcover-counter-pixels-<dev>.txt
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
RAW = os.path.join(ROOT, 'entry', 'src', 'main', 'resources', 'rawfile', 'ui-parts')

MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
OLD_NUM = {
    'tablet': {'1920s': 4340, '1930s': 4342, '1950s': 4343, '1960s': 4344, '2020s': 4345},
    'phone': {'1920s': 4346, '1930s': 4348, '1950s': 4349, '1960s': 4350, '2020s': 4351},
}
OLD_NAME = '%d_topcover_recolor_%s_%s%s.png'  # num, machine, dev, '_a' if 1920s
OLD_LEFT = 0.760
OLD_RIGHT = 0.930
NEW_LEFT = 0.790
NEW_RIGHT = 0.960
EDGE_TOL = 0.005
GROOVE_MAX = 0.775
PANEL_OUTER = 0.980
BAND_TOL = 12
DIFF_MEAN_MAX = 0.5
DIFF_PCT_MAX = 0.01  # percent of pixels with max channel diff > 30

OUT = []


def say(s=''):
    print(s)
    OUT.append(s)


def lum(a):
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def edge_frac(row, x0, x1, W, bx0):
    seg = row[x0:x1]
    g = np.abs(seg[2:] - seg[:-2])
    i = int(np.argmax(g))
    return (x0 + i + 1 - bx0) / W, float(g.max())


def med(a):
    return np.median(a.reshape(-1, 3), axis=0)


def crop(im, b, fx0, fy0, fx1, fy1):
    W = b[2] - b[0]
    H = b[3] - b[1]
    return im[int(b[1] + fy0 * H):max(int(b[1] + fy0 * H) + 1, int(b[1] + fy1 * H)),
              int(b[0] + fx0 * W):max(int(b[0] + fx0 * W) + 1, int(b[0] + fx1 * W))]


def asset_crop(asset, fx0, fy0, fx1, fy1):
    H, W, _ = asset.shape
    return asset[int(fy0 * H):max(int(fy0 * H) + 1, int(fy1 * H)),
                 int(fx0 * W):max(int(fx0 * W) + 1, int(fx1 * W))]


def old_shot_path(dev, machine):
    suffix = '_a' if machine == '1920s' else ''
    name = OLD_NAME % (OLD_NUM[dev][machine], machine, dev, suffix)
    return os.path.join(SHOTS, name)


def diff_stats(a, c):
    d = np.abs(a - c).max(axis=2)
    return float(d.mean()), int(d.max()), 100.0 * float((d > 30).mean())


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else 'all'
    devs = ['tablet', 'phone'] if which == 'all' else [which]
    for dev in devs:
        suffix = '-wide' if dev == 'tablet' else ''
        with open(os.path.join(EVID, 'topcover-counter-%s-state.json' % dev), encoding='utf-8') as f:
            states = json.load(f)
        say('=== %s ===' % dev)
        passes = 0
        fails = 0
        for st in states:
            m = st['machine']
            b = tuple(st['topcover'])
            W = b[2] - b[0]
            H = b[3] - b[1]
            im = np.array(Image.open(st['shot']).convert('RGB')).astype(float)
            panel = np.array(Image.open(os.path.join(
                RAW, 'topcover-panel-%s-v1%s.png' % (m, suffix))).convert('RGB')).astype(float)
            L = lum(im)
            say('[%s] topcover=%s W=%d H=%d' % (m, b, W, H))

            # ---- ① 左缘
            lefts = []
            for fy in (0.25, 0.28, 0.30):
                y = int(b[1] + fy * H)
                fx, g = edge_frac(L[y, :], int(b[0] + 0.780 * W), int(b[0] + 0.794 * W), W, b[0])
                lefts.append(fx)
                ok_pos = abs(fx - NEW_LEFT) <= EDGE_TOL
                ok_gap = fx >= GROOVE_MAX + 0.008
                ok = ok_pos and ok_gap
                passes += 1 if ok else 0
                fails += 0 if ok else 1
                say('  left y=%.2fH x=%.4f (grad %.0f) target %.4f±%.3f, >%.3f  %s' %
                    (fy, fx, g, NEW_LEFT, EDGE_TOL, GROOVE_MAX + 0.008, 'PASS' if ok else 'FAIL'))
            # 裸面板带：凹槽极右点与计数器之间
            scr = med(crop(im, b, 0.775, 0.25, 0.787, 0.30))
            ast = med(asset_crop(panel, 0.775, 0.25, 0.787, 0.30))
            d = int(np.abs(scr - ast).max())
            ok = d <= BAND_TOL
            passes += 1 if ok else 0
            fails += 0 if ok else 1
            say('  gap band 0.775-0.787W screen=%s panel=%s maxdiff=%d %s' %
                (tuple(int(v) for v in scr), tuple(int(v) for v in ast), d, 'PASS' if ok else 'FAIL'))

            # ---- ② 右缘
            for fy in (0.25, 0.28, 0.30):
                y = int(b[1] + fy * H)
                fx, g = edge_frac(L[y, :], int(b[0] + 0.955 * W), int(b[0] + 0.970 * W), W, b[0])
                ok_pos = abs(fx - NEW_RIGHT) <= EDGE_TOL
                ok_in = fx <= PANEL_OUTER - 0.008
                ok = ok_pos and ok_in
                passes += 1 if ok else 0
                fails += 0 if ok else 1
                say('  right y=%.2fH x=%.4f (grad %.0f) target %.4f±%.3f, <=%.3f  %s' %
                    (fy, fx, g, NEW_RIGHT, EDGE_TOL, PANEL_OUTER - 0.008, 'PASS' if ok else 'FAIL'))
            scr = med(crop(im, b, 0.966, 0.25, 0.972, 0.30))
            ast = med(asset_crop(panel, 0.966, 0.25, 0.972, 0.30))
            d = int(np.abs(scr - ast).max())
            ok = d <= BAND_TOL
            passes += 1 if ok else 0
            fails += 0 if ok else 1
            say('  right band 0.966-0.972W screen=%s panel=%s maxdiff=%d %s' %
                (tuple(int(v) for v in scr), tuple(int(v) for v in ast), d, 'PASS' if ok else 'FAIL'))

            # ---- ③ 其他件未动（vs 上一批同机型实拍）
            old = np.array(Image.open(old_shot_path(dev, m)).convert('RGB')).astype(float)
            y0, y1 = int(b[1] + 0.10 * H), int(b[1] + 0.45 * H)
            x0, x1 = int(b[0] + 0.74 * W), int(b[0] + 0.98 * W)
            dd = np.abs(im[y0:y1, :, :] - old[y0:y1, :, :]).max(axis=2)
            # 去计数器带：把 x0..x1 列置 0 后再统计其余顶盖像素
            dd[:, x0:x1] = 0.0
            mean = float(dd.mean())
            mx = int(dd.max())
            pct = 100.0 * float((dd > 30).mean())
            ok = mean < DIFF_MEAN_MAX and pct <= DIFF_PCT_MAX
            passes += 1 if ok else 0
            fails += 0 if ok else 1
            say('  cover-others vs old: mean=%.3f max=%d pct>30=%.4f%% %s' %
                (mean, mx, pct, 'PASS' if ok else 'FAIL'))
            # 滚花轮区
            wb = tuple(st['wheel'])
            dd = np.abs(im[wb[1]:wb[3], wb[0]:wb[2], :] - old[wb[1]:wb[3], wb[0]:wb[2], :]).max(axis=2)
            mean = float(dd.mean())
            pct = 100.0 * float((dd > 30).mean())
            ok = mean < DIFF_MEAN_MAX and pct <= DIFF_PCT_MAX
            passes += 1 if ok else 0
            fails += 0 if ok else 1
            say('  wheel region vs old: mean=%.3f max=%d pct>30=%.4f%% %s' %
                (mean, int(dd.max()), pct, 'PASS' if ok else 'FAIL'))
            # 铭牌 / 拨片取样
            for name, fx0, fy0, fx1, fy1 in (
                    ('nameplate', 0.395, 0.53, 0.45, 0.58),
                    ('dial_frame', 0.0815, 0.26, 0.0885, 0.44)):
                s1 = med(crop(im, b, fx0, fy0, fx1, fy1))
                s0 = med(crop(old, b, fx0, fy0, fx1, fy1))
                d = int(np.abs(s1 - s0).max())
                ok = d <= 6
                passes += 1 if ok else 0
                fails += 0 if ok else 1
                say('  %-10s new=%s old=%s maxdiff=%d %s' %
                    (name, tuple(int(v) for v in s1), tuple(int(v) for v in s0), d,
                     'PASS' if ok else 'FAIL'))
            # 红线顶带
            y0, y1 = int(b[1]), int(b[1] + 0.05 * H)
            dd = np.abs(im[y0:y1, :, :] - old[y0:y1, :, :]).max(axis=2)
            mean = float(dd.mean())
            pct = 100.0 * float((dd > 30).mean())
            ok = mean < DIFF_MEAN_MAX and pct <= DIFF_PCT_MAX
            passes += 1 if ok else 0
            fails += 0 if ok else 1
            say('  ribbon top band vs old: mean=%.3f max=%d pct>30=%.4f%% %s' %
                (mean, int(dd.max()), pct, 'PASS' if ok else 'FAIL'))
        say('RESULT %d PASS / %d FAIL' % (passes, fails))
        out = os.path.join(EVID, 'topcover-counter-pixels-%s.txt' % dev)
        with open(out, 'w', encoding='utf-8') as f:
            f.write('\n'.join(OUT) + '\n')
        OUT.clear()
        print('written', out)


if __name__ == '__main__':
    main()
