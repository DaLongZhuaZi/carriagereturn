# REPORT：顶盖优化批（凹槽 55% + 拨片/计数器/滚花轮三件接线）

- 日期：2026-11-30
- 分支：`topcover/opt-groove55-wire`；基底 main `1859813`
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-opt`
- 设计依据：`topcover-design-draft.md` §3.1a/§3.2/§3.3/§3.4/§6 阶段 3、文末 D10；
  `topcover-assets-REPORT.md` §5；`topcover-stage1-REPORT.md`
- 约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；
  **门图基线本批不重拍**（留待后续阶段 4 一次性重拍）
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做

---

## 1. 目标与完成定义

1. **凹槽加宽**：中央半圆凹槽 x 22.5%、宽 55%、中心 50%（原 25%／43%），面板资产重生成；
2. **拨片接线**：点按循环 BLACK→BLUE→RED→BLACK，拖拽吸附最近档，切换后 `applyRibbon` 落字墨色跟随；
3. **计数器接线**：读内存实时字数（字符/词/行三模式），80ms 滚动、9→0 回绕、9999→0000 翻卷；
4. **滚花轮接线**：上下拨动肋纹跟滚，每格音量 ±5 写 `volume0to100` + `playChainClick` + 震动，松手吸附。

完成定义达成：面板 10 张重生成（其余 10 张不动）；双机 32 张截图（4270–4301）；
像素验收 28 PASS / 0 FAIL；门图 A/B 四区 0.00%；单测 179/170/9、0 新增失败；构建成功、双机安装运行。

---

## 2. 交付范围

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets` | 改 | 凹槽 0.275W；拨片手势/动画；计数器 11 格滚动/回绕/取模；滚花轮跟滚/吸附；层序调整 |
| `entry/src/main/ets/pages/Index.ets` | 改 | 叉钳制 0.225/0.775W；计数口径（rows 去空白）；拨片/计数器/滚花轮回调；red lift 记录 |
| `entry/src/main/resources/rawfile/ui-parts/topcover-panel-*.png` | 改 ×10 | 仅 5 机型 × 双画幅面板；其余 10 张资产未动 |
| `tools/make-topcover-assets.py` | 改 | `grx` 0.215→0.275W；注释；`--check` 新增凹槽加宽采样点；NumPy 2.x `ptp` 兼容 |
| `tools/_topcover_opt_dev.py` / `_shots.py` / `_px.py` | 新 | 双机取证 / 证据驱动 / 像素验收 |
| `docs/shots/4270–4301_*.png` | 新 ×32 | 每机 14 张交互证据 + 2 张门图 A/B |
| `docs/evidence/audit/topcover-opt-*.txt`、`gate_*.json` | 新 | 资产/日志/像素/门图/单测证据 |
| `docs/evidence/audit/topcover-design-draft.md` | 改 | §3.1a 凹槽、§3.2/§3.3 钳制区间、D10 修订记录 |
| `topcover-progress.md` | 改 | 本批四阶段账本 |

**未改动**：`KeyGrid/KeyboardPanel`、`FunctionCaps26` 键位逻辑、`AudioService`、`PullChain26`/`LampField`、
`Stage26`、`AGENTS.md`、`ngf_framework/`、main。`git diff --name-only main...HEAD` 代码仅 2 个 `.ets`（另加 10 张面板 PNG）。

---

## 3. 四项前后对比

### 3.1 凹槽加宽（43% → 55%）

| 项 | 前（阶段 1） | 后（本批） |
|---|---|---|
| 资产 `render_panel` | `gcx=0.50W, grx=0.215W` | `gcx=0.50W, grx=0.275W` |
| 凹槽范围 | x 28.5%–71.5%，宽 43% | **x 22.5%–77.5%，宽 55%** |
| 代码常量 | `GROOVE_RX_FRAC=0.215` | `0.275` |
| 叉钳制 | `0.285W+half … 0.715W−half` | **`0.225W+half … 0.775W−half`** |
| 手机钳制（vp） | 125.70–237.02 | **103.93–258.77** |
| 平板钳制（vp） | 221.23–452.46 | **180.81–492.89** |
| 面板 PNG | 10 张旧几何 | 10 张重生成（1,021,330 B） |

- 面板重生成差异（新 vs 旧，通道差 >8）只落在 x 0.2247–0.7750、y 0–0.4686（凹槽区）；
  凹槽外 2020s 手机版 0 px，1920s 宽版 19 px（拱形描边端点，max 234）。
- 实拍凹槽两缘（红带被拱形裁剪后的左右端，22.5%/77.5% 弦长理论值）：
  平板 362/1237 vs 362.0/1238.0；手机 278/944 vs 277.7/946.3（±4px 内）。
- 证据：`4270–4272/4284–4286`（拨片三档旁的凹槽）、`topcover-opt-assets-check.txt`、`topcover-opt-pixels-*.txt` §A。

### 3.2 拨片接线

| 项 | 前 | 后 |
|---|---|---|
| 交互 | 静态 `activeIndex=0`，`HitTestMode.None` | 点按循环 + 上下拖拽，松手吸附 |
| 联动 | 无 | `onSelect → Index.applyRibbon(kind,true)`（墨水/文档/落盘/换装页同链） |
| 动画 | 无 | 滑块 150ms EaseOut（拖拽中跟手） |
| 反馈 | 无 | 卡扣声 `playChainClick()` + `vibrate()` |
| 红档 lift | 未记录 | `forkLiftVpForRibbon(2)=4.0vp`（=3.5+0.5），仅入 hilog 待叉联动批 |

- 实拍：滑块停在 1/6、3/6、5/6，指示环依次高亮黑/蓝/红；10 行纸切换到蓝/红后纸面文字整篇变蓝/红
  （现有渲染为整篇 `PaperPanel26.textColor`，非逐行）。
- 证据：`4270–4272`（平板）、`4284–4286`（手机）、`4278–4280`/`4292–4294`（墨色三色）；
  日志 `dial tap 0→1 / 1→2 / 2→0`、`topcover dial -> blue/red lift=3.50/4.00`。

### 3.3 计数器接线

| 项 | 前 | 后 |
|---|---|---|
| 数据 | 固定 `value=0`（0000） | Index 读内存 `rows`：字符＝去空白；词＝空白/标点切分 + 中文每字 1 词；行＝`docLineTexts().length` |
| 交互 | 无 | 点按循环 字符→词→行（不落盘） |
| 滚动 | 无 | 每位 11 格，`translateY=-pos·digitH`，80ms EaseOut 可打断 |
| 回绕/翻卷 | 无 | 9→0 先滚第 11 格再 85ms 无动画复位；数值按 10000 取模（9999→0000） |
| 字号 | 0.75×窗高（已符合） | 保持 |

- 实拍：空纸打字 3/9/10 → `0003/0009/0010`；10 行纸字符数 `0010 →（蓝）0011 →（红）0012`。
- 像素：四位常亮；0003→0009 个位墨量 +41（平板）/+53（手机）；0009→0010 十位墨量 −59/−59（0→1 进位）。
- 证据：`4273–4275`、`4281`、`4287–4289`、`4295`；`topcover-opt-pixels-*.txt` §D。

### 3.4 滚花轮接线

| 项 | 前 | 后 |
|---|---|---|
| 交互 | 静态 PNG，`HitTestMode.None` | 上下 PanGesture，肋纹按周期取模跟滚（两份画布堆叠） |
| 音量 | 无 | 每跨一肋 ±5，钳 0–100，写 `volume0to100` + `AudioService.setVolume()` |
| 反馈 | 无 | 每肋 `playChainClick()` + `vibrate()` |
| 松手 | 无 | 120ms EaseOut 吸附最近纹位 |
| 肋纹周期 | — | 手机 1.1753vp / 平板 1.6750vp（`(H−8)/round((H−8)/8) × heightVp/H`，与资产同源） |

- 实拍/日志：上拨 6 肋 `vol=70→75→80→85→90→95→100`；下拨回落（早期验证 85→80→75→70）。
- 轮位：dump 槽宽 96/73 vs 6%W = 96.0/73.4；轮区均值 (57.8,60.0,61.8)/(59.5,61.9,63.8)（暗钢）；
  左导轨亮列 337/258 vs 期望 338.0/259.2（±6px）。
- 证据：`4276/4277`、`4282/4283`、`4290/4291`、`4296/4297`；`topcover-opt-{tablet,phone}-logs.txt`。

---

## 4. 验收数据汇总

| 项 | 结果 |
|---|---|
| 面板资产 `--check`（20 张） | **0 MISSING，1,259,186 B**；凹槽加宽采样 `groove-wide-left/right=(14,14,15)` |
| 双机像素验收（`_topcover_opt_px.py`） | **28 PASS / 0 FAIL**（每机 14 项：凹槽两缘 2、叉心 1、墨色 3、计数 3、轮位 3、门图 2） |
| 门图 A/B（四区） | 平板/手机 **0.00% / max 0** |
| 门图 vs 基线 | 平板 keyboard 0.00% PASS；frame 三区失败；手机 keyboard 0.15%（滚花轮底 1807px）、frame 三区失败 |
| 门图差异范围 | 状态栏 + 顶盖带±20px + 滚花轮带±20px 之外 **未解释 0**（平板 179,990、手机 165,188） |
| 全套单测 | **179 tests / 170 pass / 9 fail**，失败项与阶段 1 逐条同名 → **0 新增失败** |
| 构建 | hvigor `assembleHap` **BUILD SUCCESSFUL**，0 ERROR |
| HAP 体积 | **139,454,396 B**（阶段 1 139,531,450 → −77,054 B，来自面板 PNG 变小） |
| 资产总量 | 20 张合计 **1,259,186 B**（预算 2MB 内），单张最大 **109,632 B**（1950s 面板手机版，预算 200KB 内） |

---

## 5. 与设计/任务书的差异与交叠（如实）

1. **凹槽右缘与计数器交叠**：任务书估「约 1%」；按资产分数实际为 77.5%W − 76%W = **1.5%W**
   （平板 24px、手机 18px）。处置：层序改为面板 → 色带/叉 → 拨片 → 铭牌 → **计数器最后挂**，
   计数器框压在上面；双机截图（`4270`/`4284` 右上角）目视无碍。
2. **D10 凹槽中心**：任务书写「中心 50%」，资产 `gcx` 保持 0.50W；宽度从 43%→55% 两侧各外扩 6.5%W，
   非单侧加宽。
3. **色带整篇换色**：拨片联动走既有 `applyRibbon → PaperPanel26.textColor`，切档后**整篇**文字换墨色，
   非只影响后续落字（这是现有链路行为，本批未改；DocLine.ribbon 字段仍在但不参与当前渲染）。
4. **滚花轮上下方向**：定义为上拨音量 +5、下拨 −5（任务书未指定方向，按常见旋钮约定）。
5. **计数器递减**（退格）：数值跳变按「直接落位」处理，不做反向机械滚动；递增才走 80ms 滚动。

---

## 6. 如实缺口

1. **门图基线未重拍**（任务约束）：3578/3579 仍是功能行改排批的旧态；本批 frame 区失败为顶盖合法重构，
   已按任务书「中间态凭截图放行」。8 张基线的正式重拍留待后续阶段 4。
2. **9999→0000 翻卷只做代码级验证**：按 10000 取模 + 每位 11 格回绕实现；真机只验到个位 9→0
   与十位进位（0009→0010），未用 9999 字文档上台实测。
3. **滚花轮「拨动前后」静态图逐像素相同**：松手吸附回零位，属机械档位设计；滚动与音量变化由
   hilog 每档记录证明。曾额外抓一帧拖动中画面目视肋纹连续、未见明显接缝，但 screenCap 单帧
   400–500ms 无法稳定复现，未入编号证据。
4. **机型覆盖**：实拍为 1920s（bm clean 默认机）；其余 4 机型靠同一 `machineSlug()` 选图 + 资产逐张验收，
   未逐机上台。
5. **10 行纸内容**为 10 行小写 `h`（键盘帽大写 H、落字小写），非真实文章；行数/计数经截图与像素复核。
6. **JPEG 有损**：像素判据用均值/质心/墨量差，坐标容差 ±2vp、边缘 ±4px、轮位 ±6px。
7. **成就弹窗干扰**：首次「累计保存 10 次」「换色带」会弹成就压暗全屏并吞点击；取证工具每步先点掉
   「知道了」，否则早期截图会被压暗（已重拍，现行 4270–4297 全部干净）。

---

## 7. 复现与证据入口

```bash
# 资产（10 张面板 + 全量检查）
python -I tools/make-topcover-assets.py --jobs panel-1920s-phone ... panel-2020s-wide
python -I tools/make-topcover-assets.py --check

# 双机取证（会 fresh 清数据；每步自动点掉成就弹窗）
python -I tools/_topcover_opt_dev.py setup
python -I tools/_topcover_opt_shots.py tablet 4270
python -I tools/_topcover_opt_shots.py phone 4284

# 像素验收（读 4270–4301）
python -I tools/_topcover_opt_px.py tablet
python -I tools/_topcover_opt_px.py phone

# 门图
python tools/gate-compare.py docs/shots/4298_..._tablet.png docs/shots/4299_..._tablet.png
python tools/gate-compare.py docs/shots/3578_1920s_gate_tablet.png docs/shots/4298_..._tablet.png

# 单测
node --experimental-strip-types --test tools/tests/*.mjs
```

- 截图：`docs/shots/4270–4301_topcover_opt_*.png`
- 像素：`docs/evidence/audit/topcover-opt-pixels-{tablet,phone}.txt`
- 门图：`docs/evidence/audit/topcover-opt-gate.txt` + `gate_{AB_tablet,AB_phone,vs3578_tablet,vs3579_phone}.json`
- 单测：`docs/evidence/audit/topcover-opt-tests.txt`
- 资产：`docs/evidence/audit/topcover-opt-assets-check.txt`
- 双机日志：`docs/evidence/audit/topcover-opt-{tablet,phone}-logs.txt`
- 进度：`topcover-progress.md`

---

## 8. 提交链

| 提交 | 内容 |
|---|---|
| `690f3a0` | 阶段 1：读码定方案（凹槽 55% + 钳制 + 三件接线方案，草案 D10） |
| `1317c2a` | 阶段 2：资产重生成 + 代码实施 + 双机 32 张截图 + 像素验收 28/0 |
| `92c00f9` | 阶段 3：门图中间态放行 + 单测 179/170/9（0 新增失败） |
| （本提交） | 阶段 4：自检 + 本 REPORT + 进度收口 |
