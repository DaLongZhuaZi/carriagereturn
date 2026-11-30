"""顶盖优化批：双机证据截图驱动（空纸 / 10 行纸 / 拨片三档 / 计数器 / 滚花轮）。

用法：python -I tools/_topcover_opt_shots.py <tablet|phone> <base_num>
截图号从 base_num 起连续排；日志写 docs/evidence/audit/topcover-opt-<dev>-logs.txt。
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _topcover_opt_dev as D  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
NUM = int(sys.argv[2]) if len(sys.argv) > 2 else 4270
TAG = 'tab' if DEV == 'tablet' else 'ph'
LOGPATH = os.path.join(D.EVID, 'topcover-opt-%s-logs.txt' % DEV)
LOG = []


def say(msg):
    print(msg)
    LOG.append(msg)


def log_grep(pattern, n=80):
    out = D.logs(pattern, n=n)
    say('--- hilog %s ---' % pattern)
    say(out if out else '(none)')
    return out


def calm():
    """成就弹窗（累计保存 10 次／换色带等）会压暗全屏并吞点击：出现「知道了」就点掉。"""
    for _ in range(3):
        wins = D.dump_all()
        hits = D.by_text('知道了', wins)
        if not hits:
            return False
        x, y = D.center(hits[0][1])
        D.tap(x, y)
        say('[calm] dismiss achievement dialog at %s' % ((x, y),))
        time.sleep(1.0)
    return True


class Keys:
    def __init__(self):
        wins = D.dump_all()
        self.grid = D.by_id('p25_key_grid', wins)
        self.pos = {}
        for label in ('H', '⏎'):
            self.pos[label] = self._find(label, wins)

    def _find(self, label, wins):
        hits = D.by_text(label, wins)
        exact = [(t, b) for t, b in hits if t == label]
        pool = exact if exact else hits
        best = None
        for t, b in pool:
            cy = (b[1] + b[3]) / 2
            if self.grid and not (self.grid[0][1] <= cy <= self.grid[0][3]):
                continue
            area = (b[2] - b[0]) * (b[3] - b[1])
            if best is None or area > best[0]:
                best = (area, b)
        if best is None:
            # 功能行键（如 ⏎）在键盘井之上，不受 key grid 过滤
            for t, b in pool:
                area = (b[2] - b[0]) * (b[3] - b[1])
                if best is None or area > best[0]:
                    best = (area, b)
        if best is None:
            raise SystemExit('key not found: ' + label)
        return D.center(best[1])

    def tap(self, label, delay=0.55):
        calm()
        x, y = self.pos[label]
        D.tap(x, y)
        time.sleep(delay)
        calm()


def type_n(keys, label, n):
    for _ in range(n):
        keys.tap(label)


def lines(keys, n):
    for i in range(n):
        keys.tap('H', 0.55)
        if i < n - 1:
            keys.tap('⏎', 0.65)
    time.sleep(1.2)


def shot(name):
    global NUM
    calm()
    D.shot(NUM, name)
    say('[shot] %d %s' % (NUM, name))
    NUM += 1
    # snapshot_display 期间注入的点击会被吞（实测）：截图后留出静默期
    time.sleep(0.9)


def wheel_swipe(up=True, dy=22):
    b = D.wheel_bounds()
    x = (b[0] + b[2]) // 2
    if up:
        y1, y2 = b[3] - 8, b[3] - 8 - dy
    else:
        y1, y2 = b[1] + 8, b[1] + 8 + dy
    D.sh('uitest uiInput swipe %d %d %d %d 300' % (x, y1, x, y2))
    say('[wheel swipe] %s %d->%d x=%d' % ('up' if up else 'down', y1, y2, x))


def do_wheel(up=True, dy=22):
    """拨轮并确认 hilog 有 knurl step；snapshot 后首拨偶发被吞，重试。"""
    for attempt in range(3):
        calm()
        D.hilog_clear()
        wheel_swipe(up, dy)
        time.sleep(1.3)
        out = D.logs('knurl step', n=30)
        if out.strip():
            say('[wheel ok] attempt %d' % (attempt + 1))
            say(out)
            return True
        say('[wheel retry] attempt %d no step' % (attempt + 1))
        time.sleep(0.6)
    say('[wheel FAIL] no knurl step after 3 tries')
    return False


def do_dial(expect_to):
    """点按拨片并确认日志到达 expect_to；snapshot 后首点偶发被吞，重试。"""
    for attempt in range(3):
        calm()
        D.hilog_clear()
        dial_tap()
        time.sleep(1.0)
        out = D.logs('dial tap', n=3)
        if ('-> %d' % expect_to) in out:
            say('[dial ok] -> %d attempt %d' % (expect_to, attempt + 1))
            return True
        say('[dial retry] expect %d attempt %d: %s' % (expect_to, attempt + 1, out.strip()))
        time.sleep(0.6)
    say('[dial FAIL] expect %d' % expect_to)
    return False


def dial_tap():
    D.tap_frac(0.105, 0.325)


def counter_tap():
    D.tap_frac(0.845, 0.265)


def main():
    D.dev(DEV)
    D.sh('power-shell setmode 602; power-shell timeout -o 2147483647; power-shell wakeup')
    say('=== device %s base %d ===' % (DEV, NUM))

    # ---------- 空纸 ----------
    D.fresh()
    time.sleep(1.0)
    D.hilog_clear()
    keys = Keys()
    shot('topcover_opt_empty_dial_black')
    do_dial(1)
    shot('topcover_opt_empty_dial_blue')
    do_dial(2)
    shot('topcover_opt_empty_dial_red')
    do_dial(0)
    time.sleep(0.8)
    log_grep('dial tap|topcover dial')

    type_n(keys, 'H', 3)
    time.sleep(1.0)
    shot('topcover_opt_empty_counter_0003')
    type_n(keys, 'H', 6)
    time.sleep(1.0)
    shot('topcover_opt_empty_counter_0009')
    type_n(keys, 'H', 1)
    time.sleep(1.0)
    shot('topcover_opt_empty_counter_0010')
    say('[counter] expected 3 -> 9 -> 10 (units roll 9->0)')

    shot('topcover_opt_empty_wheel_before')
    do_wheel(True)
    shot('topcover_opt_empty_wheel_after')

    # ---------- 10 行纸 ----------
    D.fresh()
    time.sleep(1.0)
    D.hilog_clear()
    keys = Keys()
    lines(keys, 10)
    shot('topcover_opt_lines10_dial_black')
    do_dial(1)                           # black -> blue
    keys.tap('H', 0.8)                   # one blue glyph
    time.sleep(0.8)
    shot('topcover_opt_lines10_dial_blue_typed')
    do_dial(2)                           # blue -> red
    keys.tap('H', 0.8)                   # one red glyph
    time.sleep(0.8)
    shot('topcover_opt_lines10_dial_red_typed')
    shot('topcover_opt_lines10_counter')
    log_grep('dial tap|topcover dial|counter mode')

    shot('topcover_opt_lines10_wheel_before')
    do_wheel(True)
    shot('topcover_opt_lines10_wheel_after')

    with open(LOGPATH, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(LOG))
    print('[logs]', LOGPATH)
    print('[next] base num now', NUM)


if __name__ == '__main__':
    main()
