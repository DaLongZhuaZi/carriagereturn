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

## 阶段 2：双机实测量测（待做）

## 阶段 3：量测文件（待做）

## 阶段 4：自验与报告（待做）
