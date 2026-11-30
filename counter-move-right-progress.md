# 顶盖计数器右移 · 进度账本（topcover/counter-move-right）

- 日期：2026-12-01
- 分支：`topcover/counter-move-right`
- 基底：`main` = `663ad95`（顶盖按机型换色回执补记）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\counter-right`
- 任务：计数器 x76% → x79%（右移 3% 槽位宽）；y13%、w17%、h27% 不变；
  只改 `TopCover26.ets` 计数器的 x 定位；不动拨片/铭牌/滚花轮/凹槽/红线/尺寸/字体/换色；
  不合 main，推远端分支等 Kit 复核。
- 截图号：本批从 **4352** 起接（`git ls-files docs/shots` 已用最大号 4351）。

---

## 阶段 1：量测与改位

### 1.1 现状量测（main 663ad95）

**代码定位**（`entry/src/main/ets/components/type26/TopCover26.ets`）：

- 常量 `ODO_X_FRAC = 0.76`、`ODO_Y_FRAC = 0.13`、`ODO_W_FRAC = 0.17`、`ODO_H_FRAC = 0.27`；
  内缩 `ODO_INSET_X_FRAC = 0.075`、`ODO_INSET_Y_FRAC = 0.14`。计数器三处用到 x：
  数字窗 `winX()`、命中层 Column、框体 PNG。
- **关键事实**：计数器框不是代码画的，而是烘焙在整槽画布 PNG 里
  （`ui-parts/topcover-odometer-<机>-v1(-wide).png`，与面板同画布 2448×813 / 3200×692），
  运行时 Image 挂在 (0,0)、宽高=槽位、`ImageFit.Fill`；`render_odometer()`（`tools/make-topcover-assets.py` L456）
  按 `x=int(0.76·W)` 烘焙。只改 `ODO_X_FRAC` 会让数字窗/命中层右移而框体留在原处（错位），
  因此本批在 `TopCover26.ets` 内补一个 `ODO_PNG_X_FRAC = 0.76`，
  把整张 PNG 右移 `(0.79−0.76)·W`，使**框体与数字窗、命中层同步右移 3%W**；资产文件不动。

**资产实测**（PNG alpha 非零包围盒，脚本量测）：

| 资产 | 画布 | 框体 x 范围 | y 范围 |
|---|---|---|---|
| `topcover-odometer-1920s-v1-wide.png` | 3200×692 | 0.7600–0.9300（2432–2976 px） | 0.1286–0.3974 |
| `topcover-odometer-1920s-v1.png` | 2448×813 | 0.7598–0.9297（1860–2276 px） | 0.1292–0.3985 |

五机型计数器 PNG 几何同源，包围盒同值（仅颜色不同）。

**屏幕落点**（顶盖槽位实测：平板 basket `[0,936,1600,1282]`＝1600×346 px；
手机 basket `[0,1132,1224,1539]`＝1224×407 px；来源 `topcover-recolor-*-state.json`）：

| 指标 | 改前 76% | 改后 79% |
|---|---|---|
| 计数器左缘（平板） | 1216 px | **1264 px** |
| 计数器右缘（平板） | 1488 px（93%） | **1536 px（96%）** |
| 计数器左缘（手机） | 930.2 px | **967.0 px** |
| 计数器右缘（手机） | 1138.3 px（93%） | **1175.0 px（96%）** |
| 计数器 y 带（平板） | 981.0–1074.4 px | 不变 |
| 计数器 y 带（手机） | 1184.9–1294.8 px | 不变 |

**凹槽右缘**（面板 PNG 几何：中心 50%W、rx 27.5%W、ry 42%H，顶点 y=5%H，`render_panel` 同源）：

- 椭圆极右点 77.5%W（y=5%H，计数器 y 带之外）；计数器 y 带（13%–40%H）内最右点在 y=13%H：
  `0.5+0.275·sqrt(1−((0.13−0.05)/0.42)²) ≈ 77.0%W`；向下逐渐收窄（y=40%H 时 ≈65.2%W）。
- 改前：左缘 76% 与槽缘（77.0–77.5%）交叠 1.0–1.5%W（D10 原交叠处置）。
- 改后：左缘 79% ⇒ 最窄处（y=13%H）缝 ≈2.0%W＝平板 32 px / 手机 24.5 px；
  按椭圆极右点 77.5% 的保守口径缝 1.5%W＝平板 24 px / 手机 18.4 px。
- 右缘 96% vs 盖板 2%–98%（`render_panel` px=0.02W、pw=0.96W）⇒ 右侧余量 2%W＝平板 32 px / 手机 24.5 px。

### 1.2 改动点（仅 `TopCover26.ets`，3 处）

1. `ODO_X_FRAC` 0.76 → **0.79**；注释更新为右移批口径（尺寸与 y 不变、缝隙与余量）。
2. 新增 `ODO_PNG_X_FRAC = 0.76`（资产烘焙左缘，与 `make-topcover-assets.py` L456 同源），
   注释写明「日后重烘焙资产到 0.79 须同步改本值」。
3. `Odometer26.build()` 框体 Image 增加 `.position({ x: (ODO_X_FRAC − ODO_PNG_X_FRAC)·widthVp, y: 0 })`；
   文件头「资产分数＝槽位分数」条目补一行计数器平移例外。

**未动**：拨片 `DIAL_*`、铭牌 `PLATE_*`、滚花轮 `WHEEL_*`、凹槽 `GROOVE_*`、红线色带 `RIBBON_*`、
计数器 y/w/h 与内缩、字体/字色、`METAL_STYLES` 换色状态、资产 PNG、`make-topcover-assets.py`、Index.ets。

### 1.3 差异面预期

- 顶盖内：仅计数器框+数字窗整体右移 3%W（旧位 76–93% 让出、新位 79–96% 占据），
  其余件（拨片、铭牌、滚花轮、凹槽、红线、面板）像素不动。
- 门图四区：计数器落在帧右区（x 0.67–1.0）的顶盖带内，预计只在 `frame_right` 出现合法差异
  （平板 y≈1024–1074 px、手机 y≈1185–1295 px 带内），`keyboard`/`frame_left`/`frame_mid` 应 0.00%。

### 1.4 后续阶段计划

- 阶段 2：双机实拍（五机型 A/B）＋像素验收三项（左缝、右缘在板内、其余件未动）。
- 阶段 3：门图差异定位与按仪式重拍 8 张基线（待批准人确认）＋单测全量（基线 179/170/9）。
- 阶段 4：自验齐套 + `docs/evidence/audit/topcover-counter-right-REPORT.md` + 推远端 + gh api 核对 HEAD。
