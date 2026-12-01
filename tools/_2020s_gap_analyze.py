# -*- coding: utf-8 -*-
"""2020s 素材缺口与铭牌分机型批：门图/像素分析（2026-12-02）。

用法：
  python -I tools/_2020s_gap_analyze.py tablet
  python -I tools/_2020s_gap_analyze.py phone

输出：
  docs/evidence/audit/2020s-gap-gate-<dev>.json
  docs/evidence/audit/2020s-gap-pixels-<dev>.txt
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
STATE = os.path.join(EVID, '2020s-gap-shots-state-%s.json' % DEV)
STATUS_H = 140  # 顶部状态栏排除带（平板 2560×0.05≈128，手机 2776×0.05≈139）
THRESHOLD = 30
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
REGIONS = [
    ('keyboard', 0.00, 1.00, 0.62, 0.98),
    ('frame_left', 0.00, 0.33, 0.40, 0.62),
    ('frame_mid', 0.33, 0.67, 0.40, 0.62),
    ('frame_right', 0.67, 1.00, 0.40, 0.62),
]


def load(name):
    return np.asarray(Image.open(os.path.join(SHOTS, name)).convert('RGB')).astype(np.int16)


def maxdiff(a, b):
    if a.shape != b.shape:
        raise SystemExit('size mismatch %s %s' % (a.shape, b.shape))
    return np.abs(a - b).max(axis=2)


def region_stats(d, region):
    _, x0, x1, y0, y1 = region
    h, w = d.shape
    l, r = int(round(x0 * w)), int(round(x1 * w))
    t, b = int(round(y0 * h)), int(round(y1 * h))
    block = d[t:b, l:r]
    bad = int((block > THRESHOLD).sum())
    total = int(block.size)
    return {
        'box_px': [l, t, r, b],
        'pixels': total,
        'over_threshold': bad,
        'percent': round(bad / total * 100.0, 2) if total else 0.0,
        'max_channel_diff': int(block.max()) if total else 0,
        'passed': bad == 0,
    }


def bbox(mask):
    ys, xs = np.where(mask)
    if len(xs) == 0:
        return None
    return [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]


def cluster_boxes(mask, min_gap=20):
    """按 y 方向把非零像素分成若干连续簇，返回各簇 bbox。"""
    ys = np.where(mask)[0]
    if len(ys) == 0:
        return []
    uniq = np.unique(ys)
    groups = []
    start = uniq[0]
    prev = uniq[0]
    for y in uniq[1:]:
        if y - prev > min_gap:
            groups.append((start, prev))
            start = y
        prev = y
    groups.append((start, prev))
    boxes = []
    for y0, y1 in groups:
        sub = mask[y0:y1 + 1]
        xs = np.where(sub.any(axis=0))[0]
        if len(xs):
            boxes.append([int(xs.min()), int(y0), int(xs.max()) + 1, int(y1) + 1])
    return boxes


def main():
    with open(STATE, encoding='utf-8') as f:
        st = json.load(f)
    out = {'device': DEV, 'threshold': THRESHOLD, 'status_bar_excluded_h': STATUS_H, 'typing': {}, 'theme': {}}
    lines = []
    lines.append('# %s 2020s缺口批像素分析（A=改动前4d79dfe / B=本批）' % DEV)
    lines.append('状态栏排除：y<0.05H（%dpx）；阈值 %d（max 通道差）。' % (STATUS_H, THRESHOLD))

    # ---- 打字页：五机 A/B ----
    name_boxes = {}
    for m in MACHINES:
        a = load(st['aTyping'][m]['shot'])
        b = load(st['bTyping'][m]['shot'])
        d = maxdiff(a, b)
        regs = {}
        for r in REGIONS:
            regs[r[0]] = region_stats(d, r)
        d_nostatus = d[STATUS_H:, :]
        changed = d_nostatus > 0
        over = d_nostatus > THRESHOLD
        bb = bbox(over)
        if bb is not None:
            bb = [bb[0], bb[1] + STATUS_H, bb[2], bb[3] + STATUS_H]
        entry = {
            'A': st['aTyping'][m]['shot'],
            'B': st['bTyping'][m]['shot'],
            'regions': regs,
            'changed_pixels_outside_status': int(changed.sum()),
            'over30_pixels_outside_status': int(over.sum()),
            'diff_bbox_outside_status': bb,
            'max_diff_outside_status': int(d_nostatus.max()),
        }
        out['typing'][m] = entry
        lines.append('')
        lines.append('## 打字页 %s' % m)
        lines.append('A=%s  B=%s' % (entry['A'], entry['B']))
        for name in ('keyboard', 'frame_left', 'frame_mid', 'frame_right'):
            r = regs[name]
            lines.append('  %-11s over30=%-6d %6.2f%% max=%-3d %s' %
                         (name, r['over_threshold'], r['percent'], r['max_channel_diff'], 'PASS' if r['passed'] else 'CHANGED'))
        lines.append('  状态栏外 >30 像素=%d，diff bbox=%s，max=%d' %
                     (entry['over30_pixels_outside_status'], entry['diff_bbox_outside_status'], entry['max_diff_outside_status']))

    # 以五机并集算铭牌文字区域（A/B 差异全落在铭牌文字上；用于"其余像素未动"声明）
    union = None
    for m in MACHINES:
        a = load(st['aTyping'][m]['shot'])
        b = load(st['bTyping'][m]['shot'])
        d = maxdiff(a, b)
        d[:STATUS_H, :] = 0
        mask = d > THRESHOLD
        bb = bbox(mask)
        if bb:
            union = bb if union is None else [min(union[0], bb[0]), min(union[1], bb[1]),
                                              max(union[2], bb[2]), max(union[3], bb[3])]
    out['typing_nameplate_union_bbox'] = union
    lines.append('')
    lines.append('五机 A/B 差异并集 bbox（铭牌文字区）：%s' % union)
    if union:
        for m in MACHINES:
            a = load(st['aTyping'][m]['shot'])
            b = load(st['bTyping'][m]['shot'])
            d = maxdiff(a, b)
            d[:STATUS_H, :] = 0
            outside = d.copy()
            x0, y0, x1, y1 = union
            outside[y0:y1, x0:x1] = 0
            bad = int((outside > THRESHOLD).sum())
            changed = int((outside > 0).sum())
            out['typing'][m]['outside_nameplate_over30'] = bad
            out['typing'][m]['outside_nameplate_changed'] = changed
            out['typing'][m]['outside_nameplate_max'] = int(outside.max())
            lines.append('  %s 铭牌区外 >30=%d, >0=%d, max=%d' % (m, bad, changed, int(outside.max())))

    # ---- 主题页标准件：五机 A/B ----
    for m in MACHINES:
        a_path = st['aThemeParts'][m]
        b_path = st['bThemeParts'][m]
        a = load(a_path)
        b = load(b_path)
        d = maxdiff(a, b)
        d[:STATUS_H, :] = 0
        over = d > THRESHOLD
        changed = d > 0
        entry = {
            'A': a_path,
            'B': b_path,
            'over30_pixels': int(over.sum()),
            'changed_pixels': int(changed.sum()),
            'diff_bbox_over30': bbox(over),
            'diff_bbox_any': bbox(changed),
            'max_channel_diff': int(d.max()),
        }
        if m != '2020s':
            entry['verdict'] = 'unchanged' if entry['changed_pixels'] == 0 else 'CHANGED'
        else:
            boxes = cluster_boxes(over, min_gap=25)
            entry['clusters_over30'] = boxes
            entry['clusters_changed'] = cluster_boxes(changed, min_gap=25)
            entry['verdict'] = 'cards_changed'
        out['theme'][m] = entry
        lines.append('')
        lines.append('## 主题页标准件 %s' % m)
        lines.append('A=%s  B=%s' % (entry['A'], entry['B']))
        lines.append('  状态栏外 >30=%d，>0=%d，max=%d，>30 bbox=%s，>0 bbox=%s' %
                     (entry['over30_pixels'], entry['changed_pixels'], entry['max_channel_diff'],
                      entry['diff_bbox_over30'], entry['diff_bbox_any']))
        if m == '2020s':
            lines.append('  >30 变化簇（应为两张卡）：%s' % entry['clusters_over30'])
            lines.append('  >0 变化簇（含 JPEG 微噪）：%s' % entry['clusters_changed'])

    # 主题页 default（机器标签）A/B 也应为 0（顶盖小样不重生）
    a = load(st['aTheme'])
    b = load(st['bTheme'])
    d = maxdiff(a, b)
    d[:STATUS_H, :] = 0
    out['theme_default'] = {
        'A': st['aTheme'], 'B': st['bTheme'],
        'over30_pixels': int((d > THRESHOLD).sum()),
        'changed_pixels': int((d > 0).sum()),
        'max_channel_diff': int(d.max()),
        'diff_bbox': bbox(d > 0),
    }
    lines.append('')
    lines.append('## 主题页机器标签默认图')
    lines.append('  状态栏外 >30=%d，>0=%d，max=%d，bbox=%s' %
                 (out['theme_default']['over30_pixels'], out['theme_default']['changed_pixels'],
                  out['theme_default']['max_channel_diff'], out['theme_default']['diff_bbox']))

    with open(os.path.join(EVID, '2020s-gap-gate-%s.json' % DEV), 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
    with open(os.path.join(EVID, '2020s-gap-pixels-%s.txt' % DEV), 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
