# 照片插入（封面＋正文）· 设计稿 v3

* **作者：** Kit（代用户）
* **日期：** 2026-12-02（v3 修订：EGM 评审后按裁决记录 `resolve.md` 重写）
* **基底：** carriagereturn main `0eb338d`
* **前置：** `concepts_brief.md`（同目录，已同步更新）
* **状态：** 草稿，待用户批复。批复后分两批派实现：封面批先行，正文批后行。
* **评审依据：** `consolidated_review_report.md`（10 份 Goldfish 评审）＋裁决记录 `resolve.md`

## v3 修订说明（相对 v2）

- 三条架构级决定：A1 槽位独占删除（删掉跨文档引用扫描）、A2 照片行高取行高整数倍＋光标/纸高改累积计算、A3 分两批交付。
- 打字页渲染管线与功能行按代码事实重写：真正渲染在 `Carriage26` → `PaperPanel26`，真正功能行是 `FunctionCaps26`；v2 指认的 `ui/PaperSheet.ets`（渲染）与 `FunctionRow.ets`（功能行）均不在实际路径上。
- 纯文本与导出的改动点纠正：`.txt` 走 `DocStore.plainTextOf()` 不是 `toPlainText()`；`ExportTemplate.bodyLines()` 与 `sheetLines` 构造方过滤照片行；v1 导出含照片时先提示。
- 补齐模型连带面：`isEmpty()`、换纸归档（`sheetHasContent` 与归档拷贝）、`overwriteBack`、`bellRungLines` 移位、`rewrapOverwideLines`、光标上下移动与点按、两步删除、异步选图竞态、保存失败回读校验。
- 新增 §五 Risks & Limits；验收全部写明验法；文件类断言用 `fileIo.accessSync` 查 `imports/photo` 下路径存在性。
- 全稿删「引用口径」「插图」；统一「照片/照片行」。

## 一、问题与目标

文档视图的封面原来留了一个照片位，文案「照片／待实现」。I-3（文档视图封面照片占位的原始需求编号）要的就是这张照片。E7（把封面照片占位藏起来的那一批）按 D-2（E7 批遵循的决定：占位先藏、功能后做）把占位藏起来了，只留位置，等相册选图接入时连同功能一起加回。本批把这个功能做出来：**封面一张照片，正文行间也能插照片**（用户 2026-12-02 定：封面和正文都要）。

目标：

- 封面能添加一张照片（系统相册选图），能换图，能移除（移除走二次确认，确认弹窗做法与 R35 相同——R35 是纸张自定义页的纸纹移除功能，只指弹窗做法，不指删文件判据）。
- 正文能在光标所在行之后插入照片行，一篇可多张；照片行能删除（两步删除，见 §二）。
- 删文档时照片文件跟着清；进回收站、恢复后照片都在。
- 老文档不受影响：没有照片字段的文档按无照片处理。旧 JSON 无新字段时仍能读入，新字段缺省即无照片。
- 纯文本 .txt 不含照片（只含文字行）。

非目标：

- 相机直拍；题注编辑；裁剪、滤镜；导出带照片（v1 只提示，不带照片）；列表卡片改照片缩略图。
- 不动纸纹、不动色带。换纸流程（归档-清空）不变，但归档纸可含照片行，下游按照片行语义处理；只改 `sheetHasContent` 与归档拷贝两处（见 §二「换纸归档」）。

交付方式：分两批（见 §二「架构级决定三」）。封面批先行，正文批后行；各批独立分支、独立验收、独立合入。

## 二、技术方案

### 架构级决定一（A1）：文件生命周期——槽位独占删除，删掉跨文档引用扫描

**决定：每份照片文件从拷入那一刻起只属于一个槽位（封面 `coverPhoto`，或某行 `photo`）。清槽位时直接删文件，不查引用、不扫全库。**

依据（已核实）：`FileHelper.copyToSandbox` 每次生成唯一时间戳文件名；`DocStore` 无复制/另存入口；同一路径不可能出现在两份文档里。v2 的跨文档引用扫描没有成立的前提，是死代码，删掉。

删文件规则（四处，全是「删槽即删文件」）：

- 封面换图：新图落盘成功后，`DocumentViewPage` 直接调 `DocStore.deletePhotoFile(旧路径)` 删旧文件；新图落盘失败则旧图保留，新拷的文件成孤儿，由启动清扫收（见下）。
- 封面移除：用户在 AppDialog 确认后，`DocumentViewPage` 清 `meta.coverPhoto`、调 `DocStore.save` 落盘、调 `DocStore.deletePhotoFile(旧路径)` 删文件。
- 删正文照片行：`Index` 在 `backspace` 返回的 `EditOutcome.removedPhoto` 非空时，调 `DocStore.deletePhotoFile(该路径)` 删文件。
- 删文档：`DocStore.removePermanently()` 时把本篇 `coverPhoto` 与全部正文行（含归档纸 `sheets`）的 `photo` 路径逐一调 `deletePhotoFile` 删文件。钩子只挂在 `removePermanently()`；30 天过期清理 `housekeeping()` 复用它，随之继承。
- 进回收站不删文件：`trash` / `restore` 只动索引，文件不动，恢复后照片都在。

文件名唯一性保证（写死）：`copyToSandbox` 的目标名改为 `Date.now() + '-' + 4 位随机 hex + '-' + 原名`；若目标已存在，重试新后缀。同一毫秒内同名两次选图不再碰撞。

孤儿兜底（替代扫描）：应用启动时清扫一次 `imports/photo` 目录——删掉不被任何文档引用的文件。清扫范围写明：全库（含回收站文档）逐篇读 JSON，覆盖 `coverPhoto`、当前 `lines`、全部 `sheets` 的 `photo`。启动时单次全量读 JSON，可接受；不阻塞打字热路径。拷贝成功但保存失败、换图中断等路径的孤儿都由这次清扫收。

### 架构级决定二（A2）：照片行几何——行高取整数倍，光标/纸高改累积计算

**决定：照片行显示高＝`N × lineHeightVp`，`N = clamp(ceil(照片按宽算出的显示高 / lineHeightVp), 1, 8)`；超过 8 倍按 8 倍裁剪显示（objectFit Cover）。**

全套现有几何按固定行高计算（`paperCursorY26()` 是 `cursor.line × lineHeightVp`；`recalcPaperHeight()` 的纸顶只由光标行派生；`maxRows` 是 `(paperHeightVp - 44 - 20) / lineHeightVp`），照片行变高会同时打破光标 Y、纸顶、纸高、`maxRows` 与滚动锚定。因此引入行高表：

- `rowHeightVp(i)`：照片行取 `N × lineHeightVp`，文字行取 `1 × lineHeightVp`。
- 光标 Y、纸顶、纸高、`maxRows` 从 `line × lineHeightVp` 改为**累积行高前缀和** `paperOffsetY(line)`。
- 受影响函数列入正文批阶段清单：`paperCursorY26`、`recalcPaperHeight`、`paperCursorYVp`、`maxRows` 计算点、`paperVisibleTargetVp()`（`Index.ets:1811`，`31 + lineHeightVp × lines + 6`）、`advancePaperOneLine()` 的纸纹偏移逐行步进（`Index.ets:3789-3793`，`texOffsetVp` 按固定行高递减），以及 `PaperPanel26` 的行高分支（行高不再统一等于 `fontSizeVp × lineHeightRatio`，仅照片行例外）。实施时以全仓 grep `lineHeightVp` 为准逐项核对，漏一处就会在插照片后错位。

风险标记：这是本批最具侵入性的改动；实施时必须跑全套件＋bot 自验前后截图对照（同一文档插照片前后，光标行、纸顶、纸高逐项核对）。若累积几何在实施中证实不可行，退路是照片行固定 3× 行高（仍走累积表，不另开方案）。

### 架构级决定三（A3）：分两批交付

- **封面批**：`DocMeta.coverPhoto` ＋ `DocumentViewPage` 封面 ＋ string keys ＋ 导出提示（只覆盖封面照片的部分）。独立分支，独立验收，独立合入。
- **正文批**：`DocLine.photo` ＋ 模型层语义 ＋ 渲染管线 ＋ 几何 ＋ `plainTextOf`/导出 ＋ 清扫。独立分支，独立验收。
- 切分点写死：封面批不碰 `DocLine`、不碰打字页、不碰 Index 几何函数。§四按两批写阶段与验收。

### 数据模型

封面：`DocMeta` 加可选字段 `coverPhoto?: string`，存沙箱内照片文件的绝对路径。字段可选，老文档缺省即无照片。封面照片归整篇文档，不归某一页纸。

正文：`DocLine` 加可选字段 `photo?: string`。一行要么是文字行（`photo` 为空），要么是照片行（`text` 为空，`photo` 为路径）。不另建照片数组——数组的行号在增删行后失效，行内字段跟着行走。

图片字节绝不进 JSON，也不进纯文本 .txt，只存路径——守住「绝不存图片」硬约束。

互斥不变量（M15）：读盘归一化——`photo` 非空即照片行，忽略同行 `text`。渲染、导出、`toPlainText`、`plainTextOf` 一律先判 `photo`。`DocStore.load()` 不校验、不归一化以外的处理：归一化在读盘时做，损坏数据（`text` 与 `photo` 同行）按照片行处理。

照片行 `ribbon`（M14）：`DocLine.ribbon` 是必填字段，`insertPhotoLine` 新建照片行时取插入时当前 `meta.ribbon`；渲染层忽略照片行 `ribbon`。

### 照片行语义（行编辑规则）

- 光标落在照片行时 offset 恒为 0。
- 在照片行上打字：不在照片行里写字，而是在照片行后新建一个空文字行，光标进新行再落字。照片行本身不动。
- 在照片行上回车：在照片行后插入一个空文字行，光标进新行。`newline()` 在照片行上经核对无需改动（`text` 为空，`tail` 为空，新空行插在行后、光标进新行，已符合语义）。
- 在照片行上退格（两步删除，M5）：第一次退格只选中/高亮该行（2vp 金色描边，与纸纹导入行同视觉），不删行、不删文件；第二次退格才删除整行并删文件（`Index` 凭 `EditOutcome.removedPhoto` 调 `DocStore.deletePhotoFile`），光标移到上一行行尾。打字或其他键清除选中态。
- 在文字行行首退格，且上一行是照片行：第一次退格选中上一照片行（光标移到该行 offset 0、高亮），不合并（S6：「不并行」是 v2 笔误，改为「不合并」）；第二次退格删除上一照片行并删文件，光标停在当前行行首。
- `overwriteBack`（X 覆盖，修正模式的一种）在照片行上：删除整行，不打 X，走两步删除（第一次选中/高亮，第二次删除）。`overwriteBack` 在 offset 为 0 时原先直接返回不变，该分支须改。
- `insertPhotoLine` 契约（M16）：签名 `insertPhotoLine(photoPath: string): EditOutcome`；`lineBreak = false`（插入照片行不触发纸张弹簧上移＋叮声）；`ribbon` 取当前 `meta.ribbon`；插行时调 `shiftBellLines(lineIndex + 1, 1)`，删照片行时调 `shiftBellLines(lineIndex)`（与 `backspace` 合并路径同口径）；光标已在照片行上时再次插入照片行：在当前照片行后插新照片行（连续照片行允许）。
- 光标上下移动与点按（M4）：上下移动落点是照片行时 offset 归 0；点按照片行：光标落该行 offset 0；刻度光标在照片行上画在行首（与空文字行同一 x）。
- 全部文本变更走 `insertText` / `newline` / `backspace` / `overwriteBack` 四个入口；UI 层粘贴若有旁路必须路由到 `insertText`。实施时核对有无旁路。
- `rewrapOverwideLines`（`Index` 内第二处行变更点，绕过模型层）：跳过照片行、不终止扫描；分行永不带 `photo`（照片行 `text` 为空，永不参与重排）。v2「模型层是照片行语义唯一正确的地方」改为「照片行语义集中在模型层实现，便于单测覆盖」——`rewrapOverwideLines` 是例外，须同步改。
- `charCount()` 不变：照片行文字为空，不计字数。
- `title()` 不变：照片行文字为空，取标题时自动跳过。
- `toPlainText()` 跳过照片行（照片行不产生输出行；空文字行照常输出）。注：已核查的文件中 `toPlainText` 无调用点，实施时全仓复核调用方；若确认无调用方，删掉该步。
- 列表缩略图（前 3 行正文）跳过照片行取文字行：`previewFromJson` 取前 3 行非空文本，照片行 `text` 为空，自然跳过，无需改动。
- 换纸归档（B4）：`sheetHasContent` 判定加 `photo` 非空即有内容；归档重建行时带上 `photo: curLines[ai].photo`；仅含照片的纸照常归档、计页。归档纸就是 `DocLine` 数组，照片行跟着行走。
- `isEmpty()`（B3）：改为单空文字行且无照片才算空——任一行 `photo` 非空即非空。只插照片不打字的文档不再被 `flushSave` 的 `isEmpty()` 守卫跳过落盘。

### 文件生命周期（A1 的落点，见「架构级决定一」）

删文件只走两条路：槽位清理时 `DocStore.deletePhotoFile(path)` 直接删文件（公开方法，直接 unlink，无引用检查，删失败只记日志不阻断）；应用启动时清扫一次 `imports/photo` 孤儿文件。`DocModel` 绝不碰文件。`EditOutcome` 加可选字段 `removedPhoto?: string`，由 `backspace` 在删掉照片行时填，`Index` 凭此调 `deletePhotoFile`。

保存失败处理（M10）：照片流程落盘后做回读校验——`save` 后 `load` 该文档，比对 `photo` 字段；不一致则界面状态回退到旧照片＋错误行提示。`save()` 签名不改；让 `save()` 失败可检测的改造记为后续。

拷贝成功但保存失败的中间态（S8）：文件已拷进沙箱却无任何引用指向它，成孤儿文件，由 A1 的启动清扫收；界面状态同时按 M10 回读校验回退。换图流程同理：新图拷好、保存失败时旧图还在、新图成孤儿，由启动清扫收。

文件缺失兜底（S13）：`load()` 时对 `coverPhoto` 与各行 `photo` 做一次存在性检查，不存在则内存中视为空（不回写磁盘）；渲染层 `Image` 加载失败时显示空白占位，不崩溃。

### 选图流程

选图与拷沙箱直接复用 `FileHelper.pickImage` / `copyToSandbox`，不新增服务方法。纸纹导入已验证同一条路。

- `DocumentViewPage` 取 `UIAbilityContext` 的来源（M20）：用 `this.getUIContext().getHostContext()`（与 `Index.ets:4920 resolveString`、纸纹导入同款做法）。`pickImage` 与 `copyToSandbox` 都要 `common.UIAbilityContext`，`DocumentViewPage` 现无此入口，须按此法取。
- 异步竞态（M6）：点「照片」按钮时 `Index` 立即快照 `cursor.line`；picker 返回后按快照行插入照片行；快照行已不存在（如期间删行）时回落到文档末尾并记日志。重入 guard 复用纸纹导入的 `importBusy` 同款形态：连点两次「照片」不开两个 picker。
- 尺寸上限（M8）：单张 ≤ 10 MB——拷入后 `stat`，超限删拷贝＋错误行提示（复用 `PaperCustomPage` 的 `errKind` 形态），不插行、不动状态、旧图保留。照片行显示高上限 8× 行高（见 A2）。v1 不做入库转码/降采样，记为后续（等 `FileHelper`「图片尺寸校验第 3 批」）；每篇照片数 v1 不设硬上限；孤儿由 A1 的启动清扫收。
- 选图/拷贝失败（S12）：错误行提示（复用 `errKind` 形态），不插行、不动状态、旧图保留。用户取消直接返回，不动任何状态。
- 文件名唯一性：见 A1（`Date.now() + '-' + 4 位随机 hex + '-' + 原名`，已存在则重试新后缀）。

### 渲染管线（B1、M17）

打字页正文的真实管线是：

`DocLine` → `Index.syncRows()`（透传 `photo: lines[i].photo`）→ `PaperRow`（`ui/PaperSheet.ets` 契约加 `photo?: string`）→ `Carriage26`（`Index.ets:4964/4983`，`rows: this.rows`）→ `PaperPanel26`（`components/type26/`，`Parts26.ets:641` 附近，照片分支渲染 `Image('file://' + photo)`，纸纹已验证 file 协议图片可渲染）。

明写：`components/PaperSheet.ets` 与 `PaperStage.ets` 在打字页未被实例化（在 `Index.ets` 里只被 import，从未实例化），本批不碰；实施时全仓确认有无其他调用方。`components/PaperSheet.ets` 及其 import 的 `PaperDataSource` 同理，本批不碰（S10）。

- `PaperRow` 契约（`ui/PaperSheet.ets`，45 行接口文件）：加可选 `photo?: string`；`syncRows()` 拼行时带上 `photo`；`PaperPanel26` 按 `photo` 分支渲染（照片行渲染 Image 块，宽与纸面一致，按 A2 的行高定高，圆角 8；文字行渲染不变）。
- 光标在照片行时：`followCursor(pos)` 锚定不变（行首）；`active` 行的光标画在行首。
- `Index` 插行后刷新顺序写死（S11）：`insertPhotoLine` → `syncRows()` → `flushSave()`（B3 修好后才不会跳过保存）。

### 功能行（B2）

打字页功能行真正组件是 `FunctionCaps26`（`components/type26/Parts26.ets:368`），不是 `FunctionRow.ets`。`FunctionRow.ets` 是死导入（`Index.ets:79` 只 import，从未实例化），本批不动，注明原因。

`FunctionCaps26` 加第七键＋`onPhoto` 回调；`Index.stageFuncRow()` 接线。七键宽度分配写清：原 216×xk 六键等分，改为七键等分，算法与六键同口径。功能行照片按钮文案键 `photo_button`＝「照片」，锚点 id `function_row__photo`。

### 界面

封面（`DocumentViewPage.titleSheet`，复活 P2-8 卡片位——P2-8 是封面照片卡片位的原始设计编号）：

- 封面照片盒模型（M9）：宽＝封面宽，定高 120vp，objectFit Cover（居中裁剪），圆角 8，放在标题与日期之间。手机 `titleSheet` 有照片时高从 240 变为 360；平板保持 100%（照片占其中 120vp）。实施时双机实拍核对。
- 无照片时，卡片位显示「添加照片」行（与纸纹导入行同视觉，金字），锚点 id `document_view__photo_add`，文案键 `photo_add`＝「添加照片」。
- 有照片时，卡片位显示照片图（锚点 id `document_view__photo_image`），下方一条红色「移除照片」行（锚点 id `document_view__photo_remove`，文案键 `photo_remove`＝「移除照片」），仅有照片时出现。
- 点照片图本身换图，点移除行走二次确认（AppDialog，文案键 `photo_remove_title`、`photo_remove_confirm`）。
- 题注先留空：无题注不显示「题注」二字（沿用 P2-8 原注）。
- 引导步骤 v1 不更新，注明（S14）。

文档视图正文（`DocumentViewPage.paperBodyTablet` / `paperBodyPhone`，M3）：

- `DocumentViewPage` 新增 `@State docLines: DocLine[]`；`load()` 里与 `lines` 同步填，展平顺序与 `displayLinesOf` 一致（归档纸在前、当前纸在后）；`paperBodyTablet` / `paperBodyPhone` 改按 `docLines` 渲染（按行渲染的 Column：文字行走 Text，照片行走 Image 块，顺序与 `docLines` 一致）。`displayLinesOf`、`bodyText`、标题推导随之改。`lines: string[]` 保留。
- 视图状态：`DocumentViewPage` 加 `@State coverPhoto: string`，`aboutToAppear` 里随标题、正文、纸种一起从 `docStore.load(docId)` 的 `meta.coverPhoto` 读入。

### 导出

- v1 导出不含照片，但导出时若文档含照片，先提示「本文档含 N 张照片，导出不包含照片」（M7，新增 string 键 `photo_export_warning`），用户确认后继续导出。txt 跳过照片行是纯文本口径，PDF／PNG 不含照片是 v1 的选择，两件事分开写，不混为一条。
- 纯文本 .txt（B5）：`DocStore.plainTextOf()` 跳过 `photo` 非空的行（归档纸循环与当前纸循环同一处理；归档纸分隔行保留，与照片行无关）。`.txt` 是导出与搜索的同源，照片行不再留空行。
- 导出图片模板（B6）：`ExportTemplate.bodyLines()` 过滤 `photo` 行；`sheetLines` 构造方——`ExportPage.previewOf()` / `previewForRange()`（`ExportPage.ets:225/284`，把 `DocLine` 转 `ExportLine` 拼成 `pageLines`，在 `:882` 以 `sheetLines: this.pageLines` 传给 `ExportTemplate`）——在拼 `ExportLine` 时跳过 `photo` 非空的行。`buildPdf` 因 .txt 已无照片空行（B5），无需改动，实施时核对。注：仓库里只有一份 `components/ExportTemplate.ets`（评审包里的 ExportTemplate2.ets 是 Kit 本地复本，S18）。
- PNG 导出复用按行渲染器、让照片进导出，作为后续立项的第一选项写进 §五，不进 v1。

### 与现有复用点的关系

- 选图与拷沙箱：直接复用 `FileHelper.pickImage` / `copyToSandbox`，不新增服务方法。纸纹导入已验证同一条路。
- 移除确认弹窗：复用 `PaperCustomPage` 的 R35 做法（AppDialog + 确认/取消两行）。
- 存储：复用 `DocStore` 现有 save/load/delete，不新增存储文件。照片文件只占沙箱 `photo` 子目录。
- `setCoverPhoto` / `clearCoverPhoto` / `insertPhotoLine` 均更新 `meta.updatedAt`（M19，与现有变更方法同口径）。

## 三、权衡过的方案

- 图片字节塞进文档 JSON：违反硬约束，否决。
- 只记相册原 URI，不拷沙箱：相册删图即断链，文档不能离线自持，否决。
- 照片另建独立数组（行号索引）：行增删后行号失效，否决；改为行内 `photo` 字段。
- 只做封面：用户定封面和正文都要，否决。
- 封面多张（轮播或拼贴）：I-3 只要一张，否决。
- 导出同步带照片：离屏模板不含封面，要改模板渲染，v1 不做（只做导出提示，见 §二「导出」）；PNG 导出复用按行渲染器作为后续立项的第一选项，留待后续。
- 评审中提出、v1 否决的备选（各记一笔备查，不再展开）：
  - ID 锚定附件表（照片不进 `DocLine`，改为 ID 锚定的独立附件表）：否决。理由：老文档行要补发稳定 ID、锚行删除要回落规则，改动面比行内字段大；行内字段模型已定，不换。记为后续备选。
  - 「光标永不落照片行」模型（上下键与点按跳过照片行，落在最近的文字行）：否决。理由：要另定点选选中态与删除入口，改动不比现模型小；保留光标可落照片行的模型，用两步删除解决误删风险。

## 四、详细实施

### 封面批（先行，独立分支、独立验收、独立合入）

切分点：封面批不碰 `DocLine`、不碰打字页、不碰 Index 几何函数。

#### 阶段 C1：模型与存储（封面批）

- `entry/src/main/ets/model/DocModel.ets`：`DocMeta` 加可选字段 `coverPhoto?: string`。理由：封面照片归整篇文档，挂元数据；老文档缺省即无照片，旧 JSON 无新字段时仍能读入，新字段缺省即无照片。
- `entry/src/main/ets/model/DocModelCore.ets`：`DocModel` 加 `setCoverPhoto(path: string)` 与 `clearCoverPhoto()`（与 `setMachine` / `setPaper` 同形）；两个方法均更新 `meta.updatedAt`。理由：照片行语义集中在模型层实现，便于单测覆盖。
- `entry/src/main/ets/services/FileHelper.ets`：`copyToSandbox` 的目标名改为 `Date.now() + '-' + 4 位随机 hex + '-' + 原名`；若目标已存在，重试新后缀。理由：文件名唯一性是 A1 槽位独占的前提。
- `entry/src/main/ets/services/DocStore.ets`：① 加公开方法 `deletePhotoFile(path: string)`（直接 unlink，无引用检查，删失败只记日志不阻断）；② `removePermanently()` 挂钩子：删文档时调 `deletePhotoFile` 删本篇 `coverPhoto`（正文批扩展到全部行与归档纸）；③ 应用启动时清扫一次 `imports/photo` 目录，删掉不被任何文档引用的文件（全库含回收站文档逐篇读 JSON，覆盖 `coverPhoto`、当前 `lines`、全部 `sheets` 的 `photo`）。`save` / `load` 不动（JSON 自动带新字段）。理由：文件生命周期收口在存储层，视图层不管文件删除；`DocModel` 绝不碰文件。

#### 阶段 C2：封面界面与选图（封面批）

- `entry/src/main/ets/components/DocumentViewPage.ets`：① `titleSheet` 复活照片卡片位（无图显「添加照片」行，有图显图加红色移除行，盒模型见 §二「界面」）；② 加 `@State coverPhoto: string`，`aboutToAppear` 从 `docStore.load(docId).meta.coverPhoto` 读入，写入 `@State coverPhoto`；③ 添加照片的显式链：`DocumentViewPage` 用 `this.getUIContext().getHostContext()` 取 ctx → 调 `FileHelper.pickImage` 打开系统选图 → 用户取消直接返回，不动任何状态 → 选到图后调 `FileHelper.copyToSandbox(ctx, uri, 'photo')` 拷进沙箱 `photo` 子目录 → 拷入后 `stat`，单张超 10 MB 则删拷贝＋错误行提示（复用 `errKind` 形态），不写模型字段 → 调 `DocModel.setCoverPhoto(新路径)` 写模型字段 → 调 `DocStore.save` 落盘 → 落盘后回读校验（`save` 后 `load` 该文档，比对 `coverPhoto`；不一致则界面状态回退到旧照片＋错误行提示）→ 刷新视图状态（`@State coverPhoto`）；④ 换图的显式链：与添加同一条链，新图落盘成功后，`DocumentViewPage` 调 `DocStore.deletePhotoFile(旧路径)` 删旧文件；新图落盘失败则旧图保留，新拷文件成孤儿，由启动清扫收；⑤ 移除的显式链：点移除行 → AppDialog 二次确认（文案键 `photo_remove_title`、`photo_remove_confirm`）→ 确认后 `DocumentViewPage` 调 `DocModel.clearCoverPhoto()` 清 `meta.coverPhoto` → 调 `DocStore.save` 落盘 → 调 `DocStore.deletePhotoFile(旧路径)` 删文件 → 刷新视图状态（`@State coverPhoto`）。理由：I-3 原占位就在这里，功能与界面同处一源。
- `entry/src/main/resources/base/element/string.json`：新增文案键（键名写全，实施者不再自造）：`photo_add`＝「添加照片」（封面行）、`photo_remove`＝「移除照片」、`photo_remove_title`、`photo_remove_confirm`、`photo_export_warning`＝「本文档含 N 张照片，导出不包含照片」。理由：界面文案一律走资源键，不写死中文。v2 的「插入照片」键删掉。

#### 阶段 C3：导出提示（封面批）

- `entry/src/main/ets/services/ExportService.ets`：导出入口先检查本文档 `meta.coverPhoto` 是否非空；非空则先弹提示（文案键 `photo_export_warning`，N 取本文档照片总数，封面批只计封面一张），用户确认后继续导出。理由：v1 导出不含照片，用户须知情。
- 注：正文批把提示扩展到正文照片行（N 计封面＋全部照片行）。

#### 阶段 C4：不动的部分（封面批，写进任务书防越界）

- `DocLine`、`DocModelCore` 的行编辑方法、`pages/Index.ets`、Index 几何函数：不动。
- `entry/src/main/ets/services/ExportTemplate.ets`：不动（封面批无正文照片行，模板无改动）。
- 纸纹、色带、换纸归档逻辑：不动。
- `entry/src/main/ets/components/DossierPage.ets`、列表卡片：不动，不改缩略图。
- `entry/src/main/ets/components/FunctionRow.ets`：不动——它是死导入（`Index.ets:79` 只 import，从未实例化），与本批无关。
- `components/PaperSheet.ets`、`PaperStage.ets`：不动——在打字页未被实例化，与本批无关；实施时全仓确认有无其他调用方。

#### 阶段 C5：测试与验真（封面批）

- `entry/src/test/LocalUnit.test.ets`：加单测，每条一个断言——`setCoverPhoto` 后 `toDocData().meta.coverPhoto` 一致；`clearCoverPhoto` 后 `toDocData().meta.coverPhoto` 为空；老文档 JSON（无照片字段）构造后按无照片处理；`copyToSandbox` 目标名含时间戳＋随机 hex（唯一性）。文件系统删文件那步本地单测覆盖不到，留真机验。
- 任务书加 bot 自验：双机实拍——封面无照片态、选图后有照片态、移除确认弹窗、移除后态、换图后旧文件已删（验法：`fileIo.accessSync` 查 `imports/photo` 下旧路径不存在）；构建成功；单测全绿零新增失败。
- `docs/evidence/audit/`：REPORT 随分支提交，写清每张截图编号，并核对照片文件字节数与落盘时记录的值一致、已删路径在沙箱中不存在（`fileIo.accessSync`）。
- `docs/designs/photo-insert-cover-and-inline.md`：本设计稿批复后落仓（任务书注明）。

#### 验收（封面批，做到什么算过，每条写明验法）

- 封面能选图、显图、换图、移除，移除有二次确认。验法：双机实拍四态（无照片态、选图后有照片态、移除确认弹窗、移除后态）。
- 换图后旧文件删了。验法：`fileIo.accessSync` 查 `imports/photo` 下旧路径不存在；新路径存在且字节数与落盘时记录的值一致。
- 删文档后封面照片文件清了，回收站恢复后照片还在。验法：删文档后 `fileIo.accessSync` 查封面照片路径不存在；进回收站后路径仍存在，恢复后文档视图正常显图。
- 老文档打开无照片、无报错；照片文件丢了（手动删沙箱）时视图按无照片显示，不崩。验法：双机实拍。
- 含封面照片的文档导出时先提示「本文档含 N 张照片，导出不包含照片」，确认后继续导出。验法：实拍提示弹窗。
- 构建成功，单测全绿。

### 正文批（后行，独立分支、独立验收、独立合入）

#### 阶段 I1：模型与存储（正文批）

- `entry/src/main/ets/model/DocModel.ets`：`DocLine` 加可选字段 `photo?: string`。理由：照片归属是行内字段，老文档缺省即无照片，旧 JSON 无新字段时仍能读入，新字段缺省即无照片。
- `entry/src/main/ets/model/DocModelCore.ets`：① 加 `insertPhotoLine(photoPath: string): EditOutcome`（在光标行后插照片行，光标移到照片行 offset 0；`lineBreak = false`；`ribbon` 取当前 `meta.ribbon`；插行时调 `shiftBellLines(lineIndex + 1, 1)`；更新 `meta.updatedAt`；光标已在照片行上时再次插入照片行：在当前照片行后插新照片行）；② 改 `insertText` / `backspace` / `overwriteBack` 按 §二「照片行语义」一节执行（`newline()` 在照片行上经核对无需改动）；③ `backspace` 删掉照片行时在 `EditOutcome` 里填 `removedPhoto`（被删行的 `photo` 路径）；删照片行时调 `shiftBellLines(lineIndex)`；④ `toPlainText` 跳过照片行（照片行不产生输出行；空文字行照常输出）——注：已核查的文件中 `toPlainText` 无调用点，实施时全仓复核调用方；若确认无调用方，删掉该步；⑤ `isEmpty()` 改为单空文字行且无照片才算空（任一行 `photo` 非空即非空）；⑥ `load()` 时读盘归一化（`photo` 非空即照片行，忽略同行 `text`）与存在性检查（`coverPhoto` 与各行 `photo` 不存在则内存中视为空，不回写磁盘）。`toDocData` 已透传 `meta` 与 `lines`，不用改。理由：照片行语义集中在模型层实现，便于单测覆盖。
- `entry/src/main/ets/services/DocStore.ets`：① `plainTextOf()` 跳过 `photo` 非空的行（归档纸循环与当前纸循环同一处理；归档纸分隔行保留，与照片行无关）；② `removePermanently()` 的钩子扩展到全部正文行（含归档纸 `sheets`）的 `photo` 路径，逐一调 `deletePhotoFile` 删文件；③ `save` / `load` 不动（JSON 自动带新字段）。理由：`.txt` 是导出与搜索的同源，照片行不再留空行。

#### 阶段 I2：打字页（正文批）

- `entry/src/main/ets/components/type26/Parts26.ets`：`FunctionCaps26`（`:368`）加第七键＋`onPhoto` 回调；七键宽度分配：原 216×xk 六键等分，改为七键等分，算法与六键同口径。
- `entry/src/main/ets/pages/Index.ets`：① `stageFuncRow()` 接线：第七键的 `onPhoto` 回调指向正文照片插入流程；② 功能行照片按钮的显式链：点按钮 → `Index` 立即快照 `cursor.line`（重入 guard 复用 `importBusy` 同款形态，连点不开两个 picker）→ 调 `FileHelper.pickImage` 打开系统选图 → 用户取消直接返回，不动任何状态 → 选到图后调 `FileHelper.copyToSandbox(ctx, uri, 'photo')` 拷进沙箱 `photo` 子目录 → 拷入后 `stat`，单张超 10 MB 则删拷贝＋错误行提示（复用 `errKind` 形态），不插行 → 调 `DocModel.insertPhotoLine(新路径)`，按快照行插入（快照行已不存在时回落到文档末尾并记日志）→ 调 `Index.syncRows()` 重建 `PaperRow[]` → 调 `flushSave()` 落盘（B3 修好后才不会跳过保存）→ 落盘后回读校验（`save` 后 `load` 该文档，比对 `photo` 字段；不一致则界面状态回退＋错误行提示）；③ `syncRows()` 拼行时带上 `photo: lines[i].photo`；④ `sheetHasContent` 判定加 `photo` 非空即有内容；⑤ 换纸归档重建行时带上 `photo: curLines[ai].photo`；⑥ `rewrapOverwideLines`：跳过照片行、不终止扫描，分行永不带 `photo`；⑦ 几何函数改累积计算：`paperCursorY26`、`recalcPaperHeight`、`paperCursorYVp`、`maxRows` 计算点从 `line × lineHeightVp` 改为累积行高前缀和 `paperOffsetY(line)`（`rowHeightVp(i)`：照片行 `N × lineHeightVp`，文字行 `1 × lineHeightVp`，N 见 A2）；⑧ `backspace` 返回的 `EditOutcome.removedPhoto` 非空时，`Index` 调 `DocStore.deletePhotoFile(该路径)` 删文件。理由：插入入口在打字页，离光标最近。
- `entry/src/main/ets/ui/PaperSheet.ets`：`PaperRow` 契约加可选 `photo?: string`。理由：行契约是模型到视图的通道，照片路径由此进渲染。
- `entry/src/main/ets/components/type26/`（`PaperPanel26`，`Parts26.ets:641` 附近）：行渲染分支加照片行——`photo` 非空时渲染 Image 块（`Image('file://' + photo)`，宽与纸面一致，按 A2 的行高定高，圆角 8），不参与文字编辑；文字行渲染不变；光标在照片行时 `followCursor` 锚定不变（行首），`active` 行的光标画在行首。理由：打字页正文真正渲染处。
- `entry/src/main/ets/services/FileHelper.ets`：无改动（除封面批已做的目标名唯一性）。理由：`pickImage` 与 `copyToSandbox` 已有，纸纹导入已验证。

#### 阶段 I3：文档视图正文（正文批）

- `entry/src/main/ets/components/DocumentViewPage.ets`（同一文件，第二处）：① 新增 `@State docLines: DocLine[]`，`load()` 里与 `lines` 同步填，展平顺序与 `displayLinesOf` 一致（归档纸在前、当前纸在后）；② `paperBodyTablet` / `paperBodyPhone` 改按 `docLines` 渲染（按行渲染的 Column：文字行走 Text，照片行走 Image 块，顺序与 `docLines` 一致）；③ `displayLinesOf`、`bodyText`、标题推导随之改；`lines: string[]` 保留。理由：文档视图正文现在是整篇一个 Text，照片行塞不进去，必须改结构；`lines: string[]` 装不下照片行。
- 导出提示扩展：`ExportService` 的导出提示 N 计封面＋全部照片行（封面批只计封面一张）。

#### 阶段 I4：导出（正文批）

- `entry/src/main/ets/components/ExportTemplate.ets`：`bodyLines()` 过滤 `photo` 行。注：仓库里只有一份 `components/ExportTemplate.ets`（评审包里的 ExportTemplate2.ets 是 Kit 本地复本）。
- `entry/src/main/ets/components/ExportPage.ets`：`previewOf()` / `previewForRange()`（`:225/284`）在拼 `ExportLine` 时跳过 `photo` 非空的行；`pageLines` 在 `:882` 以 `sheetLines: this.pageLines` 传给 `ExportTemplate`。`buildPdf` 因 .txt 已无照片空行（阶段 I1 的 `plainTextOf`），无需改动，实施时核对。
- 理由：照片行不再占导出模板的空白行与名额；v1 导出仍不含照片，用户已在导出入口得到提示。

#### 阶段 I5：不动的部分（正文批，写进任务书防越界）

- `entry/src/main/ets/services/ExportService.ets` 除阶段 I4 两处外不动；`DossierPage.ets`、列表卡片不动，不改缩略图。
- 列表缩略图：`previewFromJson` 取前 3 行非空文本，照片行自动跳过，无需改动。
- `entry/src/main/ets/components/FunctionRow.ets`：不动——它是死导入，与本批无关。
- `components/PaperSheet.ets`（及其 import 的 `PaperDataSource`）、`PaperStage.ets`：不动——在打字页未被实例化，与本批无关；实施时全仓确认有无其他调用方。
- 纸纹、色带逻辑：不动（除 `rewrapOverwideLines` 与几何函数在阶段 I2 点名的改动）。

#### 阶段 I6：测试与验真（正文批）

- `entry/src/test/LocalUnit.test.ets`：加单测，每条一个断言，与语义清单一一对应——`insertPhotoLine` 后行数加一，新增行为照片行且 `text` 为空，光标在该行 offset 0；照片行上打字落在新行；照片行上回车在照片行后插空文字行，光标进新行；退格第一次只选中/高亮照片行，第二次删行；行首退格第一次选中上一照片行，第二次删除；`toPlainText` 跳过照片行；`charCount` / `title` 不受照片行影响；列表缩略图跳过照片行；归档纸带走照片行；照片行之后再插照片行；仅照片行文档 `isEmpty()` 为 false、`flushSave` 会落盘；老文档 JSON（无照片字段）构造后按无照片处理。文件系统删文件那步本地单测覆盖不到，留真机验。
- 任务书加 bot 自验：双机实拍——打字页插照片行；照片行上下打字后，照片行两侧文字行的文字与行号与插入前一致，无文字丢失、无行错位；退格删照片行（两步）；换图后旧文件已删（验法：`fileIo.accessSync` 查 `imports/photo` 下旧路径不存在）；删文档后照片文件已清（验法同）；回收站恢复后照片还在；仅照片行文档重启后仍在；换纸后照片行仍在；照片文件丢失时视图按无照片显示，不崩；同一文档插照片前后，光标行、纸顶、纸高逐项核对（A2 几何对照）；构建成功；单测全绿零新增失败。
- `docs/evidence/audit/`：REPORT 随分支提交，写清每张截图编号，并核对照片文件字节数与落盘时记录的值一致、已删路径在沙箱中不存在（`fileIo.accessSync`）。
- `docs/designs/photo-insert-cover-and-inline.md`：本设计稿批复后落仓（任务书注明）。

#### 验收（正文批，做到什么算过，每条写明验法）

- 打字页能在光标所在行之后插照片行，照片行上下打字、换行、退格都按「照片行语义」走。验法：双机实拍——插照片行后，照片行两侧文字行的文字与行号与插入前一致，无文字丢失、无行错位；照片行上打字落在新行；照片行上回车插空文字行；退格两步删除。
- 换图后旧文件删了，删照片行、删文档后照片文件清了，回收站恢复后照片还在。验法：`fileIo.accessSync` 查 `imports/photo` 下对应路径不存在（删后）／存在（回收站内、恢复后）。
- 仅照片行文档重启后仍在；换纸后照片行仍在。验法：真机重启后打开文档核对；换纸后检查归档纸含照片行。
- 老文档打开无照片、无报错；照片文件丢了（手动删沙箱）时视图按无照片显示，不崩。验法：双机实拍。
- 纯文本导出不含照片空行；图片/PDF 导出与改前一致（不含照片）。验法：同一文档改前改后各导一份，内容一致；导出前弹含照片提示，用户确认后继续。
- 同一文档插照片前后，光标行、纸顶、纸高逐项核对一致（A2 几何对照）。验法：bot 自验前后截图对照。
- 构建成功，单测全绿。

## 五、Risks & Limits

- **孤儿文件增长**：拷贝成功但保存失败、换图中断等路径都会留无主文件。缓解：A1 的启动清扫（应用启动时一次全库扫描）；`deletePhotoFile` 删失败只记日志不阻断，不制造新孤儿以外的残留。残留风险：清扫只在启动时跑一次，运行中产生的孤儿到下次启动才清。
- **大图内存**：原图直拷、全分辨率渲染。缓解：单张 ≤ 10 MB 上限（超限拒收）；照片行显示高上限 8× 行高；封面照片定高 120vp 裁剪显示。v1 不做入库转码/降采样，记为后续。
- **导出丢内容**：v1 导出不含照片，导出件与屏上所见不一致。缓解：导出前提示「本文档含 N 张照片，导出不包含照片」，用户确认后继续。PNG 导出复用按行渲染器作为后续立项的第一选项。
- **.txt 口径分裂**：`toPlainText()` 与 `DocStore.plainTextOf()` 是两套独立实现。缓解：B5 统一到 `plainTextOf`（.txt 唯一写入点）；`toPlainText` 保留模型层规则，实施时全仓复核调用方，无调用方则删掉该步，不留两套口径。
- **换纸丢照片**：`isEmpty()` 与归档拷贝原先只看文字。缓解：B4 已修（`sheetHasContent` 计入照片行，归档拷贝带 `photo`）；单测与真机检查覆盖仅照片行文档与换纸后照片行。
- **几何改动风险（A2）**：累积行高改动光标 Y、纸顶、纸高、`maxRows` 与滚动锚定，是本批最具侵入性的改动。缓解：bot 自验前后截图对照（同一文档插照片前后逐项核对）；退路是照片行固定 3× 行高（仍走累积表，不另开方案）。
- **保存失败无反馈**：`DocStore.save()` 恒返回 id，失败只记日志。缓解：M10 回读校验（`save` 后 `load` 比对 `photo` 字段，不一致则界面状态回退＋错误行提示）；让 `save()` 失败可检测的改造记为后续。
- **文件名碰撞**：`Date.now()` 同一毫秒内同名两次选图会碰撞。缓解：A1 的目标名加 4 位随机 hex，已存在则重试新后缀。
- **旧文档兼容**：旧 JSON 无新字段时仍能读入，新字段缺省即无照片；读盘归一化把损坏数据（`text` 与 `photo` 同行）按照片行处理。
