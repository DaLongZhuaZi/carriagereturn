"""键帽形体修正批：样品真机实拍（1930s 圆柱 / 1960s 方键）。

用法：python -I tools/_keycap_shape_sample_shots.py <tablet|phone> <base>
流程：装当前构建（entry-default-signed.hap）→ 冷启 → 继续写作 → 主题页切 1930s → 打字页截图；
      再切 1960s → 截图。
截图编号：base（1930s）、base+1（1960s）。
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lamp_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
BASE = int(sys.argv[2]) if len(sys.argv) > 2 else 4709
HAP = os.path.join('entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def shot(num, tag):
    path = L.shot('%d_keycap_shape_%s_%s' % (num, DEV, tag))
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


def ensure_home():
    for _ in range(6):
        wins = dismiss_guides(1)
        if L.by_id('customize__tabs', wins) or L.by_id('collection__grid', wins):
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


def main():
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    install_hap(HAP)
    L.launch(wait=10)
    dismiss_guides()
    ensure_typing()
    time.sleep(1.2)
    st = {'device': DEV, 'shots': {}}
    for m, num in [('1930s', BASE), ('1960s', BASE + 1)]:
        pick_machine(m)
        ensure_typing()
        time.sleep(1.4)
        st['shots'][m] = shot(num, 'typing_' + m)
        st['state_' + m] = L.logs('MainScreen: parts', n=2)
    import json
    p = os.path.join(L.EVID, 'keycap-shape-sample-state-%s.json' % DEV)
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    print('[state]', p)
    print('\n'.join(LOG))


if __name__ == '__main__':
    main()
