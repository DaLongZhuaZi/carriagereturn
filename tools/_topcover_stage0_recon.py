"""strikeX 对账：读像素 txt 里的连通域，按 Carriage26 渲染公式逐字比对。

公式（渲染，机内局部 → 屏）：x = paperLeft + marginL + cursorXVp + carriageOffsetVp
  paperLeft = (machineW − paperW)/2；marginL 与传给 Carriage26 的同源值（letter 纸 = 48）
用法：python -I tools/_topcover_stage0_recon.py <pixel.txt> <paperLeft> <O> <marginL> <prefix.csv> <caret_px>
"""
import sys

txt, paper_left, O, marginL, prefix_csv, caret_px, density = sys.argv[1:8]
paper_left = float(paper_left)
O = float(O)
marginL = float(marginL)
density = float(density)
prefix = [float(x) for x in prefix_csv.split(',')]
caret_px = float(caret_px)

comps = None
with open(txt, encoding='utf-8') as f:
    raw = f.readlines()
for line in raw:
    if line.startswith('# components vp(left,right,w):'):
        body = line.split(':', 1)[1].strip()
        comps = eval(body)
if comps is None:
    raise SystemExit('no components line')

glyphs = comps[:-1]
caret = comps[-1]
# prefix 列表长度 = 字数 + 1：前 n 个是每字之前的插入点，最后一个是末字之后的插入点
if len(prefix) != len(glyphs) + 1:
    raise SystemExit('prefix length %d != glyphs+1 %d' % (len(prefix), len(glyphs) + 1))
# 清掉旧的 recon 段，避免重复追加
cut = len(raw)
for i, line in enumerate(raw):
    if line.startswith('# strikeX reconciliation'):
        cut = i
        break
with open(txt, 'w', encoding='utf-8') as f:
    f.writelines(raw[:cut])
lines = []
lines.append('# strikeX reconciliation (Carriage26 render formula)')
lines.append('# paperLeft=%.2f O=%.2f marginL=%.2f' % (paper_left, O, marginL))
lines.append('# k  prefix_vp  expected_vp  measured_vp  diff_vp  diff_px')
mx = 0.0
for k, g in enumerate(glyphs):
    exp = paper_left + O + marginL + prefix[k]
    meas = g[0]
    diff = meas - exp
    mx = max(mx, abs(diff))
    lines.append('# %d  %.2f  %.2f  %.2f  %+.2f  %+.2f' % (k, prefix[k], exp, meas, diff, diff * density))
# 末端光标（插入点）与最后一个字之后的 cursorX 对比
exp_end = paper_left + O + marginL + prefix[len(glyphs)]
caret_meas = caret_px
d_end = caret_meas - exp_end
mx = max(mx, abs(d_end))
lines.append('# caret(expected end) expected=%.2f measured=%.2f diff=%+.2f' % (exp_end, caret_meas, d_end))
lines.append('# max |diff| over glyphs+caret = %.2f vp (tolerance 2.0)' % mx)
lines.append('# VERDICT: %s' % ('PASS' if mx <= 2.0 else 'FAIL'))
with open(txt, 'a', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')
print('\n'.join(lines))
