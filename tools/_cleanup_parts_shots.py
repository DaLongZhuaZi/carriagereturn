"""清理批（cleanup/remove-parts）双机实拍 + 门图 A/B。

用法：
  python -I tools/_cleanup_parts_shots.py <tablet|phone> <base_num> --pre <改动前 HAP 路径>

流程（每机独立，同一会话内完成 A/B）：
  1. bm clean → 装「改动前构建」→ 冷启 → 跳过引导 → 继续写作（空纸、灯开）
     → 等 ≥1s → 连拍 A1／A2（静止证据）→ 抓 MainScreen: parts。
  2. install -r 新构建（保留数据）→ 冷启 → 继续写作 → 等 ≥1s → 连拍 B1／B2。
  3. B 构建五机逐机实拍（主题页切机 → 回打字页）→ 主题页标准件行 → 收藏页。
截图编号从 base 起连号；状态写入 docs/evidence/audit/cleanup-remove-parts-state-<dev>.json。
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lamp_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
BASE = int(sys.argv[2]) if len(sys.argv) > 2 else 4621
PRE = None
if '--pre' in sys.argv:
    PRE = sys.argv[sys.argv.index('--pre') + 1]
NEW = os.path.join('entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
EVID = os.path.join(L.ROOT, 'docs', 'evidence', 'audit')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def shot(num, tag):
    path = L.shot('%d_cleanup_parts_%s_%s' % (num, DEV, tag))
    say('[shot]', num, tag, path)
    return os.path.basename(path)


def dismiss_guides(tries=3):
    for _ in range(tries):
        wins = L.dump_all()
        hits = []
        for label in ('跳过', '知道了'):
            hits.extend(L.by_text(label, wins))
        if not hits:
            return wins
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(0.8)
    return L.dump_all()


OVERLAYS = ('customize__tabs', 'collection__grid')


def overlay_open(wins):
    for i in OVERLAYS:
        if L.by_id(i, wins):
            return True
    return False


def ensure_home():
    for _ in range(6):
        wins = dismiss_guides(1)
        if overlay_open(wins):
            # 主页常驻栈底：叠加层开着时 home 节点也在 dump 里，必须按返回逐层弹出
            L.sh('uitest uiInput keyEvent Back', timeout=30)
            time.sleep(1.3)
            continue
        if L.by_id('home__start_btn', wins) or L.by_id('home__bottom_nav', wins):
            return wins
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.3)
    raise SystemExit('ensure_home failed')


def ensure_typing():
    wins = ensure_home()
    if not (L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins)):
        hits = L.by_text('继续写作', wins) or L.by_text('开始打字', wins)
        if not hits:
            raise SystemExit('typing entry not found')
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(2.6)
        wins = dismiss_guides()
    if not (L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins)):
        raise SystemExit('not on typing page')
    return wins


def install_hap(rel):
    out, err = L.run('install', '-r', rel, timeout=300)
    ok = 'successfully' in (out + err)
    say('[install]', rel, 'ok' if ok else 'FAIL', (out + ' ' + err).strip()[:160])
    if not ok:
        raise SystemExit('install failed')


def cold_to_typing():
    L.launch(wait=9.5)
    wins = dismiss_guides()
    if not (L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins)):
        ensure_typing()
    time.sleep(1.2)
    L.dump_all()


def state():
    wins = L.dump_all()
    return {
        'stage': bool(L.by_id('p26_stage', wins)),
        'partsLog': L.logs('MainScreen: parts', n=2),
        'stageLog': L.logs('Stage26: zone', n=2),
    }


def open_theme():
    wins = ensure_home()
    hits = L.by_text('主题', wins)
    if not hits:
        raise SystemExit('theme nav not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = L.center(h[1])
    L.tap(x, y)
    time.sleep(2.0)
    dismiss_guides()


def pick_machine(m):
    open_theme()
    wins = L.dump_all()
    hits = [(t, b) for t, b in L.by_text(m, wins) if t == m]
    hits.sort(key=lambda tb: tb[1][1])
    if not hits:
        raise SystemExit('machine pill not found: ' + m)
    x, y = L.center(hits[0][1])
    L.tap(x, y)
    time.sleep(1.0)
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.6)


def theme_parts_shot(num):
    open_theme()
    wins = L.dump_all()
    hits = [(t, b) for t, b in L.by_text('标准件', wins) if t == '标准件']
    if not hits:
        raise SystemExit('parts tab not found')
    hits.sort(key=lambda tb: tb[1][1])
    x, y = L.center(hits[0][1])
    L.tap(x, y)
    time.sleep(1.6)
    dismiss_guides(1)
    wins = L.dump_all()
    if not L.by_text('键盘帽形', wins):
        raise SystemExit('parts tab did not switch')
    return shot(num, 'theme_parts')


def collection_shot(num):
    ensure_home()
    wins = L.dump_all()
    hits = L.by_text('收藏', wins)
    if not hits:
        raise SystemExit('collection nav not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = L.center(h[1])
    L.tap(x, y)
    time.sleep(2.2)
    dismiss_guides(1)
    wins = L.dump_all()
    if not L.by_id('collection__grid', wins):
        raise SystemExit('collection page not open')
    return shot(num, 'collection')


def main():
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    st = {'device': DEV}
    # ---- A：改动前构建 ----
    L.sh('bm clean -n %s -d' % L.BUNDLE, timeout=60)
    time.sleep(1.0)
    install_hap(PRE)
    cold_to_typing()
    time.sleep(1.2)
    st['a1'] = shot(BASE, 'gate_A1')
    st['a2'] = shot(BASE + 1, 'gate_A2')
    st['aState'] = state()
    # ---- B：新构建（保留数据；门图状态与 A 相同）----
    install_hap(NEW)
    cold_to_typing()
    time.sleep(1.2)
    st['b1'] = shot(BASE + 2, 'gate_B1')
    st['b2'] = shot(BASE + 3, 'gate_B2')
    st['bState'] = state()
    # ---- 五机逐机实拍（B 构建）----
    st['machines'] = {}
    n = BASE + 4
    for m in MACHINES:
        pick_machine(m)
        ensure_typing()
        time.sleep(1.4)
        st['machines'][m] = {'shot': shot(n, 'typing_' + m), 'wins': state()}
        n += 1
    # ---- 主题页标准件行 / 收藏页 ----
    st['themeParts'] = theme_parts_shot(n)
    n += 1
    st['collection'] = collection_shot(n)
    n += 1
    st['next'] = n
    os.makedirs(EVID, exist_ok=True)
    p = os.path.join(EVID, 'cleanup-remove-parts-state-%s.json' % DEV)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    print('[state]', p)
    print('\n'.join(LOG))


if __name__ == '__main__':
    main()