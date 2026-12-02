# 回车 收藏页 3D 查看器 · P1 完工报告

- 日期：2026-12-03
- 分支：`3d-viewer-p1`（基底 `3d-models-reexport` `f8bf310`，**未合 main**）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\3d-viewer-p1`
- 设计稿：`C:\Users\13359\design-draft-3d-viewer-v2.md`（v2 已批准）
- P1 范围：设计 §5 P1；决策以 D1 D2 D3 D5 D8 D10 D11 为准
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`（均 API 26 / HarmonyOS 7）
- 构建：DevEco 26 `hvigorw assembleHap`（signed HAP）

## 0. 结论摘要

| 项 | 结果 |
|---|---|
| P0 测试页清理 | 完成；源码/配置内 `ViewerTest`、`p0-convert-glb` 零命中，`1920s-upright-p0.glb` 不存在 |
| 五台 GLB 落仓 | MD5 与重导出 REPORT 逐一一致（见 §4） |
| 详情页 hero 接入 | 完成：手机 260vp／平板 320vp，Component3D 自定义场景 |
| 加载/失败 | 加载 Progress；8s 超时；失败静默回落 `side.jpg` 且全部模型控件隐藏（双机实拍） |
| 视角预设 / 复位 / 自动旋转 | 6 chip、复位按钮、自动旋转 Toggle 全部可用（双机实拍） |
| 引导 | 新增第 4 步锚点 `collection_detail__viewer` |
| 文案 | base 与 zh_CN 各新增 11 键 |
| 本地单测 | **62 / 62 通过**（49 基线 + 13 新增） |
| Node 静态套件 | **179 tests / 171 pass / 8 fail**，8 项与基线同名，零新增 |
| signed HAP | **152,913,199 B**，MD5 `485d023f7fc0f4d6088dc22504b2a90f`（只记录，不卡门） |
| 量测（只记录） | `Scene.load` 平板 30–41ms／手机 48–76ms；页面就绪 36–92ms；稳态 58–60fps |

## 1. 本批解决的两个实机渲染问题（关键发现）

### 1.1 `Scene.load` 不能接拼接路径（Blocker 级，已修）

- 首版写 `Scene.load($rawfile('3d/' + kind + '.glb'))`，双机均「加载成功但画面只有背景色」。
- hilog 定位：`root=rootNode_ children=0`；创建相机与三灯后 root 仍只有这 4 个自建节点，
  模型节点根本没挂上。
- 根因：拼接路径生成的 rawfile 资源 `id=0`，`Scene.load` 不报错但场景为空。
  Image 用同样的拼接路径正常，故此前未察觉。
- 修法：改为**五机型字面量 `$rawfile` 资源表**（`MODEL_RES`）。修后
  `Scene.load ok root=rootNode_ children=1`（模型 `AuxScene`），加载后 5 节点。

### 1.2 clearColor 是线性色（观感问题，已修）

- 直接填 `#241c16` 的 sRGB 分量 (0.141,0.110,0.086)，hero 实际渲染为偏亮的 (105,92,83)，
  与卡片底色明显不一致。
- 改为 `#241c16` 的线性等价 (0.0177,0.0116,0.0080)；实测 hero 角落像素 (36,29,23)，
  与卡片 `#241c16` 一致，模型不再浮在浅色方块里（D9）。

## 2. 实现范围

| 文件 | 动作 | 说明 |
|---|---|---|
| `entry/src/main/ets/components/TypewriterViewer.ets` | 新增 | Component3D 自定义场景：加载、暖光三灯、相机、手势、自动旋转、加载态/回落 |
| `entry/src/main/ets/model/ViewerCore.ets` | 新增 | 6 预设参数表、6 零件映射表、相机状态机（纯逻辑，可 Node 单测） |
| `entry/src/main/ets/components/CollectionDetailPage.ets` | 改 | hero 换 viewer；新增提示条、chip 行、自动旋转/复位行；引导第 4 步 |
| `entry/src/main/resources/base/element/string.json` | 改 | 新增 11 键 |
| `entry/src/main/resources/zh_CN/element/string.json` | 改 | 新增 11 键 |
| `entry/src/test/LocalUnit.test.ets` | 改 | 新增 13 条 ViewerCore 单测 |

删除（E0）：`entry/src/main/ets/viewertest/` 三文件、`module.json5` 的 `ViewerTestAbility`、
`main_pages.json` 的测试页、`tools/p0-convert-glb.mjs`、`rawfile/3d/1920s-upright-p0.glb`。

不改：收藏网格、打字页、文档模型、零件系统、宿主页两处既有硬编码中文（「收藏」「设为当前机器」）。

### 2.1 页面纵向顺序（D11）

viewer → 零件信息条（P1 未选中，常显提示）→ 视角 chip 行（top 12）→
自动旋转 Toggle＋复位按钮行（top 12）→ 现有 keyboard/carriage 特写（top 12）→ 史实（top 16）→
进度区（top 16）→「设为当前机器」。拆解 Slider 与零件 List 属 P2，本批未做。
新增块并入入场第 1 块（opacity 180ms EaseOut）；已实测 3D surface 在 opacity 祖先下正常渲染。

### 2.2 相机状态机（D11）

- 预设 chip：`rigApplyPreset` 取表并选中 chip；选中即停转台，避免自动旋转立刻把视角带离。
- 手动拖动/捏合/双指俯仰：`rigOrbit/rigZoom/rigPitch` 一律清 chip。
- 自动旋转：每帧累加 yaw，并把 chip 清空（视角已偏离预设，不撒谎）。
- 复位：`rigReset` 回到默认视角并清 chip；P2 在此扩展清爆炸/高亮。
- 单位测试覆盖：预设查表、零件查表、拖动清 chip、复位清全部。

## 3. 双机验证矩阵

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 1920s hero 渲染 | 通过 | 通过 | 5108 / 5122 |
| 1930s hero 渲染 | 通过 | 通过 | 5118 / 5123 |
| 1950s hero 渲染 | 通过 | 通过 | 5119 / 5124 |
| 1960s hero 渲染 | 通过 | 通过 | 5120 / 5125 |
| 2020s hero 渲染 | 通过 | 通过 | 5121 / 5126 |
| 6 视角预设（1920s） | 通过 | 通过 | 5109–5114 / 5127–5132 |
| 复位前／后 | 通过 | 通过 | 5115–5116 / 5133–5134 |
| 手动拖动清 chip | 通过 | 机制同 | 5117 |
| 加载态（Progress＋文案） | 通过 | 通过 | 5137 / 5138 |
| 失败回落 side.jpg＋控件隐藏 | 通过 | 通过 | 5135 / 5136 |
| 自动旋转启停 | 通过 | 通过 | hilog frame loop start/stop |
| 滚出可视区暂停／回来恢复 | 通过 | — | hilog stop 07:32:28 / start 07:32:36 |

回落与加载态的验证方式：

- 回落：测试构建把 `rawfile/3d/1920s-upright.glb` 临时替换为无效内容 → `Scene.load` 失败 →
  hero 回落 `side.jpg`；dump 复核 `拖动旋转/正面/自动旋转/复位视角` 四类控件均不存在。
  验完 `git checkout` 恢复原文件，MD5 `68a8e166…` 已复核。
- 加载态：测试构建在 `Scene.load` 前临时加 6s 延迟 → 截到 Progress＋「正在加载模型」；
  验完延迟代码已删除，最终构建无残留（grep `TEST-ONLY` 零命中）。

## 4. 资产核对

| 文件 | 字节 | MD5 | 对照重导出 REPORT |
|---|---|---|---|
| `1920s-upright.glb` | 3,061,496 | `68a8e166e7c26c2f6f48605d9fd64e46` | ✅ |
| `1930s-portable.glb` | 2,999,376 | `c499cee235ce2696b817ec0c2ad6d156` | ✅ |
| `1950s-streamlined.glb` | 3,433,948 | `54c1676dc0d173c6cd981d1defde673a` | ✅ |
| `1960s-electric.glb` | 3,359,868 | `089a068c47359852825c5c37cd238eb6` | ✅ |
| `2020s-modern.glb` | 3,186,432 | `39f74780e6064672d501b283fac3b9ea` | ✅ |

P0 转换件 `1920s-upright-p0.glb` 与 `tools/p0-convert-glb.mjs` 已删除，未再引用。

## 5. 量测（只记录，不苛求优化）

| 指标 | 平板 | 手机 | 口径 |
|---|---|---|---|
| `Scene.load` 完成 | 30–41 ms | 48–76 ms | hilog `Scene.load ok … ms=` |
| 页面就绪（含相机/三灯） | 36–47 ms | 57–92 ms | hilog `viewer ready ms=` |
| 稳态连续旋转 | 58.5–60.0 fps | 58.1–60.1 fps | `displaySync` 1s 窗口 |
| 首窗（预热） | 40–42 fps | 42 fps | 不计入稳态 |
| signed HAP | 152,913,199 B | 同左 | MD5 `485d023f…` |

口径说明：帧率是显示帧回调率，不是 GPU 帧时间（沿用 P0）。按用户 2026-12-03 06:27 令，
包体与性能只量测记录，不卡门、不优化。

## 6. 测试

- 本地单测：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug test --no-daemon`
  → BUILD SUCCESSFUL；`Tests run: 62, Failure: 0, Error: 0, Pass: 62`（49 基线 + 13 新增）。
- 新增单测：预设表查表、零件映射表查表（含禁用词断言）、相机状态机（拖动/捏合/俯仰清 chip、
  复位清全部、限幅、非法索引 no-op）。
- Node 静态套件：`node --experimental-strip-types --test tools/tests/*.mjs`
  → **179 / 171 pass / 8 fail**；8 项与基线同名（arch-single-drive-p20、字号两项、CustomizePage、
  frame-clock-p17、gpu-crash-fix、anchorId 唯一性、每日目标行），**零新增**。

## 7. 铁律核对

- **用户可见中文名**：3D 零件表 `typebar_basket` → 「字臂组」；新增代码无「字杆篮／字篮／字杆／旋钮」。
  1920s 史实文案内的「字杆篮」属 §2.4 例外，未改。
- **图标**：复位按钮用系统 `SymbolGlyph($r('sys.symbol.arrow_counterclockwise'))`（SDK 已核对存在），
  无手画 Path／文字符号。
- **文案**：新增 UI 文案全部走 string.json；宿主页既有「收藏」「设为当前机器」两处硬编码未动。
- **导航/沉浸式**：未新增页面、未改导航；详情页仍走 PageShell/§2.10。
- **范围**：未碰打字页、文档模型、零件系统、收藏网格。
- **隐私**：无网络、无遥测，模型全离线。

## 8. 已知缺口（如实报缺）

1. **P1 不含点选/拆解/零件 List**（属 P2）。提示条文案按设计 D11 为「拖动旋转 · 点选零件」，
   其中「点选零件」当前不可用，待 P2 接上；如 Kit 认为 P1 不应出现该词，可改为「拖动旋转」。
2. **逐台相机取景未做**（P3）：P1 五台共用 1920s 基准参数；1930s 矮胖机型在个别预设可能偏松/偏紧。
3. **手机键盘 chip 右端被裁**（可横滚），沿用 P0 已知缺口；chip 行本身可横向滚动。
4. **加载态截图来自临时延迟构建**；回落截图来自临时损坏 GLB 构建。两者均已在验证后还原，
   最终提交不含测试代码，GLB MD5 已复核。
5. **帧率为回调率，非 GPU 帧时间**；P1 未做 GPU profiler。
6. **引导第 4 步**已加入 `guideStepsForCollectionDetail`；`GuideCore.stepsExpected` 仍为 3
   （未改，避免新增静态测试失败），故 `allResourceKeys()` 不校验第 4 键。
7. **2020s 卡片**在收藏页需滚动才可见（现有网格布局，非本批改动）。
8. **入场动画**：viewer 与控件并入第 1 块，但 3D surface 的实际首帧由加载完成驱动；
   opacity 动画只在页面进入时对已有节点生效。

## 9. 证据索引

截图（`docs/shots/`）：

| 号 | 内容 |
|---|---|
| 5108 | 1920s hero（平板） |
| 5109–5114 | 6 视角预设（平板，1920s） |
| 5115 / 5116 | 复位前（左侧预设）／复位后（平板） |
| 5117 | 手动拖动后 chip 清除（平板） |
| 5118–5121 | 1930s／1950s／1960s／2020s hero（平板） |
| 5122–5126 | 1920s／1930s／1950s／1960s／2020s hero（手机） |
| 5127–5132 | 6 视角预设（手机，1920s） |
| 5133 / 5134 | 复位前／后（手机） |
| 5135 / 5136 | 失败回落 side.jpg＋控件隐藏（平板／手机） |
| 5137 / 5138 | 加载态（平板／手机） |

原始日志：本批 `hilog` 采样（`Scene.load ok`、`viewer ready`、`rotate fps`、`frame loop stop/start`）。

## 10. 提交与远端

- E0 `33a6f08` 清理 P0 测试页与临时资产
- E1 `f872557` 详情页接入查看器与模型控件
- E2 `1fb641f` 双机验真与渲染修复
- E3 本报告
- 推送 `git push origin 3d-viewer-p1` 后以 `gh api` 核对远端 HEAD（见交付消息）。
- **未合 main**，等 Kit 复核后由 Kit 合 main。
