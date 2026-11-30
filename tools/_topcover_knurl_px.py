"""顶盖滚花轮重生成批：双机五机型像素验收。

对 docs/evidence/audit/topcover-knurl-<dev>-state.json 的每机型 A 图与上一批同机型实拍
（平板 4352/4354/4356/4358/4360，手机 4362/4364/4366/4368/4370）比对：
  ① 轮位与肋纹可见、对比大于旧版：轮 bbox 不变；轮心竖线亮度 peak-to-valley 与 std
     均严格大于旧图量测值；
  ② 每格位移大于旧版：轮心亮度剖面的主频周期（px）与换算 vp 均严格大于旧值；
  ③ 轮以外逐像素未动：新图 vs 旧图，去除轮 bbox 与状态栏（顶部 5%）后，
     max 通道差 >30 的像素占比 ≤0.01%（阈值同门图）。

用法：python -I tools/_topcover_knurl_px.py [all|tablet|phone]
输出：docs/evidence/audit/topcover-knurl-pixels-<dev>.txt
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')

MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
NEW = {
    'tablet': {'1920s': 4390, '1930s': 4392, '1950s': 4394, '1960s': 4396, '2020s': 4398},
    'phone': {'1920s': 4400, '1930s': 4402, '1950s': 4404, '1960s': 4406, '2020s': 4408},
}
OLD = {
    'tablet': {'1920s': 4352, '1930s': 4354, '1950s': 4356, '1960s': 4358, '2020s': 4360},
    'phone': {'1920s': 4362, '1930s': 4364, '1950s': 4366, '1960s': 4368, '2020s': 4370},
}
# 上一批文件名口径：`<num>_topcover_counter_<machine>_<dev>_a.png`
OUTSIDE_PCT_MAX = 0.01
DIFF_THRESH = 30
STATUS_FRAC = 0.05

OUT = []


def say(s=''):
    print(s)
    OUT.append(s)


def lum(a):
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def rib_metrics(shot, box):
    im = np.array(Image.open(shot).convert('RGB')).astype(np.float64)
    x0, y0, x1, y1 = box
    cx = (x0 + x1) // 2
    # 避开轮体上下 10px 端部阴影与圆角
    col = lum(im[y0 + 12:y1 - 12, cx, :])
    col = col - col.mean()
    n = len(col)
    f = np.abs(np.fft.rfft(col * np.hanning(n)))
    fr = np.fft.rfftfreq(n)
    idx = int(np.argmax(f[1:]) + 1)
    period_px = 1.0 / fr[idx]
    raw = lum(im[y0 + 12:y1 - 12, cx, :])
    return period_px, float(np.ptp(raw)), float(raw.std())


def outside_diff(newp, oldp, box, H):
    a = np.array(Image.open(newp).convert('RGB')).astype(int)
    b = np.array(Image.open(oldp).convert('RGB')).astype(int)
    d = np.abs(a - b).max(axis=2)
    mask = np.ones_like(d, dtype=bool)
    x0, y0, x1, y1 = box
    mask[y0:y1 + 1, x0:x1 + 1] = False          # 轮 bbox（含边界）
    mask[:int(STATUS_FRAC * H), :] = False       # 状态栏
    total = int(mask.sum())
    over = d[mask] > DIFF_THRESH
    cnt = int(over.sum())
    pct = 100.0 * cnt / total if total else 0.0
    bbox = None
    if cnt:
        ys, xs = np.nonzero((d > DIFF_THRESH) & mask)
        bbox = (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))
    return pct, cnt, int(d[mask].max()), bbox


def run_dev(dev):
    global OUT
    OUT = []
    with open(os.path.join(EVID, 'topcover-knurl-%s-state.json' % dev), encoding='utf-8') as f:
        states = {s['machine']: s for s in json.load(f)}
    say('=== %s ===' % dev)
    passes = 0
    total = 0
    for m in MACHINES:
        st = states[m]
        box = tuple(st['wheel'])
        h = st['size'][1]
        scale = (box[3] - box[1]) / 67.0
        newp = os.path.join(SHOTS, '%d_topcover_knurl_%s_%s_a.png' % (NEW[dev][m], m, dev))
        oldp = os.path.join(SHOTS, '%d_topcover_counter_%s_%s_a.png' % (OLD[dev][m], m, dev))

        op, optp, ostd = rib_metrics(oldp, box)
        npd, nptp, nstd = rib_metrics(newp, box)
        say('-- %s wheel bbox=%s' % (m, box))
        total += 3
        ok1 = (nptp > optp) and (nstd > ostd)
        say('   ① 对比: ptp old=%.1f new=%.1f (%s); std old=%.1f new=%.1f (%s) => %s'
            % (optp, nptp, 'UP' if nptp > optp else 'DOWN',
               ostd, nstd, 'UP' if nstd > ostd else 'DOWN', 'PASS' if ok1 else 'FAIL'))
        ok2 = npd > op
        say('   ② 每格位移: period old=%.2fpx/%.3fvp new=%.2fpx/%.3fvp (x%.2f) => %s'
            % (op, op / scale, npd, npd / scale, npd / op, 'PASS' if ok2 else 'FAIL'))
        pct, cnt, dmax, bbox = outside_diff(newp, oldp, box, h)
        ok3 = pct <= OUTSIDE_PCT_MAX
        say('   ③ 轮外: >%d px 占比 %.4f%% (cnt=%d, area-max=%d) bbox=%s => %s'
            % (DIFF_THRESH, pct, cnt, dmax, bbox, 'PASS' if ok3 else 'FAIL'))
        passes += int(ok1) + int(ok2) + int(ok3)
    say('[%s] %d/%d PASS' % (dev, passes, total))
    say('')
    with open(os.path.join(EVID, 'topcover-knurl-pixels-%s.txt' % dev), 'w', encoding='utf-8') as f:
        f.write('\n'.join(OUT) + '\n')
    return passes, total


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else 'all'
    devs = ['tablet', 'phone'] if which == 'all' else [which]
    grand_p = grand_t = 0
    for dev in devs:
        p, t = run_dev(dev)
        grand_p += p
        grand_t += t
    say('[TOTAL] %d/%d PASS' % (grand_p, grand_t))


if __name__ == '__main__':
    main()
