"""顶盖滚花轮重生成批：交互取证（拖动一格 → 音量 ±5 → 吸附回静止）。

用法：
  python -I tools/_topcover_knurl_interact.py <tablet|phone> <base_num>

步骤：
  1. 确认停在打字机页（空纸、灯开），dump p26_knurl_wheel 取轮中心与 px/vp 比例；
  2. 先把音量降到 ≤60（连续向下一格×2 的 drag），避免触到 100 上限；
  3. 截静止图 A；
  4. 向上拖一格（delta>0 ⇒ 音量 +5），等 0.8s 截 B；
  5. 向下拖一格（音量 −5），等 0.8s 截 C；
  6. 向上拖两格（音量 +10），等 0.8s 截 D；
  7. 收集 `knurl step` hilog，逐次校验 Δvol；交互后截图须与静止图 A 逐像素一致
     （120ms 吸附已完成、无残影），写入 docs/evidence/audit/topcover-knurl-<dev>-interact.txt。

手势用 `uitest uiInput drag`（滑块逐点注入），行程 = 目标格数×周期 + 3vp（抵消手势起始 slop）。
注：音量读数来自 hilog（onKnurlStep 的 vol=）。咔哒声/震动无法由脚本判定
（AGENTS：音频、手感须用户实参与），本脚本只证 onKnurlStep 的调用路径与音量落值。
"""
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lamp_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
NUM = int(sys.argv[2]) if len(sys.argv) > 2 else 4410
EVID = os.path.join(L.ROOT, 'docs', 'evidence', 'audit')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def ensure_typing():
    for _ in range(6):
        wins = L.dump_all()
        if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
            return wins
        hits = L.by_text('继续写作', wins) + L.by_text('开始打字', wins)
        if hits:
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(2.5)
        else:
            time.sleep(1.0)
    raise SystemExit('not on typing page')


def knurl_logs():
    out, _ = L.sh('hilog -x | grep "knurl step" | tail -n 40', timeout=180)
    return out.strip()


def last_vol():
    txt = knurl_logs()
    ms = re.findall(r'knurl step d=(-?\d+) vol=(\d+)', txt)
    return int(ms[-1][1]) if ms else None


def drag_px(cx, cy, px, sign):
    """sign=+1 向上（音量增），-1 向下；px 已含手势起始 slop 余量。"""
    half = px // 2
    if sign > 0:
        L.sh('uitest uiInput drag %d %d %d %d 600' % (cx, cy + half, cx, cy - half), timeout=30)
    else:
        L.sh('uitest uiInput drag %d %d %d %d 600' % (cx, cy - half, cx, cy + half), timeout=30)


def parse_pairs():
    txt = knurl_logs()
    return [(int(d), int(v)) for d, v in re.findall(r'knurl step d=(-?\d+) vol=(\d+)', txt)]


def attempt(cx, cy, px, sign, notches, tag):
    """拖一次并校验恰好 notches 格、Δvol=±5·notches；不匹配时按方向微调重试。"""
    for trial in range(3):
        L.hilog_clear()
        drag_px(cx, cy, px, sign)
        time.sleep(0.8)
        pairs = parse_pairs()
        if not pairs:
            px += 3
            continue
        start = pairs[0][1] - pairs[0][0] * 5
        delta = pairs[-1][1] - start
        steps = len(pairs)
        ok = (steps == notches and delta == 5 * notches * sign)
        say('[%s] try%d px=%d steps=%s Δvol=%+d expect %s => %s'
            % (tag, trial + 1, px, pairs, delta,
               ('%+d' % (5 * notches * sign)), 'PASS' if ok else 'retry'))
        if ok:
            return delta, px
        if steps < notches:
            px += 3
        else:
            px = max(6, px - 3)
    return None, px


def main():
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    say('[device]', L.T)
    wins = ensure_typing()
    wb = L.by_id('p26_knurl_wheel', wins)
    if not wb:
        raise SystemExit('p26_knurl_wheel not found')
    x0, y0, x1, y1 = wb[0]
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    scale = (y1 - y0) / 67.0  # px per vp (slot height is 67vp)
    if DEV == 'tablet':
        period_vp = (318 - 8) / round((318 - 8) / 20.0) * (67.0 / 318)
    else:
        period_vp = (452 - 8) / round((452 - 8) / 20.0) * (67.0 / 452)
    say('[wheel] bbox=%s centre=(%d,%d) scale=%.3f px/vp period=%.3f vp (%.2f px)'
        % ((x0, y0, x1, y1), cx, cy, scale, period_vp, period_vp * scale))

    # 0) 先把音量降到安全区（≤60），避免 +10 后触顶
    for _ in range(8):
        v = last_vol()
        if v is not None and v <= 60:
            break
        L.hilog_clear()
        drag_px(cx, cy, 2 * int(round(period_vp * scale + 4)), -1)
        time.sleep(0.7)
    say('[baseline] vol before test =', last_vol())

    a = L.shot('%d_topcover_knurl_interact_%s_a_rest' % (NUM, DEV))

    # 行程初值：1 格 ≈ 周期 + 手势 slop（实测平板 1 格 ≈ 12–16px；手机按密度换算）
    base = period_vp * scale
    d_up1, d_down1, d_up2 = (12, 16, 20) if DEV == 'tablet' else (17, 24, 30)
    say('[drag base] period=%.2f px; start up1=%d down1=%d up2=%d' % (base, d_up1, d_down1, d_up2))

    d1, px1 = attempt(cx, cy, d_up1, +1, 1, 'up 1 notch')
    b = L.shot('%d_topcover_knurl_interact_%s_b_up1' % (NUM + 1, DEV))

    d2, px2 = attempt(cx, cy, d_down1, -1, 1, 'down 1 notch')
    c = L.shot('%d_topcover_knurl_interact_%s_c_down1' % (NUM + 2, DEV))

    d3, px3 = attempt(cx, cy, d_up2, +1, 2, 'up 2 notches')
    d = L.shot('%d_topcover_knurl_interact_%s_d_up2' % (NUM + 3, DEV))

    say('[drag px] up1=%d down1=%d up2=%d' % (px1, px2, px3))

    import numpy as np
    from PIL import Image
    base = np.array(Image.open(a).convert('RGB')).astype(int)
    for label, p in [('after up1', b), ('after down1', c), ('after up2', d)]:
        arr = np.array(Image.open(p).convert('RGB')).astype(int)
        dmax = int(np.abs(arr - base).max())
        pct = float((np.abs(arr - base).max(axis=2) > 30).mean() * 100.0)
        say('[snap rest] %-12s vs A: max=%d pct>30=%.4f%%' % (label, dmax, pct))

    say('[summary] up1=%s down1=%s up2=%s (expect +5/-5/+10)' % (d1, d2, d3))

    out = os.path.join(EVID, 'topcover-knurl-%s-interact.txt' % DEV)
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(LOG) + '\n')
    say('[written]', out)


if __name__ == '__main__':
    main()
