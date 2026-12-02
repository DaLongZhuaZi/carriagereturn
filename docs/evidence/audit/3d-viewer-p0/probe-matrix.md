# 3D 查看器 P0 · 模型加载探针矩阵（2026-12-03）

设备：平板 MLR-AL10（API 26 / HarmonyOS 7.0.0.130）。所有探针同一构建、同一进程内依次 `Scene.load()`。
原始日志：`probe-log.txt`（hilog 标签 `ViewerP0`）。

## 结论先行

1. **交付原 GLB 无法加载**：`Scene.load($rawfile('3d/1920s-upright.glb'))` 立即返回
   `Scene creation failed`（约 2–13 ms），双机一致。
2. **失败不是单一扩展/纹理/索引/节点数问题**：逐项剥离 `EXT_mesh_gpu_instancing`、
   `KHR_texture_transform`、贴图、法线、材质、未引用数据、节点顺序、索引，仍失败。
3. **可加载的转换路径已找到**：把每个网格节点的几何重新打包到独立 bufferView/accessor，
   保留索引，并按节点复制网格（`tools/p0-convert-glb.mjs`）后，`Scene.load` 成功（约 30–38 ms）。
   P0 交互验证即用该转换件 `rawfile/3d/1920s-upright-p0.glb`（3,054,808 B）。
4. 原 GLB 的 `extensionsRequired` 含 `EXT_mesh_gpu_instancing`；ArkGraphics 3D 文档只明确支持
   `EXT_meshopt_compression`，不支持该必需扩展。即使展开实例并移除扩展，原文件仍失败，
   说明还有第二个触发点（与 bufferView/accessor 原始布局相关）；转换件绕过了它。

## 探针结果（节选）

| 探针 | 内容 | 结果 |
|---|---|---|
| `cube` / `cube-tex0` / `cube-tex5` | 最小三角形／带内嵌 PNG 贴图 | OK |
| `cube-matrix` / `mirror` / `rot` / `scale` | 节点矩阵、镜像、旋转、非等比缩放 | OK |
| `cube-sharedmesh` / `shared50` / `shared50-multi` | 多节点共享同一网格（含多属性） | OK |
| `cube-sharedacc50` | 50 个网格共享 accessor | OK |
| `cube-idx-nuv` / `idx-mesh2/3/30` | 索引网格（含 NORMAL/UV） | OK |
| `n2 … n100` | 从原模型抽取 2/4/…/100 个网格，重打包 | OK |
| `original` | 交付原 GLB | **FAIL** |
| `conv` | 仅展开 `EXT_mesh_gpu_instancing` | **FAIL** |
| `notex` / `notextures` / `nonormal` | 去 `KHR_texture_transform`／去贴图／去法线 | **FAIL** |
| `clean` / `clean-noext` / `clean-repacked` | 剪掉未引用数据／去扩展／重打包 accessor | **FAIL** |
| `clean-body` / `clean-kbd` / `clean-paper` | 单部件子集（body／keyboard／paper） | OK |
| `clean-top` / `clean-basket` / `clean-carriage` | 单部件子集（top／basket／carriage） | **FAIL** |
| `top-a/b`、`basket-a/b`、`carriage-a/b` | 失败部件的网格对半拆分 | OK |
| `hier-top/basket/carriage` | 保留层级、按节点复制网格、重打包 | OK |
| `full-simple-382` | 全模型 382 节点、复制网格、重打包、单材质 | OK |
| `full-tex` | 全模型 382 节点、复制网格、重打包、保留 11 材质/16 贴图 | **OK（P0 采用）** |

## 复现命令

```powershell
node tools/p0-convert-glb.mjs `
  "D:\HarmonyAPP\carriagereturn\3d-models\1920s-upright\typewriter-1920s-upright.glb" `
  "entry\src\main\resources\rawfile\3d\1920s-upright-p0.glb"
```

转换件相对原件的差异：节点 126→383（实例展开）、网格 100→361（按节点复制）、
accessor 411→1434（含索引）、bufferView 427→1450、贴图/材质保留 16/11。
