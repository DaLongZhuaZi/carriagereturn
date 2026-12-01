# -*- coding: utf-8 -*-
"""2020s 素材缺口与铭牌分机型批：双机实拍 + 门图 A/B（2026-12-02）。

用法：
  python -I tools/_2020s_gap_shots.py tablet <pre_hap> <base_num>
  python -I tools/_2020s_gap_shots.py phone  <pre_hap> <base_num>

每机独立同会话 A/B：
  A（改动前构建 4d79dfe）：bm clean → 装 A → 冷启打字页（默认 1920s）
    → 连拍 A 打字页 5 机 → 主题页默认机器图 → 标准件行 5 机
  B（本批构建）：install -r 保留数据 → 冷启打字页
    → 连拍 B 打字页 5 机 → 主题页默认机器图 → 标准件行 5 机
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _theme_preview_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
PRE = sys.argv[2] if len(sys.argv) > 2 else ''
BASE = int(sys.argv[3]) if len(sys.argv) > 3 else 4753
NEW = os.path.join(L.ROOT, 'entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
EVID = os.path.join(L.ROOT, 'docs', 'evidence', 'audit')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def shot(num, tag):
    path = L.shot('%d_2020s_gap_%s_%s' % (num, DEV, tag))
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


def theme_machine_shot(num, tag):
    open_theme_machine_tab()
    time.sleep(0.8)
    return shot(num, tag)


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
    dismiss_ach(1)
    wins = L.dump_all()
    if not L.by_text('键盘帽形', wins):
        raise SystemExit('parts tab did not switch')
    return shot(num, 'theme_parts_' + m)


def capture_typing_set(start, tag):
    res = {}
    n = start
    # 默认机 1920s（fresh_start 后）
    ensure_typing()
    time.sleep(1.0)
    res['1920s'] = {'shot': shot(n, 'typing_' + tag + '_1920s'), 'state': state()}
    n += 1
    for m in MACHINES[1:]:
        pick_machine(m)
        time.sleep(1.2)
        res[m] = {'shot': shot(n, 'typing_' + tag + '_' + m), 'state': state()}
        n += 1
    # 回 1920s，供后续主题/门图状态一致
    pick_machine('1920s')
    time.sleep(1.0)
    return res, n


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
    st['aTyping'], n = capture_typing_set(n, 'A')
    st['aTheme'] = theme_machine_shot(n, 'theme_machine_default_A'); n += 1
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.4)
    ensure_typing()
    st['aThemeParts'] = {}
    for m in MACHINES:
        st['aThemeParts'][m] = theme_parts_shot(n, m); n += 1
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.2)
        ensure_typing()
    # 确保回 1920s
    pick_machine('1920s')
    time.sleep(1.0)

    # ---- B：本批构建（保留数据） ----
    install_hap(NEW)
    cold_to_typing()
    st['bTyping'], n = capture_typing_set(n, 'B')
    st['bTheme'] = theme_machine_shot(n, 'theme_machine_default_B'); n += 1
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.4)
    ensure_typing()
    st['bThemeParts'] = {}
    for m in MACHINES:
        st['bThemeParts'][m] = theme_parts_shot(n, m); n += 1
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.2)
        ensure_typing()
    st['next'] = n
    os.makedirs(EVID, exist_ok=True)
    p = os.path.join(EVID, '2020s-gap-shots-state-%s.json' % DEV)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    print('[state]', p)
    print('\n'.join(LOG))


if __name__ == '__main__':
    main()
