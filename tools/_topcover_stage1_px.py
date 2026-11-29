"""顶盖重构 阶段 1：静态壳像素验收（8 张双机四态截图）。

口径：
- 槽位/面板/凹槽/拨片/计数器/铭牌/滚花轮的期望位置全部由 assets 生成脚本的分数 × 槽位实测值换算
  （见 topcover-progress.md §1.2）；px = vp × density。
- 判据：关键区均值 RGB、关键边界/中心坐标（±2vp）、跨态一致性（顶盖不随灯态/纸高变化）、
  旧静态红条区域无红像素、新盖内色带红带存在。
用法：python -I tools/_topcover_stage1_px.py <tablet|phone>
"""
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')

DEVS = {
    'tablet': dict(
        density=2.375, W=1600, H=2560, slot_top=936, slot_bottom=1282,
        slot_w=673.7, slot_h=145.7, row_left=324, row_top=1282, row_h=159,
        files=['4258_topcover_empty_lamp_on_tablet.png',
               '4259_topcover_empty_lamp_off_tablet.png',
               '4260_topcover_10lines_lamp_on_tablet.png',
               '4261_topcover_10lines_lamp_off_tablet.png']),
    'phone': dict(
        density=3.375, W=1224, H=2776, slot_top=1132, slot_bottom=1539,
        slot_w=362.7, slot_h=120.5, row_left=248, row_top=1538, row_h=226,
        files=['4262_topcover_empty_lamp_on_phone.png',
               '4263_topcover_empty_lamp_off_phone.png',
               '4264_topcover_10lines_lamp_on_phone.png',
               '4265_topcover_10lines_lamp_off_phone.png']),
}

OUT = []


def say(s=''):
    print(s)
    OUT.append(s)


def img(name):
    return np.array(Image.open(os.path.join(SHOTS, name)).convert('RGB')).astype(np.int16)


def mean_rgb(a, x0, y0, x1, y1):
    x0, x1 = max(0, int(x0)), min(a.shape[1], int(x1))
    y0, y1 = max(0, int(y0)), min(a.shape[0], int(y1))
    if x1 <= x0 or y1 <= y0:
        return (0.0, 0.0, 0.0)
    r = a[y0:y1, x0:x1].mean(axis=(0, 1))
    return (round(float(r[0]), 1), round(float(r[1]), 1), round(float(r[2]), 1))


def bright_bbox(a, x0, y0, x1, y1, thr):
    sub = a[int(y0):int(y1), int(x0):int(x1)]
    m = sub.min(axis=2) > thr
    ys, xs = np.where(m)
    if len(xs) == 0:
        return None, 0
    return (int(xs.min() + x0), int(ys.min() + y0), int(xs.max() + x0), int(ys.max() + y0)), int(m.sum())


def red_mask(a, x0, y0, x1, y1):
    sub = a[int(y0):int(y1), int(x0):int(x1)]
    r, g, b = sub[:, :, 0], sub[:, :, 1], sub[:, :, 2]
    return (r > 100) & (r > g + 30) & (r > b + 30)


def analyze(name, d, exp_fork_vp):
    a = img(name)
    s = d['density']
    W, H = d['W'], d['H']
    top = d['slot_top']
    slot_w, slot_h = d['slot_w'], d['slot_h']
    panel_x = 0.02 * W
    panel_y = top + 0.05 * slot_h * s
    panel_w = 0.96 * W
    panel_h = 0.90 * slot_h * s
    groove_x = 0.285 * W
    groove_w = 0.43 * W
    groove_ry = 0.42 * slot_h * s

    say('== %s (%dx%d, density %.3f)' % (name, W, H, s))
    say('slot px: top=%d bottom=%d (%.1fvp high); panel rect=(%.1f,%.1f,%.1f,%.1f)px'
        % (top, d['slot_bottom'], slot_h, panel_x, panel_y, panel_w, panel_h))

    # 1) 面板顶沿：x=0.15W 列自上而下找第一条亮线（镀铬边）
    x = int(0.15 * W)
    edge = None
    for y in range(top, top + int(0.12 * slot_h * s)):
        px = a[y, x]
        if int(px.min()) > 120:
            edge = y
            break
    ok_edge = edge is not None and abs(edge - panel_y) <= 2 * s
    say('panel top edge: measured=%s expected=%.1f tol=%.1f -> %s'
        % (edge, panel_y, 2 * s, 'PASS' if ok_edge else 'FAIL'))

    # 2) 面板本体（x=0.20W，y=面板 85% 高；避开凹槽/拨片/铭牌）
    body = mean_rgb(a, 0.19 * W, panel_y + 0.85 * panel_h, 0.21 * W, panel_y + 0.87 * panel_h)
    say('panel body RGB=%s (1920s 深色：R<80 且通道差<25)' % (body,))
    ok_body = body[0] < 80 and max(body) - min(body) < 25
    say('  -> %s' % ('PASS' if ok_body else 'FAIL'))

    # 3) 凹槽内底（x=0.50W，y=面板顶+30%H）
    groove_c = mean_rgb(a, 0.49 * W, panel_y + 0.30 * groove_ry, 0.51 * W, panel_y + 0.32 * groove_ry)
    say('groove interior RGB=%s (期望 <=35 暗腔)' % (groove_c,))
    ok_groove = max(groove_c) <= 35
    say('  -> %s' % ('PASS' if ok_groove else 'FAIL'))

    # 4) 叉：枢轴毂亮盘质心（毂中心＝叉中心）。只在「公式期望叉心 ±45px」的窄盒里取，
    #    避免凹槽随深度收窄的镀铬边（y 越深，rim 越靠内）混进亮像素质心。
    hub_y = panel_y + 0.336 * slot_h * s
    exp_px = exp_fork_vp * s
    bx0, bx1 = exp_px - 45, exp_px + 45
    by0, by1 = hub_y - 35, hub_y + 35
    sub = a[int(by0):int(by1), int(bx0):int(bx1)]
    m = sub.min(axis=2) > 120
    ys2, xs2 = np.where(m)
    n = int(m.sum())
    if len(xs2) == 0:
        say('fork hub: NOT FOUND in x %.0f..%.0f y %.0f..%.0f -> FAIL' % (bx0, bx1, by0, by1))
        fork_cx = None
    else:
        fork_cx = float(xs2.mean() + bx0) / s
        say('fork hub: bright px=%d in x %.0f..%.0f, centroid x=%.2fvp' % (n, bx0, bx1, fork_cx))
        say('  -> %s (叉已渲染)' % ('PASS' if n > 200 else 'FAIL'))

    # 5) 盖内色带红带：凹槽内 y=面板顶+6..10vp 找红像素
    band_y0 = panel_y + 6 * s
    band_y1 = panel_y + 11 * s
    rm = red_mask(a, groove_x, band_y0, groove_x + groove_w, band_y1)
    ys, xs = np.where(rm)
    if len(xs) == 0:
        say('ribbon red band: NOT FOUND in y %.1f..%.1fpx -> FAIL' % (band_y0, band_y1))
        band = None
    else:
        band = (int(xs.min() + groove_x), int(xs.max() + groove_x),
                int(ys.min() + band_y0), int(ys.max() + band_y0))
        say('ribbon red band: %d px, x=%d..%d, y=%d..%d (expected y %.1f..%.1f, width<=%.1f)'
            % (len(xs), band[0], band[1], band[2], band[3],
               panel_y + 6 * s, panel_y + 10 * s, groove_w))
        ok_band = len(xs) > 200 and band[0] >= groove_x - 2 and band[1] <= groove_x + groove_w + 2
        say('  -> %s (红带存在且被裁在凹槽内)' % ('PASS' if ok_band else 'FAIL'))
        # 拱形裁剪：取红像素数 >=50 的最低一行，左右端应收窄到椭圆截面
        yb = None
        for yy in range(int(band[3]), int(band[2]) - 1, -1):
            row = a[yy]
            rr, gg, bb = row[:, 0], row[:, 1], row[:, 2]
            rm2 = (rr > 90) & (rr > gg + 25) & (rr > bb + 25)
            xsb = np.where(rm2)[0]
            xsb = xsb[(xsb >= groove_x - 2) & (xsb <= groove_x + groove_w + 2)]
            if len(xsb) >= 50:
                yb = yy
                break
        if yb is None:
            say('  arch clip: no solid red row -> FAIL')
        else:
            hvp = (yb - panel_y) / s
            ryvp = 0.42 * slot_h
            k = max(0.0, 1.0 - (hvp / ryvp) ** 2) ** 0.5 if ryvp > 0 else 0.0
            inset = (0.215 * W) * (1.0 - k)
            exp_l = groove_x + inset
            exp_r = groove_x + groove_w - inset
            say('  arch clip @y=%d (%.1fvp): x=%d..%d, ellipse predicts %.1f..%.1f (±3px) -> %s'
                % (yb, hvp, xsb.min(), xsb.max(), exp_l, exp_r,
                   'PASS' if abs(xsb.min() - exp_l) <= 3 and abs(xsb.max() - exp_r) <= 3 else 'FAIL'))

    # 6) 旧静态红条区域（纸区底部 4vp，槽顶之上）：不得有红像素
    old_y0 = top - 4 * s
    old_y1 = top - 1
    om = red_mask(a, 0.05 * W, old_y0, 0.95 * W, old_y1)
    say('old static red band (y %.0f..%.0f): red px=%d -> %s'
        % (old_y0, old_y1, int(om.sum()), 'PASS' if int(om.sum()) == 0 else 'FAIL'))

    # 7) 拨片滑块（代码画）：滑槽内亮块 bbox（只取滑槽中带，避开银色外框）
    dx = 0.08 * W
    dy = top + 0.15 * slot_h * s
    dw = 0.05 * W
    dh = 0.35 * slot_h * s
    # 只取滑槽中带 + 槽内上 8%..30%（BLACK 档 1/6 处；避开外框上下横边与 3/6 卡口亮线）
    sb, sn = bright_bbox(a, dx + 0.36 * dw, dy + 0.08 * dh, dx + 0.64 * dw, dy + 0.30 * dh, 110)
    if sb is None:
        say('dial slider: NOT FOUND -> FAIL')
    else:
        scx = (sb[0] + sb[2]) / 2.0 / s
        scy = (sb[1] + sb[3]) / 2.0 / s
        exp_y = (top + 0.15 * slot_h * s + 0.35 * slot_h * s / 6.0) / s
        say('dial slider bbox=%s px, center=(%.2f,%.2f)vp, expected y=%.2fvp, %d px'
            % (sb, scx, scy, exp_y, sn))
        say('  -> %s (BLACK 档 1/6 处，±2vp)' % ('PASS' if abs(scy - exp_y) <= 2 else 'FAIL'))

    # 8) 计数器：黑窗内亮数字（内缩 6px 排除窗口镀铬描边；4 个数字格逐格检查）
    ox = (0.76 + 0.17 * 0.075) * W
    oy = top + (0.13 + 0.27 * 0.14) * slot_h * s
    ow = 0.17 * (1 - 2 * 0.075) * W
    oh = 0.27 * (1 - 2 * 0.14) * slot_h * s
    ox0, oy0 = ox + 6, oy + 6
    ow2, oh2 = ow - 12, oh - 12
    cells = 0
    bright_total = 0
    for i in range(4):
        cx0 = ox0 + i * ow2 / 4.0
        sub = a[int(oy0):int(oy0 + oh2), int(cx0):int(cx0 + ow2 / 4.0)]
        m = sub.min(axis=2) > 150
        bright_total += int(m.sum())
        if int(m.sum()) > 20:
            cells += 1
    say('odometer window: bright px=%d, digit cells lit=%d/4' % (bright_total, cells))
    say('  -> %s' % ('PASS' if cells == 4 and bright_total > 200 else 'FAIL'))

    # 9) 铭牌：亮板 + 深色刻字
    px0 = 0.36 * W
    py0 = top + 0.48 * slot_h * s
    pw = 0.28 * W
    ph = 0.37 * slot_h * s
    plate = mean_rgb(a, px0 + 0.1 * pw, py0 + 0.1 * ph, px0 + 0.9 * pw, py0 + 0.9 * ph)
    subp = a[int(py0):int(py0 + ph), int(px0):int(px0 + pw)]
    dark = (subp.max(axis=2) < 90)
    say('nameplate surface RGB=%s, dark text px=%d' % (plate, int(dark.sum())))
    say('  -> %s' % ('PASS' if plate[0] > 150 and int(dark.sum()) > 150 else 'FAIL'))

    # 10) 滚花轮：功能行左端轮位，暗钢竖条
    wx0 = d['row_left'] + 0.005 * W
    wx1 = d['row_left'] + 0.055 * W
    wy0 = d['row_top']
    wy1 = d['row_top'] + d['row_h']
    wheel = mean_rgb(a, wx0, wy0 + 0.2 * (wy1 - wy0), wx1, wy0 + 0.8 * (wy1 - wy0))
    say('knurl wheel RGB=%s (期望 45..130 暗钢)' % (wheel,))
    ok_wheel = 40 <= wheel[0] <= 135
    say('  -> %s' % ('PASS' if ok_wheel else 'FAIL'))

    return dict(name=name, panel=(panel_x, panel_y, panel_w, panel_h),
                fork_cx=fork_cx, band=band)


def cover_diff(a_name, b_name, rect):
    """面板内缩 6%W/12%H 后逐像素差：排除圆角缺口（缺口处透出灯层，属合法状态差）。"""
    a, b = img(a_name), img(b_name)
    x0, y0, w, h = rect
    ix, iy = 0.06 * w, 0.12 * h
    x0, y0, w, h = x0 + ix, y0 + iy, w - 2 * ix, h - 2 * iy
    sa = a[int(y0):int(y0 + h), int(x0):int(x0 + w)]
    sb = b[int(y0):int(y0 + h), int(x0):int(x0 + w)]
    d = np.abs(sa - sb).max(axis=2)
    return float(d.mean()), int(d.max()), float((d > 10).mean() * 100.0)


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
    d = DEVS[which]
    say('顶盖重构 阶段 1 静态壳像素验收 · %s · 2026-11-30' % which)
    say('口径：槽位 %dx%d px（%s×%s vp，density %.3f）；资产分数见进度文件 §1.2'
        % (d['W'], d['H'], d['slot_w'], d['slot_h'], d['density']))
    say('')
    results = {}
    exp_fork = 221.23 if which == 'tablet' else 125.70
    for f in d['files']:
        results[f] = analyze(f, d, exp_fork)
        say('')
    # 跨态一致性：顶盖区域不随灯态/纸高变化（灯层在 Lid26，盖板在 Stage26 之上）
    pairs = [
        (d['files'][0], d['files'][1], '空纸 灯开 vs 灯关'),
        (d['files'][2], d['files'][3], '10 行 灯开 vs 灯关'),
        (d['files'][0], d['files'][2], '空纸 vs 10 行（灯开）'),
        (d['files'][1], d['files'][3], '空纸 vs 10 行（灯关）'),
    ]
    say('== 顶盖区域跨态一致性（面板内缩 6%W/12%H，排除圆角缺口；max 通道差，期望 max<=10）')
    for x, y, label in pairs:
        m, mx, pct = cover_diff(x, y, results[x]['panel'])
        say('%s: mean=%.2f max=%d >10 像素=%.3f%% -> %s'
            % (label, m, mx, pct, 'PASS' if mx <= 10 else 'FAIL'))
    say('')
    # 叉中心对账（双态同值；与 Index 公式 125.70/221.23 比）
    exp = exp_fork
    say('== 叉中心对账（Index topCoverForkXVp 公式值 %.2fvp，允差 ±2vp）' % exp)
    for f in d['files']:
        cx = results[f]['fork_cx']
        if cx is None:
            say('%s: NOT FOUND -> FAIL' % f)
        else:
            say('%s: %.2fvp diff=%+.2f -> %s'
                % (f, cx, cx - exp, 'PASS' if abs(cx - exp) <= 2 else 'FAIL'))

    out = os.path.join(EVID, 'topcover-stage1-pixels-%s.txt' % which)
    with open(out, 'w', encoding='utf-8') as fh:
        fh.write('\n'.join(OUT) + '\n')
    print('[txt]', out)


if __name__ == '__main__':
    main()
