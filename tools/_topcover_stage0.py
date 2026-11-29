"""中央字盘区重构 · 阶段 0 双机量测工具（只量测，不改 ets）。

与 _lamp_dev.py 同口径：hdc 走参数数组；截图 snapshot_display → recv → PNG。
用法：
  python -I tools/_topcover_stage0.py setup
  python -I tools/_topcover_stage0.py launch
  python -I tools/_topcover_stage0.py dump
  python -I tools/_topcover_stage0.py shot 4222 topcover_stage0_empty
  python -I tools/_topcover_stage0.py keys
"""
import json
import os
import re
import subprocess
import sys
import time

try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception:
    pass

HDC = r'G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
BUNDLE = 'com.dlzz.carriagereturn'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence', 'audit')

TABLET = '192.168.5.133:42355'
PHONE = '2UCUT24724009680'
T = TABLET


def dev(t):
    global T
    T = t
    return T


def run(*args, timeout=90):
    cmd = [HDC, '-t', T] + list(args)
    p = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


def sh(cmd, timeout=90):
    return run('shell', cmd, timeout=timeout)


def shot(name, kind='shots'):
    path = os.path.join(SHOTS if kind == 'shots' else EVID, name + '.png')
    sh('snapshot_display -f /data/local/tmp/_cap.jpeg')
    tmp = os.path.join(EVID, '.cap.jpeg')
    run('file', 'recv', '/data/local/tmp/_cap.jpeg', tmp)
    from PIL import Image
    im = Image.open(tmp)
    im.save(path)
    print('[shot]', path, im.size)
    return path


def brightness(path):
    from PIL import Image
    im = Image.open(path).convert('L').resize((64, 102))
    px = list(im.getdata())
    return sum(px) / len(px)


def dump_all(local='.d_i.json'):
    sh('uitest dumpLayout -i -p /data/local/tmp/_dump.json')
    lp = os.path.join(EVID, local)
    run('file', 'recv', '/data/local/tmp/_dump.json', lp)
    with open(lp, encoding='utf-8') as f:
        d = json.load(f)
    return d if isinstance(d, list) else [d]


def walk(node, out=None):
    out = out if out is not None else []
    out.append(node)
    for c in node.get('children', []) or []:
        walk(c, out)
    return out


def walk_all(windows):
    out = []
    for w in windows:
        out.extend(walk(w))
    return out


def bbox(node):
    a = node.get('attributes', {})
    box = a.get('bounds') or ''
    nums = [int(float(v)) for v in re.findall(r'-?\d+(?:\.\d+)?', box)]
    if len(nums) >= 4:
        return nums[0], nums[1], nums[2], nums[3]
    return None


def by_id(name, windows=None):
    wins = windows if windows is not None else dump_all()
    hits = []
    for n in walk_all(wins):
        a = n.get('attributes', {})
        if a.get('id') == name:
            b = bbox(n)
            if b:
                hits.append(b)
    return hits


def by_text(needle, windows=None):
    wins = windows if windows is not None else dump_all()
    hits = []
    for n in walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        d = a.get('accessibilityText') or ''
        if needle in t or needle in d:
            b = bbox(n)
            if b:
                hits.append((t or d, b))
    return hits


def center(b):
    return (b[0] + b[2]) // 2, (b[1] + b[3]) // 2


def tap(x, y):
    sh('uitest uiInput click %d %d' % (int(x), int(y)))
    return (x, y)


def tap_text(needle, windows=None):
    hits = by_text(needle, windows)
    if not hits:
        print('[tap_text] NOT FOUND', needle)
        return False
    x, y = center(hits[0][1])
    tap(x, y)
    print('[tap_text]', needle, '->', (x, y))
    return True


def tap_id(name, windows=None):
    hits = by_id(name, windows)
    if not hits:
        print('[tap_id] NOT FOUND', name)
        return False
    x, y = center(hits[0])
    tap(x, y)
    print('[tap_id]', name, '->', (x, y))
    return True


def logs(pattern, n=200, timeout=120):
    out, _ = sh('hilog -x | grep -E "%s" | tail -n %d' % (pattern, n), timeout=timeout)
    return out


def hilog_clear():
    sh('hilog -r')
    time.sleep(0.6)


def setup():
    for t in (TABLET, PHONE):
        dev(t)
        sh('power-shell timeout -o 2147483647')
        sh('power-shell wakeup')
        sh('power-shell setmode 602')
        p = shot('_stage0_bright_' + ('tablet' if t == TABLET else 'phone'), kind='evidence')
        print('[bright]', t, round(brightness(p), 1))


def launch(wait=8.0):
    hilog_clear()
    sh('aa force-stop ' + BUNDLE, timeout=40)
    time.sleep(1.0)
    sh('aa start -a EntryAbility -b ' + BUNDLE, timeout=40)
    time.sleep(wait)
    wins = dump_all()
    ids = [n.get('attributes', {}).get('id') for n in walk_all(wins)]
    print('[launch]', T, 'stage=', 'p26_stage' in ids, 'keygrid=', 'p25_key_grid' in ids)
    if 'p26_stage' not in ids and 'p25_key_grid' not in ids:
        for label in ('继续写作', '开始打字'):
            if tap_text(label, wins):
                time.sleep(2.5)
                break
    print('[logs stage26]')
    print(logs('stage26|geom26|zone |paper load done|restored doc'))
    print('[logs layout]')
    print(logs('layout dev='))


def show_dump():
    wins = dump_all()
    ids = ['p26_stage', 'p35_carriage', 'p35_paper', 'p26_basket', 'p26_function_caps',
           'p26_font_plate', 'p26_cand_strip', 'p25_key_grid', 'p26_lid', 'p26_top_deck', 'p26_export_slot']
    for i in ids:
        print('[id]', i, by_id(i, wins))
    print('[caps by accessibility]')
    for label in ('EN', '⌫', '⏎', '↻', '退行', 'Aa'):
        print('[cap]', label, by_text(label, wins))


def keys():
    wins = dump_all()
    out = []
    for n in walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        d = a.get('accessibilityText') or ''
        b = bbox(n)
        if b and (t or d):
            out.append((t or d, b))
    for t, b in out[:80]:
        print(t, b)


def caps():
    wins = dump_all()
    for n in walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        d = a.get('accessibilityText') or ''
        b = bbox(n)
        if b and (t or d):
            print(repr(t or d), b)


def tap_key(label):
    wins = dump_all()
    grid = by_id('p25_key_grid', wins)
    hits = by_text(label, wins)
    # 先精确匹配（避免 'H' 命中 'SHIFT'）
    exact = [(t, b) for t, b in hits if t == label]
    pool = exact if exact else hits
    best = None
    for t, b in pool:
        cy = (b[1] + b[3]) / 2
        if grid and not (grid[0][1] <= cy <= grid[0][3]):
            continue
        area = (b[2] - b[0]) * (b[3] - b[1])
        if best is None or area > best[0]:
            best = (area, b)
    if best is None:
        print('[tap_key] NOT FOUND', repr(label))
        return None
    x, y = center(best[1])
    tap(x, y)
    return (x, y)


def type_text(label, n, gap=0.18):
    for i in range(n):
        p = tap_key(label)
        if p is None:
            return
        print('[type]', repr(label), i + 1, p)
        time.sleep(gap)


def logs_cmd(pattern):
    print(logs(pattern, n=300))


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'status'
    if cmd == 'setup':
        setup()
        sys.exit(0)
    which = sys.argv[2] if len(sys.argv) > 2 else 'tablet'
    dev(TABLET if which == 'tablet' else PHONE)
    if cmd == 'launch':
        launch()
    elif cmd == 'dump':
        show_dump()
    elif cmd == 'keys':
        keys()
    elif cmd == 'caps':
        caps()
    elif cmd == 'tap':
        tap(int(sys.argv[3]), int(sys.argv[4]))
    elif cmd == 'newline':
        tap_text('⏎')
        time.sleep(1.3)
    elif cmd == 'type':
        type_text(sys.argv[3], int(sys.argv[4]), float(sys.argv[5]) if len(sys.argv) > 5 else 0.18)
        time.sleep(2.0)
    elif cmd == 'log':
        logs_cmd(sys.argv[3])
    elif cmd == 'shot':
        shot(sys.argv[3] + '_' + sys.argv[4] + '_' + which)
    else:
        print('unknown', cmd)
