# 顶盖重构 · 阶段 1（顶盖壳 + 静态 5 子模块 + 删静态红条）进度账本

- 任务：顶盖重构阶段 1（顶盖壳加静态 5 子模块加删静态红条）
- 基底：main `9c1abfd`（2026-11-30 功能行改排收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-stage1`（分支 `topcover/stage1-shell`）
- 设计草案：`docs/evidence/audit/topcover-design-draft.md`（§3.1a 尺寸表、§3.4、§6 阶段 1、文末 D1–D9 修订）
- 资产约定：`docs/evidence/audit/topcover-assets-REPORT.md` §5（层叠约定）
- 量测锁定：`docs/evidence/audit/topcover-stage0-measure.txt`（下称「量测文件」）
- 约束：只改顶盖相关代码；不动键盘、音效、灯链；不动 main

## 环境核对（开工）

- `pwd` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-stage1`
- `git rev-parse --show-toplevel` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-stage1`
  （D 盘项目文件夹内嵌套 worktree，符合工作目录铁律）
- 分支 `topcover/stage1-shell`，HEAD = `9c1abfd`（与任务书基底一致）
- 工作树内已有：20 张 `entry/src/main/resources/rawfile/ui-parts/topcover-*.png`、
  `tools/make-topcover-assets.py`、阶段 0/资产两份报告（untracked，本批一并入库）

---

## 阶段 1：读码定方案（已完成）

### 1.1 挂载点与改动位置（逐处确认，行号以 9c1abfd 工作树为准）

| # | 位置 | 现状 | 阶段 2 处置 |
|---|---|---|---|
| 1 | `Index.ets:4902-4919` `stageBasket()` | 挂 `Basket26`（width 240·xk、height basketH、fanWide/fanAspect） | 改挂 `TopCover26`（width=machineWidth26()、height=stageLayout26().basketH、sx/sy、forkXVp）；保留 dump id `p26_basket`（Stage26 槽位名未变，沿用既有取证脚本口径） |
| 2 | `Parts26.ets:350-358` `Lid26.build()` | 8 颗螺丝：y=200/390/470/700 各左右两颗 | 只跳过 y=390 两颗（D5：实测只有这两颗落在新盖板矩形内；y=470 两颗在盖外，照常画） |
| 3 | `Carriage26.ets:331-339` | 纸区底部「间隙 2 + 静态红条 4vp」 | 删红条渐变填充（D6）；**保留 4vp 空色带位**（见 1.5） |
| 4 | `Index.ets:94,95,97,108,109` | 5 处死 import：`TypebarLayer`、`TypebarAssembly1920`、`TypebarLayer1930`、`TypebarLayer1950`、`TypebarLayer1960` | 另起提交删除；已全仓 grep：5 个符号在 Index 内除 import 行外零引用；`MachineBlueprint`（L98）仍在用，保留 |
| 5 | `Parts26.ets:365-638` | `Basket26` 结构体（含私有常量 `TB_KEYS`/`TB_I_Q`/`TB_I_H`/`TB_I_P`/`TB_I_LAST`） | Q7 默认①：整块删除（**注**：Basket26 不是独立文件，而是 Parts26.ets 内的结构体；删整个 Parts26.ets 会连带 Lid26/FunctionCaps26 等，故按结构体整块删） |
| 6 | `Index.ets:1686-1693` `fanAspect26()` | 仅供 Basket26 的 `fanAspect` prop 使用 | 随 Basket26 卸挂一并删除（已 grep：无其他调用点） |
| 7 | `Parts26.ets:12` 文件头层序注释 | `→ Basket26 → 功能行…` | 改为 `→ TopCover26（独立文件）→ 功能行…` |

- `Index.ets:1337 @State shiftLiftVp` 与其赋值逻辑（L3387/L3557-3558/L3601-3603）**不动**：
  Q8 的 Shift 反馈在后续阶段接到 V 叉上抬；本批只是暂时没有消费者（旧扇子已退役）。

### 1.2 资产 → vp 映射（定稿）

资产口径（`tools/make-topcover-assets.py` 与资产 REPORT §1 实测）：
**除滚花轮外，全部 6 类资产都是整槽画布**（手机 2448×813、平板 3200×692，透明区全 0），
槽内子件按分数绘制；滚花轮是**整功能行画布**（手机 2448×452、平板 3200×318）。

- 槽位：`W = widthVp = machineW`，`H = heightVp = basketH`（运行时由 StageLayout 派生）。
- 画幅选择：比槽位宽高比 `W/H` 与两张画布比 `2448/813=3.0111`、`3200/692=4.6243` 的距离，取近者
  （手机 3.0111→手机版；平板 4.6243→宽版）。**不沿用** `lampFieldWide()` 的整画布比（D4）。
- 挂法：整槽画布一律 `Image` 放在 `(0,0)`、`width=W`、`height=H`、`ImageFit.Fill`。
  两张画布比与两类设备槽位比在 3 位小数内一致（3.0111 vs 3.0100、4.6243 vs 4.6243），
  实际即 1:1 铺满、零拉伸；用 Fill 而非 Contain 是为了让「资产分数 = 槽位分数」严格成立
  （Contain 在异常宽高比设备上会留边、分数错位）。
- 子件分数（生成脚本同源，`x/y/w/h` 均为槽位分数）：

| 部件 | 分数（x/y/w/h） | 手机 vp | 平板 vp |
|---|---|---|---|
| 面板 | 0.02 / 0.05 / 0.96 / 0.90 | 7.25 / 6.03 / 348.19 / 108.45 | 13.47 / 7.29 / 646.75 / 131.13 |
| 凹槽（实测资产几何） | 中心 x 0.50、rx 0.215；顶 y 0.05、ry 0.42 | 中心 181.35；左 103.37、宽 155.96；顶 6.03、ry 50.61 | 中心 336.85；左 192.00、宽 289.69；顶 7.29、ry 61.19 |
| 色带段 | x 居中、y 顶+2、w 346.7·sx、h 8 | x 8.00 / y 8.03 / w 346.70 | x 14.85 / y 9.29 / w 644.00 |
| 拨片滑槽 | 0.08 / 0.15 / 0.05 / 0.35 | 29.02 / 18.08 / 18.14 / 42.18 | 53.90 / 21.86 / 33.69 / 51.00 |
| 计数器窗 | 0.76 / 0.13 / 0.17 / 0.27 | 275.65 / 15.67 / 61.66 / 32.54 | 512.01 / 18.94 / 114.53 / 39.34 |
| 计数器黑窗（内缩 7.5%w / 14%h） | — | 280.27 / 20.23 / 52.41 / 23.43 | 520.60 / 24.45 / 97.35 / 28.32 |
| 铭牌 | 0.36 / 0.48 / 0.28 / 0.37 | 130.57 / 57.84 / 101.56 / 44.59 | 242.53 / 69.94 / 188.64 / 53.91 |
| 滚花轮 | 整行画布；轮 x 0.0075、w 0.045；槽位 0.06 | 槽 21.76；轮 2.72–19.04 | 槽 40.42；轮 5.05–35.37 |

- **D8 与资产几何不一致（本批发现，按资产施工）**：设计草案 §3.1a / D8 写「凹槽 x 25%、w 43%」
  （即 25–68%，中心 46.5%），但 20 张资产是 Kit 按**中心 50% + 宽 43%**（28.5–71.5%）生成的
  （`render_panel()`：`gcx=0.50W, grx=0.215W`；资产 REPORT §2 的叉 bbox 也以 50% 为中心）。
  资产已锁定、按 1:1 挂载，故本批映射与钳制一律用**资产几何 28.5–71.5%**；
  与量测文件 §2.7（按 32–68% 算）的钳制区间不同，见 1.4。

### 1.3 色带裁剪方案（层叠约定第 1 条）

- 层序（自下而上）：面板 PNG → 色带段（代码）→ 叉 PNG → 其余子模块（互不重叠，顺序无关）。
- 色带段：`Column` 宽 `346.7·sx`、高 8vp，位于 `y = 0.05H + 2`，水平居中；
  渐变「上黑 4vp + 下红 4vp」（黑 `#1a1a1a`、红 `#a33327`，中缝压暗）。
- 裁剪：放进一个 `(0.285W, 0.05H)`、宽 `0.43W`、高 10vp 的容器，
  `.clipShape(new PathShape({ commands }))`，路径为凹槽椭圆的下半拱在 0–10vp 带内的截面：
  `M0 0 A rx ry 0 0 0 xL h L xR h A rx ry 0 0 0 2rx 0 Z`，
  其中 `rx=0.215W`、`ry=0.42H`、`h=10`、`xL=rx−rx·sqrt(1−(h/ry)²)`、`xR=rx+rx·sqrt(...)`。
  （带内拱形收窄量：手机 ≤0.4vp、平板 ≤0.6vp；用真弧而非矩形，满足「须按凹槽拱形裁剪」。）
- 色带段本身超出凹槽的左右两截（346.7·sx 远宽于 0.43W）由该裁剪容器裁掉，不盖盖面。

### 1.4 叉 translateX 占位（Q9 分支 A）

- 叉 PNG 以槽位中心绘制；组件挂 `(0,0)` 全槽画布，`translateX = forkX − 0.5W`。
- `forkX` 由 Index 以 @Prop 传入（`topCoverForkXVp()`），与 `Carriage26.strikeX()` 同源：
  `strike = (W − paperW)/2 + marginL + cursorXVp26() + carriageOffsetVp`；
  `marginL = customMarginH > 0 ? customMarginH : 25`（与 stagePaper 传参同源；letter 纸实测 48）。
- 钳制（用资产真实臂展，不是量测文件 §2.7 的毂半径下界）：
  `half = tan(25°)·0.336H + 0.0095W`（臂展 + 臂半宽 0.75%W + 描边余量 0.2%W）；
  `forkX = clamp(strike, 0.285W + half, 0.715W − half)`。
  - 手机：half 22.33 → 区间 **125.70–237.00**；行首 strike 119.45 → 钳到 125.70（偏右 6.25vp）。
  - 平板：half 29.23 → 区间 **221.23–452.46**；行首 strike 180.70 → 钳到 221.23（偏右 40.53vp）。
  - 右钳双机均不触发（满行 176.1/425.5 < 237.00/452.46）。
  - 与量测文件 §2.7 的差异：那里按凹槽 32–68% + 毂半宽 1.6%W 算得 121.87–240.83 / 226.36–447.34；
    本批按资产几何 + 真实臂展，行首左钳量由 45.7vp 降为 40.53vp（平板）、由 2.4vp 变为 6.25vp（手机）。
    **这是资产几何的必然结果，D8 的「前 ~9–12 字不跟击打点」结论方向不变、数值以本表为准。**
- 阶段 1 只做静态定位（无 `translateY` 挑起、无残影）；挑起留给后续阶段。
- 刷新：U4 已证光标变化会重建父组件并刷新 @Prop（量测文件 §2.8），不需要帧时钟兜底。

### 1.5 其它实施口径

- **Carriage26 删红条但保留 4vp 空位**：`BOTTOM_FURNITURE = 12+2+4 = 18` 同时决定
  `paperAreaH()` 与 Stage26 的纸高上限（纸最大高 + 18）。若把 4vp 也删掉，纸区可视高 +4vp、
  纸底/纸顶整体下移，空纸 `paperTop/paperBox`（门图前置条件 295.6/109.6、124.9/87.0）会变，
  超出「删静态红条」的范围。故只删渐变填充，保留一个无背景的 4vp 占位 Column。
- **滚花轮挂载**：§3.4 A 的挂载点是 `Index.stageFuncRow()`（不在 TopCover26 内）。
  `stageFuncRow` 改为 `Stack(216·xk × 67)`：底层 `FunctionCaps26`（键列已从 6%W 起排），
  上层 `KnurlWheel26`（容器宽 6%W、高 67、clip 到槽位；内部整行画布宽 machineW，
  轮自然落在 0.75%W–5.25%W）。阶段 1 静态、无手势。
- **子模块内容**：拨片滑块、计数器数字（默认 `0000`）、铭牌文字（`REGEN` / `/ 1980 /`）
  全部代码绘制；拨片静态停在 BLACK 档（1/6 处），三色指示点常显、BLACK 加亮环。
- **命中**：阶段 1 无交互，TopCover26 根与各层 `HitTestMode.None`，不挡任何下层事件。
- **资产体积**：20 张合计 1,387,889 B（1.32 MiB，预算 2MB 内），单张最大 122,722 B（预算 200KB 内）。

### 1.6 阶段 2 验收口径（预告）

- 构建：`hvigorw ... assembleHap`（`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）→ 双机 `install -r`。
- 截图 8 张（证据号 **4258–4265** 顺延）：双机 × 四态（空纸开灯、空纸关灯、10 行纸开灯、10 行纸关灯）；
  空纸=bm clean 后默认态（1920s、letter、Courier Prime、灯默认开）；10 行纸=打 10 行后等静止。
- 像素 txt：每张取面板/凹槽/色带/拨片/计数器/铭牌/滚花轮关键区均值 RGB + 关键边界坐标，
  与 1.2 表对账（允差 ±2vp / ±3px）。

### 阶段 1 产物

- 本进度文件（阶段 1 方案）
- 入库：20 张资产、生成脚本、设计草案（D1–D9 修订版）、阶段 0 量测/REPORT、资产 REPORT/进度

### 阶段 1 提交

- 提交 1：`顶盖重构 阶段1：读码定方案（挂载点/Lid26 螺丝/红条/5 死 import）+ 20 张资产入库`

---

## 阶段 2：实施 + 双机实拍（已完成）

### 2.1 代码改动

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets`（新，约 470 行） | `TopCover26` + `RibbonVibrator26`（静态）+ `RibbonDial26`（静态）+ `Odometer26`（静态）+ `Nameplate26` + `KnurlWheel26`（静态）；全部整槽画布资产 `(0,0,W,H)` + `ImageFit.Fill`；色带段（346.7·sx × 8vp，上黑下红）画在面板之上，用 `EllipseShape`（中心在盖板顶沿、rx=21.5%W、ry=42%H）下半拱裁剪；叉整槽画布 `translateX = forkX − 0.5W`（阶段 1 无 translateY/残影）；拨片滑块/三色点、计数器数字、铭牌文字代码绘制；滚花轮容器 6%W、内部整行画布 machineW、clip 到槽位 |
| `entry/src/main/ets/pages/Index.ets` | `stageBasket()` 改挂 `TopCover26`（machine/machineW/basketH/sx/sy/forkXVp），dump id 沿用 `p26_basket`；`stageFuncRow()` 改为 `Stack(216·xk × 67)`：底层 `FunctionCaps26`、上层 `KnurlWheel26`（§3.4 A 行内轮位 6%W）；新增 `topCoverForkXVp()`（Q9 分支 A 公式 + 凹槽内钳制）与模块常量 `TOPCOVER_FORK_TAN25`；删 `fanAspect26()`（随 Basket26 退役，已 grep 无其他调用） |
| `entry/src/main/ets/components/type26/Parts26.ets` | `Lid26` 跳过 y=390 两颗螺丝（y=470 照常画，D5）；整块删除 `Basket26` 结构体 + 私有常量 `TB_KEYS/TB_I_Q/TB_I_H/TB_I_P/TB_I_LAST`（L365–638，Basket26 不是独立文件，删结构体不删 Parts26.ets）；文件头层序注释改 TopCover26 |
| `entry/src/main/ets/components/type26/Carriage26.ets` | 删纸区底部静态红条渐变（D6）；**保留 4vp 空色带位**（无背景 Column），维持 `BOTTOM_FURNITURE=18` 与纸区几何不变 |
| 死 import（另起提交 `d19f705`） | `Index.ets` L94/95/97/108/109 五处 `TypebarLayer`/`TypebarAssembly1920`/`TypebarLayer1930`/`TypebarLayer1950`/`TypebarLayer1960` 删除；全仓 grep 确认零引用；`MachineBlueprint` 保留 |

- 阶段 1 静态口径：计数器固定 `0000`、拨片固定 BLACK 档（1/6 处）、滚花轮无手势、整层 `HitTestMode.None`（无交互，不挡下层）。
- `shiftLiftVp` 状态与赋值逻辑未动（Q8 的 Shift 反馈留后续阶段接 V 叉；本批旧扇子退役后暂无消费者）。

### 2.2 实施中发现并解决的两个问题（如实记录）

1. **PathShape 裁剪在真机上不生效**：`clipShape(new PathShape({commands}))` 与官方示例写法 `clipShape(new Path({commands}))` 都使整条色带不可见（实测色带区只有凹槽底色，无红/黑带；改 `.clip(true)` 后带立刻出现，证明带本身绘制正常）。改用 `EllipseShape({width: 2rx, height: 2ry}).position({x:0, y:-ry})`——椭圆中心落在盖板顶沿，容器只取下半拱；真机实测红带左右端随深度收窄：y=976px（9.6vp）时 x=460..1139，椭圆公式预测 460.2..1139.8（±3px）→ 拱形裁剪成立。
2. **D8 与资产几何不一致**：草案 D8 写凹槽 25–68%（中心 46.5%），实际 20 张资产按中心 50%、宽 43%（28.5–71.5%）生成。资产按 1:1 挂载，故映射/钳制一律用资产几何：叉钳制区间手机 **125.70–237.00vp**、平板 **221.23–452.46vp**（按真实臂展 `tan25°·0.336H + 0.0095W`）；行首左钳量平板 40.53vp、手机 6.25vp。实拍叉心：平板 221.88（+0.65）、手机 126.25（+0.55），均 <2vp。

### 2.3 构建与安装

- `ohpm install --all` → 0s 181ms（缓存命中）。
- `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）→ **BUILD SUCCESSFUL**，0 ERROR；
  WARN 均为既有（2in1 API、deprecated create、`document_view__body` 重复 id）。
- 产物 `entry/build/default/outputs/default/entry-default-signed.hap` **139,531,450 B**；
  vs 草案基线 138,081,994 B **+1,449,456 B（1.38 MiB）**；20 张资产合计 **1,387,889 B**
  （单张最大 122,722 B）——总增量 <2MB、单张 <200KB，预算内。
- 双机 `install -r` 成功；开工前 `power-shell timeout/wakeup/setmode 602`，亮度平板 53.9／手机 159.4（>20）。
- 构建触碰的 `ngf_framework/BuildProfile.ets`（仅换行符）已还原，未入库。

### 2.4 双机四态截图（4258–4265）

| 证据号 | 设备 | 状态 |
|---|---|---|
| 4258 | 平板 MLR-AL10 | 空纸、灯开（1920s、letter、Courier Prime、bm clean 默认态） |
| 4259 | 平板 | 空纸、灯关（拉链球点击，hilog `pullchain lamp on=0`） |
| 4260 | 平板 | 10 行纸（10 行 'h'，dump 复核 10 行）、灯开 |
| 4261 | 平板 | 10 行纸、灯关 |
| 4262 | 手机 ADA-AL00U | 空纸、灯开 |
| 4263 | 手机 | 空纸、灯关 |
| 4264 | 手机 | 10 行纸（10 行 'h'，dump 复核 10 行）、灯开 |
| 4265 | 手机 | 10 行纸、灯关 |

- 截图：`docs/shots/4258–4265_topcover_*.png`；像素 txt：`docs/evidence/audit/topcover-stage1-pixels-{tablet,phone}.txt`。
- 工具：`tools/_topcover_stage1.py`（冷启/灯态/10 行/截图）、`tools/_topcover_stage1_px.py`（像素验收）。
- 打字节奏：0.20/0.32s 会被换行后纸上滑动画吞 1 次点按（实测两次），放慢到 0.50/0.60s 后双机均 10/10 行。

### 2.5 像素验收结果（每机 4 张 × 11 项 + 跨态 4 + 叉心 4 = 52 PASS / 0 FAIL）

- 面板顶沿：平板 954px vs 953.3（容差 4.8px）、手机 1153 vs 1152.3（6.8）→ PASS。
- 面板本体：平板 (24.5,23.5,21.5)、手机 (27.0,26.0,24.0)（1920s 深黑）→ PASS。
- 凹槽内底：(22,21,26) ≤35 → PASS。
- 叉：毂亮像素质心 平板 221.88vp／手机 126.25vp，vs 公式 221.23／125.68–125.70（+0.65/+0.55~0.57，<2vp）→ PASS。
- 盖内红带：平板 y 968–977px（预期 967.6–977.1）、手机 1172–1186（1172.6–1186.1）；拱形收窄 vs 椭圆公式 ±3px → PASS。
- 旧静态红条区（槽顶上方 4vp）：双机红像素 **0** → PASS（D6 删净）。
- 拨片滑块中心：平板 424.21vp vs 424.46、手机 360.30 vs 360.51 → PASS（BLACK 档 1/6 处）。
- 计数器：4/4 数字格点亮（`0000`）→ PASS。
- 铭牌：板面 179.9/173.9 亮银 + 深色刻字 2577/3560 px → PASS。
- 滚花轮：功能行左端轮位均值 (66.5,69.9,72.6)/(67.8,71.2,74.0) 暗钢 → PASS。
- **顶盖区域跨态一致性**（面板内缩 6%W/12%H，排除圆角缺口）：灯开 vs 灯关、空纸 vs 10 行，四组 **mean 0.00 / max 0 / >10 像素 0.000%** → 盖板完全不受灯层与纸高影响（灯层在 Lid26、盖板在 Stage26 之上）。

### 2.6 如实缺口

- 双机截图只覆盖 **1920s** 面板变体（bm clean 默认机）；其余 4 机型面板靠 `machineSlug()` 同一函数选图，资产批已逐张像素验收，但本批未逐机上台实拍。
- 拨片/计数器/滚花轮本批是静态壳：无手势、无滚动、无 `applyRibbon` 接线（设计阶段 3 才接）。
- 10 行纸内容为 10 行小写 'h'（键盘键帽大写 H，落字小写），非真实文章；纸高/行数经 dump 复核。
- 叉挑起（translateY/残影）与 Shift 反馈未做（设计阶段 2/后续）。
- 顶盖为纯静态像素验收；观感（金属质感、铭牌字体）须用户目视确认。

### 阶段 2 提交

- 提交 1（另起）：`d19f705 顶盖重构 阶段2：删 5 处死 import（…全仓零引用）`
- 提交 2：`顶盖重构 阶段2：TopCover26 静态壳 + 5 子模块 + 删静态红条 + 双机四态截图/像素验收`

---

## 阶段 3：门图中间态 + 单测（已完成）

### 3.1 门图中间态（凭截图放行，不更新基线）

- 状态：双机 bm clean → 空纸、Courier Prime、灯开、1920s；A/B 连拍间隔 1.4s。
- A/B 静止：平板 4266/4267、手机 4268/4269 —— 四区全部 **0.00% / max0**。
- vs 1920s 基线：
  - 平板 3578 vs 4267：keyboard **0.00% PASS**；frame_left 7.86%/max228、frame_mid 24.20%/max236、
    frame_right 5.74%/max228 FAIL（预期内：篮区整块换顶盖）。
  - 手机 3579 vs 4269：keyboard **0.15% FAIL**、frame_left 12.39%、frame_mid 37.95%、frame_right 12.00%
    （预期内）。keyboard 的 1807px 差异 bbox **x 258–311 / y 1721–1759**，正是**滚花轮底段**
    （功能行 1538–1764px，键盘区上沿 0.62H=1721px，功能行底部 43px 落入键盘区；轮 x 248–321px）；
    键盘本体未动（平板功能行在键盘区之上，keyboard 0.00% 反证）。
- **结论：差异全部定位到本批合法改动（顶盖/滚花轮），键盘本体未变；按任务书凭本阶段截图放行，
  不走基线更新仪式，8 张基线不在本批重拍（设计 §6 后续阶段 4 一次性重拍）。**
- 证据：`docs/evidence/audit/topcover-stage1-gate.txt`；截图 4266–4269。

### 3.2 全套单测

- `node --experimental-strip-types --test tools/tests/*.mjs` → **179 tests / 170 pass / 9 fail**，
  与任务书基线（179/170/9）逐项一致；9 个失败测试名与 `funcrow-stage3-tests.txt` 完全相同
  （CustomizePage、SettingsPage dailyGoal、anchorId、arch-single-drive、frame-clock、gpu-crash-fix、
  knob-static、字号范围、生效字号）→ **0 新增失败**。
- 证据：`docs/evidence/audit/topcover-stage1-tests.txt`。

### 阶段 3 提交

- `顶盖重构 阶段3：门图中间态凭截图放行（A/B 四区 0.00%；差异全部定位顶盖/滚花轮）+ 单测 179/170/9 新增红 0`

---

## 阶段 4：自验与报告（已完成）

### 4.1 自检

- **数字内部一致**（逐项回读比对）：
  - HAP 139,531,450 B / 增量 +1,449,456 B；资产 20 张 1,387,889 B、单张最大 122,722 B —— 报告 §5 与本节一致。
  - 叉心 平板 221.88（+0.65）/ 手机 126.25（+0.55）vs 公式 221.23/125.70 —— 报告、两份像素 txt、§2.5 一致。
  - 面板顶沿 954/1153；红带 y 968–977/1172–1186；拱形裁剪 460..1139/354..870；拨片中心 424.21/360.30；
    计数器 4/4；铭牌 179.9/173.9；滚花轮 (66.5,69.9,72.6)/(67.8,71.2,74.0) —— 报告 §6.2 与像素 txt 一致。
  - 像素 PASS/FAIL：每机 **52 PASS / 0 FAIL**（4 张 × 11 项 + 跨态 4 + 叉心 4）；两份 txt 各 102 行。
  - 门图：A/B 四区 0.00%/max0；vs 基线 平板 keyboard 0.00% / frame 7.86/24.20/5.74，
    手机 keyboard 0.15%（滚花轮底段 1807px，bbox x258–311/y1721–1759）/ frame 12.39/37.95/12.00 ——
    报告 §6.3 与 gate txt 一致。
  - 单测 179/170/9，9 个失败名与 funcrow 基线完全相同 —— 报告 §6.4 与 tests txt 一致。
- **范围完整**：`git diff main...HEAD` 代码仅 4 个文件（`Index.ets`、`Parts26.ets`、`Carriage26.ets`、
  `TopCover26.ets` 新），全部顶盖相关；键盘/音效/灯链/Stage26/AGENTS 零改动；
  `ngf_framework/BuildProfile.ets` 已还原；无 `.bak`、无临时文件入库。
- **报告**：`docs/evidence/audit/topcover-stage1-REPORT.md`（草稿，供 Kit 按核查链验真）。

### 4.2 提交与推送

- 提交：`阶段4：自检通过（数字一致/范围仅 4 个代码文件）+ REPORT 草稿`
- 推送：`git push origin topcover/stage1-shell`
- 远端 HEAD 核对：`gh api` 查询 `topcover/stage1-shell` 的 commit sha，与本地 HEAD 比对一致后回报。

### 4.3 推送回执

- 首次推送 `c7d82d2a89cc173bc7d6efbaaebf0b62f61bec40`（阶段 4 报告提交）；
  `gh api repos/DaLongZhuaZi/carriagereturn/commits/topcover/stage1-shell` 与 `git rev-parse HEAD` 一致。
- 本回执提交后，远端 HEAD 以本提交为准（最终提交号见回报）。
