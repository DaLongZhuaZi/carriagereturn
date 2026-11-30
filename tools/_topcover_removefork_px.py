"""顶盖去 V 叉批：像素验收（固定色带段 / 凹槽无叉残影 / 计数器 / 拨片 / 滚花轮）。

用法：python -I tools/_topcover_removefork_px.py [tablet|phone|all]

读 docs/shots/4318/4321（平板空纸/10 行）、4322/4325（手机空纸/10 行）
与 docs/evidence/audit/topcover-removefork-<dev>-state.json 的槽位边界。
结果写 docs/evidence/audit/topcover-removefork-pixels-<dev>.txt。

用户 2026-11-30 纠正后的验收口径（阶段 2 的「红细线 25 项」作废）：
  - 固定色带段：宽 346.7·sx、高 8vp（上黑 4 + 下红 4）、顶偏移 2vp、居中、拱形裁剪；
    红段行 y＝槽位 0.05H+6vp…+10vp（±2vp），红段高 4vp（±2px）；
  - 红段被拱形裁剪成 1 段，端点 vs 红段顶行的椭圆弦（±4px）；
  - 铭牌上边线高度（0.46–0.52H）无红像素 → 确认错位的固定红线已撤掉；
  - 凹槽内部（色带段以下，0.15–0.35H 椭圆内缩）最大亮度 <60 → 无 V 叉残影；
  - 计数器 4 位、拨片滑块/指示点、滚花轮槽宽/暗钢均值；
  - 顶盖区（不含计数器）空纸 vs 10 行纸 max 通道差 ≤10（色带固定不随内容动）。
像素只作辅助；最终观感由用户目视。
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
    say('%-36s %s  %s' % (name, 'PASS' if ok else 'FAIL', detail))
    return ok


def load(path):
    return np.asarray(Image.open(path).convert('RGB')).astype(int)


def analyze(dev, state):
    cfg = CFG[dev]
    mw = cfg['machineW']
    for key in ('empty', 'lines10'):
        path = os.path.join(SHOTS, cfg[key])
        im = load(path)
        x0, y0, x1, y1 = state[key]['p26_basket']
        W = x1 - x0
        H = y1 - y0
        dens = W / mw  # px per vp
        tol = 2.0 * dens
        r, g, bl = im[:, :, 0], im[:, :, 1], im[:, :, 2]
        lum = im.mean(axis=2)
        red = (r > 110) & (r - g > 45) & (r - bl > 45)

        say('== %s / %s  slot=%s  W=%d H=%d  dens=%.3f px/vp' % (dev, key, [x0, y0, x1, y1], W, H, dens))

        # --- 固定色带段：红段行（槽位内行内 >60px）
        rows = red[int(y0):int(y1), int(x0 + 0.02 * W):int(x0 + 0.98 * W)].sum(axis=1)
        ys = np.where(rows > 60)[0] + int(y0)
        red_top = int(ys[0]) if len(ys) else None
        red_bot = int(ys[-1]) if len(ys) else None

        # 1) 红段上沿 = 盖板顶沿(0.05H) + 6vp；下沿 = +10vp
        exp_top = y0 + 0.05 * H + 6.0 * dens
        exp_bot = y0 + 0.05 * H + 10.0 * dens
        check('%s/%s band red top vs 0.05H+6vp' % (dev, key),
              red_top is not None and abs(red_top - exp_top) <= tol,
              'measured %s expected %.1f Δ=%s px (tol %.1f)' % (
                  red_top, exp_top, None if red_top is None else round(red_top - exp_top, 1), tol))
        check('%s/%s band red bottom vs 0.05H+10vp' % (dev, key),
              red_bot is not None and abs(red_bot - exp_bot) <= 2,
              'measured %s expected %.1f Δ=%s px (tol 2)' % (
                  red_bot, exp_bot, None if red_bot is None else round(red_bot - exp_bot, 1)))

        # 2) 红段被拱形裁剪成 1 段，端点 vs 红段顶行的椭圆弦
        segs = []
        if red_top is not None:
            xs = np.where(red[red_top, :])[0]
            if len(xs):
                s = xs[0]
                p = xs[0]
                for x in xs[1:]:
                    if x - p > 3:
                        segs.append((int(s), int(p)))
                        s = x
                    p = x
                segs.append((int(s), int(p)))
        dy = (red_top - y0 - 0.05 * H) if red_top is not None else 0.0
        rx = 0.275 * W
        ry = 0.42 * H
        chord = rx * np.sqrt(max(0.0, 1.0 - (dy / ry) ** 2)) if ry > 0 else rx
        exp_l = x0 + 0.5 * W - chord
        exp_r = x0 + 0.5 * W + chord
        check('%s/%s band 1 clipped segment' % (dev, key), len(segs) == 1,
              'segments=%s (拱形弦 %.1f..%.1f)' % (segs, exp_l, exp_r))
        check('%s/%s band chord endpoints' % (dev, key),
              len(segs) == 1 and abs(segs[0][0] - exp_l) <= 5 and abs(segs[0][1] - exp_r) <= 5,
              'left %s vs %.1f, right %s vs %.1f (tol 5)' % (
                  segs[0][0] if segs else None, exp_l, segs[0][1] if segs else None, exp_r))

        # 3) 铭牌上边线高度（0.46–0.52H）无红像素 → 错位固定红线已撤
        wrong = int(red[int(y0 + 0.46 * H):int(y0 + 0.52 * H), int(x0 + 0.02 * W):int(x0 + 0.98 * W)].sum())
        check('%s/%s no red at plate-top band' % (dev, key), wrong < 20, 'red px=%d' % wrong)

        # 4) 凹槽内部（色带段以下 0.15–0.35H 椭圆内缩 15%）无叉残影
        yy, xx = np.mgrid[0:im.shape[0], 0:im.shape[1]]
        ecx = x0 + 0.5 * W
        ecy = y0 + 0.05 * H
        erx = 0.275 * W * 0.85
        ery = 0.42 * H * 0.85
        inside = (((xx - ecx) / erx) ** 2 + ((yy - ecy) / ery) ** 2 <= 1) \
            & (yy >= y0 + 0.15 * H) & (yy <= y0 + 0.35 * H)
        gmax = float(lum[inside].max()) if inside.any() else 999
        check('%s/%s groove below band clean' % (dev, key), gmax < 60,
              'max lum=%.1f (fork steel would be >150)' % gmax)

        # 5) 计数器：4 位各格亮像素 >100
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

        # 6) 拨片：滑块中心 y（黑档 1/6 槽高）±2vp；蓝/红指示点存在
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

        # 7) 滚花轮：槽宽 = 6%W ±4px；轮区暗钢均值 35–130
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

    # 8) 顶盖区空纸 vs 10 行纸：不随纸内容动（排除右侧计数器，计数随字数合法变化）
    a = load(os.path.join(SHOTS, cfg['empty']))
    c = load(os.path.join(SHOTS, cfg['lines10']))
    x0, y0, x1, y1 = state['empty']['p26_basket']
    cut = int(x0 + 0.75 * (x1 - x0))  # 计数器 x76% 起
    md = int(np.abs(a[y0:y1, x0:cut].astype(np.int16) - c[y0:y1, x0:cut].astype(np.int16)).max())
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
