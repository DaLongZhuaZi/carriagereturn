"""顶盖重构 阶段 1：双机静态壳取证工具（安装/冷启/灯态/10 行纸/截图/像素）。

与 _lamp_dev.py、_funcrow_gate.py 同口径：hdc 走参数数组；截图 snapshot_display → recv → PNG。
用法：
  python -I tools/_topcover_stage1.py setup
  python -I tools/_topcover_stage1.py fresh tablet
  python -I tools/_topcover_stage1.py state tablet
  python -I tools/_topcover_stage1.py lamp tablet
  python -I tools/_topcover_stage1.py lines tablet 10
  python -I tools/_topcover_stage1.py shot 4258 topcover_empty_lamp_on tablet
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


def run(*args, timeout=90):
    cmd = [HDC, '-t', T] + list(args)
    p = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


def sh(cmd, timeout=90):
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


def logs(pattern, n=120, timeout=120):
    out, _ = sh('hilog -x | grep -E "%s" | tail -n %d' % (pattern, n), timeout=timeout)
    return out


def hilog_clear():
    sh('hilog -r')
    time.sleep(0.6)


def install(timeout=300):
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
    """清数据冷启 → 跳过引导 → 主页开始 → 打字机页（空纸、默认 1920s/letter/Courier Prime、灯开）。"""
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
    print(logs('TopCover26'))


def lamp():
    """拉链灯开关：优先点 accessibilityText='拉链灯开关' 的热区；dump 里没有时回落到球心坐标
    （几何：x=30·sx，y=(46+23+85)·sy+12·sx；平板 (132,532)／手机 (101,560) px）。"""
    wins = dump_all()
    hits = by_text('拉链灯开关', wins)
    if hits:
        x, y = center(hits[0][1])
    else:
        x, y = (132, 532) if T == TABLET else (101, 560)
    hilog_clear()
    tap(x, y)
    time.sleep(1.4)
    print('[lamp] tap=%s' % ((x, y),))
    print(logs('pullchain lamp', n=5))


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


def lines(n, key='H'):
    """打 n 行：每行一个字符键，行间一个 ⏎（共 2n-1 次点按）。键盘键帽默认大写（'H'）。
    节奏放慢到 0.50s/0.60s，避开换行后纸上滑动画吞点按（实测 0.20/0.28 会吞 1 个）。"""
    for i in range(n):
        p = tap_key(key)
        print('[lines]', key, i + 1, p)
        time.sleep(0.50)
        if i < n - 1:
            tap_text('⏎')
            time.sleep(0.60)
    time.sleep(2.6)
    wins = dump_all()
    rows = 0
    for node in walk_all(wins):
        a = node.get('attributes', {})
        t = a.get('text') or ''
        b = bbox(node)
        if t and re.fullmatch(r'[Hh]+', t) and b and (b[3] - b[1]) > 20 and (b[1] > 200):
            rows += 1
    print('[lines] paper rows with text =', rows, '(expect', n, ')')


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
    which = sys.argv[2] if len(sys.argv) > 2 else 'tablet'
    dev(which)
    if cmd == 'install':
        install()
    elif cmd == 'fresh':
        fresh()
    elif cmd == 'state':
        state()
    elif cmd == 'lamp':
        lamp()
    elif cmd == 'lines':
        lines(int(sys.argv[3]) if len(sys.argv) > 3 else 10)
    elif cmd == 'log':
        print(logs(sys.argv[3] if len(sys.argv) > 3 else 'TopCover26'))
    else:
        print('unknown', cmd)


if __name__ == '__main__':
    main()
