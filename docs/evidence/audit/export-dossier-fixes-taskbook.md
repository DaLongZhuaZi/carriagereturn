# 回车导出与文稿五项修复任务书（来自 Kit，2026-12-03）

基底 main `8578410`，分支 `export-dossier-fixes`，工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\export-dossier-fixes`（已由协调方建好，HEAD=8578410，勿重建、勿换分支）。实拍从 **4938** 起，单测基线 **49 条全绿零新增失败**。不合 main，等 Kit 复核。

每阶段提交推送，进度写进 `docs/evidence/audit/export-dossier-fixes-progress.md`，并发 status 给 Kit 终端 `term_9c4cc731-e92b-4961-9ad8-918d7a18a21e`（`orca orchestration send --to term_9c4cc731-e92b-4961-9ad8-918d7a18a21e --type status --subject "<阶段> 完成" --body-file <文件>`）。绝不攒到最后。

## E0 落仓

任务书原文落 `docs/evidence/audit/export-dossier-fixes-taskbook.md`，进度文件 `docs/evidence/audit/export-dossier-fixes-progress.md`，提交推送。

## E1 打字页右上角导出槽重做

**现状**：顶栏 `TopZone26` 出纸槽点按走 `directExport`，txt 或 pdf 落应用私有 `filesDir` 里的 `exports` 目录，只给 2.2 秒提示条，成功后才播 40vp 小纸片滑出动画；图片格式静默回落纯文本；无文档或写盘失败时无任何可见反馈。

**先双机复现定性**：txt、pdf、图片三种格式各点一次，空文档点一次，记下每种用户实际看到什么、文件落哪里、能不能找到或分享。

**再按用户口径重做**：
- 点导出槽后纸张从纸区沿弧线飞进导出槽，落槽后再执行导出
- 格式用上次格式；图片走 `ExportPage` 模板渲染链、不再静默回落纯文本
- 导出完成后给可见结果态，含保存位置与分享入口，不只一条提示条
- 旧的 40vp 滑出动画与新飞入动画**不得并存**
- 动画要优雅；纸张飞行轨迹、速度、落槽回弹由执行端定稿，双机实拍验收

## E2 卷宗改名文稿

全仓用户可见文案里的「卷宗」一律改「文稿」：含 `entry` 下 `string.json` 里 15 处、主页底部导航、引导文案、回收站恢复文案、整卷宗导出文案。**代码标识符**（`DossierPage`、`dossierId`、`GUIDE_PAGE_DOSSIER` 等）不动，只改用户看得见的字。改完 grep 核对用户可见文案零「卷宗」，注释里的「卷宗」可不动。

## E3 文稿详情页点按互换

**现状**：点纸卡缩略图进文档视图，卡片右下角「编辑」进打字机，缩略图右上角还有「查看」金字。

**改成**：
- 点纸卡直接进打字机编辑
- 卡片右下角改成「预览」，进文档视图
- 右上角「查看」金字去掉，避免与预览重复
- 长按菜单里的「查看」与「编辑」两项与新映射保持一致

## E4 纸张查看页

**先双机复现定性**：打开零张、一张、多张归档纸的文档，记下当前页左上角显示什么字、正文区实际渲染了什么。

**再按用户口径改**：
- 左上角显示「纸张」
- 页面内容按实际纸张渲染，有几张显示几张，没有不显示占位
- 标题页的标题、日期与封面照片是照片插入批已交付的功能，**不得回归**

## E5 字体

**先复现定性**：记下设置里看得见的字体清单，含换装页 17 款内置字体与字体管理页导入字体；再逐款在打字页切换并实拍纸面，记下哪些真换了、哪些没换。

**已知线索**：`cycleFont` 与 `applyMachineFont` 只认 17 款内置 `FONTS` 表，不在表里的导入字体族名会回落默认字体；另核字体注册与通用族映射是否把不同字体压成同一回落。

**根因定性后再修**，修完复测，目标是设置里选好的字体在打字页真实生效。

## E6 不动项核对

照片插入封面与正文、导出模板、`DocStore`、候选栏、换色与换字体刷新链均不动；本批不改任何素材与键名。

## E7 双机验真加 REPORT

平板与手机各跑全套件，单测全绿零新增失败；每项双机实拍对照（从 **4938** 起）；REPORT 落 `docs/evidence/audit/export-dossier-fixes-REPORT.md`，含缺陷、根因、修复、修后量测、已知缺口；进度文件同步更新。

做完 `git push origin export-dossier-fixes` 并 `gh api` 确认远端 HEAD 一致，不合 main，等 Kit 复核。

## 环境

- 构建：DevEco 26 hvigorw `assembleHap` 出 signed hap。
- 真机：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`，hdc 用 DevEco 自带；息屏先 `power-shell wakeup`；取坐标前 dump 确认 App 在前台。
- 截图存 `docs/shots/`，编号从 4938 起。
