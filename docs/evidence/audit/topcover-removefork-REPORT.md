# REPORT：顶盖去 V 叉批（删 V 型叉，保留色带段并把红线抬到面板顶沿银边）

- 日期：2026-11-30
- 分支：`topcover/remove-fork`；基底 main `43f33ae`（顶盖优化批阶段 4 收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-remove-fork`
- 设计依据：`topcover-design-draft.md` §3.1a／§3.2／§3.4；`topcover-opt-REPORT.md` §3.1／§3.2／§5
- 任务约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；
  **门图基线本批不重拍**；**不合 main**，推远端分支等复核。
- 用户口径演进（2026-11-30）：
  1) 初版：删 V 叉 + 新加固定红线（346.7sx×4vp、上缘 0.48H 对齐铭牌）——**已作废**；
  2) 纠正：撤红线、色带回凹槽、固定不动——已实现；
  3) **终版（用户确认预览）**：撤掉新加红线，保留凹槽内原色带段（346.7sx、上黑 4 + 下红 4、居中、
     拱形裁剪），**整段上抬使可见红段中心对齐面板顶沿银边中心**（±2vp，力争 1px）；V 叉不恢复。
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做。
  红线对齐最终观感以用户目视截图为准，像素验收只作辅助。

---

## 1. 目标与完成定义

1. **删 V 型叉**：删叉组件/挂载、两张叉 PNG、Index 叉钳制、forkLift 记录；
2. **保留色带段并固定**：宽 346.7·sx、高 8vp（上黑 4 + 下红 4）、居中、按凹槽拱形裁剪，
   不绑任何动画与手势；
3. **红线对齐**：整段上抬，使**可见红段中心 = 面板顶沿银边中心**（容差 ±2vp，力争 1px）；
4. **凹槽留白**：删叉后槽内无叉残影/断线/空白错位；色带不得从槽位上方漏出。

完成定义达成：双机实拍 4326–4333（空纸/门图 A/B/10 行）；
像素验收 **23 PASS / 0 FAIL（每机）**；红线对齐 **平板 Δ+0.42px／手机 Δ−0.53px**；
门图 A/B 四区 **0.00%**；单测 **179/170/9（0 新增失败）**；构建成功、双机安装运行；
HAP **139,338,795 B**。

---

## 2. 交付范围

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets` | 改 | 删 V 叉与叉相关常量/prop；保留并固定色带段；**整段上抬**：`ribbonTopOff() = 2·0.00302·W − 8`，外层矩形裁到面板顶沿 + 内层 `EllipseShape` 拱形裁；`forkXVp`/forkLift 删除 |
| `entry/src/main/ets/pages/Index.ets` | 改 | 删 `forkLiftVpForRibbon` import、`TOPCOVER_FORK_TAN25`、`topCoverForkXVp()`、`stageBasket` 的 `forkXVp`；拨片 hilog 去 lift |
| `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1.png` | 删 | 48,920 B |
| `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1-wide.png` | 删 | 49,259 B |
| `tools/make-topcover-assets.py` | 改 | 删叉生成入口/任务/采样；头注释改「固定色带段、代码拱形裁剪」；资产 20→18 |
| `tools/_topcover_removefork_shots.py` | 新 | 双机取证（fresh→空纸→门图 A/B→10 行） |
| `tools/_topcover_removefork_px.py` | 新 | 双机像素验收（每机 23 项，含红线对齐单项） |
| `docs/shots/4326–4333_*` | 新 ×8 | 平板空纸/门图 A/B/10 行；手机同 |
| `docs/evidence/audit/topcover-removefork-*` | 新 | 状态、日志、像素、门图、单测 |
| `topcover-progress.md` | 改 | 四阶段账本 + 纠正 + 终版 |

**未改动**：`KeyGrid/KeyboardPanel`、`FunctionCaps26` 键位逻辑、`AudioService`、`PullChain26`/`LampField`、
`Stage26`、`AGENTS.md`、`ngf_framework/`、main。`git diff --name-status main...HEAD` 的代码仅
`TopCover26.ets`、`Index.ets`（另加 `tools/make-topcover-assets.py` 与 2 张叉 PNG 删除）。

---

## 3. 删叉 / 红线前后对比

### 3.1 V 叉：组件 / 资产 / 钳制 / forkLift（全部删除，未恢复）

| 项 | 前（main 43f33ae） | 后（本批） |
|---|---|---|
| 叉组件 | `RibbonVibrator26` 内的 V 叉 PNG（整槽画布，`translateX` 跟击打点） | **删除**（叉不恢复） |
| 资产 | `topcover-fork-v1.png` 48,920 B；`topcover-fork-v1-wide.png` 49,259 B | **删除**；顶盖资产 20 → **18 张**（1,259,186 → **1,161,007 B**） |
| 叉 x 钳制 | `topCoverForkXVp()`：`0.225W+half … 0.775W−half`；`TOPCOVER_FORK_TAN25` | **删除** |
| forkLift | `TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`、`forkLiftVpForRibbon()` | **删除**（无叉联动） |

### 3.2 红线对齐（终版核心；双机实测）

| 项 | 前（main，4298/4300） | 终版（4326/4330） |
|---|---|---|
| 色带形态 | 8vp：上黑 4 + 下红 4，拱形裁剪，顶偏 2vp | 同宽同高同渐变；**整段上抬**（topOff 由 +2 → 约 −4.3／−5.0vp） |
| 可见红段行（px） | 平板 968–976 / 手机 1173–1185 | 平板 **954–962** / 手机 **1152–1158** |
| 红段中心（px） | 平板 972.0 / 手机 1179.0 | 平板 **958.0** / 手机 **1155.0** |
| 面板顶沿银边中心（px） | 平板 957.6 / 手机 1155.5 | 同左（未动） |
| 对齐差 | 平板 **−14.4px（−6.07vp）** / 手机 **−23.5px（−6.96vp）** | 平板 **+0.42px（+0.175vp）** / 手机 **−0.53px（−0.156vp）** ✓ ≤1px |
| 拱形裁剪 | 1 段，端点 362/1237、278/944 | 1 段，端点 **360/1239**、**275/947** vs 弦 360.2/1239.8、275.4/948.6（±5px） |
| 黑上段 | 可见（8vp 带的上 4vp） | 被面板顶沿裁掉（按终版口径，红线即面板顶沿） |
| 漏出 | — | 面板顶沿以上红像素 **0**（外层矩形 + 内层拱形双层裁剪） |
| 动画/手势 | 无 | **无**：固定、无 prop、无 animateTo、`HitTestMode.None` |
| 跨态 | — | 空纸 vs 10 行纸顶盖区（不含计数器）max 通道差 **0** |

- 对齐实现：`ribbonTopOff() = 2 × 0.00302 × widthVp − 8vp`。
  红段底 = topOff+8；红段顶被容器顶（面板顶沿）裁掉 ⇒ 可见中心 = (topOff+8)/2。
  0.00263 为几何银边中心比例；按可见红段末行抗锯齿再下移约 0.5px 校准为 **0.00302**。
- 结论：红线中心与面板顶沿银边中心双机均 ≤1px，达到终版口径。

### 3.3 凹槽区：删叉后留白

| 项 | 前 | 后 |
|---|---|---|
| 槽内内容 | 色带段 + V 叉 PNG | 色带段（上抬到顶沿）+ **无叉** |
| 叉残影 | V 叉钢件（~180–235） | 红线以下槽内（0.15–0.35H）最大亮度 **24.0**（平板/手机）→ **无残影** |
| 断线/错位 | — | 红段仍为 1 段、端点与拱形弦一致；铭牌上边线高度带红像素 **0**（旧错位红线已撤） |

### 3.4 其余子模块（未改动，逐项复核）

| 项 | 平板（空纸/10 行） | 手机（空纸/10 行） |
|---|---|---|
| 计数器 4 位 | 369/298/304/302、369/298/228/302（10 行 0010） | 438/341/346/351、438/341/258/351 |
| 拨片滑块中心 y | 1004.0 vs 期望 1008.1（Δ1.73vp） | 1212.5 vs 1216.8（Δ1.27vp） |
| 拨片蓝/红指示点 | 红 148 / 蓝 171 px | 红 77 / 蓝 123 px |
| 滚花轮槽宽 / 暗钢均值 | 96 vs 96.0px；59.9 | 73 vs 73.4px；61.7 |

---

## 4. 验收数据汇总

| 项 | 结果 |
|---|---|
| **红线对齐单项** | 平板红心 958.0 vs 银边 957.58（**+0.42px／+0.175vp**）；手机 1155.0 vs 1155.53（**−0.53px／−0.156vp**）→ 双机 ≤1px |
| 双机像素验收（`_topcover_removefork_px.py`） | **每机 23 PASS / 0 FAIL**（11 项 × 空纸/10 行 + 1 项跨态） |
| 双机实拍 | 4326–4333（8 张，编号自 4326 起） |
| 门图 A/B | 平板/手机四区 **0.00% / 0 超阈像素** |
| 门图 vs 现行基线 | 平板 keyboard 0.00% PASS；frame 三区 7.52/23.71/5.94% FAIL；手机 keyboard 0.15%（滚花轮底 1807px）、frame 三区 11.81/36.44/11.96% FAIL |
| 门图差异定位 | 平板 176,376 = 状态栏 2,631 + 顶盖带 165,697 + 轮带 8,048；手机 157,919 = 4,793 + 143,783 + 9,343；**未解释 0** |
| 全套单测 | **179 tests / 170 pass / 9 fail**，失败项与优化批基线逐字一致 → **0 新增失败** |
| 构建 | hvigor `assembleHap` **BUILD SUCCESSFUL**，0 ERROR |
| HAP 体积 | **139,338,795 B**（优化批 139,454,396 → −115,601 B） |
| 顶盖资产 | **18 张 / 1,161,007 B**（删叉 98,179 B：1,259,186 − 98,179 = 1,161,007） |
| 双机运行 | 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 安装成功、`bm clean` 冷启 |

---

## 5. 与任务书的差异 / as-built 解释（如实）

1. **色带整段上抬实现红线对齐**：保持宽 346.7·sx、8vp（上黑 4 + 下红 4）、居中、拱形裁剪不变；
   只把 topOff 由 +2vp 改为 `2×0.00302×W − 8vp`（平板约 −3.93vp、手机约 −5.81vp）。
   黑上段因此被面板顶沿裁掉，可见红段即面板顶沿红线（终版预览已确认此形态）。
2. **双层裁剪**：外层矩形 `clip(true)` 到容器（面板顶沿）+ 内层 `EllipseShape` 拱形；
   防止色带从槽位上方漏出（首版单层 clipShape 会漏，已修）。
3. **对齐常数 0.00302**：几何银边中心 ≈0.00263·W；按可见红段末行抗锯齿再下移约 0.5px 校准，
   双机实测 ≤1px。若换机/换分辨率，仍按 `widthVp` 等比派生。
4. **V 叉未恢复**：叉 PNG、叉钳制、forkLift 记录全部保持删除。
5. **资产脚本同步删叉**：避免重跑资产脚本复生已删 PNG。

---

## 6. 如实缺口

1. **门图基线未重拍**（任务约束）：3578/3579 仍是功能行改排批旧态；frame 三区失败为顶盖合法重构，
   差异全部定位、未解释 0；8 张基线留后续阶段 4。
2. **红线最终观感未由用户目视确认**：终版预览已由用户确认，但本批实拍仍请用户复核；
   黑上段被裁、红段覆盖面板顶沿银边（槽内跨度）是该口径的自然结果。
3. **机型覆盖**：实拍为 1920s（fresh 默认机）；其余 4 机型颜色跟同一 `machineSlug()` 选面板，
   本批未逐机上台（红线为固定红渐变，与机型无关）。
4. **10 行纸内容**为 10 行小写 `h`，计数器实测 0010；非真实文章。
5. **JPEG 有损**：`snapshot_display` 取帧、保存 PNG；像素判据用行/列投影、亮度加权中心与椭圆公式。
6. **取证驱动首版 bug**：漏调 `D.dev(DEV)` 导致 phone 轮次首拍成平板；已修正，现行证据均为对应设备。
7. **推送**：已推送 `topcover/remove-fork`（fast-forward `494988f..dfb39b9`，不合 main）；
   `gh api` 核对远端 HEAD = `dfb39b9`，与本地一致。后续回执提交只更新提交号记录。

---

## 7. 复现与证据入口

```bash
# 构建（DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk）
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap

# 双机取证（fresh 清数据；每步自动点掉成就弹窗）
python -I tools/_topcover_removefork_shots.py tablet 4326
python -I tools/_topcover_removefork_shots.py phone  4330

# 像素验收（读 4326/4329/4330/4333）
python -I tools/_topcover_removefork_px.py all

# 门图
python tools/gate-compare.py docs/shots/4327_..._tablet.png docs/shots/4328_..._tablet.png
python tools/gate-compare.py docs/shots/3578_1920s_gate_tablet.png docs/shots/4326_..._tablet.png

# 单测
node --experimental-strip-types --test tools/tests/*.mjs
```

- 截图：`docs/shots/4326–4333_topcover_removefork_*.png`（终版证据）；
  `4318–4325` 为纠正中间态历史截图，已作废，仅留档。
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
| `d4aee7c` | 阶段 1：读码定方案 |
| `38a8c32` | 阶段 2：删叉实施 + 固定红线（**已作废**）+ 双机实拍（作废） |
| `99fbe45` | 阶段 3：门图中间态凭截图放行 + 单测 179/170/9 |
| `494988f` | 阶段 4：自检 + REPORT 草稿（**已推送**，远端旧 HEAD） |
| `488eed2` | 纠正：撤红线、恢复原色带段 |
| `99fa06b` | 纠正回执 |
| `dfb39b9` | 终版：红线抬到面板顶沿银边 + 双机实拍 4326–4333 + 像素 23/0 + 门图/单测重跑 + REPORT 终稿（已推送 `topcover/remove-fork`） |
| 本提交 | 推送回执：把终版提交号写入 REPORT/进度（不合 main） |
