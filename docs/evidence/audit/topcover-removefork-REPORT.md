# REPORT：顶盖去 V 叉批（删 V 型叉 + 红细线固定对齐铭牌上边线）

- 日期：2026-11-30
- 分支：`topcover/remove-fork`；基底 main `43f33ae`（顶盖优化批阶段 4 收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-remove-fork`
- 设计依据：`topcover-design-draft.md` §3.1a／§3.2／§3.4；`topcover-opt-REPORT.md` §3.1／§3.2／§5
- 任务约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；
  **门图基线本批不重拍**（留阶段 4 一次性重拍）；上一批阶段 2（V 叉联动）已因用户令取消，
  本批不做任何叉联动。
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做。
  红细线与铭牌上边线对齐最终以用户目视截图为准，像素验收只作辅助。

---

## 1. 目标与完成定义

1. **删 V 型叉**：删 `RibbonVibrator26` 组件及挂载、两张叉 PNG、Index 叉钳制、forkLift 记录；
2. **红细线固定**：保留红色细线，固定不动，不绑任何动画与手势；
3. **对齐**：红细线上沿 y 对齐中央铭牌银色上边线 y（双机量测，容差 ±2vp）；
4. **凹槽留白**：删叉后凹槽区不留残影、断线、空白错位。

完成定义达成：代码与资产按四处删除点清理；双机实拍 4318–4325（空纸/10 行各拍）；
像素验收 **25 PASS / 0 FAIL（每机）**；门图 A/B 四区 **0.00%**；单测 **179/170/9（0 新增失败）**；
构建成功、双机安装运行；HAP **139,333,986 B**。

---

## 2. 交付范围

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets` | 改 | 删 `RibbonVibrator26`（色带段+V 叉）与挂载；删叉/凹槽/forkLift 常量与 `forkXVp` prop；新增固定红细线（L142–165，上沿 `PLATE_Y_FRAC×heightVp`=0.48H）；头注释更新 |
| `entry/src/main/ets/pages/Index.ets` | 改 | 删 `forkLiftVpForRibbon` import、`TOPCOVER_FORK_TAN25`、`topCoverForkXVp()`、`stageBasket` 的 `forkXVp`；拨片 hilog 去 lift 字段 |
| `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1.png` | 删 | 48,920 B |
| `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1-wide.png` | 删 | 49,259 B |
| `tools/make-topcover-assets.py` | 改 | 删 `render_fork()`、`fork-*` 任务、`STAGE3` 两项、`--check` 叉采样、文件头叉说明；资产 20→18 |
| `tools/_topcover_removefork_shots.py` | 新 | 双机取证（fresh→空纸→门图 A/B→10 行，自动点掉成就弹窗） |
| `tools/_topcover_removefork_px.py` | 新 | 双机像素验收（每机 25 项） |
| `docs/shots/4318–4325_*` | 新 ×8 | 平板空纸/门图 A/B/10 行；手机同 |
| `docs/evidence/audit/topcover-removefork-*` | 新 | 状态、日志、像素、门图、单测 |
| `topcover-progress.md` | 改 | 本批四阶段账本 |

**未改动**：`KeyGrid/KeyboardPanel`、`FunctionCaps26` 键位逻辑、`AudioService`、`PullChain26`/`LampField`、
`Stage26`、`AGENTS.md`、`ngf_framework/`、main。`git diff --name-status main...HEAD` 的代码仅
`TopCover26.ets`、`Index.ets` 两个 `.ets`（另加 `tools/make-topcover-assets.py` 与 2 张叉 PNG 删除）。

---

## 3. 删叉前后对比

### 3.1 V 叉：组件 / 资产 / 钳制 / forkLift

| 项 | 前（main 43f33ae） | 后（本批） |
|---|---|---|
| 组件 | `RibbonVibrator26`（色带段 8vp + V 叉 PNG，`EllipseShape` 拱形裁剪） | **删除**；红细线移入 `TopCover26.build()` 第 2 层 |
| 资产 | `topcover-fork-v1.png` 48,920 B；`topcover-fork-v1-wide.png` 49,259 B | **删除**；顶盖资产 20 → **18 张**（1,259,186 → **1,161,007 B**） |
| 叉 x 钳制 | `topCoverForkXVp()`：`0.225W+half … 0.775W−half`，`half=tan25°·0.336H+0.0095W`；`TOPCOVER_FORK_TAN25` | **删除** |
| forkLift | `TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`、`forkLiftVpForRibbon()`；Index 拨片 hilog 调用 | **删除**（本批无任何叉联动） |
| 动态输入 | `forkXVp` @Prop 跟击打点 | **删除**；红细线无 prop、无动画、无手势 |

### 3.2 红细线：位置与对齐（双机实测）

| 项 | 前（4298 平板 / 4300 手机） | 后（4318 平板 / 4322 手机） |
|---|---|---|
| 形态 | 旧色带段 8vp：上黑 4 + 下红 4，被凹槽拱形裁剪 | 单红段 **4vp**（取旧下红段渐变 `#8f1f1c→#d23a33→#a33327`） |
| 宽度 | 346.7·sx（手机 346.7vp／平板 644.0vp） | 不变（346.7·sx），水平居中 |
| 红线上沿 y（px） | 平板 **968** / 手机 **1173**（槽位局部 13.3vp） | 平板 **1102** / 手机 **1327**（槽位局部 0.48H） |
| 铭牌银色上边线 y（px） | 平板 1103 / 手机 1328 | 平板 1103 / 手机 1328（未动） |
| 对齐差 | 平板 −135px（−56.8vp）/ 手机 −155px（−45.9vp） | **平板 −1px（−0.42vp）/ 手机 −1px（−0.30vp）** ✓ ±2vp |
| 层序 | 色带在铭牌之前 | 红细线仍在铭牌之前 ⇒ 铭牌银边压住线中段，两侧与铭牌上边线同高相接 |
| 分段（实拍） | 被拱形裁剪为一段 | **3 段**：面板左内缘–拨片、拨片–铭牌、铭牌–面板右内缘 |
| 随状态变化 | 跟随叉/色带联动（上一批已取消） | 空纸 vs 10 行纸顶盖区（不含计数器）**max 通道差 0**（完全静止） |

- 像素验收：平板红线上沿 1102 vs 铭牌 1103（Δ−1px）；手机 1327 vs 1328（Δ−1px）。
- 旧色带位置（槽位 0.055–0.12H）红像素 **0**（证明旧位置无残留、无重复线）。

### 3.3 凹槽区：删叉后留白

| 项 | 前 | 后 |
|---|---|---|
| 槽内内容 | 色带段（拱形裁剪）+ V 叉 PNG | **纯面板底留白**（黑色半椭圆碗 + chrome 拱弧 + 内阴影，全部由面板 PNG 烘焙） |
| 叉残影 | V 叉钢件（hub/arms，亮度 ~180–235） | 槽内（内缩 15% 上部）最大亮度：平板 **25.0**／手机 **26.0**（钢件会 >150）→ **无残影** |
| 断线/错位 | 红带被拱形裁剪成一段 | 红细线整体移出凹槽、直线落在铭牌上边线；槽内无任何代码绘制层 |
| 拱弧两缘（fy=0.10） | 前批以红带端点验（362/1237、278/944） | 拱弧实测：平板 365.5/1233.5 vs 椭圆 363.1/1236.9；手机 279.0/944.0 vs 277.8/946.2（±4px 内） |

### 3.4 其余子模块（未改动，逐项复核）

| 项 | 平板（空纸/10 行） | 手机（空纸/10 行） |
|---|---|---|
| 计数器 4 位 | 每格亮像素 369/298/304/302、369/298/228/302（10 行时 0010） | 438/341/346/351、438/341/258/351 |
| 拨片滑块中心 y | 1004.0 vs 期望 1008.1（Δ1.73vp） | 1212.5 vs 1216.8（Δ1.27vp） |
| 拨片蓝/红指示点 | 红 709 / 蓝 171 px | 红 562 / 蓝 123 px |
| 滚花轮槽宽 / 暗钢均值 | 96 vs 96.0px；59.9 | 73 vs 73.4px；61.7 |

---

## 4. 验收数据汇总

| 项 | 结果 |
|---|---|
| 双机像素验收（`_topcover_removefork_px.py`） | **每机 25 PASS / 0 FAIL**（12 项 × 空纸/10 行 + 1 项跨态） |
| 双机实拍 | 4318–4325（8 张，编号自 4318 起） |
| 门图 A/B（同一构建静止两帧） | 平板/手机四区 **0.00% / 0 超阈像素** |
| 门图 vs 现行基线 | 平板 keyboard 0.00% PASS；frame 三区 9.02/24.07/7.75% FAIL；手机 keyboard 0.15%（滚花轮底 1807px）、frame 三区 13.48/35.76/13.86% FAIL |
| 门图差异定位 | 平板 178,520 = 状态栏 2,710 + 顶盖带 167,762 + 轮带 8,048；手机 164,646 = 4,443 + 150,860 + 9,343；**未解释 0** |
| 全套单测 | **179 tests / 170 pass / 9 fail**，失败项与优化批基线逐字一致 → **0 新增失败** |
| 构建 | hvigor `assembleHap` **BUILD SUCCESSFUL**，0 ERROR |
| HAP 体积 | **139,333,986 B**（优化批 139,454,396 → −120,410 B） |
| 顶盖资产 | **18 张 / 1,161,007 B**（删叉 98,179 B：1,259,186 − 98,179 = 1,161,007，逐字节对得上） |
| 双机运行 | 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 安装成功、`bm clean` 冷启进入打字机页 |

---

## 5. 与任务书的差异 / as-built 解释（如实）

1. **红细线只保留红色段**：旧色带段是「上黑 4 + 下红 4」；本批按任务书「红细线」保留红色 4vp，
   黑色上段随 V 叉组件一起退役。若用户要保留黑上段，需另调。
2. **对齐口径取「红细线上沿 = 铭牌银色上边线」**：实测 Δ−1px（平板 0.42vp／手机 0.30vp）。
   线在铭牌宽度内被银板遮挡，两侧与铭牌上边线同高相接；拨片底部也压住左段 → 呈 3 段。
   这是层序（红细线在铭牌/拨片之前）的自然结果，不是裁剪断线；最终以用户目视截图为准。
3. **线宽沿用 346.7·sx**：与旧色带同宽；两端与面板 chrome 内缘相接（不覆盖 chrome），
   未额外内缩。若要求留边另调。
4. **凹槽保留**：面板 PNG 的黑色半椭圆碗 + chrome 拱弧 + 内阴影不重生成；删叉后槽内不补画任何东西，
   即「留白处理」。
5. **`tools/make-topcover-assets.py` 同步删叉**：避免重跑资产脚本复生已删 PNG；属顶盖资产管线，
   不影响运行时。

---

## 6. 如实缺口

1. **门图基线未重拍**（任务约束）：3578/3579 仍是功能行改排批旧态；本批 frame 三区失败为顶盖合法重构，
   已按任务书「中间态凭截图放行」，差异全部定位、未解释 0；8 张基线留阶段 4 一次性重拍。
2. **红细线最终观感未由用户目视确认**：像素只证明对齐与稳定性；3 段遮挡、单红段、两端贴 chrome
   是否合意，须用户看 4318/4322 等截图定。
3. **机型覆盖**：实拍为 1920s（fresh 默认机）；其余 4 机型颜色跟同一 `machineSlug()` 选面板，
   本批未逐机上台（红细线颜色与机型无关，为固定红渐变）。
4. **拍照时首次成就弹窗**：取证工具每步点掉「知道了」；4318–4325 均无遮罩。
5. **10 行纸内容**为 10 行小写 `h`（键帽大写 H、落字小写），计数器实测 0010；非真实文章。
6. **JPEG 有损**：`snapshot_display` 取帧、保存 PNG；像素判据用行/列投影、均值与椭圆公式，容差见工具。
7. **取证驱动首版 bug**：漏调 `D.dev(DEV)` 导致 phone 轮次首拍成平板；已修正、删错标 4322–4325 重拍，
   现行证据全部为对应设备。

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
| `d4aee7c` | 阶段 1：读码定方案（四处删除点 + 红细线对齐 0.48H 量测 + 凹槽留白） |
| `38a8c32` | 阶段 2：删叉实施 + 红细线固定 + 双机实拍 4318–4325 + 像素 25/0 |
| `99fbe45` | 阶段 3：门图中间态凭截图放行 + 单测 179/170/9（0 新增失败） |
| （本提交） | 阶段 4：自检 + 本 REPORT + 进度收口 + 推送回执 |
