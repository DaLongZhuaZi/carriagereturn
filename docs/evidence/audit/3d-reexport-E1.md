# 3D 模型重导出 · E1 1920s 先行验证

- 日期：2026-12-03
- 分支：`3d-models-reexport`（E0 提交 `963c883` 之后）
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`

## 1. 重导出

模型侧管线：`D:\HarmonyAPP\carriagereturn\3d-models\export\`
（`export.html` + `export-glb.mjs`，three r170 vendor 在 `export/vendor/`）。

命令：

```powershell
cd D:\HarmonyAPP\carriagereturn\3d-models\export
node export-glb.mjs --models 1920s-upright --out ./out
```

结果：

| 项 | 值 |
|---|---|
| 输出 | `3d-models/export/out/typewriter-1920s-upright.glb` |
| 字节 | 3,061,496（原 4,364,860） |
| 节点 / 网格 / accessor / bufferView | 382 / 361 / 1434 / 1450 |
| 材质 / 贴图 / 图片 | 11 / 16 / 16 |
| 三角形 | 36,568（原按实例折算 36,568） |
| `extensionsUsed` | `["KHR_texture_transform"]` |
| `extensionsRequired` | `[]` |
| 顶层 | `typewriter_1920s_upright`；6 子节点 `body_frame` / `top_cover` / `typebar_basket` / `carriage_platen` / `keyboard` / `paper_sheet` |
| 实例烘焙 | 7 组共 263 个实例（40+39+40+28+28+44+44）→ 263 个普通 Mesh |

静态对照（`export/compare-glb.py` vs 原交付 GLB）：

- 顶层与 6 部件名一致；
- 98 个非实例网格节点：几何哈希、局部矩阵、父链一致；
- 7 个实例组：实例数、逐实例几何、T·R·S 矩阵、父链一致；
- 材质规范化多重集一致（11/11）；
- 贴图解码像素哈希多重集一致（16/16）；
- 三角形总数一致（36,568）；
- **结论 PASS**。

## 2. 覆盖与测试页

- 新文件覆盖 `entry/src/main/resources/rawfile/3d/1920s-upright.glb`（同名）。
- `ViewerTestPage.ets` 默认加载由 `3d/1920s-upright-p0.glb` 改为 `3d/1920s-upright.glb`。
- P0 转换件 `1920s-upright-p0.glb` 与 `tools/p0-convert-glb.mjs` 未动。

## 3. 构建

```powershell
$env:DEVECO_SDK_HOME = 'G:\DevEco Studio 26\DevEco Studio\sdk'
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
```

- BUILD SUCCESSFUL in 26 s 672 ms（43 tasks）。
- 产物 `entry/build/default/outputs/default/entry-default-signed.hap`，
  **155,990,947 B**，MD5 `7ce96326aff3f3f089100aaa3262df44`。
- 双机 `hdc install -r` 均 `install bundle successfully`。

## 4. 双机实拍与量测

状态：App 前台停在 `ViewerTestAbility`；自动旋转关闭、视角预设「正面」、拆解 0%、6 部件全显。

| 项 | 平板 | 手机 |
|---|---|---|
| `Scene.load ok`（hilog） | 58 ms | 77 ms |
| 页面加载读数 | 240 ms | 395 ms |
| 旋转帧率 | 60.0 fps | 60.1 fps |
| 6 部件查找 | 全部命中（无 MISSING） | 全部命中 |
| 截图 | `docs/shots/5098_reexport_1920s_tablet.png` | `docs/shots/5099_reexport_1920s_phone.png` |

加载耗时阈值 ≤2 s：**通过**（页面读数 240 / 395 ms）。

## 5. 与原版渲染对照（设备内 A/B）

「原版」取 P0 转换件 `1920s-upright-p0.glb`（由同一交付原 GLB 重打包，P0 已验证可加载）。

方法：先装 E1 新构建截图，再装 P0 工作树既有签名 HAP（同一测试页、默认加载 p0 件），
两套均置同一状态（自动旋转关、正面预设、拆解 0%），对 hero 视口区做逐像素比对。

| 设备 | 视口区 | 最大通道差 | >2 像素 | >30 像素 |
|---|---|---|---|---|
| 平板 | 1505×740 | 1 | 0（0.0000%） | 0 |
| 手机 | 1088×876 | 1 | 0（0.0000%） | 0 |

结论：**新模型与 P0 转换件渲染逐像素一致**（max 1 为 JPEG 采样噪声）。

## 6. 结论

1920s 重导出件可直接被 ArkGraphics 3D 加载，无 `EXT_mesh_gpu_instancing`，
几何按节点独立重打包，6 顶层部件名不变，材质贴图像素级不变；
双机加载 ≤2 s、渲染与原版一致。E1 通过，进入 E2 其余四台。
