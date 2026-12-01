# -*- coding: utf-8 -*-
"""零件机型严格对应批（parts/model-map）双机实拍 + 门图 A/B（2026-12-02）。

用法：
  python tools/_parts_model_map_shots.py tablet <pre_hap> <base_num>
  python tools/_parts_model_map_shots.py phone  <pre_hap> <base_num>

流程（每机独立，同一会话内完成 A／B）：
  1. bm clean → 装改动前构建 → 冷启 → 跳过引导 → 进打字页（空纸、默认 1920s、灯开）
     → 连拍 A 门图 2 张 → 主题页机器标签 1 张 → 五机打字页各 1 张。
  2. 回到 1920s；install -r 本批构建（保留数据）→ 冷启 → 进打字页
     → 连拍 B 门图 2 张 → 主题页机器标签 1 张 → 五机打字页各 1 张 → 五机主题页标准件行各 1 张。
截图编号从 base 起连号，状态写 docs/evidence/audit/parts-model-map-state-<dev>.json。
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _theme_preview_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
PRE = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
    L.EVID, '..', '..', '..', 'chat-scratch-placeholder')
BASE = int(sys.argv[3]) if len(sys.argv) > 3 else 4667
NEW = os.path.join(L.ROOT, 'entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
MACHINE_KIND = {
    '1920s': '1920s-upright', '1930s': '1930s-portable', '1950s': '1950s-streamlined',
    '1960s': '1960s-electric', '2020s': '2020s-modern',
}
EVID = os.path.join(L.ROOT, 'docs', 'evidence', 'audit')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def shot(num, tag):
    path = L.shot('%d_parts_model_map_%s_%s' % (num, DEV, tag))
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
        say('  dismiss achievement')
    return L.dump_all()


def ensure_typing():
    wins = dismiss_guides(1)
    if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
        return wins
    # 可能停在主页或主题/收藏等覆盖层；先回主页
    for _ in range(5):
        if L.by_id('customize__tabs', wins) or L.by_id('collection__grid', wins):
            L.sh('uitest uiInput keyEvent Back', timeout=30)
            time.sleep(1.2)
            wins = dismiss_guides(1)
            continue
        if L.by_id('home__start_btn', wins) or L.by_id('home__bottom_nav', wins):
            hits = L.by_text('继续写作', wins) or L.by_text('开始打字', wins)
            if not hits:
                raise SystemExit('ensure_typing: no typing entry')
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(2.8)
            wins = dismiss_guides()
            continue
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.2)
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


def open_theme_machine_tab():
    L.open_theme()
    dismiss_guides(1)
    # 页面每次挂载默认在「机器」标签；若不在则点一下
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
    # 收集标准件行文本（用于核对可用集）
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
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    st = {'device': DEV, 'preHap': os.path.basename(PRE), 'base': BASE}
    # ---- A：改动前构建 ----
    L.sh('bm clean -n ' + L.BUNDLE + ' -d', timeout=60)
    time.sleep(1.0)
    install_hap(PRE)
    cold_to_typing()
    st['a1'] = shot(BASE, 'gate_A1')
    time.sleep(1.2)
    st['a2'] = shot(BASE + 1, 'gate_A2')
    st['aState'] = state()
    open_theme_machine_tab()
    time.sleep(0.8)
    st['aTheme'] = shot(BASE + 2, 'theme_machine_default')
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.4)
    ensure_typing()
    st['aMachines'] = {}
    n = BASE + 3
    for m in MACHINES:
        pick_machine(m)
        time.sleep(1.4)
        st['aMachines'][m] = {'shot': shot(n, 'typing_A_' + m), 'state': state()}
        n += 1
    # 回到 1920s，保证 B 门图状态与 A 完全一致
    pick_machine('1920s')
    time.sleep(1.0)

    # ---- B：本批构建（保留数据） ----
    install_hap(NEW)
    cold_to_typing()
    st['b1'] = shot(n, 'gate_B1'); n += 1
    time.sleep(1.2)
    st['b2'] = shot(n, 'gate_B2'); n += 1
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
    p = os.path.join(EVID, 'parts-model-map-state-%s.json' % DEV)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    print('[state]', p)
    print('\n'.join(LOG))


if __name__ == '__main__':
    main()
