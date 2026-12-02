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
| I2 | 打字页 | 进行中 | — |
| I3 | 文档视图正文 | 待做 | — |
| I4 | 导出 | 待做 | — |
| I5 | 不动项核对 | 待做 | — |
| I6 | 双机验真与 REPORT | 待做 | — |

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

