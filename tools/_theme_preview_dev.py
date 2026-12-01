"""主题设置即时预览批（customize/theme-preview）的双机取证小工具。

与 _theme_tabs_dev.py 同口径：hdc 调用走参数数组，ROOT 固定为本 worktree。
只做导航、dump、点按与截图；不做产品逻辑。
"""
import json
import os
import re
import subprocess
import time

HDC = r'G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
BUNDLE = 'com.dlzz.carriagereturn'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence')
HAP = os.path.join(ROOT, 'entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')

TABLET = '192.168.5.133:42355'
PHONE = '2UCUT24724009680'
T = TABLET


def dev(t):
    global T
    T = t
    return T


def run(*args, timeout=60):
    cmd = [HDC, '-t', T] + list(args)
    p = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


def sh(cmd, timeout=60):
    return run('shell', cmd, timeout=timeout)


def shot(name, kind='shots'):
    path = os.path.join(SHOTS if kind == 'shots' else EVID, name + '.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sh('snapshot_display -f /data/local/tmp/_cap.jpeg')
    tmp = os.path.join(EVID, '.cap.jpeg')
    run('file', 'recv', '/data/local/tmp/_cap.jpeg', tmp)
    from PIL import Image
    im = Image.open(tmp)
    im.save(path)
    print('[shot]', path, im.size)
    return path


def tap(x, y):
    sh('uitest uiInput click %d %d' % (int(x), int(y)))
    return (x, y)


def swipe(x1, y1, x2, y2, ms=300):
    sh('uitest uiInput swipe %d %d %d %d %d' % (int(x1), int(y1), int(x2), int(y2), int(ms)))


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


def tap_text(needle, windows=None, exact=False):
    hits = by_text(needle, windows)
    if exact:
        hits = [(t, b) for t, b in hits if t == needle]
    if not hits:
        print('[tap_text] NOT FOUND', needle)
        return False
    x, y = center(hits[0][1])
    tap(x, y)
    print('[tap_text]', needle, '->', (x, y))
    return True


def tap_id(name, windows=None, index=0):
    hits = by_id(name, windows)
    if not hits:
        print('[tap_id] NOT FOUND', name)
        return False
    x, y = center(hits[index])
    tap(x, y)
    print('[tap_id]', name, '->', (x, y))
    return True


def install(timeout=300):
    out, err = run('install', '-r', HAP, timeout=timeout)
    ok = 'successfully' in (out + err)
    print('[install]', 'ok' if ok else 'FAIL', (out + ' ' + err).strip()[:300])
    return ok


def launch(wait=8.0):
    sh('aa force-stop ' + BUNDLE, timeout=40)
    time.sleep(1.0)
    sh('aa start -a EntryAbility -b ' + BUNDLE, timeout=40)
    time.sleep(wait)


def fresh_start(wait=9.0):
    """清数据冷启（空纸、默认机、默认字体、灯开）；用于门图前置。"""
    sh('bm clean -n ' + BUNDLE + ' -d', timeout=60)
    launch(wait=wait)
    wins = dump_all()
    hits = by_text('跳过', wins)
    if hits:
        x, y = center(hits[0][1])
        tap(x, y)
        time.sleep(1.2)
        wins = dump_all()
    btn = by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('fresh_start: no start button')
    x, y = center(btn[0])
    tap(x, y)
    time.sleep(3.0)


def go_home():
    wins = dump_all()
    if by_id('p26_stage', wins) or by_id('p25_key_grid', wins) or by_id('p35_paper', wins):
        sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.6)


def open_theme():
    go_home()
    wins = dump_all()
    hits = by_text('主题', wins)
    if not hits:
        raise SystemExit('open_theme: nav not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = center(h[1])
    tap(x, y)
    time.sleep(2.0)
    wins = dump_all()
    if not by_id('customize__tabs', wins):
        raise SystemExit('open_theme: customize tabs not found')


def tab_xy(label):
    """五标签页签按文字取中心（各设备通用）。"""
    hits = [h for h in by_text(label) if h[0] == label]
    if not hits:
        raise SystemExit('tab not found: ' + label)
    hits.sort(key=lambda tb: tb[1][1])
    return center(hits[0][1])


def open_tab(label):
    x, y = tab_xy(label)
    tap(x, y)
    time.sleep(1.0)
    return (x, y)


def brightness(path):
    from PIL import Image
    im = Image.open(path).convert('L').resize((64, 102))
    px = list(im.getdata())
    return sum(px) / len(px)


def logs(pattern, n=80, timeout=90):
    out, _ = sh('hilog -x | grep -E "%s" | tail -n %d' % (pattern, n), timeout=timeout)
    return out


def hilog_clear():
    sh('hilog -r')
    time.sleep(0.6)
