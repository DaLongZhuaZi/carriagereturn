"""顶盖优化批：双机取证工具（安装/冷启/拨片/计数器/滚花轮/截图）。

与 _topcover_stage1.py 同口径：hdc 走参数数组；截图 snapshot_display -> recv -> PNG。
用法：
  python -I tools/_topcover_opt_dev.py setup
  python -I tools/_topcover_opt_dev.py fresh tablet
  python -I tools/_topcover_opt_dev.py state tablet
  python -I tools/_topcover_opt_dev.py dial tablet          # 点按拨片一次
  python -I tools/_topcover_opt_dev.py counter tablet       # 点按计数器一次
  python -I tools/_topcover_opt_dev.py swipe tablet dial up|down
  python -I tools/_topcover_opt_dev.py swipe tablet wheel up|down
  python -I tools/_topcover_opt_dev.py key tablet H 3
  python -I tools/_topcover_opt_dev.py shot 4270 name tablet
  python -I tools/_topcover_opt_dev.py log TopCover26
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
HAP = os.path.join(ROOT, 'entry', 'build', 'default', 'outputs', 'default', 'entry-default-signed.hap')

TABLET = '192.168.5.133:42355'
PHONE = '2UCUT24724009680'
T = TABLET


def dev(name):
    global T
    T = TABLET if name == 'tablet' else PHONE
    return T


def run(*args, timeout=120):
    cmd = [HDC, '-t', T] + list(args)
    p = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


def sh(cmd, timeout=120):
    return run('shell', cmd, timeout=timeout)


def shot(num, name, kind='shots'):
    base = '%d_%s_%s' % (num, name, 'tablet' if T == TABLET else 'phone')
    path = os.path.join(SHOTS if kind == 'shots' else EVID, base + '.png')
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


def dump_all(local='.d_opt.json'):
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


def logs(pattern, n=160, timeout=150):
    out, _ = sh('hilog -x | grep -E "%s" | tail -n %d' % (pattern, n), timeout=timeout)
    return out


def hilog_clear():
    sh('hilog -r')
    time.sleep(0.6)


def install(timeout=600):
    out, err = run('install', '-r', HAP, timeout=timeout)
    ok = 'successfully' in (out + err)
    print('[install]', 'ok' if ok else 'FAIL', (out + ' ' + err).strip()[:200])
    return ok


def launch(wait=9.0):
    sh('aa force-stop ' + BUNDLE, timeout=40)
    time.sleep(1.0)
    sh('aa start -a EntryAbility -b ' + BUNDLE, timeout=40)
    time.sleep(wait)


def goto_typing(wait=2.5):
    wins = dump_all()
    if by_id('p26_stage', wins) or by_id('p25_key_grid', wins):
        print('[goto_typing] already')
        return True
    for label in ('继续写作', '开始打字'):
        hits = by_text(label, wins)
        if hits:
            x, y = center(hits[0][1])
            tap(x, y)
            print('[goto_typing] tap', label, (x, y))
            time.sleep(wait)
            wins = dump_all()
            if by_id('p26_stage', wins) or by_id('p25_key_grid', wins):
                return True
    print('[goto_typing] FAIL')
    return False


def fresh(wait=9.0):
    sh('bm clean -n ' + BUNDLE + ' -d', timeout=60)
    launch(wait=wait)
    wins = dump_all()
    hits = by_text('跳过', wins)
    if hits:
        x, y = center(hits[0][1])
        tap(x, y)
        print('[fresh] skip', (x, y))
        time.sleep(1.2)
        wins = dump_all()
    btn = by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('fresh: no home__start_btn')
    x, y = center(btn[0])
    tap(x, y)
    print('[fresh] start', (x, y))
    time.sleep(3.2)
    wins = dump_all()
    if not (by_id('p26_stage', wins) or by_id('p25_key_grid', wins)):
        raise SystemExit('fresh: not on typing page')
    print('[fresh] on typing page')


def state():
    wins = dump_all()
    for i in ('p26_stage', 'p26_top_cover', 'p26_function_caps', 'p26_knurl_wheel', 'p25_key_grid'):
        print('[id]', i, by_id(i, wins))
    for t in ('拉链灯开关', 'REGEN', '0000'):
        print('[text]', t, by_text(t, wins))
    print('[cover hilog]')
    print(logs('TopCover26|topcover'))
    print('[counter values]')
    print(logs('odometer|cover counter|topcover counter', n=30))


def topcover():
    b = by_id('p26_top_cover')
    if not b:
        raise SystemExit('no p26_top_cover')
    return b[0]


def local(fx, fy):
    b = topcover()
    return b[0] + fx * (b[2] - b[0]), b[1] + fy * (b[3] - b[1])


def tap_frac(fx, fy):
    x, y = local(fx, fy)
    tap(x, y)
    print('[tap_frac]', fx, fy, (x, y))
    return x, y


def wheel_bounds():
    b = by_id('p26_knurl_wheel')
    if not b:
        raise SystemExit('no p26_knurl_wheel')
    return b[0]


def swipe_wheel(up=True, velocity=300):
    b = wheel_bounds()
    x = (b[0] + b[2]) // 2
    if up:
        y1, y2 = b[3] - 4, b[1] + 4
    else:
        y1, y2 = b[1] + 4, b[3] - 4
    sh('uitest uiInput swipe %d %d %d %d %d' % (x, y1, x, y2, velocity))
    print('[swipe_wheel]', 'up' if up else 'down', (x, y1), (x, y2), velocity)


def swipe_dial(up=True, velocity=300):
    b = topcover()
    x = b[0] + (0.08 + 0.025) * (b[2] - b[0])
    y0 = b[1] + 0.15 * (b[3] - b[1])
    y1 = b[1] + 0.50 * (b[3] - b[1])
    if up:
        a, c = y1 - 2, y0 + 2
    else:
        a, c = y0 + 2, y1 - 2
    sh('uitest uiInput swipe %d %d %d %d %d' % (x, a, x, c, velocity))
    print('[swipe_dial]', 'up' if up else 'down', (x, a), (x, c), velocity)


def tap_key(label):
    wins = dump_all()
    grid = by_id('p25_key_grid', wins)
    hits = by_text(label, wins)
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


def key(label, n=1, delay=0.55):
    for i in range(n):
        p = tap_key(label)
        print('[key]', label, i + 1, p)
        time.sleep(delay)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'status'
    if cmd == 'setup':
        for name in ('tablet', 'phone'):
            dev(name)
            sh('power-shell timeout -o 2147483647')
            sh('power-shell wakeup')
            sh('power-shell setmode 602')
            p = shot(0, '_bright', kind='evidence')
            print('[bright]', name, round(brightness(p), 1))
        return
    if cmd == 'shot':
        dev(sys.argv[4] if len(sys.argv) > 4 else 'tablet')
        shot(int(sys.argv[2]), sys.argv[3])
        return
    if cmd == 'install':
        dev(sys.argv[2] if len(sys.argv) > 2 else 'tablet')
        install()
        return
    which = sys.argv[2] if len(sys.argv) > 2 else 'tablet'
    dev(which)
    if cmd == 'fresh':
        fresh()
    elif cmd == 'state':
        state()
    elif cmd == 'dial':
        tap_frac(0.105, 0.325)
    elif cmd == 'counter':
        tap_frac(0.845, 0.265)
    elif cmd == 'swipe':
        what = sys.argv[3] if len(sys.argv) > 3 else 'dial'
        up = (sys.argv[4] if len(sys.argv) > 4 else 'up') != 'down'
        if what == 'wheel':
            swipe_wheel(up)
        else:
            swipe_dial(up)
    elif cmd == 'key':
        key(sys.argv[3] if len(sys.argv) > 3 else 'H',
            int(sys.argv[4]) if len(sys.argv) > 4 else 1,
            float(sys.argv[5]) if len(sys.argv) > 5 else 0.55)
    elif cmd == 'log':
        print(logs(sys.argv[3] if len(sys.argv) > 3 else 'TopCover26'))
    else:
        print('unknown', cmd)


if __name__ == '__main__':
    main()
