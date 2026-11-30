# 顶盖优化批 · 进度账本（凹槽 55% + 拨片/计数器/滚花轮三件接线）

- 任务：顶盖优化批——凹槽加宽到 55% + 拨片计数器滚花轮三件接线
- 基底：main `1859813`（顶盖重构阶段 4 收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-opt`（分支 `topcover/opt-groove55-wire`）
- 设计输入：`docs/evidence/audit/topcover-design-draft.md` §3.1a/§3.2/§3.3/§3.4/§6 阶段 3、
  `topcover-assets-REPORT.md` §5、`topcover-stage1-REPORT.md`
- 约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；门图基线本批不重拍。
- 前身账本（阶段 1–4）见 git 历史 `topcover-progress.md`（main 1859813）。

## 环境核对（开工）

- `pwd` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-opt`
- `git rev-parse --show-toplevel` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-opt`
  （D 盘项目文件夹内嵌套 worktree，符合工作目录铁律）
- 分支 `topcover/opt-groove55-wire`，HEAD = `1859813`（与任务书基底一致），工作树干净
- 设备：平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 均在线

---

## 阶段 1：读码定方案（已完成）

### 1.1 读码结论（逐项）

| # | 事实 | 出处 |
|---|---|---|
| 1 | 凹槽几何由 `render_panel()` 的 `gcx = W*0.50`、`grx = 0.215*W` 决定（左 28.5%、右 71.5%、宽 43%） | `tools/make-topcover-assets.py:268-270` |
| 2 | 代码侧凹槽常量 `GROOVE_CX_FRAC=0.50`、`GROOVE_RX_FRAC=0.215`；色带裁剪容器左缘 = `(0.50-0.215)W`、宽 = `0.43W`，`EllipseShape` 拱形裁剪 | `TopCover26.ets:39-43,175-193,229-232` |
| 3 | 叉 x 钳制 `lo=0.285W+half`、`hi=0.715W-half`，`half=tan25°·(0.80·0.42H)+0.0095W`；`strikeX` 同 Carriage26 | `Index.ets:1685-1697` |
| 4 | 拨片/计数器当前是静态 `@Prop activeIndex/value`，根节点 `HitTestMode.None`，无手势 | `TopCover26.ets:101-160,250-400` |
| 5 | 接线源：`applyRibbon(kind,userAction)` 已写 `inkColor`/`docModel`/落盘；`ribbon` 为 `@State RibbonKind` | `Index.ets:297,2523-2534` |
| 6 | 计数源：`@State rows: PaperRow[]`（每次重算 `5676` 附近 `this.rows = next`）与 `docLineTexts()`（`2917`）；`DocSummary.charCount` 非实时，按任务书用内存 rows 去空白 | `Index.ets:281,2917,4576` |
| 7 | 音量：`setVolume()` 已存在、`volume0to100` 已落盘；Index 私有 `setVolume(v0to100)`（`4693-4698`）负责写 pref + 调 AudioService；`playChainClick()`/`vibrate()` 已有 | `AudioService.ets:306-308,372-399`；`Index.ets:4693` |
| 8 | 滚花轮资产：整功能行画布（手机 2448×452、平板 3200×318），轮在左端 0.75%W、宽 4.5%W；肋纹周期 `h/k` 整除轮高 | `make-topcover-assets.py:503-538`；资产 REPORT §1/§5 |

### 1.2 凹槽新几何（本批施工口径）

- 资产：`render_panel()` 改为 `gcx = 0.50W`、`grx = 0.275W` → 凹槽 x 22.5%、宽 55%、中心 50%（右缘 77.5%）。
- 代码：`GROOVE_RX_FRAC` 0.215 → 0.275；色带裁剪容器左缘 `0.225W`、宽 `0.55W`（拱形裁剪同源放大）。
- 叉钳制：`lo = 0.225W + half`、`hi = 0.775W − half`，`half = tan25°·0.336H + 0.0095W`（公式不变）。
  - 手机（W=362.7, H=120.5，half=22.33）：lo 103.93vp、hi 258.77vp（旧 125.70／237.02）。
  - 平板（W=673.7, H=145.7，half=29.23）：lo 180.81vp、hi 492.89vp（旧 221.23／452.46）。
- 面板 PNG：只重生成 10 张（5 机型 × 双画幅）；其余 10 张（叉/拨片/计数器/铭牌/滚花轮）不动（md5 前后核对）。

### 1.3 三处接线点与动画方案

| 件 | 状态源 | 交互 | 落点 | 动画 |
|---|---|---|---|---|
| 拨片 RibbonDial26 | Index `@State ribbon` | 点按循环 BLACK→BLUE→RED→BLACK；上下拖拽松手吸附最近档（档序自上而下 BLACK/BLUE/RED） | `onSelect(index)` → Index `applyRibbon(kind,true)` + `playChainClick()` + `vibrate()` | 滑块 `animateTo 150ms EaseOut`；拖拽中直接跟随手指 |
| 计数器 Odometer26 | Index 内存 `rows`（字符/词）与 `docLineTexts()`（行） | 点按循环 字符→词→行；`charCount` 变化即滚 | `onModeTap()` → Index 切 `counterMode` | 每位 11 格（0–9 + 重复 0）；`translateY=-pos·digitH`，80ms EaseOut 可打断；9→0 先滚到第 11 格再无动画复位；`9999→0000` 取模翻卷；字号 0.75×窗高 |
| 滚花轮 KnurlWheel26 | Index `@State volume0to100` | 上下拖动肋纹跟滚；每跨一肋音量 ±5（上拨 +5）；松手吸附最近档 | `onStep(delta)` → Index 写 `volume0to100` 偏好 + `setVolume` + `playChainClick()` + `vibrate()` | 整行画布按肋纹周期取模 `translateY`（两份堆叠无缝平铺），松手 120ms EaseOut 吸附 |

- 红档 lift：`TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`（红档 4.0），本批只记录并入 hilog，
  待后续叉联动批接线（本批叉无 translateY）。
- 层序调整为：面板 → 色带/V 叉 → 拨片 → 铭牌 → 计数器（计数器框压在凹槽右缘之上）。
- 命中：顶盖根 `HitTestMode.Transparent`；拨片/计数器各自可点可拖；面板/叉/铭牌保持 None。

### 1.4 已知交叠（如实记录）

- 凹槽右缘 77.5%W 与计数器左缘 76%W 在顶部角落交叠约 1.5%W（任务书估约 1%）；计数器框按层序盖在上面，
  实拍目视确认无碍后如实写进 REPORT。
- 滚花轮 PNG 的上下端部阴影会随平铺在接缝处出现一条很淡的暗带；先按资产报告的「可平铺」口径实现，
  实拍若明显则记为观感缺口（不改资产）。

### 1.5 阶段 1 产物

- 本进度文件 + 草案 §3.1a 凹槽几何、§3.2 钳制区间、§3.3 交叉引用、文末 D10 修订记录。
- 提交（不构建）。

---

## 阶段 2：实施 + 双机实拍（已完成）

### 2.1 面板资产重生成（10 张，其余 10 张不动）

- `tools/make-topcover-assets.py`：`render_panel()` 的 `grx` 0.215W → **0.275W**（`gcx` 保持 0.50W），
  凹槽 x 22.5%–77.5%、宽 55%；文件头注释同步；`--check` 新增 `groove-wide-left/right` 采样点
  （x0.25/0.75、y0.10，旧 43% 时这里是盖面，现在必须是凹槽内底）。
- 兼容修正：本机 NumPy 2.2.6 移除了 `ndarray.ptp()`，脚本内一处 `small.ptp()` 改为 `np.ptp(small)`
  （数值等价，不改生成结果；阶段 1 资产批当时应在 NumPy 1.x 下运行）。
- 重生成 10 张面板（5 机型 × 双画幅），体积：
  1920s 89,615/91,946；1930s 99,819/104,664；1950s 109,632/108,515；
  1960s 100,121/100,851；2020s 108,109/108,058；合计 **1,021,330 B**。
- 全量 `--check`（20 张）：**0 MISSING，TOTAL 1,259,186 B**；
  各面板 `groove-wide-left/right=(14,14,15)`（凹槽内底），`groove-interior=(22,22,25)`，
  盖面/螺丝/镀铬边采样与旧值一致。证据 `docs/evidence/audit/topcover-opt-assets-check.txt`。
- 差异定位（新 vs 旧，>8）：只落在 x 0.2247–0.7750、y 0–0.4686（凹槽区）；
  2020s 手机版凹槽外 0 px；1920s 宽版凹槽外 19 px（拱形描边端点，max 234）→ 其余像素逐点相同。
- 其余 10 张（叉/拨片/计数器/铭牌/滚花轮）未改，git 状态只显示 10 张面板被修改。

### 2.2 代码实施

- `TopCover26.ets`：
  - `GROOVE_RX_FRAC` 0.215 → **0.275**，色带拱形裁剪随凹槽放大；
  - 根层 `HitTestMode.None` → `Transparent`，层序改为 面板 → 色带/V 叉 → 拨片 → 铭牌 → 计数器
    （计数器框压在凹槽右缘之上）；
  - `RibbonDial26`：点按循环 0→1→2→0；上下拖拽跟手、松手吸附最近档；滑块 150ms EaseOut；
  - `Odometer26`：每位 11 格（0–9 + 重复 0），80ms EaseOut 可打断；9→0 先滚到第 11 格再 85ms 无动画复位；
    值按 10000 取模（9999→0000 翻卷）；字号 0.75×窗高；点按切模式；
  - `KnurlWheel26`：两份整行画布堆叠、按肋纹周期取模 `translateY` 跟滚；每跨一肋回调 ±1；
    松手 120ms 吸附最近纹位；肋纹周期 `(H-8)/round((H-8)/8) × heightVp/H`
    （手机 1.1753vp、平板 1.6750vp，与资产生成同源）。
  - 红档挑起记录：`TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`、
    `forkLiftVpForRibbon(index)`（红档 4.0），本批只入 hilog，待叉联动批接 translateY。
- `Index.ets`：
  - `topCoverForkXVp()` 钳制 0.285/0.715 → **0.225/0.775**；
  - 新增 `@State topCoverCounterMode`、`topCoverRibbonIndex()`、`onTopCoverRibbon()`；
  - 计数口径（内存 rows）：字符＝去空白；词＝空白/标点切分 + 中文每字 1 词；行＝`docLineTexts().length`；
  - `onKnurlStep(delta)`：`volume0to100 ± 5`（钳 0–100）→ 既有 `setVolume()` 写偏好 + `playChainClick()` + `vibrate()`；
  - `stageBasket` 传 ribbonIndex/counterValue/两个回调；`stageFuncRow` 传 `onStep`。
- 构建：`ohpm install --all` 后 hvigor assembleHap **BUILD SUCCESSFUL**；
  HAP **139,454,396 B**（阶段 1 139,531,450 → −77,054 B，来自面板体积下降）。
  双机 `install -r` 成功。

### 2.3 双机实拍与像素验收

- 截图 4270–4297（每机 14 张：空纸拨片三档、空纸计数 0003/0009/0010、空纸轮前后、
  10 行纸拨片三档含黑/蓝/红墨色、10 行纸计数、10 行纸轮前后）+ 4298–4301 门图 A/B。
- 干扰处置（实测）：成就弹窗（累计保存 10 次／换色带）会压暗全屏并吞点击；
  取证工具每步先 dump 检查「知道了」并点掉，之后 4270–4297 输入零重试。
- 像素验收（`tools/_topcover_opt_px.py`，每机 14 项，**28 PASS / 0 FAIL**）：
  - 凹槽两缘：红带被拱形裁剪后的左右端 vs 22.5%/77.5% 弦长——平板 362/1237 vs 362.0/1238.0，
    手机 278/944 vs 277.7/946.3（容差 ±4px）；
  - 叉心：枢轴毂质心——平板 (428.7,1067.8) vs (429.4,1069.6)，手机 (401.8,1286.8) vs (403.1,1289.1)
    （容差 ±2vp）；
  - 墨色三色：纸面区蓝像素只在蓝档 1041/1868、红像素只在红档 1468/2623，黑档两色均 0；
  - 计数滚动：4/4 位常亮；0003→0009 个位墨量 +41/+53；0009→0010 十位墨量 −59/−59（0→1 进位）；
  - 轮位：dump 槽宽 96/73 vs 6%W=96.0/73.4；轮区均值 (57.8,60.0,61.8)/(59.5,61.9,63.8)（暗钢）；
    左导轨亮列 337/258 vs 期望 338.0/259.2（±6px）。
- 滚花轮音量：每档 `knurl step d=1 vol=70→75→…→100`（上拨 +5，钳到 100），
  下拨 −5；双机日志见 `topcover-opt-{tablet,phone}-logs.txt`。

### 2.4 如实缺口（阶段 2）

- 滚花轮「拨动前后」两张静态图逐像素相同（松手吸附回零位，属机械档位设计）；
  滚动与音量变化由 hilog 每档记录证明；另抓了一张拖动中的中间态（轮区肋纹连续、未见明显接缝），
  未入编号证据（screenCap 单帧 400–500ms，无法稳定复现）。
- 9999→0000 翻卷为代码路径（按 10000 取模 + 每位 11 格回绕），真机只验到个位 9→0 与十位进位；
  未用 9999 字文档上台实测。
- 5 机型面板中实拍仅覆盖 1920s（bm clean 默认机），其余机型靠同一 `machineSlug()` 选图 + 资产逐张验收。


---

## 阶段 3：门图中间态凭截图放行 + 全套单测（已完成）

### 3.1 门图中间态（4298–4301）

- A/B 静止（间隔 1.5s，空纸、Courier Prime、灯开）：双机四区 **0.00% / max 0**
  （全图仅 19/94 个 >30 像素，位于链子微摆区，四区外、属设计）。
- vs 现行 1920s 基线（3578 平板 / 3579 手机，**本批不重拍**）：
  - 平板：keyboard **0.00% PASS**；frame_left/mid/right 8.55%/23.71%/5.94% FAIL；
  - 手机：keyboard 0.15% FAIL（1807 px，bbox x248–321 / y1721–1764＝滚花轮底段，键盘本体未动）；
    frame_left/mid/right 13.21%/37.82%/12.27% FAIL。
- 差异范围定位：全图 >30 像素按「状态栏（y<6%H）／顶盖带±20px／滚花轮带±20px」归类后，
  平板 1379+170563+9246=179,990、未解释 **0**；手机 4335+151510+10170=165,188、未解释 **0**。
  → 所有差异都在本批合法改动（顶盖换新＋滚花轮）或状态栏时钟内，无其它区域漂移。
- 结论：按任务书「门图中间态凭截图放行」，本批不重拍基线；8 张基线留待后续一次性重拍。
- 证据：`docs/evidence/audit/topcover-opt-gate.txt`、`gate_AB_{tablet,phone}.json`、
  `gate_vs3578_tablet.json`、`gate_vs3579_phone.json`。

### 3.2 全套单测

- `node --experimental-strip-types --test tools/tests/*.mjs` → **179 tests / 170 pass / 9 fail**。
- 9 个失败项与阶段 1 `topcover-stage1-tests.txt` **逐条同名**：
  CustomizePage 入口行、SettingsPage 每日目标行、anchorId 全园唯一、字号范围/生效字号 2 项、
  arch-single-drive-p20、frame-clock-p17、gpu-crash-fix、knob-static → **0 新增失败**。
- 证据：`docs/evidence/audit/topcover-opt-tests.txt`。


---

## 阶段 4：自验与报告（已完成，待推送回执）

### 4.1 自检

- **数字内部一致**：REPORT §3–§4 的 HAP 体积、面板/资产总量、钳制区间、凹槽两缘、叉心、
  墨色像素、计数墨量、轮位、门图百分比、单测 179/170/9，与 `topcover-opt-assets-check.txt`、
  `topcover-opt-pixels-{tablet,phone}.txt`、`topcover-opt-gate.txt`、`topcover-opt-tests.txt`
  逐项回读一致；像素 PASS 计数＝14+14=28、FAIL=0。
- **范围完整**：`git diff --name-status main...HEAD` 代码仅 `TopCover26.ets`、`Index.ets`
  两个 `.ets` + 10 张 `topcover-panel-*.png`；其余为工具/文档/截图。
  无键盘、音效、灯链、Stage26、AGENTS、main 改动；`ngf_framework/BuildProfile.ets` 已还原；
  无 `.bak` 文件；提交前工作树干净。
- **截图门**：32 张（4270–4301）全部入分支；像素 txt 各 14 PASS/0 FAIL。
- **报告**：`docs/evidence/audit/topcover-opt-REPORT.md`（四项前后对比 + 如实缺口）。

### 4.2 提交链

- `690f3a0` 阶段 1：读码定方案
- `1317c2a` 阶段 2：资产重生成 + 三件接线 + 双机证据 + 像素验收
- `92c00f9` 阶段 3：门图中间态放行 + 单测
- 本提交：阶段 4：自检 + REPORT + 进度收口

### 4.3 推送

- `git push origin topcover/opt-groove55-wire`；`gh api` 核对远端 HEAD 与本地一致（回执见推送提交）。
- 回执（2026-11-30）：`gh api repos/DaLongZhuaZi/carriagereturn/commits/topcover/opt-groove55-wire`
  远端 HEAD = `2599efc1dec6cac4d0f7870c236e29295d3e9081`，与本地一致。
