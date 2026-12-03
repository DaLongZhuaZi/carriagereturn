# 回车 收藏页 3D 查看器 · P3 完工报告

- 日期：2026-12-03
- 分支：`3d-viewer-p3`（基底 `bacdc9b`，**未合 main**，等 Kit 复核后由 Kit 合）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\3d-viewer-p3`
- 设计稿：`C:\Users\13359\design-draft-3d-viewer-v2.md`（D9 为主）
- P3 范围：五台逐台取景、逐台高亮/爆炸基准、光照按双机实拍调、遗留项（近距下限、捏合灵敏度、
  手机 chip 行、像素比）与最终全量双机实拍
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`
  （均 API 26 / HarmonyOS 7，屏幕常亮已开）
- 构建：DevEco 26（`G:\DevEco Studio 26\DevEco Studio\sdk`）`hvigorw assembleHap`，signed HAP

## 0. 结论摘要

| 项 | 结果 |
|---|---|
| E0 准入与清理 | 基底 HEAD `bacdc9b` 一致；P2 工作树已删（分支 ref 保留）；主仓与 topcover-stage0 未动 |
| 逐台取景 | 完成：五台各一套默认距离＋6 预设距离＋整机中心/半径＋6 零件包围盒，按 kind 查表 |
| 逐台高亮/爆炸基准 | 完成：高亮 center/radius 逐台；爆炸位移沿用 preview.html 通用方向，中心随逐台表平移 |
| 字臂组框住 | 完成：高亮机位按部件固定并抬高俯角（字臂组 44°），相机不再贴进部件内部 |
| 光照 | 完成：暖光四灯（key/fill/rim/left）＋环境光 0.68；1950s 奶油白未过曝，1920s 黑机身左/背面有轮廓高光 |
| 遗留项 | 近距下限逐台 >0.32；捏合加 0.6 阻尼；手机 6 个 chip 完整入画；像素比上限 2.0→3.0（60fps 不变） |
| 双机实拍 | **123 张**（E1 3 张＋E2 120 张＋raycast 点选 2 张），覆盖五台×6 预设×点选×爆炸三档 |
| 本地单测 | **82 / 82 通过**（P2 基线 76 ＋ P3 新增 6） |
| Node 静态套件 | **179 tests / 171 pass / 8 fail**，8 项与基线同名，零新增 |
| signed HAP | **152,982,122 B**，MD5 `0fb2c943e3270c5d4d964002875eee71` |
| 量测（只记录） | `Scene.load` 平板 85–302ms／手机 121–447ms；稳态旋转 59.5–60.1fps |

## 1. 分阶段提交

| 阶段 | 提交 | 内容 |
|---|---|---|
| E0 | `9af26ff` | 核对基底、删除 P2 工作树、E0 记录 |
| E1 | `a618970` | 五台逐台取景表、高亮机位、光照初调、遗留修正、P3 单测 |
| E2 | `87ca499` | 最终暖光四灯、双机 120 张全量实拍 |
| E3 | 本报告 | REPORT 落盘、推送远端 |

### 1.1 E0 准入与清理

- 基底 `git rev-parse HEAD` = `bacdc9bf5614480b16929b2678c7ceb66989884d`，与任务书 `bacdc9b` 一致。
- P2 工作树 `.worktrees/3d-viewer-p2`：`git worktree remove` 报目录非空（残留 gitignored 的 `oh_modules`），
  手动 `Remove-Item -Recurse -Force` 删净后 `git worktree prune`；分支 ref `3d-viewer-p2` 保留。
- **如实备注**：实测 `main` HEAD 为 `0eb338d`，`git merge-base --is-ancestor bacdc9b main` 返回非祖先，
  即 P2 提交当前尚未进入 `main`（任务书称「P2 已合 main」）。本批按任务书基底 `bacdc9b` 执行，未动 main；
  P2/P3 的归并口径留 Kit 复核时处理。

## 2. 实现

| 文件 | 动作 | 说明 |
|---|---|---|
| `entry/src/main/ets/model/ViewerCore.ets` | 改 | `VIEWER_MODELS` 五台取景表；预设距离逐台；零件包围盒逐台；高亮固定机位；缩放阻尼 |
| `entry/src/main/ets/components/TypewriterViewer.ets` | 改 | 按 kind 取模型参数；高亮机位；捏合阻尼；暖光四灯；像素比 3.0 |
| `entry/src/main/ets/components/CollectionDetailPage.ets` | 改 | 手机 chip 行收紧（12vp 内边距／6vp 间距） |
| `entry/src/test/LocalUnit.test.ets` | 改 | P3 新增 6 条单测，旧接口同步 |

不改：收藏网格、打字页、文档模型、零件系统、宿主页两处既有硬编码中文（「收藏」「设为当前机器」）。

### 2.1 逐台取景表（ViewerCore.VIEWER_MODELS）

量测口径：GLB 节点树**世界坐标 AABB**（含根节点与部件矩阵变换），零件半径＝AABB 半对角线（包围球），
整机半径同理。五台 GLB 根节点均无旋转（+Y 向上、正面 +Z），故相机/高亮目标可直接用世界坐标；
爆炸位移仍加在节点本地 `position`（部件均为根节点直接子节点，本地＝世界）。

默认距离取值规则：按手机 hero 最窄宽高比（内容 322.7×260）与整机竖向投影留约 84% 画幅取紧者；
矮胖机型同时受手机横向约束（约 84% 宽）。因此手机端五台画幅接近，平板端（hero 更宽）短机型左右留白更多。

| kind | 整机中心 (x,y,z) | 整机半径 | 默认距离 | 近距下限 | 6 预设距离（正/右前/左/背/俯/键盘） |
|---|---|---|---|---|---|
| 1920s-upright | 0, 0.1726, 0.0140 | 0.3194 | 0.89 | 0.3833 | 0.8464 / 0.8028 / 0.8028 / 0.8144 / 0.7921 / 0.5131 |
| 1930s-portable | -0.0122, 0.1090, 0.0000 | 0.2636 | 0.61 | 0.3500 | 0.5801 / 0.5502 / 0.5502 / 0.5582 / 0.5429 / 0.4959 |
| 1950s-streamlined | -0.0109, 0.0946, 0.0025 | 0.2786 | 0.68 | 0.3500 | 0.6467 / 0.6134 / 0.6134 / 0.6222 / 0.6052 / 0.4955 |
| 1960s-electric | 0.0463, 0.0977, -0.0063 | 0.2961 | 0.75 | 0.3553 | 0.7133 / 0.6765 / 0.6765 / 0.6863 / 0.6675 / 0.4823 |
| 2020s-modern | -0.0064, 0.0997, -0.0024 | 0.2644 | 0.62 | 0.3500 | 0.5896 / 0.5592 / 0.5592 / 0.5673 / 0.5518 / 0.5114 |

6 个零件包围盒（center + radius）逐台落在 `ViewerCore.VIEWER_MODELS[kind].parts`，顺序与 `VIEWER_PARTS` 一致。
高亮距离＝max(零件半径×3.4, 整机半径×1.5, 该机型近距下限)，保证相机在模型外框之外；
高亮机位按部件固定（yaw=0；俯角：机身 12°、顶盖 42°、字臂组 44°、字车滚筒 30°、键盘 22°、纸张 30°），
避免前方键盘/纸张挡住内部零件。

### 2.2 光照（D9）

- key：暖白 (1.0, 0.957, 0.886)，强度 3.0，右上前方。
- fill：暖白 (0.96, 0.94, 0.90)，强度 2.6，左前上方（P2 为 1.2）。
- rim：暖白 (1.0, 0.95, 0.87)，强度 1.8，后上方。
- left：暖白 (1.0, 0.95, 0.90)，强度 2.2，左后上方（P3 新增）。
- 环境光 `indirectDiffuseFactor` 0.68/0.65/0.59；背景仍为 `#241c16` 线性等价 clearColor。
- 结果：1950s 奶油白正面未过曝；1920s 黑色机身左/背面仍有轮廓高光与表面细节（亮度均值约 44/37，背景约 34）。

### 2.3 遗留项处理

| 遗留 | 处理 |
|---|---|
| `MIN_DIST` 0.32 过近 | 改为逐台 `minDist`＝max(0.35, 整机半径×1.2)：0.35–0.3833，全部 >0.32 |
| 捏合灵敏度偏高 | `rigZoom` 改为 `dist / ratio^0.6`（`ZOOM_SENSITIVITY=0.6`），单测覆盖 |
| 手机 chip 行右端被裁 | 内边距 14→12vp、间距 8→6vp；6 个 chip 总宽 318vp ≤ 手机内容宽 322.7vp，实拍完整入画 |
| 像素比 2.0 是否上调 | 上调至 3.0（手机 density≈3.375 时接近原生）；稳态旋转仍 60fps，按效果优先保留 |

## 3. 双机验证矩阵

截图号 `docs/shots/`；平板 1600×2560、手机 1224×2776。

### 3.1 全量矩阵（E2，每台 12 张）

| 机型 | 平板（hero/6 预设/点选前/点选后/爆炸 0·50·100） | 手机（同左） |
|---|---|---|
| 1920s | 5162–5173 | 5222–5233 |
| 1930s | 5174–5185 | 5234–5245 |
| 1950s | 5186–5197 | 5246–5257 |
| 1960s | 5198–5209 | 5258–5269 |
| 2020s | 5210–5221 | 5270–5281 |

每台 12 张顺序：`hero`、`preset_front`、`preset_right_front`、`preset_left`、`preset_back`、
`preset_top`、`preset_keyboard`、`pick_before`、`pick_after`、`explode0`、`explode50`、`explode100`。

补充：
- 5159–5161：E1 阶段取景样张（1920s 手机/平板、1960s 平板；当时补光为 1.45，非最终四灯）。
- 5282–5283：平板 1920s 模型 raycast 点选前后（点顶盖→信息条「顶盖／顶部盖板」＋相机框住）。

### 3.2 逐台 hero 画幅实测（默认视角，相对 hero 区）

| 机型 | 平板竖向 / 横向 | 手机竖向 / 横向 |
|---|---|---|
| 1920s | 76.8% / 35.5% | 76.1% / 56.5% |
| 1930s | 74.2% / 53.1% | 74.7% / 85.3% |
| 1950s | 58.8% / 50.5% | 59.2% / 80.7% |
| 1960s | 54.7% / 52.6% | 54.7% / 82.9% |
| 2020s | 67.4% / 55.2% | 68.3% / 88.1% |

口径：hero 区内非背景像素包围盒（背景中位色差 >12 判为模型）。五台均无裁切；手机端短机型宽约 81–88%，
1920s 因机身更高为竖向 76%、横向 57%。

### 3.3 交互与预设

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 6 预设逐台切换＋chip 选中态 | 通过（5 台×6） | 通过（5 台×6） | 5163–5168 等各机型段 |
| 手机 6 个 chip 完整入画 | — | 通过（「键盘」不再被裁） | 5222 起各手机段 |
| 列表行点选：字臂组框住 | 通过（俯视扇面，不贴内部） | 通过 | 各机型 `pick_after` |
| 模型 raycast 点选 | 通过（顶盖） | P2 已验，本批机制未改 | 5282 / 5283 |
| 爆炸 0 / 50 / 100 | 通过（5 台） | 通过（5 台） | 各机型 `explode0/50/100` |
| 复位（视角＋爆炸＋高亮） | 通过 | 通过 | 各机型 `explode0`（复位后） |
| 自动旋转（默认开、触摸即停） | 通过（hero 前先关） | 通过 | hilog `frame loop start/stop` |

## 4. 量测（只记录，不卡门）

| 指标 | 平板 | 手机 | 口径 |
|---|---|---|---|
| `Scene.load` 完成 | 85 / 110 / 130 / 104 / 302 ms（1930/1950/1960/2020/1920） | 121 / 177 / 178 / 165 / 447 ms | hilog `load done ms=` |
| 稳态旋转 | 59.5–60.0 fps | 60.1 fps | `displaySync` 1s 窗口 |
| 渲染像素比上限 | 3.0 | 3.0 | `renderWidth/renderHeight` 按 density 换算 |
| signed HAP | 152,982,122 B | 同左 | MD5 `0fb2c943e3270c5d4d964002875eee71` |

口径说明：帧率为显示帧回调率，不是 GPU 帧时间（沿用 P0/P1/P2）；本批未做 GPU profiler。
包体 152.98MB 在设计工作上限 160MB 内。

## 5. 测试

- 本地单测：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug test --no-daemon`
  → BUILD SUCCESSFUL；`Tests run: 82, Failure: 0, Error: 0, Pass: 82`（P2 基线 76 ＋ P3 新增 6）。
- P3 新增 6 条：
  - `five_kinds_have_complete_camera_tables`（五台表完整、近距下限均 >0.32、预设距离在限幅内）
  - `preset_distance_lookup_is_per_kind`（逐台预设距离查表、非法索引回落默认）
  - `keyboard_preset_is_closest_on_every_kind`（键盘预设五台均为最近）
  - `unknown_kind_falls_back_to_1920s`
  - `zoom_damping_reduces_distance_change`（0.6 阻尼）
  - `part_focus_differs_by_kind`（逐台高亮中心/距离不同）
  - 另更新 `part_focus_uses_per_kind_center_and_radius`，断言字臂组机位 44° 高于默认俯角。
- Node 静态套件：`node --experimental-strip-types --test tools/tests/*.mjs`
  → **179 / 171 pass / 8 fail**；8 项与基线同名（arch-single-drive-p20、字号两项、CustomizePage、
  frame-clock-p17、gpu-crash-fix、anchorId 唯一性、每日目标行），**零新增**。

## 6. 铁律核对

- **用户可见中文名**：「字臂组」；本批新增代码无「字杆篮／字篮／字杆／旋钮」。内部节点英文名不变。
- **高亮不改材质**：只用节点 `scale` 与相机，未触碰 emissive。
- **图标**：未新增图标；复位仍用系统 `SymbolGlyph($r('sys.symbol.arrow_counterclockwise'))`。
- **文案**：本批未新增 UI 文案，未改 string.json；宿主页两处既有硬编码未动。
- **导航/沉浸式**：未新增页面、未改导航；详情页仍走 PageShell/§2.10。
- **范围**：未碰打字页、文档模型、零件系统、收藏网格。
- **隐私**：无网络、无遥测，模型全离线。
- **工作树**：只在 `.worktrees/3d-viewer-p3` 内改动。

## 7. 已知缺口（如实报缺）

1. **平板 hero 很宽，矮胖机型左右留白偏多**：单机距离按手机最窄画幅（横向约 84%）定，
   平板横向只占 50–55%。这是「一组参数覆盖双机」的取舍；若要平板更满需按设备宽高比二次拟合，
   会引入设备相关参数，超出本批「按 kind 查表、不写设备常量」的口径。
2. **1920s／1930s 纯左侧预设偏暗**：黑/墨绿机身侧面为平面，左后补光后亮度均值约 44/37（背景 34），
   有轮廓高光与表面细节，但仍是暗调；未改材质、未换预设角度。
3. **帧率为回调率**，非 GPU 帧时间；未做 GPU profiler。
4. **高亮脉冲为瞬时动画**（480ms），静态截图只体现框住后的稳定态；脉冲本身由参数与 P0 实测背书。
5. **爆炸方向仍为五台通用**（preview.html `explodeDir`），本批只逐台校准了高亮 center/radius；
   实拍五台爆炸形态正常，未按机型重定方向。
6. **E1 阶段 5159–5161 为当时补光（1.45）**，与最终四灯版本略有差异；最终证据以 5162 起为准。
7. **raycast 点选仅在平板补拍一张**（5283，顶盖）；手机沿用 P2 已验机制，本批未重复点选手机模型。

## 8. 证据索引

- 实拍：`docs/shots/5159`–`5283`（共 125 个编号，其中 5159–5161、5282–5283 为补充，5162–5281 为全量矩阵）。
- 量测原始：hilog TAG `TypewriterViewer`（`load done`、`viewer ready`、`rotate fps`、`preset index`、
  `highlight part`、`raycast hit`、`frame loop start/stop`）。
- 单测：`entry/.test/default/intermediates/test/coverage_data/test_result.txt`（82/82）。
- 静态套件：本批运行输出（179/171/8，失败名单与基线同名）。
- E0 记录：`docs/evidence/audit/3d-viewer-p3-E0.md`。

## 9. 推送

- 分支 `3d-viewer-p3`，`git push origin 3d-viewer-p3` 成功（远端新分支）。
- `gh api repos/DaLongZhuaZi/carriagereturn/branches/3d-viewer-p3 --jq '.commit.sha'`
  = `af112f58194311ac745693bca2b8b266d9a939ae`，与本地代码提交 HEAD 一致。
- 本回执提交为文档变更，提交后再次 push，远端 HEAD 以同一命令复核（见交付消息）。
- **未合 main**，等 Kit 复核后由 Kit 合 main。
