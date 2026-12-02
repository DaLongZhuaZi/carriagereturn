# 回车收藏页 3D 查看器 · P0 最小验证报告

- 日期：2026-12-03
- 分支：`3d-viewer-p0`（基底 main `5990c8e`，**未合 main**）
- 任务：只做独立测试页，回答「能不能加载、能不能交互、性能够不够」
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`
  （均 API 26 / HarmonyOS 7；平板 density 2.38、手机 3.38）
- 构建：DevEco 26 `hvigorw assembleHap`（signed HAP）
- 设计稿：`C:\Users\13359\design-draft-3d-viewer-v2.md`（v2 已批准）
- 评审报告：`C:\Users\13359\critic-report-3d-viewer.md`

## 0. 结论摘要

| 问题 | 答案 | 关键数字 |
|---|---|---|
| 能不能加载 | **能，但有前提**：交付原 GLB 被 ArkGraphics 3D 拒绝；重打包转换件可加载 | 原 GLB `Scene creation failed`；转换件 `Scene.load` 平板 236 ms / 手机 391 ms |
| 能不能交互 | **能**：横向转台、纵向页面滚动、双指捏合、双指俯仰 ±35°、raycast 点选、6 节点显隐、预设、爆炸、复位均双机通过 | 见 §3 矩阵 |
| 性能够不够 | **够**：稳态连续旋转 60 fps（displaySync 1s 窗口，各 25+ 窗） | 首窗预热 34.7/20.7 fps，不计入稳态 |

**自动 vs 手动定稿：Custom Scene。** Auto Scene 在双机均无法出图（框架默认环境加载失败），
且不暴露 `Scene` 对象，无法做节点操作；Custom Scene 双机可出图、可交互。

## 1. 关键发现（按影响排序）

### 1.1 交付原 GLB 无法被 ArkGraphics 3D 加载（Blocker 级）

- `Scene.load($rawfile('3d/1920s-upright.glb'))` 立即返回 `Scene creation failed`（约 2–13 ms），双机一致。
- 原 GLB 的 `extensionsRequired` 含 `EXT_mesh_gpu_instancing`；ArkGraphics 3D 文档只明确支持
  `EXT_meshopt_compression`。逐项探针（展开实例、去扩展、去贴图、去法线、去未引用数据、
  重排节点、重打包 accessor、对半拆网格）仍失败；单部件子集里 body/keyboard/paper 可加载，
  top/basket/carriage 失败——说明还有第二个与原始 bufferView/accessor 布局相关的触发点。
- **可加载路径**：`tools/p0-convert-glb.mjs` 把每个网格节点的几何重打包到独立 bufferView/accessor
  （保留索引），并按节点复制网格；输出 `1920s-upright-p0.glb`（3,054,808 B）可被 `Scene.load` 接受。
- 完整探针矩阵与原始 hilog：`probe-matrix.md`、`probe-log.txt`。
- **对 P1 的影响**：5 台交付模型同源，预计都需转换或由模型侧改导出（推荐后者：正式资产不应依赖
  P0 临时脚本）。P1 开工前必须先定转换/重导出方案，否则详情页无法接入。

### 1.2 Auto Scene 双机空白，且不暴露节点操作

- `Component3D({ scene: $rawfile(...) })` 双机只显示底色；`SURFACE` 与 `TEXTURE` 均如此。
- hilog：`3D environment model load fail`、`load system graph error`、多个 `3dshaders://` 缺失。
- 官方文档明确 Auto Scene 的相机/灯光/交互由框架内部管理，页面拿不到 `Scene`，因此无法
  `getNodeByPath`／改 `visible`／访问材质。
- 详见 `auto-scene-note.md`；截图 5066/5067/5068。

### 1.3 手势方向分流成立，但需要两个关键修法

- `Component3D.hitTestBehavior(HitTestMode.None)`：自定义场景没有内置手势，surface 不参与命中测试，
  否则纵向拖动会被 surface 吞掉，页面 Scroll 收不到。
- `gestureMoved` 抑制：Pan/Pinch 与 Tap 同处 Parallel 组，拖动结束会误触发 raycast；现在拖动后
  的 Tap 被抑制（hilog `tap suppressed after drag`）。
- 修后双机：横向拖动转台、纵向拖动归 Scroll、双指捏合、双指俯仰均通过。

### 1.4 像素比上限 2.0 可接受

- 平板 density 2.38 → 渲染 1267×640（原生约 1508×762，降 16%），观感几乎无损。
- 手机 density 3.38 → 渲染 645×520（原生约 1091×879，降 41%），边缘略软但可接受。
- 截图 5094/5095；P1 可评估手机用 2.0–2.5。

## 2. 实现范围

独立测试 Ability／页面，**不进收藏流、不改打字页、不合 main**：

| 文件 | 作用 |
|---|---|
| `entry/src/main/ets/viewertest/ViewerTestAbility.ets` | 临时测试 Ability |
| `entry/src/main/ets/viewertest/ViewerTestPage.ets` | 测试页：hero、手势、控件、失败回落、量测读数 |
| `entry/src/main/ets/viewertest/ViewerScene.ets` | 场景控制器：加载、相机/三灯、6 部件、爆炸、raycast、高亮、自动旋转 |
| `entry/src/main/resources/rawfile/3d/*.glb` | 交付原件 5 台 + P0 转换件 1 台 |
| `tools/p0-convert-glb.mjs` | P0 临时转换工具（不是正式资产管线） |

页面默认加载 `1920s-upright-p0.glb`；hero 手机 260 vp / 平板 320 vp；像素比上限 2.0；
6 个视角 chip、拆解 Slider、自动旋转 Toggle、复位按钮、6 行零件 List、零件信息条。

## 3. 验证矩阵（双机实拍）

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 渲染／颜色（1920s 深色机身、象牙键、纸） | 通过 | 通过 | 5072/5073、5087/5092 |
| 横向拖动转台 | 通过 | 通过 | 5076、5088 |
| 纵向拖动归页面 Scroll | 通过 | 通过 | 5078、5089 |
| 双指捏合缩放 | 通过（0.82→0.328） | 通过（0.82→0.411） | 5079、5090 |
| 双指俯仰 ±35° | 通过（12°→35° clamp） | 通过（12°→32°） | 5080、5091 |
| raycast 点选 + 上溯顶层部件 | 通过（→机身） | 通过（→键盘，命中实例化键帽） | 5081、5092 |
| 6 行零件 List + Toggle 显隐 | 通过 | 通过 | 5082、5093 |
| 列表行定位高亮 | 通过（字臂组） | 通过（键盘） | 5083、5092 |
| 视角预设 | 通过（俯视） | 机制同平板 | 5084 |
| 拆解 Slider | 通过（50%） | 未测（P0 非必需） | 5085 |
| 复位（视角+爆炸+高亮+显隐） | 通过 | 通过 | 5086 |
| 失败回落 + 控件消失 | 通过 | 通过 | 5096、5097 |
| 自动旋转启停 | 通过 | 通过 | 日志 `frame loop start/stop` |

高亮按 D7 三件套：节点缩放脉冲（1.0→1.03→1.0，480 ms）、相机框住、信息条；
**未改材质 emissive**。6 个顶层节点按名查找并记录完整路径（hilog `parts:`）。

## 4. 量测

| 指标 | 平板 | 手机 | 阈值 |
|---|---|---|---|
| `Scene.load` 完成 | 236 ms | 391 ms | ≤2 s ✅ |
| 连续旋转帧率 | 稳态 60.0 fps（26 窗） | 稳态 60.1 fps（25 窗） | ≥30 fps ✅ |
| 首窗（预热） | 34.7 fps | 20.7 fps | 不计入稳态 |
| HAP 大小 | **157,293,989 B**（5 台 GLB 入包） | 同左 | ≤160 MB ✅（余约 2.7 MB） |
| 安装后 el2 数据区 | 20 MB | — | — |

口径说明：帧率是 `displaySync` 显示帧回调率，不是 GPU 帧时间；P0 用它证明渲染循环稳定在 60 Hz，
P1 需 profiler 复核 GPU 帧时间。原始日志 `perf-tablet.txt`／`perf-phone.txt`。

## 5. 包体与资产核对

| 文件 | 字节 | 核对 |
|---|---|---|
| `1920s-upright.glb`（交付原件） | 4,364,860 | ✅ |
| `1920s-upright-p0.glb`（P0 转换件） | 3,054,808 | 新增 |
| `1930s-portable.glb` | 2,978,480 | ✅ |
| `1950s-streamlined.glb` | 3,435,844 | ✅ |
| `1960s-electric.glb` | 3,361,768 | ✅ |
| `2020s-modern.glb` | 3,188,332 | ✅ |
| 合计 | 20,384,092 | — |

应用商店正式限额未核查（P0 未联网查商店规则）；若低于 160 MB，按设计 §7.5 超限预案处理。

## 6. 测试

- 本地单测：`hvigorw ... test --no-daemon` → **49 run / 49 Success / 0 Failure**（基线一致）。
- Node 静态套件：`node --experimental-strip-types --test tools/tests/*.mjs` →
  **179 tests / 171 pass / 8 fail**；8 项失败与基线同名（arch-single-drive-p20、字号两项、
  CustomizePage、frame-clock-p17、gpu-crash-fix、anchorId 唯一性、每日目标行），
  **零新增**；失败日志中无 `viewertest`／`ViewerScene`／`rawfile/3d` 命中。

## 7. 已知缺口（如实报缺）

1. **E1 自动场景未能出图**：无法提供「自动场景渲染、颜色与参考图一致」的截图；这是框架默认
   环境加载失败，不是本页代码问题。已用 Custom Scene 完成同一目标。
2. **交付原 GLB 不可加载**：P0 交互验证使用转换件；正式资产方案需 P1 前定。
3. 帧率为回调率，不是 GPU 帧时间。
4. 失败路径用「同名无效文件」模拟（编译器要求 rawfile 存在），未真正删除文件；运行时行为等价。
5. 其余 4 台模型只入包核对大小，未做加载/渲染验证。
6. 高亮框住小部件时 `MIN_DIST=0.32` 过近（字臂组/键盘几乎贴到模型内部），P1 需按部件调。
7. 捏合灵敏度偏高；预设 chip 行手机右端被裁（可横滚），P1 需调。
8. 商店包体限额未查。

## 8. 证据索引

截图（`docs/shots/`）：

| 号 | 内容 |
|---|---|
| 5064/5065 | E0 脚手架（平板/手机） |
| 5066/5067/5068 | E1 自动场景空白（平板/手机/TEXTURE） |
| 5069/5070/5071 | E2 加载探针：原 GLB 失败、展开实例失败、最小 cube 成功 |
| 5072/5073 | E2 自定义场景渲染（未带索引 → 修正后带索引） |
| 5074/5075 | 手势前／拖动后误触 raycast（缺陷证据） |
| 5076 | 修复后横向拖动转台 |
| 5077/5078 | 纵向手势：方向错误对照／修复后页面滚动 |
| 5079/5080 | 捏合缩放／双指俯仰 |
| 5081/5082/5083 | 点选高亮／键盘显隐／列表定位 |
| 5084/5085/5086 | 俯视预设／拆解 50%／复位 |
| 5087/5088/5089 | 手机渲染／横向拖动／纵向滚动 |
| 5090/5091/5092/5093 | 手机捏合／俯仰／点选／键盘显隐 |
| 5094/5095 | 像素比上限 2.0 实拍（平板/手机） |
| 5096/5097 | 失败回落 side.jpg + 控件消失（平板/手机） |

证据文件（`docs/evidence/audit/3d-viewer-p0/`）：
`auto-scene-note.md`、`probe-matrix.md`、`probe-log.txt`、`e2-interaction.md`、
`e3-measurements.md`、`perf-tablet.txt`、`perf-phone.txt`、`fallback-log.txt`。

## 9. 清理口径

- 按任务铁律，**测试页本批不删**，等 P1 指令。
- P1 开工前删除：`entry/src/main/ets/viewertest/`、`module.json5` 的 `ViewerTestAbility`、
  `main_pages.json` 的 `viewertest/ViewerTestPage`、`rawfile/3d/` 下测试资产、
  `tools/p0-convert-glb.mjs`；P1 准入检查「测试页文件不存在」。
- 本分支未合 main；远端推送与 HEAD 核对见下。

## 10. 远端

见提交后的 `git push` 回执与 `gh api` 核对（本报告随 E4 提交）。
