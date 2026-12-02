# 导出与文稿五项修复 · 进度

分支 `export-dossier-fixes`，基底 main `8578410`。实拍编号从 4938 起。单测基线 49 条全绿零新增失败。

| 阶段 | 状态 | 说明 |
|---|---|---|
| E0 落仓 | 完成 | 任务书与进度文件落仓，提交 57332e9 并推送 |
| E1 导出槽重做 | 实现完成，双机验收进行中 | 飞入动画＋结果卡＋图片模板链＋格式持久化 |
| E2 卷宗→文稿 | 完成 | 用户可见文案 15 个资源键＋zh_CN 1 键＋12 处代码字面量 |
| E3 详情页点按互换 | 完成 | 点卡进打字机、右下角「预览」进文档视图、右上角「查看」已删、菜单同步 |
| E4 纸张查看页 | 完成 | 左上角「纸张」；按实际纸张逐页渲染；零纸张不显示占位；标题页保持 |
| E5 字体 | 完成 | 根因：通用族映射把 17 款压成 3 组；改用 FontCollection.loadFontSync 后 17 款＋导入字体真实生效 |
| E6 不动项核对 | 完成 | ExportTemplate／DocStore／DocModelCore／DocModel／CandidateBar／rawfile 零改动；键名无删除；照片/换色链未动 |
| E7 双机验真 + REPORT | 完成 | 49 条单测全绿；双机 E1–E5 实拍；REPORT 落 `export-dossier-fixes-REPORT.md` |

## 记录

### E1 导出槽重做（2026-12-03）

**修前双机复现（平板 4938–4954／手机 4955–4975）**

| 场景 | 修前用户所见 | 文件落点 |
|---|---|---|
| txt | 点槽后纸片向上滑出约 300ms，随后无任何提示 | 应用私有 `filesDir/exports/carriage-*.txt`，用户找不到 |
| pdf | 同上；PDF 走 `buildPdf` 纯文字路径（非导出模板） | 同上，`.pdf` |
| 图片 | 提示条「图片直出暂不支持，已改为导出纯文本」2.2s，实际落 `.txt` | 同上，`.txt` |
| 空文档 | 无空文档判定，直接导出一个 0 字节 txt（有图转文提示时附带） | 同上 |

**修后实现**

- 点槽 → `flushSave` → 空文档直接给结果卡（不飞）；有内容则纸张从纸区原位沿弧线飞入槽口（约 640ms，两段贝塞尔式上抛＋落槽下沉回弹），落槽后才执行导出。
- 飞行期间真纸隐去（`Carriage26.paperHidden`），飞行副本从纸的原位起飞，观感是同一张纸离机；旧 40vp 滑出动画已删除，两者不并存。
- 格式沿用上次格式并落 prefs（`export.lastFormat`，跨启动保留）：text＝整篇纯文本；pdf＝逐纸模板 PNG 合成多页 PDF；image＝当前纸模板 PNG。图片不再回落纯文本。
- 导出后结果卡常驻：标题「已导出 · 格式」、保存位置（如 `Download/回车-…pdf`）、[保存到本地] [分享] [关闭]；分享走 `ShareService` 沙箱副本，只显示「已调起分享」。
- 系统保存器取消不算失败，卡片转为「已导出，但还没有保存到本地。」，仍可再次保存或分享。

**修后证据（平板）**

- 结果卡：4980（纯文本，含 Download 路径与分享入口）、4984（PDF）、4986（图片）。
- 分享入口：系统分享面板调起（`ShareService share panel shown`），卡片显示「已调起分享」。
- 空文档：4987（「无法导出／纸上还没有字」），hilog `export slot: empty document, no flight`。
- 飞行帧（同一实现 2.5× 慢放取帧，正式速度 640ms）：4992（弧线中段）、4993（接近槽口）、4994（弧顶），三张哈希互不相同；取帧后已恢复 1× 并重新构建。
- hilog：`slot flight start from=(336.8,314.5) to=(603.7,70.8)`、`slot flight land elapsed=1600`（慢放）／正式 `elapsed=641`；PDF 直出与导出页同产物（2 页 2,863,433 B）。
- 手机：空文档结果卡与 txt 直出已复验；PDF／图片与飞行帧待 E7 双机收口。

### E2 卷宗→文稿（2026-12-03）

- `base/element/string.json` 15 个值、`zh_CN/element/string.json` 1 个值（export_range_dossier）全部改为「文稿」。
- 代码内用户可见字面量 12 处：主页底栏入口「文稿」、文稿页「新建文稿／还没有文稿／给文稿起个名字／未命名文稿」、文稿内页「删除文稿／文稿里的 N 张纸／移出文稿／重命名文稿／给文稿起个名字」。
- 代码标识符（`DossierPage`／`dossierId`／`GUIDE_PAGE_DOSSIER` 等）与注释未动；拼音词表中的「卷宗」是词条数据，保留。
- 复核：脚本扫描 `entry/src/main/ets` 全部字符串字面量，含「卷宗」者 0；资源（除 rawfile 词表）含「卷宗」者 0。
- 实拍：4995（主页底栏「文稿」）、4996（文稿页「新建文稿／点文稿卡片进入内页」）、4997（文稿内页）。

### E3 文稿详情页点按互换（2026-12-03）

- 点纸卡缩略图 → 打字机编辑（原为文档视图）；卡片右下角「编辑」→「预览」，点按进文档视图；缩略图右上角「查看」金字整块删除。
- ⋯ 纸菜单同步：预览（文档视图）／编辑（打字机）／重命名纸／删除／取消。
- `doc_view` 资源值由「查看」改「预览」（仅本页使用）。
- 实拍：4998（卡片右下角「预览」、无右上角「查看」）、4999（点卡进打字机，`p26_stage` 存在）、5000（点「预览」进文档视图，`document_view__content` 存在）、5001（⋯ 菜单：预览／编辑）。

### E4 纸张查看页（2026-12-03）

**修前复现**：左上角为「文档」；正文把归档纸与当前纸拍平成**一页**；零内容文档仍画一张空白纸占位（平板 5002，空文档右侧整张空纸；手机 5003，一页正文）。

**修后**

- 页标题 `page_document` 值改「纸张」（左上角）。
- `DocumentViewPage` 新增 `sheetGroups`：归档纸（换纸顺序）＋当前纸，逐张成卡渲染，有几张显示几张；空白纸不渲染，零纸张时右侧/下方为空、无占位。
- 标题页（标题／日期／封面照片／添加照片）保持原实现，未改。
- 实拍：5004（平板 2 张纸＝两张独立纸卡）、5005（平板零纸张＝右侧空、无占位）、5006（手机 1 张纸）。

### E5 字体（2026-12-03）

**修前复现**

- 换装页 17 款内置字体清单：5025／5036／5037；字体管理页初始无导入字体（5026），后从 Download 导入 CaveatTest.ttf（5029／5030）。
- 字体条连点 17 次、逐款拍纸面：**只有 3 种渲染**——mono 组（CourierPrime／SpecialElite／AnonymousPro／SpaceMono／XanhMono）、serif 组（IMFellEnglish／NotoSerifSC／LXGWWenKai／ZhuqueFangsong／LongCang）、cursive 组（MaShanZheng／ZhiMangXing／Caveat／Kalam／PatrickHand／ShadowsIntoLight／HomemadeApple）。同组内相邻帧逐像素差 0.000–0.07（仅光标/JPEG 噪声），跨组差 11–18。证据 5040–5043。
- 导入字体应用后纸面仍是 cursive，字体牌还停在上一款「Homemade Apple」（5031／5032）。

**根因**

1. `genericFamilyFor` 把 17 款压成 3 个系统通用族：7 款手写体全落 `cursive`，同族内互不可分；5 款等宽、5 款衬线同理。
2. 导入字体族名不在 `FONTS` 表，渲染仍走 `genericFamilyFor` → `cursive`，所以导入字体看起来没生效。
3. 历史结论（批 51–53）是 `UIContext.registerFont` 注册后渲染不生效；SDK 在 `registerFont` 注释里明确建议改用字体引擎 `text.FontCollection.loadFontSync`。本次改走该通道，17/17 加载成功，真实字体渲染生效。

**修复**

- `FontService` 新增 `loadBundledViaEngine()`（17 款随包字体，`@kit.ArkGraphics2D` 的 `text.FontCollection.getGlobalInstance().loadFontSync`）；`registerFromFile` 也先走 loadFontSync，再保留旧 registerFont 兜底；记录 `engineLoaded`。
- `Index.genericFamilyFor` 优先返回引擎已加载的真实族名；只有加载失败才回落旧的三通用族。
- `applyMachineFont` 导入字体分支同步字体牌（显示原文件名，去掉 `imp-<ts>-` 前缀）；`cycleFont` 轮换表加入已导入且注册成功的字体（17+N）。
- `measureAdvance`、纸面、候选栏、键盘 overlay、导出模板同源使用实际族名。

**修后量测**

- 17 款逐款 `advEng` 互不相同：10.11／8.85／8.68／9.26／10.11／8.42／9.44／9.10／8.01／6.48／6.47／6.57／6.88／8.43／7.00／6.91／9.33；逐款纸面截图 5008–5024 互不相同（相邻帧 diff 均非零）。
- 导入字体：`loadFontSync private ok imp-…-CaveatTest`；应用后纸面 Caveat、字体牌 CaveatTest（5033）；重启后仍生效。
- 设置页点选 Kalam → 回打字页纸面 Kalam、字体牌 Kalam（5038／5039）。
- 字体条轮换 18 项（17 内置＋1 导入），从导入字体下一款回到 CourierPrime（hilog `idx 0/18`），5034／5035。
- 已知（非本批引入）：键盘键帽 overlay 与候选栏跟纸面同源字体（批 54／F5 设计），换字体时一并变化。

### E6 不动项核对（2026-12-03）

- `git diff 8578410..HEAD`：`ExportTemplate.ets`／`DocStore.ets`／`DocModelCore.ets`／`DocModel.ets`／
  `CandidateBar.ets`／`entry/src/main/resources/rawfile/**` 全部为空。
- 照片插入封面与正文：DocStore／DocModelCore 照片逻辑未动；DocumentViewPage 标题页照片卡与照片行 `bodyLine` 保持；
  照片单测 12 条全绿。
- 换色/换字体刷新链：DocModelCore（runs）与色带文件未动；换字体仍走 `refreshAfterFontChange` 原链。
- 键名：无删除/改名，仅新增 15 个 `slot_export_*` 字符串键与 `export.lastFormat` 偏好键；素材零改动。

### E7 双机验真 + REPORT（2026-12-03）

- 单测：`hvigorw ... test` → 49 条全部 Success、0 失败（基线一致）。Node 静态套件基线与 HEAD 同为 8 项既有失败，零新增。
- 平板实拍 5044–5052：主页「文稿」、字体轮换、槽导出图片结果卡、纸张 2 张/0 张、点卡进打字机、预览。
- 手机实拍 5053–5063：主页「文稿」、字体轮换、空文档结果卡、槽导出飞行＋纯文本结果卡、纸张 1 张/0 张、
  点卡进打字机、预览。
- REPORT：`docs/evidence/audit/export-dossier-fixes-REPORT.md`（含缺陷、根因、修复、修后量测、已知缺口）。
