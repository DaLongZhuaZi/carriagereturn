# 中央字盘区重构 · 阶段 0 进度账本

- 任务：中央字盘区重构（复古顶盖 + V 型色带击打视窗）阶段 0 量测
- 基底：main `ea7d34f`
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-stage0`（分支 `topcover/stage0-measure`）
- 设计草案：`docs/evidence/audit/topcover-design-draft.md`（§3.1a 尺寸表、§6 阶段 0 为准）
- 用户已定：Q9 选 ② 跟击打点（§3.2 分支 A + 凹槽内钳制）；其余 9 问按默认值
- 约束：只做量测与核实；不改任何 ets 代码、不删文件、不动 main

## 环境核对（开工）

- `pwd` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-stage0`
- `git rev-parse --show-toplevel` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-stage0`（D 盘项目文件夹内嵌套 worktree，符合工作目录铁律）
- 分支 `topcover/stage0-measure`，HEAD = `ea7d34f`（与任务书基底一致）

## 阶段 1：读码核实（DocStore / pointerXVp / 可观测性 / 统计口径）

### 1.1 `charCount` 在落字、删除、加载三路径的实时性（结论：全部非实时）

**数据源本身**：`DocSummary.charCount`（`model/DocModel.ets:112`）不是索引字段。
`DocStore.save()`（`services/DocStore.ets:85-102`）只写 JSON（L93）、纯文本（L96）、
索引（L98 → `upsertIndex` L472-493）；索引项没有 charCount 字段。
`charCount` 只在调用列表接口时**从磁盘 JSON 现算**：

- `countCharsFromJson(id)`：`DocStore.ets:342-360`（逐行 `text.replace(/\s/g,'').length` 求和，**只算 `data.lines`，不含 `data.sheets` 归档纸**）
- `list()`：`DocStore.ets:281`（每个 entry 调一次 countCharsFromJson）
- `listActive()`：`DocStore.ets:308`
- `listTrashed()`：`DocStore.ets:220`
- `listByDossier()`：`DocStore.ets:252-262` 内部就是 `this.list()` 过滤

**① 落字路径**：`Index.commitChar()`（`pages/Index.ets:3832`）
→ `docModel.insertText()`（L3876，纯内存）
→ `syncRows()`（L3877）
→ `scheduleSave()`（L3888；防抖 800ms，定义 L4394-4402）
→ `flushSave()`（L4516）→ `docStore.save()`（L4528）落盘。
`charCount` 在落盘时**也不更新**——它只在下次 `list()/listActive()` 调用时从 JSON 现算。
打字过程中若计数器读 DocStore，必须每字重新 list()（解析全部文档 JSON），且仍有 800ms 防抖窗口。

**② 删除路径**：`Index.onDelete()`（`pages/Index.ets:3963`）
→ `docModel.backspace()`（L4018，纯内存）→ `syncRows()`（L4020）。
**该路径没有任何 `scheduleSave()` / `flushSave()` 调用**（全文件 scheduleSave 仅 L3888/4286/4308；
flushSave 仅 L2354/2494/2516/2529/3438/4400/5251，均不在删除路径）。
即删除连磁盘都不会立即更新，DocStore 的 charCount 更不可能实时。
（`aboutToDisappear` L1494-1499 只 flush 统计与释放音频，也不保存文档。）

**③ 加载路径**：`Index.loadDocument()`（`pages/Index.ets:4576`）
→ `docStore.load()`（L4577）→ `new DocModel(data)`（L4583）
→ `rewrapAllOnLoad()`（L4594）→ `syncRows()`（L4595）。
全程不算 charCount；`DocSummary.charCount` 来自之前某次 list() 的磁盘快照。

**结论**：计数器数据源不能用 DocStore/DocSummary；应读内存实时量。
候选：`docLineTexts()`（`Index.ets:2913-2919`，由 `@State rows` 派生）或 `docModel.getLines()` 现算，
口径与 DocStore 对齐需去空白（`\s`）。注意 DocStore 口径**不含归档纸 `sheets`**，
`DocModelCore.charCount()`（`model/DocModelCore.ets:124-130`）则是 `line.text.length` 含空格、也只算当前纸——
两者语义不同，计数器实现时须明确取「去空白、当前纸」口径。

### 1.2 `pointerXVp()` 是否 stale（结论：stale，且不在渲染路径上）

- 定义：`Index.ets:2928-2930` → `61 + cursorXVp26() + carriageOffsetVp`（注释称「纸左缘 36 ＋ 内边距 25」）
- 实际渲染公式（`Carriage26.ets`）：
  - `strikeX()` L162-164 = `paperLeft() + marginLVp + cursorXVp`
  - `paperLeft()` L114-116 = `(machineWVp − paperWVp) / 2`
  - 字车组整体 `translate({ x: offsetXVp })` L329
  - 入参：`marginLVp` 由 `Index.ets:4877` 传 `customMarginH > 0 ? customMarginH : 25`；
    `cursorXVp` 由 `Index.ets:4882` 传 `cursorXVp26()`；`paperWVp` = `machineWidth26() × 0.606`（L1613-1616）
- 渲染值 = `(machineW − paperW)/2 + marginL + cursorXVp26() + carriageOffsetVp`
- 与 stale 公式的差 = `(machineW − paperW)/2 + marginL − 61`：
  - 手机（machineW 362.7、paperW 219.8）：71.45 + 25 − 61 = **35.45vp**
  - 平板（machineW 673.7、paperW 408.3）：132.72 + 25 − 61 = **96.72vp**
  - 与设计草案 §3.2 的 35.5／96.7 一致（阶段 2 用实拍像素复核）
  - **阶段 2 更正**：实测 letter 纸 marginL=48（非 25），故实际差值为 **58.45／119.70vp**；
    本节 35.45／96.72 是按草案 margin 25 的复算值，stale 结论不变（见阶段 2 与量测文件 §2.4）
- 使用点：仅 `logPointerTrace()`（L2941-2947）→ `afterCommit` L3887、`afterBackspace` L4026。
  **渲染路径不读它**；不得用它的 hilog 值验收叉对齐。

### 1.3 `docModel` / `rows` 可观测性（结论：@Prop 会刷新，无需另起帧时钟派生）

- `docModel` 是普通私有字段（`Index.ets:182`，非 @State）；`rows` 是 `@State`（L283）。
- `syncRows()`（L4564-4573）每次**新建数组与新对象**并整体赋值 → 必触发重建。
- 所有光标变更点都伴随 syncRows：
  `commitChar` L3877；`onDelete` L4006/4020/4033；`onBackLine` L4084；
  `onNewline` L4285/4307；换纸 L4217；`loadDocument` L4595；启动 L1488。
- `strikePhase` 是 `@State`（L242），每帧变化且被 `stagePaper` 读取（L4871）→ 击打期间
  Index 每帧重建，`@Prop` 实参（含 `cursorXVp26()`）逐帧重算。
- `lineWidthMeasuredVp` 是 `@State`（L278），`measureLineWidth()` 在落字/退格后更新（L3881/4008/4022）。
- **结论**：两次击打之间光标变化（退行、重排、加载）经 `rows` 触发重建；击打期间经 `strikePhase`
  逐帧触发。叉 x 以 @Prop 传入即可刷新，设计草案 §3.2 的兜底（改由帧时钟同拍驱动）不需要。
  唯一缺口：若未来出现「只改 docModel 光标、不调 syncRows」的新路径，@Prop 不会刷新——当前代码无此路径。

### 1.4 `totalChars` 与 `totalWords` 身份（结论：都不是当前文档字数）

- `StatsService.totalChars()`（`services/StatsService.ets:194-197`）：读 prefs `STATS_TOTAL_CHARS`，
  只经 `addTotalChars()`（L185-191）单调递增（`flushPending()` L165 调用），删除不扣减。
- `StatsService.totalWords()`（L72-81）：`docStore.listActive()` 全部 active 文档 `charCount` 之和，
  磁盘派生、回收站不计、随删除下降。
- 当前文档字符数在 Index 侧没有现成字段（只有 `docId` 与内存 `docModel`）。

### 阶段 1 产物

- 本进度文件
- 无代码改动（`git status` 仅文档）

## 阶段 2：双机实测量测

### 2.0 取证环境（如实记录）

- 平板 MLR-AL10 `192.168.5.133:42355`：1600×2560px，density 2.375px/vp，stage=673.7×1077.9vp，
  xk=1.857、yk=1.3106；当前机型 **2020s-modern**（机身 #adc4b8 薄荷绿）、纸 letter、拉链灯关
  （prefs `typing.lamp.on=false`）。
- 手机 ADA-AL00U `2UCUT24724009680`：1224×2776px，density 3.375px/vp，stage=362.7×822.5vp，
  xk=yk=1；当前机型 **1960s-electric**（机身 #a8a8a0 浅灰）、纸 letter。
- 双机亮屏检查：平板平均亮度 60.0、手机 163.6（>20）。
- 装机版本＝main `ea7d34f` 构建（本阶段不改代码，无需重装）。
- 截图号：4206–4221 已被上一批（纸面光满幅覆盖）占用，本批从 **4222** 顺延。

### 2.1 槽位几何（日志 + dumpLayout 双证）

| 量 | 平板 | 手机 | 来源 |
|---|---|---|---|
| stageW×stageH | 673.7×1077.9 | 362.7×822.5 | `stage26`/`geom26` 日志 |
| machineW | 673.7 | 362.7 | 同上（铺满） |
| paperH（纸区槽高） | 337.9 | 279.4 | `stage26` 日志 |
| **basketH（字篮槽高）** | **145.7** | **120.5** | `stage26` 日志 + dump p26_basket 高 |
| 字篮槽 top/bottom | 394.1 / 539.8 | 335.4 / 456.0 | dump p26_basket |
| 功能行槽 67vp | 539.8–606.7 | 455.7–522.7 | dump p26_function_caps |
| 字体条槽 28vp | 606.7–634.9 | 523.0–550.8 | dump p26_font_plate |
| 候选栏槽 44vp | 634.5–678.7 | 550.8–594.7 | dump p26_cand_strip |
| 键盘井 keyH | 371.7 | 200.1 | `stage26` 日志 + dump p25_key_grid |
| 纸宽 Pw | 408.3 | 219.8 | `stage26`/`geom26` 日志 |

- 与草案 §1.1 的估计值一致（平板 145.7／手机 120.5），无需修正。
- 旧 Basket26 实际组件矩形：平板 114.1–560.0vp（宽 445.9＝240×xk，槽内居中）；
  手机 61.3–301.3vp（宽 240，居中）。新盖板按设计取满槽宽 machineW，比旧篮宽 227.8/122.7vp。

### 2.2 FunctionCaps26 实际占用矩形与容器对齐

- 组件声明 401×67vp（`Index.stageFuncRow` L4926-4927），六键 6×36·sx。
- **平板**：容器 **136.4–537.3vp**（宽 400.8），水平居中（(673.7−401)/2=136.35）；
  六键占满容器 136.4–537.7；左侧余量 **136.4vp**，右侧余量 136.4vp。
- **手机**：容器被**左钳在 x=0**（ArkUI Column 子宽于父时的落位），可见 0–362.7vp、
  实际右缘 401vp 出屏 38.3vp；六键实际占 **0–216.0vp**（EN 0–35.9、⌫ 35.9–71.7、
  ⏎ 72.0–107.9、↻ 107.9–143.7、BL 143.7–179.9、Aa 179.9–215.7），
  **左侧余量 0vp**，屏内右侧空 146.7vp（216.0–362.7）。
- 判据：dumpLayout 的按键文本节点 bounds（EN 左缘＝容器左缘；手机 Aa 左缘 607px＝179.9vp＝5×36，
  若容器居中应约 167.8vp，实测排除居中）+ 4223 截图。
- **对 §3.4 滚花轮 A 的结论：A 不成立**——手机功能行左侧无 ≥20vp 可用矩形（0vp）；
  平板有 136.4vp。设计要求两机同一落位，故 A 排除；B（顶盖左下角）双机均在盖内
  （手机 x29–45/y407.4–449.4；平板 x54–84/y481.1–532.1），但 B 与参考图位置不同，
  **须用户按 Q10 确认**（阶段 0 不代决）。

### 2.3 strikeX 公式双机对账（实拍像素为唯一判据）

公式（Carriage26 渲染路径）：
`x_screen = (machineW − paperW)/2 + marginL + cursorXVp26() + carriageOffsetVp`，
`marginL` 取传给 Carriage26 的同源值（`customMarginH > 0 ? customMarginH : 25`）。

- **关键实测**：letter 纸 `marginH=48`（`MachineCatalog.ets:311`；`CustomizeStore.paper()`
  回落 base 值 → `customMarginH=48`），故实际 **marginL=48vp，不是草案数值所用的 25vp**。
  这解释了纸面文字起点（纸左缘 +48vp）与光标/指针位置。
- 方法：空行起打 9 个 `h`（逐字 tap，85ms 打击串行），等静止后截图；像素侧取暗像素
  连通列求每个字左缘与 caret；日志侧取每字 `pointerTrace afterCommit curX/O` 与 `landTrace`。
- **平板**：paperLeft=132.70、marginL=48、O_final=−65.00；9 字左缘偏差 **+0.93～+1.35vp**；
  末端 caret 偏差 **+0.09vp**；max 1.35vp **< 2vp → PASS**。
- **手机**：paperLeft=71.45、marginL=48、O_final=−64.23；9 字左缘偏差 **+0.78～+1.08vp**；
  caret 偏差 **−0.11vp**；max 1.08vp **< 2vp → PASS**。
- 复测：双机各重跑一轮（4224/4225），9 字像素位置逐像素相同（run2 像素 txt 同值），PASS。
- 系统偏差 +0.78～+1.35vp 是字形左侧 bearing；caret（插入点）偏差 ≤0.11vp 说明公式本身精确。
- 草案 §3.2 的“满行约 138/393vp”实测应为：手机满行（17 字 ×7.11≈120.9）**≈176.1vp（48.6% 机宽）**、
  平板满行（32 字 ×9.68≈309.8）**≈425.5vp（63.2% 机宽）**（若按行宽上限 123.8/312.3 直接计，
  为 178.3/428.0vp）——草案数值按 margin 25 估算，偏低。

### 2.4 `pointerXVp()` stale 复核（像素/日志对账）

- stale 值 = `61 + cursorXVp26() + O`；渲染值 = `paperLeft + marginL + cursorX + O`。
- 差值 = `paperLeft + marginL − 61`：**平板 119.70vp、手机 58.45vp**。
  （草案写的 35.5/96.7 是拿 marginL=25 算的；实际 letter 纸 marginL=48，差值更大。）
- 实测：平板末字后 `pointerX=83.58` vs 渲染插入点 203.28（差 119.70）；
  手机 `pointerX=61.07` vs 渲染 119.52（差 58.45）。**stale 成立，不得用于叉对齐验收。**

### 2.5 色带条 y（与 x 宽度）实测

- 公式：静态条 top = 56 + paperH − 4（RULER 12 + gap 2 + ribbon 4，贴纸区槽底）。
- **平板**：y **389.89–394.11vp**（公式 389.9–393.9，上沿像素含 AA 0.2vp）；
  x 14.32–659.37vp（宽 645.05；代码 346.7×xk=644.0，居中）。
- **手机**：y **330.96–335.41vp**（公式 331.4–335.4）；x 7.70–354.67vp（宽 346.96；代码 346.7，居中）。
- 色带条底沿＝字篮槽顶（平板 394.1／手机 335.4），与设计“静态条在纸区底部”一致。

### 2.6 Lid26 篮区 4 颗螺丝 × 新盖板矩形

- 螺丝中心（机器坐标）＝(24/338)·sx × (390/470)·sy：
  - 平板：(44.58, 511.10)、(627.84, 511.10)、(44.58, 615.94)、(627.84, 615.94)。
  - 手机：(24, 390)、(338, 390)、(24, 470)、(338, 470)。
- 新盖板矩形（§3.1a：槽内 x2%/y5%/w96%/h90%）：
  - 平板 **x 13.47–660.23，y 401.39–532.52**；
  - 手机 **x 7.25–355.45，y 341.43–449.88**。
- **重叠结论：双机都只有 y=390 的 2 颗落在盖板矩形内；y=470 的 2 颗在盖板下沿之外**
  （平板 615.94 > 532.52，位于字体条带；手机 470 > 449.88，位于功能行带）。
- 像素可见性（11×11 均值 RGB）：
  - 平板 4 颗全部可见：螺丝区 (126,125,130) vs 机身薄荷绿 (144,167,156)；
    y=470 两颗在黄铜字体牌两侧的机身上（牌面可见宽仅约 273–1327px，不遮螺丝）。
  - 手机 y=390 两颗可见（(122,123,127) vs 机身 (169–172,170–172,161–164)）；
    y=470 左颗**被 EN 键帽遮住**（采样 (177,173,163)＝象牙键帽渐变，键帽参考 (235,231,219)），
    y=470 右颗可见（(122,123,128) vs 机身 (172,172,164)）。
- **对设计 §3.1/M5 的修正**：不能笼统“跳过 y=390/470 共 4 颗”；实测只有 y=390 的 2 颗与盖板重叠，
  y=470 的 2 颗在盖板外（平板两颗仍可见、手机左颗被功能键遮住）。实施时应只跳过 y=390 的 2 颗，
  或先按最终盖板矩形复核；跳过 4 颗会在平板盖板下方留下两处空位。

### 2.7 Q9 分支 A 的钳制量化（供阶段 2 实施）

- 凹槽 x = 32%–68% W：平板 215.58–458.12，手机 116.06–246.64；中心 50% W。
- 叉半宽下界＝枢轴毂半径 1.6% W：平板 10.78vp、手机 5.80vp（按参考图 V 臂展估算约 2.88% W＝19.4/10.4vp）。
- 钳制范围（毂半径口径）：平板 226.36–447.34vp；手机 121.87–240.83vp。
- 击打点实测范围：平板行首 180.70vp（26.8% W）→ 满行 ≈425.5–428.0vp（63.2–63.5% W）；
  手机行首 119.45vp（32.9% W）→ 满行 ≈176.1–178.3vp（48.6–49.2% W）。
- **左钳制会吃掉每行前段**：平板前约 11.4 字（按臂展约 12.3 字）、手机前约 9.4 字（臂展约 10.0 字）
  叉被钉在凹槽左缘，不跟击打点；此后才随击打点右移。右钳制双机都不触发。
- 这是 Q9“跟击打点 + 凹槽内钳制”的直接几何后果，本阶段只量化、不改方案；阶段 2 实施前
  请评审确认“行首叉不跟击打点”可接受，或调整凹槽 x/宽度。

### 2.8 U4 实测（两次击打之间 @Prop 刷新）

- 平板冷启后（无击打）：连按两次退行 BL（(1038,1357)px），前后截图 4226/4227。
- 结果：指针灰线 x **204.2 → 181.9vp**（移动 22.3vp），纸左缘 68.2 → 133.1vp（O −65 → 0），
  期间 `strikePhase` 恒 0、无落字。→ 光标变化确实触发父组件重建并刷新
  `cursorXVp`/`offsetXVp` 的 @Prop；设计 §3.2 的“改由帧时钟同拍驱动”兜底不需要。

### 阶段 2 产物

- 截图：`docs/shots/4222–4227_topcover_stage0_*.png`（双机各两轮 + U4 前后）
- 像素 txt：`docs/evidence/audit/topcover-stage0-pixels-{tablet,phone}[-run2|-before-bl|-after-bl].txt`
- 日志：`docs/evidence/audit/topcover-stage0-{logs,geomlog}-{tablet,phone}.txt`
- dump：`docs/evidence/audit/topcover-stage0-dump-{tablet,phone}.json`
- 工具：`tools/_topcover_stage0.py`、`_topcover_stage0_px.py`、`_topcover_stage0_recon.py`
- 无代码改动（未动任何 ets）

## 阶段 3：量测文件（已完成）

产物：`docs/evidence/audit/topcover-stage0-measure.txt`（锁定版），含：

- 环境与 px/vp 换算（平板 2.375、手机 3.375）
- 每项量测的方法与判据（M1–M9）
- 全部实测值：槽位几何、FunctionCaps26 矩形与对齐、strikeX 双机两轮对账（PASS）、
  pointerXVp stale、色带条 y/x、Lid26 螺丝 × 盖板矩形、Q9 钳制量化、U4 实测
- §3.1a 尺寸表锁定版（分数→双机 vp + 屏上绝对 y + 备注）；分数行换算与草案偏差 <0.5vp，表不改
- 资产变体矩阵定稿：面板 5 机型×双画幅 + 其余 5 类×双画幅 = 20 张；修正 lamp-field 画幅类比错误
  （槽位宽高比 3.010/4.624，不是 0.4409/0.625）；2× 画布尺寸逐项给出
- 与草案差异清单 D1–D9（marginL=48、stale 差 58.45/119.70、满行击打点、双画幅口径、
  螺丝仅 2/4 重叠、色带段不紧贴、滚花轮 A 不成立、行首钳制、V 叉 x 动态）
- 遗留决策项 4 条（Q10 滚花轮、色带段紧贴、行首钳制、螺丝跳过范围）
- 证据索引与内部一致性自检

## 阶段 4：自验与报告（已完成）

- 自检：槽位高度求和、色带条底=槽顶、strikeX 两轮同值、盖板/钳制/资产 2× 画布复算，全部一致；
  量测文件与进度账本、REPORT 数字一致。
- REPORT 草稿：`docs/evidence/audit/topcover-stage0-REPORT.md`（目标、环境、结论、D1–D9、
  遗留决策 4 项、证据清单、如实缺口、进入阶段 1 条件）。
- push 与远端 HEAD 核对在收口时执行，提交号随交付回报（本文件不写自身提交号，避免自指）。
- 未改任何 ets 代码、未删文件、未动 main。
