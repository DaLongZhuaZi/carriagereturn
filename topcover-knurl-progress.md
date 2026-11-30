# 顶盖滚花轮素材重生成与动画加强批 · 进度（topcover/knurl-regen）

- 分支：`topcover/knurl-regen`；基底 `origin/main` 5d9851e（已核对 HEAD 一致）。
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\knurl-regen`（不另建、不切分支、不合 main）。
- 范围：只改 `tools/make-topcover-assets.py` 的 `render_wheel` 与 `TopCover26.ets` 的 `ribPeriod`；
  未动拨片/计数器/铭牌/凹槽/红线/尺寸/字体/换色。

## 阶段 1：量测与素材重生成（完成）

- 现轮量测：手机 k=56/period 7.929px/1.175vp；平板 k=39/7.949px/1.675vp；
  剖面分段 +26/−20/+6，峰谷 46。
- 新参数：`RIB_PERIOD_DIV=20.0`、`RIB_BIAS=-18`、`RIB_AMP=44`；
  手机 k=22/20.182px/2.992vp（×2.55）；平板 k=16/19.375px/4.082vp（×2.44）；
  峰谷 88（×1.91）。
- 10 张轮 PNG 重烤并写入 rawfile；二次重跑 MD5 全同（确定性）。
- 量测账本：`docs/evidence/audit/topcover-knurl-assets-measure.txt`。

## 阶段 2：构建 + 双机五机型实拍 + 像素（完成）

- `assembleHap` BUILD SUCCESSFUL，signed HAP 140,256,938 B；双机安装冷启成功。
- 实拍 4390–4409（平板 A/B 4390–4399、手机 4400–4409）。
- 像素 30/30 PASS：对比 ptp 53→~91、std ~15→~30.5；每格位移 ×2.43/×2.55；
  轮外 >30 像素 0（0.0000%，区域最大差 ≤13）。
- 文件：`topcover-knurl-pixels-{tablet,phone}.txt`、`topcover-knurl-{dev}-state.json`。

## 阶段 3：门图 + 交互 + 单测（完成）

- A/B 静止 10 对四区全 0.00%/max 0；增量差异全部落在轮 bbox 内（平板其余三区 0.00%）。
- 交互：上拖一格 +5、下拖一格 −5、上拖两格 +10（双机 PASS）；松手后轮区静止像素无残影。
- 单测 179/170/9，与基线一致、零新增。
- 文件：`topcover-knurl-gate.txt`、`topcover-knurl-<dev>-interact.txt`、`topcover-knurl-tests.txt`。

## 阶段 4：REPORT + 推送（完成）

- `docs/evidence/audit/topcover-knurl-regen-REPORT.md` 已写；基线不自行替换。
- `git push -u origin topcover/knurl-regen` 成功；`gh api` 远端 HEAD =
  `19c13e7611ee41dc8ee706ff23b875f4517ad372`，与本地一致（MATCH）；不合 main，等 Kit 复核。
