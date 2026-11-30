"""顶盖去 V 叉批：像素验收（红细线 y / 铭牌上边线 / 凹槽 / 计数器 / 拨片 / 滚花轮）。

用法：python -I tools/_topcover_removefork_px.py [tablet|phone|all]

读 docs/shots/4318/4321（平板空纸/10 行）、4322/4325（手机空纸/10 行）
与 docs/evidence/audit/topcover-removefork-<dev>-state.json 的槽位边界。
结果写 docs/evidence/audit/topcover-removefork-pixels-<dev>.txt。
像素只作辅助；最终观感由用户目视。判据容差：
  - 红细线上沿 / 铭牌银色上边线：±2vp（vp 由槽宽/machineW 反算）
  - 凹槽拱弧两缘（fy=0.10 处 vs 椭圆公式）：±4px
  - 滑块中心 y：±2vp；计数器 4 位每格亮像素 >100；拨片蓝/红指示点存在
  - 凹槽内部（去拱缘内缩 15%）最大亮度 <60（无叉残影）
  - 旧色带位置（0.055–0.12H）红像素 =0；红细线在铭牌上边线处、分 3 段
  - 顶盖区空纸 vs 10 行纸 max 通道差 ≤10（红细线不随纸内容动）
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
SHOTS = os.path.join(ROOT, 'docs', 'shots')

CFG = {
    'tablet': dict(machineW=673.7,
                   empty='4318_topcover_removefork_empty_tablet.png',
                   lines10='4321_topcover_removefork_10lines_tablet.png'),
    'phone': dict(machineW=362.7,
                  empty='4322_topcover_removefork_empty_phone.png',
                  lines10='4325_topcover_removefork_10lines_phone.png'),
}

RESULTS = []


def say(msg):
    print(msg)
    RESULTS.append(msg)


def check(name, ok, detail):
    say('%-34s %s  %s' % (name, 'PASS' if ok else 'FAIL', detail))
    return ok


def load(path):
    return np.asarray(Image.open(path).convert('RGB')).astype(int)


def plate_top_rows(im, x0, x1, y0, y1):
    lum = im.mean(axis=2)
    mx = im.max(axis=2)
    mn = im.min(axis=2)
    rows = []
    for x in range(int(x0), int(x1)):
        col = lum[int(y0):int(y1), x]
        sat = mx[int(y0):int(y1), x] - mn[int(y0):int(y1), x]
        run = 0
        for i in range(len(col)):
            if col[i] > 165 and sat[i] < 30:
                run += 1
                if run >= 8:
                    rows.append(int(y0) + i - 7)
                    break
            else:
                run = 0
    return rows


def analyze(dev, state):
    cfg = CFG[dev]
    mw = cfg['machineW']
    outp = []
    for key in ('empty', 'lines10'):
        path = os.path.join(SHOTS, cfg[key])
        im = load(path)
        b = state[key]['p26_basket']
        x0, y0, x1, y1 = b
        W = x1 - x0
        H = y1 - y0
        dens = W / mw  # px per vp
        tol = 2.0 * dens
        r, g, bl = im[:, :, 0], im[:, :, 1], im[:, :, 2]
        lum = im.mean(axis=2)
        red = (r > 110) & (r - g > 45) & (r - bl > 45)

        # --- 铭牌银色上边线 y（铭牌 x 37–63%W 内首段 ≥8 行连亮、低饱和）
        pt = plate_top_rows(im, x0 + 0.37 * W, x0 + 0.63 * W, y0 + 0.40 * H, y0 + 0.60 * H)
        plate_y = float(np.median(pt)) if pt else None

        # --- 红细线：槽位内红行（行内 >60px）
        rows = red[int(y0):int(y1), int(x0 + 0.02 * W):int(x0 + 0.98 * W)].sum(axis=1)
        ys = np.where(rows > 60)[0] + int(y0)
        red_top = int(ys[0]) if len(ys) else None
        red_bot = int(ys[-1]) if len(ys) else None

        say('== %s / %s  slot=%s  W=%d H=%d  dens=%.3f px/vp' % (dev, key, b, W, H, dens))

        # 1) 铭牌上边线 = 0.48H
        exp_plate = y0 + 0.48 * H
        check('%s/%s plate-top vs 0.48H' % (dev, key),
              plate_y is not None and abs(plate_y - exp_plate) <= tol,
              'measured %s expected %.1f Δ=%s px (tol %.1f)' % (
                  plate_y, exp_plate, None if plate_y is None else round(plate_y - exp_plate, 1), tol))

        # 2) 红细线上沿 = 铭牌上边线
        check('%s/%s red-line top vs plate' % (dev, key),
              red_top is not None and plate_y is not None and abs(red_top - plate_y) <= tol,
              'red top %s plate %s Δ=%s px (tol %.1f)' % (
                  red_top, plate_y, None if (red_top is None or plate_y is None) else red_top - plate_y, tol))

        # 3) 红细线段：应分 3 段（被拨片与铭牌遮挡），两侧都到面板内缘
        segs = []
        if red_top is not None:
            ym = (red_top + (red_bot if red_bot is not None else red_top)) // 2
            xs = np.where(red[ym, :])[0]
            if len(xs):
                s = xs[0]
                p = xs[0]
                for x in xs[1:]:
                    if x - p > 3:
                        segs.append((int(s), int(p)))
                        s = x
                    p = x
                segs.append((int(s), int(p)))
        seg_ok = len(segs) == 3 and segs[0][0] <= x0 + 0.06 * W and segs[-1][1] >= x1 - 0.06 * W
        check('%s/%s red-line 3 segments' % (dev, key), seg_ok,
              'segments=%s (panel %d..%d)' % (segs, x0, x1))

        # 4) 旧色带位置（0.055–0.12H）不得有红像素
        old = int(red[int(y0 + 0.055 * H):int(y0 + 0.12 * H), int(x0):int(x1)].sum())
        check('%s/%s old band red px = 0' % (dev, key), old == 0, 'red px=%d' % old)

        # 5) 凹槽拱弧两缘（fy=0.10 vs 椭圆公式）
        fy = 0.10
        row = int(y0 + fy * H)
        exp_dx = 0.275 * W * np.sqrt(max(0.0, 1 - ((fy - 0.05) / 0.42) ** 2))
        exp_l = x0 + 0.5 * W - exp_dx
        exp_r = x0 + 0.5 * W + exp_dx

        def rim(a, b):
            xs = [x for x in range(int(x0 + a * W), int(x0 + b * W)) if lum[row, x] > 150]
            return float(np.median(xs)) if xs else None

        ml = rim(0.18, 0.28)
        mr = rim(0.72, 0.82)
        check('%s/%s groove rim left' % (dev, key),
              ml is not None and abs(ml - exp_l) <= 4,
              'measured %s expected %.1f Δ=%s px' % (ml, exp_l, None if ml is None else round(ml - exp_l, 1)))
        check('%s/%s groove rim right' % (dev, key),
              mr is not None and abs(mr - exp_r) <= 4,
              'measured %s expected %.1f Δ=%s px' % (mr, exp_r, None if mr is None else round(mr - exp_r, 1)))

        # 6) 凹槽内部无叉残影（内缩 15% 的上部椭圆内最大亮度 <60）
        yy, xx = np.mgrid[0:im.shape[0], 0:im.shape[1]]
        ecx = x0 + 0.5 * W
        ecy = y0 + 0.05 * H
        erx = 0.275 * W * 0.85
        ery = 0.42 * H * 0.85
        inside = (((xx - ecx) / erx) ** 2 + ((yy - ecy) / ery) ** 2 <= 1) \
            & (yy >= y0 + 0.07 * H) & (yy <= y0 + 0.32 * H)
        gmax = float(lum[inside].max()) if inside.any() else 999
        check('%s/%s groove interior clean' % (dev, key), gmax < 60,
              'max lum=%.1f (fork steel would be >150)' % gmax)

        # 7) 计数器：4 位各格亮像素 >100
        cx0 = int(x0 + (0.76 + 0.17 * 0.075) * W)
        cx1 = int(x0 + (0.76 + 0.17 * 0.925) * W)
        cy0 = int(y0 + (0.13 + 0.27 * 0.14) * H)
        cy1 = int(y0 + (0.13 + 0.27 * 0.86) * H)
        q = (cx1 - cx0) / 4.0
        counts = []
        for i in range(4):
            a = int(cx0 + i * q)
            c = int(cx0 + (i + 1) * q)
            counts.append(int((lum[cy0:cy1, a:c] > 150).sum()))
        check('%s/%s counter 4 digits' % (dev, key), all(n > 100 for n in counts),
              'per-digit bright px=%s' % counts)

        # 8) 拨片：滑块中心 y（黑档 1/6 槽高）±2vp；蓝/红指示点存在
        dx0 = int(x0 + 0.08 * W)
        dx1 = int(x0 + 0.13 * W)
        dy0 = int(y0 + 0.15 * H)
        dy1 = int(y0 + 0.30 * H)
        sub = lum[dy0:dy1, dx0:dx1]
        rowcnt = (sub > 195).sum(axis=1)
        rr = np.where(rowcnt > 0.30 * (dx1 - dx0))[0]
        slider_y = float(np.median(rr) + dy0) if len(rr) else None
        exp_slider = y0 + 0.15 * H + 0.35 * H / 6.0
        check('%s/%s dial slider y' % (dev, key),
              slider_y is not None and abs(slider_y - exp_slider) <= tol,
              'measured %s expected %.1f Δ=%s px (tol %.1f)' % (
                  slider_y, exp_slider, None if slider_y is None else round(slider_y - exp_slider, 1), tol))
        ddx0 = int(x0 + 0.13 * W)
        ddx1 = int(x0 + 0.18 * W)
        ddy0 = int(y0 + 0.15 * H)
        ddy1 = int(y0 + 0.50 * H)
        reg = im[ddy0:ddy1, ddx0:ddx1]
        r2, g2, b2 = reg[:, :, 0], reg[:, :, 1], reg[:, :, 2]
        redpix = int(((r2 > 90) & (r2 - g2 > 35) & (r2 - b2 > 20)).sum())
        bluepix = int(((b2 > 70) & (b2 - r2 > 20) & (b2 - g2 > 10)).sum())
        check('%s/%s dial blue+red dots' % (dev, key), redpix > 50 and bluepix > 50,
              'red px=%d blue px=%d' % (redpix, bluepix))

        # 9) 滚花轮：槽宽 = 6%W ±4px；轮区暗钢均值 35–130
        wb = state[key].get('p26_knurl_wheel')
        if wb:
            ww = wb[2] - wb[0]
            exp_ww = 0.06 * W
            wx0, wy0, wx1, wy1 = wb
            wmean = float(im[wy0:wy1, wx0:wx1].mean())
            check('%s/%s knurl slot width' % (dev, key), abs(ww - exp_ww) <= 4,
                  'measured %d expected %.1f px' % (ww, exp_ww))
            check('%s/%s knurl steel mean' % (dev, key), 35 <= wmean <= 130,
                  'mean=%.1f (dark steel 35–130)' % wmean)
        else:
            check('%s/%s knurl bounds' % (dev, key), False, 'no p26_knurl_wheel in state json')

    # 10) 顶盖区空纸 vs 10 行纸：不随纸内容动（排除右侧计数器，计数随字数合法变化）
    pe = os.path.join(SHOTS, cfg['empty'])
    pl = os.path.join(SHOTS, cfg['lines10'])
    a = load(pe)
    c = load(pl)
    bb = state['empty']['p26_basket']
    x0, y0, x1, y1 = bb
    cut = int(x0 + 0.75 * (x1 - x0))  # 计数器 x76% 起
    sub_a = a[y0:y1, x0:cut].astype(np.int16)
    sub_c = c[y0:y1, x0:cut].astype(np.int16)
    md = int(np.abs(sub_a - sub_c).max())
    check('%s cover(no counter) empty vs 10lines' % dev, md <= 10,
          'max channel diff=%d (≤10; counter excluded)' % md)

    out = os.path.join(EVID, 'topcover-removefork-pixels-%s.txt' % dev)
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(RESULTS) + '\n')
    say('[out] ' + out)
    RESULTS.clear()


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else 'all'
    devs = ['tablet', 'phone'] if which == 'all' else [which]
    for dev in devs:
        stp = os.path.join(EVID, 'topcover-removefork-%s-state.json' % dev)
        with open(stp, encoding='utf-8') as f:
            state = json.load(f)
        analyze(dev, state)


if __name__ == '__main__':
    main()
