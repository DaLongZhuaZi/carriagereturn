"""墨色系统批（ink/per-line-ribbon）· 像素验收。

用法：python -I tools/_ink_perline_px.py > docs/evidence/audit/ink-perline-pixels.txt

读 docs/evidence 里的状态 JSON（文本行 px bbox）与双机截图，输出：
  1) 打字页逐行墨色（before 基底单色 / after 逐行三色）；
  2) 切蓝前后首行区域差异（before 整行变色 / after 0）；
  3) 导出 PNG（墨色开：逐行黑/蓝/红；墨色关：全黑）。
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EVID = os.path.join(ROOT, 'docs', 'evidence')
SHOTS = os.path.join(ROOT, 'docs', 'shots')

# after 截图的编号（tablet 4352–4357 / phone 4358–4363）
AFTER_START = {'tablet': 4352, 'phone': 4358}
AFTER_SUFFIX = {
    'after-black': 'black_line',
    'after-after-blue': 'after_blue_switch',
    'after-blue': 'blue_line',
    'after-red': 'red_line',
}
BEFORE_FILES = {
    'black': 'ink-perline-before-%s-3893-black.png',
    'after-blue': 'ink-perline-before-%s-3894-after-blue.png',
    'blue': 'ink-perline-before-%s-3895-blue.png',
}
LINE_W = {'tablet': 260, 'phone': 200}


def load(path: str) -> np.ndarray:
    return np.array(Image.open(path).convert('RGB')).astype(float)


def ink_color(path: str, box, width: int, th: float = 100.0):
    """行 bbox 左侧 width px 内、亮度 < th 的像素均值（近似该行墨色）。"""
    a = load(path)
    x0, y0, x1, y1 = box
    r = a[y0:y1, x0:min(x1, x0 + width)].reshape(-1, 3)
    lum = r.mean(axis=1)
    m = r[lum < th]
    if len(m) < 20:
        m = r[lum < 130]
    return tuple(round(float(v), 1) for v in m.mean(axis=0)), int(len(m))


def region_diff(a_path: str, b_path: str, box) -> tuple[int, int, int]:
    a, b = load(a_path), load(b_path)
    x0, y0, x1, y1 = box
    d = np.abs(a[y0:y1, x0:x1] - b[y0:y1, x0:x1])
    return int(d.max()), int((d.max(axis=2) > 30).sum()), (x1 - x0) * (y1 - y0)


def main() -> None:
    print('墨色系统批 像素验收（阈值口径：行内亮度<100 像素均值）')
    for dev in ('tablet', 'phone'):
        w = LINE_W[dev]
        print()
        print('== 打字页 before（基底 663ad95：整纸单色）', dev)
        bd = json.load(open(os.path.join(EVID, 'ink-perline-before-%s-state.json' % dev), encoding='utf-8'))
        states = bd['states']
        files = [BEFORE_FILES['black'], BEFORE_FILES['after-blue'], BEFORE_FILES['blue']]
        for st, f in zip(states, files):
            p = os.path.join(EVID, f % dev)
            print(' ', st['tag'], [(t['text'],) + ink_color(p, t['bounds'], w) for t in st['texts']])
        box = states[0]['texts'][0]['bounds']
        mx, n, tot = region_diff(os.path.join(EVID, BEFORE_FILES['black'] % dev),
                                 os.path.join(EVID, BEFORE_FILES['after-blue'] % dev), box)
        print('  切蓝前后首行区域 diff max=%d 超阈px=%d/%d（基底会整行变色）' % (mx, n, tot))

        print('== 打字页 after（本批：逐行墨色）', dev)
        ad = json.load(open(os.path.join(EVID, 'ink-perline-after-%s-state.json' % dev), encoding='utf-8'))
        start = AFTER_START[dev]
        for st in ad['states']:
            f = '%d_ink_perline_%s_%s.png' % (start + list(AFTER_SUFFIX).index(st['tag']), dev,
                                              AFTER_SUFFIX[st['tag']])
            p = os.path.join(SHOTS, f)
            print(' ', st['tag'], [(t['text'],) + ink_color(p, t['bounds'], w) for t in st['texts']])
        box2 = ad['states'][0]['texts'][0]['bounds']
        p_black = os.path.join(SHOTS, '%d_ink_perline_%s_black_line.png' % (start, dev))
        p_blue = os.path.join(SHOTS, '%d_ink_perline_%s_after_blue_switch.png' % (start + 1, dev))
        mx, n, tot = region_diff(p_black, p_blue, box2)
        print('  切蓝前后首行区域 diff max=%d 超阈px=%d/%d（本批旧行不变）' % (mx, n, tot))

        print('== 导出 PNG', dev)
        for tag in ('ink_on', 'ink_off'):
            p = os.path.join(EVID, 'ink-perline-export-%s-%s.png' % (dev, tag))
            if not os.path.exists(p):
                print('  missing', p)
                continue
            im = Image.open(p)
            s = im.size[0] / 1080.0
            rows = []
            for i, name in enumerate(('line1', 'line2', 'line3')):
                y = int(630 * s + i * 34 * s)
                box3 = (int(80 * s), y, int(80 * s) + int(540 * s), y + int(34 * s))
                rows.append((name,) + ink_color(p, box3, int(540 * s), th=120))
            title = ink_color(p, (int(80 * s), int(96 * s), int(80 * s) + int(620 * s), int(96 * s) + int(72 * s)),
                              int(620 * s), th=120)
            print(' ', tag, im.size, rows, 'title', title)


if __name__ == '__main__':
    main()
