#!/usr/bin/env python3
"""Stage 4 interaction regression for fix/lamp-paper-full-cover (2026-11-29).

Per device (bm clean -> empty paper):
  * pull the chain 90px down: verify cap 22vp*sy / trigger 18vp*sy / recoil 110-70-50-40
    (over/fall/rise = 12/4/2 * sy) from hilog;
  * lamp-off persistence: shot -> cold start -> typing page -> shot, compare max 0;
  * type Q -> `committed ch=[q]`;
  * tap the export slot -> `direct export ok`;
  * system Back -> home page.

Writes docs/evidence/audit/lamp-paper-stage4-interaction.txt.
"""
from __future__ import annotations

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
    'tablet': dict(dev=L.TABLET, w=1600, h=2560, paper=(315, 741, 1285, 897),
                   chain=(132, 533), q=(264, 1836), slot=(1433, 167), status_h=104,
                   cap_vp=28.8, trigger_vp=24.0, over=15.7, fall=5.2, rise=2.6),
    'phone': dict(dev=L.PHONE, w=1224, h=2776, paper=(241, 880, 983, 1076),
                  chain=(101, 560), q=(202, 2179), slot=(1097, 181), status_h=132,
                  cap_vp=22.0, trigger_vp=18.0, over=12.0, fall=4.0, rise=2.0),
}

OUT: list[str] = []


def say(s: str = '') -> None:
    print(s)
    OUT.append(s)


def img(path: str) -> np.ndarray:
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
    b = L.by_id('p35_paper')
    if not b or tuple(b[0]) != tuple(d['paper']):
        raise SystemExit(f'{name}: paper bbox {b} != {d["paper"]}')


def goto_typing() -> None:
    wins = L.dump_all()
    if L.by_id('p35_paper', wins):
        return
    btn = L.by_id('home__start_btn', wins)
    if btn:
        x, y = L.center(btn[0])
        L.tap(x, y)
        time.sleep(3.0)


def main() -> None:
    EVID.mkdir(parents=True, exist_ok=True)
    say('lamp-paper-full-cover stage 4 interaction regression (2026-11-29)')
    say()

    for name, d in DEVICES.items():
        L.dev(d['dev'])
        fresh_start(d, name)
        say(f'== {name}')
        # ---- pull chain ----
        L.hilog_clear()
        x, y = d['chain']
        L.swipe(x, y, x, y + 90, 500)
        time.sleep(2.0)
        logs = L.logs('PullChain26|pullchain lamp', n=30)
        for line in logs.splitlines():
            if 'PullChain26' in line or 'pullchain lamp' in line:
                say('  ' + line.split('MainScreen: ')[-1].split('PullChain26: ')[-1])
        got = dict(cap=None, trigger=None, recoil=None, lamp=None)
        for line in logs.splitlines():
            if 'cap pull=' in line:
                got['cap'] = line.split('cap pull=')[1].split(' dy=')[0]
            if 'trigger pull=' in line:
                got['trigger'] = line.split('trigger pull=')[1].split()[0]
            if 'recoil over=' in line:
                got['recoil'] = line.split('recoil ')[1]
            if 'pullchain lamp on=' in line:
                got['lamp'] = line.split('pullchain lamp on=')[1].split()[0]
        say(f'  parsed: cap={got["cap"]} trigger={got["trigger"]} lamp={got["lamp"]}')
        say(f'  parsed recoil: {got["recoil"]}')
        cap_ok = got['cap'] is not None and abs(float(got['cap']) - d['cap_vp']) < 0.6
        trig_ok = got['trigger'] is not None and abs(float(got['trigger']) - d['trigger_vp']) < 0.6
        recoil_ok = got['recoil'] is not None and (
            f'over={d["over"]:.1f}' in got['recoil'] and f'fall={d["fall"]:.1f}' in got['recoil']
            and f'rise={d["rise"]:.1f}' in got['recoil']
            and 'overMs=110' in got['recoil'] and 'fallMs=70' in got['recoil']
            and 'riseMs=50' in got['recoil'] and 'settleMs=40' in got['recoil'])
        say(f'  checks: cap 22vp*sy={d["cap_vp"]} -> {cap_ok}; trigger 18vp*sy={d["trigger_vp"]} -> {trig_ok}; '
            f'recoil 110/70/50/40 + {d["over"]}/{d["fall"]}/{d["rise"]} -> {recoil_ok}; lamp toggled -> {got["lamp"]}')

        # ---- lamp-off persistence ----
        # The pull toggled the lamp off (it was on). Make sure it is off.
        if got['lamp'] != '0':
            L.tap(*d['chain'])
            time.sleep(1.4)
        pre = L.shot(f'_s4_{name}_off_pre')
        L.sh('aa force-stop com.dlzz.carriagereturn', timeout=40)
        time.sleep(1.0)
        L.sh('aa start -a EntryAbility -b com.dlzz.carriagereturn', timeout=40)
        time.sleep(9)
        goto_typing()
        time.sleep(1.2)
        post = L.shot(f'_s4_{name}_off_post')
        a = img(pre)
        b = img(post)
        h0 = d['status_h']
        dmax = np.abs(a - b)[h0:, :, :].max()
        dmax_paper = np.abs(a - b)[d['paper'][1]:d['paper'][3], d['paper'][0]:d['paper'][2], :].max()
        say(f'  lamp-off cold start: frame max (y>={h0}) = {dmax:.0f}, paper max = {dmax_paper:.0f}')

        # ---- typing Q ----
        L.hilog_clear()
        L.tap(*d['q'])
        time.sleep(1.2)
        qlog = L.logs('committed ch=', n=10)
        qline = [ln for ln in qlog.splitlines() if 'committed ch=' in ln]
        say(f'  type Q: {qline[-1].split("MainScreen: ")[-1] if qline else "NO LOG"}')
        # ---- export slot ----
        L.hilog_clear()
        L.tap(*d['slot'])
        time.sleep(2.0)
        elog = L.logs('direct export ok|export', n=15)
        eline = [ln for ln in elog.splitlines() if 'export' in ln]
        say(f'  export slot: {eline[-1].split("MainScreen: ")[-1] if eline else "NO LOG"}')
        # ---- system back ----
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.5)
        wins = L.dump_all()
        home = bool(L.by_id('home__hero', wins))
        stage = bool(L.by_id('p26_stage', wins))
        say(f'  system Back -> home={home} typing_stage={stage}')
        say()

    out = EVID / 'lamp-paper-stage4-interaction.txt'
    out.write_text('\n'.join(OUT) + '\n', encoding='utf-8')
    print('[written]', out)


if __name__ == '__main__':
    main()
