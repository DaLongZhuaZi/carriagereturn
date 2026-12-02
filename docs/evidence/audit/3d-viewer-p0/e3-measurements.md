# E3 · 量测、失败路径与包体（双机）

日期：2026-12-03
构建：`3d-viewer-p0`，signed HAP 157,293,989 B（5 台 GLB 已入包）。

## 1. 加载耗时与连续旋转帧率

量测口径：`Date.now()` 包住 `Scene.load` + 相机/灯光/部件查找；帧率由
`displaySync` 的 `frame` 回调按 1 秒窗口计数（hilog `rotate fps=… frames=…`）。
**注意：这是显示帧回调率，不是 GPU 帧时间**；P0 用它证明「渲染循环稳定在 60Hz」，
更细的 GPU 帧时间需 P1 用 profiler 复核。

| 设备 | density | hero vp | 渲染目标 px（上限 2.0） | Scene.load | 旋转帧率 |
|---|---|---|---|---|---|
| 平板 MLR-AL10 | 2.38 | 633.7×320 | 1267×640 | **236 ms** | 首窗 34.7，其后连续 26 窗 **60.0** |
| 手机 ADA-AL00U | 3.38 | 322.7×260 | 645×520 | **391 ms** | 首窗 20.7，其后连续 25 窗 **60.1** |

结论：加载 ≤2 s 通过；连续旋转 ≥30 fps 通过（首秒含着色器/管线预热，不计入稳态）。
原始日志：`perf-tablet.txt`、`perf-phone.txt`。

## 2. 失败路径（D3）

做法：测试构建里把 `rawfile/3d/1920s-upright-p0.glb` 临时替换为 9 字节非 GLB 文件
（真文件改名 `.bak`），重新 `assembleHap`、双机安装启动。

结果（双机一致）：

```
E ViewerP0: load failed: Scene creation failed
E ViewerP0: page load error, fallback to side.jpg: Scene creation failed
```

- hero 回落现有 `machine/1920s-upright-side.jpg`，无错误弹窗、页面其余结构不变；
- 与模型绑定的全部控件消失：视角 chip 行、拆解 Slider、自动旋转 Toggle、复位按钮、
  6 行零件 List、零件信息条；UI dump 中「正面/拆解/自动旋转/机身」文本均为 0 条；
- 截图：`5096_p0_e3_fallback_tablet.jpeg`、`5097_p0_e3_fallback_phone.jpeg`。
- 修复了回落态内容被 Scroll 垂直居中导致 hero 上方留白的问题：
  内容 Column 加 `constraintSize({ minHeight: '100%' })` + `justifyContent(Start)`。

测完已恢复真文件并重装双机（正常态截图 5094/5095）。

## 3. 自动场景是否暴露节点操作

不暴露。Auto Scene 的 `scene` 只接受资源路径，框架内部管理相机/灯光/交互，页面拿不到
`Scene` 对象，无法 `getNodeByPath`、改 `visible` 或访问材质。详见 `auto-scene-note.md`。
D2 条件分支因此定稿：主链 Custom Scene。

## 4. 爆炸向量与 preview.html 一致性

逐项核对 `preview.html` 的 `PART_DEFINITIONS.explodeDir` 与 `ViewerScene.ets` 的 `PART_DEFS`：

| 部件 | preview.html | ViewerScene.ets | 一致 |
|---|---|---|---|
| body_frame | `[0, -0.02, 0.01]` | `(0, -0.02, 0.01)` | 是 |
| top_cover | `[0, 0.08, 0.02]` | `(0, 0.08, 0.02)` | 是 |
| typebar_basket | `[0, 0.03, 0.07]` | `(0, 0.03, 0.07)` | 是 |
| carriage_platen | `[0, 0.06, -0.08]` | `(0, 0.06, -0.08)` | 是 |
| keyboard | `[0, -0.01, 0.09]` | `(0, -0.01, 0.09)` | 是 |
| paper_sheet | `[0, 0.11, -0.06]` | `(0, 0.11, -0.06)` | 是 |

坐标系：模型本地坐标，`amount ∈ [0,1]`，`node.position = base + dir * amount`，
与 preview.html `setExplode` 同式。爆炸 50% 截图：`5085_p0_e2_explode50_tablet.jpeg`。

## 5. 五台模型入包与包体

| 文件 | 字节 | 核对 |
|---|---|---|
| `1920s-upright.glb`（交付原件） | 4,364,860 | 一致 |
| `1920s-upright-p0.glb`（P0 转换件） | 3,054,808 | 新增 |
| `1930s-portable.glb` | 2,978,480 | 一致 |
| `1950s-streamlined.glb` | 3,435,844 | 一致 |
| `1960s-electric.glb` | 3,361,768 | 一致 |
| `2020s-modern.glb` | 3,188,332 | 一致 |
| 合计 | 20,384,092 | — |

- **signed HAP：157,293,989 B（约 157.3 MB）**，低于设计工作上限 160 MB，余量约 2.7 MB。
- 安装后数据区（el2）实测 20 MB（`du -sh /data/app/el2/100/base/com.dlzz.carriagereturn`），
  与 rawfile 总量同量级；bundle 区无读取权限，未取得精确安装占用。
- 应用商店正式限额仍未核查（P0 未联网查商店规则）；若商店限额低于 160 MB，按设计 §7.5 预案处理。

## 6. hero 高度与像素比上限 2.0 的实际观感

- 平板 hero 320 vp：模型占满宽度，比例合适；手机 260 vp：首屏仍能看到完整机器与下方控件。
- 像素比上限 2.0：平板 density 2.38 → 渲染 1267×640（原生约 1508×762，降 16%）；
  手机 density 3.38 → 渲染 645×520（原生约 1091×879，降 41%）。
- 观感：平板几乎无损；手机边缘略软但可接受，未见明显锯齿/糊。截图 5094（平板）、5095（手机）。
- 建议 P1：手机可评估 2.0–2.5 之间的上限，或按设备档位给；P0 不追高。

## 7. 已知缺口

1. 帧率为 displaySync 回调率，不是 GPU 帧时间；P1 需 profiler 复核。
2. 失败路径用「同名无效文件」模拟，未真正删除文件（编译器需要 rawfile 存在）；
   运行时行为与缺失文件一致（`Scene.load` 拒绝）。
3. 应用商店包体限额未查。
4. 其余 4 台模型只入包核对大小，未做加载/渲染验证；按探针结论它们与原 1920s 同源，
   预计同样需要转换，P1 需逐台转换并验证。
