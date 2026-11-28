# 门图基线重拍批报告：1920s 双机（fix/gate-1920s-reshoot）

- 日期：2026-11-29
- 分支：`fix/gate-1920s-reshoot`（base `main` @ `c71d789`，拉链灯开关已合 main）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\gate-1920s-reshoot`
- 依据：AGENTS.md「回归门测量口径」基线更新仪式；拉链灯批（f29a376）§9 缺口 5「本批改变 1920s 静止像素（左上链子、上部光池），门图需按仪式重拍」
- 任务：本树构建 debug 包 → 双机装包 → 重拍 1920s 门图基线（文件名不变）→ 差异定位与量测 → 推分支，不合 main

## 1. 结论

1. **基线已重拍**：`docs/shots/3578_1920s_gate_tablet.png`、`docs/shots/3579_1920s_gate_phone.png` 已替换为新构建实拍（文件名不变）；旧图仍可从 git 历史 `HEAD` 取回。
2. **拍摄状态全部达标**：App 前台停在打字机页、引导关闭、空纸、Courier Prime、机型 1920s（截图配色核实）、拉链灯开（暖光，与 4060／4064「开」逐值同色）。
3. **空纸几何与 AGENTS 标定表一致**：平板 `paperTop=295.6 paperBox=109.6`；手机 `paperTop=124.9 paperBox=87.0`。
4. **连拍静止**：四区归一化比对（阈值 30）四组全部 **0.00% PASS**（双机 × A/B 两张）；全图 >30 差异只落在左上链子区，手机链区外 **0 个不同像素**、平板链区外仅 48 px 且 max=1；球心位移 0.62 px／1.32 px（设计静止微摆量级；拉一次实测 114–133 px）。
5. **差异定位**：与「同代同状态」的上一张（post-V3、pre-拉链灯：平板 4022／手机 4030）比，全部差异只落在**左上链子区＋光池染色区**（＋顶部状态栏），键盘区与车架右区 **0.000%**。与 3 天前的旧基线 3578／3579 比还会多出 0.10–0.13% 的键帽/机件边缘差，那是 **V3 圆角批（67802c7）** 的旧账（旧基线早于 V3），非本批引入、非线性位移（见 §4.3）。
6. **可复现性**：手机按仪式路径（冷启 → 进打字机 → ↻ 换纸）重进重拍 4074，对基线四区仍全部 0.00%。

## 2. 构建与安装

- 依赖：本树无 `oh_modules`，先 `ohpm install --all`（`ngf_framework` 为 `file:../ngf_framework`）。
- 构建命令：
  `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）
- 结果：**BUILD SUCCESSFUL in 25 s 33 ms**，43 tasks 全部执行，0 ERROR；WARN 均为既有（AudioService 能力、2in1 API、`document_view__body` 平板/手机重复 id）。
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`，**137,506,192 B**（2026-11-29 01:48），sha256 `be5eaddcaac7eb3c54be6a481a3ea335a8423dface6a33684ab31c2b2e4fd0b3`。
- 双机 `hdc install -r` 均返回 `install bundle successfully`（平板 `192.168.5.133:42355`／手机 USB `2UCUT24724009680`）。

## 3. 拍摄仪式与状态核实

每轮开始前均执行屏幕常亮三条（`power-shell timeout -o 2147483647`＋`wakeup`＋`setmode 602`），双机均亮屏。

| 项 | 平板 MLR-AL10（1600×2560） | 手机 ADA-AL00U（1224×2776） |
|---|---|---|
| 冷启动 | `aa force-stop` → `aa start` → 7 s → dump 见「回车／继续写作／卷宗」 | 同左，8 s |
| 进打字机 | 点 `home__start_btn` 中心 (800,1610) | 点 `home__start_btn` 中心 (612,1857) |
| 空纸 | 点 ↻ (879,1357)；`paper69 kind=paper2 lines=1 grow=65.6 top=295.6` | 点 ↻ (424,1593)；`paper69 kind=paper2 lines=1 grow=58.0 top=124.9` |
| `parts` 实测 | `paperTop=295.6 paperBox=109.6`（与标定表一致） | `paperTop=124.9 paperBox=87.0`（与标定表一致） |
| 拉链灯 | 冷启为关 → 点链球 (132,797)，hilog `pullchain lamp on=1` | 冷启即开（见下方标定） |
| 引导 | 关闭（截面无引导层） | 关闭 |
| 字体 | Courier Prime | Courier Prime |
| 等静止 | 换纸与开灯后 ≥2 s 再拍 | 换纸后 ≥3 s 再拍 |

hilog 原文见 `docs/evidence/audit/fix-gate-1920s-reshoot/hilog_extract.txt`（手机拍摄时的 01:58:02 行随后被缓冲区轮转，02:02:54 冷启复核与 02:04:29 换纸后两次复现同值）。

**机型 1920s（截图配色核实）**——取光池影响不到的右下车架区（y 0.55–0.62，x 0.67–1.0）：

| 来源 | 平板均值 RGB | 手机均值 RGB |
|---|---|---|
| 旧 1920s 基线（3578／3579） | 62.2, 54.2, 40.9 | 30.4, 28.6, 26.6 |
| 2020s 基线（2376／2377） | 179.9, 183.8, 161.9 | 169.1, 192.3, 179.8 |
| **本批新基线（4069／4071）** | **61.9, 54.2, 40.9** | **29.5, 28.6, 26.5** |

新基线在光池外区与旧 1920s 基线逐通道 ≤0.9，与 2020s 基线差 5–6 倍 → 机型确为 **1920s**。

**拉链灯开（暖光）标定**——上部采样区（y 0.10–0.30，x 0.20–0.80）均值：

| 来源 | 平板 | 手机 |
|---|---|---|
| 拉链灯批「关」（4059／4063） | 43.1, 42.7, 43.1（中性） | 35.5, 35.3, 35.4（中性） |
| 拉链灯批「开」（4060／4064） | 68.2, 61.6, 52.4 | 53.1, 48.4, 41.8 |
| **本批新基线（4069／4071）** | **68.2, 61.6, 52.4** | **53.1, 48.4, 41.8** |

新基线与「开」态逐值相同 → 灯态为**开**。

## 4. 差异定位（新基线 vs 旧基线）

### 4.1 总表

阈值 30（max 通道差）；四区口径同 `tools/gate-compare.py` legacy。

| 机型 | 对比 | 全图 >30 | keyboard | frame_left | frame_mid | frame_right |
|---|---|---|---|---|---|---|
| 平板 | 旧 3578 → 新 4069 | 4.986%（204,210 px） | 0.102% | 0.683% | 0.097% | 0.011% |
| 平板 | **post-V3 pre-拉链灯 4022 → 新 4069** | 5.145%（210,735 px） | **0.000%** | 0.833% | **0.000%** | **0.000%** |
| 手机 | 旧 3579 → 新 4071 | 4.775%（162,242 px） | 0.133% | 0.368% | 0.714% | 0.058% |
| 手机 | **post-V3 pre-拉链灯 4030 → 新 4071** | 4.547%（154,504 px） | **0.000%** | 0.128% | 0.377% | **0.000%** |

连通域定位（>30，≥100 px 分量）见 `diff_localization.txt`，摘要：

- **平板（4022→4069）**：光池圆盘 153,645 px（y501–892，x200–1007）；链子 28,749 px（y143–849，x50–216）；光池下沿拖尾 20,775 px（y936–1071，x224–602）；横尺红线染色 3,073 px（y922–925，全宽）；状态栏图标 3 组约 3,200 px（y53–88）。**所有 >30 像素的 y 上限 1071**；四区中仅 frame_left 0.833%（光池左拖尾），keyboard／frame_mid／frame_right 全 0.000%。
- **手机（4030→4071）**：光池+链子 143,107 px（y320–1044，x66–775）；链座 8,742 px（y155–319，x39–164）；横尺红线染色 3 条 1,239 px（y1112–1135）；状态栏图标约 1,200 px（y74–106）。**所有 >30 像素的 y 上限 1139**；keyboard／frame_right 全 0.000%，frame_left 0.128%、frame_mid 0.377% 均为光池边缘拖尾。

→ 与**同代同状态**的上一张相比，差异只落在「左上链子区＋光池染色区（含光池对横尺红线的染色）＋顶部状态栏」，车架右区与键盘区逐像素 0 差异。差异图：`diff_tablet_prepullchain_vs_new.png`／`diff_phone_prepullchain_vs_new.png`（红=超阈值）。

### 4.2 光池为何进入 frame_left／frame_mid

光池中心 `machineW×0.38`、`链球 y+10`、尺寸 `1.05×machineW`（拉链灯批 §4），是一个大半径软光斑：平板上沿到 y≈500、下沿到 y≈1070；手机到 y≈1140。frame 区从 y 0.40 屏高起（平板 1024、手机 1110），故光池尾部会染到 frame_left（平板 0.833%）与 frame_mid 上沿（手机 0.377%）。这是光池的**空间范围**，不是第二个改动源；同一批的 4060／4064（灯开）与新基线在这些区域逐像素相同（4057 vs 4069：四区 max diff = 0）。

### 4.3 旧基线额外的 0.10–0.13% 键盘差：V3 圆角批旧账

旧 3578／3579 拍摄于 2026-11-26 F2 收尾；此后 **V3「圆角收口到 0/8/12/28 四档」（67802c7，2026-11-28）** 合法改过键帽/机件圆角，旧基线未随更新。用同代截图夹逼（均为 1920s、空纸）：

| 对比组合 | keyboard | frame_left | frame_mid | frame_right |
|---|---|---|---|---|
| 平板 A3（V3 前，3753）vs 旧 3578 | **0.000% / max 0** | 0.000% | 0.000% | 0.000% |
| 平板 **V3**（3863）vs 旧 3578 | **0.102% / max 69** | 0.004% | 0.098% | 0.011% |
| 平板 W3（4022，post-V3）vs 旧 3578 | 0.102% / max 69 | 0.004% | 0.098% | 0.011% |
| 手机 W3（4030／4046，post-V3）vs 旧 3579 | **0.133% / max 84** | 0.028% | 0.123% | 0.041% |
| 平板 新（4069）vs 旧 3578 | 0.102% / max 69 | 0.683%（含光池） | 0.097% | 0.011% |
| 手机 新（4071）vs 旧 3579 | 0.133% / max 84 | 0.368%（含光池） | 0.714%（含光池） | 0.058% |

- 平板键盘差**恰在 V3 出现且其后各批恒定**；手机新基线与 post-V3 的 4030／4046 完全同值（0.133%／84）。
- 像素级特征：无整体位移（±2 px 内最优位移始终 (0,0)，mean abs 1.8 灰阶）；840 个 ≤79 px 的小连通域集中在键帽高光/字母边缘（如 RETURN 键上沿 y1992–2023），属圆角改变后的亚像素抗锯齿差，不是布局或状态变化。
- 结论：这 0.10–0.13% 是**旧基线陈旧**（早于 V3），本批重拍顺带把它吸收进新基线；不是拉链灯批引入，也不是回归。

## 5. 连拍静止与门图判据

### 5.1 连拍对

| 设备 | 两张 | 全图逐字节相同 | 全图 >30 | >30 区域 | 链区外不同像素 | 球心位移 |
|---|---|---|---|---|---|---|
| 平板 | 4069 / 4070 | 99.4429% | 0.0193% | x73–179，y368–824（链子） | 48 px，且 max=1 | dx=0.62 px，dy=0.02 px |
| 手机 | 4071 / 4072 | 99.3072% | 0.0516% | x66–147，y290–876（链子） | **0 px**（完全逐字节相同） | dx=−1.32 px，dy=0.28 px |

**为什么全图不能 100% 逐字节相同（如实说明）**：`PullChain26` 设计上带静止微摆 ±0.6°（拉链灯批 §3，单程 3600 ms、整个来回 7.2 s），链子永远在极缓摆动，故任意两张全图不可能逐字节相同。替代证据三条同时成立：① 四区（门图判区）全部 0.00%；② 链区外手机 0 个不同像素、平板仅 48 px 且 max=1（即肉眼/门图均不可辨）；③ 球心位移 0.6–1.3 px，远小于「拉一次」的 114–133 px（拉链灯批 §7），证明链子处于静止微摆而非回弹未停。**「交互动画已回静止位」成立。**

### 5.2 门图比对（新基线 vs 连拍两张）

`tools/gate-compare.py`，阈值 30，四区：

| 比对 | keyboard | frame_left | frame_mid | frame_right | 结论 |
|---|---|---|---|---|---|
| 平板 3578 vs 4069（A） | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 平板 3578 vs 4070（B） | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 手机 3579 vs 4071（A） | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 手机 3579 vs 4072（B） | 0.00% | 0.00% | 0.00% | 0.00% | PASS |

JSON：`gate_pair_tablet.json`、`gate_pair_phone.json`、`gate_baseline_tablet_vs_a/b.json`、`gate_baseline_phone_vs_a/b.json`。

### 5.3 可复现性（仪式路径跨会话）

冷启 → 进打字机 → ↻ 换纸 → 等 ≥1 s → 拍 4074，与 3579 比对：**四区 0.00% PASS**（`4074_1920s_gate_phone_repro_via_change.png`）。

**void_4073 说明**：同日 02:03 曾做「冷启后不换纸直接拍」的对照，得到 `void_4073_phone_restart_loaded_qw.png`。该图纸上是旧内容 `qw`（paper x 241–982 → 193–934，横尺三角随纸边左移 48 px≈2 字符），因为 `aa force-stop` 不触发生命周期落盘，01:58 的「换纸」未持久化，冷启恢复的是上次保存的 `qw` 纸。**故「冷启后不换纸」不是仪式状态**，该图与对应 JSON（`void_gate_phone_vs_restart_loaded_qw.json`）标记 void 留档；按仪式「冷启后先 ↻ 换空纸」即完全复现基线（§5.3 上一条）。

## 6. 新基线标定值（供 AGENTS.md 表格更新）

| 项 | 平板 3578 | 手机 3579 |
|---|---|---|
| 尺寸 | 1600×2560 | 1224×2776 |
| 文件大小 | 1,466,308 B | 1,220,776 B |
| 空纸 parts | paperTop=295.6 paperBox=109.6 | paperTop=124.9 paperBox=87.0 |
| frame_left 全区均值（灯开） | 57.9, 53.1, 45.6 | 65.1, 59.4, 54.5 |
| 光池外右下车架均值 | 61.9, 54.2, 40.9 | 29.5, 28.6, 26.5 |
| 上部灯光采样均值 | 68.2, 61.6, 52.4 | 53.1, 48.4, 41.8 |
| 机型 | 1920s（配色核实） | 1920s（配色核实） |
| 灯态 | 开（暖光） | 开（暖光） |

## 7. 缺口与后续（如实报缺）

1. **全图逐字节相同抓不到**：链子静止微摆是产品设计（±0.6° 永动），非采样问题；已用 §5.1 三条替代证据。若要求门图全图绝对静止，需产品侧提供「关灯/停摆」门图模式，另议。
2. **AGENTS.md 标定表尚未更新**：表中 frame_left 均值 (51,48,45)／(31,29,27) 是拉链灯前、无光池的值；本批新基线为灯开，值见 §6。建议 Kit 合 main 时更新表格，并在「门图拍摄前置条件」增加一条：**拉链灯必须为开**（默认开，键 `typing.lamp.on`；灯关会让光池区大面积超阈，属合法状态差、非回归）。
3. **门图从此依赖灯态**：本批未改代码；但今后任何批若在灯关状态拍门图，会在 frame_left／frame_mid／keyboard 上沿出现 4–5% 超阈（光池差异），应视为状态错误而非回归。已在 §7.2 建议写入 ritual。
4. **手机 01:58:02 的 hilog 两行是现场读取**，写报告时缓冲区已轮转；以 02:02:54（冷启）与 02:04:29（换纸）两次同值复核为证（`hilog_extract.txt` 已注明）。
5. **1930s／1950s／1960s 六张基线未重拍**（任务范围仅 1920s）：它们同样早于 V3 圆角批与拉链灯批，必然同样陈旧；后续须按同一仪式逐机处理（机型外观不同，不得套用 1920s 基线）。
6. **未重跑全套单测**：本批只重拍基线，未改任何代码（diff 仅二进制基线图＋证据文档），故未跑 `tools/tests`；构建 0 ERROR。
7. 旧基线原件可复现取回：`git show HEAD:docs/shots/3578_1920s_gate_tablet.png`（同理 3579），本批证据目录中的 `diff_*_old*` 叠加图即由其生成。

## 8. 证据清单（`docs/evidence/audit/fix-gate-1920s-reshoot/`）

| 文件 | 内容 |
|---|---|
| `hilog_extract.txt` | 双机 `parts`／`paper69`／`pullchain lamp` 原文 |
| `diff_localization.txt` | 四组对比的 >30 总量、bbox、连通域、四区占比 |
| `diff_tablet_old3578_vs_new.png` | 平板旧基线→新基线差异叠加（红=超阈） |
| `diff_phone_old3579_vs_new.png` | 手机旧基线→新基线差异叠加 |
| `diff_tablet_prepullchain_vs_new.png` | 平板 post-V3 pre-拉链灯→新基线（隔离拉链灯差） |
| `diff_phone_prepullchain_vs_new.png` | 手机同上 |
| `gate_pair_tablet.json`／`gate_pair_phone.json` | 连拍对四区比对 |
| `gate_baseline_tablet_vs_a/b.json`／`gate_baseline_phone_vs_a/b.json` | 新基线 vs A/B 两张 |
| `void_gate_phone_vs_restart_loaded_qw.json` | void 对照（冷启未换纸，纸为 `qw`） |

截图（`docs/shots/`）：

| 号 | 文件 | 内容 |
|---|---|---|
| 4069 | `4069_1920s_gate_tablet_still_a.png` | 平板连拍 A（= 新 3578 原件） |
| 4070 | `4070_1920s_gate_tablet_still_b.png` | 平板连拍 B |
| 4071 | `4071_1920s_gate_phone_still_a.png` | 手机连拍 A（= 新 3579 原件） |
| 4072 | `4072_1920s_gate_phone_still_b.png` | 手机连拍 B |
| 4074 | `4074_1920s_gate_phone_repro_via_change.png` | 手机仪式路径跨会话复现（四区 0.00%） |
| void_4073 | `void_4073_phone_restart_loaded_qw.png` | void：冷启未换纸，恢复旧纸 `qw`（非仪式状态） |

## 9. 复现命令

```powershell
$env:DEVECO_SDK_HOME='G:\DevEco Studio 26\DevEco Studio\sdk'
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
hdc -t 192.168.5.133:42355 install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc -t 2UCUT24724009680 install -r entry/build/default/outputs/default/entry-default-signed.hap
python tools/gate-compare.py docs/shots/3578_1920s_gate_tablet.png <新拍平板图>
python tools/gate-compare.py docs/shots/3579_1920s_gate_phone.png  <新拍手机图>
```
