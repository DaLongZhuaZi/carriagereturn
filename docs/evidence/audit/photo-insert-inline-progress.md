# 照片插入 · 正文批 进度

- 分支：`photo-insert-inline`
- 基底：main `032851b`
- 设计稿：`docs/designs/photo-insert-cover-and-inline.md`（源 `C:\Users\13359\cr-photo-insert-inline-v3.md`，v3 为准）
- 任务书：Kit 2026-12-03 照片插入正文批

## 阶段状态

| 阶段 | 内容 | 状态 | 提交 |
|---|---|---|---|
| 0 | 准备：核对 HEAD、设计稿落仓、进度文件 | 完成 | 见本文件所在提交 |
| I1 | 模型与存储 | 完成 | 见「阶段 I1」提交 |
| I2 | 打字页 | 完成 | 见「阶段 I2」提交 |
| I3 | 文档视图正文 | 完成 | 见「阶段 I3」提交 |
| I4 | 导出 | 完成 | 见「阶段 I4」提交 |
| I5 | 不动项核对 | 完成 | 见「阶段 I5」提交 |
| I6 | 双机验真与 REPORT | 完成 | 见「阶段 I6」提交 |

## 阶段 0：准备

- 工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\photo-insert-inline`，
  `git rev-parse HEAD` = `032851b`，与任务书基底一致。
- 设计稿 `docs/designs/photo-insert-cover-and-inline.md` 已在封面批落仓；
  本批复核与源文件 `C:\Users\13359\cr-photo-insert-inline-v3.md` 逐字一致
  （`diff --strip-trailing-cr` 无差异，仅 CRLF/LF 行尾差异）。
- 本进度文件随阶段 0 提交。

## 阶段 I1：模型与存储

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/model/DocModel.ets` | `DocLine` 加可选 `photo?: string`（只存路径，图片字节不进 JSON） |
| `entry/src/main/ets/model/DocModelCore.ets` | `EditOutcome` 加 `removedPhoto?`／`photoSelected?`；加 `insertPhotoLine(photoPath, atLine?)`；`insertText`／`backspace`／`overwriteBack`／`newline` 按照片行语义；两步删除选中态；`isEmpty()` 计照片行；`toPlainText` 跳过照片行；构造时读盘归一化（photo 非空则清 text） |
| `entry/src/main/ets/services/DocStore.ets` | `load()` 归一化＋照片文件存在性检查（只在内存生效，不回写）；`plainTextOf` 跳过照片行（归档纸与当前纸同处理）；`removePermanently` 删封面＋全部行＋归档纸照片文件；`deleteLinePhotos` 辅助 |

### 实现要点

- `insertPhotoLine(photoPath, atLine?)`：在 `atLine`（缺省当前光标行）后插照片行，光标移到 `base+1` offset 0；
  `lineBreak=false`，`ribbon` 取当前 `meta.ribbon`，`shiftBellLines(base+1, 1)`，更新 `meta.updatedAt`。
  `atLine` 供 Index 异步选图按快照行插入；传 -1 时用光标行（光标已在照片行上则连续照片行）。
- 两步删除：第一次退格只选中照片行（`photoSelected=true`、文档不变）；第二次删行并回填 `removedPhoto`。
  文字行行首且上一行是照片行同样先选中；删除后光标按场景落到上一行行尾／当前行行首。
- 在照片行上打字：先在其后新建空文字行，光标进新行再落字，`lineBreak=true`（供 Index 做纸张进给）。
- 在照片行上回车：`newline()` 插入空文字行（text/tail 均为空），无需改模型；Index 侧特殊处理见 I2。
- `isEmpty()`：任一行 `photo` 非空即非空，仅照片行文档会落盘。
- 读盘归一化在 `DocStore.load()`：`photo` 非空→`text=''`；文件不存在→`photo=undefined`（不回写）。
  `DocModel` 构造器同做 text 归一化，保证内存不变量。

### 验证

- 构建：`hvigorw ... assembleHap --no-daemon` → **BUILD SUCCESSFUL in 36 s 577 ms**，0 ERROR（WARN 为既有项）。
- 单测留 I6 统一补。

## 阶段 I2：打字页

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/type26/Parts26.ets` | `FunctionCaps26` 六键改七键等分（`pitchVp` 除 7）；加 `onPhoto`／`photoLabel`；第七键锚点 `function_row__photo`；`PaperPanel26` 照片行渲染分支（Image 块、圆角 8、2vp 金色选中描边） |
| `entry/src/main/ets/ui/PaperSheet.ets` | `PaperRow` 加可选 `photo`／`photoHeightVp`／`photoSelected` |
| `entry/src/main/ets/pages/Index.ets` | 选图插入链；`syncRows` 带 photo；几何改累积行高；换纸归档带 photo；`rewrapOverwideLines` 跳过照片行；退格删文件；照片行回车/打字语义；功能行接线 |
| `entry/src/main/resources/base/element/string.json` | 新增 `photo_button`＝「照片」 |

### 实现要点

- `Index.insertPhotoFromPicker()`：重入 guard（`photoInsertBusy`）→ 快照 `cursor.line` → `FileHelper.pickImage` →
  `copyToSandbox(ctx, uri, 'photo')` → `stat` 超 10 MB 删拷贝＋`photo_error_size` 提示 → `insertPhotoLine(dest, 快照行)`
  （快照行越界回落文末并 `hilog.warn`）→ `syncRows` → `recalcPaperHeight` → `flushSave` → 回读 `load` 比对 photo；
  不一致把内存恢复到插入前 JSON 快照＋`photo_error` 提示。取消/失败不动原状态。
- `photoSpanLines(photo)`：`image.createImageSource` → `getImageInfoSync(0)` 取宽高，按纸面文字区宽算显示高，
  N＝clamp(ceil(H/行高),1,8)；缓存 key 含路径＋行高＋行宽，避免字号/纸宽变化后取旧值。
- A2 累积几何：`rowHeightVp(i)`、`paperOffsetY(line)`、`paperContentHeightVp()`；`paperVisibleTargetVp`、
  `paperScroll26`、`paperCursorY26`、`paperCursorYVp`、`recalcPaperHeight` 的 `paperTopTargetVp`、
  换行 `maxRows` 判定、`advancePaperOneLine` 的 `texOffsetVp` 步进全部改累积行高。
- `syncRows` 为照片行填 `photo`／`photoHeightVp`／`photoSelected`；`PaperPanel26` 照片行不参与文字编辑。
- 换纸：`sheetHasContent` 计 photo；归档拷贝带 `photo`。
- `rewrapOverwideLines`：遇到照片行 `idx++/guard++/continue`，不终止扫描；分行不带 photo。
- 退格：`onDelete`（普通与覆盖两路）取 `EditOutcome.removedPhoto` 调 `docStore.deletePhotoFile`；
  `photoSelected` 时只 `syncRows` 重绘高亮。照片行删除改变行数时重算纸顶/纸高。
- 回车：Index 对照片行特判——即使下方有内容也插空文字行（不换纸），其余行维持原「下移一行」语义。
- 打字：模型在照片行上先建空文字行（`lineBreak=true`），Index 收到后重算纸高/纸顶。

### 验证

- 构建：`hvigorw ... assembleHap --no-daemon` → **BUILD SUCCESSFUL in 22 s 479 ms**，0 ERROR。
- 双机实拍留 I6。

## 阶段 I3：文档视图正文

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/DocumentViewPage.ets` | 加 `@State docLines: DocLine[]`，`load()` 与 `lines` 同步填；`paperBodyTablet`／`paperBodyPhone` 改按 `docLines` 逐行渲染（共用 `bodyLine`：文字走 Text，照片走 Image 块）；标题推导改为首个非空文本行 |
| `entry/src/main/ets/services/ExportService.ets` | `coverPhotoCountOf` 扩展为封面＋当前纸全部照片行＋归档纸全部照片行（导出提示 N） |
| `entry/src/main/ets/components/ExportPage.ets` | 仅更新计数注释（逻辑沿用 `ExportService.coverPhotoCountOf`） |

### 实现要点

- `flattenDocLines(data)`：归档纸在前、当前纸在后，与 `displayLinesOf` 同序；照片行保留 `photo`。
  `DocStore.load` 已把缺失文件归一化为空，视图按空行显示、不崩。
- 正文逐行渲染：照片行 `Image('file://' + photo)` 宽 100%、高按 24vp 行高的 1–8 倍（`docPhotoHeight`，
  与打字页 A2 同口径），Cover＋圆角 8；文字行保留原 15fp/24vp 字体与行高。
- `lines: string[]` 保留（标题与兼容用）；`bodyText()` 保留但不再参与渲染。
- 导出提示 N 现在含正文照片；文案键 `photo_export_warning` 不变。

### 验证

- 构建：`hvigorw ... assembleHap --no-daemon` → **BUILD SUCCESSFUL in 24 s 181 ms**，0 ERROR。
- 双机实拍留 I6。

## 阶段 I4：导出

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/model/ExportCore.ets` | `ExportLine` 加可选 `photo?: string`（导出只过滤、不渲染图片） |
| `entry/src/main/ets/components/ExportPage.ets` | `previewOf`／`previewForRange`／`groupsOf` 拼 `ExportLine` 时跳过 `photo` 非空行 |
| `entry/src/main/ets/components/ExportTemplate.ets` | `bodyLines()` 过滤照片行（调用方逐纸行与回落读文档两条路径都过滤） |

### 实现要点

- 照片行不占导出行与模板名额：TXT/PDF/PNG 三条路径都不再把照片行当空白行。
- `buildPdf` 未改：它读 `docStore.readPlainText()`（= 阶段 I1 已跳过照片行的 `plainTextOf`），已核对无需改动。
- v1 导出仍不含照片，用户已在导出入口看到 `photo_export_warning` 提示（I3 计数扩展）。

### 验证

- 构建：`hvigorw ... assembleHap --no-daemon` → **BUILD SUCCESSFUL in 28 s 938 ms**，0 ERROR。
- 导出一致性实拍留 I6。

## 阶段 I5：不动项核对

`git diff --name-status 032851b..HEAD`（I5 提交前）：

```
A  docs/evidence/audit/photo-insert-inline-progress.md
M  entry/src/main/ets/components/DocumentViewPage.ets
M  entry/src/main/ets/components/ExportPage.ets
M  entry/src/main/ets/components/ExportTemplate.ets
M  entry/src/main/ets/components/type26/Parts26.ets
M  entry/src/main/ets/model/DocModel.ets
M  entry/src/main/ets/model/DocModelCore.ets
M  entry/src/main/ets/model/ExportCore.ets
M  entry/src/main/ets/pages/Index.ets
M  entry/src/main/ets/services/DocStore.ets
M  entry/src/main/ets/services/ExportService.ets
M  entry/src/main/ets/ui/PaperSheet.ets
M  entry/src/main/resources/base/element/string.json
```

逐项确认：

| 不动项 | 结论 | 证据 |
|---|---|---|
| `services/ExportService.ets` 除导出提示计数外不动 | 符合 | diff 仅 `coverPhotoCountOf`（任务书 I3 要求 N＝封面＋全部照片行）与其注释；`buildPdf`／`buildTxt`／模板构建零改动 |
| `components/DossierPage.ets`、列表卡片、缩略图 | 未改 | 不在 name-status 列表；`previewFromJson` 未改（照片行 text 为空自然跳过） |
| `components/FunctionRow.ets` | 未改 | 不在列表（死导入，与本批无关） |
| `components/PaperSheet.ets`、`PaperStage.ets`（及 `PaperDataSource`） | 未改 | 不在列表；本批改的是 `ui/PaperSheet.ets` 的 `PaperRow` 契约（任务书 I2 明确要求） |
| 纸纹、色带逻辑 | 未改 | 除 I2 点名的 `rewrapOverwideLines` 与几何函数外无相关文件改动 |
| `DocStore.save` 签名与写盘结构 | 未改 | diff 无 `save(` 变更；仅 `load` 归一化／`plainTextOf`／`removePermanently`／新增辅助方法与 `deletePhotoFile` 区域 |
| `DocLine`／模型以外字段 | 符合 | `DocModel.ets` 仅 `DocLine` 加 `photo?` |
| `buildPdf` | 未改 | diff 无该函数改动 |

结论：改动均在任务书 I1–I4 授权范围内，无越界。





## 阶段 I6：测试与验真

详见 `docs/evidence/audit/photo-insert-inline-REPORT.md`。摘要：

- 构建 `assembleHap` **BUILD SUCCESSFUL**（0 ERROR）；signed HAP 136,632,519 B（最终构建）。
- 本地单测 **40/40 Success**（原 28＋新增 12 条照片行语义）。
- 双机实拍 4826–4884：插照片行、照片行上打字/回车、两步退格（含金色描边）、换纸归档、文档视图、
  回收站/恢复/彻底删除、仅照片行文档重启、文件缺失、导出提示与继续。
- 文件证据：删行/删文档后 `imports/photo` 对应路径不存在（hdc stat + 应用 hilog `deletePhotoFile ok`）；
  照片字节数与 JSON 落盘路径一致（均 1,176,843 B）。
- A2 几何：插前 `lines=2 grow=94.2 top=295.6` → 插后 `lines=3 grow=323.1 top=267.0` →
  删后逐项复原 `lines=2 grow=94.2 top=295.6`；期望值与实测一致。

### I6 发现并修复的缺陷

| 缺陷 | 根因 | 修复 |
|---|---|---|
| 第一步退格的金色描边不显示 | `PaperPanel26` 的 ForEach key 不含选中态，行不重建 | key 加 `photoSelected`/`active`；描边改挂在 Image 上 |
| 删照片行只删文件不落盘 | `onDelete` 原本不保存 | `removedPhoto` 非空时同拍 `flushSave()` |

修复前证据 4835／4836，修复后证据 4841／4842；其余截图均来自最终构建。

### 未验项（如实记录）

- 10 MB 超限拒收：相册无 >10 MB 样本，未真机触发。
- 正文批无「换图」控件，按删行＋重插等价验证。
- 孤儿清扫未注入孤儿（hdc 无应用沙箱写权限）。
