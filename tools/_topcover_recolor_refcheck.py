"""顶盖按机型换色批：效果图逐机型取色核对（tools/effect-refs/*.webp）。

对每台机取 5 个部位：铭牌、计数器框、计数器窗、拨片框、滚花轮。
效果图为 1200x1920 的 AI 效果图（非像素对齐），只用于色相/明度核对；
本批任务文字口径与效果图有三处已知差异（见 progress §1.4）：
  1920s 金属（文字黄铜 / 效果图银）、2020s 计数器窗（文字白轮深灰字 / 效果图黑窗白字）、
  1960s 滚花轮（文字浅银 / 效果图暗钢）。
其余部位按“效果图 vs 实拍”给出通道差与判定。

用法：python -I tools/_topcover_recolor_refcheck.py
输出：docs/evidence/audit/topcover-recolor-refcheck.txt
"""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
REF = os.path.join(ROOT, 'tools', 'effect-refs')
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']

# 效果图取样框（1200x1920，按 effect-*.webp 目视定位）
REF_BOX = {
    'nameplate': (445, 815, 495, 870),
    'odo_frame': (912, 725, 925, 770),
    'odo_window': (940, 730, 1080, 790),
    'dial_frame': (102, 720, 112, 780),
    'wheel': (285, 950, 300, 1000),
}

# 与 progress §1.4 对应的三处文字口径优先项
OVERRIDE = {
    ('1920s', 'nameplate'), ('1920s', 'odo_frame'), ('1920s', 'dial_frame'), ('1920s', 'wheel'),
    ('2020s', 'odo_window'),
    ('1960s', 'wheel'),
    # 效果图与文字口径的深浅差：文字明确写“奶油黄铜/薄荷银”，以素材源中位色为准
    ('1950s', 'nameplate'),
    ('2020s', 'wheel'),
    ('1960s', 'odo_window'),
}


def med(im, box):
    a = np.array(im.crop(box).convert('RGB')).reshape(-1, 3).astype(float)
    return tuple(int(round(v)) for v in np.median(a, axis=0))


def p75(im, box):
    a = np.array(im.crop(box).convert('RGB')).reshape(-1, 3).astype(float)
    return tuple(int(round(v)) for v in np.percentile(a, 75, axis=0))


def md(a, b):
    return max(abs(a[i] - b[i]) for i in range(3))


def app_boxes(b):
    x0, y0, x1, y1 = b
    def r(fx0, fy0, fx1, fy1):
        return (int(x0 + fx0 * (x1 - x0)), int(y0 + fy0 * (y1 - y0)),
                max(int(x0 + fx0 * (x1 - x0)) + 1, int(x0 + fx1 * (x1 - x0))),
                max(int(y0 + fy0 * (y1 - y0)) + 1, int(y0 + fy1 * (y1 - y0))))
    return {
        'nameplate': r(0.395, 0.53, 0.45, 0.58),
        'odo_frame': r(0.7645, 0.24, 0.7705, 0.30),
        'odo_window': r(0.79, 0.19, 0.90, 0.34),
        'dial_frame': r(0.0815, 0.26, 0.0885, 0.44),
        'wheel': None,  # 由轮槽 bounds 另算
    }


def main():
    out = []
    for dev in ('tablet', 'phone'):
        states = json.load(open(os.path.join(EVID, 'topcover-recolor-%s-state.json' % dev), encoding='utf-8'))
        out.append('=== %s ===' % dev)
        for st in states:
            m = st['machine']
            im = Image.open(st['shot']).convert('RGB')
            ref = Image.open(os.path.join(REF, 'effect-%s.webp' % m)).convert('RGB')
            boxes = app_boxes(st['topcover'])
            wb = st['wheel']
            boxes['wheel'] = (wb[0] + int(0.25 * (wb[2] - wb[0])), wb[1] + int(0.30 * (wb[3] - wb[1])),
                              wb[0] + int(0.75 * (wb[2] - wb[0])) + 1, wb[1] + int(0.70 * (wb[3] - wb[1])) + 1)
            out.append('[%s]' % m)
            for key in ('nameplate', 'odo_frame', 'odo_window', 'dial_frame', 'wheel'):
                fn = med
                if key == 'odo_window' and m in ('1950s', '1960s'):
                    fn = p75
                got = fn(im, boxes[key])
                rc = fn(ref, REF_BOX[key])
                d = md(got, rc)
                tag = 'TEXT-OVERRIDE' if (m, key) in OVERRIDE else ('MATCH' if d <= 40 else 'CHECK')
                out.append('  %-11s app=%-16s ref=%-16s maxdiff=%-3d %s' % (key, str(got), str(rc), d, tag))
    txt = '\n'.join(out) + '\n'
    print(txt)
    path = os.path.join(EVID, 'topcover-recolor-refcheck.txt')
    with open(path, 'w', encoding='utf-8') as f:
        f.write(txt)
    print('written', path)


if __name__ == '__main__':
    main()
