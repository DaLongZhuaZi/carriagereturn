#!/usr/bin/env python3
"""Stage 5 gate baseline re-shoot for fix/lamp-paper-full-cover (2026-11-29).

Per device: bm clean -> empty paper, lamp on, Courier Prime; switch machine via the
theme page pills; A/B shots 1.2s apart; gate-compare A vs B (four regions must be
0.00% / max 0); replace the baseline file with the B frame.

Baselines:
  tablet: 3578 (1920s), 1084 (1930s), 1085 (1950s), 1086 (1960s)
  phone:  3579 (1920s), 1017 (1930s), 1018 (1950s), 1019 (1960s)

Writes docs/evidence/audit/lamp-paper-stage5-gate.txt and copies the old baselines
to docs/evidence/audit/.gate-old-<name> for the vs-old analysis.
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _lamp_dev as L

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / 'docs' / 'shots'
EVID = ROOT / 'docs' / 'evidence' / 'audit'

DEVICES = {
    'tablet': dict(dev=L.TABLET, w=1600, h=2560, status_h=104,
                   pills={'1920s': (186, 861), '1930s': (487, 861),
                          '1950s': (788, 861), '1960s': (1090, 861)},
                   files={'1920s': '3578_1920s_gate_tablet.png',
                          '1930s': '1084_1930s_baseline30_tablet_v13b.png',
                          '1950s': '1085_1950s_baseline30_tablet_v13b.png',
                          '1960s': '1086_1960s_baseline30_tablet_v13b.png'},
                   first=4206),
    'phone': dict(dev=L.PHONE, w=1224, h=2776, status_h=132,
                  pills={'1920s': (159, 1224), '1930s': (377, 1224),
                         '1950s': (595, 1224), '1960s': (813, 1224)},
                  files={'1920s': '3579_1920s_gate_phone.png',
                         '1930s': '1017_1930s_baseline30_phone.png',
                         '1950s': '1018_1950s_baseline30_phone.png',
                         '1960s': '1019_1960s_baseline30_phone.png'},
                  first=4214),
}

OUT: list[str] = []


def say(s: str = '') -> None:
    print(s)
    OUT.append(s)


def img(path) -> np.ndarray:
    return np.array(Image.open(path).convert('RGB')).astype(float)


def fresh_start(d: dict, name: str) -> None:
    L.dev(d['dev'])
    L.sh('bm clean -n com.dlzz.carriagereturn -d', timeout=60)
    L.launch(wait=9)
    wins = L.dump_all()
    hits = L.by_text('跳过', wins)
    if hits:
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(1.2)
        wins = L.dump_all()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit(f'{name}: no start button')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.0)


def go_home() -> None:
    wins = L.dump_all()
    if L.by_id('p35_paper', wins) or L.by_id('p26_stage', wins):
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.6)


def open_theme() -> None:
    wins = L.dump_all()
    hits = L.by_text('主题', wins)
    if not hits:
        raise SystemExit('theme nav not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = L.center(h[1])
    L.tap(x, y)
    time.sleep(2.0)


def switch_machine(d: dict, machine: str) -> None:
    go_home()
    open_theme()
    x, y = d['pills'][machine]
    L.tap(x, y)
    time.sleep(1.2)
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.6)
    wins = L.dump_all()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('start button not found after theme')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.0)


def gate_ab(a: str, b: str, json_path: Path) -> dict:
    cmd = [sys.executable, str(ROOT / 'tools' / 'gate-compare.py'), str(a), str(b), '--json', str(json_path)]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if not json_path.exists():
        raise SystemExit(f'gate-compare failed: {p.stdout} {p.stderr}')
    return json.loads(json_path.read_text(encoding='utf-8'))


def frame_left_mean(path) -> tuple[float, float, float]:
    a = img(path)
    H, W, _ = a.shape
    return tuple(round(float(v), 1) for v in a[int(0.40 * H):int(0.62 * H), 0:int(0.33 * W)].mean(axis=(0, 1)))


def main() -> None:
    EVID.mkdir(parents=True, exist_ok=True)
    say('lamp-paper-full-cover stage 5 gate baseline re-shoot (2026-11-29)')
    say('state: bm clean -> empty paper, default Courier Prime, lamp on; machine switched via theme pills')
    say()

    results: dict[str, dict[str, dict]] = {}
    for name, d in DEVICES.items():
        fresh_start(d, name)
        L.dev(d['dev'])
        results[name] = {}
        for i, machine in enumerate(('1920s', '1930s', '1950s', '1960s')):
            if i > 0:
                switch_machine(d, machine)
            time.sleep(0.6)
            n = d['first'] + i * 2
            a_path = L.shot(f'{n}_lamp_paper_{name}_{machine}_gate_a')
            time.sleep(1.2)
            b_path = L.shot(f'{n + 1}_lamp_paper_{name}_{machine}_gate_b')
            jp = EVID / f'.gate-{name}-{machine}.json'
            res = gate_ab(a_path, b_path, jp)
            old = SHOTS / d['files'][machine]
            old_copy = EVID / f'.gate-old-{name}-{machine}.png'
            if old.exists():
                shutil.copyfile(old, old_copy)
            # new baseline = B frame
            shutil.copyfile(b_path, old)
            results[name][machine] = dict(
                a=a_path, b=b_path, baseline=str(old), old=str(old_copy) if old_copy.exists() else None,
                gate=res, frame_left=frame_left_mean(b_path))
            regs = res['regions']
            say(f'{name} {machine}: A/B 4-region ' +
                ' '.join(f"{k}={v['percent']:.2f}%/max{v['max_channel_diff']}" for k, v in regs.items()) +
                f" -> {res['verdict']}")
            jp.unlink(missing_ok=True)

        # pairwise full-image mean difference between the four machines (switch sanity)
        say(f'{name} machine switch sanity (full-image mean |diff| between B frames):')
        ms = ('1920s', '1930s', '1950s', '1960s')
        for i in range(len(ms)):
            for j in range(i + 1, len(ms)):
                a = img(results[name][ms[i]]['b'])
                b = img(results[name][ms[j]]['b'])
                say(f'  {ms[i]} vs {ms[j]}: {np.abs(a - b).mean():.2f}')
        say()

    # vs old baselines
    say('== new baselines vs old baselines (four regions, threshold 30)')
    for name, d in DEVICES.items():
        for machine in ('1920s', '1930s', '1950s', '1960s'):
            r = results[name][machine]
            if not r['old']:
                continue
            jp = EVID / f'.gate-oldcmp-{name}-{machine}.json'
            res = gate_ab(r['old'], r['baseline'], jp)
            regs = res['regions']
            fm_old = frame_left_mean(r['old'])
            fm_new = r['frame_left']
            say(f'{name} {machine}: ' +
                ' '.join(f"{k}={v['percent']:.2f}%/max{v['max_channel_diff']}" for k, v in regs.items()) +
                f" | frame_left old {fm_old} new {fm_new} | {res['verdict']}")
            jp.unlink(missing_ok=True)
    say()

    # new baseline frame_left means
    say('== new baseline frame_left means (x0-0.33, y0.40-0.62)')
    for name in DEVICES:
        for machine in ('1920s', '1930s', '1950s', '1960s'):
            fm = results[name][machine]['frame_left']
            say(f'  {name} {machine}: {fm[0]},{fm[1]},{fm[2]}')
    say()

    out = EVID / 'lamp-paper-stage5-gate.txt'
    out.write_text('\n'.join(OUT) + '\n', encoding='utf-8')
    print('[written]', out)


if __name__ == '__main__':
    main()
