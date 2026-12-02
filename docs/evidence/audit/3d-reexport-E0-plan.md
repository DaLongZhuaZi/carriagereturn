# 3D 模型重导出 · E0 读证据与方案

- 日期：2026-12-03
- 分支：`3d-models-reexport`（基底 `3d-viewer-p0` `168e9d2`，工作树
  `D:\HarmonyAPP\carriagereturn\.worktrees\3d-models-reexport`）
- 模型源：`D:\HarmonyAPP\carriagereturn\3d-models\<机型>\`
  （`createTypewriter*.js` + `preview.html` + `typewriter-*.glb`）
- 证据：`docs/evidence/audit/3d-viewer-p0-REPORT.md` §1.1、`3d-viewer-p0/probe-matrix.md`、
  `3d-viewer-p0/probe-log.txt`、`tools/p0-convert-glb.mjs`

## 1. 基底与目录核对

- `git rev-parse HEAD` = `168e9d2`（3D 查看器 P0 E4），分支 `3d-models-reexport`，工作树干净。
- 五台模型目录结构一致：`createTypewriter<Model>Model.js`、`preview.html`、`typewriter-<model>.glb`。
- 五个 GLB 的 `asset.generator` 均为 `THREE.GLTFExporter r170`；五台同源。

## 2. P0 证据确认的两个拒载触发点

| # | 触发点 | 证据 |
|---|---|---|
| 1 | `extensionsRequired` 含 `EXT_mesh_gpu_instancing` | 1920s 原 GLB：`extensionsUsed=[KHR_texture_transform, EXT_mesh_gpu_instancing]`、`extensionsRequired=[EXT_mesh_gpu_instancing]`；ArkGraphics 3D 文档只明确支持 `EXT_meshopt_compression` |
| 2 | 原始 bufferView/accessor 布局（节点共享网格/accessor） | 逐项剥离扩展/贴图/法线/索引仍 FAIL（`clean-noext`、`clean-repacked`）；把每个网格节点的几何重打包到独立 bufferView/accessor、按节点复制网格后 `full-tex` 可加载（P0 采用，双机 `Scene.load` 236/391 ms） |

补充核对（本批新增，用 Node 解析原文件）：

- 1920s 原 GLB：126 节点 / 100 网格 / 411 accessor / 427 bufferView；105 个 mesh 节点中有
  3 个网格被多节点共享（mesh 29×4、37×2、76×2），7 个节点带 `EXT_mesh_gpu_instancing`。
- 其余四台原 GLB **没有** `extensionsUsed/Required`，但仍有节点共享网格（1930s 1 处）与
  「一个网格被多节点引用」的布局；按任务书要求，五台统一走「按节点重打包」的同一方案。

## 3. 实例化位置（模型脚本）

只有 1920s 使用 `THREE.InstancedMesh`，其余四台为普通 Mesh：

| 文件 | 行 | 节点名 | 实例数 |
|---|---|---|---|
| `1920s-upright/createTypewriter1920sModel.js` | 652 | `basket_radial_typebars` | 40 |
| 同上 | 659 | `basket_radial_slots` | 39 |
| 同上 | 664 | `basket_type_slugs` | 40 |
| 同上 | 724 | `carriage_knob_knurls_left` / `_right`（同一段代码，sx=±1） | 28 ×2 |
| 同上 | 789 | `keyboard_ivory_keycaps_44` | 44 |
| 同上 | 795 | `keyboard_key_stems_44` | 44 |

这 7 个节点在原 GLB 中局部变换均为单位阵，实例矩阵即节点局部矩阵。

## 4. 重导出方案（模型侧，正式资产不再依赖 P0 转换脚本）

在模型源目录新增独立导出管线 `3d-models/export/`：

- `vendor/`：three r170（`three.module.js`、`GLTFExporter.js`），与五个原 GLB 的导出版本一致；
- `export.html`：动态 import 各机型 `createTypewriter*.js` → 重建模型 → **实例烘焙**
  （InstancedMesh → 每实例一个普通 Mesh，矩阵 = 实例矩阵）→ `GLTFExporter`（binary）→
  **按节点重打包**（每个 mesh 节点独立 bufferView/accessor/mesh；图片字节原样搬运；
  材质/贴图/sampler 索引不变；丢弃 `extras`，与已验证可加载的 `full-tex` 形态一致）→ POST 回驱动；
- `export-glb.mjs`：本地静态服务 + 无头 Chrome 驱动 + 落盘（`--models`/`--out`）；
- `compare-glb.py`：重导出前后静态对照（顶层与 6 部件名、逐节点几何哈希与局部矩阵、
  实例展开后的数量/矩阵/几何、材质规范化多重集、贴图解码像素哈希、三角形总数）。

产物要求（E1/E2 验收口径）：

1. `extensionsRequired` 不含 `EXT_mesh_gpu_instancing`（实际五台均无任何 required 扩展；
   1920s 仅保留 `KHR_texture_transform`，`full-tex` 探针已验证该扩展可加载）；
2. 每个 mesh 节点独立 bufferView/accessor，无共享；
3. 6 个顶层部件节点名不变：`body_frame` / `top_cover` / `typebar_basket` /
   `carriage_platen` / `keyboard` / `paper_sheet`（内部节点英文名不动）；
4. 材质贴图不变（像素级一致）；
5. 新 GLB 覆盖工作树 `entry/src/main/resources/rawfile/3d/` 内同名原文件；
   P0 转换件 `1920s-upright-p0.glb` 与 `tools/p0-convert-glb.mjs` 本批不动。

## 5. 试跑结果（方案可行性，E1 前的干跑）

五台均已在无头 Chrome 中从模型源码重导出，并与原 GLB 做静态对照：

| 机型 | 原字节 | 重导出字节 | 节点/网格/accessor/bufferView | 静态对照 |
|---|---|---|---|---|
| 1920s | 4,364,860 | 3,061,496 | 382/361/1434/1450 | PASS |
| 1930s | 2,978,480 | 2,999,376 | 90/70/261/262 | PASS |
| 1950s | 3,435,844 | 3,433,948 | 109/80/311/314 | PASS |
| 1960s | 3,361,768 | 3,359,868 | 123/93/361/364 | PASS |
| 2020s | 3,188,332 | 3,186,432 | 103/74/287/290 | PASS |

静态对照口径：顶层根与 6 部件名一致；非实例节点按（祖先链、节点名、几何哈希、局部矩阵）
多重集一致；1920s 七个实例组按实例数/几何/矩阵/父链逐项一致；材质规范化多重集一致；
贴图解码像素哈希多重集一致；三角形总数一致（36,568 / 55,328 / 65,848 / 54,028 / 57,284）。

干跑产物暂存 `3d-models/export/out/`；E1 起按阶段覆盖 rawfile 并上真机。

## 6. 风险与对策

- **无头 Chrome 与真机渲染差异**：静态对照只证明资产数据一致；观感以双机实拍为准（E1/E2）。
- **加载耗时**：P0 转换件 236/391 ms；新文件节点/网格数与转换件同量级，预计相当，E1 实测。
- **包体**：五台新文件合计约 15.5 MB，与 P0 的 20.4 MB 相比更小；HAP 仍按 E3 实测 ≤160 MB。
- **模型源与 preview.html 版本差异**：四个非 1920s 的 preview.html 是打包版（内联 three），
  本管线直接 import 可读的 `createTypewriter*.js`；静态对照已证明与现交付 GLB 完全一致。
