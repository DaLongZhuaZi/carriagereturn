# 顶盖去 V 叉批 · 进度账本（删 V 叉 + 红细线固定对齐铭牌上边线）

- 任务：顶盖去 V 叉批——删 V 型叉、删叉资产、删叉钳制与 forkLift 记录；
  红细线固定不动（不绑动画/手势），其 y 对齐中央铭牌银色上边线 y（双机量测，容差 ±2vp）
- 基底：main `43f33ae`（顶盖优化批阶段 4 收口）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-remove-fork`（分支 `topcover/remove-fork`）
- 设计输入：`docs/evidence/audit/topcover-design-draft.md` §3.1a／§3.2／§3.4；
  `docs/evidence/audit/topcover-opt-REPORT.md` §3.1／§3.2／§5
- 约束：只改顶盖相关代码；不动键盘、音效、灯链、Stage26、AGENTS、main；
  **门图基线本批不重拍**（留后续阶段 4 一次性重拍）；
  上一批阶段 2（V 叉联动）已因用户令取消，**本批不做任何叉联动**。

## 环境核对（开工）

- `pwd` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-remove-fork`
- `git rev-parse --show-toplevel` = `D:/HarmonyAPP/carriagereturn/.worktrees/topcover-remove-fork`
  （D 盘项目文件夹内嵌套 worktree，符合工作目录铁律）
- 分支 `topcover/remove-fork`，HEAD = `43f33ae`（与任务书基底一致），工作树干净（仅分析用 `.tmp-tc/`，提交前删）
- 设备：平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 均在线（`hdc list targets` 双目标）
- hdc：`G:\DevEco Studio 26\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe`
- hvigor：`G:\DevEco Studio 26\DevEco Studio\tools\hvigor\bin\hvigorw.bat`；ohpm 同目录可用；
  本树无 `oh_modules`，构建前 `ohpm install --all`；`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`

---

## 阶段 1：读码定方案（已完成）

### 1.1 现状读码（行号为基底 43f33ae）

| # | 事实 | 出处 |
|---|---|---|
| 1 | V 叉组件 = `RibbonVibrator26`（同时画「色带段 + V 叉」）：色带段 8vp（上黑 4 + 下红 4，宽 `346.7·sx`），经 `EllipseShape` 按凹槽拱形裁剪；V 叉是整槽画布 PNG，`translateX = forkX − 0.5W` | `TopCover26.ets:202-277` |
| 2 | `RibbonVibrator26` 挂载点：`TopCover26.build()` 第 2 层，传 `forkXVp` | `TopCover26.ets:171-175` |
| 3 | 叉资产：`ui-parts/topcover-fork-v1.png`（2448×813，48,920 B）、`topcover-fork-v1-wide.png`（3200×692，49,259 B） | `entry/src/main/resources/rawfile/ui-parts/` |
| 4 | 叉钳制：`topCoverForkXVp()` = `(W−paperW)/2 + marginL + cursorXVp26() + carriageOffsetVp`，钳 `0.225W+half … 0.775W−half`，`half=tan25°·(0.80·0.42H)+0.0095W`；`TOPCOVER_FORK_TAN25` 常量；`forkXVp` @Prop | `Index.ets:130-131,1679-1699,5020`；`TopCover26.ets:139,151-153,174` |
| 5 | forkLift 记录：`TOPCOVER_LIFT_BASE_VP=3.5`、`TOPCOVER_LIFT_RED_BONUS_VP=0.5`、`export function forkLiftVpForRibbon(index)`；Index 在拨片 hilog 里调用它 | `TopCover26.ets:54-67`；`Index.ets:93,1717-1718` |
| 6 | 凹槽几何（面板 PNG 烘焙）：中心 50%W、半宽 27.5%W（x 22.5%–77.5%）、顶 5%H、ry 42%H；代码仍保留 `GROOVE_*` 常量供色带裁剪/叉定位 | `tools/make-topcover-assets.py:267-274`；`TopCover26.ets:37-41` |
| 7 | 铭牌 PNG：整槽画布，银色板 `x=0.36W, y=0.48H, w=0.28W, h=0.37H`；上边线（银色 chrome 边）理论 y=0.48H | `tools/make-topcover-assets.py:472-499`；`TopCover26.ets:89-93` |
| 8 | 层序（Stack 后画压先画）：面板 → 色带/V 叉 → 拨片 → 铭牌 → 计数器；拨片区 x 8–13%W、y 15–50%H；铭牌 x 36–64%W、y 48–85%H | `TopCover26.ets:165-195` |
| 9 | 门图四区与顶盖互不重叠（顶盖在 frame 区上半），本批改顶盖 → 门图中间态预期失败，按任务书凭截图放行 | `AGENTS.md` 门图口径；`topcover-opt-REPORT.md` §3 阶段 3 |
| 10 | 单测基线 179/170/9；`tools/tests/` 无任何 fork/TopCover 相关断言（grep 0 命中） | `docs/evidence/audit/topcover-opt-tests.txt`；`tools/tests/` |
| 11 | 资产生成脚本 `render_fork()` + `JOBS[fork-*]` + `STAGE3` + `--check` 采样均含叉；删资产后须同步删生成入口，否则重跑会复生 | `tools/make-topcover-assets.py:6,18,27,311-385,558-560,573,626-628` |

### 1.2 四处删除点（本批施工口径）

| # | 删除点 | 具体落点 |
|---|---|---|
| ① | V 叉组件及其挂载 | 删 `TopCover26.ets` 的 `RibbonVibrator26` 整个 struct（L202–277）与 `TopCover26.build()` 内挂载（L171–175）；`forkXVp` @Prop／日志字段同步删 |
| ② | 叉 PNG 资产 | 删 `entry/src/main/resources/rawfile/ui-parts/topcover-fork-v1.png`、`topcover-fork-v1-wide.png`；同步删 `tools/make-topcover-assets.py` 的 `render_fork()`、`fork-*` 任务、`STAGE3` 两项、`--check` 叉采样与文件头说明 |
| ③ | 叉钳制 | 删 `Index.ets` `TOPCOVER_FORK_TAN25`（L130–131）、`topCoverForkXVp()`（L1679–1699）、`stageBasket()` 的 `forkXVp` 传参（L5020） |
| ④ | forkLift 记录 | 删 `TopCover26.ets` `TOPCOVER_LIFT_BASE_VP`／`TOPCOVER_LIFT_RED_BONUS_VP`／`forkLiftVpForRibbon()`（L54–67）；`Index.ets` import 与拨片 hilog 调用同步删 |

- 另删：删叉后不再使用的 `FORK_RISE_FRAC`／`FORK_ARM_HALF_FRAC`／`FORK_OUTLINE_FRAC`／`GROOVE_*` 常量；
  `RIBBON_TOP_OFF`（裁剪偏移）删；`RIBBON_HALF_H` 改为红细线高 `RED_LINE_H=4`。

### 1.3 红细线：现行渲染位置与目标 y

**现行位置（实测，改前基线截图 4298 平板 / 4300 手机）**

| 项 | 平板（1600×2560） | 手机（1224×2776） | 理论值（槽位局部） |
|---|---|---|---|
| 槽位原点／高（px） | y=936／346 | y=1132／406.7 | — |
| 红细线行（红像素 r>110 且 r−g>45、r−b>45，行内 >100px） | y **968–976**（4vp） | y **1173–1185**（4vp） | 0.05H+2+4 = 13.3vp／13.9vp |
| 铭牌银色上边线（铭牌 x 37–63%W 内首段 ≥8 行连亮、低饱和） | y **1103**（416 列中位，p10=p90=1103） | y **1328**（319 列中位） | 0.48H = 69.94vp／57.84vp |
| 期望红线上沿（0.48H） | 936+0.48×346 = **1102.1** | 1132+0.48×406.7 = **1327.2** | 实测与理论差 1px |

**目标**：红细线改为固定静态层，**上沿 y = 铭牌银色上边线 y = `PLATE_Y_FRAC × heightVp`（0.48H）**，
容差 ±2vp；线高 4vp、宽 `346.7·sx`、水平居中；只画红色段（当前色带的下 4vp），不带上半黑段。
放在铭牌之前渲染（铭牌银边压在线上方），因此线在铭牌宽度内被银板遮挡，两侧与铭牌上边线同高相接。

**量测方案（阶段 2 验收脚本）**

1. 红细线 y：同色掩码，限定槽位 x 5–95%W、y 槽位内，取行计数 >100 的首/末行 → 上沿 vs `0.48H`，容差 ±2vp；
2. 铭牌上边线 y：铭牌 x 37–63%W 内逐列向下找首个「连续 ≥8 行亮度 >165 且通道极差 <30」的起点，取中位；
3. 凹槽两缘：面板顶沿处 chrome 拱弧左右端点 x，期望 22.5%W／77.5%W，容差 ±4px；
4. 计数器：4 位数字格点亮数（0000）＋框区位置；拨片：滑块中心 y=滑槽 1/6（黑档）＋三色点；
   滚花轮：轮位槽宽 6%W、轮区暗钢均值；
5. 全部以双机截图（编号 4318 起）为准，像素只作辅助；最终观感由用户目视。

### 1.4 删叉后凹槽区留白处理

- 凹槽（黑色半椭圆碗 + chrome 拱弧 + 内阴影）由面板 PNG 烘焙，代码不再往槽内画任何东西；
  删叉后槽内为**纯面板底**，无叉残影、无残留色带段、无裁剪容器留下的断线/错位。
- 红细线整体移出凹槽，落在铭牌上边线高度（0.48H），不再被拱形裁剪；凹槽区保持干净留白。
- 面板资产**不重生成**（凹槽几何未变，叉本来就不在面板 PNG 里）。

### 1.5 阶段 2 实施清单（预告）

- `TopCover26.ets`：删 `RibbonVibrator26` 与叉相关常量/记录；在 `TopCover26.build()` 第 2 层加固定红细线。
- `Index.ets`：删叉钳制、叉 prop、forkLift import/hilog。
- 资产：删 2 张叉 PNG；`tools/make-topcover-assets.py` 同步删叉生成入口。
- 构建安装双机 → 空纸／10 行纸各拍（4318 起）→ 像素验收 5 组。
