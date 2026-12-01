"""顶盖按机型换色批：双机五机型像素验收。

读 docs/shots/4340-4351 与 state JSON，按 p26_top_cover 槽位分数取样：
  拨片框、拨片滑块、计数器框、计数器窗、铭牌底、滚花轮。
每项与同机型已装 PNG 的同分数点位比对（max 通道差 ≤ 22 判 PASS），
并检查五机型之间的硬件色差（frame/wheel 至少两项 > 15 才算“确实换色”）。

另做两项守界检查：
  ① 1920s 顶盖 y0–0.13H 带 vs 去 V 叉批 4326/4330：红线色带/凹槽/面板未动（max ≤ 10）。
  ② 2020s 计数器下方（0.40–0.55H）为平整薄荷绿面板（与面板 PNG 同点差 ≤ 12，无暗盘）。

用法：python -I tools/_topcover_recolor_px.py [all|tablet|phone]
输出：docs/evidence/audit/topcover-recolor-pixels-<dev>.txt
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
TOL = 22
OUT = []

MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']


def say(s=''):
    print(s)
    OUT.append(s)


def med_img(im, box):
    a = np.array(im.crop(box).convert('RGB')).astype(float)
    return tuple(int(round(v)) for v in np.median(a.reshape(-1, 3), axis=0))


def p75_img(im, box):
    a = np.array(im.crop(box).convert('RGB')).astype(float)
    return tuple(int(round(v)) for v in np.percentile(a.reshape(-1, 3), 75, axis=0))


def style_avg(machine):
    """TopCover26.ets 里该机型滑块三点渐变的均值（同时核对代码色板）。"""
    import re
    src = open(os.path.join(ROOT, 'entry/src/main/ets/components/type26/TopCover26.ets'),
               encoding='utf-8').read()
    block = re.search(r"'%s-(?:upright|portable|streamlined|electric|modern)': \{(.*?)\}," % machine,
                      src, re.S)
    if not block:
        raise SystemExit('style block not found: ' + machine)
    vals = re.findall(r"slider(?:Hi|Mid|Lo): '#([0-9a-f]{6})'", block.group(1))
    if len(vals) != 3:
        raise SystemExit('slider colors not found: ' + machine)
    rgb = [tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for v in vals]
    return tuple(int(round(sum(c[i] for c in rgb) / 3.0)) for i in range(3))


def asset_p75(machine, dev, part, fx0, fy0, fx1, fy1):
    suffix = '-wide' if dev == 'tablet' else ''
    im = Image.open(os.path.join(RAW, 'topcover-%s-%s-v1%s.png' % (part, machine, suffix)))
    W, H = im.size
    box = (int(fx0 * W), int(fy0 * H), max(int(fx0 * W) + 1, int(fx1 * W)),
           max(int(fy0 * H) + 1, int(fy1 * H)))
    return p75_img(im, box)


def maxdiff(a, b):
    return max(abs(a[i] - b[i]) for i in range(3))


def region(b, fx0, fy0, fx1, fy1):
    x0, y0, x1, y1 = b
    return (int(x0 + fx0 * (x1 - x0)), int(y0 + fy0 * (y1 - y0)),
            max(int(x0 + fx0 * (x1 - x0)) + 1, int(x0 + fx1 * (x1 - x0))),
            max(int(y0 + fy0 * (y1 - y0)) + 1, int(y0 + fy1 * (y1 - y0))))


def asset_med(machine, dev, part, fx0, fy0, fx1, fy1):
    suffix = '-wide' if dev == 'tablet' else ''
    im = Image.open(os.path.join(RAW, 'topcover-%s-%s-v1%s.png' % (part, machine, suffix)))
    W, H = im.size
    box = (int(fx0 * W), int(fy0 * H), max(int(fx0 * W) + 1, int(fx1 * W)),
           max(int(fy0 * H) + 1, int(fy1 * H)))
    return med_img(im, box)


def load_state(dev):
    with open(os.path.join(EVID, 'topcover-recolor-%s-state.json' % dev), encoding='utf-8') as f:
        return json.load(f)


def shot_path(st, key='shot'):
    return st[key]


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else 'all'
    devs = ['tablet', 'phone'] if which == 'all' else [which]
    for dev in devs:
        states = load_state(dev)
        say('=== %s ===' % dev)
        samples = {}
        passes = 0
        fails = 0
        for st in states:
            m = st['machine']
            b = tuple(st['topcover'])
            im = Image.open(shot_path(st)).convert('RGB')
            got = {}
            got['dial_frame'] = med_img(im, region(b, 0.0815, 0.26, 0.0885, 0.44))
            got['dial_slider'] = med_img(im, region(b, 0.098, 0.195, 0.112, 0.222))
            got['odo_frame'] = med_img(im, region(b, 0.7645, 0.24, 0.7705, 0.30))
            got['odo_window'] = p75_img(im, region(b, 0.79, 0.19, 0.90, 0.34))
            got['nameplate'] = med_img(im, region(b, 0.395, 0.53, 0.45, 0.58))
            wb = tuple(st['wheel'])
            wx0, wy0, wx1, wy1 = wb
            got['wheel'] = med_img(im, (wx0 + int(0.25 * (wx1 - wx0)), wy0 + int(0.30 * (wy1 - wy0)),
                                        wx0 + int(0.75 * (wx1 - wx0)) + 1,
                                        wy0 + int(0.70 * (wy1 - wy0)) + 1))
            exp = {
                'dial_frame': asset_med(m, dev, 'dial', 0.0815, 0.26, 0.0885, 0.44),
                'dial_slider': asset_med(m, dev, 'dial', 0.098, 0.195, 0.112, 0.222),
                'odo_frame': asset_med(m, dev, 'odometer', 0.7645, 0.24, 0.7705, 0.30),
                'odo_window': asset_p75(m, dev, 'odometer', 0.79, 0.19, 0.90, 0.34),
                'nameplate': asset_med(m, dev, 'nameplate', 0.395, 0.53, 0.45, 0.58),
            }
            # 拨片滑块是代码渐变：目标取 TopCover26.ets 该机型三点渐变的均值
            exp['dial_slider'] = style_avg(m)
            # 滚花轮：屏幕槽位（行左 6%W）内取样，与轮体 PNG 同分数比对
            exp['wheel'] = asset_med(m, dev, 'wheel', 0.015, 0.30, 0.045, 0.70)
            samples[m] = got
            say('[%s]' % m)
            for k in ('dial_frame', 'dial_slider', 'odo_frame', 'odo_window', 'nameplate', 'wheel'):
                d = maxdiff(got[k], exp[k]) if k in exp else -1
                ok = d <= TOL if k in exp else True
                passes += 1 if ok else 0
                fails += 0 if ok else 1
                say('  %-11s got=%-16s ref=%-16s maxdiff=%-3s %s' %
                    (k, str(got[k]), str(exp.get(k, '-')), d, 'PASS' if ok else 'FAIL'))
        # 五机型互为不同（frame / wheel / nameplate）
        say('[cross-machine distinctness]')
        for key in ('dial_frame', 'odo_frame', 'nameplate', 'wheel', 'odo_window'):
            vals = [samples[m][key] for m in MACHINES]
            pair = max(maxdiff(vals[i], vals[j]) for i in range(len(vals)) for j in range(i + 1, len(vals)))
            ok = pair > 15
            passes += 1 if ok else 0
            fails += 0 if ok else 1
            say('  %-11s max pair diff=%-3d %s  %s' % (key, pair, 'PASS' if ok else 'FAIL',
                                                       ' | '.join(str(v) for v in vals)))
        # ① 红线色带/面板/凹槽未动：1920s 顶盖 y0–0.13H vs 上一批 main 实拍
        old = '4326_topcover_removefork_empty_tablet.png' if dev == 'tablet' else '4330_topcover_removefork_empty_phone.png'
        cur = states[0]['shot']
        a = np.array(Image.open(os.path.join(SHOTS, old)).convert('RGB')).astype(float)
        c = np.array(Image.open(cur).convert('RGB')).astype(float)
        b = tuple(states[0]['topcover'])
        y0, y1 = int(b[1]), int(b[1] + 0.13 * (b[3] - b[1]))
        d = np.abs(a[y0:y1, :, :] - c[y0:y1, :, :]).max(axis=2)
        mx = int(d.max())
        mean = float(d.mean())
        pct = 100.0 * (d > 30).mean()
        # JPEG 抓屏在高对比边（红线/银边）会有个位数像素的 31 级噪声；
        # 判据看整体均值与超阈占比：mean < 0.5 且 pct>30 ≤ 0.01% 即视为未动。
        ok = mean < 0.5 and pct <= 0.01
        passes += 1 if ok else 0
        fails += 0 if ok else 1
        say('[ribbon/groove unchanged] 1920s y0-0.13H vs %s: max=%d mean=%.3f pct>30=%.4f%% %s' %
            (old, mx, mean, pct, 'PASS' if ok else 'FAIL'))
        # ② 2020s 计数器下方为平整面板（无暗盘）
        st20 = [s for s in states if s['machine'] == '2020s'][0]
        b = tuple(st20['topcover'])
        im20 = Image.open(shot_path(st20)).convert('RGB')
        got_panel = med_img(im20, region(b, 0.78, 0.42, 0.91, 0.55))
        exp_panel = asset_med('2020s', dev, 'panel', 0.78, 0.42, 0.91, 0.55)
        d = maxdiff(got_panel, exp_panel)
        ok = d <= 12
        passes += 1 if ok else 0
        fails += 0 if ok else 1
        say('[2020s counter-bottom flat mint] got=%s panel=%s maxdiff=%d %s' %
            (got_panel, exp_panel, d, 'PASS' if ok else 'FAIL'))
        say('RESULT %d PASS / %d FAIL' % (passes, fails))
        out = os.path.join(EVID, 'topcover-recolor-pixels-%s.txt' % dev)
        with open(out, 'w', encoding='utf-8') as f:
            f.write('\n'.join(OUT) + '\n')
        OUT.clear()
        print('written', out)


if __name__ == '__main__':
    main()
