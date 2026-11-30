# REPORT：顶盖滚花轮素材重生成与动画加强批（topcover/knurl-regen）

- 日期：2026-12-01
- 分支：`topcover/knurl-regen`（不合并 main，等 Kit 复核）
- 基底：`origin/main` = `5d9851eb9dd321e5df82250ebbdd5679da1115e1`（顶盖计数器右移已合入）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\knurl-regen`
- 任务（用户 2026-11-30 原话）：滚轮素材重新生成；动画非常不明显；现素材肋纹太平均、对比弱；
  现滚花轮每格位移太小，肉眼难辨。
- 范围：只改 `render_wheel`（素材）与 `ribPeriod`（代码周期）相关处。
  **未动**拨片、计数器、铭牌、凹槽、红线、尺寸、字体、换色、其他资产。
- 验真口径：执行端不自评，本报告供 Kit 按核查链 ①–⑤ 验真；验收以截图为准，hilog/dump 只作辅助。

---

## 1. 完成定义与结果一览

| 项 | 结果 |
|---|---|
| 素材重生成 | 5 机型 × 2 画布 = **10 张轮 PNG** 重新烘焙，文件名/machineSlug 口径不变 |
| 肋纹周期 | 除数 **8.0 → 20.0**（代码 `WHEEL_RIB_PERIOD_DIV=20` 与脚本 `RIB_PERIOD_DIV=20.0` 同源） |
| 每格位移 | 手机 **1.175 → 2.992vp（×2.55）**；平板 **1.675 → 4.082vp（×2.44）** |
| 肋纹对比 | 素材峰谷 **46 → 88（×1.91）**；屏幕实测 ptp **53 → 91**、std **约 15 → 约 30.5** |
| 构建 | `assembleHap` **BUILD SUCCESSFUL**（43 tasks / 24s432ms），signed HAP **140,256,938 B** |
| 双机安装/冷启 | 平板 MLR-AL10、手机 ADA-AL00U 均成功 |
| 实拍 | 双机五机型 A/B 共 20 张（**4390–4409**）＋交互 8 张（**4410–4417**） |
| 像素验收 | **30 / 30 PASS**（对比增强、每格位移、轮外逐像素未动，各 5 机型 × 2 设备） |
| 交互 | 上拖一格 **+5**、下拖一格 **−5**、上拖两格 **+10**；松手后轮区回到静止像素 |
| 门图 A/B 静止 | **10 对四区全 0.00% / max 0** |
| 增量差异 | 平板其余三区 **0.00%**；差异全部落在滚花轮 bbox 内（见 §6.2） |
| 单测 | **179 / 170 / 9**，与基线一致、零新增 |
| 基线 | **不自行替换**（§6.3），候选图已备好 |

---

## 2. 量测账本（改前 → 改后）

### 2.1 代码/脚本参数

`TopCover26.ets` 的 `KnurlWheel26.ribPeriod()` 与 `tools/make-topcover-assets.py` 的 `render_wheel()`
必须用同一个周期除数，否则两份堆叠画布的无缝平铺会错位漏缝。

| 参数 | 旧 | 新 |
|---|---|---|
| 周期除数 | `round(h/8.0)`，下限 6 | `round(h/20.0)`，下限 4 |
| 手机 H=452（h=444） | k=56，period 7.929px | k=22，period 20.182px |
| 平板 H=318（h=310） | k=39，period 7.949px | k=16，period 19.375px |
| 每格位移（vp，×67/H） | 手机 1.175 / 平板 1.675 | 手机 2.992 / 平板 4.082 |
| 肋纹亮度剖面 | 分段 +26 / −20 / +6（峰谷 46） | `−18 + 44·cos(2π·phase)`（峰 +26 / 谷 −62，峰谷 88） |

新剖面是平滑余弦沟槽：脊 +26、谷 −62，视觉上比旧的平均三段台阶更深、更分明；
周期整除轮体高（k 为整数），两份堆叠仍逐像素无缝。

### 2.2 PNG 素材实测（轮体中心竖线，去上下 24px 端部阴影）

完整账本见 `topcover-knurl-assets-measure.txt`。原生 2x 像素：

| 机型 | 画布 | period 旧/新 (px) | ptp 旧/新 | std 旧/新 |
|---|---|---|---|---|
| 1920s | phone | 7.922 / 20.200 | 46.0 / 88.0 | 17.1 / 31.1 |
| 1920s | wide | 7.941 / 19.286 | 46.0 / 87.0 | 17.1 / 31.0 |
| 1930s | phone/wide | 同 1920s | 46.0 / 88.0、87.0 | 17.1 / 31.1、31.0 |
| 1950s | phone/wide | 同 1920s | 42.7 / 84.7、83.7 | 16.0 / 30.4、30.3 |
| 1960s | phone/wide | 同 1920s | 46.0 / 88.0、87.0 | 17.1 / 31.1、31.0 |
| 2020s | phone/wide | 同 1920s | 46.0 / 88.0、87.0 | 17.1 / 31.1、31.0 |

- 1950s 因机身偏亮，脊部 +26 有少量 255 截断，实测峰谷 83.7–84.7（其余机型 87–88），仍远高于旧值。
- 重生成确定性：同一脚本连跑两次，10 张 PNG MD5 逐张相同。
- 旧/新素材目视对比：`topcover-knurl-wheel-1920s-oldnew.png`（左旧右新）。

---

## 3. 实现路径

1. `tools/make-topcover-assets.py`
   - 新增 `RIB_PERIOD_DIV = 20.0`、`RIB_BIAS = -18.0`、`RIB_AMP = 44.0`；
   - `render_wheel()` 的肋纹周期改用 `RIB_PERIOD_DIV`，肋纹改为余弦剖面；
   - 只跑 `wheel-*` 10 个 job（`--jobs ... --install`），其他资产 PNG 未重写、未变。
2. `entry/src/main/ets/components/type26/TopCover26.ets`
   - 新增 `WHEEL_RIB_PERIOD_DIV = 20`；
   - `ribPeriod()` 的除数 `8.0 → WHEEL_RIB_PERIOD_DIV`，下限 6→4；注释写明新旧每格位移。
3. 其余代码、尺寸、颜色、手势、吸附时长（120ms）均未动。

---

## 4. 构建与安装

- 工作树首次构建：`ohpm install --all`；`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`。
- `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  → **BUILD SUCCESSFUL in 24 s 432 ms**（43 tasks，0 ERROR；警告均为既有 2in1/deprecated/重复 id）。
- 产物 `entry-default-signed.hap` **140,256,938 B**（上一批 140,036,726 B，+220,212 B，来自 10 张轮 PNG 变大）。
- 构建生成的 `ngf_framework/BuildProfile.ets` 行尾变化已还原，未带入提交。
- 开工前两台执行 `power-shell timeout/wakeup/setmode 602`；亮度平板 153.8 / 手机 162.0（>20 亮屏）。
- 双机 `install -r` 均 `install bundle successfully`，冷启后停在打字机页。

---

## 5. 双机实拍与像素验收

### 5.1 实拍（空纸、灯开、引导关闭，逐机切主题）

| 设备 | 1920s | 1930s | 1950s | 1960s | 2020s |
|---|---|---|---|---|---|
| 平板 | 4390(A)/4391(B) | 4392/4393 | 4394/4395 | 4396/4397 | 4398/4399 |
| 手机 | 4400/4401 | 4402/4403 | 4404/4405 | 4406/4407 | 4408/4409 |

- 空纸 parts：平板 `paperTop=295.6 paperBox=109.6`、手机 `paperTop=124.9 paperBox=87.0`，五机型一致。
- 滚花轮槽 bbox：平板 `(324,1282)-(420,1441)`＝96×159px（159px＝67vp，比例 2.373px/vp）；
  手机 `(248,1538)-(321,1764)`＝73×226px（3.373px/vp）。
- 状态/日志：`topcover-knurl-<dev>-state.json`、`topcover-knurl-<dev>-logs.txt`。

### 5.2 像素验收三项（30 PASS / 0 FAIL）

`python -I tools/_topcover_knurl_px.py all` → `topcover-knurl-pixels-<dev>.txt`。

**① 轮位与肋纹可见、对比大于旧版**

- 轮 bbox 五机型逐机一致（布局槽位未变）。
- 屏幕实测轮心亮度 ptp / std（括号内为旧图同口径值）：
  - 平板：ptp 87.3–93.0（旧 48.3–53.0）、std 29.7–30.7（旧 13.9–15.0）；
  - 手机：ptp 86.3–92.0（旧 50.0–54.0）、std 29.6–30.8（旧 13.3–14.7）。
- 全部严格大于旧值：对比约 ×1.7（ptp）／×2.1（std）。

**② 每格位移大于旧版**

- 屏幕实测肋纹周期（FFT 主频，换算 vp）：
  - 平板 9.64px / **4.063vp**（旧 3.97px / 1.673vp，**×2.43**）；
  - 手机 10.10px / **2.994vp**（旧 3.96px / 1.174vp，**×2.55**）。
- 与代码口径一致（理论 4.082 / 2.992vp，差 ≤0.02vp 为截屏重采样误差）。

**③ 轮以外逐像素未动**

- 新 A 图 vs 上一批同机型 A 图（平板 4352/4354/4356/4358/4360，手机 4362/4364/4366/4368/4370）：
  去除轮 bbox 与状态栏后，max 通道差 >30 的像素 **0 个（0.0000%）**，区域最大差 ≤13（JPEG 量化噪声）。
- 结论：本批只改滚花轮，其他所有像素逐像素未动。

---

## 6. 门图

### 6.1 A/B 静止门（10 对，四区全 0.00%）

`topcover-knurl-gate.txt`：双机五机型 A vs B，keyboard / frame_left / frame_mid / frame_right
全部 **0.00% / max 0**，10 对全 PASS；满足 §5 静止前置（空纸、灯开、连拍两张相同）。

### 6.2 增量差异定位（vs 上一批实拍）

- 平板五机型：`keyboard` / `frame_mid` / `frame_right` **全部 0.00%**；
  `frame_left` 1.63–1.71%，超阈像素 bbox `x336–407, y1287–1436`，**完全落在轮 bbox
  (324,1282)-(420,1441) 内**。
- 手机五机型：`frame_mid` / `frame_right` **全部 0.00%**；`frame_left` 1.98–2.04%，
  bbox `x257–311, y1543–1720`，落在轮 bbox 内；`keyboard` 0.07%，
  bbox `x257–310, y1725–1759`，同样落在轮 bbox 内。
- 说明：手机的滚花轮槽底缘（y1764）越过门图 frame/keyboard 分界（y=0.62H=1721），
  所以轮的下半截计入 keyboard 区。**无论 tablet/phone，全部差异都严格限制在轮 bbox 内，
  轮外三区（或其未被轮覆盖的部分）逐像素 0.00%**。

### 6.3 vs 现行门图基线：不自行替换基线（重要）

双机四机基线（3578/3579、1084–1086、1017–1019）比对为 **FAIL**，与上一批计数器报告一致，
属**既有基线债**（现行基线早于顶盖按机型换色/功能行改排批，非本批引入）：

| 设备/机型 | keyboard | frame_left | frame_mid | frame_right |
|---|---|---|---|---|
| 平板 1920s | 0.00% | 8.12% | 28.31% | 6.17% |
| 平板 1930s | 0.00% | 7.35% | 26.46% | 8.08% |
| 平板 1950s | 0.00% | 13.35% | 28.55% | 10.88% |
| 平板 1960s | 0.00% | 9.38% | 25.54% | 10.79% |
| 手机 1920s | 0.18% | 12.46% | 41.51% | 12.38% |
| 手机 1930s | 0.10% | 15.47% | 44.25% | 18.73% |
| 手机 1950s | 0.14% | 21.80% | 50.49% | 21.91% |
| 手机 1960s | 0.10% | 18.69% | 45.80% | 22.56% |

本批数值与上一批计数器报告同量级；滚花轮只贡献 frame_left 内轮区的少量像素。
**按 AGENTS §5，执行端不得自行替换基线**：本批不重拍、不改名、不替换任何基线文件。
本批 A 图已按基线前置拍好，**经 Kit 确认后可直接作为新基线候选**（4390/4400、4392/4402、
4394/4404、4396/4406 以及 1930s/1950s/1960s 对应图）。

### 6.4 2020s 参考基线

2376/2377 为 IM Fell English 字体状态（只作同状态参考、不作 0.00% 门），本批不重拍；
2020s 轮区变化由 4398/4408 覆盖。

---

## 7. 交互（双机）

`python -I tools/_topcover_knurl_interact.py <dev> <num>` → `topcover-knurl-<dev>-interact.txt`。
手势用 `uitest uiInput drag` 逐点注入；行程按实测标定（见下），保证恰好跨 1 格。

| 设备 | 上拖一格 | 下拖一格 | 上拖两格 |
|---|---|---|---|
| 平板 | 12px → `d=1 vol+5` PASS | 16px → `d=-1 vol-5` PASS | 20px → `d=1,+1 vol+10` PASS |
| 手机 | 14px → `d=1 vol+5` PASS | 21px → `d=-1 vol-5` PASS | 24px → `d=1,+1 vol+10` PASS |

- 每次跨肋都写一条 `knurl step d=±1 vol=NN` hilog，音量严格 ±5；`onKnurlStep` 内
  `setVolume` + `playChainClick()` + `vibrate()` 为同一条调用链。
- 松手 120ms 吸附（`WHEEL_SNAP_MS=120`，EaseOut）：交互后截图与静止图逐像素比对，
  差异只落在状态栏时钟/图标（平板 bbox y56–70；手机 4415/4416 完全 0，4417 仅状态栏
  bbox x1006–1023 y103–113），**轮区 0 差异、无残影**。
- 截屏连拍（`snapshot_display` 单帧约 400–500ms）无法抓 120ms 吸附中间帧，
  中间态不做像素断言；吸附完成态与调用参数由 hilog/代码佐证（AGENTS 动画取证边界）。

---

## 8. 单测

`node --experimental-strip-types --test tools/tests/*.mjs` → `topcover-knurl-tests.txt`：

- **179 tests / 170 pass / 9 fail**，与基线 179/170/9 完全一致、**零新增**；
- 9 个失败项与既有基线逐条同名：arch-single-drive-p20、字号范围 12–26、生效字号、
  CustomizePage、frame-clock-p17、gpu-crash-fix、guide-keys anchorId、knob-static、
  stats-static 每日目标。

---

## 9. 已知限制与注意事项

1. **基线未替换**（§6.3）：等待 Kit 对「换色＋功能行改排＋计数器右移＋滚花轮重生成」
   一次性批准基线重拍；本批 A 图可作候选。
2. **手机轮槽跨门图分区**：轮底缘越过 frame/keyboard 分界，keyboard 区出现 0.07%
   合法差异（全部在轮 bbox 内）。不是回归，是布局事实。
3. **1950s 脊部轻微截断**：亮机身脊部 +26 有少量 255 截断，峰谷 83.7–84.7（设计值 88），
   视觉与其余机型一致；若后续要求严格等对比可再按机型归一化幅值（本批不做，避免改换色）。
4. **咔哒声/震动未由脚本判定**：脚本只证 `onKnurlStep` 调用链与音量落值；听觉/手感属
   AGENTS「需要用户实际参与」清单，须用户实机确认。
5. **吸附中间帧不可截**：见 §7 末条，受 `snapshot_display` 400–500ms 单帧限制。
6. 截图噪声：抓屏为 `snapshot_display` JPEG→PNG，像素比对受 JPEG 量化影响（§5.2③ 的区域最大差 ≤13）。
7. 本工作树为 Windows git worktree；构建产物、`tools/assets` 暂存目录与抓屏缓存均未提交。

---

## 10. 复现命令

```bash
# 素材重生成（只跑轮 10 个 job，写入 rawfile）
python tools/make-topcover-assets.py --jobs wheel-1920s-phone wheel-1920s-wide \
  wheel-1930s-phone wheel-1930s-wide wheel-1950s-phone wheel-1950s-wide \
  wheel-1960s-phone wheel-1960s-wide wheel-2020s-phone wheel-2020s-wide --install

# 构建（工作树首次需 ohpm install --all）
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap

# 双机实拍（bm clean 冷启 → 空纸 → 五机型 A/B）
python -I tools/_topcover_knurl_shots.py tablet 4390
python -I tools/_topcover_knurl_shots.py phone  4400

# 像素验收（30 项）
python -I tools/_topcover_knurl_px.py all

# 交互取证（音量 ±5、吸附）
python -I tools/_topcover_knurl_interact.py tablet 4410
python -I tools/_topcover_knurl_interact.py phone  4414

# 门图证据（A/B + 增量定位 + 现行基线比对）
python -I tools/_topcover_knurl_gate.py

# 单测
node --experimental-strip-types --test tools/tests/*.mjs
```

## 11. 远端

- 推送：`git push -u origin topcover/knurl-regen` → 新分支创建成功。
- 首次推送后 `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/topcover/knurl-regen`：
  远端 `object.sha` = `19c13e7611ee41dc8ee706ff23b875f4517ad372`，与当时本地 HEAD 一致（**MATCH**）。
- **未合 main**，等 Kit 复核。

## 附：本批提交

- `de0da84` 阶段 1：素材重生成（周期 8→20、峰谷 46→88）+ 量测账本
- `fc800b4` 阶段 2：双机五机型实拍 4390–4409 + 像素 30/30 + 交互双机
- `19c13e7` 阶段 3：门图 A/B 10 对 0.00% + 单测 179/170/9 + REPORT
- 本回执补记：gh api 核对 MATCH（最终 HEAD 见 git log 顶端）
