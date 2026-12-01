"""顶盖优化批：双机像素验收（凹槽两缘 / 叉心 / 墨色三色 / 计数滚动 / 轮位 / 门图）。

用法：python -I tools/_topcover_opt_px.py tablet|phone
输出：docs/evidence/audit/topcover-opt-pixels-<dev>.txt
判据全部由资产分数与 Index 公式换算，不靠肉眼估；容差写明。
"""
import glob
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')

DEVS = {
    'tablet': dict(
        W=1600, H=2560, dens=2.375, Wvp=673.7, Hvp=145.7,
        slot=(0, 936, 1600, 1282), panel_top=954.0, forkX_vp=180.81,
        wheel_slot=(324, 420, 1282, 1441), func_row_x=324,
        canvas_h=318, row_h_px=159,
        gateA=4298, gateB=4299, baseline='3578_1920s_gate_tablet.png',
        counts={4273: '0003', 4274: '0009', 4275: '0010'},
        ink={4278: 'black', 4279: 'blue', 4280: 'red'},
        ink_region=(200, 470, 1400, 820)),
    'phone': dict(
        W=1224, H=2776, dens=3.375, Wvp=362.7, Hvp=120.5,
        slot=(0, 1132, 1224, 1539), panel_top=1153.0, forkX_vp=119.45,
        wheel_slot=(248, 321, 1538, 1764), func_row_x=248,
        canvas_h=452, row_h_px=226,
        gateA=4300, gateB=4301, baseline='3579_1920s_gate_phone.png',
        counts={4287: '0003', 4288: '0009', 4289: '0010'},
        ink={4292: 'black', 4293: 'blue', 4294: 'red'},
        ink_region=(150, 470, 1000, 1040)),
}

OUT = []


def say(s=''):
    print(s)
    OUT.append(s)


def shot_path(num, dev):
    hits = glob.glob(os.path.join(SHOTS, '%d_*_%s.png' % (num, dev)))
    if not hits:
        raise SystemExit('missing shot %d %s' % (num, dev))
    return hits[0]


def load(path):
    return np.array(Image.open(path).convert('RGB')).astype(np.int16)


def load_num(num, dev):
    return load(shot_path(num, dev))


def reg_mean(a, x0, y0, x1, y1):
    x0, x1 = max(0, int(x0)), min(a.shape[1], int(x1))
    y0, y1 = max(0, int(y0)), min(a.shape[0], int(y1))
    r = a[y0:y1, x0:x1].reshape(-1, 3).mean(axis=0)
    return tuple(round(float(v), 1) for v in r)


def check(name, cond, detail):
    say('%-34s %s  %s' % (name, 'PASS' if cond else 'FAIL', detail))
    return bool(cond)


def run(dev):
    d = DEVS[dev]
    W, H, dens = d['W'], d['H'], d['dens']
    sx0, sy0, sx1, sy1 = d['slot']
    SW, SH = sx1 - sx0, sy1 - sy0
    Wvp, Hvp = d['Wvp'], d['Hvp']
    a = load_num(d['gateA'], dev)

    say('=== %s 像素验收（槽 %dx%d @ %.3f px/vp；Wvp=%.1f Hvp=%.1f）===' %
        (dev, SW, SH, dens, Wvp, Hvp))

    # ---------------- A. 凹槽两缘（红带被拱形裁剪后的左右端 = 凹槽弦长）
    sub = a[sy0:sy0 + int(0.12 * SH), :]
    r, g, b = sub[:, :, 0], sub[:, :, 1], sub[:, :, 2]
    red = (r > 100) & (r > g + 30) & (r > b + 30)
    ys, xs = np.where(red)
    band_top = int(ys.min()) + sy0
    meas_l, meas_r = int(xs.min()), int(xs.max())
    cx, grx = 0.5 * SW, 0.275 * SW
    gry = 0.42 * SH
    dy = max(0.0, band_top - d['panel_top'])
    f = (1.0 - (dy / gry) ** 2) ** 0.5
    exp_l, exp_r = cx - grx * f, cx + grx * f
    say('A 凹槽两缘：红带顶行 y=%d，期望弦 x=%.1f..%.1f（22.5%%/77.5%% 拱形裁剪）'
        % (band_top, exp_l, exp_r))
    check('  groove-left-edge', abs(meas_l - exp_l) <= 4.0,
          'measured %d vs %.1f (Δ%+.1f px)' % (meas_l, exp_l, meas_l - exp_l))
    check('  groove-right-edge', abs(meas_r - exp_r) <= 4.0,
          'measured %d vs %.1f (Δ%+.1f px)' % (meas_r, exp_r, meas_r - exp_r))

    # ---------------- B. V 叉枢轴毂质心
    fxp = d['forkX_vp'] * dens
    hyp = sy0 + 0.386 * SH
    win = a[int(hyp - 16):int(hyp + 16), int(fxp - 16):int(fxp + 16)]
    m = win.min(axis=2) > 170
    yy, xx = np.where(m)
    if len(xx) == 0:
        check('B fork-hub-centroid', False, 'no bright hub pixels')
    else:
        hx = fxp - 16 + xx.mean()
        hy = hyp - 16 + yy.mean()
        tol = 2.0 * dens
        check('B fork-hub-centroid',
              abs(hx - fxp) <= tol and abs(hy - hyp) <= tol,
              'measured (%.1f,%.1f) vs (%.1f,%.1f) Δ(%+.1f,%+.1f) tol ±%.1fpx'
              % (hx, hy, fxp, hyp, hx - fxp, hy - hyp, tol))

    # ---------------- C. 墨色三色（纸面区域，排除盖内红带）
    ix0, iy0, ix1, iy1 = d['ink_region']
    say('C 墨色三色：纸面区 x%d..%d y%d..%d' % (ix0, ix1, iy0, iy1))
    stats = {}
    for num, label in d['ink'].items():
        s = load_num(num, dev)[iy0:iy1, ix0:ix1]
        rr, gg, bb = s[:, :, 0], s[:, :, 1], s[:, :, 2]
        mb = (bb - rr > 25) & (bb - gg > 15) & (bb > 70)
        mr = (rr - bb > 40) & (rr - gg > 40) & (rr > 80)
        md = s.max(axis=2) < 90
        def mstat(mm):
            if mm.sum() == 0:
                return 0, (0, 0, 0)
            return int(mm.sum()), tuple(round(float(v), 1) for v in s[mm].mean(axis=0))
        stats[label] = (mstat(mb), mstat(mr), mstat(md))
        say('  %-5s blue=%s red=%s dark=%s' % (label, stats[label][0], stats[label][1],
                                               stats[label][2]))
    check('  ink-black-shot', stats['black'][2][0] > 200 and stats['black'][0][0] < 50,
          'black 黑字像素=%d，蓝像素=%d' % (stats['black'][2][0], stats['black'][0][0]))
    bc = stats['blue'][0]
    check('  ink-blue-shot', bc[0] > 200 and stats['blue'][1][0] < 100 and bc[1][2] > bc[1][0] + 30,
          'blue 蓝像素=%d mean=%s；红像素=%d' % (bc[0], bc[1], stats['blue'][1][0]))
    rc = stats['red'][1]
    check('  ink-red-shot', rc[0] > 200 and stats['red'][0][0] < 50 and rc[1][0] > rc[1][2] + 40,
          'red 红像素=%d mean=%s；蓝像素=%d' % (rc[0], rc[1], stats['red'][0][0]))

    # ---------------- D. 计数器进位（各位墨量）
    wx = (0.76 + 0.17 * 0.075) * Wvp * dens
    ww = 0.17 * (1 - 2 * 0.075) * Wvp * dens
    wy = sy0 + (0.13 + 0.27 * 0.14) * Hvp * dens
    wh = 0.27 * (1 - 2 * 0.14) * Hvp * dens
    say('D 计数器进位：窗口 x%.1f y%.1f w%.1f h%.1f（%s）' %
        (wx, wy, ww, wh, ', '.join('%d=%s' % kv for kv in d['counts'].items())))
    ink = {}
    for num, label in d['counts'].items():
        img = load_num(num, dev)
        cnt = []
        for i in range(4):
            x0 = int(wx + i * ww / 4) + 4
            x1 = int(wx + (i + 1) * ww / 4) - 4
            y0 = int(wy + 0.28 * wh)
            y1 = int(wy + 0.72 * wh)
            s = img[y0:y1, x0:x1]
            cnt.append(int((s.min(axis=2) > 150).sum()))
        ink[label] = cnt
        say('  %s cells=%s' % (label, cnt))
    lit = all(v > 80 for v in ink['0003'])
    check('  counter-4of4-lit', lit, '0003 四位墨量 %s（阈值 >80）' % ink['0003'])
    units_rise = ink['0009'][3] - ink['0003'][3]
    check('  counter-units-change', units_rise >= 0.10 * ink['0003'][3],
          '0003→0009 个位墨量 %d→%d（%+d，≥10%%）' %
          (ink['0003'][3], ink['0009'][3], units_rise))
    tens_drop = ink['0009'][2] - ink['0010'][2]
    check('  counter-carry-9to0', tens_drop >= 40 and tens_drop >= 0.15 * ink['0009'][2],
          '0009→0010 十位墨量 %d→%d（%+d）＝进位 0→1' %
          (ink['0009'][2], ink['0010'][2], -tens_drop))

    # ---------------- E. 滚花轮轮位
    wl, wr, wy0, wy1 = d['wheel_slot']
    exp_slot_w = 0.06 * Wvp * dens
    say('E 滚花轮：dump 槽 x%d..%d（宽 %d）期望 6%%W=%.1f' %
        (wl, wr, wr - wl, exp_slot_w))
    band = a[wy0:wy1, wl:wr]
    mean = tuple(round(float(v), 1) for v in band.reshape(-1, 3).mean(axis=0))
    check('  wheel-slot-width', abs((wr - wl) - exp_slot_w) <= 3.0,
          'measured %d vs %.1f' % (wr - wl, exp_slot_w))
    check('  wheel-steel-mean', 30 <= mean[0] <= 140,
          '轮区均值 RGB=%s（暗钢 30–140）' % (mean,))
    # 左导轨亮线：画布 x=0.0075W+2px，整行画布 1:1 铺满屏宽 ⇒ 屏上 x = func_row_x + 12/9
    exp_rail = d['func_row_x'] + (0.0075 * W + 2.0)
    bright = (band.min(axis=2) > 150).sum(axis=0)
    cand = [wl + i for i, v in enumerate(bright) if v > 0.25 * (wy1 - wy0)]
    near = [c for c in cand if abs(c - exp_rail) <= 6]
    check('  wheel-left-rail', len(near) > 0,
          '亮导轨列 %s，期望 ≈%.1f（±6px）' % (cand[:6], exp_rail))

    # ---------------- F. 门图中间态
    say('F 门图中间态：A/B 与 vs 基线（基线本批不重拍）')
    A = load_num(d['gateA'], dev)
    B = load_num(d['gateB'], dev)
    dAB = np.abs(A - B).max(axis=2)
    Hh, Ww = dAB.shape
    regions = [('keyboard', 0.00, 1.00, 0.62, 0.98),
               ('frame_left', 0.00, 0.33, 0.40, 0.62),
               ('frame_mid', 0.33, 0.67, 0.40, 0.62),
               ('frame_right', 0.67, 1.00, 0.40, 0.62)]
    ab_bad = 0
    ab_parts = []
    for nm, rx0, rx1, ry0, ry1 in regions:
        sub = dAB[int(ry0 * Hh):int(ry1 * Hh), int(rx0 * Ww):int(rx1 * Ww)]
        n = int((sub > 30).sum())
        ab_bad += n
        ab_parts.append('%s=%d' % (nm, n))
    check('  gate-A/B-static', ab_bad == 0,
          '四区超阈像素 %s（全图 %d，链子微摆属设计）'
          % (' '.join(ab_parts), int((dAB > 30).sum())))
    base = load(os.path.join(SHOTS, d['baseline']))
    dd = np.abs(base - A).max(axis=2)
    m = dd > 30
    yy, xx = np.mgrid[0:Hh, 0:Ww]
    status = yy < int(0.06 * Hh)
    topcover = (yy >= sy0 - 20) & (yy <= sy1 + 20)
    wheel = ((xx >= wl) & (xx <= wr) & (yy >= wy0 - 20) & (yy <= wy1 + 20))
    rest = m & ~(status | topcover | wheel)
    say('  diff>30 总数 %d；状态栏 %d；顶盖带±20px %d；滚花轮带±20px %d；'
        '未解释 %d' % (int(m.sum()), int((m & status).sum()), int((m & topcover).sum()),
                    int((m & wheel).sum()), int(rest.sum())))
    check('  gate-diff-scope', int(rest.sum()) == 0,
          '差异全部落在状态栏/顶盖/滚花轮（合法范围）')

    path = os.path.join(EVID, 'topcover-opt-pixels-%s.txt' % dev)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(OUT) + '\n')
    print('[written]', path)


if __name__ == '__main__':
    run(sys.argv[1] if len(sys.argv) > 1 else 'tablet')
