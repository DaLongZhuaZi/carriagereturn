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
| F1 | 换色功能失效 | 完成 | `987357c` |
| F2 | 换字体后行宽未重算 | 完成（含字宽实测返工） | `987357c`＋`903423c` |
| F3 | 长按空格连输 | 完成 | `987357c` |
| F4 | 候选栏翻页热区 | 完成 | `987357c` |
| F5 | 候选栏字体跟随 | 完成 | `987357c` |
| F6 | 不动项核对 | 完成 | 见报告提交 |
| F7 | 双机验真与完工报告 | 完成 | 见报告提交 |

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

## 阶段 F1：换色功能失效（提交 `987357c`）

- 根因：`DocLine.ribbon` 是整行单值，`insertText` 只在空行写当前色带；同行拨色带后新字沿用旧色。
- 修复：`DocLine` 增可选 `runs: RibbonRun[]`（n＋ribbon，和为 text 长度；旧文档无此字段＝整行单色）。
  `DocModelCore` 落字按当前色带插入分段、同色自动合并回单值格式；退格／回车／行首合行／
  `splitLineAt` 重排全部同步维护分段。`PaperPanel26` 多色行用 Span 逐段上色；
  `PaperRow.runs` 经 `syncRows` 传入，ForEach key 加分段签名。文本、导出、txt、光标数学不变。
- 真机（平板，修后）：`aa`（黑）拨到 BLUE 后同行 `bb` → JSON `runs [{2 black},{2 blue}]`，
  截图 4904 像素实测左半黑、右半蓝；换行 `cc`（蓝）后拨回 BLACK 再打 `dd` →
  `ccdd` 的分段 `[{2 blue},{2 black}]`，截图 4905 左蓝右黑。换装页色带入口同走 `applyRibbon`。

## 阶段 F2：换字体后行宽未重算（提交 `987357c`＋`903423c`）

- 根因：`applyMachineFont` 只改 `fontFamily`/`docModel.setFont`，不重算；且 `measureAdvance`
  对所有字体写死 0.6em，窄字体仍按宽字距断行；自动换行续行没有标记，换宽字体后无法合并重排。
- 修复：
  1. `applyMachineFont` 单点调用 `refreshAfterFontChange()`：`measureAdvance`→`recalcTravel`→
     `mergeSoftAndRewrap`→`syncRows`→`recalcPaperHeight`→`recalcOffsetFromCursor`→`pushCnCursor`；
     导入字体分支同样走；`applyMachine` 在 `measureStage` 后按最终字号再走一遍。
  2. 字宽按**实际渲染通用族**运行时实测：`measureAdvance` 用 MeasureUtils 量当前
     `genericFamilyFor` 的 ASCII 0x20–0x7E 共 95 字宽并缓存（em 比例），`charWidthVp`／换行／
     光标／字车步进全部用它；移除「平均字宽×列数」二次兜底（仅测量失败时保留）。
     返工原因：初版用仓内 ttf 离线表，真机发现注册族名实际回落到系统通用族（Shadows 的 i
     实际 0.26em，ttf 0.133em），与渲染不一致；故改为实测。
  3. `DocLine.soft` 标记自动换行续行；换字体时先 `mergeSoftLines()` 合并续行再按新字宽
     `rewrapOverwideLines()` 断开；显式回车行不动。`rewrapOverwideLines` 改走 `splitLineAt`。
- 真机（平板，修后）：Courier 一行 30 字；切 Shadows 后同行继续打到 72 字仍只有一行
  （4919，JSON `lines=1 len=72`）；切回 Courier 自动重排 30/30/12，续行 `soft=true`，
  光标落最后一行行尾 offset 12（4920）。基线对照 4895（32 i 占满 741px）→4896（切窄后
  仅 304px、旧断点未动）。

## 阶段 F3：长按空格连输（提交 `987357c`）

- 根因：`KeyGrid.onTouch` Down 只调一次 `onCapDown`，无重复计时器。
- 修复：仅空格键 Down 时起 400ms 定时器，到点后每 85ms 调一次 `onCapDown`；Up/Cancel/
  `aboutToDisappear` 全部 `stopSpaceRepeat()`；Index `onCapDown` 在非 typing 页直接返回，
  切页/切后台不漏空格。退格/回车/Shift 行为未动。
- 真机（平板，修后）：空格长按约 1.5s，行 13 由 10 字增至 23 字（1 个首落＋12 个重复，
  间隔≈85ms），松开并等 2s 不再增长（4909）；长按 E 键仅 +1 字（不重复）。

## 阶段 F4：候选栏翻页热区（提交 `987357c`）

- 根因：翻页 `onClick` 只挂在 18 号 `‹`/`›` 字形上，命中区约 10×18vp。
- 修复：`CandStrip26` 左右各一整高竖条热区（宽＝`(widthVp−300·sx)/2＋18·sx`，手机约 41vp，
  平板约 77vp），箭头字形在热区内居中；热区右/左边界正好在候选词行起点/终点，不盖候选词；
  页码可见规则（pageNo>0／还有下一页）不变。
- 真机（平板，修后）：point (1390,1569)（热区左缘、距字形 76px）→ 翻到下一页
  （候选由「是 时 示爱…」变「十八 石坝 势必…」，4915）；点 (60,1569) 左热区 → 回上一页
  （4916）；点候选词「是」仍正常选词落纸（4917，光标 offset 73）。

## 阶段 F5：候选栏字体跟随（提交 `987357c`）

- 根因：候选 `Text` 无 `fontFamily`，拼音串写死 `CourierPrime`；`stageCandBar` 未传字体。
- 修复：`CandStrip26` 增 `@Prop candFontFamily`，候选词、拼音串、翻页箭头共用；
  Index 传 `genericFamilyFor(this.fontFamily)`（与纸面/键盘同源）。
- 真机（平板，修后）：候选栏显示中 Courier→Shadows，候选栏区域裁剪（y1507–1612）
  逐像素 diff 非零（bbox 387..1453、max 235、25794 px），基线同一比较 diff=0
  （4902 vs 4903）；修后对照 4913（Courier）vs 4914（Shadows）。

## 单测

- `hvigorw ... test --no-daemon`：BUILD SUCCESSFUL（无断言失败）。
- 用例数：40 → **49**（新增 9 条：行内墨色分段 6 条＋软换行合并/分行 3 条）。

## 阶段 F6：不动项核对（完成）

- 照片行/封面照片：`DocStore`、照片文件管理、`DocModelCore` 照片分支未改；照片 12 条单测仍绿。
- 导出/txt/搜索：`ExportCore`/`ExportPage`/`ExportService`/`ExportTemplate`/`DocumentViewPage`/
  `DocStore.plainTextOf` 无 diff。
- 旧文档色带：无 `runs` 的旧行仍按整行 `ribbon` 渲染；`validRuns` 长度不符即丢弃。
- `CandidateBar` 死代码：未改。
- 新增字符串键：无；`.bak`：无。
- 唯一连带可感知变化：默认 monospace 实测 advance 0.624em（旧 0.600em），行容量 32→30，
  属 F2「按实际渲染字宽重算」范围；字号变更也复用软换行合并重排。

## 阶段 F7：双机验真与完工报告（完成）

- 最终构建：`assembleHap` BUILD SUCCESSFUL，signed HAP **136,683,202 B**；双机装同一 HAP。
- 单测：`hvigorw ... test --no-daemon` BUILD SUCCESSFUL；用例 40→**49**（新增 9 条）。
- 平板验收：F1 4904/4905、F2 4919/4920、F3 4909、F4 4915/4916/4917、F5 4913/4914、
  换装页色带 4934；F6/F7 见报告。
- 手机验收：F1 4921–4924、F2 4931–4933、F3 4925、F4 4926–4928、F5 4928/4929 与
  回升 4935–4937（切回 Courier 候选栏像素 diff=0）。
- 报告：`docs/evidence/audit/typing-page-fixes-REPORT.md`（缺陷复现/根因/修复/修后量测/已知缺口）。
- 分支 `typing-page-fixes` 已推 origin；不合 main，等 Kit 复核。
