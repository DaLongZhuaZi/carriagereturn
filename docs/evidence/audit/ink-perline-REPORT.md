# REPORT：墨色系统批（ink/per-line-ribbon）

- 日期：2026-12-01（2026-11-30 开工）
- 分支：`ink/per-line-ribbon`，基底 `main` @ `663ad95`（开工核对 HEAD=663ad95；
  本地 main 已前进到 `43f33ae` 的顶盖优化批，**本批不合 main**）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\ink-perline`
- 任务：① 打字页逐行墨色；② 导出按行带色；③ 老文字版 PDF 颜色能力核查。
  红线：顶盖换色状态按 663ad95 不动；结构与尺寸不动；字体不动；只推分支不合 main。
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做。
  验收以截图为准（AGENTS「识屏验收铁律」），hilog/dump/脚本日志只作辅助。

完成情况：打字页逐行墨色（双机三色实拍 + 像素验收）、导出预览与图片导出逐行带色
（墨色开三色 / 关全黑，导出 PNG 拉回验色）、8 张门图中间态（最终构建 vs 基底实拍四区
**0.00%/max0**）、单测 **179/170/9 零新增**、构建成功、文字版 PDF 结论落档；已推远端并核对 HEAD（见 §12）。

---

## 1. 交付范围

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/Parts26.ets` | 改 | `PaperPanel26` 收 `PaperRow[]`（含行 ribbon），正文逐行 `findRibbon` 上色；删单色 `textColor` |
| `entry/src/main/ets/components/type26/Carriage26.ets` | 改 | 透传 `rows: PaperRow[]`，删单色 `textColor` |
| `entry/src/main/ets/pages/Index.ets` | 改 | 纸面改传 `rows: this.rows`；`docLineTexts()` 退役（计数器行数改 `rows.length`）；冷启动回填拨片 `ribbon/inkColor` |
| `entry/src/main/ets/model/DocModelCore.ets` | 改 | `insertText` 在空行落首字时采用当前 `meta.ribbon`（非空行绝不改色） |
| `entry/src/main/ets/model/ExportCore.ets` | 改 | 新增纯类型 `ExportLine { text, ribbon }`（零 import，node 单测可直接加载） |
| `entry/src/main/ets/components/ExportPage.ets` | 改 | `groupsOf`/`PagePlan`/`pageLines` 带 ribbon；TXT 导出映射回 `string[]`；`templateInk` 取文档当前色带；预览逐行上色；`inkPerLine` 接线 |
| `entry/src/main/ets/components/ExportTemplate.ets` | 改 | `sheetLines: ExportLine[]`；正文 `ForEach` 逐行 `findRibbon` 上色；`inkPerLine=false` 全黑 |
| `tools/_ink_perline_dev.py` | 新 | 双机取证脚本（before/after/门图/导出） |
| `tools/_ink_perline_px.py` | 新 | 像素验收脚本（打字页三色 / 旧行不变 / 导出 PNG） |
| `ink-perline-progress.md` | 新 | 阶段 1 量测与方案、阶段收口 |
| `docs/shots/4352–4389_ink_perline_*.png` | 新 ×38 | 双机实拍、导出预览、最终构建门图 |
| `docs/evidence/ink-perline-*`、`docs/evidence/audit/ink-perline-*` | 新 | 状态 JSON／hilog／像素／门图／单测证据 |

未改：`TopCover26`/色带件/顶盖资产、字体、字号、行高、纸宽/边距、页面结构与尺寸、
`ExportService` 文字版 PDF 路径。

---

## 2. 阶段 2：打字页逐行墨色

### 2.1 实现

- `PaperPanel26` 的正文由 `lines: string[]` + 单 `textColor` 改为 `rows: PaperRow[]`，
  每行 `fontColor = findRibbon(ribbonKindOf(row.ribbon)).inkColor`（未知色带回落黑）。
  `Carriage26` 同步透传；`Index.stagePaper()` 传 `rows: this.rows`（`syncRows()` 早已把
  `DocLine.ribbon` 带进 `PaperRow`）。
- **切拨片只影响后续落字**：`newline()` 新行取 `meta.ribbon`（既有行为）；本次补
  `insertText` 空行落首字时采用 `meta.ribbon`——空行无可见文字，不改任何已有落字。
  非空行永不因换色带改色（墨色以行为单位，见 §10 已知限制）。
- **冷启动回填**：`restoreLastDocument` 读回 `meta.ribbon` → `this.ribbon/inkColor`，
  修「拨片显示黑、后续新行却按文档上次色带落色」的不一致（`loadDocument` 原有同款回填）。
- 字体、字号、行高、纸宽/边距、光标、顶盖与色带件外观、页面结构均未动。

### 2.2 双机实拍（逐行三色）

流程（每机 `bm clean` 冷启 → 空纸）：敲 `ABC`（黑）→ 拨片切蓝（首次换色带会弹「色带一新」
成就弹窗，脚本自动点「知道了」）→ 回车 → 敲 `DEF`（蓝）→ 拨片切红 → 回车 → 敲 `GHI`（红）。

| 截图号 | 文件 | 内容 |
|---|---|---|
| 4352 | `4352_ink_perline_tablet_black_line.png` | 平板：首行 abc（黑） |
| 4353 | `4353_ink_perline_tablet_after_blue_switch.png` | 平板：切蓝后（旧行应不变） |
| 4354 | `4354_ink_perline_tablet_blue_line.png` | 平板：abc 黑 + def 蓝 |
| 4355 | `4355_ink_perline_tablet_red_line.png` | 平板：abc 黑 / def 蓝 / ghi 红 |
| 4356/4357 | `..._tablet_still_a/b.png` | 平板 A/B 静止连拍 |
| 4358–4361 | `4358–4361_ink_perline_phone_*.png` | 手机同序列（黑/切蓝/蓝/红） |
| 4362/4363 | `..._phone_still_a/b.png` | 手机 A/B 静止连拍 |

Before 证据（基底 663ad95 构建，同序列，存 `docs/evidence/ink-perline-before-<dev>-3893/3894/3895-*.png`）：
基底整纸单色，切蓝后旧行会整行变蓝——用于对照本批修复效果。

### 2.3 像素验收（`docs/evidence/audit/ink-perline-pixels.txt`）

行内墨色口径：行 bbox 左侧 200–260px 内、亮度 <100 像素均值（近似抗锯齿后的墨色）。

| 行 | 平板 after | 手机 after |
|---|---|---|
| abc（黑） | (44.6, 36.7, 28.3) | (43.4, 36.2, 25.8) |
| def（蓝） | (48.5, 62.7, 101.0) | (52.0, 61.2, 91.9) |
| ghi（红） | (141.6, 56.0, 44.7) | (129.5, 56.8, 46.1) |

- **旧行不变**：切蓝前后首行区域 diff——本批平板 max 3 / 超阈 0 px（50456 px）、手机 max 0 / 0 px
  （29678 px）；基底同序列平板 max 138 / 779 px、手机 max 127 / 760 px（整行变色）。
- A/B 静止连拍四区 0.00%/max0（`ink-perline-gate.txt`）。

---

## 3. 阶段 3：导出按行带色

### 3.1 实现

- `ExportCore.ExportLine { text, ribbon }`（零 import）；`ExportPage.groupsOf` 返回
  `ExportLine[][]`，`PagePlan.lines`、`pageLines` 全部带 ribbon；TXT 导出经
  `textsOf`/`textGroupsOf` 映射回 `string[]`（纯文本不带色）。
- `ExportTemplate.sheetLines: ExportLine[]`；正文改 `ForEach` 逐行 `Text`，
  `fontColor = findRibbon(line.ribbon)`；缺省回落读文档前 13 行也带 ribbon。
- `templateInk()`：墨色开关开 → 文档当前色带（`meta.ribbon`，整卷宗取首篇，缺省黑）；
  关 → `#000000`，同时 `inkPerLine=false` ⇒ 标题与正文全黑。
- 导出页预览：`previewText` 改为 `previewLines: ExportLine[]`，逐行上色（当前纸/整篇取
  对应纸行 ribbon；整卷宗摘要行取各篇 meta.ribbon，脚注行黑）。预览不跟随自定义开关
  （与第 13 批口径一致）。
- 文字版 PDF 路径未改（见 §8）。

### 3.2 双机导出预览

| 截图号 | 文件 | 内容 |
|---|---|---|
| 4372 | `4372_ink_perline_tablet_export_preview_doc.png` | 平板导出页（整篇）预览：abc 黑 / def 蓝 / ghi 红 + 「共 1 纸」 |
| 4373 | `4373_ink_perline_tablet_export_preview_paper.png` | 平板切「当前纸」后预览 |
| 4374/4376 | `4374/4376_..._tablet_export_share_panel_ink_on/off.png` | 平板分享面板（墨色开/关） |
| 4377 | `4377_ink_perline_phone_export_preview_doc.png` | 手机导出页（整篇）预览：三行三色 |
| 4378 | `4378_ink_perline_phone_export_preview_paper.png` | 手机切「当前纸」后预览 |
| 4379/4381 | `4379/4381_..._phone_export_share_panel_ink_on/off.png` | 手机分享面板（墨色开/关） |

### 3.3 图片导出物验色（导出 PNG 拉回）

导出走「当前纸 + 图片 + 分享」，从沙箱 `files/export-tmp/` 拉回模板 PNG
（`docs/evidence/ink-perline-export-<dev>-ink_on.png` / `-ink_off.png`）：

| 项 | 平板 ink_on（2565×3420） | 手机 ink_on（3645×4860） |
|---|---|---|
| line1（黑） | (40.6, 40.0, 38.4) | (36.0, 35.6, 34.6) |
| line2（蓝） | (42.7, 69.5, 126.7) | (40.8, 67.9, 126.0) |
| line3（红） | (164.5, 54.5, 42.3) | (164.3, 54.0, 41.9) |
| 标题（文档当前色带=红） | (163.3, 51.7, 39.7) | (163.2, 51.5, 39.5) |
| **ink_off 三行 + 标题** | ≤ (20.0, 19.2, 17.3)（全黑） | ≤ (15.1, 14.4, 13.0)（全黑） |

hilog 回执：`export out fmt=image range=paper bytes=` 平板 1197581（开）/1197850（关）、
手机 2012740（开）/2013107（关）。

---

## 4. 门图中间态

### 4.1 最终构建空纸门图（4382–4389）

双机四机型、空纸、Courier Prime、灯开；切机经主题页胶囊。

| 设备/机型 | 截图号 |
|---|---|
| 平板 1920s/1930s/1950s/1960s | 4382 / 4383 / 4384 / 4385 |
| 手机 1920s/1930s/1950s/1960s | 4386 / 4387 / 4388 / 4389 |

### 4.2 比对结果（`docs/evidence/audit/ink-perline-gate-final.txt`）

- **最终构建 vs 阶段 2 构建（4364–4371）**：八组四区全部 **0.00% / max 0**——阶段 3 未动打字页。
- **最终构建 vs 顶盖按机型换色批实拍（4340/4342–4344、4346/4348–4350）**：八组四区全部
  **0.00% / max 0**——本批空纸门图状态与基底构建逐像素一致。
- **最终构建 vs 现行 8 张基线**：差异全部是 **663ad95 顶盖按机型换色既有中间态**
  （非本批引入）。1920s 平板 frame_left/mid/right = 8.14/28.31/5.98%、keyboard 0.00%；
  1920s 手机 = 12.49/41.51/11.98%、keyboard 0.18%——与 `topcover-recolor-gate.txt` 同数；
  其余三机差异同属顶盖换色（数字见 gate-final）。**未重拍基线**（本批无正当像素变更）。
- 门图四区均在纸面之下（纸底平板 y≈896px / 手机 y≈1029px，四区上沿 0.40H），纸面文字
  变化不进入四区；空纸无文字，故本批对四区零影响，实测亦为 0.00%。

---

## 5. 单测

`node --experimental-strip-types --test tools/tests/*.mjs`：

- 阶段 2：**179 tests / 170 pass / 9 fail**（`ink-perline-tests-phase2.txt`）；
- 阶段 3：**179 tests / 170 pass / 9 fail**（`ink-perline-tests-phase3.txt`）；
- 9 个失败与基线逐条同名（arch-single-drive-p20、frame-clock-p17、gpu-crash-fix、knob-static、
  customize 字号×2、CustomizePage、stats-static 每日目标、guide-keys anchorId）→ **零新增**。
- 既有静态断言全部保留：`this.inkColor`、`this.sheetLines.length > 0`、
  `docStore.load(this.docId)`、`EXPORT_BODY_LINES`、`sheetLines: this.pageLines`。

---

## 6. 构建

| 项 | 结果 |
|---|---|
| 构建 | `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap` → **BUILD SUCCESSFUL**，0 ERROR |
| 环境 | `DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`；首次 `ohpm install --all` |
| 警告 | 均为既有（2in1 API、`create` deprecated、`document_view__body` 重复 id），本批未新增 |
| HAP | **140,052,383 B**（基底构建 140,036,918 B → +15,465 B） |
| 安装 | 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 均 `install bundle successfully` |

---

## 7. 截图编号说明

任务书要求「截图编号接着 3893 往后」，但 `docs/shots/` 的 3893–4351 已被既有批次证据占用
（3893–3899 为 v5 批次，4351 为顶盖换色批最后一图）。为避免覆盖既有证据，本批从 **4352**
起编号（4352–4389）。before 对照图另存 `docs/evidence/ink-perline-before-*`，不占 shots 编号。

---

## 8. 老文字版 PDF 颜色结论

- **能力**：`pdfService.TextStyle` 支持颜色——`textColor?: number`，取值 0x000000–0xFFFFFF，
  默认 0x000000，since 5.0.0(12)（`G:\DevEco Studio 26\DevEco Studio\sdk\default\hms\ets\api\@hms.officeservice.pdfservice.d.ts:3068`）。
- **本批不改文字版路径**，理由：
  1. 主路径 PDF 是「模板 PNG 铺 A4」（`buildPdfFromImage(s)`），已随模板逐行带色；
  2. 文字版 `buildPdf` 只在模板渲染失败时兜底，正常设备不可达，无法真机验证通道序；
  3. SDK 注释示例写「0xFF0000 为蓝、0x0000FF 为红」（疑似 BGR 口径），与常规 RGB 相反，
     未经验证接线有蓝/红互换风险。
- **影响**：若模板失败走文字版兜底，PDF 仍为单色黑（与本批之前一致，**非回归**）；
  主路径导出物已逐行带色（§3.3 实测）。

---

## 9. 已知限制与注意事项

1. **行级粒度**：同一行内切色带不会改该行已有着色（模型只存行级 `DocLine.ribbon`）；
   切拨片后继续在同一行打字，整行仍用建行/首字时的色带；新行才取新色带。
   空行（无可见文字）落首字时跟随当前色带，避免「先切拨片再落第一个字仍是旧色」。
2. **标题色**：导出模板标题取 `templateInk()`＝文档当前色带（任务口径），故当前色带为蓝/红时
   标题随之为蓝/红；墨色开关关时标题与正文全黑。日期/页码仍用既有 `INK_SOFT` 灰。
3. **预览不跟自定义开关**：导出页预览跟文档色带，但不随「墨色」等开关变化（与第 13 批
   「预览不跟随自定义开关」口径一致）；导出物按开关生效。
4. **整卷宗预览摘要行**：每篇取该篇 `meta.ribbon` 上色，脚注「共 N 篇」为黑。
5. **文字版 PDF 兜底单色**：见 §8。
6. **真机取证**：三色行墨色为截图抗锯齿后均值，非纯色值；判据是相对区分度与旧行 0 差异。
7. **截图编号**：见 §7（4352 起，非任务书的 3893）。

---

## 10. 复现命令

```powershell
$env:DEVECO_SDK_HOME='G:\DevEco Studio 26\DevEco Studio\sdk'
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
hdc -t 192.168.5.133:42355 install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc -t 2UCUT24724009680 install -r entry/build/default/outputs/default/entry-default-signed.hap

# 打字页 before/after（before 需先装 663ad95 构建）
python -I tools/_ink_perline_dev.py before tablet
python -I tools/_ink_perline_dev.py before phone
python -I tools/_ink_perline_dev.py after tablet 4352
python -I tools/_ink_perline_dev.py after phone 4358

# 门图（四机型空纸）与导出验收
python -I tools/_ink_perline_dev.py gateafter tablet 4382
python -I tools/_ink_perline_dev.py gateafter phone 4386
python -I tools/_ink_perline_dev.py export tablet 4372
python -I tools/_ink_perline_dev.py export phone 4377

# 像素 / 门图 / 单测
python -I tools/_ink_perline_px.py > docs/evidence/audit/ink-perline-pixels.txt
python tools/gate-compare.py docs/shots/4382_ink_perline_tablet_1920s_gate.png docs/shots/4364_ink_perline_tablet_1920s_gate.png
node --experimental-strip-types --test tools/tests/*.mjs
```

---

## 11. 本批提交

- `3c8c5ee` 阶段 1：现状量测与实现方案
- `83122e5` 阶段 2：打字页逐行墨色 + 双机实拍/像素/门图中间态
- `520f53b` 阶段 3：导出按行带色 + 文字版 PDF 颜色核查 + 最终构建门图/单测
- 本报告与推送回执：见后续提交

---

## 12. 推送回执

- 远端分支：`ink/per-line-ribbon`（**不合 main**）。
- 首次推送后 `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/ink/per-line-ribbon`：
  远端 `object.sha` = `8ca4b5a9c1ae14574514575fc87fb2263dc8149a`（阶段 4 REPORT 提交 `8ca4b5a`），
  与当时本地 HEAD 逐字一致（**MATCH**）。
- 本回执提交推送后再次 `gh api` 复核：远端 HEAD 与本回执提交（本地 HEAD）一致（**MATCH**）。
- 复核命令：`gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/ink/per-line-ribbon --jq '.object.sha'`。
- **回执补记**：回执提交 `46da58c` 推送后复核，`gh api` → `46da58c5b9ea3369ba367caeead58bb28fc1d23b`，
  与当时本地 HEAD 一致（**MATCH**）；推送与回执两次 `gh api` 均 MATCH。本补记提交只改本节文字。
