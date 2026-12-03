# 3D 查看器 P3 · E0 准入与清理

- 日期：2026-12-03
- 分支：`3d-viewer-p3`
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\3d-viewer-p3`

## 准入核对

- `git rev-parse HEAD` = `bacdc9bf5614480b16929b2678c7ceb66989884d`，与任务书基底 `bacdc9b` 一致。
- 工作树初始 `git status` 干净。

## 清理

- 删除已交付的 P2 工作树 `.worktrees/3d-viewer-p2`：
  - `git worktree remove` 报 `Directory not empty`（残留 gitignored 的 `oh_modules` 等，与 P2 报告记录一致）。
  - 按任务书改为 `Remove-Item -Recurse -Force` 删净目录，再 `git worktree prune`。
  - 分支 ref `3d-viewer-p2` 保留（其提交本就在 `3d-viewer-p3` 历史内）。
- `git worktree list` 现为：主仓（main）、`3d-viewer-p3`、`topcover-stage0`；主仓与 `topcover-stage0` 未动。

## 基底状态备注（如实记录）

- 任务书称「P2 已合 main」；实测主仓 `main` HEAD 为 `0eb338d`，`git merge-base --is-ancestor bacdc9b main` 返回非祖先。
  即 P2 提交当前尚未进入 `main`。本批按任务书基底 `bacdc9b` 执行，P3 不合 main；
  合入与 P2 的归并口径留给 Kit 复核时处理，不影响 P3 取景/光照工作。
