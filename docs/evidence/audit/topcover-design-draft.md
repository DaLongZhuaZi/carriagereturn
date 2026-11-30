# 设计草案：打字机 App 中央字盘区域重构（复古顶盖 + V 型色带击打视窗）

- 状态：草案已确认（Q9 已定 ② 跟击打点，其余 9 问按默认值；阶段 0 派工中）
- 基底：main `ea7d34f`（2026-11-29 纸面光满幅覆盖批）
- 目标区域：纸张标尺下方、功能键（EN/退格/回车等）上方 —— 即 Stage26 的 **basketZone（字篮井）槽位**
- 参考图：用户 2026-11-30 00:11 上传的设计效果图（薄荷绿顶盖 + V 型色带叉 + 0015 计数器 + REGEN/1980/ 铭牌 + 左侧滚花轮）
- 作者：Kit（Elephant）；评审：EGM Goldfish（三份报告已收：design-critic APPROVE-WITH-FINDINGS、codebase-details 41/12/6、implementation-readiness NOT-READY；2026-11-30 00:33 resolve 完成，见 §8）
- **用户定夺（2026-11-30 00:24）：相关素材由 Kit 生成——高质量 PNG，双画幅/分机型兼容，如 lamp-field 旧例；动态层仍代码驱动。见 §2/§2.1。**

## §0 问题与目标

### 现状问题

当前 basketZone 里是 `Basket26`（`Parts26.ets`）：42 根代码绘制的扇形字杆，
枢轴在井顶、字头块沿底缘浅弧排开（批 77/79 定稿）。它是静态装饰——击打动画早已不
走这把扇子：真正的击打由 Index 的帧时钟驱动（`strikePhase`，85ms 三角相位），
`TypebarAssembly1920`/`TypebarLayer` 只剩 import、未实例化（死代码，见 §1.3）。
用户反馈这片扇形区体验不佳，要求按设计图重构为拟物交互模块。

### 目标

把 basketZone 整块替换为一块与机身同色的圆角微弧金属顶盖，内含 5 个子模块：

1. 中央半圆凹槽：V 型色带叉（Ribbon Vibrator）+ 双色带视窗，击打联动挑起（叉 x 定位见 §5 Q9，待裁决）；
2. 左侧：色带颜色切换拨片（黑/蓝/红三档，联动墨水色）；
3. 右侧：4 位机械滚轮计数器（当前文档字符数）；
4. 下方居中：拉丝金属铭牌（文字可配置常量）；
5. 左下角：竖向滚花调节轮（默认绑定见 §5，需用户确认）。

### 非目标

- 不动键盘（KeyGrid/KeyboardPanel）、纸张编辑器（PaperPanel26/Carriage26）、
  功能行（FunctionCaps26）、字体条（FontPlate26）、候选条（CandStrip26）；
- 不动音效引擎（只复用现有 `AudioService` 接口；滚花轮若绑音量，见 §5 开放点）；
- 不动拉链灯（PullChain26）、光池（LampField）、换机/换纸/换字体逻辑；
- 不引入新字体；新增 PNG：静态视觉层按用户 2026-11-30 00:24 定夺走 Kit 生成 PNG（§2/§2.1，20 张，双画幅 × 分机型），动态层代码驱动。

## §1 现状分析（以 main ea7d34f 实测代码为准）

### §1.1 技术栈与布局坐标系

- HarmonyOS ArkTS（ArkUI 声明式），单 @Entry `Index.ets`（5739 行），各页是覆盖层。
- 打字页布局由 `Stage26`（`components/type26/Stage26.ets`）的 flex 槽位驱动，
  纵向 Column：顶栏 56vp / 纸区 / 字篮井 / 功能行 67vp / 字体条 28vp /
  候选栏 44vp / 键盘井（200.1×kx）/ 底缘 27.6vp。
- 字篮井高 `basketH`：纸区与字篮井按 320:138 分剩余高度；纸区被上限截断时
  （纸最大高 + 18vp），多余高度**只给字篮井**，键盘井 `keyH = 200.1×kx` 是定值
  （`Stage26.ets` L85–97；文件头 L14 的旧注释写错了分法，本批顺带修正该注释）。
  目标模块的高度预算就是 `basketH`（平板约 145.7vp、手机约 120.5vp，引自
  `Parts26.ets:450` 与 `Index.ets:4909` 的代码注释；阶段 0 双机实测后以量测
  文件为准，不写死）。
- 缩放因子：`xk() = machineW/362.7`，`yk() = machineK26() = min(宽比, 高比)`
  （`Index.ets` L1540–1546；平板上高比起约束，手机上两者都是 1）；全部位移/尺寸由布局量派生，
  不写死设备常量（本仓铁律）。

### §1.2 目标区域现状：Basket26（要替换的全部内容）

文件：`entry/src/main/ets/components/type26/Parts26.ets`，`Basket26`（L395–641；几何函数在 L437–520）。

- 井背：代码线性渐变（`tierToken(machine,'paperwell')` → `base`），无 PNG；
- 42 根字杆：`TB_KEYS`（Q 在首位，Q −45° / H +3° / P +45° 三锚点分段线性），
  杆宽 1.6×sx，杆身上下渐变（`#4c4c4f` → `STEEL_HI`），字头块 2.6–4.8×sx，
  钢底色 + 键字符（`Text`，0.72×plateSize）；
- 枢轴：井顶（`pivotY = H×50/138`），杆长 `restDrop = H×74/138`，
  张角由井宽/井高派生（`spreadDeg = atan(0.47W / 0.94·drop)`）；
- 字盘（枢轴毂）：44% 井宽的钢渐变半圆 + 暗槽 + 3 颗铆钉；
- 井口：顶部半圆拱（`borderRadius` 上半圆）+ 1.2vp 细阴影线 + 井口沿软影；
- Shift 抬扇：`shiftLiftVp` prop（0 / −10vp），整组字杆上抬，弹簧曲线
  `springMotion(0.3, 0.55)`，260ms。
- 挂载：`Index.stageBasket()`（`Index.ets` L4904）只传 `Basket26`
 （`widthVp = 240·xk`，`heightVp = stageLayout26().basketH`，`fanWide/fanAspect`
  仅影响旧扇图口径，批 77 后扇已改代码画）。

结论：这片扇子是**纯静态装饰**，不参与击打、不参与落字。替换它不碰任何落字链。

### §1.3 击打链现状：V 型叉的事件源已经存在，不用新造

`Index.ets` 落字链（已验真行号）：

- `queueChar(ch)`（L3607）：字符进 `pendingChars` 队列；队空时 `armStrike()`。
- `armStrike()`（L3709；L3715 是其中 `strikePhase = 0.01` 一行）：`strikeAtMs = frameNowMs + 85ms`，`strikePhase = 0.01`。
  帧时钟是 Index 唯一的 Animator（1,000,000ms 线性、iterations −1，
  `ensureFrameClock` L3621）。
- `tickFrame(v)`（L3641）：每帧算 `strikePhase` 三角相位——去程 45ms 上升、
  回落 40ms；到点调 `onStrikeArrive()`，队列非空则串行下一击。
- `onStrikeArrive()`（L3818）→ `landHead()`：音 + 落字同帧。
  音：空格 `playSpace()`，其余主键音；快打（间隔 <150ms 或队列 ≥2）走
  `playKeyTransient()`，否则 `playKey()`；随后 `commitChar(ch)` 落字。
- `TypebarAssembly1920`（`machines/1920s/TypebarAssembly1920.ets`）与
  `TypebarLayer`（90ms 去程 + 120ms 回程、队列上限 20，`TypebarLayer.ets` L14–21）
  在 `Index.ets` 有 5 处 import（L94 `TypebarLayer`、L95 `TypebarAssembly1920`、
  L97 `TypebarLayer1930`、L108 `TypebarLayer1950`、L109 `TypebarLayer1960`），
  其中 `TypebarLayer` 在 `TypebarAssembly1920.ets:26` 内有实例化点，但
  `TypebarAssembly1920` 本身全仓无实例化——击打动画层已是死代码（Canvas 退役时
  随旧三路删除，见 `queueChar` 注释 L3611）。阶段 1 删 5 处 import，**另起提交**，
  不混进本批 diff 主体；两文件本身不动（删除另议，实施时全仓 grep 确认无别的
  分支引用）。

**对本设计的意义**：V 型叉不需要自己的定时器/动画泵。直接订阅现成的
`strikePhase`（0→1→0，85ms，与用户要求的 60–100ms 一致）：

- `forkLiftVp = strikePhase × LIFT`（LIFT 见 §3.1）；
- 字锤残影 opacity：`strikePhase > 0.85 ? 1 : 0`（峰值约 1 帧，见 §3.1）；
- 快打不堆积：`armStrike` 在 `strikeAtMs >= 0` 时直接返回，击打天然串行，
  每字 85ms，上限约 11.7 字/秒；叉的挑起与之一一对应，不会重叠、不会阻塞。

### §1.4 色带/墨水现状：拨片的业务联动已经存在，只缺 UI

- `RibbonKind`：BLACK / BLUE / RED（`model/DocModel.ets`）；
- `RIBBONS`（`model/MachineCatalog.ets` L317）：黑 `#1a1a1a`、蓝 `#24407c`、
  红 `#a33327`，各带 `inkAlpha: 1`；
- `findRibbon(kind)`（L401）、`DEFAULT_RIBBON = BLACK`（L88）；
- `Index.inkColor`（@State，`#1a1a1a`）：`applyRibbon()` 内 `findRibbon(kind).inkColor`
  （L2525）；调用点只有两处：启动初始化 `applyRibbon(DEFAULT_RIBBON)`（L1482）
  与换装页选色带 `applyRibbon(k, true)`（L5239）→ `PaperPanel26.textColor`。
  **换机不调 `applyRibbon`**（`applyMachine()` 只调字体）；色带是**按文档**的属性
  （`DocMeta.ribbon`，`applyRibbon` 内 `docModel.setRibbon(kind)`），不是按机型。
- 纸面色带条：`Carriage26` 底部有一条 4vp **固定红渐变**色带
  （`#a8352f → #e04a42 → #d23a33 → #8f1f1c`，宽 346.7·sx，水平居中，机架固定件，
  不随字车），纵向位置在纸区底部（横尺 12 + 间隙 2 + 色带 4 = 18vp）。**它完整落在
  纸区内，不进字篮井**。【D6 用户 2026-11-30 02:26 定：此静态条直接删，阶段 1 删
  Carriage26 的静态色带条；删后色带只剩盖内段和打字墨色；“上下相邻/红带对齐”随之作废。】

**对本设计的意义**：拨片只需调用现成的 `applyRibbon(kind, true)`，
墨水色、落盘、换装页三处自动跟上，不用新写状态机。

### §1.5 计数器数据源：当前文档字符数（不是全局累计）

- `DocModel.charCount?: number`（`model/DocModel.ets` L112，位于 `DocSummary` 接口，
  注释「正文字数（去空白），随列表一起算好」）；
- `StatsService.totalChars()`（L194–198）是 prefs 里的**持久化累计落字数**
  （`STATS_TOTAL_CHARS`，0 起，只经 `addTotalChars()` 单调递增、删除不扣减）——
  不是当前文档数；`StatsService.totalWords()`（L72–80）才是全部 active 文档
  `charCount` 之和——也不是当前文档数。两者都不能直接做计数器。
- 计数器数据源：当前文档的 `DocSummary.charCount`。Index 侧取数经 DocStore/列表取
  当前文档 summary；`charCount` 是否在 `commitChar`/删除路径实时更新——快照内
  **零写操作**，DocStore 不在本次文件清单内，**阶段 0 必须进 DocStore 核实**三路径
  （落字/删除/加载）的更新点；若只在存盘/列表刷新时更新，计数器改读 `docLineTexts()`
  行文本实时求和（`Index.ets` L2913–2920；须经 prop 透传，见 §3.3）。
- 计数口径：字符数 = **去空白字符数**（空格、换行、空行不计；中文 1 字 = 1，
  英文 1 字母 = 1）；词数模式（若 Q4 做）= 按空白切分 + 中文每字计 1 词
  （纯中文段无空白时词数 = 字数）；行数模式 = `docLineTexts().length`，含末尾空行
  （与纸上行数一致）。
- 退格：删除路径已走同一条 `commitChar`/删除链（退格铁律：先落队再删），
  计数器只需订阅同一数值源，增减方向自然正确，不用单独记方向。

### §1.6 音效现状：拨动声与震动都有现成接口

`services/AudioService.ets`：`playKey / playKeyTransient / playSpace / playBell /
playCarriageReset / playBackspace / playChainClick`（复用 BACKSPACE 角色，L306），
`playByRole(role)`，`vibrate()`。拨片档位卡扣声复用 `playChainClick()`（短促咔哒，
与拉链灯开关同一音色）。

- **总音量接口已存在**：`setVolume(volume: number)`（`AudioService.ets` L389，0–1 钳制，
  默认 0.8）；Index 启动时已调 `setVolume(volumeToPref(volume0to100))`，音量偏好
  `volume0to100` 已存在且落盘。滚花轮若绑音量，直接复用，不新增接口。
- `playKeyTransient()` **零参，无单次音量参数**；`setVolume` 是全局量且无 getter——
  轮子读当前音量走 `volume0to100` 偏好（Index 侧 @State），不另维护状态。
  滚花轮滚动声：每档 `playChainClick()` + `vibrate()`，不单独发低音量音。

### §1.7 既有拟物手法（新模块照抄，不另发明）

- 金属渐变：`linearGradient` 上亮下暗（Lid26 螺丝、Basket26 字盘/杆身、
  FunctionCaps26 象牙键帽、FontPlate26 黄铜牌）；
- 螺丝/铆钉：沉孔暗环 + 盘面渐变 + 一字槽 + 高光边（`Lid26.screw`，`Parts26.ets`）；
- 倒角线：比 token 亮 L+0.08 的 1.5vp 描边（`shiftColor(lid, 26)`）；
- 阴影：`shadow({ radius, color: '#00000040' / '#00000088', offsetY: 1–3 })`；
- 弹簧动画：`curves.springMotion` + `animateTo`（Basket26 抬扇，`Parts26.ets:588`）；
  PullChain26 回弹是分段 Ease/Friction 曲线（`Curve.EaseOut/Friction/EaseIn/EaseInOut`，
  `PullChain26.ets:283–322`），不用 springMotion；
- 图标铁律：**禁 emoji、禁手搓 Path/SVG 图标、禁 Text 文字符号当图标**，
  一律系统 SymbolGlyph（AGENTS.md）。注意：`FunctionCaps26` 里的 ⌫/⏎/↻ 是
  历史遗留，新模块不得再添 Text 符号图标；拨片指示点用 `Circle` 色点，
  计数器数字用 `Text`（数字是内容，不是图标）。例外：`FunctionCaps26` 的 BL（退行）键
  用的是手搓 Path 矢量箭头（`Parts26.ets:681–690`，注释：不用 ↩ 字符是因为系统字体
  会把它渲成蓝底 emoji）——新模块若遇同类字符渲染问题，可沿用此先例。

## §2 渲染方案评估（用户问题一）

### 结论（2026-11-30 00:24 用户定夺）：静态视觉层全部由 Kit 生成 PNG 素材，动态层代码驱动

| 部位 | 方案 | 理由 |
|---|---|---|
| 顶盖面板（金属、镀铬边、内阴影、螺丝） | 生成 PNG（双画幅 × 分机型，见 §2.1） | 用户定夺：高质量素材；金属质感与拉丝纹理用生成图比代码渐变更真；颜色跟机型走分机型版本；螺丝烘焙进 PNG，Lid26 篮区 y=390 的 2 颗螺丝跳过（y=470 的 2 颗照常画；D5，用户 2026-11-30 02:27 定，见 §3.1） |
| V 型叉 + 枢轴毂 | 生成 PNG（透明底）+ 代码 translateY 挑起 | 叉体金属质感生成图；挑起是逐帧位移，必须代码驱动 |
| 色带段 | 代码渐变双带（上黑 4vp + 下红 4vp，共 8vp，宽 346.7·sx）+ 代码挑起 | 宽 346.7·sx（见 §3.2）；挑起时盖内段随叉上抬（静态条已删，D6） |
| 拨片 + 滑槽 | 生成 PNG（滑槽底）+ 代码拨片位移 | 滑槽金属质感生成图；拨片滑动代码驱动 |
| 计数器外框 + 黑底窗 | 生成 PNG；数字 Text 代码滚动 | 框体金属/曲面阴影生成图；数字滚动必须代码驱动 |
| 铭牌底（拉丝 + 铆钉） | 生成 PNG；文字 Text 代码刻字 | 拉丝纹理生成图；文字是可配置常量，必须代码 Text |
| 滚花轮 | 生成 PNG（可平铺条纹段）+ 代码位移 | 条纹质感生成图；滚动位移代码驱动 |
| 击打残影辉光 | 生成 PNG（逃生口：仅当代码白渐变真机出黄块时启用） | Lid26 前科：真机 radial/blur 会出黄块 |

### §2.1 资产清单与多分辨率兼容口径（用户定夺的落地点）

- **双画幅**：按**槽位宽高比**出两版——手机槽 3.010、平板槽 4.624（阶段 0 实测锁定，
  D4）；资产 2× 画布：手机槽 2448×813、平板槽 3200×692。选图只比「盒宽高比更接近
  哪张」，再配 `ImageFit.Contain` 1:1 铺满、不拉伸。**不得**沿用 lamp-field 的整画布比
  （0.4409/0.625）与 `lampFieldWide()` 判定。
- **分机型**：颜色跟机型的资产（顶盖面板）按机型出版本（1920s 深黑 / 1930s 深灰 /
  1950s 奶油 / 1960s 浅灰 / 2020s 薄荷绿），与 `cap3d-*-matte.png` /
  `tile-*-base.png` / `keywell-floor-*.png` 的分机型旧例一致；颜色与机型无关的
  资产（V 型叉、计数器框、铭牌底、滚花轮）只出双画幅，不分机型。
  变体矩阵在阶段 0 量测后钉死（若某机型色差小可复用，以实测为准，不硬凑 10 张）。
- **生成方法**：几何精确的部分（面板、叉体、框体、铭牌）用程序化渲染
  （Python/PIL/numpy，沿用 `tools/make-lamp-field.py` 的烘焙流程）；
  纹理/质感部分（金属拉丝、镀铬高光、滚花）用图像生成补质感；两者合成后
  以 PNG 落盘进 `entry/src/main/resources/rawfile/ui-parts/`。
- **资产数量**：顶盖面板 5 机型 × 2 画幅 = 10；V 型叉、拨片滑槽底、计数器框、铭牌底、
  滚花轮各 2 画幅 = 10；合计 **20 张**。
- **验收口径**：与 lamp-field 批同 bar——双机实拍 + 像素采样（每资产取关键区
  均值 RGB、边缘/对齐逐项核对），不合格重生成，不靠肉眼估。
- **包体积**：新增 PNG 计入 HAP 体积预算，阶段 1 落盘后报实测增量（目标：单资产
  ≤200KB，总增量 ≤2MB；超了则降分辨率（2×→1.5×）或减变体，由用户定）。

### 为什么不是纯 PNG 切图

1. 本仓 W4 已清掉一批定图（`fanwell-back-v2.png` 等）——定图不跟 `tierToken` 走，
   换机（1920s 深黑 vs 2020s 薄荷绿）会露色块；分机型版本解决此问题，
   但变体矩阵须阶段 0 钉死，不许事后补。
2. V 叉挑起、计数器滚动、拨片滑动全是逐帧状态驱动，PNG 只能做静态底，动态层
   仍须代码画；两层叠加反而多一次对齐。
3. 包体积：HAP 当前 138,081,994 B；新增 PNG 须报实测增量（见 §2.1）。

### 为什么静态层不用代码渐变画（2026-11-30 用户定夺）

- 用户已定：素材由 Kit 生成。金属拉丝、镀铬高光、滚花纹理这类质感，
  生成图的保真度高于代码 `linearGradient` 近似；代码渐变只保留给动态层
  （挑起、滚动、滑动的位移/透明度）与色带段（已有实现）。
- 代码画的前科仍有效：Lid26/Basket26 的代码金属在真机上清晰、无锯齿——
  生成图须达到同一清晰度（2× 绘制 + 双机像素验收），达不到就重生成，
  不降标准。

## §3 技术方案

### §3.1 组件树

```
stageBasket()  [Index.ets L4904，改挂 TopCover26，Basket26 退役]
└─ TopCover26  (新文件 components/type26/TopCover26.ets)
   ├─ props: machine, widthVp(=machineW 槽位全宽), heightVp(=basketH),
   │         sx, sy, strikePhase(0..1), ribbonKind, charCount,
   │         shiftLiftVp(0/-10，Q8 选 ① 时才传), counterMode('chars'|'words'|'lines'，Q4 做时才启用),
   │         onRibbonChange(kind), onCounterModeTap(), onCoverTap(), onWheelDelta(dy)
   │         （§5 未定项以本节默认值为准：三档拨片、红档 +0.5vp、跟机型 token、计数器点按切换；
   │         用户选非默认值时按 §6 开头的条件映射表执行）
   ├─ 盖板层：PNG 底 topcover-panel-v1(-wide).png（分机型，见 §2.1；螺丝烘焙进 PNG，
   │         左右各 1 颗，中腰 y≈71% H；镀铬亮边 + 外投影烘焙进图）
  │         Lid26 篮区 y=390 的 2 颗螺丝处置：Lid26 按 y 带跳过不画（y=470 的 2 颗照常画；D5）
   │         （Parts26.ets 改动，见 §6 文件清单）；不另抽共享 @Builder
   ├─ RibbonVibrator26（中央半圆凹槽 + V 型叉 + 色带段）
   │   ├─ 凹槽：半圆拱 Stack（PNG 底 + 内阴影渐变；开在盖板顶沿，见 §3.1a 尺寸表）
   │   ├─ 色带段：横向双带（上黑 4vp + 下红 4vp，共 8vp，宽 346.7·sx），
   │   │   y = 盖板顶沿 + 2vp；挑起时盖内段随叉上抬（在叉组内；静态条已删，D6）
   │   └─ V 型叉：PNG 透明底（叉体 + 枢轴毂，见 §3.1a）；整体 translateY = −strikePhase × LIFT；
   │       残影：V 开口内一枚银色字锤块（宽 2.5% W、高 3% H，开口正中），
   │       opacity = strikePhase > 0.7 ? 1 : 0（窗口约 27ms，60Hz 下必采到 1–2 帧，见 M2）
   ├─ RibbonDial26（左侧竖向滑槽 + 拨片 + 三色指示点）
   │   ├─ 滑槽：PNG 底（银色竖槽）；拨片：立体高光金属块（PNG），可点按切换 / 上下拖拽
   │   ├─ 三档（默认；Q5 若选两档则只留 BLACK/RED）：自上而下 BLACK / BLUE / RED
   │   │   （与 RIBBONS 同序；参考图上蓝下红一致）；点按指示点跳到该档，点按拨片进一档；
   │   │   拖拽松手吸附最近档，吸附时 playChainClick() + vibrate()
   │   └─ 红档：LIFT +0.5vp（§3.1 常量，见下）
   ├─ Odometer26（右侧 4 位滚轮计数器）
   │   ├─ 外框：PNG 底（银色斜边金属框 + 黑底白字窗 + 上下圆柱曲面阴影烘焙进图）
   │   ├─ 每位：Column 内 0–9–0 共 11 格纵向排布，translateY = −digit × digitH；
   │   │   滚动 80ms EaseOut，可打断重定向（连打时跟上 85ms 节奏，不排队）；
   │   │   9→0 时滚到第 11 格再无动画复位到第 1 格（M3 回绕）；9999→0000 翻卷
   │   └─ 点击：切换显示模式（字符数 → 词数 → 行数，循环；模式走 @State，不落盘；
   │       口径见 §1.5；Q4 若选不做则留空回调 + hilog）
   ├─ Nameplate26（下方居中拉丝铭牌）
   │   ├─ 铭牌底：PNG（银色拉丝 + 圆角 + 左右铆钉烘焙进图）；文字 Text 代码刻字
   │   ├─ 文字：常量 `TOP_COVER_NAMEPLATE`（放 TopCover26.ets 顶层，默认 `REGEN / 1980 /`，
   │   │   见 §5 Q2）；两行：REGEN（CourierPrime 加粗斜体，13% H）+ `/ 1980 /`（10vp 级），
   │   │   刻字色 #2a1f10
   │   └─ 点击：预留 `onCoverTap`（后续掀开顶盖进高级设置；本批只接空回调 + hilog）
   └─ KnurlWheel26（滚花轮；挂载点按 §3.4，A 已定）
       ├─ 竖向金属条纹轮：PNG 条纹段（可平铺）+ 上下阴影（圆柱立体感）
       └─ 手势：PanGesture 上下滑动；条纹 translateY 跟随手指，松手惯性回弹到最近纹位
```

### 关键常量（vp；尺寸表见 §3.1a，实施时按表施工，不写死 px）

- `LIFT_BASE = 3.5`（用户 8–12px：手机 3.375px/vp → 11.8px，平板 2.375px/vp → 8.3px，
  双机都在区间内；交集 3.4–3.6vp，取 3.5）；红档 `LIFT_RED = LIFT_BASE + 0.5` = 4.0vp
  （手机 13.5px，仍超 12px 上限——红档加高是否保留见 §5 Q5；若保留，接受红档手机超限，
  或红档加高只在平板生效）。
- `V_FORK_HALF_ANGLE ≈ 25°`（参考图量取：臂根 dx≈47px、dy≈100px，atan(47/100)≈25°）。
- 计数器位高 `digitH` = 窗高（一位一窗；窗高见 §3.1a，字号 = 0.75 × digitH）。
- 拨片档距 = 滑槽高 / 2（三档两段；两档时档距 = 滑槽高）。

### §3.1a 尺寸表（参考图 1632×2612 目视量取，按槽位分数给出；阶段 0 双机实测后锁定 vp 值）

槽位：宽 = machineW（手机 362.7vp / 平板 673.7vp），高 = basketH（手机 120.5vp / 平板 145.7vp，阶段 0 已实测锁定）。表中分数为占槽位宽/高的比例；vp 列按上述槽位值换算。

| 部件 | x | y | w | h | 手机 vp（x/y/w/h） | 平板 vp（x/y/w/h） | 备注 |
|---|---|---|---|---|---|---|---|
| 盖板 | 2% | 5% | 96% | 90% | 7/6/348/108 | 13/7/647/131 | 圆角 2.5% W；镀铬边约 0.6% W；外投影 offsetY 0.5% H、radius 1.5% H |
| 半圆凹槽 | 22.5% | 5%（盖板顶沿） | 55% | 42% H | 81.6/6/199.5/51 | 151.6/7/370.5/61 | 半圆拱，开在盖板顶沿；内阴影烘焙进 PNG（D10：x 22.5%、宽 55%、中心 50%，2026-11-30 顶盖优化批加宽；前身 D8 为 25%／43%） |
| V 型叉 | 居中（x 见 Q9） | 凹槽内 | 臂宽 1.5% W | — | 臂宽 5.4 | 臂宽 10.1 | 半角 25°；枢轴毂半径 1.6% W（5.8/10.8vp）；叉顶齐凹槽顶沿 |
| 色带段 | 0（全宽带） | 盖板顶沿 +2vp | 346.7·sx | 8vp | y 8 / 宽 347 | y 9 / 宽 644 | 上黑 4vp + 下红 4vp（静态条已删，D6） |
| 拨片滑槽 | 8% | 15% | 5% | 35% | 29/18/18/42 | 54/22/34/51 | 三档自上而下 BLACK/BLUE/RED；指示点在滑槽右侧 |
| 计数器窗 | 76% | 13% | 17% | 27% | 276/16/62/33 | 512/19/115/39 | 4 位；digitH = 窗高；字号 0.75×digitH |
| 铭牌 | 36% | 48% | 28% | 37% | 131/58/102/45 | 243/70/189/54 | 两行；REGEN 13% H，/ 1980 / 10vp 级；铆钉烘焙进图 |
| 盖板螺丝 | 7% / 93% | 71% | 直径 2.5% W | — | 直径 9 | 直径 17 | 左右各 1 颗，中腰；烘焙进 PNG |
| 滚花轮 A | 功能行左 | 与功能键同高 | 4.5% W | 67vp | 宽 16 | 宽 30 | 见 §3.4；A 已成立（改排批合 main 9c1abfd，轮位 6%W） |
| 滚花轮 B | 8% | 60% | 4.5% W | 35% | 29/72/16/42 | 54/87/30/51 | 备选落位，见 §3.4/Q10（已作废） |

（注：分数为参考图目视量取；阶段 0 双机实测已锁定（2026-11-30 02:15），D1–D9 修订见各行标注。）

### §3.2 对齐：V 型叉的 x（待 Q9 裁决，两分支）

**分支 A（跟击打点，任务书文字立场）**——击打点 x（渲染后机器坐标）：

```
paperLeft = (machineW − paperW) / 2，paperW = machineW × 0.606
strikeX_render = Carriage26.strikeX() + carriageOffsetVp
  其中 Carriage26.strikeX() = paperLeft() + marginLVp + cursorXVp（字车组局部坐标，
  不含 carriageOffsetVp；偏移由整组 .translate({ x: offsetXVp }) 在渲染时加上——W10 订正）
  marginLVp 取与传给 Carriage26 的同源值（customMarginH > 0 ? customMarginH : 25），不写死 25（阶段 0 实测：letter 纸 marginH = 48，D1）
```

- `cursorXVp26()`（`Index.ets` L2963）：光标纸内 x，随打字增长；
  `carriageOffsetVp`：字车行程（0 → −65vp，`CARRIAGE_TRAVEL_LIMIT_VP = 65`），打字时整体左移。
- **行程饱和**：约 9 个字后 `carriageOffsetVp` 饱和在 −65vp，此后 `cursorXVp26()` 继续
  增长，`strikeX_render` 向右漂移（满行时手机约 176.1vp、平板约 425.5vp，阶段 0 实测，D3；已越过机身中点）。
  策略：叉 x **钳制在凹槽内**：`lo = 0.225W + half`、`hi = 0.775W − half`，
  `half = tan25°·0.336H + 0.0095W`（D10 凹槽加宽后的区间；旧版为 0.285W／0.715W）；
  换行/退格时同公式回落，无需单独逻辑。
- **判据**：阶段 0 以 Carriage26 渲染出的落字字符实拍像素为唯一判据，允差 ±2vp；
  `pointerXVp()`（`Index.ets` L2928，`61 + cursorXVp26() + carriageOffsetVp`，注释称
“纸左缘 36”）是批 64 机器铺满改版后留下的 stale 公式（与渲染路径差 119.70vp 手机 /
  58.45vp 平板，阶段 0 实测，D2），阶段 0 已确认 stale，**不得用它的 hilog 值验收叉对齐**。
  （`pointerXVp()` 仍在落字/退格后打 hilog，见 `logPointerTrace`，L3887/L4026——
  日志本身不动，只是不用它验收。）
- **刷新**：叉 x 由 Index 以 @Prop 传入；`carriageOffsetVp` 是 @State（L383），
  击打期间 `strikePhase` 每帧变，@Prop 必以帧率刷新；两次击打之间光标变化是否触发
  刷新，取决于 `docModel`/`rows` 的可观测性——阶段 0 核实（U4），若不刷新则把叉 x
  改成由 `strikePhase` 帧时钟同一拍驱动的派生量。

**分支 B（居中固定，参考图立场）**——叉 x = 槽位中心（50% W），不跟击打点；
击打联动只保留挑起/残影；凹槽、色带段、叉全部居中，行程饱和问题不存在。
两分支二选一，见 §5 Q9；分支 A 的公式与钳制策略如上，分支 B 无需公式。

- 纵向（两分支共用）：视窗开在字篮井顶沿，盖内色带段 y = 盖板顶沿 + 2vp；
  挑起时只有盖内色带段随叉上抬（在叉组内；真实打字机色带叉就是只在叉口处局部
  挑起色带，不是整条上抬）。【D6：静态条已删，“紧贴静态条下沿/静态条不动”作废。】
- 旋屏/换机/折叠：`StageLayout` 重算 → `basketH` / `machineW` 变化 →
  全部派生量重算；分支 A 的叉 x 只依赖 `cursorXVp26()` 等已有量，不新增监听。

### §3.3 状态/事件总线（不破坏现有链）

```
键盘 KeyGrid.onCapDown → queueChar(ch) → armStrike → tickFrame(strikePhase)
        │                                        │
        │（已有链，不动）                          └→ TopCover26.strikePhase (@Prop)
        │                                              → V 叉挑起 + 残影闪现（纯渲染）
        └→ onStrikeArrive → landHead（音 → flushPending → commitChar 落字）→ docModel → charCount
                                                       └→ TopCover26.charCount (@Prop)
                                                            → Odometer26 滚动
RibbonDial26.onRibbonChange(kind) → Index.applyRibbon(kind, true)
        → inkColor → PaperPanel26.textColor（已有链，不动）
KnurlWheel26.onWheelDelta(dy) → Index 绑定的默认功能（§5 Q1）
Nameplate26.onClick → onCoverTap（本批空回调 + hilog，预留）
```

- 不新增 Animator、不新增定时器：帧时钟是唯一的 Animator（另有 `startPacer` 120ms
  `setInterval` 与 `armFallback` 200ms `setTimeout`，但 V 叉只跟帧时钟走）。
- 不改 `queueChar` / `armStrike` / `commitChar` / `landHead` / `applyRibbon`
  的任何逻辑；TopCover26 只读 @Prop，只回调事件。
- `hitTestBehavior`：盖板层 Transparent（空白处不挡命中），5 个子模块各自可点。
  篮区是独立 flex 槽位，与功能行/键盘无重叠，盖板挡不到它们（`Stage26` chainZone
  铺满层吃点击的教训不适用此处——chainZone 是覆盖 55% 屏幕的叠加层）。
- 叉 x 钳制区间（D10）：`0.225W + half … 0.775W − half`，与 §3.2 同式。

### §3.4 滚花轮落位（已定 A；B 作废）

设计图里滚花轮在功能行左侧、竖向。阶段 0 实测（U5）：`FunctionCaps26` 容器声明 401vp
宽、比手机屏 362.7vp 还宽 38.3vp，左钳 x=0，EN 键顶在屏幕左边缘，左侧余量 0vp——
A 原落位不成立。用户 2026-11-30 02:25 定 Q10：改排功能行、把键缩小（前置小批）。

改排批已合 main（2026-11-30 04:2x，main 9c1abfd）：容器宽 216·xk（不再写死 401），
键距 36→32.373·sx，行左预留轮位 6%W（轮本体 4.5%W + 轮键间隙 1.5%W）；手机首键左缘
95.11vp、行内轮位 21.63vp，双口径均 ≥20vp——**A 成立**。

- A（功能行槽位左侧余量处，竖向，与功能键同高）：挂载点是 `Index.stageFuncRow()`，
  不在 `TopCover26` 内；轮位 6%W 已由改排批预留，阶段 3 挂 `KnurlWheel26`。
- B（顶盖左下角，篮区内左下，竖向小轮）：**作废**（A 已成立，不并存；B 与参考图位置不同）。

A 已成立，执行 A；B 作废——不搞两机两套落位。

### §3.5 性能保障

- 节点数：Basket26 现 42 杆 ×（杆身 + 字头块 + Text）≈ 130+ 节点；
  新模块约 80 节点（拨片 8 + 计数器 4×11=44 + 铭牌 3 + 滚花轮 12 + 叉组 3 +
  盖板/凹槽 6 + 色带段 1 ≈ 77，取整约 80；螺丝 0——烘焙进 PNG），只少不多。
- 逐帧变动的只有叉组 `translateY`（叉 PNG + 色带段同组同值，2 个节点）与残影
  `opacity`（1 个节点），共 3 个；计数器只在 `charCount` 变化时动；拨片/滚花轮只在手势时动。
- 计数器滚动：`translateY` + 80ms EaseOut，不重建节点；数字用 `Text`，
  不用图片。
- 新增 PNG 20 张（§2.1），体积预算总增量 ≤2MB，阶段 1 落盘后报实测值。

## §4 备选方案（已权衡）

1. **整块 PNG 切图 + 代码动效层**： rejected ——定图不跟 `tierToken`（换机露色块，
   W4 教训）；V 叉/计数器仍须代码层；包体积 +1 张大图。
2. **保留扇形字锤，加开关切换新旧**： rejected ——两套篮区实现并存，门图基线
   要维护两套；用户目标就是替换体验不佳的扇子，留开关等于不解决问题。
   开关位置见 §5 Q7。
3. **V 叉用独立 Animator 驱动**： rejected ——与帧时钟两套时间源会打架
   （落字与叉挑起错帧）；`strikePhase` 已是 85ms 三角波，直接复用。
4. **计数器读 StatsService.totalChars() / totalWords()**： rejected ——`totalChars()` 是
   prefs 持久累计落字数（只增不减），`totalWords()` 是全部 active 文档 charCount 之和；
   打字页计数器应是当前文档字符数（设计图 0015 与当前文档一致）。
5. **滚花轮绑纸张滚动**：备选，未选为默认——纸已有拖拽手势
   （`paperUserOffsetVp`，`Carriage26` PanGesture），轮子是重复入口；
   墨水浓淡（`inkAlpha` 字段已存在）是次选。默认推荐见 §5 Q1。

## §5 需用户提前确认的细节（共 10 问）

- **Q1 滚花轮默认绑定**：① 音效音量（推荐：`AudioService.setVolume()` 已存在，
  0–1 钳制，默认 0.8；偏好 `volume0to100` 已存在且落盘；轮子每格 ±5 写偏好后调
  `setVolume`，无需新增接口；滚动声 = 每档 `playChainClick()` + 震动）；
  ② 纸张上下微调滚动；③ 墨水浓淡（调 `inkAlpha`）。三选一。
- **Q2 铭牌文字**：默认 `REGEN / 1980 /`（用户给的占位名）即可，还是跟机型走
  （每台机自己的名字/年份，如 1920s 直立式）？文字抽为常量后是否允许用户在
  设置页改？
- **Q3 盖面颜色**：跟机型 token（1920s 深黑、1930s 深灰、1950s 奶油、1960s 浅灰、
  2020s 薄荷绿；设计图是 2020s 的薄荷绿）还是全机型统一薄荷绿？
  （若选统一薄荷绿，面板 PNG 只出 1 机型 × 2 画幅 = 2 张。）
- **Q4 计数器口径**：当前文档字符数（推荐，与设计图 0015 一致）；是否需要点击切换
  字符数/词数/行数（可选功能，本批做还是留空回调）？口径见 §1.5（字符 = 去空白；
  词 = 空白切分 + 中文每字计 1；行 = `docLineTexts().length` 含末尾空行）。
- **Q5 色带拨片档位**：黑/蓝/红三档（与现有 `RIBBONS` 一致，推荐）还是只黑/红两档？
  红档挑起更高（+0.5vp）是否保留？（注：红档 4.0vp 在手机上 = 13.5px，仍超用户
  8–12px 上限；若保留即接受红档手机超限，或红档加高只在平板生效。）
- **Q6 字锤残影**：V 开口内 1–2 帧银色闪现是否保留？（门限已放宽到 0.7，60Hz 下必采到
  1–2 帧；验收 = 录屏逐帧统计残影出现率 ≥80%，hilog 只证明相位到过峰值，不能证明
  渲染出过该帧；screenCap 单帧 400–500ms 抓不到。）
- **Q7 旧扇形字锤**：① 整块替换且删 `Basket26` 文件（推荐）；② 整块替换、文件留一个
  版本观察期（标记 `@Deprecated` 注释，不删）；③ 保留切换开关（开关放设置页，
  不放打字页）。替换后 8 张门图基线必须按 AGENTS.md §5 仪式重拍（篮区在门图四区内，
  像素变化是合法的、不是回归）。
- **Q8 Shift 抬扇的去留**：现在 Shift 会把整把扇子抬 −10vp；扇子没了之后，
  Shift 是否还给一点反馈——① V 叉/色带段上抬 +2vp（推荐，真实打字机换色带档的
  机械感）；② 什么都不做。
- **Q9 V 型叉 x 定位（二选一，Blocker，裁决前不得进阶段 0）**：① 居中固定
  （与参考图一致：叉在盖面正中 50%，击打联动只保留挑起/残影，行程饱和问题不存在）；
  ② 跟击打点（与任务书文字一致：叉 = `strikeX_render`，行首约 27% 机宽，行尾漂移后
  钳制在凹槽内；叉不在正中）。【用户 2026-11-30 01:37 定：选 ② 跟击打点（§3.2 分支 A + 凹槽内钳制）；其余 9 问按默认值走。】
- **Q10 滚花轮备选落位**：【用户 2026-11-30 02:25 定：改排功能行、把键缩小（前置小批）；改排批已合 main（2026-11-30 04:2x，main 9c1abfd），A 成立，B 作废。】

## §6 详细实施计划（用户确认后，分阶段交付，每阶段有产物）

### 条件映射（§5 答案 → 各阶段执行分支）

| 问题 | 默认（草案按此写） | 非默认时的分支 |
|---|---|---|
| Q1 滚花轮绑定 | ① 音效音量 | ② 纸张滚动：阶段 3 接 `paperUserOffsetVp`；③ 墨水浓淡：阶段 3 调 `inkAlpha`（落盘键另定） |
| Q3 盖面颜色 | 跟机型 token | 统一薄荷绿：面板 PNG 只出薄荷绿 1 机型 × 2 画幅 = 2 张，其余 4 机型不生成 |
| Q4 计数器点按切换 | 做 | 不做：`onCounterModeTap` 留空回调 + hilog，`counterMode` prop 不传 |
| Q5 拨片档位 | 三档，红档 +0.5vp | 两档：拨片只留 BLACK/RED，滑槽档距 = 滑槽高；红档不加高：`LIFT_RED = LIFT_BASE` |
| Q7 旧扇子 | ① 替换且删文件 | ② 替换留文件：阶段 1 只卸挂 + `@Deprecated` 注释；③ 保留开关：阶段 1 两套篮区实现 + 设置页开关（位置另定） |
| Q8 Shift 反馈 | ① V 叉上抬 +2vp | ② 什么都不做：不传 `shiftLiftVp` prop |
| Q9 叉 x | **已定：② 跟击打点** | 执行 §3.2 分支 A（含钳制与判据） |
| Q10 轮子备选 | **已定：改排功能行（已合 main 9c1abfd），A 成立** | 阶段 3 在功能行左侧挂 KnurlWheel26（轮位 6%W 已预留）；B 作废 |

### 阶段 0：量测（先量后画，不猜尺寸）

- 双机实测：`basketH`（平板/手机）、`FunctionCaps26` 实际占用矩形与容器对齐方式、
  `strikeX` 公式双机对账（`cursorXVp26()` + `carriageOffsetVp` 实测值，以 Carriage26
  渲染出的落字字符实拍像素为唯一判据，允差 ±2vp）、色带条 y（纸区底部 18vp 的实测落点）。
- 确认 `pointerXVp()` 是否 stale（若 stale 记一笔，不得用它的 hilog 值验收叉对齐）。
- 计数器数据源：进 DocStore 核实 `charCount` 在落字/删除/加载三路径是否实时更新
  （快照内零写操作）；若否，计数器改读 `docLineTexts()` 实时求和（§1.5）。
- 叉 x @Prop 刷新：核实 `docModel`/`rows` 可观测性（U4）；若两次击打之间光标变化
  不触发刷新，叉 x 改由 `strikePhase` 帧时钟同一拍驱动。
- 尺寸表锁定：§3.1a 的分数换算为双机 vp 值，偏差 >2vp 则更新本表。
- 资产变体矩阵定稿：每资产的画幅比（槽位实测宽高比：手机 3.010 / 平板 4.624；
  2× 画布手机槽 2448×813、平板槽 3200×692，D4）、像素尺寸（2×）、分机型清单
  （顶盖面板 5 机型；其余只双画幅；Q3 若选统一薄荷绿则面板只 1 机型）。
- Lid26 篮区螺丝重叠实测：y=390/470 的 4 颗与新盖板矩形的重叠情况（flex 下篮区 y
  随 paperH 浮动，须实测确认）。（阶段 0 结论：只有 y=390 两颗与盖板重叠，D5。）
- 产物：`docs/evidence/audit/topcover-stage0-measure.txt` + §3.1a 尺寸表锁定版。

### 阶段 1：资产生成 + 顶盖壳 + 静态 5 子模块（无动画）

- 资产生成（Kit，按 §2.1，20 张）：程序化渲染 + 图像生成补质感，
  落盘进 `entry/src/main/resources/rawfile/ui-parts/topcover-*.png`，
  生成脚本 `tools/make-topcover-assets.py` 一并入库；每资产双机像素验收
  （关键区均值 RGB、边缘/对齐逐项核对），不合格重生成；报实测体积增量（预算 ≤2MB）。
- 新文件 `entry/src/main/ets/components/type26/TopCover26.ets`：按 §3.1a 尺寸表施工
  （表须经评审确认——阶段 0 产物即评审对象）：
  `TopCover26` + `RibbonVibrator26`（静态）+ `RibbonDial26`（静态）+
`Odometer26`（静态）+ `Nameplate26` + `KnurlWheel26`（静态，按 §3.4 的 A 定挂载点，功能行左侧）。
- 改 `Index.ets`：`stageBasket()` 改挂 `TopCover26`（传 machine/basketH/
  sx/sy）；`Basket26` 卸挂（文件处置按 Q7：① 删文件 ② 留文件 + `@Deprecated` 注释
  ③ 保留开关时两套实现并存）。
- 改 `Parts26.ets`：`Lid26` 跳过篮区 y=390 的 2 颗螺丝（y=470 的 2 颗照常画，D5）；删 5 处死 import
  （`Index.ets` L94/95/97/108/109），**另起提交**。
- 删 `Carriage26.ets` 静态红条（D6）：纸区底部 4vp 固定红渐变整条删掉；删后色带只剩盖内段和打字墨色。
- 门图中间态：阶段 1–3 改完篮区像素后，门图四区失败是**预期内**的——凭本阶段截图门
  放行，不走基线更新仪式；基线一次性在阶段 4 重拍（否则执行端会在阶段 1 被门失败卡住）。
- 产物：双机截图（空纸四态：空纸开灯、空纸关灯、10 行纸开灯、10 行纸关灯，双机各 4 张）
  + REPORT 草稿 §1–§2。阶段门：截图门不过则停批，不进入阶段 2。

### 阶段 2：V 叉击打联动

- `strikePhase` @Prop 接入 `RibbonVibrator26`：`translateY = −phase×LIFT`，
  `LIFT_BASE = 3.5vp`，残影 opacity 门限 0.7；红档 LIFT+0.5（仅当 Q5 三档且保留加高时）。
  叉 x 按 Q9 分支执行（① 居中固定 ② 跟击打点 + 凹槽内钳制）。
- 产物：hilog 打点（domain 0x0000、tag `TopCover`，格式 `strike phase=%{public}f lift=%{public}f`，
  每击一行，峰值与回落各记一点）+ 连打串行验证（连打 20 字，hilog 行数 == 20 且间隔 ≈85ms，
  无堆积）+ 残影出现率（录屏逐帧统计，≥80% 击打可见 ≥1 帧）+ 用户录屏验收残影。
  阶段门：连打验证不过或残影出现率 <80% 则停批。

### 阶段 3：拨片 + 计数器 + 滚花轮接线

- 拨片 → `applyRibbon(kind, true)`（三档默认；Q5 两档时只留 BLACK/RED），卡扣声 `playChainClick()`；
- 计数器 ← 当前文档 `charCount`（数据源按 §1.5 阶段 0 结论；进位滚动 80ms EaseOut，
  可打断重定向；11 格回绕；9999→0000 翻卷），点击切模式（若 Q4 做；口径见 §1.5）；
- 滚花轮 → Q1 绑定的功能（① 音量：每格 ±5 写 `volume0to100` 偏好后调 `setVolume()`，
  滚动声每档 `playChainClick()` + 震动；② 纸张滚动：接 `paperUserOffsetVp`；
  ③ 墨水浓淡：调 `inkAlpha`，落盘键另定）。
- 产物：双机交互截图（拨片三档墨水色、计数器进位、滚花轮功能）。阶段门：交互截图门不过则停批。

### 阶段 4：门图基线重拍 + 标定表同步 + 收口

- 8 张基线（3578/3579/1084–1086/1017–1019）按 AGENTS.md §5 仪式重拍
  （空纸、Courier Prime、灯开暖光、双机逐机配色核实、A/B 连拍四区 0.00%）；
  `AGENTS.md` 标定表同步（frame_left 均值必变，写明原因：篮区合法重构）。
- 单测：测试文件与运行命令以仓库 test 目录最新基线为准（阶段 4 前核对 179/170/9 的
  当前值，数字过期则以实测为准）；新增断言：① 纯函数 `strikeXVp26(machineW, marginL,
  cursorX, offset)`（抽到 Index 顶层或新工具文件）单测叉 x 公式；② 纯函数
  `nextOdometerDigits(digits, delta)`（11 格回绕 + 9999 翻卷）单测计数器进位；
  ③ 拨片三档 inkColor（`applyRibbon` 单测或 hilog + 截图）。
- 产物：REPORT 全文 + 8 张新基线 + AGENTS.md 标定同步提交。

### 涉及文件清单

| 文件 | 改动 | 理由 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets`（新） | 新建 5 子组件 + 顶盖 | 本批全部新 UI 的唯一落点 |
| `entry/src/main/resources/rawfile/ui-parts/topcover-*.png`（新） | 生成资产（面板/叉/框/铭牌底/滚花轮，双画幅 × 分机型，20 张） | 静态视觉层，见 §2.1 |
| `tools/make-topcover-assets.py`（新） | 资产生成/烘焙脚本 | 资产可复现，沿用 make-lamp-field.py 流程 |
| `entry/src/main/ets/pages/Index.ets` | `stageBasket()` 改挂 TopCover26；传 strikePhase/ribbonKind/charCount/shiftLiftVp/回调；删 5 处死 import（L94/95/97/108/109），另起提交 | 挂载点与事件总线 |
| `entry/src/main/ets/components/type26/Parts26.ets` | `Basket26` 卸挂（文件处置见 Q7）；`Lid26` 跳过篮区 y=390 的 2 颗螺丝 | 旧扇子退役；螺丝去重 |
| `entry/src/main/ets/components/type26/Stage26.ets` | 修正文件头 L14 旧注释（多余高度分法） | 注释与代码矛盾，W1 附带 |
| `entry/src/main/ets/model/MachineCatalog.ets` | 不动；铭牌常量 `TOP_COVER_NAMEPLATE` 放 TopCover26.ets 顶层 | 铭牌文字可配置常量（见 Q2） |
| `entry/src/main/ets/services/AudioService.ets` | 不动（`setVolume()` 已存在） | 滚花轮若绑音量直接调用 |
| `entry/src/main/ets/components/type26/Carriage26.ets` | 删纸区底部静态红色带（D6，并入阶段 1） | 删后色带只剩盖内段和打字墨色 |
| `AGENTS.md` | 标定表同步（阶段 4） | 门图基线合法变化 |
| `docs/shots/3578,3579,1084–1086,1017–1019` | 重拍（阶段 4） | 同上 |
| `docs/evidence/audit/topcover-*.md/txt`（新） | REPORT + 各阶段量测 | 本仓验真流程 |

## §7 风险与如实缺口（草案阶段已知）

- **B1（Blocker）**：V 型叉 x：任务书文字（跟击打点）与参考图（居中）互相矛盾；
  未裁决（Q9）前不得进阶段 0。另：行程饱和后叉漂移，钳制策略见 §3.2 分支 A。
- **W6**：【D6 作废】静态条已删（用户 2026-11-30 02:26 定，并入阶段 1）；色带只剩盖内段
  （上黑下红）与打字墨色；“两段相邻/红带对齐”随之作废。
- **W7/M6**：计数器数据源：`charCount` 实时性未验真（DocStore 不在快照内），阶段 0 必须核实；
  若只在存盘时更新，改读 `docLineTexts()` 求和。
- **M1**：LIFT：3.5vp 双机在 8–12px 内；红档 +0.5vp 后手机 13.5px 仍超限（Q5 定是否保留）。
- **M2**：残影：门限 0.7 下 60Hz 必采 1–2 帧；验收用录屏逐帧统计出现率 ≥80%，hilog 不能证明渲染。
- **M3**：计数器回绕：11 格方案已写进 §3.1，9999→0000 翻卷；实施时单测 `nextOdometerDigits`。
- **M5**：螺丝：Lid26 篮区 y=390 的 2 颗跳过不画（阶段 1；y=470 的 2 颗照常画，D5）；新盖板螺丝烘焙进 PNG（左右各 1 颗）。
- V 叉 x 依赖 `cursorXVp26()` + `carriageOffsetVp` 的实时值；若某路径（如中文
  落字、换行回车）下二者不同步，叉会对不准——阶段 0 量测 + 阶段 2 双机逐字
  对账覆盖；两次击打之间光标变化的 @Prop 刷新须阶段 0 核实（U4）。
- 1–2 帧残影 screenCap 验不到，只能 hilog + 用户录屏（AGENTS.md 动画取证铁律）。
手机端功能行余量问题已解决：改排批合 main（9c1abfd），轮位 6%W 已预留，A 成立（§3.4）。
- 拉丝铭牌改走 PNG 底（§2.1）；真机效果须用户目视确认；不满意则重生成。
- 资产体积：20 张 PNG，预算总增量 ≤2MB；阶段 1 报实测值，超了降分辨率或减变体（用户定）。
- 阶段 1–3 门图四区失败是预期内的，凭阶段截图门放行，不走基线更新仪式；基线一次性在阶段 4 重拍。
- `TypebarAssembly1920`/`TypebarLayer` 死代码：本批删 5 处 import（另起提交），
  不动其文件；文件本身删除另议（实施时全仓 grep 确认无别的分支引用）。

## §8 Resolve 记录（2026-11-30 00:33）

- 三份 Goldfish 评审已收并全部并入本稿：
  - design-critic：APPROVE-WITH-FINDINGS（B1 + M1–M6 + N1–N4）
  - codebase-details：CONFIRMED 41 / WRONG 12 / UNVERIFIED 6（W1–W12，含 Blocker W6/W7）
  - implementation-readiness：NOT-READY（Blocker 1–3 + Major 4–15 + Nit 16–22）
- 本次 resolve 改动：§0 非目标（PNG 路线按用户 00:24 定夺）、§1.1/§1.2/§1.3/§1.4/§1.5/§1.6/§1.7 事实订正、§2 资产清单（20 张）与体积预算、§3.1 组件树 + §3.1a 尺寸表（新增）、§3.2 对齐（Q9 两分支 + 钳制 + 判据）、§3.3 总线图（落字次序）与 hitTest 理由、§3.4 滚花轮 A/B、§3.5 节点数（约 80）与体积、§4 备选理由订正、§5 增至 10 问（Q9/Q10 新增，Q1/Q4/Q5/Q6/Q7 改写）、§6 条件映射表 + 各阶段验收定义 + 门图中间态、§7 风险补齐。
- 仍开放：无。Q9 已定（2026-11-30 01:37，用户选 ② 跟击打点）；其余 9 问按默认值走（用户未提异议）；阶段 0 已派工，见进度账本。
- 未采纳：无。评审意见全部采纳（设计评审的 M1 3.5vp 与代码事实评审的 W9 交集 3.4–3.6vp 一致，取 3.5vp）。


## 修订记录（2026-11-30 04:4x，D1–D9 同步修订）
- D1：marginL 实测 48（letter 纸），§3.2 公式注记。D2：pointerXVp stale 差 119.70/58.45vp，§3.2。D3：满行击打点 176.1/425.5vp，§3.2。D4：画幅口径按槽位比（手机 3.010 / 平板 4.624；2× 画布 2448×813 / 3200×692），§2.1 与 §6 阶段 0 清单；禁用 lamp-field 整画布比与 lampFieldWide()。D5：只跳 y=390 两颗螺丝，§2/§3/§6/§7 各处。D6：删静态红条（Carriage26），§1.4/§2/§3/§6/§7 各处，W6 作废。D8：凹槽 25–68%（x 25%、w 43%），§3.1a 尺寸表。Q10：改排功能行批已合 main（9c1abfd），滚花轮 A 成立、B 作废，§3.4/§5/§6。
- **D10（2026-11-30 顶盖优化批）**：凹槽加宽为 x 22.5%、宽 55%、中心 50%（右缘 77.5%），
  面板资产 `render_panel()` 的 `grx` 0.215→0.275W 重生成 10 张；叉钳制区间同步改为
  `0.225W+half … 0.775W−half`，§3.1a／§3.2／§3.3。凹槽右缘与计数器左缘 76%W 在顶部角落
  交叠约 1.5%W，按层序计数器框盖在上面（实拍目视确认）。
