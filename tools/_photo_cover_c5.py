"""照片插入 封面批 C5 真机取证小工具（2026-12-03）。

用法：
  python tools/_photo_cover_c5.py <tablet|phone> shot <name>
  python tools/_photo_cover_c5.py <tablet|phone> tap <x> <y> [wait]
  python tools/_photo_cover_c5.py <tablet|phone> dump <tag>
  python tools/_photo_cover_c5.py <tablet|phone> find <id-prefix>
  python tools/_photo_cover_c5.py <tablet|phone> lsphoto
截图存 docs/shots/<name>.png；dump 存 docs/evidence/.dump_<tag>.json。
"""
import json
import os
import re
import subprocess
import sys
import time

sys.stdout.reconfigure(encoding='utf-8', errors='replace')

HDC = r'G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
TABLET = '192.168.5.133:42355'
PHONE = '2UCUT24724009680'
SHOTS = os.path.join(ROOT, 'docs', 'shots')
EVID = os.path.join(ROOT, 'docs', 'evidence')
APP_FILES = '/data/app/el2/100/base/com.dlzz.carriagereturn/haps/entry/files'


def run(dev, *args, timeout=60):
    p = subprocess.run([HDC, '-t', dev] + list(args), capture_output=True, text=True,
                       encoding='utf-8', errors='replace', timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


def sh(dev, cmd, timeout=60):
    return run(dev, 'shell', cmd, timeout=timeout)


def shot(dev, name):
    sh(dev, 'snapshot_display -f /data/local/tmp/_cap.jpeg')
    tmp = os.path.join(EVID, '.cap.jpeg')
    run(dev, 'file', 'recv', '/data/local/tmp/_cap.jpeg', tmp)
    from PIL import Image
    im = Image.open(tmp)
    out = os.path.join(SHOTS, name + '.png')
    im.save(out)
    print('[shot]', out, im.size)
    return out


def tap(dev, x, y, wait=1.5):
    sh(dev, 'uitest uiInput click %d %d' % (int(x), int(y)))
    time.sleep(wait)


def dump(dev, tag):
    sh(dev, 'uitest dumpLayout -i -p /data/local/tmp/_dump.json')
    local = os.path.join(EVID, '.dump_%s.json' % tag)
    run(dev, 'file', 'recv', '/data/local/tmp/_dump.json', local)
    with open(local, encoding='utf-8') as f:
        d = json.load(f)
    return d if isinstance(d, list) else [d]


def walk(n, out):
    out.append(n)
    for c in n.get('children') or []:
        walk(c, out)


def nodes(wins):
    out = []
    for w in wins:
        walk(w, out)
    return out


def bounds(node):
    nums = [int(float(v)) for v in re.findall(r'-?\d+(?:\.\d+)?',
                                                node.get('attributes', {}).get('bounds') or '')]
    return nums if len(nums) >= 4 else None


def main():
    dev = TABLET if sys.argv[1] == 'tablet' else PHONE
    cmd = sys.argv[2]
    if cmd == 'shot':
        shot(dev, sys.argv[3])
    elif cmd == 'tap':
        tap(dev, int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5]) if len(sys.argv) > 5 else 1.5)
    elif cmd == 'dump':
        wins = dump(dev, sys.argv[3])
        for n in nodes(wins):
            a = n.get('attributes', {})
            i = a.get('id') or ''
            t = a.get('text') or ''
            if i or t.strip():
                print(a.get('type'), i, a.get('bounds'), repr(t)[:60],
                      'click' if a.get('clickable') == 'true' else '')
    elif cmd == 'find':
        prefix = sys.argv[3]
        wins = dump(dev, 'find')
        for n in nodes(wins):
            a = n.get('attributes', {})
            i = a.get('id') or ''
            if i.startswith(prefix):
                print(a.get('type'), i, a.get('bounds'), repr(a.get('text') or '')[:40])
    elif cmd == 'lsphoto':
        print(sh(dev, 'ls -l %s/imports/photo 2>&1' % APP_FILES)[0])


if __name__ == '__main__':
    main()
