# 拉链灯动画修正批报告（fix/pullchain-real-motion）

- 日期：2026-11-29
- 分支：`fix/pullchain-real-motion`（base `main` @ `17cdafa`）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\pullchain-real-motion`
- 任务：按用户亲试笔记把拉链灯动画改成「往下拉一下再收回去」：短拉程、下拉绷直、松手弹簧抽回带过冲＋链身松垮＋球头弹 1–2 次、静止后零动画；灯亮 70–100ms／灭 260ms。
- 参考：`C:\Users\13359\pullchain-real-motion-notes.md`；`pullcord.mp4`（3014×1700、120fps、3.64s，FeralUI PullCord 实录）；`pullchain-crop-sheet.png`（83ms 间隔接触表）。

## 1. 结论

1. **动画已按笔记重做**（`PullChain26.ets`）：拉程封顶 22vp（触发仍 18vp，拉到底即触发）；下拉全程竖直绷直、无横摆；松手 110ms 弹簧抽回到静止位**之上** 12vp（过冲），链身因长度富余弯成 S 形，随后 70ms 下落、50ms 上弹、40ms 归位（收回 110ms＋弹跳 160ms＝270ms，弹跳落在规格 150–200ms 内）；之后**完全静止**。左右钟摆（原 6 段约 500ms）与 ±0.6° 静止微摆全部删除。
2. **点按**仍为轻拽 12vp（90ms）后走同一条收回链。
3. **灯**：亮 80ms／灭 260ms 不对称（原 300ms 对称）。**注意**：灯渐变的 `.animation` 在 `Parts26.ets` 的 Lid26／PaperPanel26 内，本批在此文件做了 4 处最小改动（见 §2、§7.6）。
4. **双机验真**：拉到底手持帧、松手静止帧、连拍静止帧双机全部取得；静止段链区逐像素差 **0**（max=0）。**收回中／松垮中间帧抓不到**：`snapshot_display` 实测 378–393ms，远大于 110–270ms 窗口；顺序＋并行共 11 轮尝试全部只拍到已静止帧（§7.1），按任务书以 hilog 参数＋代码＋参考视频逐帧测量作替代证据。
5. 构建通过；单测 **179 项／170 pass／9 fail**，失败集合与 `17cdafa` 基线逐名相同，**新增红 0**。
6. 回归：拨杆已拆、出纸槽导出、系统返回、灯态落盘、Q 键入，双机全部复验通过（§6.4）。

## 2. 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/type26/PullChain26.ets` | **重写运动部分**：`dropVp` 单一竖直偏移状态；`MAX_PULL_VP=22`；移除 `swingDeg`／`idleDeg`／钟摆 6 段／静止微摆；链绳改为逐段绘制，松垮时按正弦包络横向偏移成 S 形；新增 `recoil()` 四段收回链；拖动只取 `offsetY`（dx 忽略，链子始终绷直）；保留链座、珠链、球、吊环、44×44 热区、点按、无障碍文案；**日志 domain 由 `0xA00100` 改 `0x0100`**（见 §7.7） |
| `entry/src/main/ets/components/type26/Parts26.ets` | 仅 4 处灯渐变时长：`300` → `this.lampOn ? 80 : 260`（Lid26 暖／冷两张、PaperPanel26 暖／冷两张）＋一句注释 |
| `docs/shots/4100–4118`（16 张） | 本批双机证据截图（编号避开三机门图批 4075–4099） |

未改资源、未改其它页面、未动三机门图 worktree。

## 3. 新动画参数（设计基准 vp，运行时 ×sx／×sy）

| 项 | 值 | 代码位置 |
|---|---|---|
| 触发阈值 | 18vp | `TRIGGER_VP`（PullChain26.ets:33） |
| 最大下拉（拉头封顶） | 22vp | `MAX_PULL_VP`（:35） |
| 点按轻拽 | 12vp，90ms EaseOut | `TAP_PULL_VP`（:37） |
| 弹簧抽回 | 110ms `Curve.Friction`，目标 **−12vp**（越过静止位向上） | `RECOIL_MS`／`RECOIL_OVER_VP`（:39/:41） |
| 下落 | 70ms EaseIn，目标 **+4vp**（略过静止位向下） | `FALL_VP`／`FALL_MS`（:43/:47） |
| 上弹 | 50ms EaseOut，目标 **−2vp** | `RISE_VP`／`RISE_MS`（:45/:48） |
| 归位 | 40ms EaseInOut，目标 0 | `SETTLE_MS`（:49） |
| 松垮波浪 | 横向幅度＝min(富余, 12vp)×1.15；`sin(2πf)·sin(πf)`，两端固定、一个完整 S | `waveAmp()`／`pointX()`（:150/:174） |
| 左右钟摆 | **删除** | — |
| 静止微摆 | **删除**（静止后无任何动画） | — |
| 灯渐变 | 亮 80ms／灭 260ms，EaseInOut | Parts26 四处 `.animation` |

实测换算：平板 `sy≈1.3106`，故日志里 over=15.7vp、fall=5.2、rise=2.6；手机 `sy=1.0`，over=12.0、fall=4.0、rise=2.0。

## 4. 与真实参考的逐帧对照

### 4.1 参考视频测量（120fps 逐帧，球心 y，crop 坐标）

| 时刻 | 球心 y | 状态 |
|---|---|---|
| ≈1.75s | 344 | 静止（≈340） |
| 1.85–2.12s | 388–392 | 拉到底保持（最大值 392，比静止低 ~50px） |
| ≈2.13s | — | 松手（页面已在此前拉到底时翻白，触发发生在拉的过程中） |
| 2.18s | 330 | 1 帧内已回到静止位附近 |
| 2.35–2.38s | **266** | 过冲峰值（比静止高 **74px**；球径约 28px） |
| 2.55s | 294 | 下落中，链身波浪 |
| 2.68s | 346 | 落到静止位下方 6px（第一次回弹） |
| 2.78s 起 | 340 | 完全静止 |

参考的形态与笔记一致：**下拉短而直 → 松手被弹簧抽上去 → 链身松垮出波浪 → 下落绷直 → 球头小幅回弹 → 静止**；全程无左右钟摆、无静止微摆。参考的弹跳时长约 0.65s（Verlet，damping 0.94），笔记要求产品压缩到 110ms 收回＋150–200ms 弹跳，本实现按笔记取值（270ms 总收回）。

### 4.2 本实现截图（无法拍中间帧，见 §7.1）

| 设备 | 帧 | 文件 | 可见 |
|---|---|---|---|
| 平板 | 静止 | 4100 | 链直、球在静止位、暖光开 |
| 平板 | 拉到底（手指仍按住） | 4101 | 链**绷直竖直**、球停在满行程、**灯已灭**（触发发生在拉的过程中） |
| 平板 | 松手后 2s／3.2s | 4102／4103 | 回到静止位；两帧链区逐像素 max=0 |
| 手机 | 静止 | 4110 | 同上 |
| 手机 | 拉到底（按住） | 4111 | 同上（灯已灭） |
| 手机 | 松手后 2s／3.2s | 4112／4113 | 回到静止位；两帧链区 max=0 |

中间帧（过冲上抽／S 形松垮）本批拍不到；替代证据为 §6.3 的 hilog 参数（over/fall/rise 与四段时长）、代码常量、以及参考视频的同一形态测量。**首帧／弧线的精确视觉验证仍需用户录屏**（AGENTS §动画取证工具边界）。

## 5. 构建与单测

- 依赖：本树初始无 `oh_modules`，已 `ohpm install --all`（0.2s，缓存命中）。
- 构建命令：
  `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）
- 结果：**BUILD SUCCESSFUL**，43 tasks、0 ERROR；WARN 均为既有（AudioService 能力、2in1、`document_view__body` 重复 id）。debug signed HAP **137,524,100 B**，sha256 `324a6ed92b0a4b23989ca66ac51a1d0546cfdc8463b54b06561ec81f95880107`。
- 单测：`node --experimental-strip-types --test tools/tests/*.mjs`
  - 改前基线：**179 tests / 170 pass / 9 fail**
  - 改后：**179 / 170 / 9**，失败名逐条比对相同（arch-single-drive-p20、frame-clock-p17、gpu-crash-fix、knob-static、customize×2、CustomizePage、stats-static 每日目标、guide-keys anchorId）。**新增 0**。

## 6. 双机验真

设备：平板 MLR-AL10 `192.168.5.133:42355`（1600×2560，2.375px/vp，sx=1.857／sy≈1.311）；手机 Nova ADA-AL00U USB `2UCUT24724009680`（1224×2776，3.375px/vp，sx=sy=1.0）。开工前两台均已 `power-shell timeout -o 2147483647`＋`wakeup`＋`setmode 602`，截图平均亮度 189.1／191.1（>20，亮屏）。验真前有另一批三机门图 worker 在同设备上作业，等其静默 190s 后才开始装包，未动其 worktree、未杀任何进程。

### 6.1 截图

| 号 | 文件 | 内容 |
|---|---|---|
| 4100 | `4100_pullchain_tablet_rest_on.png` | 平板：静止＋暖光开 |
| 4101 | `4101_pullchain_tablet_pull_cap_held.png` | 平板：手指仍按住、拉头停在满行程、链直、灯已灭 |
| 4102 | `4102_pullchain_tablet_after_release_a.png` | 平板：松手后静止（灯灭） |
| 4103 | `4103_pullchain_tablet_after_release_b.png` | 平板：1.2s 后第二帧（静止对照） |
| 4104 | `4104_pullchain_tablet_rest_on_again.png` | 平板：点按回开灯后的静止 |
| 4105 | —（未产出） | 收回中／松垮，工具抓不到（§7.1） |
| 4106 | `4106_pullchain_tablet_persist_off.png` | 平板：关灯后冷启动，仍为关 |
| 4107 | `4107_pullchain_tablet_typing_smoke.png` | 平板：键入 Q 后 |
| 4108 | `4108_pullchain_tablet_back_home.png` | 平板：系统返回回到主页 |
| 4110 | `4110_pullchain_phone_rest_on.png` | 手机：静止＋暖光开 |
| 4111 | `4111_pullchain_phone_pull_cap_held.png` | 手机：按住、拉头满行程、链直、灯已灭 |
| 4112 | `4112_pullchain_phone_after_release_a.png` | 手机：松手后静止 |
| 4113 | `4113_pullchain_phone_after_release_b.png` | 手机：1.2s 后第二帧 |
| 4114 | `4114_pullchain_phone_rest_on_again.png` | 手机：点按回开灯后的静止 |
| 4115 | —（未产出） | 同 4105 |
| 4116 | `4116_pullchain_phone_persist_off.png` | 手机：关灯后冷启动，仍为关 |
| 4117 | `4117_pullchain_phone_typing_smoke.png` | 手机：键入 Q 后 |
| 4118 | `4118_pullchain_phone_back_home.png` | 手机：系统返回回到主页 |

### 6.2 拉程封顶（量测）

| 设备 | 球热区 bounds 静止→按住 | 拉头位移 | 手指位移 | 视觉球心（Hough） |
|---|---|---|---|---|
| 平板 | `[79,744][185,850]` → `[79,813][185,919]` | **+69px＝29.0vp 屏＝22.2 设计 vp** | **+350px＝147.4vp 屏** | 793 → 863（+70） |
| 手机 | `[27,773][176,922]` → `[27,847][176,996]` | **+74px＝21.9vp＝21.9 设计 vp** | **+500px＝148.1vp** | 845 → 923 |

手指继续走、拉头停在 22vp：平板按住帧的球热区比静止帧低 69px，而手指已走 350px；手机同理（74px vs 500px）。**「超行程拉头停住不跟手」成立**。

### 6.3 hilog（PullChain26，设备本地时间）

```
平板：
03:15:56.479 tap
03:15:56.596 recoil over=15.7 fall=5.2 rise=2.6 overMs=110 fallMs=70 riseMs=50 settleMs=40
03:15:59.632 trigger pull=24.0          ← 手指仍在按（手势 03:16:03.8 才结束）
03:15:59.799 cap pull=28.8 dy=29.0     ← 拉头封顶 28.8vp（屏），dy 已 29.0vp
03:16:03.839 recoil over=15.7 fall=5.2 rise=2.6 ...

手机：
03:19:17.283 trigger pull=18.0          ← 手势 03:19:21.7 才结束
03:19:17.426 cap pull=22.0 dy=22.1
03:19:21.687 recoil over=12.0 fall=4.0 rise=2.0 overMs=110 fallMs=70 riseMs=50 settleMs=40
```

**触发发生在下拉过程中、不是松手时**：触发日志比手势结束早约 4s；并且 4101／4111（手指仍按住的帧）里灯已经灭（见 §6.4 灯态量测）。

### 6.4 静止、灯态、落盘、回归

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 松手回到静止位 | 4102 球心 793＝4100 的 793 | 4112 球心 846≈4110 的 845 | Hough＋截图 |
| **静止无微摆** | 4102 vs 4103 链区 mean 0.000／>30 占 0.000%／**max 0**；4100 vs 4104 链区 **max 0** | 4112 vs 4113 链区 **max 0**；4110 vs 4114 链区 **max 0** | 逐像素（整图差异仅状态栏时钟，mean≤0.016） |
| 灯态端点 | 开 (221.2,205.5,175.9)／关 (194.6,185.0,165.2) | 开 (219.5,205.0,176.9)／关 (202.4,191.9,170.0) | 上部取样区均值 |
| 拉到底时灯已灭 | 4101＝(194.4,185.0,165.2)＝关态 | 4111＝(202.3,191.9,170.0)＝关态 | 同上，证明触发在拉的过程中 |
| 灯态落盘 | 关态冷启动前后均值完全相同 (194.6,185.0,165.2)；4106 | 关态冷启动前后完全相同 (202.4,191.9,170.0)；4116 | 冷启动＋进打字页 |
| 出纸槽 | `export slot tap -> direct export format=text`＋`direct export ok .../carriage-1795893701741.txt` | 同，`.../carriage-1795893726269.txt` | hilog |
| 系统返回 | `onBackPress depth=2`，主页 `home__hero` 在、`p26_stage` 无；4108 | 同；4118 | hilog＋dump |
| 键盘 | `committed ch=[q] shift=off sym=off`；4107 | 同；4117 | hilog |
| 拨杆已拆 | dump 无 `typewriter__lever`，只有 `typewriter__pullchain` | 同 | dumpLayout |

## 7. 缺口与限制（如实报缺）

1. **收回中／S 形松垮中间帧未拍到（工具限制，非产品缺陷）**：`snapshot_display` 单帧实测 **378–393ms**（两台），动画收回窗口 110–270ms；顺序尝试 sleep 0/30/60/90/120/150ms 共 6 轮、并行「先起截图定时器再拖拽」220–400ms 共 5 轮，11 帧全部已是静止帧（球 799、链宽与静止一致）。另用灯灭 260ms 渐变做标定：click 后 sleep 50ms 起拍，4 帧全部是**完全熄灭**端点，说明取帧时刻稳定晚于 260ms。→ 中间帧只能靠用户录屏；本批替代证据：§6.3 参数日志（over/fall/rise＋四段 ms）、代码常量、参考视频同形态测量（§4.1）。
2. **灯 80／260ms 中间帧同样抓不到**（同上）。两端状态与代码参数已验证；不对称渐变依赖 ArkUI 隐式 `.animation` 在属性变更时读取**新** `lampOn` 配置（代码即按此写）。若真机观感不是「亮快灭慢」，请优先怀疑这一语义，改为 `@Watch`＋显式 `animateTo` 即可，不动其它文件。
3. **音效未耳听**：仍复用既有 `playChainClick()`（key-alt-01，0.090s），本批未改；「拉到底咔哒」是否合适需用户耳听（AGENTS 列为需用户参与项）。
4. **过冲幅度是产品取舍**：参考视频过冲 74px（约 2.6 个球径，占链长 22%）；本实现 12 设计 vp（约 0.5 球径，占链长 7%，手机/平板同比例），按笔记「带一点过冲」取小值。若用户要更夸张的抽回，把 `RECOIL_OVER_VP` 调大即可（波幅随之增大）。
5. **纸面非空**：截图里纸上有前序冒烟留下的 `qW!q`（非本批链子证据的一部分）；链子区不受影响。按 AGENTS 门图前置，正式门图仍需空纸。
6. **范围偏差（已做，需知会）**：任务书写「只改 PullChain26.ets」，但灯亮/灭时长位于 `Parts26.ets` 的 Lid26／PaperPanel26 的 `.animation`，`PullChain26` 内无法控制；因此对 Parts26 做了 4 处常量的最小改动（§2）。若要求严格单文件，回滚这 4 处即回到 300ms 对称。
7. **日志 domain 修复（顺带发现，行为无影响）**：`PullChain26.ets` 原 `DOMAIN=0xA00100` 超出鸿蒙应用域 `[0x0,0xffff]`，hilogd 会把该组件日志整条丢弃（实测同进程 MainScreen／Lid26 的 INFO 能看到、PullChain 的 info/error 全无；临时把同一条日志改用 `0x0100` 立刻出现）。本批改为 `0x0100` 后 cap/trigger/recoil/tap 日志才可用于取证。Carriage26／Stage26 仍是 `0xA00100`（本批不动）。
8. **门图未跑**：本分支不合 main；链子静止像素较旧版仅珠距均分有细微变化（链区在 y<0.35，落于门图四区之上），灯静态态与落盘不变。正式门图按 §5 仪式由 Kit 在合 main 时处理。

## 8. 复现与回滚

- 构建：见 §5；HAP `entry/build/default/outputs/default/entry-default-signed.hap`。
- 装机：`hdc -t <target> install -r <hap>`；冷启动 `aa force-stop com.dlzz.carriagereturn` → `aa start -a EntryAbility -b com.dlzz.carriagereturn`。
- 拉到底取证：`uinput -T -m <球心x> <球心y> <球心x> <球心y+350..500> 5000`，手势期间另开 hdc 执行 `snapshot_display -f ...`。
- 回滚：`git revert` 本分支两个提交，或仅把 `RECOIL_*`／`MAX_PULL_VP`／`WAVE_RATIO` 与 Parts26 四处 80/260 恢复旧值。
- 关键 id：`typewriter__pullchain`（球热区兼引导锚点）、`p26_pullchain`（组件根）、`p26_chain_layer`（左上覆盖层）。