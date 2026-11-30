# REPORT：顶盖去 V 叉批（删 V 型叉，保留凹槽内原色带段并固定）

- 日期：2026-11-30
- 分支：`topcover/remove-fork`；基底 main `43f33ae`（顶盖优化批阶段 4 收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-remove-fork`
- 设计依据：`topcover-design-draft.md` §3.1a／§3.2／§3.4；`topcover-opt-REPORT.md` §3.1／§3.2／§5
- 任务约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；
  **门图基线本批不重拍**（留阶段 4 一次性重拍）；上一批阶段 2（V 叉联动）已因用户令取消，
  本批不做任何叉联动。
- **用户纠正（2026-11-30，TERM 转达）**：阶段 2 初版新增的「固定红细线（346.7sx×4vp、上缘 0.48H
  对齐铭牌）」作废；改为恢复凹槽内**原色带段**（346.7sx、8vp＝上黑 4+下红 4、顶偏 2vp、居中、
  拱形裁剪），固定不动、不绑动画与手势；**V 叉不恢复**。本报告为纠正后的最终状态。
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做。
  色带段最终观感以用户目视截图为准，像素验收只作辅助。

---

## 1. 目标与完成定义

1. **删 V 型叉**：删叉组件/挂载、两张叉 PNG、Index 叉钳制、forkLift 记录；
2. **保留色带段并固定**：凹槽内原色带段（宽 346.7·sx、高 8vp、顶偏移 2vp、居中、拱形裁剪）
   保留，固定不动，不绑任何动画与手势；
3. **凹槽留白**：删叉后凹槽区不留叉残影、断线、空白错位（色带段以下为纯面板底）。

完成定义达成：代码与资产按删除点清理；双机实拍 4318–4325（空纸/10 行各拍，纠正后重拍）；
像素验收 **23 PASS / 0 FAIL（每机）**；门图 A/B 四区 **0.00%**；单测 **179/170/9（0 新增失败）**；
构建成功、双机安装运行；HAP **139,339,628 B**。

---

## 2. 交付范围

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets` | 改 | 删 `RibbonVibrator26` 内的 V 叉与挂载；删叉/叉钳制/forkLift 常量与 `forkXVp` prop；**恢复固定色带段**（`TopCover26.build()` 第 2 层：宽 `346.7·sx`、高 8vp、顶偏 2vp、居中、`EllipseShape` 拱形裁剪，无动画/手势） |
| `entry/src/main/ets/pages/Index.ets` | 改 | 删 `forkLiftVpForRibbon` import、`TOPCOVER_FORK_TAN25`、`topCoverForkXVp()`、`stageBasket` 的 `forkXVp`；拨片 hilog 去 lift 字段 |
| `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1.png` | 删 | 48,920 B |
| `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1-wide.png` | 删 | 49,259 B |
| `tools/make-topcover-assets.py` | 改 | 删 `render_fork()`、`fork-*` 任务、`STAGE3` 两项、`--check` 叉采样；头注释改为「固定色带段、代码按拱形裁剪」；资产 20→18 |
| `tools/_topcover_removefork_shots.py` | 新 | 双机取证（fresh→空纸→门图 A/B→10 行，自动点掉成就弹窗） |
| `tools/_topcover_removefork_px.py` | 新 | 双机像素验收（每机 23 项） |
| `docs/shots/4318–4325_*` | 新 ×8 | 平板空纸/门图 A/B/10 行；手机同（纠正后覆盖重拍） |
| `docs/evidence/audit/topcover-removefork-*` | 新 | 状态、日志、像素、门图、单测 |
| `topcover-progress.md` | 改 | 本批四阶段账本 + 纠正节 |

**未改动**：`KeyGrid/KeyboardPanel`、`FunctionCaps26` 键位逻辑、`AudioService`、`PullChain26`/`LampField`、
`Stage26`、`AGENTS.md`、`ngf_framework/`、main。`git diff --name-status main...HEAD` 的代码仅
`TopCover26.ets`、`Index.ets` 两个 `.ets`（另加 `tools/make-topcover-assets.py` 与 2 张叉 PNG 删除）。

---

## 3. 删叉前后对比

### 3.1 V 叉：组件 / 资产 / 钳制 / forkLift（全部删除，未恢复）

| 项 | 前（main 43f33ae） | 后（本批） |
|---|---|---|
| 叉组件 | `RibbonVibrator26` 内的 V 叉 PNG（整槽画布，`translateX` 跟击打点） | **删除**（组件壳随叉一并退役，色带段移入 `TopCover26.build()`） |
| 资产 | `topcover-fork-v1.png` 48,920 B；`topcover-fork-v1-wide.png` 49,259 B | **删除**；顶盖资产 20 → **18 张**（1,259,186 → **1,161,007 B**） |
| 叉 x 钳制 | `topCoverForkXVp()`：`0.225W+half … 0.775W−half`，`half=tan25°·0.336H+0.0095W`；`TOPCOVER_FORK_TAN25` | **删除** |
| forkLift | `TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`、`forkLiftVpForRibbon()`；Index 拨片 hilog 调用 | **删除**（本批无任何叉联动） |
| 动态输入 | `forkXVp` @Prop 跟击打点 | **删除** |

### 3.2 色带段：保留并固定（位置与 main 一致）

| 项 | 前（main，4298 平板 / 4300 手机） | 后（4318 平板 / 4322 手机） |
|---|---|---|
| 形态 | 8vp：上黑 4 + 下红 4，中缝压暗 | **不变**（同一渐变、同一高度） |
| 宽度 | 346.7·sx（手机 346.7vp／平板 644.0vp），水平居中 | **不变** |
| 纵向 | 顶 = 盖板顶沿 + 2vp（槽位 0.05H+2） | **不变** |
| 裁剪 | `EllipseShape` 按凹槽拱形裁剪 | **不变** |
| 红段行（px） | 平板 968–976（预期 967.6–977.1）／手机 1173–1185（1172.6–1186.1） | 平板 **968–976**（预期 967.5–977.0）／手机 **1173–1185**（1172.6–1186.1） |
| 拱形端点（红段顶行） | 平板 362/1237；手机 278/944（前批记录） | 平板 **365/1234**（弦 362.3/1237.7）；手机 **279/942**（弦 277.9/946.1） |
| 动画/手势 | 无（叉联动批已取消） | **无**：无 prop、无 `animateTo`、`HitTestMode.None` |
| 随状态变化 | — | 空纸 vs 10 行纸顶盖区（不含计数器）**max 通道差 0**（完全静止） |

- 结论：色带段保持 main 的位置与形态，本批只把 V 叉从它上面拿掉；用户纠正后的新状态已重拍重验。

### 3.3 凹槽区：删叉后留白

| 项 | 前 | 后 |
|---|---|---|
| 槽内内容 | 色带段（拱形裁剪）+ V 叉 PNG | 色带段（拱形裁剪，保留）+ **无叉** |
| 叉残影 | V 叉钢件（hub/arms，亮度 ~180–235） | 色带段以下槽内（0.15–0.35H 椭圆内缩 15%）最大亮度：平板 **25.7**／手机 **25.0**（钢件会 >150）→ **无残影** |
| 断线/错位 | 色带按拱形正常裁剪 | 色带仍为 **1 段**，端点与拱形弦一致（±5px）；槽内无其它代码绘制层 |
| 错位红线 | — | 铭牌上边线高度带（0.46–0.52H）红像素 **0**（初版错位红线已撤） |

### 3.4 其余子模块（未改动，逐项复核）

| 项 | 平板（空纸/10 行） | 手机（空纸/10 行） |
|---|---|---|
| 计数器 4 位 | 每格亮像素 369/298/304/302、369/298/228/302（10 行时 0010） | 438/341/346/351、438/341/258/351 |
| 拨片滑块中心 y | 1004.0 vs 期望 1008.1（Δ1.73vp） | 1212.5 vs 1216.8（Δ1.27vp） |
| 拨片蓝/红指示点 | 红 148 / 蓝 171 px | 红 77 / 蓝 123 px |
| 滚花轮槽宽 / 暗钢均值 | 96 vs 96.0px；59.9 | 73 vs 73.4px；61.7 |

---

## 4. 验收数据汇总

| 项 | 结果 |
|---|---|
| 双机像素验收（`_topcover_removefork_px.py`，纠正后口径） | **每机 23 PASS / 0 FAIL**（11 项 × 空纸/10 行 + 1 项跨态） |
| 双机实拍 | 4318–4325（8 张，编号自 4318 起；纠正后覆盖重拍） |
| 门图 A/B（同一构建静止两帧） | 平板/手机四区 **0.00% / 0 超阈像素** |
| 门图 vs 现行基线 | 平板 keyboard 0.00% PASS；frame 三区 7.52/23.71/5.94% FAIL；手机 keyboard 0.15%（滚花轮底 1807px）、frame 三区 12.12/36.79/12.27% FAIL |
| 门图差异定位 | 平板 175,326 = 状态栏 2,586 + 顶盖带 164,692 + 轮带 8,048；手机 160,264 = 4,735 + 146,186 + 9,343；**未解释 0** |
| 全套单测 | **179 tests / 170 pass / 9 fail**，失败项与优化批基线逐字一致 → **0 新增失败** |
| 构建 | hvigor `assembleHap` **BUILD SUCCESSFUL**，0 ERROR |
| HAP 体积 | **139,339,628 B**（优化批 139,454,396 → −114,768 B） |
| 顶盖资产 | **18 张 / 1,161,007 B**（删叉 98,179 B：1,259,186 − 98,179 = 1,161,007，逐字节对得上） |
| 双机运行 | 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 安装成功、`bm clean` 冷启进入打字机页 |

---

## 5. 与任务书的差异 / as-built 解释（如实）

1. **色带段按 main 原样保留**：宽 346.7·sx、8vp（上黑 4 + 下红 4）、顶偏 2vp、居中、拱形裁剪；
   本批只删叉，不改色带的位置/尺寸/层序（用户 2026-11-30 纠正令）。
2. **V 叉未恢复**：叉 PNG、叉钳制、forkLift 记录全部保持删除；叉联动不做。
3. **色带段固定**：无 prop、无动画、无手势；空纸与 10 行纸顶盖区 max 通道差 0 证明静止。
4. **`tools/make-topcover-assets.py` 同步删叉**：避免重跑资产脚本复生已删 PNG；属顶盖资产管线，
   不影响运行时。
5. **初版红线已撤**：阶段 2 一度实现「346.7sx×4vp、上缘 0.48H 对齐铭牌」的固定红线；按用户纠正
   整体撤除，铭牌上边线高度带红像素实测 0。

---

## 6. 如实缺口

1. **门图基线未重拍**（任务约束）：3578/3579 仍是功能行改排批旧态；本批 frame 三区失败为顶盖合法重构，
   已按任务书「中间态凭截图放行」，差异全部定位、未解释 0；8 张基线留阶段 4 一次性重拍。
2. **色带段最终观感未由用户目视确认**：像素证明位置与 main 一致、静止；仍须用户看 4318/4322 等截图定。
3. **机型覆盖**：实拍为 1920s（fresh 默认机）；其余 4 机型颜色跟同一 `machineSlug()` 选面板，
   本批未逐机上台（色带段颜色与机型无关，为固定渐变）。
4. **拍照时首次成就弹窗**：取证工具每步点掉「知道了」；4318–4325 均无遮罩。
5. **10 行纸内容**为 10 行小写 `h`（键帽大写 H、落字小写），计数器实测 0010；非真实文章。
6. **JPEG 有损**：`snapshot_display` 取帧、保存 PNG；像素判据用行/列投影、均值与椭圆公式，容差见工具。
7. **取证驱动首版 bug**：漏调 `D.dev(DEV)` 导致 phone 轮次首拍成平板；已修正并重拍，现行证据均为对应设备。
8. **推送状态（重要）**：用户「不要推送」的纠正消息到达**之前**，阶段 1–4 的提交已 push
   （远端 `topcover/remove-fork` HEAD = `494988f`，红线版）。收到纠正后**未再推送**；
   远端仍是红线版，本地纠正版（`488eed2`）等待复核。若需远端同步，须用户明确指示后再 push。

---

## 7. 复现与证据入口

```bash
# 构建（DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk）
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap

# 双机取证（fresh 清数据；每步自动点掉成就弹窗）
python -I tools/_topcover_removefork_shots.py tablet 4318
python -I tools/_topcover_removefork_shots.py phone  4322

# 像素验收（读 4318/4321/4322/4325）
python -I tools/_topcover_removefork_px.py all

# 门图
python tools/gate-compare.py docs/shots/4319_..._tablet.png docs/shots/4320_..._tablet.png
python tools/gate-compare.py docs/shots/3578_1920s_gate_tablet.png docs/shots/4318_..._tablet.png

# 单测
node --experimental-strip-types --test tools/tests/*.mjs
```

- 截图：`docs/shots/4318–4325_topcover_removefork_*.png`
- 像素：`docs/evidence/audit/topcover-removefork-pixels-{tablet,phone}.txt`
- 状态：`docs/evidence/audit/topcover-removefork-{tablet,phone}-state.json`
- 日志：`docs/evidence/audit/topcover-removefork-{tablet,phone}-logs.txt`
- 门图：`docs/evidence/audit/topcover-removefork-gate.txt` + `gate_removefork_*.json`
- 单测：`docs/evidence/audit/topcover-removefork-tests.txt`
- 进度：`topcover-progress.md`

---

## 8. 提交链

| 提交 | 内容 |
|---|---|
| `d4aee7c` | 阶段 1：读码定方案（四处删除点 + 红线计划） |
| `38a8c32` | 阶段 2：删叉实施 + 固定红线（**设计已作废**）+ 双机实拍 + 像素 25/0（作废） |
| `99fbe45` | 阶段 3：门图中间态凭截图放行 + 单测 179/170/9 |
| `494988f` | 阶段 4：自检 + REPORT 草稿（**已推送**，远端 HEAD） |
| `488eed2` | 纠正：撤红线、恢复原色带段 + 重拍重验（23/0）+ 门图/单测重跑 + 本 REPORT 修订（**未推送**） |
