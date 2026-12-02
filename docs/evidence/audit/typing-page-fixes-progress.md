# 打字页五项修复 · 进度

- 分支：`typing-page-fixes`
- 基底：main `bd46d75`
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\typing-page-fixes`
- 任务书：`docs/evidence/audit/typing-page-fixes-taskbook.md`
- 设备：平板 MLR-AL10 `192.168.5.133:42355`；手机 ADA-AL00U `2UCUT24724009680`

## 阶段状态

| 阶段 | 内容 | 状态 | 提交 |
|---|---|---|---|
| F0 | 任务书与进度文件落仓 | 完成 | 见本文件所在提交 |
| F1 | 换色功能失效 | 待开始 | — |
| F2 | 换字体后行宽未重算 | 待开始 | — |
| F3 | 长按空格连输 | 待开始 | — |
| F4 | 候选栏翻页热区 | 待开始 | — |
| F5 | 候选栏字体跟随 | 待开始 | — |
| F6 | 不动项核对 | 待开始 | — |
| F7 | 双机验真与完工报告 | 待开始 | — |

## 阶段 F0：任务书与进度文件落仓

- 任务书原文落仓 `docs/evidence/audit/typing-page-fixes-taskbook.md`。
- 进度文件建立。基底 HEAD `bd46d75` 与任务书一致；分支 `typing-page-fixes`。
- 双机 `hdc list targets` 均在线：`192.168.5.133:42355`、`2UCUT24724009680`。

## 复现阶段（F1–F5，基线构建 bd46d75 实机）

基线 HAP 构建成功（136,632,519 B），双机安装。以下均在平板 MLR-AL10 复现（手机在 F7 同版复核）：

- **F1 换色失效**：打字页第 5 行先以红色打 `aa`，拨色带拨片切到 BLACK，再在同一行打 `bb`。
  截图 4890（换行后新行红色，正常）/ 4891（同行后两字仍红）。文档 JSON 该行
  `{"text":"aabb","ribbon":"red"}`，`meta.ribbon` 已是 `black`——同一行无法记录两种墨色，
  与「继续输入立即变新色、已打字符不变」的验收冲突。根因确认：`DocModelCore.insertText`
  只在 `line.text.length === 0` 时改行色带，行色带是整行单值。
- **F2 换字体行宽未重算**：Courier Prime 打 32 个 `i`（4895，墨迹横跨 741px，纸面文字区 742px），
  切到 Shadows Into Light（4896），同一行墨迹只剩 304px（41%），下一行仍在旧断点开始；
  且后续再打会按旧字宽继续断行。根因确认：`applyMachineFont` 只改 `fontFamily`/`docModel.setFont`；
  另 `measureAdvance` 对所有字体写死 0.6em（未按字体），故窄字体永远按宽字距断行。
- **F3 长按空格不连输**：空格键按住（`uitest uiInput longClick`）仅落 1 个空格
  （行 9 长度 5→6，4898），无重复计时器。根因确认：`KeyGrid.onTouch` 只在 Down 调一次 `onCapDown`。
- **F4 候选翻页命中区过小**：输入 `shi` 后候选栏出现 `›`，bounds `[1391,1544][1406,1594]`
  （15×50px ≈ 6×21vp）。点箭头左侧 20px 处（1370,1569）无翻页（4901 与 4900 相同），
  点字形（1398,1569）才翻页（4902 出现 `‹`）。根因确认：`onClick` 只挂在 18 号 `Text` 字形上。
- **F5 候选栏字体不跟随**：候选栏显示中，从 Shadows Into Light 切到 Homemade Apple，
  候选栏区域裁剪（y1507–1612）逐像素 diff = 0（4902 vs 4903），字体未变。
  根因确认：`CandStrip26` 候选 `Text` 无 `fontFamily`，拼音串写死 `CourierPrime`；
  `stageCandBar` 未传字体。

截图：4885–4903（其中 4897 为一次误落到桌面的废片，F3 有效证据为 4898）。
