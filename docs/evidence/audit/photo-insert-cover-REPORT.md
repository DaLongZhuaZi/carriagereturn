# 照片插入 · 封面批 C5 验真报告

- 分支：`photo-insert-cover`（基底 main `0eb338d`）
- 日期：2026-12-03
- 设备：平板 MLR-AL10 `192.168.5.133:42355`（1600×2560）；手机 ADA-AL00U `2UCUT24724009680`（1224×2776）
- 构建：`hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon`（`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）
- 安装：双机 `hdc install -r entry-default-signed.hap`（136,585,002 B），均 `install bundle successfully`

## 1. 结论

封面照片的添加、显示、换图、移除（二次确认）在双机均可用；换图后旧文件已删；进回收站不删文件、恢复后正常显图、彻底删除后文件清掉；照片文件被外部删除时视图按无照片显示、不崩；含封面照片导出前弹「本文档含 1 张照片，导出不包含照片」，确认后继续到保存路径选择。构建成功，本地单测 28/28。

C5 期间发现并修复一个真实缺陷：`titleSheet` 的日期层覆盖整张封面，吞掉「添加照片」的点击（双机均复现）。修复为日期层 `.hitTestBehavior(HitTestMode.Transparent)` 后双机点击正常。

## 2. 构建与单测

| 项 | 结果 |
|---|---|
| 构建 | **BUILD SUCCESSFUL in 24 s 846 ms**，41 tasks，0 ERROR（WARN 均为既有项） |
| 产物 | `entry/build/default/outputs/default/entry-default-signed.hap`，136,585,002 B |
| 本地单测 | `hvigorw ... test --no-daemon` → **28 tests / 28 Success / 0 Failure**（原 21 + 本批新增 7） |
| 新增单测 | set/clear coverPhoto、updatedAt、老文档无字段、文件名时间戳＋4 位 hex、随机名唯一性 |

## 3. 双机实拍（截图编号）

截图存 `docs/shots/`，全部为真机 `snapshot_display` 原始分辨率。

| 编号 | 设备 | 场景 | 结果 |
|---|---|---|---|
| 4809_photo_cover_tablet_empty.png | 平板 | 封面无照片态 | 「添加照片」金字行显示在标题与日期之间 |
| 4810_photo_cover_tablet_added.png | 平板 | 选图后 | 120vp 高、Cover 裁剪、圆角 8 的照片显示；下方红色「移除照片」 |
| 4811_photo_cover_tablet_changed.png | 平板 | 点图换图后 | 新照片显示（深色截图），旧文件已从沙箱消失（见 §4） |
| 4812_photo_export_warning_tablet.png | 平板 | 导出提示 | 「本文档含 1 张照片，导出不包含照片」＋继续导出/取消 |
| 4813_photo_export_continue_tablet.png | 平板 | 确认继续 | 进入系统「选择路径」保存面板（导出继续） |
| 4814_photo_remove_dialog_tablet.png | 平板 | 移除确认弹窗 | 标题「移除这张照片？」＋移除/取消 |
| 4815_photo_removed_tablet.png | 平板 | 移除后 | 回到「添加照片」态；无照片、无报错 |
| 4816_photo_missing_file_tablet.png | 平板 | 照片文件被外部删除后重开 | 按无照片显示（添加行），不崩 |
| 4817_photo_after_restore_tablet.png | 平板 | 回收站内 | 文档在回收站列表；此时照片文件仍在 |
| 4818_photo_restored_view_tablet.png | 平板 | 恢复后 | 文档视图正常显示照片 |
| 4819_photo_purged_trash_tablet.png | 平板 | 彻底删除后 | 回收站空；照片文件已清（见 §4） |
| 4820_photo_cover_phone_empty.png | 手机 | 封面无照片态 | 同上 |
| 4821_photo_cover_phone_added.png | 手机 | 选图后 | 封面高度 240→360，照片 120vp 裁剪显示；移除行可见 |
| 4822_photo_export_warning_phone.png | 手机 | 导出提示 | 含 1 张照片提示弹窗 |
| 4823_photo_remove_dialog_phone.png | 手机 | 移除确认弹窗 | 同视觉 |
| 4824_photo_removed_phone.png | 手机 | 移除后 | 回到无照片态 |
| 4825_photo_missing_file_phone.png | 手机 | 照片文件被外部删除后重开 | 按无照片显示，不崩 |

## 4. 文件级证据（沙箱路径、字节数、删除）

沙箱 filesDir 实测：`/data/storage/el2/base/haps/entry/files`（hdc 侧同源路径
`/data/app/el2/100/base/com.dlzz.carriagereturn/haps/entry/files`）。

### 平板

1. **添加**：`imports/photo/1796211494584-f779-screenshot_20261201_225617_com.dlzz.carriagereturn.jpg`，
   `stat` = **1,176,843 B**；文档 JSON `meta.coverPhoto` 同路径。落盘后回读校验通过（界面显示该图）。
2. **换图**：新文件 `1796211622678-0065-screenshot_20261201_000158_com.dlzz.carriagereturn.jpg`，
   **1,437,858 B**；`ls imports/photo` 只剩新文件，旧文件 `…1494584-f779…` **不存在**；JSON `coverPhoto` 已指向新路径。
3. **移除**：`ls imports/photo` → `total 0`；文档 JSON 无 `coverPhoto` 字段；界面回到添加行。
4. **文件缺失**：再次添加 `1796212377384-6d5c-screenshot_20261201_225617_com.dlzz.carriagereturn.jpg`（1,176,843 B），
   `hdc shell rm` 返回 `rc=0`；退出并重开文档视图 → 显示添加行、无崩溃（4816）。
5. **回收站/彻底删除**：添加 `1796212621501-3ba4-screenshot_20261201_225617_com.dlzz.carriagereturn.jpg`（1,176,843 B）；
   删除后 `documents-index.json` 该条 `state=trashed`，**文件仍在**（`stat` 1,176,843 B）；
   恢复后 `state=active`、文件仍在，重开文档视图正常显图（4818）；
   再次进回收站并「彻底删除」后：`documents/` 空、索引 `entries:[]`、`imports/photo` → `total 0`（4819）。

### 手机

1. **添加**：`1796213296879-d0e4-screenshot_20261201_225617_com.dlzz.carriagereturn.jpg`，**1,176,843 B**，
   JSON `coverPhoto` 同路径。
2. **移除**：`imports/photo` → `total 0`，JSON 无 `coverPhoto`。
3. **文件缺失**：添加 `1796213429292-40c1-screenshot_20261201_225617_com.dlzz.carriagereturn.jpg`（1,176,843 B），
   `rm rc=0`；重开视图 → 添加行、无崩溃（4825）。

> 字节数口径：以上数值为 `hdc shell stat` / `ls -l` 的落盘值，与文档 JSON 写入后的同一路径核对；同源图在双机均为 1,176,843 B，与相册原图一致。

## 5. 验收逐条对照

| 验收项 | 结论 | 证据 |
|---|---|---|
| 封面能选图、显图、换图、移除，移除有二次确认 | 过 | 4809/4810/4811/4814/4815（平板）、4820–4824（手机）；换图与移除另有 §4 文件证据 |
| 换图后旧文件删了 | 过 | §4 平板第 2 条：旧路径不存在、新路径存在且字节数一致 |
| 删文档后封面照片文件清了，回收站恢复后照片还在 | 过 | §4 平板第 5 条：trash 文件仍在、restore 后显图（4818）、purge 后文件清（4819） |
| 老文档打开无照片、无报错 | 过 | 移除后 JSON 无 `coverPhoto` 的文档重开正常（4815／4824）；界面无错误行 |
| 照片文件丢了时视图按无照片显示、不崩 | 过 | 4816（平板）、4825（手机）；`rm` 后重开 |
| 含封面照片的文档导出时先提示，确认后继续导出 | 过 | 4812/4813（平板）、4822（手机）；确认后进入保存路径面板 |
| 构建成功，单测全绿零新增失败 | 过 | §2：BUILD SUCCESSFUL；28/28 |

## 6. 实现与设计稿的差异 / 说明

1. **导出提示的落点**：设计稿 C3 写在 `ExportService.ets` 的「导出入口」。本实现保持服务只做字节与计数
   （新增 `ExportService.coverPhotoCountOf(docId)`），实际弹窗放在 `ExportPage` 的保存/分享入口——
   与现有 `saveBytes`／`ShareService` 的服务边界一致；`ExportService` 本身不持 UI。
2. **多 3 个文案键**：任务书列出的 5 个键之外，为错误行与确认按钮新增
   `photo_error`、`photo_error_size`、`photo_export_continue`（文案仍全部走资源，不硬编码）。
3. **C5 修复**：`titleSheet` 日期层原为全幅覆盖层，会吞掉照片卡片点击；加
   `hitTestBehavior(HitTestMode.Transparent)`（仅该层）。修复前双机点击「添加照片」均无响应，
   修复后正常；此改动发生在 C4 之后的验真阶段，`git diff` 仅 `DocumentViewPage.ets` 一行属性。
4. **孤儿清扫**：`sweepOrphanPhotos()` 已在 `EntryAbility.onCreate` 调用并随启动执行（应用正常启动，无异常）；
   但本批无法在真机制造孤儿文件——hdc shell（uid 2000）可以删除沙箱文件，却**无权在 app 沙箱创建文件**
   （`Permission denied`），故「孤儿被清」缺运行时注入证据，只验证了启动调用不崩。代码按 A1 全库扫描
   （含回收站，覆盖 `coverPhoto`／`lines[].photo`／`sheets[][].photo`）。
5. **10 MB 拒收**：代码在拷贝后 `stat` 超限即删拷贝并显示错误行；设备相册未找到 >10 MB 的图片，
   本批未做真机超限样本（留后续；不影响其余验收）。

## 7. 复核返修：手机封面日期被照片遮挡（4821）

**缺陷**：Kit 复核指出手机有照片时封面日期「写于 12 月 2 日」上半截被照片底边遮住（截图 4821）。平板无此问题。

**代码事实与根因**（以实机 dump 为准，非推测）：

- 修复前 `titleSheet` 是 `Stack` 两层：第一层（标题＋照片卡片）`height('100%')`，第二层是日期——
  一个 `height('100%') + justifyContent(End)` 的底边锚定全幅覆盖层。
- 手机正文区是 `Column`：标题页（请求 360vp）＋ 12vp 间隔 ＋ `Scroll.layoutWeight(1)`。
  实机 dump 显示标题页只拿到 **244vp**（卡片 y 404–1227px，density 3.375），
  即固定高度被带权重的 Scroll 挤压；日期随后按「卡片底边 − 24vp」定位，
  正好落到照片/移除行上（照片 y 690–1095px、移除行 1115–1166px）。
- 结论：不是 360 这个数值写错，而是**日期依赖底边定位 + 标题页被压短**两件事叠加。

**修复**（仅 `entry/src/main/ets/components/DocumentViewPage.ets`）：

1. `titleSheet` 取消 `Stack` 双层，改为**单列流式布局**：
   `标题 → 归属 → 照片卡片/移除行 → Blank() → 日期`。日期在移除行之后，物理上不可能与照片重叠。
   `Blank()` 在空间富余时把日期压到卡片底部（保持平板原视觉），空间不足时收缩为 0。
2. 标题页根节点加 `.constraintSize({ minHeight: h })`，与 `.height(h)` 同值，兜住父容器的压缩
   （实测修复后手机标题页恢复精确 360vp：卡片 y 404–1619px）。
3. 删除原日期覆盖层及其 `hitTestBehavior(Transparent)`（不再需要点透层）。
4. 未改手机/平板的调用高度（有照片 360、无照片 240、平板 '100%'），未改打字页、Index 几何、任何其它文件。

**修后实测（手机）**：

| 元素 | bounds（px） | 结论 |
|---|---|---|
| 照片 | y 690–1095 | — |
| 移除照片行 | y 1115–1166 | 在照片下方 |
| 日期 | y 1491–1538 | **完整显示**，在移除行下约 96vp，无遮挡 |
| 标题页卡片 | y 404–1619 | 360vp（修复前 244vp） |

- 手机有照片态 **4821 已重拍**（本报告截图表同编号文件已替换）；4820（无照片）、
  4822（导出提示）、4823（移除确认）、4824（移除后）、4825（缺文件）一并重拍复查，状态与结论不变。
- 平板回归：4809（无照片）、4810（有照片）重拍，日期仍在卡片底部（y 2271–2304px），视觉未变。
- 副作用说明：手机有照片时标题页恢复真 360vp，正文 Scroll 视口相应变矮（约 247vp），正文仍可滚动；
  这是把被压缩的 116vp 还给封面的直接结果，未改正文渲染与滚动逻辑。

**返修后构建/单测**：`BUILD SUCCESSFUL in 26 s 155 ms`；本地单测 **28/28**，零新增失败。

## 8. 不做 / 未验

- 相机直拍、题注、裁剪滤镜、导出带照片、列表缩略图：按设计稿非目标，未做。
- 正文照片行、打字页、Index 几何：按切分点未碰（C4 已核对）。
- `Docs/` 文档无照片字段的「真·历史文档」由现有移除后文档等价覆盖；如需更老的 JSON 样本，可后续补。
