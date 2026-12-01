# -*- coding: utf-8 -*-
"""键帽形体修正批：双机实拍 + 门图 A/B + 主题页标准件行（2026-12-02）。

用法：
  python -I tools/_keycap_shape_shots.py tablet <pre_hap> <base_num>
  python -I tools/_keycap_shape_shots.py phone  <pre_hap> <base_num>

流程（每机独立、同会话完成 A／B）：
  1. bm clean → 装改动前构建（496bbe7 导出构建）→ 冷启 → 打字页（空纸、默认 1920s、灯开）
     → 连拍 A1／A2 → 主题页默认「机器」标签 A 图 → 五机标准件行 A 图（核对行数/卡数）。
  2. 回 1920s → install -r 本批构建（保留数据）→ 冷启 → 打字页 → 连拍 B1／B2
     → 主题页默认 A 图 → 五机打字页 → 五机标准件行 B 图。
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _theme_preview_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
PRE = sys.argv[2] if len(sys.argv) > 2 else ''
BASE = int(sys.argv[3]) if len(sys.argv) > 3 else 4711
NEW = os.path.join(L.ROOT, 'entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
EVID = os.path.join(L.ROOT, 'docs', 'evidence', 'audit')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def shot(num, tag):
    path = L.shot('%d_keycap_shape_%s_%s' % (num, DEV, tag))
    say('[shot]', num, tag, os.path.basename(path))
    return os.path.basename(path)


def dismiss_guides(tries=3):
    for _ in range(tries):
        wins = L.dump_all()
        hits = []
        for label in ('跳过', '知道了'):
            hits.extend([h for h in L.by_text(label, wins) if h[0] == label])
        if not hits:
            return wins
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(0.8)
    return L.dump_all()


def dismiss_ach(tries=3):
    for _ in range(tries):
        wins = L.dump_all()
        hits = [h for h in L.by_text('知道了', wins) if h[0] == '知道了']
        if not hits:
            return wins
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(0.9)
    return L.dump_all()


def ensure_typing():
    wins = dismiss_ach(1)
    wins = dismiss_guides(1)
    if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
        return wins
    for _ in range(10):
        if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
            return wins
        if L.by_id('customize__tabs', wins) or L.by_id('collection__grid', wins):
            L.sh('uitest uiInput keyEvent Back', timeout=30)
            time.sleep(1.3)
            wins = dismiss_ach(1)
            wins = dismiss_guides(1)
            continue
        if L.by_id('home__start_btn', wins) or L.by_id('home__bottom_nav', wins):
            hits = L.by_text('继续写作', wins) or L.by_text('开始打字', wins)
            if not hits:
                raise SystemExit('ensure_typing: no typing entry')
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(3.0)
            wins = dismiss_ach(1)
            wins = dismiss_guides(1)
            continue
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.3)
        wins = dismiss_ach(1)
        wins = dismiss_guides(1)
    if not (L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins)):
        raise SystemExit('ensure_typing: not on typing page')
    return wins


def install_hap(rel):
    out, err = L.run('install', '-r', rel, timeout=300)
    ok = 'successfully' in (out + err)
    say('[install]', os.path.basename(rel), 'ok' if ok else 'FAIL', (out + ' ' + err).strip()[:160])
    if not ok:
        raise SystemExit('install failed')


def cold_to_typing(wait=9.5):
    L.launch(wait=wait)
    dismiss_guides()
    ensure_typing()
    time.sleep(1.2)


def state():
    wins = L.dump_all()
    return {
        'stage': bool(L.by_id('p26_stage', wins)),
        'partsLog': L.logs('MainScreen: parts', n=2),
        'stageLog': L.logs('Stage26: zone', n=2),
    }


def gate_pair(num, prefix):
    """门图 A1/A2（或 B1/B2）：两次独立截屏，间隔 ≥65s（跨状态栏分钟），SHA 必须不同。"""
    import hashlib
    a = shot(num, prefix + '1')
    time.sleep(65)
    for attempt in range(3):
        b = shot(num + 1, prefix + '2')
        ha = hashlib.sha256(open(os.path.join(L.SHOTS, a), 'rb').read()).hexdigest()
        hb = hashlib.sha256(open(os.path.join(L.SHOTS, b), 'rb').read()).hexdigest()
        if ha != hb:
            say('[gate]', prefix, 'SHA differ', ha[:16], hb[:16])
            return a, b
        say('[gate]', prefix, 'SHA identical, retry', attempt + 1)
        time.sleep(35)
    raise SystemExit('gate_pair: SHA still identical after retries')


def open_theme_machine_tab():
    L.open_theme()
    dismiss_guides(1)
    if not (L.by_text('1920s 直立式') or L.by_text('1920s 现代式')):
        hits = [h for h in L.by_text('机器') if h[0] == '机器']
        if hits:
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(1.0)


def pick_machine(m):
    open_theme_machine_tab()
    wins = L.dump_all()
    hits = [h for h in L.by_text(m, wins) if h[0] == m]
    if not hits:
        raise SystemExit('machine pill not found: ' + m)
    hits.sort(key=lambda tb: tb[1][1])
    x, y = L.center(hits[0][1])
    L.tap(x, y)
    time.sleep(1.0)
    dismiss_ach(1)
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.6)
    ensure_typing()
    dismiss_ach(1)


def theme_parts_shot(num, m):
    open_theme_machine_tab()
    wins = L.dump_all()
    hits = [h for h in L.by_text(m, wins) if h[0] == m]
    if hits:
        hits.sort(key=lambda tb: tb[1][1])
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(0.9)
    wins = L.dump_all()
    hits = [h for h in L.by_text('标准件', wins) if h[0] == '标准件']
    if not hits:
        raise SystemExit('parts tab not found')
    hits.sort(key=lambda tb: tb[1][1])
    x, y = L.center(hits[0][1])
    L.tap(x, y)
    time.sleep(1.4)
    dismiss_guides(1)
    wins = L.dump_all()
    texts = []
    for n in L.walk_all(wins):
        t = n.get('attributes', {}).get('text') or ''
        if t and t not in texts:
            texts.append(t)
    if not L.by_text('键盘帽形', wins):
        raise SystemExit('parts tab did not switch')
    path = shot(num, 'theme_parts_' + m)
    return {'shot': os.path.basename(path), 'texts': texts}


def main():
    if not os.path.isfile(PRE):
        raise SystemExit('pre HAP not found: ' + PRE)
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    st = {'device': DEV, 'preHap': os.path.basename(PRE), 'base': BASE}
    n = BASE
    # ---- A：改动前构建 ----
    L.sh('bm clean -n ' + L.BUNDLE + ' -d', timeout=60)
    time.sleep(1.0)
    install_hap(PRE)
    L.fresh_start(wait=10)
    ensure_typing()
    time.sleep(1.2)
    st['a1'], st['a2'] = gate_pair(n, 'gate_A')
    n += 2
    st['aState'] = state()
    open_theme_machine_tab()
    time.sleep(0.8)
    st['aTheme'] = shot(n, 'theme_machine_default'); n += 1
    st['aThemeParts'] = {}
    for m in MACHINES:
        st['aThemeParts'][m] = theme_parts_shot(n, m); n += 1
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.2)
    ensure_typing()
    # 回 1920s，保证 B 门图状态与 A 一致
    pick_machine('1920s')
    time.sleep(1.0)

    # ---- B：本批构建（保留数据） ----
    install_hap(NEW)
    cold_to_typing()
    st['b1'], st['b2'] = gate_pair(n, 'gate_B')
    n += 2
    st['bState'] = state()
    open_theme_machine_tab()
    time.sleep(0.8)
    st['bTheme'] = shot(n, 'theme_machine_default'); n += 1
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.4)
    ensure_typing()
    st['bMachines'] = {}
    for m in MACHINES:
        pick_machine(m)
        time.sleep(1.4)
        st['bMachines'][m] = {'shot': shot(n, 'typing_B_' + m), 'state': state()}
        n += 1
    st['bThemeParts'] = {}
    for m in MACHINES:
        st['bThemeParts'][m] = theme_parts_shot(n, m)
        n += 1
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.2)
    st['next'] = n
    os.makedirs(EVID, exist_ok=True)
    p = os.path.join(EVID, 'keycap-shape-state-%s.json' % DEV)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    print('[state]', p)
    print('\n'.join(LOG))


if __name__ == '__main__':
    main()
