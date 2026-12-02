# 照片插入 · 封面批 进度

- 分支：`photo-insert-cover`
- 基底：main `0eb338d`
- 设计稿：`docs/designs/photo-insert-cover-and-inline.md`（源 `C:\Users\13359\cr-photo-insert-cover-v3.md`，v3 为准）
- 任务书：Kit 2026-12-03 照片插入 封面批

## 阶段状态

| 阶段 | 内容 | 状态 | 提交 |
|---|---|---|---|
| 0 | 准备：核对 HEAD、设计稿落仓 | 完成 | 见本文件所在提交 |
| C1 | 模型与存储 | 进行中 | — |
| C2 | 封面界面与选图 | 未开始 | — |
| C3 | 导出提示 | 未开始 | — |
| C4 | 不动项核对 | 未开始 | — |
| C5 | 测试与验真 | 未开始 | — |

## 阶段 0：准备

- 工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\photo-insert-cover`，`git rev-parse HEAD` = `0eb338d1b6071cfbebb433f32eabdf5f12576bf4`，与任务书一致。
- 设计稿 v3 已抄入 `docs/designs/photo-insert-cover-and-inline.md`（逐字副本）。
- 本进度文件随阶段 0 提交。

## 下一阶段

C1：`DocMeta.coverPhoto`、`DocModelCore.setCoverPhoto/clearCoverPhoto`、`FileHelper.copyToSandbox` 目标名唯一化、`DocStore.deletePhotoFile` / `removePermanently` 钩子 / 启动孤儿清扫，附单测。
