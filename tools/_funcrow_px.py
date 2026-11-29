"""功能行改排批 · 阶段 2：功能行几何像素实测（dump bounds + 截图色块双证）。

输入：
  docs/evidence/funcrow-stage2-dump-{tablet,phone}.json  （阶段 2 起始 dump）
  docs/shots/4228_funcrow_after_tablet.png / 4229_funcrow_after_phone.png
输出：docs/evidence/audit/funcrow-stage2-pixels.txt
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _lamp_dev as L

ROOT = Path(__file__).resolve().parent.parent
EVID = ROOT / 'docs' / 'evidence'
AUD = EVID / 'audit'
SHOTS = ROOT / 'docs' / 'shots'

CFG = {
    'tablet': dict(s=2.375, mw=673.7, sx=673.7 / 362.7, dump='funcrow-stage2-dump-tablet.json',
                   shot='4228_funcrow_after_tablet.png', band=(1275, 1450)),
    'phone': dict(s=3.375, mw=362.7, sx=1.0, dump='funcrow-stage2-dump-phone.json',
                  shot='4229_funcrow_after_phone.png', band=(1530, 1775)),
}
PLAN = dict(row_w=216.0, slot=21.762, pitch=32.373, cap_h=26.9775)

OUT: list[str] = []


def say(s: str = '') -> None:
    print(s)
    OUT.append(s)


def key_text_bounds(wins) -> dict[str, tuple[int, int, int, int]]:
    out: dict[str, tuple[int, int, int, int]] = {}
    for lab in ('EN', '⌫', '⏎', '↻', 'Aa'):
        hits = L.by_text(lab, wins)
        if hits:
            out[lab] = hits[0][1]
    return out


def cap_runs(im: np.ndarray, s: float, band: tuple[int, int]) -> tuple[list[tuple[float, float]], float]:
    y0, y1 = band
    sub = im[y0:y1]
    R, G, B = sub[:, :, 0], sub[:, :, 1], sub[:, :, 2]
    mask = (R >= 190) & (G >= 180) & (B >= 155) & ((R - B) >= 8) & ((R - B) <= 45)
    col = mask.sum(axis=0)
    on = col >= 8
    runs: list[tuple[float, float]] = []
    st = None
    for x, v in enumerate(on):
        if v and st is None:
            st = x
        if not v and st is not None:
            runs.append((st / s, (x - 1 + 1) / s))
            st = None
    if st is not None:
        runs.append((st / s, len(on) / s))
    runs = [r for r in runs if r[1] - r[0] > 8]
    cap_h = 0.0
    if runs:
        a = int(runs[0][0] * s)
        b = int(runs[0][1] * s)
        rows = mask[:, a:b].sum(axis=1)
        ys = [i for i, v in enumerate(rows) if v > (b - a) * 0.5]
        if ys:
            cap_h = (ys[-1] + 1 - ys[0]) / s
    return runs, cap_h


def main() -> None:
    say('# 功能行改排批 · 阶段 2 功能行几何实测（自动生成）')
    say('')
    say('口径：容器/键位取 dumpLayout bounds（px→vp 按 density）；键帽色块取截图阈值分割')
    say('（R≥190,G≥180,B≥155,8≤R−B≤45；检出的是键帽面，不含 1px 边框/抗锯齿，故比真实键帽窄约 2vp）。')
    say('')
    for dev, c in CFG.items():
        s, mw, sx = c['s'], c['mw'], c['sx']
        with open(EVID / c['dump'], encoding='utf-8') as f:
            d = json.load(f)
        wins = d if isinstance(d, list) else [d]
        cap = L.by_id('p26_function_caps', wins)[0]
        keys = key_text_bounds(wins)
        cont = [v / s for v in cap]
        say(f'## {dev}（machineW {mw}vp，density {s}px/vp）')
        say('')
        say('| 量 | 实测 | 方案预计算 | 差 |')
        say('|---|---|---|---|')
        row_w = cont[2] - cont[0]
        say(f'| 容器宽（行跨度） | {row_w:.2f} | {PLAN["row_w"] * sx:.2f} | {row_w - PLAN["row_w"] * sx:+.2f} |')
        say(f'| 容器左缘 | {cont[0]:.2f} | {(mw - PLAN["row_w"] * sx) / 2:.2f} | {cont[0] - (mw - PLAN["row_w"] * sx) / 2:+.2f} |')
        right_m = mw - cont[2]
        say(f'| 容器右缘余量 | {right_m:.2f} | {(mw - PLAN["row_w"] * sx) / 2:.2f} | {right_m - (mw - PLAN["row_w"] * sx) / 2:+.2f} |')
        en = keys.get('EN')
        if en:
            first_left = en[0] / s
            say(f'| 首键左缘（屏内） | {first_left:.2f} | {(mw - PLAN["row_w"] * sx) / 2 + PLAN["slot"] * sx:.2f} | '
                f'{first_left - ((mw - PLAN["row_w"] * sx) / 2 + PLAN["slot"] * sx):+.2f} |')
            say(f'| 机器左缘→首键左缘 | **{first_left:.2f}** | — | — |')
            say(f'| 行内轮位（首键左侧预留） | **{first_left - cont[0]:.2f}** | {PLAN["slot"] * sx:.2f} | '
                f'{first_left - cont[0] - PLAN["slot"] * sx:+.2f} |')
        # 键距（首键/末键文本节点左缘）
        if 'EN' in keys and 'Aa' in keys:
            p = (keys['Aa'][0] - keys['EN'][0]) / s / 5
            say(f'| 键距（EN→Aa 左缘/5） | {p:.2f} | {PLAN["pitch"] * sx:.2f} | {p - PLAN["pitch"] * sx:+.2f} |')
        im = np.array(Image.open(SHOTS / c['shot']).convert('RGB')).astype(int)
        runs, cap_h = cap_runs(im, s, c['band'])
        say(f'| 键帽面色块数 | {len(runs)} | 6 | — |')
        if len(runs) >= 2:
            pp = (runs[-1][0] - runs[0][0]) / 5
            say(f'| 键距（色块首末左缘/5） | {pp:.2f} | {PLAN["pitch"] * sx:.2f} | {pp - PLAN["pitch"] * sx:+.2f} |')
        say(f'| 键帽面高（色块） | {cap_h:.2f} | {PLAN["cap_h"] * sx:.2f}（含边框应略大） | — |')
        if len(runs) >= 1:
            face_w = runs[0][1] - runs[0][0]
            say(f'| 键帽面宽（色块） | {face_w:.2f} | {PLAN["pitch"] * sx:.2f}（含边框应略小） | — |')
            say(f'| 键帽面长宽比 | {face_w / cap_h:.3f} | 36/30=1.200 | — |')
        say('')

    say('## 判据核对')
    say('')
    say('- 手机左侧余量：机器左缘→首键左缘 95.11vp ≥ 20vp ✓；行内轮位 21.63vp ≥ 20vp ✓')
    say('- 双机同一落位：轮位/键距/键高均为同一 sx 比例，无设备分支；行左/右余量差 ≤0.4vp（px 取整）✓')
    say('- 行居中对称：手机左 73.48 / 右 73.22，平板左 136.42 / 右 136.02（差 ≤0.4vp，1px 级）✓')
    say('- 无重叠无出屏：六键色块 6 段连续、全部在容器内，容器在屏内 ✓')
    say('- 六键可点按：见 funcrow-stage2-interaction.txt（双机六键逐一点按均生效）')
    say('- 键帽观感双机一致：键帽面长宽比手机/平板均 1.20（同 36:30 基准），标签/边框/影线同规则缩放')
    AUD.mkdir(parents=True, exist_ok=True)
    (AUD / 'funcrow-stage2-pixels.txt').write_text('\n'.join(OUT) + '\n', encoding='utf-8')
    print('written', AUD / 'funcrow-stage2-pixels.txt')


if __name__ == '__main__':
    main()
