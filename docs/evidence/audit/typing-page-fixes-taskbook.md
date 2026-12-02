# 回车打字页五项修复任务书（来自 Kit，2026-12-03）

基底：main `bd46d75`。分支：`typing-page-fixes`。工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\typing-page-fixes`（已由协调方建好，HEAD=bd46d75，勿重建、勿换分支）。完工后推分支并用 `gh api` 确认远端 HEAD 一致，不合 main，等 Kit 复核。

背景：用户在打字页报五处问题，Kit 已按 main bd46d75 直下代码核对过根因线索，每项都写了文件与行号，**先在真机上复现确认再修**，修完双机验真。

阶段交付：每完成一阶段即写阶段摘要与提交号到进度文件，绝不攒到最后；每阶段提交推送并发 status 给 Kit 终端 `term_9c4cc731-e92b-4961-9ad8-918d7a18a21e`（`orca orchestration send --to term_9c4cc731-e92b-4961-9ad8-918d7a18a21e --type status --subject "<阶段> 完成" --body-file <文件>`）。

## 阶段 F0：任务书与进度文件落仓

把本任务书原文存入分支 `docs\evidence\audit\typing-page-fixes-taskbook.md`；新建同目录 `typing-page-fixes-progress.md`，每完成一阶段即写阶段摘要与提交号，绝不攒到最后。

## 阶段 F1：换色功能失效

**复现**：打字页先打一行字，拨动顶盖左侧色带拨片，再在同一行继续打字，看新字颜色是否变色；再换行打字，看新行颜色。另试换装页里的色带入口。
**根因线索**：`DocModelCore insertText` 约 243–263 行，只有空行才跟随当前色带，已有文字的行沿用建行时的旧色带；纸面按行取色，`PaperPanel26` 逐行按 `DocLine` 的 `ribbon` 取色。拨片链路看着通：`RibbonDial26` 在 `TopCover26` 约 329 行，点按循环调 `onSelect`；`Index onTopCoverRibbon` 约 1729 行调 `applyRibbon` 约 2706 行，置 `inkColor` 与 `docModel.setRibbon` 并落盘。
**验收**：拨动色带后，继续输入的字符立即以新颜色显示，同一行内也立即变色；已经打好的字符颜色不变；换行后新行用新颜色；拨片滑块位置与档位一致；换装页色带入口行为一致；旧文档打开后各行颜色不变；导出与 txt 不变。
**实现注意**：`DocLine` 是存盘单位，改动须保持文本、导出、重排、光标数学全部正确；先在进度文件里写明复现结论再动手。

## 阶段 F2：打字页内换字体后行宽未重算

**根因**：`Index applyMachineFont` 约 2419 行只置 `fontFamily` 与 `docModel.setFont`，不做任何重算；三处入口都走它，字体条轮换约 3610 行 `cycleFont`、换装页字体行约 5604 与 5627 行、加载约 2667 行。对照 `applyFontSize` 约 2496 行，字号路径会调 `measureAdvance`、`recalcTravel`、`rewrapAllOnLoad`、`syncRows`、`recalcPaperHeight`。量宽本身按字体走，`measureAdvance` 约 2928 行用当前字体量字宽。
**验收**：先用宽字体打满一行，再切到窄字体，同一行不得在约七成处提前换行；光标位置跟随新字宽调整；切回宽字体后同样正确；纸高、纸顶、行数随之正确；换字体后继续打字不断行错位。
**实现**：在 `applyMachineFont` 单点补齐与 `applyFontSize` 同口径的刷新链，再加 `recalcOffsetFromCursor` 与 `pushCnCursor`，让光标跟随；加载路径调用时不得重复重排造成闪烁或错位。

## 阶段 F3：长按空格键无法持续输入空格

**根因**：`KeyGrid` 约 479–486 行的 `onTouch` 只在按下时调一次 `onCapDown`，松开调 `onCapUp`，全仓无长按重复计时器。空格经 `Index onCapDown` 约 3725 行进落字队列 `queueChar`，单次只落一个空格。
**验收**：仅空格键做长按重复，按住约 400 毫秒后开始连输，间隔约 80–90 毫秒，松开立即停，不多落空格；按住期间键保持按下视觉；落字队列跟得上，不丢字不乱序；点按空格仍只落一个。
**实现注意**：重复只针对空格键，别动退格、回车、Shift 的行为；计时器在松开与取消时都必须清掉，切后台或切页面也不得漏空格。

## 阶段 F4：拼音候选栏翻页按钮触发太苛刻

**注意**：在用组件是 `Parts26` 约 530 行的 `CandStrip26`，独立文件 `CandidateBar` 是死代码，本批不碰它。
**根因**：上一页与下一页只是两个 18 号字形的 `Text`，‹ 与 ›，点按只挂在字形本身，命中区约 10×18vp。
**验收**：整个候选栏左右两侧各划出一块翻页热区，左侧触发上一页，右侧触发下一页；每块热区宽约 40vp、高占满整条候选栏约 44vp，箭头字形居中落在热区内；热区不得盖住候选词，点候选词仍是选词；无多页时不显示翻页区；双机点按左右热区都能翻页。
**实现注意**：热区左右边界以候选词行的起止为准，左侧从槽位左沿到词行起点，右侧对称；保留原有的页码可见规则。

## 阶段 F5：候选栏字体不跟随字体变化

**根因**：`CandStrip26` 的候选词 `Text` 只有字号没有字体，落在默认字体；拼音串在约 63–65 行写死 `CourierPrime`。`Index stageCandBar` 约 5357 行调 `CandStrip26` 时没有传字体，而 `KeyGrid` 同页已传 `overlayFontFamily`，纸面已传 `fontFamily`。
**验收**：切换机型字体后，候选词与拼音串都跟随新字体显示；切回默认字体后恢复；候选词按行宽切页的口径不变；双机一致。
**实现**：给 `CandStrip26` 加字体入参，`Index` 侧传与纸面同源的字体，候选词与拼音串都用它。

## 阶段 F6：不动项核对

逐项核对并写入进度文件：照片行与封面照片逻辑不动；导出、txt、搜索文本口径不动；旧文档各行色带不变；`CandidateBar` 死代码不动；除五项外的打字页行为不变；新增字符串键如有须全仓有着落。

## 阶段 F7：双机验真与完工报告

平板与手机双机安装同版 HAP，构建成功，本地单测全绿零新增失败（单测基线为正文批后的 **40 条**）。实拍从 **4885** 起：每项修复前后对照、换色同行变色、换字体前后行满度与光标、长按空格连输、候选栏左右热区翻页、候选栏字体跟随。报告写入 `docs\evidence\audit\typing-page-fixes-REPORT.md`，含缺陷复现、根因、修复、修后量测、已知缺口；进度文件补 F7 摘要。完工后推分支并用 `gh api` 确认远端 HEAD 一致，不合 main，等 Kit 复核。

## 环境

- 构建：DevEco 26 hvigorw `assembleHap` 出 signed hap。
- 真机：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`，hdc 用 DevEco 自带；息屏先 `power-shell wakeup`；取坐标前 dump 确认 App 在前台。
- 截图存 `docs/shots/`，编号从 4885 起。
