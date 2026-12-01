#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""成就弹窗统一批（2026-12-01）真机辅助：dump／点击／截图／hilog。

用法：
  python tools/_ach_popup.py dump   tablet|phone
  python tools/_ach_popup.py find   tablet|phone <text>
  python tools/_ach_popup.py click  tablet|phone <x> <y>
  python tools/_ach_popup.py clickid tablet|phone <id>
  python tools/_ach_popup.py clicktext tablet|phone <text>
  python tools/_ach_popup.py shot   tablet|phone <out.png>
  python tools/_ach_popup.py wake   tablet|phone
  python tools/_ach_popup.py start  tablet|phone
  python tools/_ach_popup.py stop   tablet|phone
  python tools/_ach_popup.py clean  tablet|phone
  python tools/_ach_popup.py log    tablet|phone <pattern> [n]
  python tools/_ach_popup.py logclear tablet|phone

只用 `uitest uiInput click`（本机 input 命令不存在）。所有点击前由调用方自行确认前台；
本脚本的 clicktext／clickid 会先 dump 断言 App 文案。
"""
import json
import os
import re
import subprocess
import sys
import time

HDC = r"G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
DEVICES = {
    "tablet": "192.168.5.133:42355",
    "phone": "2UCUT24724009680",
}
APP = "com.dlzz.carriagereturn"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP = os.path.join(ROOT, ".tmp-ach")
os.makedirs(TMP, exist_ok=True)

APP_MARKERS = ["回车", "继续写作", "开始写作", "开始打字", "未命名", "新建卷宗",
               "新建纸张", "字体管理", "纸张自定义", "重播页面引导", "收藏", "换装",
               "设置", "导出", "换行", "换纸", "成就", "Courier Prime", "REGEN", "Aa"]


def sh(dev, cmd, timeout=120):
    return subprocess.run([HDC, "-t", DEVICES[dev], "shell", cmd],
                          capture_output=True, text=True, timeout=timeout).stdout


def wake(dev):
    sh(dev, "power-shell timeout -o 2147483647")
    sh(dev, "power-shell wakeup")
    sh(dev, "power-shell setmode 602")


def stop(dev):
    sh(dev, "aa force-stop " + APP)


def start(dev, wait=8.0):
    sh(dev, "aa start -a EntryAbility -b " + APP)
    time.sleep(wait)


def clean(dev):
    stop(dev)
    out = sh(dev, "bm clean -n %s -d" % APP, timeout=180)
    print("bm clean:", out.strip())


def dump_paths(dev):
    tag = "tab" if dev == "tablet" else "phone"
    return ("/data/local/tmp/_ach_dump_%s.json" % tag,
            os.path.join(TMP, "dump_%s.json" % tag))


def dump(dev):
    remote, local = dump_paths(dev)
    sh(dev, "uitest dumpLayout -p " + remote)
    time.sleep(0.7)
    subprocess.run([HDC, "-t", DEVICES[dev], "file", "recv", remote, local],
                   capture_output=True, text=True, timeout=90)
    with open(local, "r", encoding="utf-8") as f:
        return json.load(f)


def walk(node, out):
    a = node.get("attributes", {}) or {}
    text = a.get("text", "")
    nid = a.get("id", "")
    bounds = a.get("bounds", "")
    if text or nid:
        out.append({"text": text, "id": nid, "bounds": bounds,
                    "type": a.get("type", "")})
    for c in (node.get("children") or []):
        walk(c, out)


def nodes(d):
    out = []
    walk(d, out)
    return out


def texts(d):
    return [n["text"] for n in nodes(d) if n["text"]]


def parse_bounds(s):
    m = re.findall(r"\[(\d+),(\d+)\]", s or "")
    if len(m) < 2:
        return None
    (x1, y1), (x2, y2) = m[0], m[1]
    return int(x1), int(y1), int(x2), int(y2)


def center(s):
    b = parse_bounds(s)
    if b is None:
        return None
    x1, y1, x2, y2 = b
    return (x1 + x2) // 2, (y1 + y2) // 2


def assert_app(d):
    t = texts(d)
    if not any(m in "".join(t) for m in APP_MARKERS):
        raise SystemExit("ABORT: App 不在前台；dump 文本前 20 条=%r" % t[:20])


def click(dev, x, y, settle=1.4):
    sh(dev, "uitest uiInput click %d %d" % (int(x), int(y)))
    time.sleep(settle)


def find_node(dev, key, by_id=False):
    d = dump(dev)
    assert_app(d)
    ns = nodes(d)
    # 精确匹配优先（避免 "稿纸" 命中说明文字 "选择信纸／稿纸…"）
    for n in ns:
        v = n["id"] if by_id else n["text"]
        if v == key:
            return n, d
    if by_id:
        return None, d
    for n in ns:
        if key in n["text"]:
            return n, d
    return None, d


def clicktext(dev, text, settle=1.4):
    n, d = find_node(dev, text)
    if n is None:
        raise SystemExit("clicktext miss: %s; texts=%r" % (text, texts(d)[:40]))
    c = center(n["bounds"])
    print("clicktext", text, "->", c, n["bounds"])
    click(dev, c[0], c[1], settle)
    return c


def clickid(dev, nid, settle=1.4):
    n, d = find_node(dev, nid, by_id=True)
    if n is None:
        raise SystemExit("clickid miss: %s" % nid)
    c = center(n["bounds"])
    print("clickid", nid, "->", c, n["bounds"])
    click(dev, c[0], c[1], settle)
    return c


def shot(dev, out):
    tag = "tab" if dev == "tablet" else "phone"
    remote = "/data/local/tmp/_ach_shot_%s.jpeg" % tag
    sh(dev, "uitest screenCap -p " + remote)
    time.sleep(0.3)
    local = os.path.join(ROOT, out)
    os.makedirs(os.path.dirname(local), exist_ok=True)
    r = subprocess.run([HDC, "-t", DEVICES[dev], "file", "recv", remote, local],
                       capture_output=True, text=True, timeout=90)
    if not os.path.isfile(local) or os.path.getsize(local) == 0:
        raise SystemExit("shot failed: " + (r.stdout or "") + (r.stderr or ""))
    print("shot", out, os.path.getsize(local))


def log(dev, pattern, n=80):
    out = sh(dev, 'hilog -x | grep -E "%s" | tail -n %d' % (pattern, n), timeout=90)
    return out


def logclear(dev):
    sh(dev, "hilog -r")


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    cmd, dev = sys.argv[1], sys.argv[2]
    if dev not in DEVICES:
        raise SystemExit("device must be tablet|phone")
    if cmd == "wake":
        wake(dev)
    elif cmd == "start":
        start(dev)
    elif cmd == "stop":
        stop(dev)
    elif cmd == "clean":
        clean(dev)
    elif cmd == "dump":
        print(json.dumps(nodes(dump(dev)), ensure_ascii=False, indent=1))
    elif cmd == "find":
        n, d = find_node(dev, sys.argv[3])
        print(json.dumps(n, ensure_ascii=False) if n else "MISS")
    elif cmd == "click":
        and_assert = dump(dev)
        assert_app(and_assert)
        click(dev, sys.argv[3], sys.argv[4])
    elif cmd == "clickid":
        clickid(dev, sys.argv[3])
    elif cmd == "clicktext":
        clicktext(dev, sys.argv[3])
    elif cmd == "shot":
        shot(dev, sys.argv[3])
    elif cmd == "log":
        print(log(dev, sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 80))
    elif cmd == "logclear":
        logclear(dev)
    else:
        raise SystemExit("unknown cmd " + cmd)


if __name__ == "__main__":
    main()
