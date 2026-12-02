# 照片插入 · 封面批 进度

- 分支：`photo-insert-cover`
- 基底：main `0eb338d`
- 设计稿：`docs/designs/photo-insert-cover-and-inline.md`（源 `C:\Users\13359\cr-photo-insert-cover-v3.md`，v3 为准）
- 任务书：Kit 2026-12-03 照片插入 封面批

## 阶段状态

| 阶段 | 内容 | 状态 | 提交 |
|---|---|---|---|
| 0 | 准备：核对 HEAD、设计稿落仓 | 完成 | 见本文件所在提交 |
| C1 | 模型与存储 | 完成 | 见「阶段 C1」提交 |
| C2 | 封面界面与选图 | 完成 | 见「阶段 C2」提交 |
| C3 | 导出提示 | 完成 | 见「阶段 C3」提交 |
| C4 | 不动项核对 | 完成 | 见「阶段 C4」提交 |
| C5 | 测试与验真 | 完成 | 见「阶段 C5」提交 |

## 阶段 0：准备

- 工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\photo-insert-cover`，`git rev-parse HEAD` = `0eb338d1b6071cfbebb433f32eabdf5f12576bf4`，与任务书一致。
- 设计稿 v3 已抄入 `docs/designs/photo-insert-cover-and-inline.md`（逐字副本）。
- 本进度文件随阶段 0 提交。

## 阶段 C1：模型与存储（完成）

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/model/DocModel.ets` | `DocMeta` 加可选字段 `coverPhoto?: string`（只存路径，图片字节不进 JSON） |
| `entry/src/main/ets/model/DocModelCore.ets` | 加 `setCoverPhoto(path)` / `clearCoverPhoto()`，均更新 `meta.updatedAt`；空串按清空 |
| `entry/src/main/ets/model/PhotoNaming.ets`（新） | 纯逻辑文件名生成：`randomHex4()` 与 `photoFileName(stamp, hex, name)`（可本地单测） |
| `entry/src/main/ets/services/FileHelper.ets` | `copyToSandbox` 目标名改 `时间戳-4位hex-原名`；已存在换新后缀重试（20 次后加 `-r-` 兜底） |
| `entry/src/main/ets/services/DocStore.ets` | 加 `deletePhotoFile(path)`（直接 unlink，失败只记日志）；`removePermanently()` 删文档前清本篇 `coverPhoto` 文件；加 `sweepOrphanPhotos()`（全库含回收站逐篇读 JSON，收集 `coverPhoto`／`lines[].photo`／`sheets[][].photo`，删无人引用文件） |
| `entry/src/main/ets/entryability/EntryAbility.ets` | `housekeeping()` 后调 `sweepOrphanPhotos()` 一次 |
| `entry/src/test/LocalUnit.test.ets` | 新增 7 条单测 |

- `save` / `load` 未动；`DocLine` 未动（C4 约束）；清扫对 `lines/sheets.photo` 用宽松读盘结构读取，不依赖 `DocLine` 新增字段，正文批可直接复用。

### 验证

- 构建：`hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon` → **BUILD SUCCESSFUL in 38 s 312 ms**，0 ERROR（WARN 为既有项）。
- 本地单测：`hvigorw ... test --no-daemon` → **28 tests / 28 Success / 0 Failure**（原 21 条全绿，新增 7 条全绿：set/clear/updatedAt/老文档/文件名时间戳＋hex/随机唯一性）。
- 文件系统删文件与启动清扫留 C5 真机验。

## 阶段 C2：封面界面与选图（完成）

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/DocumentViewPage.ets` | `titleSheet` 复活照片卡片位；加 `@State coverPhoto / photoBusy / photoErrKind / confirmRemovePhoto`；`aboutToAppear→load()` 读 `meta.coverPhoto` 并做存在性检查；添加/换图/移除三条显式链；移除二次确认 AppDialog |
| `entry/src/main/resources/base/element/string.json` | 新增 `photo_add`、`photo_remove`、`photo_remove_title`、`photo_remove_confirm`、`photo_export_warning`（`%d` 占位）；另加错误行与确认按钮 3 键：`photo_error`、`photo_error_size`、`photo_export_continue` |

### 实现要点

- 盒模型：照片卡片位在标题与日期之间，宽＝封面内容宽（卡片宽减左右 18vp 内边距），照片定高 120vp、`objectFit(ImageFit.Cover)`、圆角 8。手机 `titleSheet` 高按 `coverPhoto` 有无在 240／360 间切换；平板保持 100%。
- 无照片态：金字「添加照片」行（`#c9a45c`、15fp，与纸纹导入行同视觉），锚点 `document_view__photo_add`。
- 有照片态：`Image('file://' + coverPhoto)`，锚点 `document_view__photo_image`，点击＝换图；其下红色「移除照片」行，锚点 `document_view__photo_remove`。
- 添加/换图链：`getHostContext()` → `FileHelper.pickImage` → `copyToSandbox(ctx, uri, 'photo')` → `stat` 超 10 MB 删拷贝拒收 → `new DocModel(data).setCoverPhoto(dest)` → `docStore.save` → 回读 `docStore.load` 比对 → 成功后删旧图。用户取消不动状态；失败回退旧照片＋错误行；新拷未落盘文件由启动清扫收。
- 移除链：AppDialog（`photo_remove_title`／`photo_remove_confirm`）→ `clearCoverPhoto` → save → 回读校验 → 删文件；失败回退。
- 文件缺失兜底：`load()` 用 `fileIo.accessSync` 检查，缺失按无照片显示（不回写）；`Image.onError` 同步清空显示。
- 额外锚点：`document_view__photo_remove_confirm`、`document_view__photo_remove_cancel`（C5 自动化点击用）。

### 验证

- 构建 BUILD SUCCESSFUL；本地单测 28/28。
- 双机四态实拍留 C5。

## 阶段 C3：导出提示（完成）

### 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/services/ExportService.ets` | 加 `coverPhotoCountOf(docId)`：读文档 `meta.coverPhoto`，封面批只计封面一张 |
| `entry/src/main/ets/components/ExportPage.ets` | 保存/分享入口先 `warnPhotoIfNeeded()`；有照片弹 AppDialog（`photo_export_warning`，N 按范围统计：整篇/当前纸计本篇封面，整卷宗累加各篇封面）；确认后按待续动作放行一次（`runSave(true)`／`runShare(true)`），取消不动状态 |

- 服务边界：`ExportService` 只做计数与字节，不弹窗；弹窗归 `ExportPage`（与现有 saveBytes／ShareService 的边界一致）。
- 弹窗锚点：`export__photo_warn_confirm`（继续导出）、`export__photo_warn_cancel`。

### 验证

- 构建 BUILD SUCCESSFUL；本地单测 28/28。
- 实拍提示弹窗留 C5。

## 阶段 C4：不动项核对（完成）

核对命令：`git diff --name-status 0eb338d..HEAD`。改动文件共 12 个（含 2 个文档、1 个新文件）：

```
M entry/src/main/ets/components/DocumentViewPage.ets   （C2 允许）
M entry/src/main/ets/components/ExportPage.ets         （C3 允许）
M entry/src/main/ets/entryability/EntryAbility.ets     （C1 启动清扫，允许）
M entry/src/main/ets/model/DocModel.ets                （C1：仅 DocMeta 加 coverPhoto）
M entry/src/main/ets/model/DocModelCore.ets            （C1：仅新增 set/clearCoverPhoto）
A entry/src/main/ets/model/PhotoNaming.ets             （C1 新文件，纯逻辑）
M entry/src/main/ets/services/DocStore.ets             （C1 允许）
M entry/src/main/ets/services/ExportService.ets        （C3 允许）
M entry/src/main/ets/services/FileHelper.ets           （C1 允许）
M entry/src/main/resources/base/element/string.json    （C2 文案键）
M entry/src/test/LocalUnit.test.ets                    （C1 单测）
```

逐项确认（均**未改动**）：

| 不动项 | 结论 | 证据 |
|---|---|---|
| `DocLine` | 未改 | `git diff 0eb338d..HEAD -- entry/src/main/ets/model/DocModel.ets` 仅 `DocMeta` 尾部新增 `coverPhoto?`，`DocLine` 接口无 diff |
| `DocModelCore` 行编辑方法 | 未改 | diff 仅新增 `setCoverPhoto`/`clearCoverPhoto`；`insertText`/`backspace`/`newline`/`overwriteBack`/`isEmpty` 等零改动 |
| `pages/Index.ets` | 未改 | 不在 `--name-status` 列表 |
| Index 几何函数 | 未改 | 同上（Index 整文件未动） |
| `ExportTemplate.ets` | 未改 | 不在列表 |
| 纸纹、色带、换纸归档 | 未改 | 相关文件（CustomizeStore/PaperCustomPage/Index 归档逻辑）均不在列表 |
| `DossierPage.ets`、列表卡片 | 未改 | 不在列表 |
| `FunctionRow.ets` | 未改 | 不在列表（死导入，与本批无关） |
| `components/PaperSheet.ets`、`PaperStage.ets` | 未改 | 不在列表 |

补充：`DocStore.save` / `load` 无 diff（仅新增方法与 `removePermanently` 钩子）；`photos` 清扫对 `lines/sheets.photo` 采用宽松读盘结构，未给 `DocLine` 加字段。

结论：无越界，无需回退。

## 阶段 C5：测试与验真（完成）

详见 `docs/evidence/audit/photo-insert-cover-REPORT.md`。摘要：

- 构建 **BUILD SUCCESSFUL in 24 s 846 ms**；本地单测 **28/28**。
- 双机安装并实拍 4809–4825：无照片态、选图后、换图、移除确认弹窗、移除后、缺文件、回收站/恢复/彻底删除、导出提示与继续。
- 文件证据：换图后旧路径不存在、新路径字节数一致；trash 后文件仍在、restore 后显图、purge 后 `imports/photo` 为空。
- **C5 发现并修复**：`titleSheet` 日期层全幅覆盖吞掉照片卡片点击；加
  `hitTestBehavior(HitTestMode.Transparent)` 后双机正常（该行为 C4 后唯一追加改动）。
- 缺证如实记录：孤儿清扫无法在真机注入孤儿（hdc shell 无 app 沙箱写权限）；未找到 >10 MB 相册样本，超限拒收未做真机样本。
- 取证工具：`tools/_photo_cover_c5.py`。

## 复核返修：手机封面日期被照片遮挡（2026-12-03）

Kit 复核发现截图 4821 中手机有照片时日期被照片底边遮住。根因实测：`titleSheet` 原是
「标题页 + 底边锚定日期覆盖层」两层，手机父列里的 `Scroll.layoutWeight(1)` 把请求 360vp 的
标题页压到 244vp，日期随底边上移压到照片/移除行。

修复（仅 `DocumentViewPage.ets`）：

- `titleSheet` 改为单列流式：标题 → 归属 → 照片卡片/移除行 → `Blank()` → 日期；日期不再依赖底边覆盖层。
- 根节点加 `.constraintSize({ minHeight: h })`，标题页恢复精确 360vp。
- 删除原日期覆盖层与 `hitTestBehavior(Transparent)`。

修后手机 dump：照片 y690–1095、移除行 y1115–1166、日期 y1491–1538、卡片 y404–1619（360vp）；
日期完整显示在移除行下方。平板重拍 4809/4810，日期位置不变（y2271–2304）。手机 4820–4825 全部重拍。
返修构建 BUILD SUCCESSFUL，单测 28/28。

## 收尾

- 全部阶段完成 + 复核返修完成；等待 Kit 复核，不合 main。
- `git push origin photo-insert-cover` 并 `gh api` 核对远端 HEAD。
