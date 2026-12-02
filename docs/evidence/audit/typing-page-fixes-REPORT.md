# 打字页五项修复 · 验真报告

- 分支：`typing-page-fixes`（基底 main `bd46d75`，不合 main，等 Kit 复核）
- 日期：2026-12-03
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\typing-page-fixes`
- 设备：平板 MLR-AL10 `192.168.5.133:42355`（1600×2560）；手机 ADA-AL00U `2UCUT24724009680`（1224×2776）
- 构建：`hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`，**136,683,202 B**；双机
  `hdc install -r` 均 `install bundle successfully`，装的是同一份最终 HAP。
- 单测：`hvigorw ... test --no-daemon` → **BUILD SUCCESSFUL**（无断言失败）。用例数 40 → **49**
  （新增 9 条：行内墨色分段 6 条、软换行合并/分行 3 条）。
- 提交：实现 `987357c`（F1/F3/F4/F5 + F2 初版）、F2 字宽实测返工 `903423c`、
  进度 `466f319`（本报告随后提交）。

## 1. 结论

五项缺陷均在基线 `bd46d75` 真机复现，修复后双机逐项验收通过：

| 项 | 修前（基线） | 修后（平板＋手机） |
|---|---|---|
| F1 换色 | 同行拨色带后新字仍用旧色（整行单值） | 新字立即用新色，旧字不变；换行新行用新色；旧文档不变 |
| F2 换字体 | 换窄字体后旧断点不动、同行最多 41% 满；继续打字按旧字距提前断 | 字宽按实际渲染字体实测；换窄字体同行继续打满；切回宽字体自动重排 |
| F3 长按空格 | 按住只落 1 个空格 | 400ms 后每 85ms 连输，松开即停；其它键不重复 |
| F4 候选翻页 | 只有字形约 6×21vp 可点 | 左右整高热区（手机约 41vp／平板约 77vp）可翻页，候选词不受影响 |
| F5 候选栏字体 | 候选词/拼音串固定在默认字体 | 跟随纸面同源字体；切回默认恢复 |

## 2. 缺陷复现 → 根因 → 修复 → 修后量测

### F1 换色功能失效

- **复现（基线）**：第 5 行先红色打 `aa`，拨色带切到 BLACK，再同行打 `bb`（4890/4891）。
  JSON 该行 `{"text":"aabb","ribbon":"red"}`，`meta.ribbon` 已 `black`——整行只能记一种墨色。
- **根因**：`DocLine.ribbon` 是整行单值；`DocModelCore.insertText` 只在空行写当前色带。
- **修复**：`DocLine` 增可选 `runs: RibbonRun[]`（`n`＋`ribbon`，总和＝text 长度；旧文档无此字段＝整行单色）。
  `insertText` 按当前色带插入分段；退格／回车／行首合行／`splitLineAt` 同步维护分段；同色段自动合并，
  只有一段时省略 `runs`（保持老格式）。`PaperPanel26` 多色行用 Span 逐段上色；`syncRows` 透传 `runs`，
  ForEach key 增加分段签名。文本、导出、txt、光标数学未改。
- **修后量测（平板）**：`aa`(黑) → 拨 BLUE → 同行 `bb`，JSON `runs [{2 black},{2 blue}]`；
  4904 像素实测同一行左半黑 `(16,16,16)`、右半蓝 `(32,48,96)`。换行 `cc` 蓝 → 拨回 BLACK → `dd`，
  JSON `[{2 blue},{2 black}]`，4905 左蓝右黑。手机 4922/4924 得到相同 JSON 分段。
- **换装页入口**：色带页选「蓝」后回打字页，新行 `zz` 为蓝色（4934，`meta.ribbon=blue`，整行无 runs）。
- **旧文档**：文件里没有 `runs` 的旧行仍按 `ribbon` 整行渲染（4904 中旧红/蓝行颜色未变）。
- **导出/txt**：`ExportCore`／`DocStore.plainTextOf` 未改，纯文本仍只取 `text`。

### F2 打字页内换字体后行宽未重算

- **复现（基线）**：Courier Prime 打 32 个 `i`，墨迹横跨 741px（纸面文字区 742px，4895）；
  切 Shadows Into Light 后同一行只剩 304px（41%），下一行仍从旧断点开始（4896）。
- **根因**：`applyMachineFont` 只改 `fontFamily`/`docModel.setFont`，不重算；`measureAdvance` 对所有字体
  写死 0.6em；自动换行续行没有标记，换宽字体后无法合并重排。
- **修复**：
  1. `applyMachineFont` 单点调用 `refreshAfterFontChange()`：`measureAdvance`→`recalcTravel`
     →`mergeSoftAndRewrap`→`syncRows`→`recalcPaperHeight`→`recalcOffsetFromCursor`→`pushCnCursor`；
     导入字体分支同样走；`applyMachine` 在 `measureStage` 后按最终字号再走一遍。
  2. **字宽按实际渲染通用族运行时实测**：`measureAdvance` 用 MeasureUtils 量当前
     `genericFamilyFor` 的 ASCII 0x20–0x7E 共 95 个字宽（em 比例）并缓存；`charWidthVp`、换行、
     光标偏移、字车步进全部用它。
     *返工说明*：初版用仓内 ttf 离线表（`987357c`），真机发现注册族名实际回落到系统通用族
     （Shadows 的 `i` 实际 0.26em，ttf 仅 0.133em），与渲染不一致；`903423c` 改为运行时实测。
  3. 自动换行续行加 `DocLine.soft` 标记；换字体时先 `mergeSoftLines()` 合并续行，再
     `rewrapOverwideLines()` 按新字宽断开；显式回车行不动。`rewrapOverwideLines` 改走 `splitLineAt`。
- **修后量测（平板）**：Courier 一行 30 字（4918）；切 Shadows 后同行继续打到 **72 字仍只有一行**
  （4919，JSON `lines=1 len=72`）；切回 Courier 自动重排 **30/30/12**，续行 `soft=true`，
  光标落最后一行行尾 offset 12（4920）。
- **修后量测（手机）**：Courier 15 字一行（4931）→ 切 Shadows 加到 **35 字仍一行**（4932）→
  切回 Courier 自动 **17/17/1**，光标落 offset 1（4933）。
- **说明**：默认 monospace 实测 advance 0.624em（旧写死 0.600em），故默认字体行容量 32→30 字。
  这是 F2「按实际渲染字宽重算」的直接结果，四条门图区域不含纸面长行，不影响既有基线。

### F3 长按空格键无法持续输入空格

- **复现（基线）**：按住空格（`uitest uiInput longClick` 约 1.5s）只落 1 个空格（行 9 长度 5→6，4898）。
- **根因**：`KeyGrid.onTouch` Down 只调一次 `onCapDown`，全仓无重复计时器。
- **修复**：仅空格键 Down 起 400ms 定时器，到点后每 85ms 调 `onCapDown`；Up/Cancel/
  `aboutToDisappear` 全部 `stopSpaceRepeat()`；Index `onCapDown` 在非 typing 页直接返回，
  切页/切后台不漏空格。退格/回车/Shift 行为未动。
- **修后量测**：平板长按约 1.5s，行 13 由 10 字增至 23 字（1 次首落＋12 次重复，间隔≈85ms），
  松开等 2s 不再增长（4909）。手机长按 `ccdd` 后空格 4→17 字（13 个，+1 首落，4925）。
  长按 E 键仅 +1 字（不重复）。

### F4 拼音候选栏翻页按钮触发太苛刻

- **复现（基线）**：`›` 字形 bounds `[1391,1544][1406,1594]`（≈6×21vp）；点字形左侧 20px 无反应
  （4901 与 4900 相同），点字形才翻页（4902）。
- **根因**：翻页 `onClick` 只挂在 18 号 `‹`/`›` 字形上。
- **修复**：`CandStrip26` 左右各一整高竖条热区，宽＝`(widthVp−300·sx)/2＋18·sx`
  （手机≈41vp、平板≈77vp），箭头字形在热区内居中；热区边界止于候选词行起止，不盖候选词；
  pageNo>0／还有下一页的可见规则不变。
- **修后量测（平板）**：点热区左缘 `(1390,1569)`（距字形 76px）→ 翻页，候选由
  「是 时 示爱…」变「十八 石坝 势必…」（4915）；点左热区 `(60,1569)` → 回上一页（4916）；
  点候选词「是」仍正常选词落纸（4917，光标 offset 73）。
- **修后量测（手机）**：点右热区 `(1062,1930)`（距字形 46px）→ 出现 `‹`（4927）；
  点左热区 `(60,1930)` → 回第一页（4928）。

### F5 候选栏字体不跟随字体变化

- **复现（基线）**：候选栏显示中 Shadows→Homemade，候选栏区域（y1507–1612）逐像素 diff = 0
  （4902 vs 4903）。
- **根因**：候选 `Text` 无 `fontFamily`，拼音串写死 `CourierPrime`；`stageCandBar` 未传字体。
- **修复**：`CandStrip26` 增 `@Prop candFontFamily`，候选词、拼音串、翻页箭头共用；
  Index 传 `genericFamilyFor(this.fontFamily)`（与纸面/键盘同源）。
- **修后量测（平板）**：Courier→Shadows，候选栏裁剪逐像素 diff 非零（bbox 387–1453、max 235、
  25,794 px）（4913 vs 4914）。
- **修后量测（手机）**：Courier→Shadows diff 非零（bbox 405–773、max 229、15,957 px）；
  再切回 Courier 与初始逐像素 **diff = 0**，即「切回默认字体恢复」（4935/4936/4937）。

## 3. 双机实拍索引

### 平板（1600×2560）

| 编号 | 场景 | 用途 |
|---|---|---|
| 4885–4891 | F1 基线：打字、拨色带、同行继续打 | 修前缺陷 |
| 4892–4896 | F2 基线：Courier 满行 / 切窄字体 | 修前缺陷 |
| 4898 | F3 基线：长按空格 | 修前缺陷 |
| 4899–4902 | F4/F5 基线：候选栏、点箭头旁无效、字体切换无变化 | 修前缺陷 |
| 4904 / 4905 | F1 修后：同行黑→蓝、蓝→黑 | 验收 |
| 4910–4912 | F2 首版（ttf 表）中间验证 | 过程证据 |
| 4913 / 4914 | F5 修后：Courier / Shadows 候选栏 | 验收 |
| 4915 / 4916 | F4 修后：右热区翻页 / 左热区回页 | 验收 |
| 4917 | F4 修后：点候选词仍选词 | 验收 |
| 4918–4920 | F2 修后：Courier 满行 → Shadows 72 字一行 → Courier 30/30/12 | 验收 |
| 4934 | F1 换装页色带入口：选蓝后新行蓝色 | 验收 |

### 手机（1224×2776）

| 编号 | 场景 | 用途 |
|---|---|---|
| 4921–4924 | F1 修后：`aabb`（黑黑蓝蓝）/ `ccdd`（蓝蓝黑黑） | 验收 |
| 4925 | F3 修后：长按空格 13 个 | 验收 |
| 4926–4928 | F4 修后：候选栏 / 右热区翻页 / 左热区回页 | 验收 |
| 4929 | F5 修后：候选栏跟随 Patrick Hand | 验收 |
| 4930 | 误操作（中文模式未退出时点 I 键） | 废片，不计 |
| 4931–4933 | F2 修后：15 字 Courier → 35 字 Shadows 一行 → 回 Courier 17/17/1 | 验收 |
| 4935–4937 | F5 修后：Courier / Shadows / 切回 Courier（逐像素回到 0 差异） | 验收 |

## 4. F6 不动项核对

- **照片行与封面照片逻辑不动**：`git diff bd46d75..HEAD` 未改 `DocStore`/照片文件管理；
  `DocModelCore` 的照片行分支（`insertPhotoLine`、两步删除、`normalizeLines` 照片分支、
  `toPlainText` 跳过照片行）保持原样；照片单测 12 条仍全绿。
- **导出、txt、搜索文本口径不动**：`ExportCore`、`ExportPage`、`ExportService`、`ExportTemplate`、
  `DocumentViewPage`、`DocStore.plainTextOf` 均无改动。
- **旧文档各行色带不变**：旧 `DocLine` 无 `runs` 时渲染仍取 `ribbon`（4904 中旧红/蓝行未变）；
  载入时 `validRuns` 校验长度不符即丢弃，不会把老文档误判为多色。
- **`CandidateBar` 死代码不动**：diff 文件列表中无该文件。
- **除五项外的打字页行为不变**：改动仅 `KeyGrid`（空格重复）、`Parts26`（纸面多色 Span＋候选条）、
  `DocModel*`（runs/soft）、`Index`（字宽/刷新链/换行软标记/翻页字体）。唯一可感知的连带变化是
  F2 范围默认 monospace 行容量 32→30（见 F2 说明）；字号变更也复用 `mergeSoftAndRewrap`
  （自动换行续行会随字号重排，显式回车行不动）。
- **新增字符串键**：无。未新增资源键；无 `.bak` 文件入库。

## 5. 已知缺口

1. 候选栏字体跟随的是**实际渲染通用族**（monospace/serif/cursive），而非 17 个字体名各自的字形；
   这是字体注册平台限制（批 54 既有结论），不是本批引入。候选栏现已与纸面/键盘同源。
2. F2 的字宽表按通用族缓存；同族内换字体（如 Shadows↔PatrickHand）纸面字形本就相同，
   行宽不变属预期。导入字体无 ttf/系统表，按实测通用族字宽处理。
3. 长按空格 85ms 快于部分机型的落字节拍（约 110–120ms），松开后落字队列会继续排空已按键，
   总数与按住期间的重复次数一致，不会多落；不是丢字。
4. 换装页色带入口只做了「选蓝→新行蓝色」的实拍，未对三色逐一拍；链路与顶盖拨片同为 `applyRibbon`。
5. 门图/四区像素基线未在本批重拍——本批改动不触及门图四区（纸面文字之外），
   且未在默认短内容下改变布局；建议 Kit 复核时按 §5 仪式复跑。

## 6. 附：node 静态套件现状

`node --test tools/tests` 有 8 项失败，均为 main `bd46d75` 既有漂移，与本批改动无关：
`CanvasTypewriter.ets` 不存在（3 个文件级 ENOENT）、`SettingsPage/SettingsRow dailyGoal`、
`Index 缺 typewriter__function_row`、`CustomizePage fontSize @Prop` 形态、字号两例。
已核对基底：`CanvasTypewriter.ets` 在 bd46d75 即不存在、`typewriter__function_row` 在 bd46d75
的 Index 中也为 0 匹配。本批要求的 Hypium 本地单测（49 条）BUILD SUCCESSFUL。
