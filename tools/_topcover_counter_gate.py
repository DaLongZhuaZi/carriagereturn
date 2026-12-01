"""顶盖计数器右移批：门图证据汇总。

三节：
  1) A/B 静止门：双机五机型各 A vs B，四区 0.00% 才算 PASS；
  2) 增量差异定位：新图 vs 上一批同机型实拍（4340–4351），
     统计 frame 区超阈像素 bbox，证明差异只在计数器足迹内；
  3) vs 现行门图基线（3578/3579、1084–1086、1017–1019）：
     四区数值与差异定位（现行基线早于顶盖换色批，frame 区差异为已知基线债）。

用法：python -I tools/_topcover_counter_gate.py
输出：docs/evidence/audit/topcover-counter-gate.txt
"""
import os
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
OUT = []

MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
COUNTER = {
    'tablet': [(4352, 4353, '1920s'), (4354, 4355, '1930s'), (4356, 4357, '1950s'),
               (4358, 4359, '1960s'), (4360, 4361, '2020s')],
    'phone': [(4362, 4363, '1920s'), (4364, 4365, '1930s'), (4366, 4367, '1950s'),
              (4368, 4369, '1960s'), (4370, 4371, '2020s')],
}
OLD = {
    'tablet': {'1920s': 4340, '1930s': 4342, '1950s': 4343, '1960s': 4344, '2020s': 4345},
    'phone': {'1920s': 4346, '1930s': 4348, '1950s': 4349, '1960s': 4350, '2020s': 4351},
}
BASELINE = {
    'tablet': {'1920s': '3578_1920s_gate_tablet.png',
               '1930s': '1084_1930s_baseline30_tablet_v13b.png',
               '1950s': '1085_1950s_baseline30_tablet_v13b.png',
               '1960s': '1086_1960s_baseline30_tablet_v13b.png'},
    'phone': {'1920s': '3579_1920s_gate_phone.png',
              '1930s': '1017_1930s_baseline30_phone.png',
              '1950s': '1018_1950s_baseline30_phone.png',
              '1960s': '1019_1960s_baseline30_phone.png'},
}
TOPCOVER = {'tablet': (0, 936, 1600, 1282), 'phone': (0, 1132, 1224, 1539)}
UNITS = {'tablet': (1600, 2560), 'phone': (1224, 2776)}


def run_gate(a, b):
    env = dict(os.environ)
    env['PYTHONIOENCODING'] = 'utf-8'
    p = subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'gate-compare.py'), a, b],
                       capture_output=True, text=True, encoding='utf-8', errors='replace', env=env)
    return p.stdout.rstrip() + ('\n[exit %d]' % p.returncode)


def diff_bbox(a_path, b_path, dev, region='frame_right'):
    a = np.array(Image.open(a_path).convert('RGB')).astype(int)
    c = np.array(Image.open(b_path).convert('RGB')).astype(int)
    d = np.abs(a - c).max(axis=2)
    W, H = UNITS[dev]
    if region == 'frame_right':
        x0, x1, y0, y1 = int(0.67 * W), W, int(0.40 * H), int(0.62 * H)
    else:
        x0, x1, y0, y1 = 0, W, 0, H
    sub = d[y0:y1, x0:x1]
    ys, xs = np.nonzero(sub > 30)
    if len(xs) == 0:
        return '  region %s: 0 px >30' % region
    bx0, by0, bx1, by1 = TOPCOVER[dev]
    bw, bh = bx1 - bx0, by1 - by0
    ax0, ax1 = xs.min() + x0, xs.max() + x0
    ay0, ay1 = ys.min() + y0, ys.max() + y0
    return ('  region %s: %d px >30, screen bbox x%d-%d y%d-%d, cover-frac x%.4f-%.4f y%.4f-%.4f'
            % (region, len(xs), ax0, ax1, ay0, ay1,
               (ax0 - bx0) / bw, (ax1 - bx0) / bw, (ay0 - by0) / bh, (ay1 - by0) / bh))


def shot(num, m, dev, suffix):
    return os.path.join(SHOTS, '%d_topcover_counter_%s_%s_%s.png' % (num, m, dev, suffix))


def main():
    for dev in ('tablet', 'phone'):
        OUT.append('=== %s · A/B static (five machines) ===' % dev)
        for a, b, m in COUNTER[dev]:
            OUT.append('-- %s %d vs %d' % (m, a, b))
            OUT.append(run_gate(shot(a, m, dev, 'a'), shot(b, m, dev, 'b')))
        OUT.append('')
        OUT.append('=== %s · incremental diff vs predecessor batch (4340–4351) ===' % dev)
        for m in MACHINES:
            old = OLD[dev][m]
            old_name = '%d_topcover_recolor_%s_%s%s.png' % (old, m, dev, '_a' if m == '1920s' else '')
            new = [x for x in COUNTER[dev] if x[2] == m][0][0]
            new_name = '%d_topcover_counter_%s_%s_a.png' % (new, m, dev)
            OUT.append('-- %s old=%d new=%d' % (m, old, new))
            OUT.append(run_gate(os.path.join(SHOTS, old_name), os.path.join(SHOTS, new_name)))
            OUT.append(diff_bbox(os.path.join(SHOTS, old_name), os.path.join(SHOTS, new_name), dev))
        OUT.append('')
        OUT.append('=== %s · vs current gate baselines (pre-recolor; known baseline debt) ===' % dev)
        for m in ('1920s', '1930s', '1950s', '1960s'):
            new = [x for x in COUNTER[dev] if x[2] == m][0][0]
            new_name = '%d_topcover_counter_%s_%s_a.png' % (new, m, dev)
            OUT.append('-- %s baseline=%s new=%d' % (m, BASELINE[dev][m], new))
            OUT.append(run_gate(os.path.join(SHOTS, BASELINE[dev][m]), os.path.join(SHOTS, new_name)))
        OUT.append('')
    out = os.path.join(ROOT, 'docs', 'evidence', 'audit', 'topcover-counter-gate.txt')
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(OUT) + '\n')
    print('written', out)
    print('\n'.join(OUT))


if __name__ == '__main__':
    main()
