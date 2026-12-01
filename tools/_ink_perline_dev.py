"""墨色系统批（ink/per-line-ribbon）· 双机取证脚本。

用法（全部从仓库根运行）：
  python -I tools/_ink_perline_dev.py before <tablet|phone>      # 基底 663ad95 构建：单色行为 before 证据
  python -I tools/_ink_perline_dev.py gatebefore <tablet|phone>  # 基底 663ad95 构建：四机型空纸门图
  python -I tools/_ink_perline_dev.py after <tablet|phone>       # 本批构建：逐行墨色 after 证据
  python -I tools/_ink_perline_dev.py gateafter <tablet|phone>   # 本批构建：四机型空纸门图
  python -I tools/_ink_perline_dev.py export <tablet|phone>      # 本批构建：导出页预览 + 图片导出物

输出：
  - docs/shots/<num>_...png（after / export 主证据，编号由调用方起）
  - docs/evidence/ink-perline-<phase>-<dev>-state.json（dump 文本行 bbox / 拨片 hilog / 纸面 bbox）
  - docs/evidence/ink-perline-<phase>-<dev>-logs.txt
before / gatebefore 的截图写 docs/evidence/ink-perline-before-*.png（不进 shots 编号）。
"""
from __future__ import annotations

import json
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lamp_dev as L  # noqa: E402

ROOT = L.ROOT
EVID = os.path.join(ROOT, 'docs', 'evidence')
MACHINES = ['1920s', '1930s', '1950s', '1960s']
PILLS = {
    'tablet': {'1920s': (186, 861), '1930s': (487, 861), '1950s': (788, 861), '1960s': (1090, 861)},
    'phone': {'1920s': (159, 1224), '1930s': (377, 1224), '1950s': (595, 1224), '1960s': (813, 1224)},
}
LOG: list[str] = []
NUM = 3893
DEV = 'tablet'
SCREEN = {'tablet': (1600, 2560), 'phone': (1224, 2776)}


def DEV_X() -> int:
    return SCREEN[DEV][0] // 2


def DEV_H() -> int:
    return SCREEN[DEV][1]


def say(*msg) -> None:
    line = ' '.join(str(m) for m in msg)
    print(line)
    LOG.append(line)


def dump_windows():
    return L.dump_all()


def bbox_of_id(name):
    hits = L.by_id(name)
    return hits[0] if hits else None


def text_nodes_in_paper(include_blank: bool = False):
    """纸面（p35_paper）内的 Text 节点：文本 + px bbox，按 y 排序。

    include_blank=True 时连空白行（PaperPanel26 用 ' ' 占位）一起算，用于判定换行是否生效。
    """
    wins = dump_windows()
    paper = L.by_id('p35_paper', wins)
    if not paper:
        return []
    pb = paper[0]
    out = []
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        if not include_blank and not t.strip():
            continue
        b = L.bbox(n)
        if not b:
            continue
        cx = (b[0] + b[2]) / 2
        cy = (b[1] + b[3]) / 2
        if pb[0] <= cx <= pb[2] and pb[1] <= cy <= pb[3]:
            out.append({'text': t, 'bounds': b})
    out.sort(key=lambda r: r['bounds'][1])
    return out


def key_map():
    """键帽 label -> 中心（只取 p25_key_grid 内、文本完全相等的节点，取面积最大者）。"""
    wins = dump_windows()
    grid = L.by_id('p25_key_grid', wins)
    gb = grid[0] if grid else None
    best: dict[str, tuple[int, int, int]] = {}
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        if t == '':
            continue
        b = L.bbox(n)
        if not b:
            continue
        cy = (b[1] + b[3]) / 2
        if gb and not (gb[1] <= cy <= gb[3]):
            continue
        area = (b[2] - b[0]) * (b[3] - b[1])
        if t not in best or area > best[t][2]:
            best[t] = ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2, area)
    return {k: (v[0], v[1]) for k, v in best.items()}


def tap_key(keys: dict, label: str, delay: float = 0.55) -> None:
    if label not in keys:
        keys = key_map()
    if label not in keys:
        raise SystemExit('key not found: ' + label)
    x, y = keys[label]
    say('[key]', label, '->', (x, y))
    L.tap(x, y)
    time.sleep(delay)


def total_text_len() -> int:
    return sum(len(t['text']) for t in text_nodes_in_paper())


def type_text(keys: dict, s: str) -> None:
    """逐字敲；每次点后核对纸面总字数，被吞的点击重试（实测 uiInput click 偶发丢点）。"""
    for ch in s:
        time.sleep(0.4)
        before = total_text_len()
        tap_key(keys, ch.upper(), 0.9)
        if total_text_len() <= before:
            say('[key] swallowed', ch, 'retry')
            time.sleep(0.8)
            tap_key(key_map(), ch.upper(), 0.9)


def tap_return(keys: dict) -> None:
    """回车键：点后以 hilog 的 trigger newline / newlineDone 为准；被吞则静默重试一次。"""
    for attempt in range(3):
        fresh = key_map()
        clear_hilog()
        tap_key(fresh, 'RETURN', 1.4)
        out, _ = L.sh("hilog -x | grep -E 'trigger newline|newlineDone' | tail -n 2", timeout=60)
        if 'newline' in out:
            say('[return] newline ok', out.replace('\n', ' | '))
            return
        say('[return] tap swallowed, retry', attempt + 1)
        time.sleep(1.2)
    raise SystemExit('return key never triggered newline')


def clear_hilog() -> None:
    L.sh('hilog -r', timeout=30)


def dial_log() -> str:
    out, _ = L.sh("hilog -x | grep 'topcover dial' | tail -n 3", timeout=60)
    return out.strip()


def dismiss_achievement() -> None:
    """换色带首次触发「色带一新」成就弹窗：截图前点掉，避免遮罩压暗画面/吞点击。"""
    wins = dump_windows()
    if L.by_text('知道了', wins):
        L.tap_text('知道了', wins)
        time.sleep(1.2)
        say('[achievement] dismissed')


def tap_dial() -> str:
    """点一下顶盖色带拨片（循环 BLACK→BLUE→RED→BLACK），返回本次 hilog。"""
    b = bbox_of_id('p26_top_cover')
    if not b:
        raise SystemExit('p26_top_cover not found')
    x = int(b[0] + 0.105 * (b[2] - b[0]))
    y = int(b[1] + 0.25 * (b[3] - b[1]))
    clear_hilog()
    L.tap(x, y)
    time.sleep(1.8)
    dismiss_achievement()
    return dial_log()


def shot(name: str, kind: str = 'shots') -> str:
    path = L.shot(name, kind=kind)
    say('[shot]', os.path.basename(path))
    # snapshot_display 期间注入的点击会被吞（实测）：截图后留静默期（同 _topcover_opt_shots）
    time.sleep(0.9)
    return path


def fresh_start() -> None:
    L.sh('bm clean -n com.dlzz.carriagereturn -d', timeout=60)
    L.launch(wait=9)
    wins = dump_windows()
    hits = L.by_text('跳过', wins)
    if hits:
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(1.2)
        wins = dump_windows()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('fresh: no home__start_btn')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.2)
    wins = dump_windows()
    if not (L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins)):
        raise SystemExit('fresh: not on typing page')
    say('[fresh] on typing page')


def go_home() -> None:
    wins = dump_windows()
    if L.by_id('p26_stage', wins) or L.by_id('p35_paper', wins):
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.8)


def open_theme() -> None:
    wins = dump_windows()
    hits = L.by_text('主题', wins)
    if not hits:
        raise SystemExit('theme nav not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = L.center(h[1])
    L.tap(x, y)
    time.sleep(2.0)


def switch_machine(machine: str) -> None:
    go_home()
    open_theme()
    x, y = PILLS[DEV][machine]
    L.tap(x, y)
    time.sleep(1.2)
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.6)
    wins = dump_windows()
    btn = L.by_id('home__start_btn', wins)
    if not btn:
        raise SystemExit('start button not found after theme')
    x, y = L.center(btn[0])
    L.tap(x, y)
    time.sleep(3.0)


def ensure_typing() -> None:
    for _ in range(6):
        wins = dump_windows()
        if L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins):
            return
        hits = L.by_text('继续写作', wins) + L.by_text('开始打字', wins)
        if hits:
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(2.5)
        else:
            time.sleep(1.0)
    raise SystemExit('not on typing page')


def state(tag: str) -> dict:
    paper = bbox_of_id('p35_paper')
    return {
        'dev': DEV,
        'tag': tag,
        'paper': paper,
        'texts': text_nodes_in_paper(),
        'dialLog': dial_log(),
    }


def save_state(tag: str, data: dict) -> None:
    path = os.path.join(EVID, 'ink-perline-%s-%s-state.json' % (tag, DEV))
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    say('[state]', os.path.basename(path))


def save_log(tag: str) -> None:
    path = os.path.join(EVID, 'ink-perline-%s-%s-logs.txt' % (tag, DEV))
    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(LOG) + '\n')
    say('[log]', os.path.basename(path))


def typing_sequence(tag: str, three_colors: bool) -> None:
    global NUM
    ensure_typing()
    keys = key_map()
    # 行 1：黑
    type_text(keys, 'ABC')
    time.sleep(1.2)
    if tag == 'before':
        shot('ink-perline-before-%s-%s-black' % (DEV, NUM), kind='evidence')
    else:
        shot('%d_ink_perline_%s_black_line' % (NUM, DEV))
    NUM += 1
    st1 = state(tag + '-black')
    # 切蓝（基底构建：整纸变蓝；本批：旧行不变）
    dlog = tap_dial()
    say('[dial]', dlog.replace('\n', ' | '))
    if tag == 'before':
        shot('ink-perline-before-%s-%s-after-blue' % (DEV, NUM), kind='evidence')
    else:
        shot('%d_ink_perline_%s_after_blue_switch' % (NUM, DEV))
    NUM += 1
    st2 = state(tag + '-after-blue')
    st2['dialLog'] = dlog
    # 行 2：蓝
    tap_return(keys)
    type_text(keys, 'DEF')
    time.sleep(1.2)
    if tag == 'before':
        shot('ink-perline-before-%s-%s-blue' % (DEV, NUM), kind='evidence')
    else:
        shot('%d_ink_perline_%s_blue_line' % (NUM, DEV))
    NUM += 1
    st3 = state(tag + '-blue')
    states = [st1, st2, st3]
    if three_colors:
        # 切红 + 行 3
        dlog2 = tap_dial()
        say('[dial2]', dlog2.replace('\n', ' | '))
        tap_return(keys)
        type_text(keys, 'GHI')
        time.sleep(1.2)
        shot('%d_ink_perline_%s_red_line' % (NUM, DEV))
        NUM += 1
        st4 = state(tag + '-red')
        st4['dialLog'] = dlog2
        states.append(st4)
        # A/B 静止连拍
        shot('%d_ink_perline_%s_still_a' % (NUM, DEV))
        NUM += 1
        time.sleep(1.4)
        shot('%d_ink_perline_%s_still_b' % (NUM, DEV))
        NUM += 1
    save_state(tag, {'states': states})
    save_log(tag)


def gate_sequence(tag: str) -> None:
    global NUM
    fresh_start()
    states = []
    for i, machine in enumerate(MACHINES):
        if i > 0:
            switch_machine(machine)
        ensure_typing()
        time.sleep(0.8)
        if tag == 'gatebefore':
            name = 'ink-perline-gatebefore-%s-%s' % (DEV, machine)
            shot(name, kind='evidence')
        else:
            name = '%d_ink_perline_%s_%s_gate' % (NUM, DEV, machine)
            shot(name)
            NUM += 1
        states.append({'machine': machine, 'state': state(tag + '-' + machine)})
    save_state(tag, {'machines': states})
    save_log(tag)


def prepare_colored_doc() -> None:
    """造一篇三行三色文档（abc 黑 / def 蓝 / ghi 红），供导出验收。"""
    fresh_start()
    keys = key_map()
    type_text(keys, 'ABC')
    tap_dial()
    tap_return(keys)
    type_text(keys, 'DEF')
    tap_dial()
    tap_return(keys)
    type_text(keys, 'GHI')
    time.sleep(1.2)
    st = state('export-prep')
    say('[prep]', [(t['text'], t['bounds']) for t in st['texts']])


def tap_exact(needle: str, wins=None) -> bool:
    """只点文本完全相等的节点（避免「分享到任何地方」这类描述被 contains 命中）。"""
    wins = wins if wins is not None else dump_windows()
    cands = []
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        t = a.get('text') or ''
        if t.strip() != needle:
            continue
        b = L.bbox(n)
        if b:
            cands.append((b, (b[2] - b[0]) * (b[3] - b[1])))
    if not cands:
        say('[tap_exact] NOT FOUND', needle)
        return False
    cands.sort(key=lambda x: x[1])
    x, y = L.center(cands[0][0])
    L.tap(x, y)
    say('[tap_exact]', needle, '->', (x, y))
    return True


def ensure_home() -> None:
    for _ in range(4):
        wins = dump_windows()
        if L.by_text('导出', wins) and L.by_id('home__start_btn', wins):
            return
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.4)
    raise SystemExit('ensure_home failed')


def open_export_page() -> None:
    ensure_home()
    wins = dump_windows()
    hits = [h for h in L.by_text('导出', wins) if h[0] == '导出']
    if not hits:
        raise SystemExit('home export entry not found')
    h = max(hits, key=lambda t: t[1][1])
    x, y = L.center(h[1])
    L.tap(x, y)
    time.sleep(2.2)
    wins = dump_windows()
    if not L.by_text('保存到本地', wins):
        raise SystemExit('export page not open')


def find_export_tmp() -> list[str]:
    base = '/data/app/el2/100/base/com.dlzz.carriagereturn/haps/entry/files/export-tmp'
    out, _ = L.sh('ls ' + base, timeout=30)
    return [x.strip() for x in out.splitlines() if x.strip()]


def pull_newest_export(prefix: str) -> str | None:
    """把 export-tmp 里最新的 .png 拉回 docs/evidence（分享面板打开时文件仍在）。"""
    names = find_export_tmp()
    pngs = [n for n in names if n.lower().endswith('.png')]
    if not pngs:
        say('[export] no png in export-tmp:', names)
        return None
    name = sorted(pngs)[-1]
    remote = '/data/app/el2/100/base/com.dlzz.carriagereturn/haps/entry/files/export-tmp/' + name
    local = os.path.join(EVID, 'ink-perline-export-%s-%s.png' % (DEV, prefix))
    out, err = L.run('file', 'recv', remote, local, timeout=60)
    say('[export] pull', name, '->', os.path.basename(local), out, err)
    return local


def in_viewport(b) -> bool:
    """节点中心是否落在滚动视口内（避开顶栏与底部按钮/提示带）。"""
    cy = (b[1] + b[3]) // 2
    return DEV_H() * 0.13 <= cy <= DEV_H() * 0.87


def text_visible(needle: str, wins=None) -> bool:
    """文本完全相等且中心在滚动视口内（dump 会把滚出视口的节点按内容坐标报出来）。"""
    wins = wins if wins is not None else dump_windows()
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        if (a.get('text') or '').strip() != needle:
            continue
        b = L.bbox(n)
        if b and in_viewport(b):
            return True
    return False


def toggle_for_text(label: str) -> bool:
    """点 label 同一行的 Toggle 并核对 checked 真的翻转（点标签无效；行可能被底栏挡住）。"""
    wins = dump_windows()
    lab = None
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        if (a.get('text') or '').strip() != label:
            continue
        b = L.bbox(n)
        if b and (b[1] + b[3]) // 2 <= DEV_H():
            lab = b
            break
    if lab is None:
        say('[toggle] label not found', label)
        return False
    ly = (lab[1] + lab[3]) // 2
    before = None
    best = None
    for n in L.walk_all(wins):
        a = n.get('attributes', {})
        if str(a.get('type')) != 'Toggle':
            continue
        b = L.bbox(n)
        if not b:
            continue
        cy = (b[1] + b[3]) // 2
        if abs(cy - ly) <= 40 and b[0] > lab[0]:
            if best is None or abs(cy - ly) < abs((best[1] + best[3]) // 2 - ly):
                best = b
                before = a.get('checked')
    if best is None:
        say('[toggle] no toggle near', label)
        return False
    x, y = L.center(best)
    L.tap(x, y)
    time.sleep(1.0)
    wins2 = dump_windows()
    for n in L.walk_all(wins2):
        a = n.get('attributes', {})
        if str(a.get('type')) != 'Toggle':
            continue
        b = L.bbox(n)
        if not b:
            continue
        cy = (b[1] + b[3]) // 2
        if abs(cy - ly) <= 60 and b[0] > lab[0]:
            if a.get('checked') != before:
                say('[toggle]', label, '->', (x, y), before, '=>', a.get('checked'))
                return True
    say('[toggle] tap did not flip', label, (x, y))
    return False


def scroll_to_text(needle: str, tries: int = 8) -> bool:
    for _ in range(tries):
        wins = dump_windows()
        if text_visible(needle, wins):
            return True
        L.swipe(DEV_X(), int(DEV_H() * 0.70), DEV_X(), int(DEV_H() * 0.28), 700)
        time.sleep(0.9)
    return text_visible(needle)


def select_paper_image() -> None:
    """范围=当前纸、格式=图片（手机预览高，格式行在首屏之下，需先滚到可见）。"""
    if not text_visible('当前纸'):
        scroll_to_text('当前纸')
    tap_exact('当前纸')
    time.sleep(1.0)
    scroll_to_text('图片')
    tap_exact('图片')
    time.sleep(0.8)


def export_sequence() -> None:
    """导出页预览 + 当前纸图片导出（分享临时文件拉回；墨色开/关各一次）。"""
    global NUM
    prepare_colored_doc()
    open_export_page()
    shot('%d_ink_perline_%s_export_preview_doc' % (NUM, DEV))
    NUM += 1
    # 范围 → 当前纸
    if tap_exact('当前纸'):
        time.sleep(1.2)
    shot('%d_ink_perline_%s_export_preview_paper' % (NUM, DEV))
    NUM += 1
    # 格式 → 图片
    select_paper_image()
    # 墨色开：分享 → 拉回 PNG
    clear_hilog()
    tap_exact('分享')
    time.sleep(5.0)
    shot('%d_ink_perline_%s_export_share_panel_ink_on' % (NUM, DEV))
    NUM += 1
    pull_newest_export('ink_on')
    out, _ = L.sh('hilog -x | grep "export out" | tail -n 3', timeout=60)
    say('[export on]', out.replace('\n', ' | '))
    # 关分享面板/离页，重进导出页；滚到自定义区，点「墨色」关
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.4)
    open_export_page()
    select_paper_image()
    scroll_to_text('墨色')
    ink_off_ok = False
    for _ in range(6):
        if toggle_for_text('墨色'):
            ink_off_ok = True
            break
        L.swipe(DEV_X(), int(DEV_H() * 0.70), DEV_X(), int(DEV_H() * 0.28), 700)
        time.sleep(0.9)
    if not ink_off_ok:
        say('[export] ink toggle not flipped')
    shot('%d_ink_perline_%s_export_ink_off' % (NUM, DEV))
    NUM += 1
    # 墨色关：再分享一次
    wins = dump_windows()
    clear_hilog()
    tap_exact('分享', wins)
    time.sleep(5.0)
    shot('%d_ink_perline_%s_export_share_panel_ink_off' % (NUM, DEV))
    NUM += 1
    pull_newest_export('ink_off')
    out2, _ = L.sh('hilog -x | grep "export out" | tail -n 3', timeout=60)
    say('[export off]', out2.replace('\n', ' | '))
    L.sh('uitest uiInput keyEvent Back', timeout=30)
    time.sleep(1.0)
    save_log('export')


def main() -> None:
    global DEV, NUM
    cmd = sys.argv[1]
    DEV = sys.argv[2] if len(sys.argv) > 2 else 'tablet'
    if len(sys.argv) > 3:
        NUM = int(sys.argv[3])
    L.dev(L.TABLET if DEV == 'tablet' else L.PHONE)
    say('[device]', L.T)
    if cmd == 'before':
        fresh_start()
        typing_sequence('before', False)
    elif cmd == 'after':
        fresh_start()
        typing_sequence('after', True)
    elif cmd == 'gatebefore':
        gate_sequence('gatebefore')
    elif cmd == 'gateafter':
        gate_sequence('gateafter')
    elif cmd == 'export':
        export_sequence()
    else:
        raise SystemExit('unknown cmd: ' + cmd)


if __name__ == '__main__':
    main()
