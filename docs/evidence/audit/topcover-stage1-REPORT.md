# REPORT：顶盖重构 阶段 1（顶盖壳 + 静态 5 子模块 + 删静态红条）

- 日期：2026-11-30
- 分支：`topcover/stage1-shell`；基底 main `9c1abfd`
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-stage1`
- 设计依据：`topcover-design-draft.md` §3.1a / §3.4 / §6 阶段 1 / D1–D9；`topcover-assets-REPORT.md` §5；`topcover-stage0-measure.txt`
- 约束：只改顶盖相关代码；不动键盘、音效、灯链；不动 main
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做

---

## 1. 目标与完成定义

把字篮井槽位（`Stage26.basketZone`）整块替换为与机身同色的圆角微弧金属顶盖，含 5 个**静态**子模块
（V 型色带叉 + 半圆凹槽、左侧色带拨片、右侧 4 位滚轮计数器、下方铭牌、功能行左侧滚花轮），
删 `Carriage26` 纸区底部静态红条，退役旧 `Basket26` 扇井；本阶段不做挑起/滚动/滑动/手势。

完成定义达成：
- 新文件 `TopCover26.ets` 6 个组件就位，`stageBasket` 改挂 `TopCover26`；
- `Lid26` 跳过 y=390 两颗螺丝、`Carriage26` 静态红条删除、`Basket26` 整块删除；
- 双机四态截图 8 张（4258–4265）+ 像素验收 52 PASS/0 FAIL（每机）；
- 门图中间态 A/B 四区 0.00%，vs 基线差异全部定位本批合法改动；
- 全套单测 179/170/9，0 新增失败。

---

## 2. 交付范围（文件清单）

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets` | 新 | `TopCover26` + `RibbonVibrator26` + `RibbonDial26` + `Odometer26` + `Nameplate26` + `KnurlWheel26`（484 行） |
| `entry/src/main/ets/pages/Index.ets` | 改 | `stageBasket` 改挂 TopCover26；`stageFuncRow` 加滚花轮 Stack；新增 `topCoverForkXVp()` + `TOPCOVER_FORK_TAN25`；删 `fanAspect26()`；删 5 处死 import（另起提交 `d19f705`） |
| `entry/src/main/ets/components/type26/Parts26.ets` | 改 | `Lid26` 跳过 y=390 两颗螺丝；删 `Basket26` 结构体 + `TB_KEYS/TB_I_*`（−275 行）；文件头层序注释 |
| `entry/src/main/ets/components/type26/Carriage26.ets` | 改 | 删静态红条渐变；保留 4vp 空色带位（纸区几何不变） |
| `entry/src/main/resources/rawfile/ui-parts/topcover-*.png` | 新 ×20 | 面板 5 机型 × 双画幅 + 叉/拨片/计数器/铭牌/滚花轮 双画幅 |
| `tools/make-topcover-assets.py` | 新 | 资产生成脚本（资产批产物，随资产入库） |
| `tools/_topcover_stage1.py` / `_topcover_stage1_px.py` | 新 | 双机取证 / 像素验收工具 |
| `docs/shots/4258–4269_*.png` | 新 ×12 | 阶段 2 四态八张 + 阶段 3 门图 A/B 四张 |
| `docs/evidence/audit/topcover-stage1-{pixels-tablet,pixels-phone,gate,tests}.txt` | 新 | 像素 / 门图 / 单测证据 |
| `docs/evidence/audit/topcover-design-draft.md`、`topcover-stage0-*`、`topcover-assets-*` | 新 | 设计/量测/资产输入（阶段 0 与资产批产物，随分支入库） |
| `topcover-progress.md` | 新 | 四阶段进度账本 |

**未改动**：`KeyGrid/KeyboardPanel`、`FunctionCaps26` 键位逻辑、`AudioService`、`PullChain26`/`LampField`、
`Stage26`、`AGENTS.md`、`ngf_framework/`（构建触碰的 `BuildProfile.ets` 仅换行符，已还原）、main。

---

## 3. 实施要点

### 3.1 资产 → vp 映射

- 除滚花轮外全部资产是**整槽画布**（手机 2448×813 / 平板 3200×692）；运行时 `(0,0,W,H)` +
  `ImageFit.Fill`，`W=machineW`、`H=basketH`（StageLayout 派生），资产分数 = 槽位分数严格成立。
- 画幅选择：槽位宽高比 vs `2448/813=3.0111`、`3200/692=4.6243` 取近者；**不沿用** `lampFieldWide()`。
- 面板按机型 slug（`1920s-upright` → `1920s`）选 `topcover-panel-<slug>-v1(-wide).png`；Q3 默认跟机型 token。
- 滚花轮：整功能行画布（手机 2448×452 / 平板 3200×318），挂在 `stageFuncRow` 的 `Stack(216·xk × 67)` 上层；
  容器宽 6%W（行内预留轮位）并 clip，内部整行画布宽 machineW ⇒ 轮落在 0.75%W–5.25%W，
  与 `FunctionCaps26` 首键 6%W 起排对齐。肋纹周期由资产生成脚本保证整除轮高
  （`period = h/k`，`k = round(h/8)`），本批 1:1 挂载、无位移；后续滚动按 period 取模平铺。

### 3.2 层叠与色带裁剪

- 层序：面板 PNG → 色带段（代码）→ V 叉 PNG → 其余子模块（互不重叠，顺序无关）；
  `RibbonVibrator26` 最后挂，叉压在色带与盖面之上。
- 色带段：宽 `346.7·sx`、高 8vp（上黑 4 + 下红 4，中缝压暗），y = 盖板顶沿 + 2vp，水平居中。
- 裁剪：容器 `(0.285W, 0.05H)`、宽 `0.43W`、高 10vp，
  `clipShape(new EllipseShape({width: 0.43W, height: 0.84H}).position({x:0, y:-0.42H}))`
  ——椭圆中心落在盖板顶沿，容器只取下半拱；真机实测红带随深度收窄（见 §6.2）。

### 3.3 V 叉 x（Q9 分支 A，阶段 1 只做静态定位）

- `forkX = clamp(strike, 0.285W + half, 0.715W − half)`；
  `strike = (W − paperW)/2 + marginL + cursorXVp26() + carriageOffsetVp`
  （`marginL = customMarginH > 0 ? customMarginH : 25`，letter 纸实测 48）；
  `half = tan25° · 0.336H + 0.0095W`（真实臂展 + 臂半宽 + 描边余量）。
- 钳制区间：手机 **125.69–237.00vp**（设备 hilog 125.68；basketH 实际 120.46，按 120.5 复算 125.70）、
  平板 **221.23–452.46vp**；行首左钳量手机 6.25vp、平板 40.53vp。
- 组件侧 `translateX = forkX − 0.5W`；无 `translateY`（挑起留后续阶段）。
- 刷新：U4 已证光标变化触发父组件重建并刷新 @Prop（阶段 0 §2.8），无需帧时钟兜底。

### 3.4 删除/替换项

- `Lid26`：只跳过 y=390 两颗（D5；y=470 两颗照常画）。注：Lid26 在 Stage26 之下，面板不透明，
  该两颗本就会被盖住；跳过是代码清洁，不是可见性修复。
- `Carriage26`：删红条渐变，**保留 4vp 空色带位**——`BOTTOM_FURNITURE=18` 同时决定
  `paperAreaH()` 与纸高上限；删 4vp 会让纸区可视高 +4vp、空纸 `paperTop/paperBox` 变位，超出本批范围。
- `Basket26`：不是独立文件，而是 `Parts26.ets` 内的结构体（L365–638）；Q7 ①「删文件」按
  **整块删除结构体 + 私有常量**执行，不删 `Parts26.ets`（否则连带 Lid26/FunctionCaps26 等）。

---

## 4. 与设计草案的差异（实施中发现，如实记录）

| # | 项 | 草案 | 实际 | 处置 |
|---|---|---|---|---|
| 1 | 凹槽几何 | D8：x 25%、w 43%（25–68%，中心 46.5%） | 20 张资产按**中心 50%、宽 43%**（28.5–71.5%）生成（`render_panel()` gcx=0.50W、grx=0.215W） | 资产 1:1 挂载，映射/钳制一律用资产几何；叉钳制区间与 D8 数值不同（见 §3.3） |
| 2 | 色带裁剪实现 | `PathShape` 真弧 | `clipShape(new PathShape(...))` 与官方示例 `new Path(...)` 真机均**不产生可见裁剪**（色带整条消失） | 改 `EllipseShape` 下半拱；实测收窄 vs 椭圆公式 ±3px |
| 3 | 「删 Basket26 文件」 | 草案 Q7 措辞 | Basket26 是 Parts26.ets 内结构体 | 删结构体整块，不删 Parts26.ets |
| 4 | 10 行纸打字 | — | 0.20/0.32s 节奏会被换行后纸上滑动画吞 1 次点按（两次实测） | 放慢到 0.50/0.60s，dump 复核 10/10 行 |
| 5 | D6 色带紧贴 | 阶段 0 遗留问题 | 静态条已删，盖内段在盖板顶+2；4vp 空位保留 | 按 D6 执行，纸区几何不变 |

---

## 5. 构建与体积

- `ohpm install --all` → 0s 181ms（缓存命中）。
- `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）→ **BUILD SUCCESSFUL**，0 ERROR；
  WARN 均为既有（2in1 API、deprecated create、`document_view__body` 重复 id）。
- HAP：`entry/build/default/outputs/default/entry-default-signed.hap` **139,531,450 B**；
  vs 草案基线 138,081,994 B **+1,449,456 B（1.38 MiB）**。
- 资产 20 张合计 **1,387,889 B**，单张最大 **122,722 B**（1950s 面板手机版）——
  总增量 <2MB、单张 <200KB，预算内（设计 §2.1）。
- 双机 `install -r` 成功；开工前屏幕常亮三条命令 + 亮度检查（平板 53.9 / 手机 159.4 > 20）。

---

## 6. 双机证据

### 6.1 四态截图（4258–4265，双机各 4 张）

| 证据号 | 设备 | 状态 |
|---|---|---|
| 4258 / 4262 | 平板 / 手机 | 空纸、灯开 |
| 4259 / 4263 | 平板 / 手机 | 空纸、灯关 |
| 4260 / 4264 | 平板 / 手机 | 10 行纸、灯开（dump 复核 10 行） |
| 4261 / 4265 | 平板 / 手机 | 10 行纸、灯关 |

状态：双机 `bm clean` → 空纸、默认 Courier Prime、默认机 1920s、灯默认开（与门图前置一致）；
灯态切换经拉链球点击并 hilog `pullchain lamp on=0/1` 复核；10 行纸经 dump 复核 10 行。

### 6.2 像素验收（每机 4 张 × 11 项 + 跨态 4 + 叉心 4 = **52 PASS / 0 FAIL**）

| 项 | 平板 | 手机 | 判据 |
|---|---|---|---|
| 面板顶沿 | 954px vs 953.3（容差 4.8） | 1153 vs 1152.3（6.8） | ±2vp |
| 面板本体 RGB | (24.5,23.5,21.5) | (27.0,26.0,24.0) | 1920s 深黑 |
| 凹槽内底 | (22,21,26) | (22,21,26) | ≤35 |
| 叉毂质心 x | **221.88vp**（公式 221.23，+0.65） | **126.25vp**（公式 125.68–125.70，+0.55~0.57） | ±2vp |
| 盖内红带 y | 968–977（预期 967.6–977.1） | 1172–1186（1172.6–1186.1） | ±2vp |
| 拱形裁剪 | x 460..1139 vs 460.2..1139.8 | 354..870 vs 353.7..870.3 | ±3px |
| 旧静态红条区 | 红像素 **0** | 红像素 **0** | =0 |
| 拨片滑块中心 y | 424.21 vs 424.46 | 360.30 vs 360.51 | ±2vp |
| 计数器 | 4/4 数字格点亮（0000） | 4/4 | 4 格 |
| 铭牌 | 板面 179.9 + 刻字 2577px | 173.9 + 3560px | 亮板+深字 |
| 滚花轮均值 | (66.5,69.9,72.6) | (67.8,71.2,74.0) | 暗钢 45–130 |
| 顶盖跨态（灯开/关、空纸/10 行，四组） | mean 0.00 / max 0 / 0.000% | 同左 | max≤10 |

- 跨态一致性证明：顶盖完全不受灯层与纸高影响（灯层在 Lid26、盖板在 Stage26 之上）；
  圆角缺口处透出灯层属合法状态差，判据用面板内缩 6%W/12%H。
- 证据：`docs/evidence/audit/topcover-stage1-pixels-{tablet,phone}.txt`（各 102 行）。

### 6.3 门图中间态（4266–4269）

- A/B 静止（间隔 1.4s）：双机四区 **0.00% / max0** → PASS。
- vs 1920s 基线：平板 keyboard **0.00% PASS**，frame_left/mid/right 7.86%/24.20%/5.74% FAIL；
  手机 keyboard 0.15%、frame_left/mid/right 12.39%/37.95%/12.00% FAIL。
- 失败定位：frame 三区＝篮区整块换顶盖（合法重构）；手机 keyboard 的 1807px 差异 bbox
  **x 258–311 / y 1721–1759**，是**滚花轮底段**（功能行 1538–1764px，键盘区上沿 0.62H=1721px，
  功能行底部 43px 落入键盘区；轮 x 248–321px）——键盘本体未动（平板功能行在键盘区之上，
  keyboard 0.00% 反证）。
- 结论：按任务书凭本阶段截图放行，不走基线更新仪式；8 张基线不在本批重拍（设计 §6 后续阶段 4）。
- 证据：`docs/evidence/audit/topcover-stage1-gate.txt`。

### 6.4 全套单测

- `node --experimental-strip-types --test tools/tests/*.mjs` → **179 tests / 170 pass / 9 fail**；
  9 个失败测试名与 `funcrow-stage3-tests.txt` 完全相同 → **0 新增失败**。
- 证据：`docs/evidence/audit/topcover-stage1-tests.txt`。

---

## 7. 自检

- **数字内部一致**：本报告 §5/§6 的 HAP 体积、资产体积、叉心、面板顶沿、红带 y、拱形收窄、
  拨片中心、52/0、179/170/9、门图百分比，与 `topcover-progress.md`、两份像素 txt、gate txt、
  tests txt 逐项一致（生成后已回读比对）。
- **范围完整**：`git diff main...HEAD` 代码仅 4 个文件（3 改 1 新），全部顶盖相关；
  无键盘/音效/灯链/Stage26/AGENTS 改动；`ngf_framework/BuildProfile.ets` 已还原；无 `.bak`。
- **截图门**：8 张四态 + 4 张 A/B 全部入分支；像素 txt 各 52 PASS/0 FAIL。
- **提交链**：4 个提交（阶段 1 方案+资产、死 import 另起、阶段 2 实施+证据、阶段 3 门图+单测），
  本报告与进度账本收口为第 5 个提交。

---

## 8. 如实缺口

1. 双机截图只覆盖 **1920s** 面板变体（bm clean 默认机）；其余 4 机型靠 `machineSlug()` 同一函数选图，
   资产批已逐张像素验收，但本批未逐机上台实拍。
2. 本批是**静态壳**：拨片无手势/无 `applyRibbon` 接线、计数器固定 `0000` 无滚动、滚花轮无手势；
   叉只做 translateX 定位，无 translateY 挑起与残影；Shift 反馈未接（Q8 留后续）。
3. 10 行纸内容为 10 行小写 'h'（键盘键帽大写 H、落字小写），非真实文章；行数/纸高经 dump 复核。
4. 像素验收基于 `snapshot_display` JPEG（有损），坐标判据 ±2vp / ±3px；观感（金属质感、铭牌字体）
   须用户目视确认。
5. 门图基线未重拍（按任务书口径，后续阶段 4 一次性重拍）；中间态 frame 区失败是预期内的。
6. 顶盖 5 子模块的“可配置常量”（铭牌文字）当前为代码常量，设置页可改未做（Q2 后续）。

---

## 9. 提交与验真入口

| 提交 | 内容 |
|---|---|
| `a024d33` | 阶段 1：读码定方案 + 20 张资产 + 设计/量测/资产文档入库 |
| `d19f705` | 阶段 2（另起）：删 5 处死 import |
| `4e41578` | 阶段 2：TopCover26 静态壳 + 5 子模块 + 删静态红条 + 双机四态截图/像素验收 |
| `0dd2ef7` | 阶段 3：门图中间态凭截图放行 + 单测 179/170/9 新增红 0 |
| （本提交） | 阶段 4：自检 + REPORT 草稿 + 进度收口 |

验真入口：
- 截图：`docs/shots/4258–4269_topcover_*.png`
- 像素：`docs/evidence/audit/topcover-stage1-pixels-{tablet,phone}.txt`
- 门图：`docs/evidence/audit/topcover-stage1-gate.txt`
- 单测：`docs/evidence/audit/topcover-stage1-tests.txt`
- 进度：`topcover-progress.md`
- 代码：`entry/src/main/ets/components/type26/TopCover26.ets`、`Index.ets`、`Parts26.ets`、`Carriage26.ets`
