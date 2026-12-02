# 回车 3D 模型重导出 · 完工报告

- 日期：2026-12-03
- 分支：`3d-models-reexport`（基底 `3d-viewer-p0` `168e9d2`，**未合 main**）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\3d-models-reexport`
- 模型源：`D:\HarmonyAPP\carriagereturn\3d-models\<机型>\`
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`
- 构建：DevEco 26 `hvigorw assembleHap`（signed HAP）

## 0. 结论摘要

| 项 | 结果 |
|---|---|
| 五台模型重导出 | 完成，均从模型源码（`createTypewriter*.js`）重建并重打包 |
| ArkGraphics 3D 加载 | 双机 `Scene.load ok`，五台全部通过 |
| 渲染与原版一致 | 设备内 A/B：1950s/1960s/2020s 逐像素一致（max 0）；1930s 仅 1 个孤立像素（max 131）；1920s vs P0 转换件 max 1、>2 像素 0 |
| 加载耗时 | `Scene.load` 42–77 ms；页面读数 97–434 ms（阈值 ≤2 s，通过；按任务变更只记录） |
| HAP | **156,003,236 B**，MD5 `1cb044126b41e6929518d832fa6ed978`（160 MB 上限已取消，仅记录） |
| 单测 | 49 run / 49 Success / 0 Failure（基线一致） |
| 静态套件 | 179 tests / 171 pass / 8 fail（8 项与基线同名，零新增） |
| P0 转换件与脚本 | `1920s-upright-p0.glb`、`tools/p0-convert-glb.mjs` 未动 |

## 1. 问题与方案

### 1.1 P0 证据确认的两个拒载触发点

1. 原 1920s GLB 的 `extensionsRequired` 含 `EXT_mesh_gpu_instancing`；ArkGraphics 3D 文档只明确
   支持 `EXT_meshopt_compression`。
2. 原始 bufferView/accessor 布局（节点共享网格/accessor）。P0 探针显示：即使剥离扩展仍失败，
   而把每个网格节点的几何重打包为独立 bufferView/accessor、按节点复制网格后可加载。

### 1.2 实例化定位

只有 1920s 使用 `THREE.InstancedMesh`（6 处创建、7 个节点）：

| 节点 | 实例数 |
|---|---|
| `basket_radial_typebars` | 40 |
| `basket_radial_slots` | 39 |
| `basket_type_slugs` | 40 |
| `carriage_knob_knurls_left` / `_right` | 28 ×2 |
| `keyboard_ivory_keycaps_44` | 44 |
| `keyboard_key_stems_44` | 44 |

这 7 个节点局部变换均为单位阵，实例矩阵即节点局部矩阵。

### 1.3 模型侧重导出管线（正式资产，不再依赖 P0 脚本）

新增 `3d-models/export/`（模型源目录内，不在 App 仓）：

| 文件 | 作用 |
|---|---|
| `vendor/` | three r170（`three.module.js`、`GLTFExporter.js`），与原五个 GLB 的导出版本一致 |
| `export.html` | 动态 import 各机型 `createTypewriter*.js` → 重建模型 → **实例烘焙**（InstancedMesh → 每实例一个普通 Mesh，矩阵 = 实例矩阵）→ GLTFExporter（binary）→ **按节点重打包**（每个 mesh 节点独立 bufferView/accessor/mesh；图片字节原样搬运；材质/贴图/sampler 索引不变；丢弃 extras）→ POST 回驱动 |
| `export-glb.mjs` | 本地静态服务 + 无头 Chrome 驱动 + 落盘（`--models` / `--out`） |
| `compare-glb.py` | 重导出前后静态对照（见 §2） |

复现命令：

```powershell
cd D:\HarmonyAPP\carriagereturn\3d-models\export
node export-glb.mjs --all --out ./out
```

产物要求与实测：

1. `extensionsRequired` 不含 `EXT_mesh_gpu_instancing` —— 五台均无 required 扩展；
   1920s 仅保留 `KHR_texture_transform`（P0 `full-tex` 探针已验证可加载）。
2. 每个 mesh 节点独立 bufferView/accessor —— 五台均无共享（`sharedBvCount=0`、`sharedMeshesCount=0`）。
3. 6 个顶层部件节点名不变 —— `body_frame` / `top_cover` / `typebar_basket` /
   `carriage_platen` / `keyboard` / `paper_sheet`；内部节点英文名未动。
4. 材质贴图不变 —— 静态对照按像素哈希比对，五台全 PASS。
5. 新 GLB 覆盖工作树 `entry/src/main/resources/rawfile/3d/` 内同名原文件；
   P0 转换件与脚本未动。

### 1.4 新发现：后四台原件本可直接加载

P0 只对 1920s 原件做过拒载探针，「5 台同源、预计都需转换」是预测。本批用临时
`orig-<model>.glb`（取自 `168e9d2`）实测：1930s/1950s/1960s/2020s 原件在 ArkGraphics 3D 上
均可 `Scene.load`。**1920s 是唯一带 `EXT_mesh_gpu_instancing` 与共享网格的机型，也是唯一
被拒载的原件。** 四台的临时探针文件已删除，不随分支提交；五台仍按任务要求统一走重导出，
以得到一致的资产形态（无扩展、按节点独立 accessor、无共享网格）。

## 2. 交付件与新旧字节数

| 机型 | 原字节 | 新字节 | 新 MD5 | 节点/网格/accessor/bufferView | 静态对照 |
|---|---|---|---|---|---|
| 1920s | 4,364,860 | **3,061,496** | `68a8e166e7c26c2f6f48605d9fd64e46` | 382 / 361 / 1434 / 1450 | PASS |
| 1930s | 2,978,480 | **2,999,376** | `c499cee235ce2696b817ec0c2ad6d156` | 90 / 70 / 261 / 262 | PASS |
| 1950s | 3,435,844 | **3,433,948** | `54c1676dc0d173c6cd981d1defde673a` | 109 / 80 / 311 / 314 | PASS |
| 1960s | 3,361,768 | **3,359,868** | `089a068c47359852825c5c37cd238eb6` | 123 / 93 / 361 / 364 | PASS |
| 2020s | 3,188,332 | **3,186,432** | `39f74780e6064672d501b283fac3b9ea` | 103 / 74 / 287 / 290 | PASS |
| 合计 | 17,329,284 | **16,041,120** | — | — | — |

静态对照口径（`export/compare-glb.py`，vs 各机型原 GLB）：

- 顶层根与 6 部件名一致；
- 每个 mesh 节点按（祖先名链、节点名、几何字节哈希、局部矩阵）多重集一致（重名镜像件不误判）；
- 1920s 7 个实例组：实例数、逐实例几何、T·R·S 矩阵、父链一致；
- 材质规范化多重集一致（贴图引用换成图片像素哈希）；
- 贴图解码像素哈希多重集一致（1920s 16/16，其余 1/1、3/3）；
- 三角形总数一致（36,568 / 55,328 / 65,848 / 54,028 / 57,284）。

## 3. 加载耗时与双机实拍

状态：App 前台停在 `ViewerTestAbility`；自动旋转关闭、视角预设「正面」、拆解 0%、6 部件全显。

| 机型 | 平板 Scene.load / 页面读数 | 手机 Scene.load / 页面读数 | 帧率 | 截图（平板 / 手机） |
|---|---|---|---|---|
| 1920s | 58–60 ms / 240 ms | 76–77 ms / 395 ms | 60 fps | `5098` / `5099` |
| 1930s | 42 ms / 97 ms | 65 ms / 163 ms | 60 fps | `5100` / `5101` |
| 1950s | 46 ms / 103 ms | 70 ms / 180 ms | 60 fps | `5102` / `5103` |
| 1960s | 45 ms / 115 ms | 73 ms / 211 ms | 60 fps | `5104` / `5105` |
| 2020s | 47 ms / 103 ms | 73 ms / 178 ms | 60 fps | `5106` / `5107` |

截图命名：`docs/shots/<编号>_reexport_<机型>_<tablet|phone>.png`。
五台双机均 `Scene.load ok`，6 部件全部命中（hilog `parts:`），无 MISSING。

### 与原版外观对照（设备内 A/B）

| 机型 | 对照对象 | 视口最大通道差 | >2 像素 | 结论 |
|---|---|---|---|---|
| 1920s | P0 转换件 `1920s-upright-p0.glb`（双机） | 1 | 0（0.0000%） | 逐像素一致（JPEG 噪声量级） |
| 1930s | 原交付 GLB（平板） | 131 | 1（0.0001%） | 孤立单像素，邻域全 0，光栅化/浮点末位差异 |
| 1950s | 原交付 GLB（平板） | 0 | 0 | 逐像素一致 |
| 1960s | 原交付 GLB（平板） | 0 | 0 | 逐像素一致 |
| 2020s | 原交付 GLB（平板） | 0 | 0 | 逐像素一致 |

视口区：平板 1505×740、手机 1088×876（hero 卡片内）；比对图为同状态 JPEG 截图。

## 4. 包体

- 最终 signed HAP：**156,003,236 B**，MD5 `1cb044126b41e6929518d832fa6ed978`。
- 按协调方 2026-12-03 06:27 任务变更：**160 MB 上限取消，只量测记录，不卡门、不优化包体**。
- HAP 内仍含 P0 转换件 `1920s-upright-p0.glb`（3,054,808 B，按铁律本批不动，留 P1 清理）。
- 五台新 GLB 合计 16,041,120 B，较原 17,329,284 B 减小 1,288,164 B。

## 5. 测试

- 本地单测：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug test --no-daemon`
  → **BUILD SUCCESSFUL**；`entry/.test/default/intermediates/test/coverage_data/test_result.txt`：
  **Tests run: 49, Failure: 0, Error: 0, Pass: 49, Ignore: 0**（基线一致）。
- Node 静态套件：`node --experimental-strip-types --test tools/tests/*.mjs`
  → **179 tests / 171 pass / 8 fail**；8 项与基线同名（arch-single-drive-p20、字号两项、
  CustomizePage、frame-clock-p17、gpu-crash-fix、anchorId 唯一性、每日目标行），**零新增**。

## 6. 铁律核对

- **用户可见中文名**：测试页部件行仍为「字臂组」，未出现「字杆篮／字篮／字杆／旋钮」。
- **P0 转换件与脚本**：`1920s-upright-p0.glb`、`tools/p0-convert-glb.mjs` 未改。
- **范围**：只动模型导出（模型源目录 `3d-models/export/`）与 `rawfile/3d`；不进收藏流，不合 main。
- **提交**：E0 `963c883`、E1 `c682d9f`、E2 `3bedf28`，每阶段独立提交。
- **导航/沉浸式/图标等**：本批未改 UI 结构与交互逻辑，测试页仅改默认加载文件一行。

## 7. 已知缺口（如实报缺）

1. 1930s 设备内 A/B 有 1 个孤立像素差（max 131，邻域全 0），未定位到具体图元；
   判定为光栅化/浮点末位差异，非系统性外观差异。
2. 后四台原件本可加载（§1.4），P0 的「五台都需转换」预测据此修正；四台的设备内 A/B
   仅在平板执行（手机侧为同资产的新模型实拍，未做原件对照）。
3. 模型侧导出管线位于 `3d-models/export/`（模型源目录，不在 App 仓），App 仓只提交
   交付件与证据；复现需保留该目录与 vendor。
4. 测试页仍为 P0 临时页，默认加载已恢复为 1920s 新模型；按 P0 清理口径留待 P1 删除。
5. 帧率为 `displaySync` 回调率，不是 GPU 帧时间（沿用 P0 口径）。

## 8. 证据索引

- 阶段文档：`docs/evidence/audit/3d-reexport-E0-plan.md`、`3d-reexport-E1.md`、`3d-reexport-E2.md`
- 截图（`docs/shots/`）：5098–5107（五台 × 双机）
- 单测结果：`entry/.test/default/intermediates/test/coverage_data/test_result.txt`
- 静态套件输出：本批执行记录（179/171/8，零新增）
- 模型侧管线：`D:\HarmonyAPP\carriagereturn\3d-models\export\`
  （`export.html`、`export-glb.mjs`、`compare-glb.py`、`vendor/`、`out/`）

## 9. 远端

- 分支 `3d-models-reexport` 已推送。
- 远端 HEAD 核对：

  ```powershell
  gh api repos/DaLongZhuaZi/carriagereturn/commits/3d-models-reexport --jq .sha
  # → 57b21554ebbe0be171de268b8d442e9463faec6b（E3 提交，与本地 HEAD 一致）
  ```

- 本报告其后仅有文档性收尾提交；分支最终 HEAD 以推送回执为准，交付消息中一并给出。
- **未合 main。**
