# 回车 收藏页 3D 查看器 · P2 完工报告

- 日期：2026-12-03
- 分支：`3d-viewer-p2`（基底 `3b2d4124`，**未合 main**，等 Kit 复核后由 Kit 合）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\3d-viewer-p2`
- 设计稿：`C:\Users\13359\design-draft-3d-viewer-v2.md`（v2 已批准；本批以 D6 D7 为主）
- P2 范围：设计 §5 P2——`Camera.raycast` 点选高亮、零件 List（6 行 Toggle 显隐＋行点按定位）、
  爆炸 Slider 0–100（位移移植 preview.html）
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`
  （均 API 26 / HarmonyOS 7，屏幕常亮已开）
- 构建：DevEco 26（`G:\DevEco Studio 26\DevEco Studio\sdk`）`hvigorw assembleHap`，signed HAP

## 0. 结论摘要

| 项 | 结果 |
|---|---|
| E0 准入与清理 | 基底 HEAD `3b2d4124` 一致；P1 工作树已删（分支 ref 保留）；引导期望改 4 条 |
| 点选高亮 | 完成：raycast→上溯 6 顶层部件→节点级三件套（缩放脉冲＋相机框住＋信息条），不改材质；点空白清除 |
| 零件 List | 完成：6 行，左侧点按定位高亮，右侧 Toggle 显隐；两块命中区为兄弟节点，互不干扰 |
| 爆炸 Slider | 完成：0–100，位移＝preview.html `explodeDir × amount`（模型本地坐标） |
| 复位语义 | 完成：视角＋爆炸＋高亮全复位；显隐保持用户设置（按任务书口径） |
| 文案 | base 与 zh_CN 各新增 13 键；`viewer_hint` 改回「拖动旋转 · 点选零件」 |
| 本地单测 | **76 / 76 通过**（P1 基线 62 ＋ P2 新增 14） |
| Node 静态套件 | **179 tests / 171 pass / 8 fail**，8 项与基线同名，零新增 |
| signed HAP | **152,972,712 B**，MD5 `d8f77650d6589d9b4f6f83b44def8bec`（只记录，不卡门） |
| 量测（只记录） | `Scene.load` 平板 52ms／手机 59ms；viewer ready 309ms／452ms；稳态 60fps |

## 1. 分阶段提交

| 阶段 | 提交 | 内容 |
|---|---|---|
| E0 | `34b1264` | 删 P1 工作树；`GuideCore.stepsExpected` collection_detail→4；静态测试同步 |
| E1 | `074c838` | 点选、零件 List、爆炸 Slider、ViewerCore 纯逻辑、13 键文案 |
| E2 | `f537bbf` | 双机实拍 20 张；预设清高亮时宿主信息条同步修复；量测 |
| E3 | 本报告 | REPORT 落盘、推送远端 |

### 1.1 E0 清理与准入

- 基底 `git rev-parse HEAD` = `3b2d4124561cc048553155a106e5a4a4aa1c8ccb`，与任务书 `3b2d4124` 一致。
- P1 工作树 `.worktrees/3d-viewer-p1` 删除：`git worktree remove` 报目录非空（残留 gitignored 的
  `oh_modules` 等），按任务书手动 `Remove-Item -Recurse -Force` 删净后 `git worktree prune`。
  分支 ref `3d-viewer-p1` 保留，其提交本就在 `3d-viewer-p2` 历史内。主仓与 `topcover-stage0` 未动。
- `viewer_hint` 核对为「拖动旋转」（P1 复核裁决）。
- `GuideCore.stepsExpected`：`collection_detail` 返回 4，其余页仍 3；`allResourceKeys()` 随之覆盖
  `guide_collection_detail_4`。静态测试同步：
  - `guide-core.test.mjs`：每页条数断言改为「收藏详情 4、其余 3」；键总数 `14*3+1+12+14+4+1+4+11`。
  - `guide-keys.test.mjs`：锚点已挂集合补 `collection_detail__viewer`（源码已有 `.id()`）。
- 改后静态套件仍 179/171/8，8 项同名，零新增。

## 2. 实现

| 文件 | 动作 | 说明 |
|---|---|---|
| `entry/src/main/ets/model/ViewerCore.ets` | 改 | 新增爆炸位移表、高亮框住参数、点选/爆炸状态机（纯逻辑，可 Node 单测） |
| `entry/src/main/ets/components/TypewriterViewer.ets` | 改 | 6 顶层部件捕获、raycast 点选、缩放脉冲、相机框住、爆炸位移、节点显隐 |
| `entry/src/main/ets/components/CollectionDetailPage.ets` | 改 | 信息条（名＋说明/提示）、拆解 Slider、6 行零件 List |
| `entry/src/main/resources/base/element/string.json` | 改 | 新增 13 键；`viewer_hint` 改文案 |
| `entry/src/main/resources/zh_CN/element/string.json` | 改 | 同上 |
| `entry/src/test/LocalUnit.test.ets` | 改 | 新增 14 条 ViewerCore 单测 |

不改：收藏网格、打字页、文档模型、零件系统、宿主页两处既有硬编码中文（「收藏」「设为当前机器」）。

### 2.1 纯逻辑（ViewerCore）

- 6 个顶层部件表新增 `explodeX/Y/Z`（preview.html `PART_DEFINITIONS.explodeDir`，模型本地坐标）
  与 `centerX/Y/Z`、`radius`（1920s GLB 离线量测；P3 逐台调）。
- `explodeAmount(percent)`：0–100→0–1，NaN/越界钳制。
- `partExplodeOffset(index, amount)`：`explodeDir × amount`；非法索引返回零位移。
- `nodeExplodeOffset(node, amount)`：按节点名查表。
- `partFocus(index, amount)`：高亮目标＝包围盒中心＋当前爆炸位移，距离＝`radius × 3.2`（不小于 `MIN_DIST`）。
- `ViewerInteraction{explodePercent, selectedPart}` 状态机：
  `interactionSetExplode`（钳制、不改选中）、`interactionSelectPart`（非法索引→-1）、
  `interactionClearPick`（只清选中）、`interactionReset`（爆炸 0＋选中 -1）。
- 常量：`EXPLODE_MAX=100`、`HIGHLIGHT_RADIUS_FACTOR=3.2`、`HIGHLIGHT_PULSE_SCALE=0.03`、
  `HIGHLIGHT_PULSE_MS=480`。

### 2.2 渲染侧（ViewerController / TypewriterViewer）

- 加载完成后按名深度查找 6 个顶层部件，记录原始 `position`（爆炸基准）。
- 点选：`Component3D` 外层 `TapGesture` → 归一化坐标（`localX / areaW`、`localY / areaH`）→
  `Camera.raycast` → 沿 `parent` 上溯到 6 顶层部件。`gestureMoved` 抑制「拖完误选」
  （P0 实发缺陷，本批沿用并复测：手机日志 `tap suppressed after drag`）。
- 高亮三件套（材质不动）：
  1. 节点 `scale` 脉冲 1.0→1.03→1.0，480ms 两轮（`setInterval` 16ms）；
  2. 相机目标移到部件中心（含爆炸位移），距离按半径收紧；
  3. 宿主信息条显示零件名＋一句说明。
- 爆炸：`node.position = base + explodeDir × amount`，纯展示位移，不写回任何文件。
- 显隐：`node.visible`，仅影响对应部件。
- 自动旋转：选中部件期间不恢复（信息条可见时用户正在读说明，D8）；预设/复位/点空白按规则启停。

### 2.3 宿主页（CollectionDetailPage）

D11 纵向顺序：viewer → 信息条 → 视角 chip → 拆解 Slider → 自动旋转/复位 → 零件 List（6 行）。
- 信息条：未选中显示 `viewer_hint`（「拖动旋转 · 点选零件」）；选中显示零件名（金）＋说明（次字色）。
- 拆解 Slider：`Slider 0–100 step 1`，左侧「拆解」，右侧百分比，金色滑轨。
- 零件 List：每行左侧（名＋说明）为独立可点区，右侧 Toggle 为兄弟节点——Toggle 点击不会冒泡触发定位。
- 复位按钮：`viewerCtl.reset()` ＋ `explodePercent=0` ＋ `selectedPart=-1`。

### 2.4 文案（base 与 zh_CN 各 13 键）

`viewer_explode`＝拆解；6 个零件名：机身／顶盖／字臂组／字车滚筒／键盘／纸张；
6 个说明：机身底座与框架／顶部盖板／字臂排列成的扇面／托纸的字车与滚筒／键帽阵列／卷在滚筒上的纸。
`viewer_hint` 由「拖动旋转」改为「拖动旋转 · 点选零件」。

## 3. 双机验证矩阵

截图号 `docs/shots/`；平板 1600×2560、手机 1224×2776。

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 点选前（整机、提示条） | 通过 | 通过 | 5139 / 5148 |
| 点选后（信息条＋相机框住） | 通过（机身） | 通过（机身） | 5140 / 5149 |
| 列表行点按定位 | 通过（字臂组） | 机制同（点选已验） | 5141 |
| 列表 Toggle 显隐（键盘 off） | 通过 | 通过 | 5142→5143 / 5157→5158 |
| 爆炸 0 | 通过 | 通过 | 5144 / 5150 |
| 爆炸 50 | 通过 | 通过 | 5145 / 5151 |
| 爆炸 100 | 通过 | 通过 | 5146 / 5152 |
| 复位清爆炸＋高亮＋视角 | 通过（Slider 回 0） | 机制同 | 5147 |
| 手机拖拽清 chip | — | 通过（正面选中→拖动后全暗） | 5153→5154 |
| 引导第 4 步（spotlight 命中 viewer） | 通过 | 通过 | 5155 / 5156 |
| 显隐与点选互不干扰 | 通过（切 Toggle 后信息条仍为字臂组） | 通过（切 Toggle 后信息条不变） | 5142/5143、hilog |

关键 hilog（TAG `TypewriterViewer`）：

```
平板 raycast hit node=body_side_wall_left path=/rootNode_/AuxScene/typewriter_1920s_upright/body_frame/ count=5
平板 highlight part=body_frame dist=0.539
平板 highlight part=typebar_basket dist=0.251
平板 visible part=keyboard on=false / on=true
手机 raycast hit node=body_front_u_facade path=.../body_frame/ count=4
手机 highlight part=body_frame dist=0.539
手机 tap suppressed after drag
手机 visible part=keyboard on=false
```

## 4. 量测（只记录，不卡门）

| 指标 | 平板 | 手机 | 口径 |
|---|---|---|---|
| `Scene.load` 完成 | 52 ms | 59 ms | hilog `Scene.load ok … ms=` |
| 页面就绪（含相机/三灯/部件捕获） | 309 ms | 452 ms | hilog `viewer ready ms=` |
| 稳态旋转 | 60.0 fps | 60.1 fps | `displaySync` 1s 窗口 |
| signed HAP | 152,972,712 B | 同左 | MD5 `d8f77650…` |

口径说明：帧率为显示帧回调率，不是 GPU 帧时间（沿用 P0/P1）；按用户 2026-12-03 令只量测记录。

## 5. 测试

- 本地单测：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug test --no-daemon`
  → BUILD SUCCESSFUL；`Tests run: 76, Failure: 0, Error: 0, Pass: 76`（62 基线＋14 新增）。
- P2 新增 14 条：
  - 爆炸：`explode_amount_clamps_to_unit`、`explode_offset_table_matches_preview_values`、
    `explode_offset_zero_at_rest_and_invalid_index`、`node_explode_offset_looks_up_by_node_name`；
  - 节点映射：`every_part_node_maps_back_to_its_index`；
  - 高亮框住：`part_focus_uses_center_and_radius`、`part_focus_tracks_explosion_offset`、
    `highlight_pulse_constants_are_documented_values`；
  - 点选/爆炸状态机：`default_interaction_is_whole_machine_no_pick`、
    `interaction_explode_clamps_and_keeps_pick`、`interaction_select_rejects_invalid_index`、
    `interaction_clear_pick_keeps_explode`、`interaction_reset_clears_explode_and_pick`；
  - 复位清全部：`reset_clears_view_explode_and_highlight_together`。
- Node 静态套件：`node --experimental-strip-types --test tools/tests/*.mjs`
  → **179 / 171 pass / 8 fail**；8 项与基线同名（arch-single-drive-p20、字号两项、CustomizePage、
  frame-clock-p17、gpu-crash-fix、anchorId 唯一性、每日目标行），**零新增**。

## 6. 铁律核对

- **用户可见中文名**：`typebar_basket` → 「字臂组」；新增代码无「字杆篮／字篮／字杆／旋钮」。
  1920s 史实文案内的「字杆篮」属 §2.4 例外，未改。内部节点英文名不变。
- **高亮不改材质**：只用节点 `scale` 与相机，未触碰 emissive（材质跨部件共享，emissive 方案作废）。
- **图标**：复位按钮仍用系统 `SymbolGlyph($r('sys.symbol.arrow_counterclockwise'))`；本批未新增图标。
- **文案**：新增 UI 文案全部走 string.json（base＋zh_CN 各 13 键）；宿主页两处既有硬编码未动。
- **导航/沉浸式**：未新增页面、未改导航；详情页仍走 PageShell/§2.10。
- **范围**：未碰打字页、文档模型、零件系统、收藏网格。
- **隐私**：无网络、无遥测，模型全离线。
- **工作树**：只在 `.worktrees/3d-viewer-p2` 内改动。

## 7. 已知缺口（如实报缺）

1. **小部件框住偏近**：字臂组 `dist=0.251`（＝半径 0.0785×3.2，且被 `MIN_DIST=0.24` 兜底），
   相机几乎贴进部件内部，辨识度一般。P0 已记录同一缺口；按设计属 P3「逐台取景/按部件取景」范畴，
   本批未调。
2. **手机 chip 行「键盘」右端被裁**（可横向滚动），P0/P1 既有，本批未改。
3. **爆炸与高亮的模型基准是 1920s 量测值**：`center/radius` 为 1920s GLB 离线量测，五台共用；
   `explodeDir` 来自 preview.html 通用定义。其余机型的高亮框住精度待 P3 逐台校准。
4. **复位不恢复显隐**：按任务书「复位清爆炸加高亮加视角」实现；P0 测试页曾顺带把显隐全开，
   本批按任务书口径未恢复显隐。
5. **帧率为回调率**，非 GPU 帧时间；本批未做 GPU profiler。
6. **手机显隐截图**：手机屏高无法同时容纳 viewer 与键盘行，5157/5158 用「固定正面视角下
   键盘有/无」呈现（切换动作本身由 hilog `visible part=keyboard on=false` 佐证）；平板 5142/5143
   同时可见 Toggle 与模型变化。
7. **点选高亮脉冲为瞬时动画**（480ms），截图为动画结束后状态；脉冲本身由代码参数与 P0 实测背书，
   静态截图不体现脉冲过程。

## 8. 证据索引

截图（`docs/shots/`）：

| 号 | 内容 |
|---|---|
| 5139 | 点选前（平板） |
| 5140 | 点选后：机身（平板） |
| 5141 | 列表行定位：字臂组（平板） |
| 5142 / 5143 | 键盘显隐前／后（平板，正面视角、自动旋转关） |
| 5144 / 5145 / 5146 | 爆炸 0／50／100（平板） |
| 5147 | 爆炸 100 后复位（平板，Slider 回 0） |
| 5148 / 5149 | 点选前／后：机身（手机） |
| 5150 / 5151 / 5152 | 爆炸 0／50／100（手机） |
| 5153 / 5154 | 正面 chip 选中／拖动后 chip 清除（手机） |
| 5155 / 5156 | 引导第 4 步（平板／手机） |
| 5157 / 5158 | 键盘显隐前／后（手机，固定正面视角） |

原始日志：hilog TAG `TypewriterViewer`（`Scene.load ok`、`viewer ready`、`raycast hit`、
`highlight part`、`visible part`、`tap suppressed`、`rotate fps`）。

## 9. 提交与远端

- E0 `34b1264` 清理 P1 工作树、收藏详情引导期望改为 4 条
- E1 `074c838` 点选高亮、零件列表与拆解 Slider
- E2 `f537bbf` 双机验真截图与预设清除高亮同步
- E3 本报告
- 推送 `git push origin 3d-viewer-p2` 后以 `gh api` 核对远端 HEAD（见交付消息）。
- **未合 main**，等 Kit 复核后由 Kit 合 main。
