"""顶盖计数器右移批：双机五机型实拍 + A/B + 状态落盘。

用法：
  python -I tools/_topcover_counter_shots.py <tablet|phone> <base_num>

流程（每机独立）：bm clean 冷启 → 跳过引导 → 主页开始 → 打字机页（空纸、灯开）
→ 1920s/1930s/1950s/1960s/2020s 各 A/B 两张（间隔 1.5s）。
每张截图前确认 App 前台、打字机页；dump p26_top_cover / p26_knurl_wheel 边界，
抓 TopCover26 面板资产 hilog 与 MainScreen parts（空纸校验）写入
docs/evidence/audit/topcover-counter-<dev>-state.json。
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lamp_dev as L  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
NUM = int(sys.argv[2]) if len(sys.argv) > 2 else 4352
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
EVID = os.path.join(L.ROOT, 'docs', 'evidence', 'audit')
LOG = []


def say(*msg):
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def fresh_start():
    L.sh('bm clean -n com.dlzz.carriagereturn -d', timeout=60)
    L.launch(wait=9)
    wins = L.dump_all()
    hits = L.by_text('跳过', wins)
    if hits:
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(1.2)
        wins = L.dump_all()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('fresh: no home__start_btn')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.2)
    wins = L.dump_all()
    if not (L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins)):
        raise SystemExit('fresh: not on typing page')
    say('[fresh] on typing page')


def go_home():
    wins = L.dump_all()
    if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.8)


def open_theme():
    wins = L.dump_all()
    hits = L.by_text('主题', wins)
    if not hits:
        raise SystemExit('theme nav not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = L.center(h[1])
    L.tap(x, y)
    time.sleep(2.0)


def switch_machine(machine):
    go_home()
    open_theme()
    wins = L.dump_all()
    hits = [(t, b) for t, b in L.by_text(machine, wins) if t == machine]
    hits.sort(key=lambda tb: tb[1][1])
    if not hits:
        raise SystemExit('machine pill not found: ' + machine)
    x, y = L.center(hits[0][1])
    L.tap(x, y)
    time.sleep(1.2)
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.6)
    wins = L.dump_all()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('start button not found after theme')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.0)


def ensure_typing():
    for _ in range(6):
        wins = L.dump_all()
        if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
            return wins
        hits = L.by_text('继续写作', wins) + L.by_text('开始打字', wins)
        if hits:
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(2.5)
        else:
            time.sleep(1.0)
    raise SystemExit('not on typing page')


def capture_state(machine):
    wins = ensure_typing()
    b = L.by_id('p26_top_cover', wins)
    wheel = L.by_id('p26_knurl_wheel', wins)
    cover_log = ''
    out, _ = L.sh('hilog -x | grep TopCover26 | tail -n 6', timeout=180)
    rows = out.strip()
    if rows:
        cover_log = rows.splitlines()[-1]
    parts_log = ''
    out, _ = L.sh('hilog -x | grep "parts stageW" | tail -n 4', timeout=180)
    rows = out.strip()
    if rows:
        parts_log = rows.splitlines()[-1]
    return {
        'machine': machine,
        'topcover': b[0] if b else None,
        'wheel': wheel[0] if wheel else None,
        'coverLog': cover_log,
        'partsLog': parts_log,
    }


def main():
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    say('[device]', L.T)
    fresh_start()
    states = []
    n = NUM
    for i, machine in enumerate(MACHINES):
        if i > 0:
            switch_machine(machine)
        time.sleep(0.8)
        st = capture_state(machine)
        p = L.shot('%d_topcover_counter_%s_%s_a' % (n, machine, DEV))
        n += 1
        time.sleep(1.5)
        p2 = L.shot('%d_topcover_counter_%s_%s_b' % (n, machine, DEV))
        n += 1
        st['shot'] = p
        st['shotB'] = p2
        st['size'] = [1600, 2560] if L.T == L.TABLET else [1224, 2776]
        say('[state] %s topcover=%s wheel=%s' % (machine, st['topcover'], st['wheel']))
        say('  cover=%s' % st['coverLog'][:140])
        say('  parts=%s' % st['partsLog'][:200])
        states.append(st)
    out = os.path.join(EVID, 'topcover-counter-%s-state.json' % DEV)
    with open(out, 'w', encoding='utf-8') as f:
        json.dump(states, f, ensure_ascii=False, indent=1)
    say('[state file]', out)
    with open(os.path.join(EVID, 'topcover-counter-%s-logs.txt' % DEV), 'w', encoding='utf-8') as f:
        f.write('\n'.join(LOG))
    print('done')


if __name__ == '__main__':
    main()
