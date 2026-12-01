#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""主题设置即时预览批 · 双机实拍与门图（2026-12-01）。

用法：
  python tools/_theme_preview_shots.py tablet   # 4502–4519 段
  python tools/_theme_preview_shots.py phone    # 4520–4529 段
  python tools/_theme_preview_shots.py gate     # 4530–4533 段（bm clean 后空纸门图）

截图入 docs/shots/，文字日志入 docs/evidence/audit/customize-theme-preview-shots.log。
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _theme_preview_dev as L

ROOT = L.ROOT
LOG = os.path.join(ROOT, 'docs', 'evidence', 'audit', 'customize-theme-preview-shots.log')
OUT = []


def say(s=''):
    print(s)
    OUT.append(s)


def flush():
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, 'w', encoding='utf-8') as f:
        f.write('\n'.join(OUT) + '\n')


def top_text(needle, exact=False):
    hits = L.by_text(needle)
    if exact:
        hits = [(t, b) for t, b in hits if t == needle]
    hits.sort(key=lambda tb: tb[1][1])
    return hits[0] if hits else None


def _tap_text_retry(needle, exact):
    for attempt in range(3):
        hits = L.by_text(needle)
        if exact:
            hits = [(t, b) for t, b in hits if t == needle]
        hits.sort(key=lambda tb: tb[1][1])
        if hits:
            x, y = L.center(hits[0][1])
            L.tap(x, y)
            time.sleep(0.9)
            say('  tap %-18s -> (%d,%d)%s' % (needle, x, y, '' if attempt == 0 else ' retry%d' % attempt))
            return True
        time.sleep(0.7)
    say('  [MISS] ' + needle)
    return False


def tap_exact(needle):
    return _tap_text_retry(needle, True)


def tap_contains(needle):
    return _tap_text_retry(needle, False)


def close_theme():
    for _ in range(3):
        L.sh('uitest uiInput keyEvent Back', timeout=30)
        time.sleep(1.4)
        if not L.by_id('customize__tabs'):
            say('  close theme (back)')
            return True
    say('  [MISS] close theme')
    return False


TAB_VERIFY = {
    '机器': '1920s 直立式',
    '纸张': '纸张自定义',
    '色带': '选择黑',
    '字体': '整句预览',
    '标准件': '键盘帽形',
}


def dismiss_popups():
    """换色带/换纸/换字体会弹成就卡（AppDialog，带遮罩）——点「知道了」关掉，避免挡住后续点按。"""
    for _ in range(3):
        hits = [(t, b) for t, b in L.by_text('知道了') if t == '知道了']
        if not hits:
            return False
        x, y = L.center(hits[0][1])
        L.tap(x, y)
        time.sleep(0.9)
        say('  dismiss achievement')
    return True


def shot_step(name, label):
    dismiss_popups()
    L.shot(name)
    say(label)


def open_tab(label):
    verify = TAB_VERIFY.get(label, '')
    for attempt in range(3):
        x, y = L.tab_xy(label)
        L.tap(x, y)
        time.sleep(1.0)
        if verify and L.by_text(verify):
            say('  tab %-6s -> (%d,%d)%s' % (label, x, y, '' if attempt == 0 else ' retry%d' % attempt))
            return True
        dismiss_popups()
    say('  [MISS] tab ' + label)
    return False


def drag_slider_to_max():
    wins = L.dump_all()
    bounds = []
    for n in L.walk_all(wins):
        if n.get('attributes', {}).get('type') == 'Slider':
            b = L.bbox(n)
            if b:
                bounds.append(b)
    if not bounds:
        say('  [MISS] slider')
        return False
    b = bounds[0]
    y = (b[1] + b[3]) // 2
    L.swipe(b[0] + int((b[2] - b[0]) * 0.57), y, b[2] - 2, y, 400)
    time.sleep(1.0)
    say('  slider drag -> max (%d,%d)' % (b[2] - 2, y))
    return True


def stage_tablet():
    L.dev(L.TABLET)
    L.fresh_start()
    L.open_theme()
    shot_step('4502_theme_preview_tablet_machine_default', '4502 tablet machine default')

    tap_exact('1930s')
    shot_step('4503_theme_preview_tablet_machine_1930s', '4503 tablet machine tapped 1930s')

    open_tab('标准件')
    shot_step('4504_theme_preview_tablet_parts_1930s', '4504 tablet parts (1930s thumbnails)')

    tap_exact('round')
    shot_step('4505_theme_preview_tablet_part_round', '4505 tablet part key-grid=round selected')

    open_tab('字体')
    shot_step('4506_theme_preview_tablet_font_default', '4506 tablet font default (1930s CourierPrime 20)')

    tap_exact('SpecialElite')
    shot_step('4507_theme_preview_tablet_font_specialelite', '4507 tablet font SpecialElite (sample changed)')

    drag_slider_to_max()
    shot_step('4508_theme_preview_tablet_font_size26', '4508 tablet font size 26 (sample enlarged)')

    open_tab('纸张')
    shot_step('4509_theme_preview_tablet_paper_default', '4509 tablet paper default')

    tap_exact('稿纸')
    shot_step('4510_theme_preview_tablet_paper_manuscript', '4510 tablet paper manuscript selected')

    open_tab('色带')
    shot_step('4511_theme_preview_tablet_ribbon_default', '4511 tablet ribbon default')

    tap_exact('蓝')
    shot_step('4512_theme_preview_tablet_ribbon_blue', '4512 tablet ribbon blue selected')

    open_tab('机器')
    tap_exact('1950s')
    shot_step('4513_theme_preview_tablet_machine_1950s', '4513 tablet machine 1950s selected')

    open_tab('标准件')
    shot_step('4514_theme_preview_tablet_parts_1950s', '4514 tablet parts thumbnails follow 1950s')

    open_tab('字体')
    shot_step('4515_theme_preview_tablet_font_1950s', '4515 tablet font follows 1950s (CourierPrime 20)')

    L.go_home()
    time.sleep(0.6)
    close_theme()
    time.sleep(1.2)
    wins = L.dump_all()
    h = L.by_id('home__start_btn', wins)
    if h:
        x, y = L.center(h[0])
        L.tap(x, y)
        time.sleep(3.0)
        L.shot('4516_theme_preview_tablet_typewriter_1950s')
        say('4516 tablet typing page after machine switch')

    say('logs:')
    say(L.logs('customize machine|customize font|fontSize apply|part pick|part variant|Customize', 40))
    flush()


def stage_phone():
    L.dev(L.PHONE)
    L.fresh_start()
    L.open_theme()
    shot_step('4520_theme_preview_phone_machine_default', '4520 phone machine default')

    open_tab('标准件')
    shot_step('4521_theme_preview_phone_parts_1920s', '4521 phone parts (1920s thumbnails)')

    open_tab('字体')
    shot_step('4522_theme_preview_phone_font_default', '4522 phone font default')

    tap_exact('SpecialElite')
    shot_step('4523_theme_preview_phone_font_specialelite', '4523 phone font SpecialElite')

    drag_slider_to_max()
    shot_step('4524_theme_preview_phone_font_size26', '4524 phone font size 26')

    open_tab('纸张')
    shot_step('4525_theme_preview_phone_paper_default', '4525 phone paper default')

    tap_exact('便签')
    shot_step('4526_theme_preview_phone_paper_memo', '4526 phone paper memo selected')

    open_tab('色带')
    tap_exact('红')
    shot_step('4527_theme_preview_phone_ribbon_red', '4527 phone ribbon red selected')

    open_tab('机器')
    tap_exact('1960s')
    shot_step('4528_theme_preview_phone_machine_1960s', '4528 phone machine 1960s selected')

    open_tab('标准件')
    shot_step('4529_theme_preview_phone_parts_1960s', '4529 phone parts thumbnails follow 1960s')

    say('logs:')
    say(L.logs('customize machine|customize font|fontSize apply|part pick|part variant|Customize', 40))
    flush()


def stage_gate():
    for name, dev, n0 in [('tablet', L.TABLET, 4530), ('phone', L.PHONE, 4532)]:
        L.dev(dev)
        L.fresh_start()
        # fresh_start 已停在打字机页（空纸）；确认 parts 与状态
        wins = L.dump_all()
        ok = bool(L.by_id('p26_stage', wins) or L.by_id('p25_key_grid', wins))
        say('%s gate: typing page=%s' % (name, ok))
        time.sleep(1.2)
        a = L.shot('%d_theme_preview_gate_%s_a' % (n0, name))
        time.sleep(1.2)
        b = L.shot('%d_theme_preview_gate_%s_b' % (n0 + 1, name))
        say('%s gate A=%s B=%s' % (name, os.path.basename(a), os.path.basename(b)))
    say('logs:')
    say(L.logs('MainScreen: parts|paperTop|stageW', 20))
    flush()


if __name__ == '__main__':
    which = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
    if which == 'tablet':
        stage_tablet()
    elif which == 'phone':
        stage_phone()
    elif which == 'gate':
        stage_gate()
    else:
        raise SystemExit('unknown stage: ' + which)
