"""顶盖去 V 叉批：双机证据截图 + 状态落盘。

用法：python -I tools/_topcover_removefork_shots.py <tablet|phone> <base_num>

流程（每机独立）：bm clean 冷启 → 空纸 → 空纸截图 → 门图 A/B（间隔 1.5s）
→ 打 10 行小写 h → 10 行纸截图。截图号从 base_num 起连续排；每张截图前点掉
成就弹窗；两种状态的 p26_top_cover / p26_knurl_wheel 等 dump 边界写入
docs/evidence/audit/topcover-removefork-<dev>-state.json（像素验收用）。
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _topcover_opt_dev as D  # noqa: E402

DEV = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
NUM = int(sys.argv[2]) if len(sys.argv) > 2 else 4318
LOG = []


def say(msg):
    print(msg)
    LOG.append(msg)


def calm():
    """成就弹窗（累计保存 10 次／换色带等）会压暗全屏并吞点击：出现「知道了」就点掉。"""
    for _ in range(4):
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


def lines(keys, n):
    for i in range(n):
        keys.tap('H')
        if i < n - 1:
            keys.tap('⏎', 0.65)
    time.sleep(1.4)


def bounds():
    wins = D.dump_all()
    out = {}
    for i in ('p26_stage', 'p26_top_cover', 'p26_function_caps', 'p26_knurl_wheel', 'p25_key_grid'):
        b = D.by_id(i, wins)
        out[i] = b[0] if b else None
    out['regen'] = D.by_text('REGEN', wins)
    return out


def snap(states, key, name):
    global NUM
    calm()
    D.shot(NUM, name)
    say('[shot] %d %s' % (NUM, name))
    NUM += 1
    time.sleep(0.9)
    states[key] = bounds()
    say('[bounds %s] topcover=%s wheel=%s' % (key, states[key]['p26_top_cover'], states[key]['p26_knurl_wheel']))


def main():
    states = {}
    D.dev(DEV)
    say('==== removefork shots %s base=%d' % (DEV, NUM))
    calm()
    D.fresh()
    time.sleep(1.2)
    calm()
    snap(states, 'empty', 'topcover_removefork_empty')
    # 门图 A/B：静止两帧（间隔 1.5s）
    time.sleep(1.5)
    snap(states, 'gate_a', 'topcover_removefork_gate_a')
    time.sleep(1.5)
    snap(states, 'gate_b', 'topcover_removefork_gate_b')
    # 10 行小写 h
    keys = Keys()
    lines(keys, 10)
    say('[lines] dumped rows 10 (visual)')
    snap(states, 'lines10', 'topcover_removefork_10lines')

    outp = os.path.join(D.EVID, 'topcover-removefork-%s-state.json' % DEV)
    with open(outp, 'w', encoding='utf-8') as f:
        json.dump(states, f, ensure_ascii=False, indent=2)
    say('[state] ' + outp)
    logp = os.path.join(D.EVID, 'topcover-removefork-%s-logs.txt' % DEV)
    with open(logp, 'w', encoding='utf-8') as f:
        f.write('\n'.join(LOG) + '\n')
    try:
        cover = D.logs('TopCover26|topcover')
        with open(logp, 'a', encoding='utf-8') as f:
            f.write('\n--- hilog TopCover26/topcover ---\n' + cover + '\n')
    except Exception as e:  # noqa: BLE001
        say('[logs] skipped: %s' % e)


if __name__ == '__main__':
    main()
