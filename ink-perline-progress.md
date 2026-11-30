# 墨色系统批 · 进度与方案（ink/per-line-ribbon）

- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\ink-perline`
- 分支：`ink/per-line-ribbon`，基底 `main` @ `663ad95`（开工核对 HEAD=663ad95；本地 main 已前进到
  `43f33ae` 的顶盖优化批，**本批不合并 main**，顶盖换色状态按 663ad95 保持不动）
- 日期：2026-11-30
- 任务：打字页逐行墨色 + 导出按行带色 + 老文字版 PDF 颜色核查；四阶段各一次本地提交；
  最后推远端分支、`gh api` 回执、不合 main。

---

## 1. 现状量测（开工时逐文件读码确认）

### 1.1 数据模型（逐行色带已有，渲染与导出未用）

| 事实 | 位置 |
|---|---|
| `DocLine { text, ribbon }`；`DocMeta.ribbon` 为当前选中色带 | `entry/src/main/ets/model/DocModel.ets:65-68,71-82` |
| 换行新行取 `meta.ribbon`（后续落字跟当前拨片） | `model/DocModelCore.ets:217` |
| `insertText` 不改行色带（同一行内换色不落字级） | `model/DocModelCore.ets:138-156` |
| 超宽重排拆出的尾行沿用源行 ribbon | `pages/Index.ets:3126` |
| `PaperRow { line, text, ribbon, active }` 契约已含 ribbon | `entry/src/main/ets/ui/PaperSheet.ets:15-23` |
| `syncRows()` 已把每行 ribbon 带进 PaperRow | `pages/Index.ets:4646-4655` |

### 1.2 打字页（单色渲染，需改）

| 事实 | 位置 |
|---|---|
| `docLineTexts()` 把 PaperRow[] 压成 `string[]`（丢 ribbon） | `pages/Index.ets:2994-3001` |
| 纸面只传 `lines: docLineTexts()` + `textColor: this.inkColor`（单色） | `pages/Index.ets:4954,4963` |
| `Carriage26` 透传 `lines: string[]` / `textColor: string` | `components/type26/Carriage26.ets:55,62,211,218` |
| `PaperPanel26` 每行 `Text(line).fontColor(this.textColor)`（全部同色） | `components/type26/Parts26.ets:632,639,754-764` |
| 拨片切换 `applyRibbon`：只改 `ribbon/inkColor/meta.ribbon`，整纸立刻变色 | `pages/Index.ets:2601-2612` |
| 冷启动 `restoreLastDocument` 恢复文档但不回填 `this.ribbon/inkColor` | `pages/Index.ets:4623-4644`（`loadDocument` 会回填：4672） |
| 色带色板：黑 `#1a1a1a` / 蓝 `#24407c` / 红 `#a33327`，`findRibbon` 未知回落黑 | `model/MachineCatalog.ets:318-320,401-408` |

### 1.3 导出（整页单色，需改）

| 事实 | 位置 |
|---|---|
| `groupsOf` 只取 `line.text`（`string[][]`） | `components/ExportPage.ets:368-386` |
| `PagePlan.lines: string[]`；`pageLines: string[]` | `ExportPage.ets:91-99,174` |
| `templateInk()` 固定 `#2a231d`；墨色开关关 `#000000` | `ExportPage.ets:45-47,332-335` |
| 模板整页只收一个 `@Prop inkColor`，正文单 Text | `components/ExportTemplate.ets:55,75-92,138-143` |
| 预览单 Text 写死 `#1a1a1a` | `ExportPage.ets:1172` |
| 文字版 PDF `buildPdf` 从 `.txt` 读纯文本，无颜色 | `services/ExportService.ets:235-293` |
| 主路径 PDF＝模板 PNG 铺 A4（随模板带色） | `ExportService.ets:94-211`；`ExportPage.ets:716-782` |

### 1.4 老文字版 PDF 颜色能力（SDK 查证）

- `pdfService.TextStyle` **支持颜色**：`textColor?: number`，0x000000–0xFFFFFF，默认 0x000000，
  since 5.0.0(12)（`G:\DevEco Studio 26\DevEco Studio\sdk\default\hms\ets\api\@hms.officeservice.pdfservice.d.ts:3068`）。
- SDK 注释示例写的是「0xFF0000 为蓝、0x0000FF 为红」（疑似 BGR 口径），与常规 RGB 相反，
  真机不可达路径无法验证通道序 ⇒ 本批**不改**文字版 PDF，只在 REPORT 写结论与影响（见 §3.3）。

### 1.5 基线口径

- 门图四区：keyboard（y 0.62–0.98）／frame_left／mid／right（y 0.40–0.62），阈值 30；
  1920s 平板 `docs/shots/3578_1920s_gate_tablet.png`、手机 `3579_1920s_gate_phone.png`；
  另三机 1084–1086／1017–1019。门图前置：空纸、Courier Prime、灯开、App 前台。
- 单测：`node --experimental-strip-types --test tools/tests/*.mjs`，基线 **179 tests / 170 pass / 9 fail**（零新增失败）。

---

## 2. 阶段 2 方案：打字页逐行墨色

1. **渲染链路换行对象**：`PaperPanel26` 的 `lines: string[]` 改为 `rows: PaperRow[]`；
   每行 `fontColor` 由该行 `ribbon` 经 `findRibbon` 取色（与 `components/PaperSheet.ets`
   既有 `inkColorOf(row)` 同口径，未知值回落黑）。`Carriage26` 同步透传 `rows`，删单色 `textColor`。
   `Index.stagePaper()` 改传 `rows: this.rows`（`rows` 已在 `syncRows()` 带 ribbon）；
   `docLineTexts()` 退役，计数器行数改用 `this.rows.length`。
2. **切拨片只影响后续落字**：`DocModel.insertText` 在「该行为空」时把行 ribbon 记为
   `meta.ribbon`（空行无可见文字，不改已有落字）；`newline()` 已取 `meta.ribbon`。
   非空行永不因换色带改色（行级粒度，REPORT 记为已知限制）。
3. **冷启动拨片状态回填**：`restoreLastDocument` 读回 `meta.ribbon` → `this.ribbon/inkColor`，
   避免「拨片显示黑、后续新行却是文档上次的色」的不一致（`loadDocument` 已有同款回填）。
4. **不动**：字体、字号、行高、纸宽/边距、光标、顶盖与色带件外观、页面结构尺寸。

## 3. 阶段 3 方案：导出按行带色

### 3.1 数据与模板

- `model/ExportCore.ets` 新增纯类型 `ExportLine { text: string; ribbon: string }`（无 import，保持 node 可测）。
- `ExportPage.groupsOf` 返回 `ExportLine[][]`（归档纸＋当前纸）；`PagePlan.lines`、
  `pageLines` 全部带 ribbon；TXT 导出路径把 `ExportLine[]` 映射回 `string[]`（纯文本不带色）。
- `ExportTemplate.sheetLines: ExportLine[]`；正文改 `ForEach` 逐行 `Text`，
  `fontColor = findRibbon(line.ribbon).inkColor`（`inkPerLine` 为真时）；标题仍用 `inkColor`。
- `templateInk()`：墨色开关开 → 取文档 `meta.ribbon` 的 `findRibbon` 色（缺省黑）；
  关 → `#000000`，且 `inkPerLine=false` ⇒ 全黑。文档当前色带作缺省符合任务口径。
- 预览：`previewText: string` 改为 `previewLines: ExportLine[]`，逐行 `Text` 上色
  （当前纸/整篇取对应纸行 ribbon；整卷宗摘要行取各篇 meta.ribbon，脚注行黑）。

### 3.2 文字版 PDF

- 结论：`TextStyle.textColor` 支持颜色，但文字版是模板失败兜底路径、设备不可达且 SDK 注释通道序
  疑似 BGR ⇒ 本批不改，REPORT 写明「支持但未接线，影响仅限兜底路径，主路径图片版 PDF 已随模板带色」。

### 3.3 单测

- 不新增用例，保持基线 179/170/9；改后跑全套件，确认 9 个既有失败逐条同名、零新增。
- 既有静态断言（`this.inkColor`、`this.sheetLines.length > 0`、`docStore.load(this.docId)`、
  `EXPORT_BODY_LINES`、`sheetLines: this.pageLines`）全部保留。

## 4. 取证计划

| 项 | 做法 |
|---|---|
| 构建 | `ohpm install --all` → hvigorw `assembleHap`（DevEco 26，`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`） |
| 装机 | 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680`，`hdc install -r` |
| 阶段 2 实拍 | 双机：黑行→切蓝→新行→切红→新行；截图存 `docs/shots/`（编号 3893 起）；像素采样三行墨色；A/B 证明旧行不随拨片变色 |
| 门图 | 双机四机型空纸中间态（灯开、Courier Prime）；与 3578/3579、1084–1086、1017–1019 比对；差异只允许是 663ad95 顶盖换色既有状态差，A/B 连拍四区 0.00% |
| 阶段 3 实拍 | 双机导出页预览逐行色；图片导出（当前纸）走分享临时文件拉回 PNG 验色；hilog `export out` 字节数 |
| 单测 | `node --experimental-strip-types --test tools/tests/*.mjs` → 179/170/9 零新增 |
| 回执 | 推 `ink/per-line-ribbon`，`gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/ink/per-line-ribbon` 核对 HEAD |

## 5. 风险与边界

- 行级粒度：同一行内换色带不会改该行已有着色（模型只存行级 ribbon），REPORT 记为已知限制。
- 导出模板/预览逐行 `Text` 替代单 Text：行高、字号、版式常量不变；像素版式单测照跑。
- 门图基线是 663ad95 之前的功能行改排状态；663ad95 顶盖换色已是「中间态」，本批只证明
  「相对 663ad95 无新增差异」，不重拍基线。
- 不改字体、不改结构尺寸、不合 main。

---

## 6. 收口（2026-12-01）

- 阶段 2 完成：打字页逐行墨色（PaperRow[] 逐行 findRibbon）；双机实拍 4352–4363，
  三行黑/蓝/红像素验收；旧行切色带前后 diff max 3/0、超阈 0 px（基底 138/127、779/760 px）。
- 阶段 3 完成：导出 groupsOf/pageLines 带 ribbon，模板逐行上色，templateInk 取文档当前色带，
  墨色关全黑；导出预览 4372/4373、4377/4378；导出 PNG 拉回验色（开三色/关全黑）；
  文字版 PDF 结论：TextStyle 支持 textColor，但兜底路径不可达且通道序未验，本批不改。
- 最终构建门图 4382–4389：vs 阶段 2 构建、vs 顶盖换色批实拍均四区 0.00%/max0；
  vs 现行基线差异为 663ad95 顶盖换色既有中间态（未重拍基线）。
- 单测 179/170/9 零新增；构建成功 HAP 140,052,383 B。
- 截图编号：3893–4351 已被既有证据占用，本批从 4352 起（REPORT §7 已说明）。
- REPORT：`docs/evidence/audit/ink-perline-REPORT.md`；分支已推远端，不合 main。
