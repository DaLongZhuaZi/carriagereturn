"""S1 soak 结果分析：采样表、斜率、判定、冷启动对照。2026-11-28。"""
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')
BASE = {'tablet': 469, 'phone': 859}
TOL = 0.20


def load(dev):
    rows = []
    p = os.path.join(EVID, 's1-soak-%s.jsonl' % dev)
    with open(p, encoding='utf-8') as f:
        for line in f:
            line = line.strip()
            if line:
                rows.append(json.loads(line))
    return rows


def slope_per_10min(pts):
    """pts: [(minutes, kb)] -> kb per 10 min (least squares)."""
    n = len(pts)
    if n < 2:
        return 0.0
    sx = sum(p[0] for p in pts)
    sy = sum(p[1] for p in pts)
    sxx = sum(p[0] * p[0] for p in pts)
    sxy = sum(p[0] * p[1] for p in pts)
    den = n * sxx - sx * sx
    if den == 0:
        return 0.0
    return (n * sxy - sx * sy) / den * 10.0


def fmt(kb):
    return '—' if kb is None else '%.1f' % (kb / 1024.0)


def main():
    for dev in ('tablet', 'phone'):
        rows = load(dev)
        samples = [r for r in rows if r.get('tag', '').startswith(('warmup', 't'))]
        colds = [r for r in rows if r.get('tag', '').startswith('cold_')]
        print('=' * 70)
        print('DEVICE', dev, 'samples', len(samples), 'colds', len(colds))
        t0 = samples[0]['t'] if samples else 0
        print('| 采样 | 墙钟 | 进程号 | 距冷启(min) | Total PSS(MB) | ArkTS堆(MB) | ArkTS alloc(MB) | Native(MB) | Graph(MB) | hitchs 16.7/33/66 |')
        print('|---|---|---|---:|---:|---:|---:|---:|---:|---|')
        for r in samples:
            mins = (r['t'] - t0) / 60.0
            print('| %s | %s | %s | %.2f | %s | %s | %s | %s | %s | %s/%s/%s |' % (
                r.get('tag'), r.get('wall', '')[11:], r.get('pid'), mins,
                fmt(r.get('pss_kb')), fmt(r.get('arkts_pss_kb')), fmt(r.get('arkts_alloc_kb')),
                fmt(r.get('native_kb')), fmt(r.get('graph_kb')),
                r.get('hitch_16'), r.get('hitch_33'), r.get('hitch_66')))
        if len(samples) >= 2:
            s1, s2 = samples[0], samples[1]
            last = samples[-1]
            pts_ark = [((r['t'] - t0) / 60.0, r['arkts_pss_kb']) for r in samples if r.get('arkts_pss_kb')]
            pts_pss = [((r['t'] - t0) / 60.0, r['pss_kb']) for r in samples if r.get('pss_kb')]
            d_ark = (last['arkts_pss_kb'] - s2['arkts_pss_kb']) / 1024.0
            d_pss = (last['pss_kb'] - s2['pss_kb']) / 1024.0
            print('\nArkTS 堆: 第2次 %.1f MB -> 末次 %.1f MB, Δ=%.1f MB (阈值 +10)'
                  % (s2['arkts_pss_kb'] / 1024, last['arkts_pss_kb'] / 1024, d_ark))
            print('ArkTS 斜率: %.2f MB/10min (阈值 <2)' % (slope_per_10min(pts_ark) / 1024.0))
            print('PSS: 第2次 %.1f MB -> 末次 %.1f MB, Δ=%+.1f MB' % (
                s2['pss_kb'] / 1024, last['pss_kb'] / 1024, d_pss))
            print('PSS 斜率: %.2f MB/10min' % (slope_per_10min(pts_pss) / 1024.0))
            mono_ark = all(samples[i + 1]['arkts_pss_kb'] >= samples[i]['arkts_pss_kb']
                           for i in range(len(samples) - 1))
            print('ArkTS 逐次单调上升:', mono_ark)
            print('hitchs 合计:', sum((r.get('hitch_16') or 0) + (r.get('hitch_33') or 0) + (r.get('hitch_66') or 0)
                                    for r in samples))
            print('pid 集合:', sorted(set(r.get('pid') for r in samples)))
        if colds:
            ds = [c['delta_ms'] for c in colds]
            ds_sorted = sorted(ds)
            med = ds_sorted[len(ds_sorted) // 2] if len(ds_sorted) % 2 else \
                (ds_sorted[len(ds_sorted) // 2 - 1] + ds_sorted[len(ds_sorted) // 2]) / 2
            lo, hi = BASE[dev] * (1 - TOL), BASE[dev] * (1 + TOL)
            print('\n冷启动: %s ms; 中位 %.0f ms; 基线 %d ms; 允许 %.0f–%.0f ms -> %s'
                  % (ds, med, BASE[dev], lo, hi, 'PASS' if lo <= med <= hi else 'FAIL'))


if __name__ == '__main__':
    main()
