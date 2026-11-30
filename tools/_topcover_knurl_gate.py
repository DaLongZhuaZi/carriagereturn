"""顶盖滚花轮重生成批：门图证据汇总。

三节：
  1) A/B 静止门：双机五机型各 A vs B，四区 0.00% 才算 PASS；
  2) 增量差异定位：新图 vs 上一批同机型实拍（平板 4352/4354/4356/4358/4360，
     手机 4362/4364/4366/4368/4370），四区数值 + 超阈像素 bbox，证明差异只在滚花轮足迹内；
  3) vs 现行门图基线：只报数值与已知基线债，**不替换基线**（AGENTS §5 仪式，须批准人确认）。

用法：python -I tools/_topcover_knurl_gate.py
输出：docs/evidence/audit/topcover-knurl-gate.txt
"""
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
OUT = []

MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
NEW = {
    'tablet': {'1920s': 4390, '1930s': 4392, '1950s': 4394, '1960s': 4396, '2020s': 4398},
    'phone': {'1920s': 4400, '1930s': 4402, '1950s': 4404, '1960s': 4406, '2020s': 4408},
}
OLD = {
    'tablet': {'1920s': 4352, '1930s': 4354, '1950s': 4356, '1960s': 4358, '2020s': 4360},
    'phone': {'1920s': 4362, '1930s': 4364, '1950s': 4366, '1960s': 4368, '2020s': 4370},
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
UNITS = {'tablet': (1600, 2560), 'phone': (1224, 2776)}
REGIONS = {
    'keyboard': (0.00, 1.00, 0.62, 0.98),
    'frame_left': (0.00, 0.33, 0.40, 0.62),
    'frame_mid': (0.33, 0.67, 0.40, 0.62),
    'frame_right': (0.67, 1.00, 0.40, 0.62),
}


def say(s=''):
    print(s)
    OUT.append(s)


def run_gate(a, b):
    env = dict(os.environ)
    env['PYTHONIOENCODING'] = 'utf-8'
    p = subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'gate-compare.py'), a, b],
                       capture_output=True, text=True, encoding='utf-8', errors='replace', env=env)
    return p.stdout.rstrip() + ('\n[exit %d]' % p.returncode)


def region_diff(a_path, b_path, dev, region, wheel_box):
    a = np.array(Image.open(a_path).convert('RGB')).astype(int)
    b = np.array(Image.open(b_path).convert('RGB')).astype(int)
    d = np.abs(a - b).max(axis=2)
    W, H = UNITS[dev]
    rx0, rx1, ry0, ry1 = REGIONS[region]
    x0, x1, y0, y1 = int(rx0 * W), int(rx1 * W), int(ry0 * H), int(ry1 * H)
    sub = d[y0:y1, x0:x1]
    ys, xs = np.nonzero(sub > 30)
    if len(xs) == 0:
        return '  region %s: 0 px >30' % region
    wx0, wy0, wx1, wy1 = wheel_box
    abs_x0, abs_x1 = xs.min() + x0, xs.max() + x0
    abs_y0, abs_y1 = ys.min() + y0, ys.max() + y0
    inside = (abs_x0 >= wx0 and abs_x1 <= wx1 and abs_y0 >= wy0 and abs_y1 <= wy1)
    return ('  region %s: %d px >30, screen bbox x%d-%d y%d-%d, wheel %s => %s'
            % (region, len(xs), abs_x0, abs_x1, abs_y0, abs_y1,
               (wx0, wy0, wx1, wy1), 'YES' if inside else 'NO'))


def shot(num, m, dev, suffix, prefix='topcover_knurl'):
    return os.path.join(SHOTS, '%d_%s_%s_%s_%s.png' % (num, prefix, m, dev, suffix))


def main():
    for dev in ('tablet', 'phone'):
        with open(os.path.join(EVID, 'topcover-knurl-%s-state.json' % dev), encoding='utf-8') as f:
            states = {s['machine']: s for s in json.load(f)}
        say('=== %s · A/B static (five machines) ===' % dev)
        for m in MACHINES:
            say('-- %s %d vs %d' % (m, NEW[dev][m], NEW[dev][m] + 1))
            say(run_gate(shot(NEW[dev][m], m, dev, 'a'), shot(NEW[dev][m] + 1, m, dev, 'b')))
        say('')
        say('=== %s · incremental region values vs predecessor batch ===' % dev)
        for m in MACHINES:
            oldp = shot(OLD[dev][m], m, dev, 'a', prefix='topcover_counter')
            newp = shot(NEW[dev][m], m, dev, 'a')
            say('-- %s old=%d new=%d' % (m, OLD[dev][m], NEW[dev][m]))
            say(run_gate(oldp, newp))
            box = tuple(states[m]['wheel'])
            for region in ('keyboard', 'frame_left', 'frame_mid', 'frame_right'):
                say(region_diff(newp, oldp, dev, region, box))
        say('')
        say('=== %s · vs current gate baselines (report only; NOT replaced) ===' % dev)
        for m in ('1920s', '1930s', '1950s', '1960s'):
            say('-- %s baseline=%s new=%d' % (m, BASELINE[dev][m], NEW[dev][m]))
            say(run_gate(os.path.join(SHOTS, BASELINE[dev][m]), shot(NEW[dev][m], m, dev, 'a')))
        say('')

    out = os.path.join(EVID, 'topcover-knurl-gate.txt')
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(OUT) + '\n')
    print('written', out)


if __name__ == '__main__':
    main()
