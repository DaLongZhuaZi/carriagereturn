# 顶盖去 V 叉批 · 进度账本（删 V 叉 + 保留凹槽内原色带段）

> **2026-11-30 用户口径演进**：
> ① 初版「固定红细线（346.7sx×4vp、上缘 0.48H 对齐铭牌）」**作废**；
> ② 纠正：撤红线、恢复凹槽内原色带段、固定不动（已实现，见「纠正」节）；
> ③ **终版（用户确认预览）**：撤新加红线、色带回凹槽固定不变，**再把色带整段上抬，使可见红线中心
> 对齐面板顶沿银边中心**（实测平板银边 957、红线 972，差 15px≈6.3vp；目标 ±2vp，力争 1px）；
> V 叉不恢复，叉 PNG/钳制/forkLift 的删除保留。详见「终版」节。

- 任务：顶盖去 V 叉批——删 V 型叉、删叉资产、删叉钳制与 forkLift 记录；
  红细线固定不动（不绑动画/手势），其 y 对齐中央铭牌银色上边线 y（双机量测，容差 ±2vp）
- 基底：main `43f33ae`（顶盖优化批阶段 4 收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-remove-fork`（分支 `topcover/remove-fork`）
- 设计输入：`docs/evidence/audit/topcover-design-draft.md` §3.1a／§3.2／§3.4；
  `docs/evidence/audit/topcover-opt-REPORT.md` §3.1／§3.2／§5
- 约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；
  **门图基线本批不重拍**（留后续阶段 4 一次性重拍）；
  上一批阶段 2（V 叉联动）已因用户令取消，**本批不做任何叉联动**。

## 环境核对（开工）

- `pwd` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-remove-fork`
- `git rev-parse --show-toplevel` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-remove-fork`
  （D 盘项目文件夹内嵌套 worktree，符合工作目录铁律）
- 分支 `topcover/remove-fork`，HEAD = `43f33ae`（与任务书基底一致），工作树干净（仅分析用 `.tmp-tc/`，提交前删）
- 设备：平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 均在线（`hdc list targets` 双目标）
- hdc：`G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe`
- hvigor：`G:\DevEco Studio 26\DevEco Studio\tools\hvigor\bin\hvigorw.bat`；ohpm 同目录可用；
  本树无 `oh_modules`，构建前 `ohpm install --all`；`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`

---

## 阶段 1：读码定方案（已完成）

### 1.1 现状读码（行号为基底 43f33ae）

| # | 事实 | 出处 |
|---|---|---|
| 1 | V 叉组件 = `RibbonVibrator26`（同时画「色带段 + V 叉」）：色带段 8vp（上黑 4 + 下红 4，宽 `346.7·sx`），经 `EllipseShape` 按凹槽拱形裁剪；V 叉是整槽画布 PNG，`translateX = forkX − 0.5W` | `TopCover26.ets:202-277` |
| 2 | `RibbonVibrator26` 挂载点：`TopCover26.build()` 第 2 层，传 `forkXVp` | `TopCover26.ets:171-175` |
| 3 | 叉资产：`ui-parts/topcover-fork-v1.png`（2448×813，48,920 B）、`topcover-fork-v1-wide.png`（3200×692，49,259 B） | `entry/src/main/resources/rawfile/ui-parts/` |
| 4 | 叉钳制：`topCoverForkXVp()` = `(W−paperW)/2 + marginL + cursorXVp26() + carriageOffsetVp`，钳 `0.225W+half … 0.775W−half`，`half=tan25°·(0.80·0.42H)+0.0095W`；`TOPCOVER_FORK_TAN25` 常量；`forkXVp` @Prop | `Index.ets:130-131,1679-1699,5020`；`TopCover26.ets:139,151-153,174` |
| 5 | forkLift 记录：`TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`、`export function forkLiftVpForRibbon(index)`；Index 在拨片 hilog 里调用它 | `TopCover26.ets:54-67`；`Index.ets:93,1717-1718` |
| 6 | 凹槽几何（面板 PNG 烘焙）：中心 50%W、半宽 27.5%W（x 22.5%–77.5%）、顶 5%H、ry 42%H；代码仍保留 `GROOVE_*` 常量供色带裁剪/叉定位 | `tools/make-topcover-assets.py:267-274`；`TopCover26.ets:37-41` |
| 7 | 铭牌 PNG：整槽画布，银色板 `x=0.36W, y=0.48H, w=0.28W, h=0.37H`；上边线（银色 chrome 边）理论 y=0.48H | `tools/make-topcover-assets.py:472-499`；`TopCover26.ets:89-93` |
| 8 | 层序（Stack 后画压先画）：面板 → 色带/V 叉 → 拨片 → 铭牌 → 计数器；拨片区 x 8–13%W、y 15–50%H；铭牌 x 36–64%W、y 48–85%H | `TopCover26.ets:165-195` |
| 9 | 门图四区与顶盖互不重叠（顶盖在 frame 区上半），本批改顶盖 → 门图中间态预期失败，按任务书凭截图放行 | `AGENTS.md` 门图口径；`topcover-opt-REPORT.md` §3 阶段 3 |
| 10 | 单测基线 179/170/9；`tools/tests/` 无任何 fork/TopCover 相关断言（grep 0 命中） | `docs/evidence/audit/topcover-opt-tests.txt`；`tools/tests/` |
| 11 | 资产生成脚本 `render_fork()` + `JOBS[fork-*]` + `STAGE3` + `--check` 采样均含叉；删资产后须同步删生成入口，否则重跑会复生 | `tools/make-topcover-assets.py:6,18,27,311-385,558-560,573,626-628` |

### 1.2 四处删除点（本批施工口径）

| # | 删除点 | 具体落点 |
|---|---|---|
| ① | V 叉组件及其挂载 | 删 `TopCover26.ets` 的 `RibbonVibrator26` 整个 struct（L202–277）与 `TopCover26.build()` 内挂载（L171–175）；`forkXVp` @Prop／日志字段同步删 |
| ② | 叉 PNG 资产 | 删 `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1.png`、`topcover-fork-v1-wide.png`；同步删 `tools/make-topcover-assets.py` 的 `render_fork()`、`fork-*` 任务、`STAGE3` 两项、`--check` 叉采样与文件头说明 |
| ③ | 叉钳制 | 删 `Index.ets` `TOPCOVER_FORK_TAN25`（L130–131）、`topCoverForkXVp()`（L1679–1699）、`stageBasket()` 的 `forkXVp` 传参（L5020） |
| ④ | forkLift 记录 | 删 `TopCover26.ets` `TOPCOVER_LIFT_BASE_VP`／`TOPCOVER_LIFT_RED_BONUS_VP`／`forkLiftVpForRibbon()`（L54–67）；`Index.ets` import 与拨片 hilog 调用同步删 |

- 另删：删叉后不再使用的 `FORK_RISE_FRAC`／`FORK_ARM_HALF_FRAC`／`FORK_OUTLINE_FRAC`／`GROOVE_*` 常量；
  `RIBBON_TOP_OFF`（裁剪偏移）删；`RIBBON_HALF_H` 改为红细线高 `RED_LINE_H=4`。

### 1.3 红细线：现行渲染位置与目标 y（**已被 2026-11-30 用户纠正作废，见「纠正」节**）

**现行位置（实测，改前基线截图 4298 平板 / 4300 手机）**

| 项 | 平板（1600×2560） | 手机（1224×2776） | 理论值（槽位局部） |
|---|---|---|---|
| 槽位原点／高（px） | y=936／346 | y=1132／406.7 | — |
| 红细线行（红像素 r>110 且 r−g>45、r−b>45，行内 >100px） | y **968–976**（4vp） | y **1173–1185**（4vp） | 0.05H+2+4 = 13.3vp／13.9vp |
| 铭牌银色上边线（铭牌 x 37–63%W 内首段 ≥8 行连亮、低饱和） | y **1103**（416 列中位，p10=p90=1103） | y **1328**（319 列中位） | 0.48H = 69.94vp／57.84vp |
| 期望红线上沿（0.48H） | 936+0.48×346 = **1102.1** | 1132+0.48×406.7 = **1327.2** | 实测与理论差 1px |

**目标**：红细线改为固定静态层，**上沿 y = 铭牌银色上边线 y = `PLATE_Y_FRAC × heightVp`（0.48H）**，
容差 ±2vp；线高 4vp、宽 `346.7·sx`、水平居中；只画红色段（当前色带的下 4vp），不带上半黑段。
放在铭牌之前渲染（铭牌银边压在线上方），因此线在铭牌宽度内被银板遮挡，两侧与铭牌上边线同高相接。

**量测方案（阶段 2 验收脚本）**

1. 红细线 y：同色掩码，限定槽位 x 5–95%W、y 槽位内，取行计数 >100 的首/末行 → 上沿 vs `0.48H`，容差 ±2vp；
2. 铭牌上边线 y：铭牌 x 37–63%W 内逐列向下找首个「连续 ≥8 行亮度 >165 且通道极差 <30」的起点，取中位；
3. 凹槽两缘：面板顶沿处 chrome 拱弧左右端点 x，期望 22.5%W／77.5%W，容差 ±4px；
4. 计数器：4 位数字格点亮数（0000）＋框区位置；拨片：滑块中心 y=滑槽 1/6（黑档）＋三色点；
   滚花轮：轮位槽宽 6%W、轮区暗钢均值；
5. 全部以双机截图（编号 4318 起）为准，像素只作辅助；最终观感由用户目视。

### 1.4 删叉后凹槽区留白处理

- 凹槽（黑色半椭圆碗 + chrome 拱弧 + 内阴影）由面板 PNG 烘焙，代码不再往槽内画任何东西；
  删叉后槽内为**纯面板底**，无叉残影、无残留色带段、无裁剪容器留下的断线/错位。
- 红细线整体移出凹槽，落在铭牌上边线高度（0.48H），不再被拱形裁剪；凹槽区保持干净留白。
- 面板资产**不重生成**（凹槽几何未变，叉本来就不在面板 PNG 里）。

### 1.5 阶段 2 实施清单（预告）

- `TopCover26.ets`：删 `RibbonVibrator26` 与叉相关常量/记录；在 `TopCover26.build()` 第 2 层加固定红细线。
- `Index.ets`：删叉钳制、叉 prop、forkLift import/hilog。
- 资产：删 2 张叉 PNG；`tools/make-topcover-assets.py` 同步删叉生成入口。
- 构建安装双机 → 空纸／10 行纸各拍（4318 起）→ 像素验收 5 组。

---

## 阶段 2：实施 + 双机实拍（已完成）

### 2.1 代码实施

| 文件 | 改动 |
|---|---|
| `TopCover26.ets` | 删 `RibbonVibrator26`（含色带段 + V 叉整组件）与挂载；删 `forkXVp` prop／`FORK_*`／`GROOVE_*`／`RIBBON_TOP_OFF`／`TOPCOVER_LIFT_*`／`forkLiftVpForRibbon`；新增固定红细线：宽 `346.7·sx`、高 `4vp`、水平居中、上沿 `y = PLATE_Y_FRAC × heightVp`（0.48H），红渐变取旧色带下 4vp，`HitTestMode.None`、无动画无手势；层序仍在铭牌之前 |
| `Index.ets` | 删 import `forkLiftVpForRibbon`、`TOPCOVER_FORK_TAN25`、`topCoverForkXVp()`、`stageBasket` 的 `forkXVp` 传参；拨片 hilog 去掉 lift 字段 |
| `entry/.../ui-parts/topcover-fork-v1.png`、`-wide.png` | 删除（−48,920 B／−49,259 B） |
| `tools/make-topcover-assets.py` | 删 `render_fork()`、`fork-*` 任务、`STAGE3` 两项、`--check` 叉采样、文件头叉说明；资产清单 20→18 |

- 构建：`hvigorw ... assembleHap` **BUILD SUCCESSFUL**，0 ERROR；HAP **139,333,986 B**
  （优化批 139,454,396 → −120,410 B；其中叉 PNG 98,179 B，其余为编译/资源差异）。
- 顶盖资产：18 张合计 **1,161,007 B**（优化批 20 张 1,259,186 − 叉 98,179，逐字节对得上）。
- 双机安装成功、冷启（`bm clean`）进入打字机页；hilog `cover geom W=673.7 H=145.7 wide=1 panel=…1920s-v1-wide` /
  `W=362.7 H=120.5 wide=0`，**已无 forkX 字段**。

### 2.2 红细线落位（as-built；**已作废**）

- 上沿 y = 0.48H（与铭牌银色上边线同源）；线高 4vp；宽 `346.7·sx`（手机 346.7vp／平板 644.0vp）。
- 只保留旧色带段的**下 4vp 红段**（`#8f1f1c → #d23a33 → #a33327`）；旧色带上 4vp 黑段随 V 叉组件一并退役
  （黑段是色带/叉的机械视觉，本批按「红细线」单线理解；如用户要保留黑上段，属后续观感调整）。
- 渲染在铭牌之前：线在铭牌宽度内被银板遮挡，两侧与铭牌上边线同高相接；拨片滑槽底部也压住线左段
  → 实拍呈 **3 段**（面板左内缘–拨片、拨片–铭牌、铭牌–面板右内缘），非裁剪断线。
- 与铭牌上边线实测：平板红线上沿 1102px vs 铭牌 1103px（Δ−1px＝0.42vp）；手机 1327 vs 1328（Δ−1px＝0.30vp）。
- 凹槽区：面板 PNG 烘焙的黑色半椭圆碗 + chrome 拱弧 + 内阴影保留，槽内不再画任何东西；
  内部（内缩 15%）最大亮度 **25／26**（叉钢件 >150）→ 无叉残影；旧色带位置（0.055–0.12H）红像素 **0**。

### 2.3 双机证据（编号 4318–4325）

| 证据号 | 设备 | 状态 |
|---|---|---|
| 4318 / 4322 | 平板 / 手机 | 空纸（fresh、默认 1920s、Courier Prime、灯开） |
| 4319–4320 / 4323–4324 | 平板 / 手机 | 门图 A/B（间隔 1.5s 静止两帧） |
| 4321 / 4325 | 平板 / 手机 | 10 行纸（10 行小写 h；计数器 0010） |

- 状态文件：`docs/evidence/audit/topcover-removefork-{tablet,phone}-state.json`（空纸/10 行两态槽位与轮位边界）。
- 双机日志：`topcover-removefork-{tablet,phone}-logs.txt`。
- 取证工具：`tools/_topcover_removefork_shots.py`（fresh→空纸→门图 A/B→10 行，自动点掉成就弹窗）。
  **踩坑**：首版驱动漏调 `D.dev(DEV)`，phone 轮次实际拍了平板；已修正并删除错标 4322–4325 重拍。

### 2.4 像素验收（每机 25 项：12 项 × 空纸/10 行 + 1 项跨态；**本组红线项已作废，见「纠正」节**）

- 工具：`tools/_topcover_removefork_px.py`；结果 `topcover-removefork-pixels-{tablet,phone}.txt`。
- **每机 25 PASS / 0 FAIL**：

| 项 | 平板（空纸/10 行） | 手机（空纸/10 行） |
|---|---|---|
| 铭牌上边线 vs 0.48H | 1103.0 vs 1102.1（Δ0.9px） | 1328.0 vs 1327.4（Δ0.6px） |
| 红细线上沿 vs 铭牌边线 | Δ−1px（0.42vp） | Δ−1px（0.30vp） |
| 红细线分段 | 3 段 (34–137)(198–579)(1020–1565) | 3 段 (26–105)(150–443)(780–1196) |
| 旧色带位置红像素 | 0 | 0 |
| 凹槽拱弧两缘（fy0.10 vs 椭圆） | 365.5/1233.5 vs 363.1/1236.9 | 279.0/944.0 vs 277.8/946.2 |
| 凹槽内部最大亮度 | 25.0 | 26.0 |
| 计数器 4 位 | 亮像素 369/298/304/302 | 438/341/346/351 |
| 拨片滑块中心 y | 1004.0 vs 1008.1（Δ1.73vp） | 1212.5 vs 1216.8（Δ1.27vp） |
| 拨片蓝/红指示点 | 红 709／蓝 171 px | 红 562／蓝 123 px |
| 滚花轮槽宽 / 暗钢均值 | 96 vs 96.0px；59.9 | 73 vs 73.4px；61.7 |
| 顶盖区（不含计数器）空纸 vs 10 行 | max 通道差 **0** | max 通道差 **0** |

- 门图 A/B：平板/手机四区 **0.00%／0 超阈像素**（`gate_removefork_AB_{tablet,phone}.json`）。

### 2.5 如实缺口（阶段 2；红线相关两条已作废）

- ~~红细线外观为单红段（旧黑上段未保留）、3 段遮挡（拨片/铭牌）~~ → **已作废，见「纠正」节**。
- ~~红细线宽 346.7·sx 在两端与面板 chrome 内缘相接~~ → **已作废，见「纠正」节**。
- 门图基线本批未重拍，vs 现行 3578/3579 的 frame 三区失败属顶盖合法重构（阶段 3 凭截图放行）。

---

## 纠正：撤红线、恢复原色带段（2026-11-30，用户令）

### C.1 改动

- `TopCover26.ets`：撤掉阶段 2 的固定红细线（346.7sx×4vp、上缘 0.48H）；
  恢复**原色带段**：宽 `346.7·sx`、高 `8vp`（上黑 4 + 下红 4）、顶偏移 `2vp`、水平居中、
  `EllipseShape` 按凹槽拱形裁剪（容器 `grooveLeft/grooveTop/grooveW×clipH`），固定不动、无动画无手势。
- **V 叉不恢复**：`RibbonVibrator26`、叉 PNG、叉钳制、forkLift 的删除全部保留。
- `tools/make-topcover-assets.py` 头注释同步改为「固定色带段，代码按拱形裁剪」。
- 重建：**BUILD SUCCESSFUL**；HAP **139,339,628 B**；双机重装成功。

### C.2 重验（编号 4318–4325 沿用、覆盖旧图）

- 双机重拍：空纸 / 门图 A/B / 10 行纸（平板 4318–4321、手机 4322–4325）。
- 像素验收新口径（每机 **23 项**＝11 项 × 空纸/10 行 + 1 项跨态）：**23 PASS / 0 FAIL**
  （`topcover-removefork-pixels-{tablet,phone}.txt`）：
  - 色带红段上沿：平板 968 vs 967.5（Δ0.5px）、手机 1173 vs 1172.6（Δ0.4px）；
  - 红段下沿：平板 976 vs 977.0（Δ−1.0px）、手机 1185 vs 1186.1（Δ−1.1px）；
  - 拱形裁剪 **1 段**：平板 (365,1234) vs 弦 (362.3,1237.7)；手机 (279,942) vs 弦 (277.9,946.1)（±5px）；
  - 铭牌上边线高度带（0.46–0.52H）红像素 **0**（错位红线已撤）；
  - 色带以下槽内最大亮度 **25.7／25.0**（无叉残影）；
  - 计数器 4 位、拨片滑块/指示点、滚花轮槽宽/暗钢均值全部 PASS；
  - 顶盖区（不含计数器）空纸 vs 10 行 max 通道差 **0**（色带固定不随内容动）。
- 门图 A/B 四区 **0.00%**；vs 基线见阶段 3；单测 **179/170/9（0 新增失败）**。

### C.3 提交与推送状态

- **纠正提交**：`488eed2`（撤红线、恢复原色带段 + 双机重拍 4318–4325 + 像素 23/0 + 门图/单测重跑 + REPORT 修订）。
  其上一笔 `494988f` 为红线版阶段 4（已推送）。
- **推送状态**：纠正消息到达**之前**，阶段 1–4 的提交已 push（远端 HEAD `494988f`，2026-11-30）；
  收到纠正后未再推送。其后用户确认终版预览，**终版按指令推送**（不合 main），见 §4.3。

---

## 终版：红线抬到面板顶沿银边（2026-11-30 用户确认预览）

### F.1 改动

- `TopCover26.ets`：保留色带段（346.7·sx、8vp＝上黑4+下红4、居中、`EllipseShape` 拱形裁剪、固定无动画）；
  **整段上抬**：`ribbonTopOff() = 2 × 0.00302 × widthVp − 8vp`（平板约 −3.93vp、手机约 −5.81vp）。
- **双层裁剪**：外层矩形 `clip(true)` 到容器（面板顶沿）+ 内层 `EllipseShape` 拱形；
  防止色带从槽位上方漏出（首版单层 clipShape 会漏，已修）。
- 黑上段被面板顶沿裁掉；可见红段中心 = (topOff+8)/2 = `0.00302·W`。
- V 叉不恢复：叉 PNG、叉钳制、forkLift 记录保持删除。
- 重建 **BUILD SUCCESSFUL**；HAP **139,338,795 B**；双机重装成功。

### F.2 红线对齐实测（核心单项）

| 设备 | 面板顶沿银边中心 | 可见红线中心 | 差 |
|---|---|---|---|
| 平板 | 957.58px（槽位顶 +1.804vp） | **958.0px** | **+0.42px（+0.175vp）** |
| 手机 | 1155.53px（槽位顶 +0.941vp） | **1155.0px** | **−0.53px（−0.156vp）** |

- 双机均 **≤1px**，满足 ±2vp / 力争 1px；面板顶沿以上红像素 **0**（不漏出）。
- 拱形端点：平板 360/1239 vs 弦 360.2/1239.8；手机 275/947 vs 275.4/948.6（±5px）。
- 实现常数：几何银边中心 ≈0.00263·W；按可见红段末行抗锯齿下移约 0.5px 校准为 **0.00302**。

### F.3 重验（编号 4326–4333）

- 双机重拍：空纸 / 门图 A/B / 10 行（平板 4326–4329、手机 4330–4333）。
- 像素验收：**每机 23 PASS / 0 FAIL**（11 项 × 空纸/10 行 + 1 项跨态，含红线对齐单项；旧 25 项作废）。
- 门图 A/B 四区 **0.00%**；vs 基线：平板 keyboard 0.00% PASS、frame 7.52/23.71/5.94%；
  手机 keyboard 0.15%（轮底 1807px）、frame 11.81/36.44/11.96%；差异定位**未解释 0**。
- 单测 **179/170/9（0 新增失败）**。

### F.4 提交与推送

- 终版提交：见 §4.2。
- 按终版指令推送 `topcover/remove-fork`（不合 main），回执见 §4.3。

---

## 阶段 3：门图中间态凭截图放行 + 全套单测（已完成；已按终版重验）

### 3.1 门图

- A/B 静止（间隔 1.5s）：平板/手机四区 **0.00%／0 超阈像素**（4327 vs 4328、4331 vs 4332）。
- vs 现行 1920s 基线（3578/3579，**本批不重拍**）：
  - 平板：keyboard **0.00% PASS**；frame_left/mid/right **7.52%/23.71%/5.94% FAIL**；
  - 手机：keyboard 0.15%（1807px，bbox x258–311／y1721–1759＝滚花轮底段，键盘本体未动）；
    frame_left/mid/right 11.81%/36.44%/11.96% FAIL。
- 差异范围定位（>30 像素按带归类）：
  - 平板 176,376 ＝ 状态栏 2,631 + 顶盖带±20px 165,697 + 滚花轮带±20px 8,048；**未解释 0**；
  - 手机 157,919 ＝ 状态栏 4,793 + 顶盖带 143,783 + 滚花轮带 9,343；**未解释 0**。
  → 全部差异落在状态栏时钟、顶盖带（本批删叉/红线抬升 + 基线与现行顶盖的代差）、
    滚花轮带（基线早于顶盖重构的合法代差）。
- 结论：按任务书「门图中间态凭截图放行」，本批不重拍基线；8 张基线留后续阶段 4。
- 证据：`docs/evidence/audit/topcover-removefork-gate.txt`、`gate_removefork_AB_{tablet,phone}.json`、
  `gate_removefork_vs3578_tablet.json`、`gate_removefork_vs3579_phone.json`。

### 3.2 全套单测（当前值核对）

- `node --experimental-strip-types --test tools/tests/*.mjs` → **179 tests / 170 pass / 9 fail**
  （node v26.13.1），与优化批基线**逐字一致**。
- 9 个失败项（去时间戳后与 `topcover-opt-tests.txt` diff **IDENTICAL_FAILURE_NAMES**）：
  CustomizePage 入口行、SettingsPage 每日目标行、anchorId 全仓唯一、字号范围、生效字号、
  arch-single-drive-p20、frame-clock-p17、gpu-crash-fix、knob-static → **0 新增失败**。
- 证据：`docs/evidence/audit/topcover-removefork-tests.txt`。

---

## 阶段 4：自验与报告（终版，已推送）

### 4.1 自检

- **数字内部一致**：REPORT §3–§4 的红线对齐／拱形弦／凹槽残影／计数器／拨片／滚花轮／门图百分比／
  单测 179/170/9／HAP 139,338,795 B／资产 1,161,007 B，与
  `topcover-removefork-pixels-{tablet,phone}.txt`、`topcover-removefork-gate.txt`、
  `topcover-removefork-tests.txt` 逐项回读一致；像素 PASS＝23+23＝46、FAIL＝0。
- **红线对齐单项**：平板 Δ+0.42px（+0.175vp）、手机 Δ−0.53px（−0.156vp），双机 ≤1px。
- **资产减法对账**：1,259,186 − 48,920 − 49,259 = 1,161,007（18 张）。
- **范围完整**：`git diff --name-status main...HEAD` 代码仅 `TopCover26.ets`、`Index.ets`
  + `tools/make-topcover-assets.py` + 2 张叉 PNG 删除；其余为工具/文档/截图。
  无键盘、音效、灯链、Stage26、AGENTS、main 改动；`ngf_framework/BuildProfile.ets` 已还原；
  无 `.bak` 文件。
- **截图门**：8 张（4326–4333）全部入分支；空纸与 10 行各拍；A/B 四区 0.00%。
- **报告**：`docs/evidence/audit/topcover-removefork-REPORT.md`（终版：红线对齐 + 删叉前后对比 + 如实缺口）。

### 4.2 提交链

- `d4aee7c` 阶段 1：读码定方案
- `38a8c32` 阶段 2：删叉实施 + 固定红细线（**该红线设计已作废**）+ 双机实拍 + 像素 25/0（作废）
- `99fbe45` 阶段 3：门图中间态放行 + 单测
- `494988f` 阶段 4：自检 + REPORT 草稿（**已推送**，远端旧 HEAD）
- `488eed2` 纠正：撤红线、恢复原色带段 + 重验（23/0）+ 门图/单测重跑 + REPORT 修订
- `99fa06b` 纠正回执
- `dfb39b9` 终版：红线抬到面板顶沿银边 + 双机实拍 4326–4333 + 像素 23/0 + 门图/单测重跑 + REPORT 终稿

### 4.3 推送

- 推送成功：`494988f..dfb39b9`（fast-forward，分支 `topcover/remove-fork`，**不合 main**）；
  `git rev-parse origin/topcover/remove-fork` 与 `gh api` 均 = `dfb39b9`，与本地一致。
- 回执提交（本文件所在提交）只把上述提交号写进账本/REPORT；其远端 HEAD 见最终回执。
