"""S1 双机 30 分钟 soak（Q-4 内存 / P-6），2026-11-28。

用法：python tools/_s1_soak.py <tablet|phone> [--dry]
- 冷启 → 静置 5 分钟 warmup → 每 5 分钟采样（mem + hitchs）后插一轮活动
  （打字 100 字 / 换纸 1 次 / 页面往返 20 次 / 换机 1 次）→ 30 分钟止
- 结束做 3 次冷启动首帧量测（⑤-1 口径）
原始输出写 docs/evidence/audit/s1-soak-raw-<device>.txt，
结构化采样写 docs/evidence/audit/s1-soak-<device>.jsonl。
"""
import datetime
import json
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _audit05 as A  # noqa: E402
import _w2_scroll as W  # noqa: E402

A.HDC = r'G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
BUNDLE = A.BUNDLE
EVID = os.path.join(A.ROOT, 'docs', 'evidence', 'audit')
SHOTS = os.path.join(A.ROOT, 'docs', 'shots')

START_XY = {'tablet': (800, 1610), 'phone': (612, 1857)}
THEME_XY = {'tablet': (800, 2428), 'phone': (612, 2587)}
MACHINES = ['1920s', '1930s', '1950s', '1960s', '2020s']
WARMUP_S = 300
SAMPLE_EVERY_S = 300
SOAK_S = 1800
TYPE_COUNT = 100
ROUNDTRIPS = 20

DEV_NAME = None
LOG_PATH = None
JSONL_PATH = None
YEAR = None
TZOFF = None
PID = None


def log(msg):
    global LOG_PATH
    line = '[%s] %s' % (time.strftime('%H:%M:%S'), msg)
    print(line, flush=True)
    with open(LOG_PATH, 'a', encoding='utf-8') as f:
        f.write(line + '\n')


def raw(label, text):
    global LOG_PATH
    with open(LOG_PATH, 'a', encoding='utf-8') as f:
        f.write('\n----- %s @ %s -----\n%s\n' % (label, time.strftime('%Y-%m-%d %H:%M:%S'), text))


def emit(obj):
    with open(JSONL_PATH, 'a', encoding='utf-8') as f:
        f.write(json.dumps(obj, ensure_ascii=False) + '\n')


def get_pid():
    out, _ = A.sh('pidof ' + BUNDLE)
    out = out.strip()
    return out.splitlines()[0].strip() if out else ''


def parse_mem(text):
    d = {}
    m = re.search(r'^\s*Total\s+(\d+)', text, re.M)
    d['pss_kb'] = int(m.group(1)) if m else None
    m = re.search(r'^\s*ark ts heap\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)', text, re.M)
    if m:
        d['arkts_pss_kb'] = int(m.group(1))
        d['arkts_alloc_kb'] = int(m.group(10))
    m = re.search(r'^\s*native heap\s+(\d+)', text, re.M)
    d['native_kb'] = int(m.group(1)) if m else None
    m = re.search(r'^\s*Graph\s+(\d+)', text, re.M)
    d['graph_kb'] = int(m.group(1)) if m else None
    return d


def parse_hitchs(text):
    idx = text.find('window [%s0]' % BUNDLE)
    if idx < 0:
        idx = text.find('window [')
    seg = text[idx:] if idx >= 0 else text
    d = {}
    for label, key in (('66', 'hitch_66'), ('33', 'hitch_33'), ('16.67', 'hitch_16')):
        m = re.search(r'more than %s ms\s+(\d+)' % re.escape(label), seg)
        d[key] = int(m.group(1)) if m else None
    return d


def sample(tag):
    global PID
    pid = get_pid()
    if not pid:
        log('!! SAMPLE %s: process missing (crash?)' % tag)
        emit({'tag': tag, 't': time.time(), 'pid': '', 'missing': True})
        return None
    mem, err = A.sh('hidumper --mem ' + pid, timeout=90)
    hitch, herr = A.sh("hidumper -s RenderService -a 'hitchs %s0'" % BUNDLE, timeout=60)
    raw('mem %s pid=%s' % (tag, pid), mem)
    raw('hitchs %s' % tag, hitch)
    d = {'tag': tag, 't': time.time(), 'wall': time.strftime('%Y-%m-%d %H:%M:%S'),
         'pid': pid, 'pid_same': (pid == PID)}
    d.update(parse_mem(mem))
    d.update(parse_hitchs(hitch))
    log('SAMPLE %s pid=%s pss=%sKB arkts=%sKB(alloc=%s) native=%sKB graph=%sKB hitchs=%s/%s/%s'
        % (tag, pid, d.get('pss_kb'), d.get('arkts_pss_kb'), d.get('arkts_alloc_kb'),
           d.get('native_kb'), d.get('graph_kb'), d.get('hitch_16'), d.get('hitch_33'), d.get('hitch_66')))
    emit(d)
    return d


def texts(tag):
    wins = A.dump_all(tag)
    out = []
    for n in A.walk_all(wins):
        a = n.get('attributes', {})
        out.append((a.get('id') or '', a.get('text') or '', a.get('type') or '',
                    a.get('backgroundColor') or '', A.bbox(n)))
    return out


def find_text(rows, label, clickable=False):
    for i, t, ty, bg, b in rows:
        if t == label and b:
            return b
    return None


def tap_text(label, wait=1.2, tag='x'):
    rows = texts(tag)
    b = find_text(rows, label)
    if not b:
        log('[tap_text] NOT FOUND %r' % label)
        return False
    A.tap((b[0] + b[2]) // 2, (b[1] + b[3]) // 2, wait=wait)
    return True


def foreground_check(tag):
    ok = A.app_running_text(tag)
    if not ok:
        # 打字机页没有关键词，改看 p25/p26 id
        rows = texts(tag)
        ids = [r[0] for r in rows]
        ok = any(i.startswith('p25_key_grid') for i in ids)
        log('[foreground] typewriter ids=%s -> %s' % (ok, ok))
    return ok


def page_state(tag):
    rows = texts(tag)
    labels = [t for i, t, ty, bg, b in rows if t]
    ids = [i for i, t, ty, bg, b in rows]
    if '继续写作' in labels or '开始打字' in labels:
        return 'home'
    if any(i.startswith('p25_key_grid') for i in ids):
        return 'typewriter'
    if '字体管理' in labels and '机器' in labels:
        return 'customize'
    return 'other'


def ensure_home(depth=0):
    st = page_state('s1_state_%s_%d' % (DEV_NAME, int(time.time() * 1000) % 100000))
    log('[state] %s' % st)
    if st == 'home':
        return True
    if depth >= 2:
        log('!! ensure_home failed, state=%s' % st)
        return False
    A.key('Back', wait=1.3)
    return ensure_home(depth + 1)


def ensure_typewriter():
    st = page_state('s1_state_%s_%d' % (DEV_NAME, int(time.time() * 1000) % 100000))
    log('[state] %s' % st)
    if st == 'typewriter':
        return True
    if st == 'home':
        A.sh('uitest uiInput click %d %d' % START_XY[DEV_NAME])
        time.sleep(1.6)
        st = page_state('s1_state_%s_%d' % (DEV_NAME, int(time.time() * 1000) % 100000))
        log('[state] after start -> %s' % st)
        return st == 'typewriter'
    if st == 'customize':
        A.key('Back', wait=1.3)
        return ensure_typewriter()
    log('!! ensure_typewriter failed, state=%s' % st)
    return False


def do_typing(n=TYPE_COUNT):
    keys = W.key_centers('s1_keys_%s' % DEV_NAME)
    xy = keys.get('X') or keys.get('E')
    if xy is None:
        log('!! typing: key centers not found (%d keys)' % len(keys))
        return False
    t0 = time.time()
    for _ in range(n):
        A.sh('uitest uiInput click %d %d' % (xy[0], xy[1]))
        time.sleep(0.22)
    log('[activity] typed %d chars via %s in %.1fs' % (n, xy, time.time() - t0))
    return True


def do_paper_change():
    c = W.fn_center('↻', 's1_fn_%s' % DEV_NAME)
    if c is None:
        log('!! paper: fn center not found')
        return False
    A.tap(c[0], c[1], wait=2.5)
    log('[activity] paper change at %s' % (c,))
    return True


def do_roundtrips(n=ROUNDTRIPS):
    xy = START_XY[DEV_NAME]
    t0 = time.time()
    done = 0
    for i in range(n):
        st = page_state('s1_rt_%s_%d' % (DEV_NAME, i))
        if st == 'typewriter':
            A.key('Back', wait=1.0)
        elif st != 'home':
            ensure_home()
        A.sh('uitest uiInput click %d %d' % xy)
        time.sleep(1.1)
        done += 1
    log('[activity] %d page roundtrips in %.1fs' % (done, time.time() - t0))
    return True


def do_machine_change(round_no):
    if not ensure_home():
        return False
    caps = []
    for attempt in range(2):
        A.tap(THEME_XY[DEV_NAME][0], THEME_XY[DEV_NAME][1], wait=2.6)  # 主题
        rows = texts('s1_cust_%s_%d_%d' % (DEV_NAME, round_no, attempt))
        caps = [(t, bg, b) for i, t, ty, bg, b in rows if t in MACHINES and b]
        if caps:
            break
        log('[activity] machine: customize not open (attempt %d)' % (attempt + 1))
    if not caps:
        log('!! machine: no capsules found')
        ensure_typewriter()
        return False
    current = None
    counts = {}
    for t, bg, b in caps:
        counts[bg] = counts.get(bg, 0) + 1
    # 选中的胶囊背景色只出现一次；其余同色
    for t, bg, b in caps:
        if counts.get(bg, 0) == 1:
            current = t
    if current is None:
        current = caps[0][0]
    idx = MACHINES.index(current) if current in MACHINES else 0
    target = MACHINES[(idx + 1) % len(MACHINES)]
    hit = [c for c in caps if c[0] == target][0]
    b = hit[2]
    A.tap((b[0] + b[2]) // 2, (b[1] + b[3]) // 2, wait=2.5)
    log('[activity] machine %s -> %s (caps=%s)' % (current, target, [(c[0], c[1]) for c in caps]))
    A.key('Back', wait=1.3)          # customize -> home
    return ensure_typewriter()


def activity(round_no):
    t0 = time.time()
    log('===== ACTIVITY %d start =====' % round_no)
    ok = True
    if not ensure_typewriter():
        log('!! activity start: not on typewriter')
    ok &= do_typing()
    ok &= do_paper_change()
    ok &= do_roundtrips()
    ok &= do_machine_change(round_no)
    log('===== ACTIVITY %d done ok=%s in %.1fs =====' % (round_no, ok, time.time() - t0))
    foreground_check('s1_after_act_%s_%d' % (DEV_NAME, round_no))
    return ok


def device_epoch_from_log(logtime):
    dt = datetime.datetime.strptime('%s-%s' % (YEAR, logtime), '%Y-%m-%d %H:%M:%S.%f')
    tz = datetime.timezone(datetime.timedelta(seconds=TZOFF))
    return int(dt.replace(tzinfo=tz).timestamp() * 1000)


def cold_start_once(tag):
    A.sh('aa force-stop ' + BUNDLE, timeout=60)
    # 手机实测：force-stop 后需等 3s 让窗口记录清干净，否则 sceneboard 走
    # 「already existed」分支，不打 NotifyCompleteFirstFrameDrawing（2026-11-28）。
    time.sleep(3.0)
    pid_left = get_pid()
    if pid_left:
        log('!! cold %s: pid survived force-stop: %s' % (tag, pid_left))
    A.sh('hilog -r', timeout=30)
    time.sleep(0.5)
    out, _ = A.sh("date +%%s%%3N; aa start -a EntryAbility -b %s; date +%%s%%3N" % BUNDLE, timeout=60)
    nums = [int(x) for x in re.findall(r'\d{13}', out)]
    if len(nums) < 2:
        log('!! cold %s: cannot parse times: %r' % (tag, out))
        return None
    t0, t1 = nums[0], nums[1]
    lg = ''
    m = None
    for attempt in range(3):
        time.sleep(6 if attempt == 0 else 2)
        lg, _ = A.sh("hilog -x | grep 'NotifyCompleteFirstFrameDrawing' | grep 'carriagereturn' | tail -n 1", timeout=90)
        m = re.search(r'(\d\d-\d\d \d\d:\d\d:\d\d\.\d+)', lg)
        if m:
            break
    if not m:
        log('!! cold %s: first-frame log not found: %r' % (tag, lg[-400:]))
        return None
    ff = device_epoch_from_log(m.group(1))
    delta = ff - t0
    log('COLD %s t0=%d aaRet=%d firstFrame=%d delta=%dms' % (tag, t0, t1, ff, delta))
    raw('cold %s' % tag, lg)
    emit({'tag': 'cold_' + tag, 't': time.time(), 't0': t0, 'aa_return': t1,
          'first_frame': ff, 'delta_ms': delta})
    return delta


def main():
    global DEV_NAME, LOG_PATH, JSONL_PATH, YEAR, TZOFF, PID
    dev = sys.argv[1] if len(sys.argv) > 1 else 'tablet'
    dry = '--dry' in sys.argv
    DEV_NAME = dev
    A.device(A.TABLET if dev == 'tablet' else A.PHONE)
    LOG_PATH = os.path.join(EVID, 's1-soak-raw-%s.txt' % dev)
    JSONL_PATH = os.path.join(EVID, 's1-soak-%s.jsonl' % dev)
    for p in (LOG_PATH, JSONL_PATH):
        if os.path.exists(p) and not dry:
            os.remove(p)
    A.awake()
    ymd = A.sh("date '+%Y %z'")[0].split()
    YEAR, TZOFF = ymd[0], int(ymd[1][:3]) * 3600 + int(ymd[1][3:]) * 60
    log('===== S1 soak %s start; year=%s tz=%s dry=%s =====' % (dev, YEAR, ymd[1], dry))

    t_start = time.time()
    cold = cold_start_once('boot')
    PID = get_pid()
    log('boot pid=%s cold=%sms' % (PID, cold))
    foreground_check('s1_boot_fg_%s' % dev)

    if dry:
        log('DRY: activity round')
        activity(1)
        log('DRY done, pid=%s' % get_pid())
        return
    A.shot('4053_s1_%s_start' % dev if dev == 'tablet' else '4054_s1_%s_start' % dev)

    log('warmup %ds' % WARMUP_S)
    while time.time() - t_start < WARMUP_S:
        time.sleep(min(10, WARMUP_S - (time.time() - t_start)))
    sample('warmup_end')

    for k in range(1, 6):
        target = t_start + WARMUP_S + k * SAMPLE_EVERY_S
        while time.time() < target:
            time.sleep(min(5, target - time.time()))
        sample('t%02d' % (k * 5))
        activity(k)
    target = t_start + SOAK_S
    while time.time() < target:
        time.sleep(min(5, target - time.time()))
    sample('t30')
    log('soak end elapsed=%.1fs pid=%s' % (time.time() - t_start, get_pid()))

    A.shot('4055_s1_%s_end' % dev if dev == 'tablet' else '4056_s1_%s_end' % dev)
    colds = []
    for i in range(3):
        d = cold_start_once('end%d' % (i + 1))
        colds.append(d)
    log('COLD results %s' % colds)
    raw('final pid check', get_pid())
    # 崩溃/ANR 取证
    flt, _ = A.sh("hilog -x | grep -iE 'AppFreeze|ANR|jscrash|SIGSEGV|Fault' | tail -n 40", timeout=90)
    raw('fault scan', flt)
    log('===== S1 soak %s done =====' % dev)


if __name__ == '__main__':
    main()
