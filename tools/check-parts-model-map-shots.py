# -*- coding: utf-8 -*-
"""零件机型严格对应批：双机实拍状态核对（2026-12-02）。

读 docs/evidence/audit/parts-model-map-state-<dev>.json：
  - 门图 A/B 的空纸 parts 日志（平板 295.6/109.6、手机 124.9/87.0）；
  - 五机主题页标准件行文本：键盘帽形只出现本机 cap3d 短名，机身配色只出现本机原生涂装；
  - 五机打字页 A/B 逐像素比较（去掉顶部 5% 状态栏），要求超阈值 30 的像素 = 0。
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
SHOTS = os.path.join(ROOT, 'docs', 'shots')

KEY_LABEL = {
    '1920s': '1920s 圆柱帽', '1930s': '1930s 圆柱帽', '1950s': '1950s 圆盘帽',
    '1960s': '1960s 方碟帽', '2020s': '2020s 方帽',
}
BODY_VALUE = {
    '1920s': '1920s-black', '1930s': '1930s-grey', '1950s': '1950s-cream',
    '1960s': '1960s-lightgrey', '2020s': '2020s-mint',
}
EMPTY = {'tablet': ('295.6', '109.6'), 'phone': ('124.9', '87.0')}
FAIL = []


def check(name, ok, detail=''):
    print(('PASS ' if ok else 'FAIL ') + name + ((' — ' + detail) if detail and not ok else ''))
    if not ok:
        FAIL.append(name)


def pair_compare(a_path, b_path):
    from PIL import Image
    import numpy as np
    ia = np.asarray(Image.open(a_path).convert('RGB')).astype(np.int16)
    ib = np.asarray(Image.open(b_path).convert('RGB')).astype(np.int16)
    if ia.shape != ib.shape:
        return 999999, 999
    top = int(ia.shape[0] * 0.05)
    d = np.abs(ia[top:] - ib[top:]).max(axis=2)
    return int((d > 30).sum()), int(d.max())


def main(dev):
    p = os.path.join(EVID, 'parts-model-map-state-%s.json' % dev)
    st = json.load(open(p, encoding='utf-8'))
    empty = EMPTY[dev]
    for tag in ('aState', 'bState'):
        raw = st[tag].get('partsLog', [])
        log = raw if isinstance(raw, str) else '\n'.join(raw)
        check('%s %s 空纸 parts paperTop=%s paperBox=%s' % (dev, tag, empty[0], empty[1]),
              ('paperTop=' + empty[0] in log) and ('paperBox=' + empty[1] in log), log[-300:])
    for m in ['1920s', '1930s', '1950s', '1960s', '2020s']:
        texts = st['bThemeParts'][m]['texts']
        key_hits = [t for t in texts if t == KEY_LABEL[m]]
        foreign = [t for t in texts if t in KEY_LABEL.values() and t != KEY_LABEL[m]]
        body_hits = [t for t in texts if t == BODY_VALUE[m]]
        body_foreign = [t for t in texts if t in BODY_VALUE.values() and t != BODY_VALUE[m]]
        check('%s 主题页 %s 键盘帽形仅 %s' % (dev, m, KEY_LABEL[m]), len(key_hits) >= 1 and not foreign,
              'key=%s foreign=%s' % (key_hits, foreign))
        check('%s 主题页 %s 机身配色仅 %s' % (dev, m, BODY_VALUE[m]), len(body_hits) >= 1 and not body_foreign,
              'body=%s foreign=%s' % (body_hits, body_foreign))
        a = os.path.join(SHOTS, st['aMachines'][m]['shot'])
        b = os.path.join(SHOTS, st['bMachines'][m]['shot'])
        n, mx = pair_compare(a, b)
        check('%s 打字页 %s A/B 超阈=0' % (dev, m), n == 0 and mx <= 30, 'gt30=%d max=%d' % (n, mx))
    print('\n%s %s' % ('FAIL total=%d' % len(FAIL) if FAIL else 'PASS all', ''))
    return 1 if FAIL else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else 'tablet'))
