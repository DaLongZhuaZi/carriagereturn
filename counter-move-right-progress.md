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
- 阶段 3：门图差异定位与 A/B 静止门（基线不自行替换，见阶段 3）＋单测全量（基线 179/170/9）。
- 阶段 4：自验齐套 + `docs/evidence/audit/topcover-counter-right-REPORT.md` + 推远端 + gh api 核对 HEAD。

---

## 阶段 2：双机实拍与像素验收

### 2.1 构建与安装

- 工作树首次构建：`ohpm install --all`；`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  → **BUILD SUCCESSFUL**（43 tasks；仅既有警告）。HAP `entry-default-signed.hap` **140,036,726 B**。
- 构建生成的 `ngf_framework/BuildProfile.ets` 行尾变化已还原，未带入提交。
- 平板 MLR-AL10（`192.168.5.133:42355`）与手机 ADA-AL00U（`2UCUT24724009680`）均安装成功；
  开工前两台均已 `power-shell timeout/wakeup/setmode 602`，屏幕亮度平板 158.3／手机 160.9（>20 亮屏）。

### 2.2 实拍（双机五机型 A/B，空纸、灯开、引导关闭）

- 流程：`bm clean` 冷启 → 跳过引导 → 开始打字 → 逐机切主题 → 每机连拍 A/B（间隔 1.5s）。
- 空纸校验（MainScreen parts）：平板 `paperTop=295.6 paperBox=109.6`、手机 `paperTop=124.9 paperBox=87.0`，
  五机型全部一致，与 AGENTS 基线前置值相同；`TopCover26` 面板资产逐机核对为对应机型 PNG；`count=0`。

| 设备 | 1920s | 1930s | 1950s | 1960s | 2020s |
|---|---|---|---|---|---|
| 平板 | 4352(A)/4353(B) | 4354/4355 | 4356/4357 | 4358/4359 | 4360/4361 |
| 手机 | 4362/4363 | 4364/4365 | 4366/4367 | 4368/4369 | 4370/4371 |

状态与日志：`docs/evidence/audit/topcover-counter-<dev>-state.json`、`topcover-counter-<dev>-logs.txt`。

### 2.3 像素验收（三项，每机 13 项；双机 130 PASS / 0 FAIL）

`python -I tools/_topcover_counter_px.py all` → `topcover-counter-pixels-<dev>.txt`。

- **① 左缘/凹槽无交叠**：三行（y=0.25/0.28/0.30H）窄窗边缘检测，左缘平板 0.7894–0.7913、
  手机 0.7892–0.7908（目标 0.790±0.005），且全部 >0.783（凹槽极右点 0.775+0.008 余量）；
  凹槽与计数器之间 0.775–0.787W 带与面板 PNG 同分数差 ≤4（裸面板，计数器未压槽）。
- **② 右缘在盖板内**：右缘平板 0.9594–0.9606、手机 0.9592–0.9608（目标 0.960±0.005），
  全部 ≤0.972（盖板外沿 98%、镀铬环内沿≈97.4%）；0.966–0.972W 带与面板 PNG 差 ≤3。
- **③ 其他件未动**：顶盖区去计数器带 vs 上一批同机型实拍（4340–4351）
  **mean=0.000 / max=0 / pct>30=0.0000%**（五机型×双机全 0）；滚花轮区同 0.000；
  铭牌/拨片取样中位差 0；红线顶带 mean=0.000。即计数器以外像素与上一批逐像素相同。
- 目视：平板 1920s 新旧对比裁片确认框体+数字整体右移、左缝清晰、右缘留边。

---

## 阶段 3：门图与单测

### 3.1 A/B 静止门（顶盖相关门图，双机五机型 10 对）

`python -I tools/_topcover_counter_gate.py` → `docs/evidence/audit/topcover-counter-gate.txt`。

- 10 对 A vs B：keyboard / frame_left / frame_mid / frame_right **全部 0.00% / max 0**，全 PASS。
  新构建满足 §5 静止前置（空纸、灯开、Courier Prime、逐机配色已核对）。

### 3.2 增量差异定位（vs 上一批同机型实拍 4340–4351）

- 双机五机型四区：keyboard / frame_left / frame_mid **全部 0.00%**；
  仅 `frame_right` 变化（平板 1.75–2.57%、手机 3.97–5.49%）；
- 超阈像素 bbox 双机五机型全部落在计数器足迹内：
  平板 `x1216–1536, y1024–1073`（cover-frac x 0.7600–0.9600、y 0.2543–0.3960）；
  手机 `x929–1175, y1184–1295`（cover-frac x 0.7590–0.9600、y 0.1278–0.4005）。
  即本批增量只有计数器平移，门图其余区域与上一批逐像素相同。

### 3.3 vs 现行门图基线（不自行替换基线）

- 双机四机基线（3578/3579、1084–1086、1017–1019）比对 **FAIL**，但为**既有基线债**：
  现行基线停在顶盖按机型换色批之前（recolor 批 663ad95 已合 main 但未重拍基线）。
  本批实测平板 1920s frame 8.14/28.31/6.17%，与 recolor 报告的 8.14/28.31/5.98% 一致，
  frame_right 仅 +0.19pp（平板）／+0.40pp（手机 11.98→12.38%），其余为换色差异。
- **决定**：本批不替换 8 张基线文件。理由：① AGENTS §5 要求差异定位与原因经批准人确认后才可重拍，
  执行端不得自行换基线；② 若此时重拍会把上一批未获基线批准的换色差异一并烘进本批基线，混淆责任。
  本批 A 图（4352/4354/4356/4358、4362/4364/4366/4368）已按基线前置（空纸、灯开、逐机配色、
  A/B 四区 0.00%）拍好，可经 Kit 确认后直接作为新基线（重命名替换 3578/3579、1084–1086、1017–1019）。
- 2020s 参考基线 2376/2377 未重拍：其状态为 IM Fell English 字体，与当前默认态不同；
  2020s 计数器移动由 4360/4361、4370/4371 覆盖。

### 3.4 单测（全量，基线 179/170/9）

`node --experimental-strip-types --test tools/tests/*.mjs` → `topcover-counter-tests.txt`：

- **179 tests / 170 pass / 9 fail**，与基线完全一致、**零新增**；
- 9 个失败项与既有基线逐条同名：arch-single-drive-p20、字号范围、生效字号、CustomizePage、
  frame-clock-p17、gpu-crash-fix、guide-keys anchorId、knob-static、stats-static 每日目标。

---

## 阶段 4：自验、REPORT 与推送

- 自验齐套：构建 BUILD SUCCESSFUL（HAP 140,036,726 B）、双机安装冷启、实拍 4352–4371、
  像素 130/0、门图 A/B 10 对 0.00%、增量定位仅计数器足迹、单测 179/170/9；
  分支 diff 仅 `TopCover26.ets`（+14/−2）＋证据/截图/工具，无 `.bak`、无构建产物。
- REPORT：`docs/evidence/audit/topcover-counter-right-REPORT.md`。
- 推送：`topcover/counter-move-right` → 远端 HEAD 回执见 REPORT §10（gh api 核对）。
- 不合 main，等 Kit 复核。
