# 回车导出与文稿五项修复 · 验真报告

- 分支：`export-dossier-fixes`（基底 main `8578410`，不合 main，等 Kit 复核）
- 日期：2026-12-03
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\export-dossier-fixes`
- 设备：平板 MLR-AL10 `192.168.5.133:42355`（1600×2560）；手机 ADA-AL00U `2UCUT24724009680`（1224×2776）
- 构建：`hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`，**136,771,191 B**；双机 `hdc install -r` 均
  `install bundle successfully`，装的是同一份最终 HAP。
- 单测：`hvigorw ... test --no-daemon` → **BUILD SUCCESSFUL**；`test_result.txt` 49 条 **全部 Success**、0 失败
  （与基线 49 条全绿一致，零新增失败）。
- Node 静态套件：`node --test tools/tests` 在基线与 HEAD 均为 **同样 8 项失败**（CanvasTypewriter 已退役 3 项文件级 ENOENT、
  字号 2 例、CustomizePage、anchorId、SettingsPage dailyGoal），本批**零新增失败**（已在 `8578410` 归档副本上复跑对照）。
- 提交：`57332e9`（E0）、`9eed99a`（E1）、`6e79f6a`（E2）、`ad6697a`（E3）、`2cbd946`（E4）、`19c1b97`（E5），
  本报告随后提交。实拍编号 4938–5063。

## 1. 结论

五项缺陷均在基线 `8578410` 真机复现，修复后双机逐项验收通过：

| 项 | 修前 | 修后（平板＋手机） |
|---|---|---|
| E1 导出槽 | 点槽只闪 300ms 纸片；文件落应用私有 exports，用户找不到；图片静默回落 txt；空文档照导空文件、无反馈 | 纸张沿弧线飞入槽口（约 640ms，落槽回弹）后才导出；结果卡常驻，含保存位置与分享；图片走模板链；空文档不飞、直接提示 |
| E2 卷宗→文稿 | 用户可见「卷宗」15 个资源值＋12 处字面量 | 全部改「文稿」；代码标识符/注释/词表不动；零残留 |
| E3 详情页点按 | 点卡进文档视图、右下「编辑」进打字机、右上角另有「查看」 | 点卡进打字机；右下「预览」进文档视图；右上「查看」删除；⋯ 菜单同步 |
| E4 纸张查看页 | 左上「文档」；所有纸拍平成一页；零内容仍画空白纸 | 左上「纸张」；归档纸＋当前纸逐张成卡；零纸张无占位；标题页保持 |
| E5 字体 | 17 款只有 3 种渲染（mono/serif/cursive 分组），导入字体也落 cursive | 17 款逐款真实生效；导入字体生效且重启保留；设置页选中即生效 |

## 2. 缺陷复现 → 根因 → 修复 → 修后量测

### E1 打字页右上角导出槽重做

**修前复现（平板 4938–4954／手机 4955–4975）**

| 场景 | 用户所见 | 文件落点 |
|---|---|---|
| txt | 点槽后纸片向上滑出约 300ms，随后无提示 | 应用私有 `filesDir/exports/carriage-*.txt` |
| pdf | 同上；PDF 走 `buildPdf` 纯文字路径（非导出模板） | 同上 `.pdf` |
| 图片 | 「图片直出暂不支持，已改为导出纯文本」2.2s，实际落 `.txt` | 同上 `.txt` |
| 空文档 | 无空文档判定，直接导 0 字节 txt | 同上 |

**根因**：`directExport` 只做「写私有目录＋300ms 滑出动画」；无结果态、无保存位置、无分享；图片分支硬编码回落 text；
`lastExportFormat` 只在内存、跨启动丢失；PDF 未走导出模板。

**修复**

- `onExportSlot`：先 `flushSave`；空文档（`docHasText` 为假）不飞、直接弹结果卡；有内容则 `playSlotFlight`。
- 飞行：纸张副本从纸区原位起飞，两段上抛弧线（控制点夹在屏内）＋落槽下沉回弹，约 640ms；飞行期间真纸隐去
  （`Carriage26.paperHidden`），观感是同一张纸离机。旧 40vp 滑出动画删除，两者不并存。
- 落槽后 `runSlotExport`：text＝整篇纯文本；pdf＝逐纸模板 PNG 合成多页 PDF；image＝当前纸模板 PNG（走
  `ExportService.buildPngTemplate`＋`ExportTemplate`，不再回落纯文本）。
- 产物先留沙箱 `filesDir/exports` 供分享，再走 `FileHelper.saveBytes` 系统保存器让用户选可见位置；结果卡常驻：
  「已导出 · 格式」、保存位置（如 `Download/回车-…pdf`）、[保存到本地] [分享] [关闭]；分享只显示「已调起分享」。
- 格式持久化：新增 prefs 键 `export.lastFormat`（text/pdf/image），跨启动沿用；导出页保存也同步写。

**修后量测（平板）**

- 结果卡：4980（纯文本，含 Download 路径与分享入口）、4984（PDF）、4986（图片）、4987（空文档「无法导出」）。
- 分享：`ShareService share panel shown`，卡片显示「已调起分享」（4981／4982）。
- PDF 直出与导出页同产物：2 页 2,863,433 B；图片直出 1,367,164 B，无回落日志。
- 飞行帧（同一实现 2.5× 慢放取帧，正式 640ms）：**4992**（弧线中段）、**4993**（接近槽口）、**4994**（弧顶），
  三张哈希互不相同、均为打字页；正式构建 hilog `slot flight start→land = 641ms`。
- 手机：5056（空文档结果卡）、5058（飞行 641ms＋纯文本导出）、5059（结果卡 `Download/回车-aabb-….txt`）。

**已知取舍**：点槽导出会自动打开系统保存器（用户选位置）；取消保存不算失败，卡片显示「已导出，但还没有保存到本地」，
仍可再次保存或分享。图片只出当前纸，PDF 出整篇逐纸，纯文本出整篇——与导出页同口径。

### E2 卷宗改名文稿

- `base/element/string.json` 15 个值、`zh_CN/element/string.json` 1 个值（整文稿）改为「文稿」。
- 代码内用户可见字面量 12 处：主页底栏、文稿页（新建文稿／还没有文稿／给文稿起个名字／未命名文稿）、
  文稿内页（删除文稿／文稿里的 N 张纸／移出文稿／重命名文稿／给文稿起个名字）。
- 代码标识符（`DossierPage`／`dossierId`／`GUIDE_PAGE_DOSSIER` 等）与注释未动；拼音词表词条「卷宗」保留。
- 复核：脚本扫描 `entry/src/main/ets` 全部字符串字面量，含「卷宗」者 **0**；资源（除 rawfile 词表）含「卷宗」者 **0**。
- 实拍：4995／5044（平板主页「文稿」）、4996（文稿页）、4997（文稿内页）、5053（手机主页「文稿」）。

### E3 文稿详情页点按互换

- 点纸卡缩略图 → 打字机（原文档视图）；卡片右下角「编辑」→「预览」进文档视图；缩略图右上角「查看」金字整块删除。
- ⋯ 纸菜单同步：预览（文档视图）／编辑（打字机）／重命名纸／删除／取消。
- `doc_view` 资源值由「查看」改「预览」（仅本页使用）。
- 实拍：4998（右下「预览」、无右上「查看」）、4999（点卡进打字机，`p26_stage`）、5000（预览进文档视图，
  `document_view__content`）、5001（⋯ 菜单：预览／编辑）；手机 5062／5063 同验。

### E4 纸张查看页

**修前复现**：左上角「文档」；正文把归档纸与当前纸拍平成**一页**；零内容文档仍画一张空白纸占位（平板 5002，手机 5003）。

**修复**

- 页标题 `page_document` 值改「纸张」。
- `DocumentViewPage` 新增 `sheetGroups`：归档纸（换纸顺序）＋当前纸，逐张成卡渲染，有几张显示几张；
  空白纸不渲染，零纸张时右侧/下方为空、无占位。
- 标题页（标题／日期／封面照片／添加照片）保持原实现，未改；照片行渲染仍走原 `bodyLine` Image 分支。

**修后量测**：5004（平板 2 张纸＝两张独立纸卡）、5005（平板零纸张＝右侧空）、5006（手机 1 张纸）；
E7 双机：5049／5050（平板 2／0 张）、5060／5061（手机 1／0 张）。

### E5 字体

**修前复现**

- 换装页 17 款内置字体清单：5025／5036／5037；字体管理页初始无导入字体（5026），后从 Download 导入
  CaveatTest.ttf（5029／5030）。
- 字体条连点 17 次、逐款拍纸面：**只有 3 种渲染**——mono 组（CourierPrime／SpecialElite／AnonymousPro／
  SpaceMono／XanhMono）、serif 组（IMFellEnglish／NotoSerifSC／LXGWWenKai／ZhuqueFangsong／LongCang）、
  cursive 组（MaShanZheng／ZhiMangXing／Caveat／Kalam／PatrickHand／ShadowsIntoLight／HomemadeApple）。
  同组内相邻帧逐像素差 0.000–0.07（仅光标/JPEG 噪声），跨组差 11–18。证据 5040–5043。
- 导入字体应用后纸面仍是 cursive，字体牌还停在上一款「Homemade Apple」（5031／5032）。

**根因**

1. `genericFamilyFor` 把 17 款压成 3 个系统通用族：7 款手写体全落 `cursive`，同族内互不可分；5 款等宽、5 款衬线同理。
2. 导入字体族名不在 `FONTS` 表，渲染仍走 `genericFamilyFor` → `cursive`，所以导入字体看起来没生效。
3. 历史结论（批 51–53）是 `UIContext.registerFont` 注册后渲染不生效；SDK 在 `registerFont` 注释里明确建议改用字体引擎
   `text.FontCollection.loadFontSync`。本次改走该通道，17/17 加载成功，真实字体渲染生效。

**修复**

- `FontService` 新增 `loadBundledViaEngine()`（17 款随包字体，`@kit.ArkGraphics2D` 的
  `text.FontCollection.getGlobalInstance().loadFontSync`）；`registerFromFile` 也先走 loadFontSync，保留旧 registerFont 兜底；
  记录 `engineLoaded`。
- `Index.genericFamilyFor` 优先返回引擎已加载的真实族名；只有加载失败才回落旧的三通用族。
- `applyMachineFont` 导入字体分支同步字体牌（显示原文件名，去掉 `imp-<ts>-` 前缀）；`cycleFont` 轮换表加入已导入且
  注册成功的字体（17+N）。
- `measureAdvance`、纸面、候选栏、键盘 overlay、导出模板同源使用实际族名。

**修后量测**

- 17 款 `advEng` 共 16 种取值（CourierPrime 与 SpaceMono 同为 10.11，实测值非笔误）：10.11／8.85／8.68／9.26／10.11／
  8.42／9.44／9.10／8.01／6.48／6.47／6.57／6.88／8.43／7.00／6.91／9.33；逐款纸面截图 5008–5024 互不相同
  （相邻帧 diff 均非零）。
- 导入字体：`loadFontSync private ok imp-…-CaveatTest`；应用后纸面 Caveat、字体牌 CaveatTest（5033）；重启后仍生效。
- 设置页点选 Kalam → 回打字页纸面 Kalam、字体牌 Kalam（5038／5039）。
- 字体条轮换 18 项（17 内置＋1 导入），从导入字体下一款回到 CourierPrime（hilog `idx 0/18`），5034／5035；
  手机 17 项（无导入字体）轮换 Kalam→PatrickHand（5055／5046 同源日志）。

## 3. 双机实拍索引

### 平板（1600×2560）

| 编号 | 场景 |
|---|---|
| 4938–4954 | E1 修前：txt／pdf／图片／空文档四态复现 |
| 4976／4980 | E1 修后：打字页／纯文本结果卡（保存位置＋分享） |
| 4981／4982 | 分享面板／「已调起分享」 |
| 4983–4986 | PDF 结果卡／图片结果卡 |
| 4987 | 空文档「无法导出」 |
| 4992–4994 | 飞行帧（2.5× 慢放取帧）：中段／近槽口／弧顶 |
| 4995–4997 | E2：主页／文稿页／文稿内页「文稿」 |
| 4998–5001 | E3：卡片「预览」／点卡进打字机／预览进文档视图／⋯ 菜单 |
| 5002–5006 | E4：空文档修前／手机一张纸修前／平板两张纸／平板零纸张／手机一张纸 |
| 5008–5024 | E5：17 款字体逐款纸面 |
| 5025–5039 | E5：换装页字体清单／字体管理／导入／应用／重启／轮换／设置页选 Kalam |
| 5040–5043 | E5 修前：同组字体逐像素相同 |
| 5044–5052 | E7：主页「文稿」／字体轮换／槽导出结果／纸张 2 张／0 张／点卡进打字机／预览 |
| 5049／5050 | E7：纸张查看 2 张／0 张 |

### 手机（1224×2776）

| 编号 | 场景 |
|---|---|
| 4955–4975 | E1 修前四态复现 |
| 5003／5006 | E4 修前一张纸／修后一张纸 |
| 5053–5059 | E7：主页「文稿」／字体轮换／空文档结果卡／槽导出飞行＋纯文本结果卡 |
| 5060／5061 | E7：纸张查看 1 张／0 张 |
| 5062／5063 | E7：点卡进打字机／预览进文档视图 |

## 4. E6 不动项核对

- `git diff 8578410..HEAD` 对 `ExportTemplate.ets`、`DocStore.ets`、`DocModelCore.ets`、`DocModel.ets`、
  `CandidateBar.ets`、`entry/src/main/resources/rawfile/**` **全部为空**（无改动）。
- 照片插入封面与正文：`DocModelCore`／`DocStore` 的照片逻辑未动；`DocumentViewPage` 只改正文分组渲染，
  标题页照片卡（添加／替换／移除／二次确认）与照片行 `bodyLine` Image 分支保持原样；照片单测 12 条全绿。
- 换色与换字体刷新链：`DocModelCore`（runs）、色带相关文件未动；换字体刷新仍走 `refreshAfterFontChange` 原链，
  仅把渲染族从「通用族」换成「引擎已加载的真实族名」。
- 键名：`string.json` 无删除/改名，新增 15 个 `slot_export_*` 键；prefs 新增 `export.lastFormat` 一个键。
- 素材：rawfile 零改动。

## 5. 已知缺口

1. **飞行首帧/弧线**：`uitest screenCap` 单帧约 0.55s、落帧时机不可控，正式 640ms 动画无法直接抓帧；证据 4992–4994
   用**同一实现**的 2.5× 时间倍率取帧（轨迹/关键帧/回弹同源），正式速度由 hilog 641ms 证明。首帧与流畅度仍建议由
   用户录屏确认（与 AGENTS「动画取证工具边界」一致）。
2. **E5 键盘与候选栏**：键帽 overlay 与候选栏跟纸面同源字体（批 54／F5 既有设计），换手写体时键盘也会变成手写体；
   本批未改该口径。若用户希望键盘固定为打字机体，需要单开一项改 `overlayFontFamily` 的来源。
3. **E5 CJK 全量**：中文 17 款逐款字形未全部实拍（已见 MaShanZheng 的中文笔形，5017）；`advCjk` 各字体均为 1em，
   中文宽度不变属预期，字形差异需逐款中文样张才能穷尽。
4. **导入字体大小上限**：现有 20MB 上限未改；设备 Download 里 25.81MB 的字体按设计被拒（「文件超过 20MB」）。
5. **E1 保存器**：每次点槽导出都会打开系统保存器；若用户取消，文件只在应用沙箱（结果卡可分享/再保存）。
   这是「保存位置可见」与「一键直出」之间的取舍，待用户确认是否接受。
6. **Node 静态套件**：8 项失败为基线与 HEAD 共有的既有漂移，本批零新增（已在 `8578410` 归档副本复跑对照）。
7. **手机飞行帧**：未在手机补抓慢放帧（动画代码与平板同一份，hilog 641ms 已证）；如需双机动画帧可再补一次慢放构建。
