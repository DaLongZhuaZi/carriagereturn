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

## 阶段 1：读码定方案（进行中）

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
