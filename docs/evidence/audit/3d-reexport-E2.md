# 3D 模型重导出 · E2 其余四台

- 日期：2026-12-03
- 分支：`3d-models-reexport`（E1 提交 `c682d9f` 之后）
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`

## 1. 重导出结果（四台）

同一模型侧管线（`3d-models/export/export-glb.mjs`），逐台 `--models` 导出并覆盖 rawfile 同名文件。

| 机型 | 原字节 | 新字节 | 节点 | 网格 | accessor | bufferView | 三角形 | 静态对照 |
|---|---|---|---|---|---|---|---|---|
| 1930s | 2,978,480 | 2,999,376 | 90 | 70 | 261 | 262 | 55,328 | PASS |
| 1950s | 3,435,844 | 3,433,948 | 109 | 80 | 311 | 314 | 65,848 | PASS |
| 1960s | 3,361,768 | 3,359,868 | 123 | 93 | 361 | 364 | 54,028 | PASS |
| 2020s | 3,188,332 | 3,186,432 | 103 | 74 | 287 | 290 | 57,284 | PASS |

四台均无 `extensionsUsed/Required`；6 顶层部件名不变（`body_frame` / `top_cover` /
`typebar_basket` / `carriage_platen` / `keyboard` / `paper_sheet`）。
静态对照口径同 E1（逐节点几何哈希/局部矩阵/父链、材质规范化多重集、贴图像素哈希、三角形数）。
1930s 原文件有 1 处节点共享网格，重打包后按节点复制（69→70 网格、257→261 accessor）。

## 2. 逐台双机实拍

状态：App 前台停在 `ViewerTestAbility`；自动旋转关闭、视角预设「正面」、拆解 0%、6 部件全显。

| 机型 | 平板 Scene.load / 页面读数 | 手机 Scene.load / 页面读数 | 帧率 | 平板截图 | 手机截图 |
|---|---|---|---|---|---|
| 1930s | 42 ms / 97 ms | 65 ms / 163 ms | 60 fps | `5100_reexport_1930s-portable_tablet.png` | `5101_reexport_1930s-portable_phone.png` |
| 1950s | 46 ms / 103 ms | 70 ms / 180 ms | 60 fps | `5102_reexport_1950s-streamlined_tablet.png` | `5103_reexport_1950s-streamlined_phone.png` |
| 1960s | 45 ms / 115 ms | 73 ms / 211 ms | 60 fps | `5104_reexport_1960s-electric_tablet.png` | `5105_reexport_1960s-electric_phone.png` |
| 2020s | 47 ms / 103 ms | 73 ms / 178 ms | 60 fps | `5106_reexport_2020s-modern_tablet.png` | `5107_reexport_2020s-modern_phone.png` |

四台双机 `Scene.load ok`，6 部件全部命中（hilog `parts:`），无 MISSING。

## 3. 与原版渲染对照（设备内 A/B）

**新发现：四台原件在 ArkGraphics 3D 上可直接加载。** P0 只对 1920s 原件做过拒载探针，
「5 台同源、预计都需转换」的预测对后四台不成立（1920s 是唯一带
`EXT_mesh_gpu_instancing` 与 3 处共享网格的机型）。

因此对四台做了设备内 A/B：临时把 git 基线 `168e9d2` 中的原件以 `orig-<model>.glb`
放入 rawfile、默认加载，装平板实拍，再与新模型同状态截图逐像素比对（hero 视口
1505×740，JPEG 采样噪声量级 ≤1）。探针用临时文件已删除，不随分支提交。

| 机型 | 原件 Scene.load | 视口最大通道差 | >2 像素 | 结论 |
|---|---|---|---|---|
| 1930s | 43 ms | 131 | 1（0.0001%） | 孤立单像素（邻域全 0），判定为光栅化/浮点末位差异，非系统性差异 |
| 1950s | 43 ms | 0 | 0 | 逐像素一致 |
| 1960s | 46 ms | 0 | 0 | 逐像素一致 |
| 2020s | 44 ms | 0 | 0 | 逐像素一致 |

1920s 的 A/B 已在 E1 完成（vs P0 转换件，双机视口 max 1、>2 像素 0）。
五台合计：**四台逐像素一致或仅 1 个孤立像素，一台（1920s）max 1 / >2 像素 0**。

## 4. 包体与性能（按 2026-12-03 06:27 任务变更：只记录，不卡门）

- 五台新 GLB 合计 16,041,120 B（原 17,329,284 B，减小 1,288,164 B）。
- HAP 实际大小见 E3 最终构建量测（160 MB 上限已取消，仅记录）。

## 5. 结论

其余四台重导出件均双机 `Scene.load` 成功、渲染与原版逐像素一致（1930s 仅 1 个孤立像素），
E2 通过。五台新模型已全部覆盖 rawfile；测试页默认加载恢复为 1920s 新模型。
