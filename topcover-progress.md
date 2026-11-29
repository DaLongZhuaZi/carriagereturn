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
