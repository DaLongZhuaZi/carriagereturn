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
| C2 | 封面界面与选图 | 未开始 | — |
| C3 | 导出提示 | 未开始 | — |
| C4 | 不动项核对 | 未开始 | — |
| C5 | 测试与验真 | 未开始 | — |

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

## 下一阶段

C2：`DocumentViewPage` 封面照片卡片位、`@State coverPhoto`、添加/换图/移除三条显式链（含 10 MB 拒收与回读校验）、`string.json` 五个文案键、三个锚点 id。
