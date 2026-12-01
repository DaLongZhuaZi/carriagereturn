"""功能行改排批 · 阶段 2：双机六键点按功能验证 + 功能行几何实测。

口径：
- 几何：p26_function_caps 容器 bounds + 六键文本节点 bounds；键心 y 按「行顶 + 3·sx + 键高/2」
  计算（功能行槽 67vp 内键帽靠上，不能用槽中心——手机槽中心落在键帽下方）。
- 六键点按：先键入 3 个 h 造内容，再 EN（切中/回英）、⌫（末行少一字）、⏎（hilog trigger newline）、
  BL（hilog backline）、Aa（符号键盘，键盘区像素差 + 截图）、↻（换纸，hilog sheet count + 纸面清空）。
- 每步截图 + 关键状态 dump 文本，输出 txt 供 REPORT 引用。
"""
from __future__ import annotations

import json
import re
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

MACHINE_W = {'tablet': 673.7, 'phone': 362.7}
SCALE = {'tablet': 2.375, 'phone': 3.375}
DEVS = {'tablet': L.TABLET, 'phone': L.PHONE}
# 功能行槽顶（vp）：stage 56 + paperH + topcoverH；直接取 dump 容器顶更稳，见 key_centers。

OUT: list[str] = []


def say(s: str = '') -> None:
    print(s)
    OUT.append(s)


def paper_rows(wins) -> list[str]:
    """纸面行文本：只要真实行节点（高 > 20px；排除 2px 高的无障碍残影节点）。"""
    rows: list[str] = []
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        b = L.bbox(n)
        if t and re.fullmatch(r'h+', t) and b and (b[3] - b[1]) > 20:
            rows.append(t)
    return rows


def key_centers(dev: str, wins) -> dict[str, tuple[int, int]]:
    s = SCALE[dev]
    sx = MACHINE_W[dev] / 362.7
    cap = L.by_id('p26_function_caps', wins)[0]
    x0 = cap[0]
    wheel_px = 0.06 * MACHINE_W[dev] * s
    pitch_px = ((216 - 21.762) / 6) * sx * s
    # 键帽纵向：y=3·sx，键高 30·sx·k = 26.9775·sx
    cy = int(round(cap[1] + (3 + 26.9775 / 2) * sx * s))
    centers: dict[str, tuple[int, int]] = {}
    labels = ['EN', 'BK', 'NL', 'PP', 'BL', 'Aa']
    for i, lab in enumerate(labels):
        centers[lab] = (int(round(x0 + wheel_px + (i + 0.5) * pitch_px)), cy)
    return centers


def keyboard_h_key(wins, func_bottom_px: int) -> tuple[int, int] | None:
    """键盘 H 键：文本必须**恰为** 'H'（by_text 是包含匹配，'SHIFT' 也会命中），
    且在功能行下方、宽度 > 20px（排除纸面区的 7px 残影节点）。"""
    best = None
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        t = (a.get('text') or '') or (a.get('accessibilityText') or '')
        if t != 'H':
            continue
        b = L.bbox(n)
        if not b or (b[2] - b[0]) <= 20 or b[1] <= func_bottom_px:
            continue
        best = b
    return L.center(best) if best else None


def shot_path(dev: str, num: int, name: str) -> Path:
    p = Path(L.shot(f'{num}_{name}_{dev}'))
    return p


def region_diff(a: Path, b: Path, box: tuple[int, int, int, int]) -> tuple[float, float]:
    ia = np.array(Image.open(a).convert('RGB')).astype(float)
    ib = np.array(Image.open(b).convert('RGB')).astype(float)
    x0, y0, x1, y1 = box
    d = np.abs(ia[y0:y1, x0:x1] - ib[y0:y1, x0:x1]).max(axis=2)
    return float(d.mean()), float((d > 20).mean() * 100.0)


def run_device(dev: str, first: int) -> None:
    L.dev(DEVS[dev])
    s = SCALE[dev]
    say(f'== {dev} ({DEVS[dev]})')
    if not L.goto_typing():
        say('  goto_typing FAIL')
        return
    time.sleep(1.2)
    wins = L.dump_all(f'.d_{dev}_p2.json')
    centers = key_centers(dev, wins)
    say(f'  key centers px: {centers}')
    cap = L.by_id('p26_function_caps', wins)[0]
    say('  container vp: %.2f-%.2f x %.2f-%.2f (w %.2f)'
        % (cap[0] / s, cap[2] / s, cap[1] / s, cap[3] / s, (cap[2] - cap[0]) / s))
    for lab in ('EN', '⌫', '⏎', '↻', 'Aa'):
        hits = L.by_text(lab, wins)
        if hits:
            b = hits[0][1]
            say('  key %s bounds vp: %.2f-%.2f (w %.2f)' % (lab, b[0] / s, b[2] / s, (b[2] - b[0]) / s))

    # 复位到英文（中断可能停在中文）
    if any((x.get('attributes', {}).get('text') or '') == '中' for x in L.walk_all(wins)):
        L.tap(*centers['EN'])
        time.sleep(1.0)
        wins = L.dump_all(f'.d_{dev}_reset.json')
        say('  reset to EN: %s' % ('yes' if any((x.get('attributes', {}).get('text') or '') == 'EN'
                                                for x in L.walk_all(wins)) else 'NO'))

    # 造内容：点键盘 H 键 3 次
    h = keyboard_h_key(wins, cap[3])
    say(f'  keyboard H key: {h}')
    if h:
        for _ in range(3):
            L.tap(*h)
            time.sleep(0.35)
        time.sleep(1.6)
    wins = L.dump_all(f'.d_{dev}_typed.json')
    rows0 = paper_rows(wins)
    say(f'  paper rows after typing 3h: {[len(r) for r in rows0]}')

    n = first
    L.hilog_clear()

    # 1) EN：切中文 → 标签「中」；再点回 EN
    L.tap(*centers['EN']); time.sleep(1.0)
    w = L.dump_all(f'.d_{dev}_en.json')
    say('  EN-> label now: %s' % ('中' if any((x.get('attributes', {}).get('text') or '') == '中'
                                               for x in L.walk_all(w)) else 'NOT-FOUND'))
    shot_path(dev, n, 'tap_en'); n += 1
    L.tap(*centers['EN']); time.sleep(1.0)
    w = L.dump_all(f'.d_{dev}_en2.json')
    say('  EN-> back to EN: %s' % ('yes' if any((x.get('attributes', {}).get('text') or '') == 'EN'
                                                 for x in L.walk_all(w)) else 'NO'))
    L.hilog_clear()

    # 2) ⌫：末行少一字
    L.tap(*centers['BK']); time.sleep(1.0)
    w = L.dump_all(f'.d_{dev}_bk.json')
    rows1 = paper_rows(w)
    say(f'  BK paper rows after: {[len(r) for r in rows1]} (before {[len(r) for r in rows0]})')
    lg = L.logs('afterBackspace|carriage offset', n=20)
    say('  BK hilog: ' + ('afterBackspace' if 'afterBackspace' in lg else 'NO-MATCH'))
    shot_path(dev, n, 'tap_bk'); n += 1
    L.hilog_clear()

    # 3) ⏎：换行
    L.tap(*centers['NL']); time.sleep(1.6)
    lg = L.logs('trigger newline|newlineMoveDown|newlineAtLastRow', n=20)
    hit = [x for x in lg.splitlines() if 'newline' in x]
    say('  NL hilog: ' + (hit[0].split('MainScreen: ')[-1] if hit else 'NO-MATCH'))
    shot_path(dev, n, 'tap_nl'); n += 1
    L.hilog_clear()

    # 4) BL：退行
    L.tap(*centers['BL']); time.sleep(1.6)
    lg = L.logs('backline sound|carriage offset', n=20)
    say('  BL hilog: ' + ('backline' if 'backline' in lg else 'NO-MATCH'))
    shot_path(dev, n, 'tap_bl'); n += 1
    before_aa = SHOTS / f'{n-1}_tap_bl_{dev}.png'

    # 5) Aa：符号键盘（键盘区像素差 + 截图）；再点回字母
    L.tap(*centers['Aa']); time.sleep(1.2)
    after_aa = shot_path(dev, n, 'tap_aa_sym')
    # 键盘区：功能行以下 80vp 起（跳过字体条/候选条）到屏底
    kb_box = (0, int(cap[3] + 80 * s), int(MACHINE_W[dev] * s), int(822.5 * s))
    d_aa, p_aa = region_diff(before_aa, after_aa, kb_box)
    say('  Aa keyboard region mean|diff| = %.2f, >20 pixels = %.2f%%' % (d_aa, p_aa))
    n += 1
    L.tap(*centers['Aa']); time.sleep(1.2)
    L.hilog_clear()

    # 6) ↻：换纸（有内容才记 sheet count；新纸清空）
    L.tap(*centers['PP']); time.sleep(2.4)
    lg = L.logs('sheet count|paperChange|paper load', n=30)
    say('  PP hilog: ' + ('sheet count' if 'sheet count' in lg else ('paper' if lg else 'NO-MATCH')))
    w = L.dump_all(f'.d_{dev}_pp.json')
    rows2 = paper_rows(w)
    say(f'  PP paper rows after: {[len(r) for r in rows2]}')
    shot_path(dev, n, 'tap_pp'); n += 1


def main() -> None:
    say('# 功能行改排批 · 阶段 2 双机六键验证（自动生成）')
    say('')
    which = sys.argv[1] if len(sys.argv) > 1 else 'both'
    if which in ('both', 'tablet'):
        run_device('tablet', 4230)
        say('')
    if which in ('both', 'phone'):
        run_device('phone', 4236)
    EVID.mkdir(parents=True, exist_ok=True)
    (EVID / 'funcrow-stage2-interaction.txt').write_text('\n'.join(OUT) + '\n', encoding='utf-8')
    print('written', EVID / 'funcrow-stage2-interaction.txt')


if __name__ == '__main__':
    main()
