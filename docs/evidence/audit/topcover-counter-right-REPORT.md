# REPORT：顶盖计数器右移批（topcover/counter-move-right）

- 日期：2026-12-01
- 分支：`topcover/counter-move-right`（不合并 main，等 Kit 复核）
- 基底：`main` = `663ad9518c52db0bfe75fea0c4de802e3d648050`（顶盖按机型换色回执补记）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\counter-right`
- 任务：计数器 x76% → x79%（右移 3% 槽位宽）；y13%、w17%、h27% 不变；
  只改 `TopCover26.ets` 计数器的 x 定位；不动拨片/铭牌/滚花轮/凹槽/红线/尺寸/字体/换色。
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做。
  验收以截图为准（AGENTS「识屏验收铁律」），hilog/dump/脚本日志只作辅助。

---

## 1. 完成定义与结果一览

| 项 | 结果 |
|---|---|
| 计数器 x | **0.76 → 0.79**（右缘 93%→96%），y/w/h 与内缩未动 |
| 代码改动 | 仅 `TopCover26.ets`，+14/−2 行（3 处） |
| 构建 | `assembleHap` **BUILD SUCCESSFUL**，HAP **140,036,726 B** |
| 双机安装/冷启 | 平板 MLR-AL10、手机 ADA-AL00U 均成功 |
| 实拍 | 双机五机型 A/B 共 20 张：**4352–4371** |
| 像素验收 | **130 PASS / 0 FAIL**（每机 13 项 × 5 机型 × 2 设备） |
| 门图 A/B 静止 | **10 对四区全 0.00% / max 0** |
| 增量差异 | 仅 frame_right，bbox 恰为计数器足迹；其余三区 0.00% |
| 单测 | **179 / 170 / 9**，与基线一致、零新增 |
| 远端 | 推送 `topcover/counter-move-right`，gh api 核对 HEAD（见 §10） |

---

## 2. 实现路径（为什么只改一个文件还要加一个常量）

计数器由三部分组成：整槽画布 PNG（金属框 + 轮窗底）、代码滚动的四位数字窗、点按命中层。
`tools/make-topcover-assets.py` 的 `render_odometer()` 把框体**按 `x=int(0.76·W)` 烘焙进 PNG**
（资产 alpha 包围盒实测 0.7600–0.9300），运行时 Image 以 `ImageFit.Fill` 铺满槽位。
因此只把 `ODO_X_FRAC` 改成 0.79 会让数字窗/命中层右移、框体留在 0.76——错位。

本批按任务「只改 TopCover26.ets 里计数器的 x 定位」，在文件内补 `ODO_PNG_X_FRAC = 0.76`
（资产烘焙左缘，与生成脚本 L456 同源），把整张 PNG 右移 `(0.79−0.76)·W`：
框体、数字窗、命中层**同步右移 3%W**，资产文件与生成脚本均不动。

代码改动（3 处）：

1. `ODO_X_FRAC` 0.76 → **0.79**，注释更新为右移批口径。
2. 新增 `ODO_PNG_X_FRAC = 0.76`，注释写明「日后重烘焙资产到 0.79 须同步改本值以免二次平移」。
3. `Odometer26.build()` 框体 Image 增加
   `.position({ x: (ODO_X_FRAC − ODO_PNG_X_FRAC)·widthVp, y: 0 })`；
   文件头「资产分数＝槽位分数」条目补一行计数器平移例外。

**未动**：`DIAL_*`、`PLATE_*`、`WHEEL_*`、`GROOVE_*`、`RIBBON_*`、计数器 y/w/h 与内缩、
字体/字色、`METAL_STYLES` 换色状态、全部资产 PNG、`make-topcover-assets.py`、`Index.ets`。

像素证据（计数器以外逐像素未动）：顶盖区去计数器带 vs 上一批实拍
**mean=0.000 / max=0 / pct>30=0.0000%**（五机型×双机全 0），滚花轮区同 0；
铭牌/拨片取样中位差 0；红线顶带 mean=0.000。

---

## 3. 量测（改前→改后）

顶盖槽位实测：平板 `[0,936,1600,1282]`＝1600×346 px；手机 `[0,1132,1224,1539]`＝1224×407 px。

| 指标 | 改前 76% | 改后 79% |
|---|---|---|
| 左缘（平板/手机） | 1216 / 930.2 px | **1264 / 967.0 px** |
| 右缘（平板/手机） | 1488（93%）/ 1138.3 px | **1536（96%）/ 1175.0 px** |
| y 带（平板/手机） | 981.0–1074.4 / 1184.9–1294.8 px | 不变 |

凹槽（面板 PNG 烘焙：中心 50%W、rx 27.5%W、ry 42%H，顶点 y=5%H）极右点 77.5%W；
计数器 y 带内最右点在 y=13%H ≈77.0%W，向下收窄。

- 改前：左缘 76% 与槽缘交叠 1.0–1.5%W（D10 原交叠处置）。
- 改后：最窄处（y=13%H）缝 ≈2.0%W＝平板 32 px / 手机 24.5 px；
  按极右点 77.5% 的保守口径缝 1.5%W＝平板 24 px / 手机 18.4 px。
- 右缘 96% vs 盖板 2%–98% ⇒ 右侧余量 2%W＝平板 32 px / 手机 24.5 px。

---

## 4. 构建与安装

- 工作树首次构建需 `ohpm install --all`（否则 `ngf_framework` 解析失败）；
  `DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`。
- `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  → **BUILD SUCCESSFUL**（43 tasks，0 ERROR；警告均为既有 2in1/deprecated/重复 id）。
- HAP `entry-default-signed.hap` **140,036,726 B**（上一批报告 140,036,915 B，−189 B）。
- 构建生成的 `ngf_framework/BuildProfile.ets` 行尾变化已还原，未带入提交。
- 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 均安装成功并冷启；
  开工前两台执行 `power-shell timeout/wakeup/setmode 602`，亮度 158.3／160.9（>20）。

---

## 5. 双机实拍与像素验收

### 5.1 实拍（空纸、灯开、引导关闭，逐机切主题）

| 设备 | 1920s | 1930s | 1950s | 1960s | 2020s |
|---|---|---|---|---|---|
| 平板 | 4352(A)/4353(B) | 4354/4355 | 4356/4357 | 4358/4359 | 4360/4361 |
| 手机 | 4362/4363 | 4364/4365 | 4366/4367 | 4368/4369 | 4370/4371 |

- 空纸 parts：平板 `paperTop=295.6 paperBox=109.6`、手机 `paperTop=124.9 paperBox=87.0`，五机型一致。
- `TopCover26` hilog 逐机确认面板资产为对应机型 PNG；`ribbon=0 count=0`。
- 截图原始尺寸 1600×2560 / 1224×2776；状态与日志见
  `topcover-counter-<dev>-state.json`、`topcover-counter-<dev>-logs.txt`。

### 5.2 像素验收三项（130 PASS / 0 FAIL）

`python -I tools/_topcover_counter_px.py all` → `topcover-counter-pixels-<dev>.txt`。

**① 计数器左缘与凹槽右缘无交叠**

- 三行边缘检测（y=0.25/0.28/0.30H，窄窗 0.780–0.794W）：
  平板左缘 0.7894–0.7913、手机 0.7892–0.7908（目标 0.790±0.005），全部 > 0.783
  （凹槽极右点 0.775 + 0.008 余量）。
- 凹槽与计数器之间 0.775–0.787W、y 0.25–0.30H 屏幕像素与面板 PNG 同分数差 ≤4
  ——该带是裸面板，计数器未压到凹槽；计数器旧位（76–79%）已让出。

**② 计数器右缘在盖板内**

- 右缘平板 0.9594–0.9606、手机 0.9592–0.9608（目标 0.960±0.005），全部 ≤0.972
  （盖板外沿 98%、镀铬环内沿≈97.4%）。
- 0.966–0.972W 带与面板 PNG 差 ≤3（裸面板，计数器未溢出）。

**③ 无其他件移位**

- 顶盖区（去计数器带）vs 上一批同机型实拍（4340–4351）：
  mean=0.000 / max=0 / pct>30=0.0000%（十组全 0）；
- 滚花轮区 vs 上一批：mean=0.000 / max=0 / pct>30=0.0000%；
- 铭牌、拨片取样中位差 0；红线顶带 mean=0.000。
- 目视：平板 1920s 新旧裁片对比，框体＋数字整体右移、左缝清晰、右缘留边。

---

## 6. 门图

### 6.1 A/B 静止门（10 对，四区全 0.00%）

`topcover-counter-gate.txt`：双机五机型 A vs B，keyboard / frame_left / frame_mid / frame_right
全部 **0.00% / max 0**，10 对全 PASS。新构建满足 §5 静止前置。

### 6.2 增量差异定位（vs 上一批实拍 4340–4351）

- 双机五机型：keyboard / frame_left / frame_mid **全部 0.00%**；
  仅 `frame_right` 变化：平板 1.75–2.57%、手机 3.97–5.49%。
- 超阈像素 bbox 全部落在计数器足迹内：
  - 平板 `x1216–1536, y1024–1073`（cover-frac x 0.7600–0.9600、y 0.2543–0.3960）；
  - 手机 `x929–1175, y1184–1295`（cover-frac x 0.7590–0.9600、y 0.1278–0.4005）。
- 结论：本批增量只有计数器平移；门图其他区域与上一批逐像素相同。

### 6.3 vs 现行门图基线：不自行替换基线（重要）

双机四机基线（3578/3579、1084–1086、1017–1019）比对 **FAIL**，原因是**既有基线债**：
现行基线停在顶盖按机型换色批之前（recolor 批已合 main `663ad95`，但其任务只做「门图中间态」，
基线未重拍）。本批实测与 recolor 报告同口径数值一致：

| 设备/机型 | keyboard | frame_left | frame_mid | frame_right（本批 / recolor 报告） |
|---|---|---|---|---|
| 平板 1920s | 0.00% | 8.14% | 28.31% | **6.17% / 5.98%** |
| 平板 1930s | 0.00% | 7.03% | 26.46% | 8.08% / — |
| 平板 1950s | 0.00% | 12.63% | 28.55% | 10.88% / — |
| 平板 1960s | 0.00% | 9.57% | 25.54% | 10.79% / — |
| 手机 1920s | 0.18% | 12.49% | 41.51% | **12.38% / 11.98%** |
| 手机 1930s | 0.08% | 15.15% | 44.25% | 18.73% / — |
| 手机 1950s | 0.10% | 20.97% | 50.49% | 21.91% / — |
| 手机 1960s | 0.11% | 18.94% | 45.80% | 22.56% / — |

计数器平移只贡献 frame_right 的 +0.19pp（平板）/ +0.40pp（手机）；其余为换色差异。
**本批不替换 8 张基线文件**：AGENTS §5 要求差异定位与原因经批准人确认后才可重拍，
执行端不得自行换基线；且此时重拍会把上一批未获基线批准的换色差异一并烘进本批基线。
本批 A 图已按基线前置（空纸、灯开、Courier Prime、逐机配色、A/B 四区 0.00%）拍好，
**经 Kit 确认后可直接作为新基线**：

| 现行基线 | 本批候选 |
|---|---|
| 3578_1920s_gate_tablet.png | 4352_topcover_counter_1920s_tablet_a.png |
| 3579_1920s_gate_phone.png | 4362_topcover_counter_1920s_phone_a.png |
| 1084_1930s_baseline30_tablet_v13b.png | 4354_topcover_counter_1930s_tablet_a.png |
| 1085_1950s_baseline30_tablet_v13b.png | 4356_topcover_counter_1950s_tablet_a.png |
| 1086_1960s_baseline30_tablet_v13b.png | 4358_topcover_counter_1960s_tablet_a.png |
| 1017_1930s_baseline30_phone.png | 4364_topcover_counter_1930s_phone_a.png |
| 1018_1950s_baseline30_phone.png | 4366_topcover_counter_1950s_phone_a.png |
| 1019_1960s_baseline30_phone.png | 4368_topcover_counter_1960s_phone_a.png |

### 6.4 2020s 参考基线

2376/2377 为 IM Fell English 字体状态（AGENTS 注明只作同状态参考、不作 0.00% 门），与当前默认态
（Courier Prime）不同，本批不重拍；2020s 计数器移动由 4360/4361、4370/4371 覆盖。

---

## 7. 单测

`node --experimental-strip-types --test tools/tests/*.mjs` → `topcover-counter-tests.txt`：

- **179 tests / 170 pass / 9 fail**，与基线 179/170/9 完全一致、**零新增**；
- 9 个失败项与既有基线逐条同名：arch-single-drive-p20、字号范围 12–26、生效字号、
  CustomizePage、frame-clock-p17、gpu-crash-fix、guide-keys anchorId、knob-static、
  stats-static 每日目标。

---

## 8. 已知限制与注意事项

1. **基线未替换**（§6.3）：等待 Kit 对「换色批＋计数器右移」一次性批准基线重拍；候选图已备好。
2. **资产仍按 0.76 烘焙**：`ODO_PNG_X_FRAC=0.76` 与生成脚本同源；若日后把资产重烘焙到 0.79，
   必须同步改此常量，否则二次平移。
3. **截图噪声**：抓屏为 `snapshot_display` JPEG→PNG，像素比对受 JPEG 量化影响；
   判据采用 A/B 四区 0.00% 与带外 min/max 统计，已足以证明静止与差异定位。
4. **设备覆盖**：任务要求平板＋手机双机；折叠模拟器未在本批范围。
5. **交互**：计数器点按切模式命中层随 `ODO_X_FRAC` 同步右移 3%W；本批未改交互逻辑，
   空文档下三种模式计数均为 0，未做可见性交互截图（任务未要求）。
6. 本工作树为 Windows git worktree；构建产物与临时 `_lamp_dev` 抓屏缓存未提交。

---

## 9. 复现命令

```bash
# 构建（工作树首次需 ohpm install --all）
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap

# 双机实拍（bm clean 冷启 → 空纸 → 五机型 A/B）
python -I tools/_topcover_counter_shots.py tablet 4352
python -I tools/_topcover_counter_shots.py phone  4362

# 像素验收（130 项）
python -I tools/_topcover_counter_px.py all

# 门图证据（A/B 10 对 + 增量定位 + 现行基线比对）
python -I tools/_topcover_counter_gate.py

# 单测
node --experimental-strip-types --test tools/tests/*.mjs
```

## 10. 推送与远端核对

- 推送：`git push -u origin topcover/counter-move-right` → 新分支创建成功。
- 首次推送后 `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/topcover/counter-move-right`：
  远端 `object.sha` = `b8aaf0840a18a9396e4255ed6aa4f6960b39a8d6`，与当时本地 HEAD 一致（**MATCH**）。
- 本回执提交推送后再次 `gh api` 复核：远端 `object.sha` = `8e1b8f418a8e693d9f7cb1e5670edee742f6e679`，
  与当时本地 HEAD 一致（**MATCH**）。两次核对均一致。
- **未合 main**，等 Kit 复核。

## 附：本批提交

- `5b5219f` 阶段 1：x 76%→79% 与量测账本
- `0c66289` 阶段 2：双机五机型实拍 + 像素 130/0
- `7123d68` 阶段 3：门图 A/B 10 对 0.00% + 单测 179/170/9
- `b8aaf08` 阶段 4：自验 REPORT 与进度收口
- `8e1b8f4` 推送回执：远端 HEAD 与本地一致（b8aaf08）
- 本回执补记：两次 gh api 均 MATCH（最终 HEAD 见 git log 顶端）
