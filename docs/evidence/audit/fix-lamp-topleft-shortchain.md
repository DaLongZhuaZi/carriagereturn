# 拉链灯左上短链批报告（fix/lamp-topleft-shortchain）

- 日期：2026-11-29
- 分支：`fix/lamp-topleft-shortchain`（base `main` @ `c536344`）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\lamp-topleft-shortchain`
- 任务（用户 2026-11-29 16:27 亲试提出）：灯光位置错了——现行光池中心在机器宽 0.38 倍、球头高加 10vp（平板实测约 608,828px，纸面正中），关灯时冷色深池在纸面正中像污渍，关灯反比开灯难看。灯是左上角链座挂点那盏，光应从左上角来；链子也太长，球头垂到约 797px，要缩短一半。

## 1. 结论

1. **光池已移到左上链座挂点**：`lampCenterXVp()` / `lampCenterYVp()` 改读 `chainMountXVp()`（30·xk）/ `chainMountYVp()`（46·yk），`chainBallYVp()` 耦合函数删除；尺寸仍 1.05×机器宽。Lid26 与 PaperPanel26 两层继续共用 Index 同一对中心值。
2. **开灯帧暖池最亮点在挂点附近**：开/关差分可见峰值平板 (61,189)px（挂点 132,143；偏 −29.9,+19.4vp，恰在链座板下缘——板本身遮住正中心）、手机 (48,153)px（挂点 101,155；偏 −15.7,−0.6vp，链座板上缘）。向右下对角衰减，r≥400px 归零。**光从左上角来成立。**
3. **关灯不进冷池**：Lid26／PaperPanel26 两处 `lamp-glow-cool.png` 图层删除；暖池保持 `opacity = lampOn?1:0`，亮 80ms／灭 260ms 不变。关灯帧纸面开/关逐像素差 0（平板）／≤7（手机 JPEG 量化），纸面 6×3 块亮度横向均匀；旧构建 4106 纸面中心 128.8,130.2,135.1（冷池深色块）→ 新构建同点 248.2,238.6,222.2。**冷池污渍消失。**
4. **链长减半**：`CHAIN_LEN_VP 170→85`；球头、珠链、吊环、`groupH`/`rootH` 均由 `baseLen()` 派生。金色球实测：平板球心 794.5→530.6px（Δ263.9），挂点底→球顶 534→271px（比例 **0.508**）；手机 846.3→559.1（Δ287.2），链段 582→295px（比例 **0.507**）。
5. **交互参数未回退**：拉程 22vp、触发 18vp、点按 12vp、收回 110/70/50/40ms 全部不变。按住帧球心只走 +68px（平板，手指 +450px）／+74px（手机，手指 +500px），hilog `cap pull=28.8` / `22.0`；`trigger` 日志早于手势结束约 3s（拉到底即触发）；静止后链区 A/B **max 0**。
6. **灯态落盘、回归通过**：关灯冷启动前后上部车架逐像素 **max 0**；Q 键入、出纸槽导出、系统返回双机全过。
7. **8 张门图基线已按 §5 仪式灯开原名重拍**：3578／3579／1084–1086／1017–1019；A/B 连拍八组四区全部 **0.00%／max 0**；新基线 vs B 八组全 PASS；`AGENTS.md` 标定表已同步 frame_left 均值。
8. 构建 **BUILD SUCCESSFUL**（43 tasks、0 ERROR）；单测 **179/170 pass/9 fail**，失败集合与基线逐名相同，**新增红 0**。
9. **如实报缺**：按任务书固定的光池尺寸，光池半径 0.525×机器宽，**照不到纸面**（手机挂点到纸顶 720px＞半径 642px；平板纸顶处 alpha ≤10）。因此纸面开/关差为 0，不是「暖色褪去」，而是暖池本来就没到纸。关灯帧纸面均匀、无深色块这一条成立；若要求纸面可见暖光，需另行调整光池尺寸或中心（本批未改）。

## 2. 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/pages/Index.ets` | `lampCenterXVp()` → `chainMountXVp()`；`lampCenterYVp()` → `chainMountYVp()`；删 `chainBallYVp()`（球头耦合断开）；`lampSizeVp()` 保持机器宽×1.05 |
| `entry/src/main/ets/components/type26/Parts26.ets` | 删 Lid26、PaperPanel26 两处 `lamp-glow-cool.png` 图层；暖池 opacity/80·260ms 不变；注释同步 |
| `entry/src/main/ets/components/type26/PullChain26.ets` | `CHAIN_LEN_VP 170 → 85`；球头/珠链/吊环/组高/根高随 `baseLen()` 自动减半；22/18/12vp 与 110/70/50/40ms 未动 |
| `docs/shots/3578、3579、1084、1085、1086、1017、1018、1019` | 8 张门图基线灯开原名替换 |
| `AGENTS.md` | 标定表 1920s frame_left 均值、8 行状态、新增本批差异定位 bullet |
| `docs/shots/4119–4158` | 本批双机证据截图（编号避开上一批 4100–4118） |

提交 `604b3d0`（代码 3 文件，+17/−27）；基线/文档/证据另行提交。未改其它页面、未动资源清单（`lamp-glow-cool.png` 文件保留为未引用资产，见 §7.3）。

## 3. 灯光几何与参数

| 项 | 值（vp，运行时乘 xk/yk） | 代码 |
|---|---|---|
| 挂点 x | `30 * xk()` → 平板 55.7vp／手机 30vp | `chainMountXVp()` |
| 挂点 y | `46 * yk()` → 平板 60.3vp／手机 46vp | `chainMountYVp()` |
| 光池中心 | **＝挂点**（两层同源） | `lampCenterXVp/YVp()` |
| 光池尺寸 | `machineWidth26() * 1.05` → 平板 707.4vp／手机 380.8vp | `lampSizeVp()` |
| 亮/灭 | 80ms／260ms，EaseInOut（不变） | Parts26 两处 `.animation` |
| 冷池 | **删除**（恒为 0、不渲染） | Parts26 两处 Image 已删 |
| 链长 | 85vp（原 170） | `CHAIN_LEN_VP` |

屏幕像素换算：平板 2.375px/vp、xk≈1.857、yk≈1.311；手机 3.375px/vp、xk=yk=1。挂点像素：平板 (132,143)、手机 (101,155)。

## 4. 双机验真

设备：平板 MLR-AL10 `192.168.5.133:42355`（1600×2560）／手机 Nova ADA-AL00U USB `2UCUT24724009680`（1224×2776）。开工前双机执行 `power-shell timeout -o 2147483647`＋`wakeup`＋`setmode 602`，snapshot 平均亮度 189.1／72.8（>20，亮屏）。新构建双机 `install -r` 成功。

### 4.1 暖池最亮点与衰减（开灯帧 − 关灯帧，同机同空纸）

| 设备 | 挂点 px | 可见最亮点 px | 偏移（vp） | 峰值 diff RGB | 对角衰减（r=50/100/200/300/400px，R 差） |
|---|---|---|---|---|---|
| 平板 | (132,143) | (61,189) | −29.9, +19.4（链座板下缘） | 27,23,12 | 16/11/7/0/1（r≥400 归零） |
| 手机 | (101,155) | (48,153) | −15.7, −0.6（链座板上缘） | 35,28,12 | 8/9/3/−2/0（r≥400 归零） |

可见峰值不在几何中心，是因为链座板/球本身画在光池之上，遮住了正中心；代码中心严格等于挂点（2.1／2.2 的像素差分峰值紧贴链座板边缘）。截图：4119（平板开）/4121（平板关）/4120（手机开）/4122（手机关）。

### 4.2 关灯帧纸面均匀性

| 项 | 平板 | 手机 |
|---|---|---|
| 开/关帧纸面差 mean／min／max | 0／0／0 | 0／0／0（整图 JPEG 噪声 ≤7） |
| 关灯纸面 6×3 块亮度 | 207.5–210.4（顶行，设计纸顶阴影）／232.0–238.0 | 231.1–238.1（含纸纹微差） |
| 旧构建 4106 纸面中心（608,828） | 128.8,130.2,135.1 | — |
| 新构建 4121 同点 | 248.2,238.6,222.2 | — |

旧冷池把整张纸压暗到约 130；新构建关灯纸面回到 207–248 的正常纸色，横向块间差 ≤3.8（除纸顶设计阴影行）。**无局部深色块。**

### 4.3 链长量测

| 设备 | 球心 y 旧→新（px） | 挂点底→球顶旧→新（px） | 比例 | 球心距挂点底 比例 |
|---|---|---|---|---|
| 平板 | 794.5 → 530.6（−263.9） | 534 → 271 | **0.508** | 0.545（球半径不缩） |
| 手机 | 846.3 → 559.1（−287.2） | 582 → 295 | **0.507** | 0.532 |

旧值取自 4100／4110（旧构建静止开灯），新值取自 4119／4120；金色球检测阈值 R−B>75、G−B>45，球宽平板 104px（24·sx·2.375≈106）、手机 81px（24·3.375=81）。dump 球热区：平板 (79,480,185,586)、手机 (27,486,176,635)，与像素球心一致。

### 4.4 拉程封顶／拉到底触发／收回

5s `uinput -T -m` 拖拽，按住期间另开 hdc 截图并存 dump：

| 设备 | 静止热区 → 按住热区 | 球心位移 | 手指位移 | hilog |
|---|---|---|---|---|
| 平板 | (79,480,185,586) → (79,548,185,654) | **+68px＝28.6vp 屏＝21.8 设计 vp** | +450px | `trigger pull=24.0`、`cap pull=28.8 dy=29.0` |
| 手机 | (27,486,176,635) → (27,560,176,709) | **+74px＝21.9vp＝21.9 设计 vp** | +500px | `trigger pull=18.0`、`cap pull=22.0 dy=22.2` |

触发日志比 5s 手势结束早约 3s（16:54:19.398 vs 约 16:54:21.6）→ **拉到底即触发，不是松手**。收回四段：`recoil over=15.7 fall=5.2 rise=2.6 overMs=110 fallMs=70 riseMs=50 settleMs=40`（平板，sy≈1.311）／`over=12.0 fall=4.0 rise=2.0 110/70/50/40`（手机），与上一批一致。按住帧：4153／4154；松手 A/B：4155／4156、4157／4158。

### 4.5 静止、落盘、回归

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 静止链区 A/B | **max 0**（去状态栏全图 max 0） | **max 0**（同上） | 4155/4156、4157/4158 |
| 灯态落盘 | 关灯→冷启动→打字页：冷启动前后上部车架逐像素 **max 0**；hilog 新进程内 `lamp on=1` 由点按产生 | 同，**max 0** | 4131／4132；§4.6 |
| 键入 | `committed ch=[q] shift=off sym=off` | 同 | 4133／4134 |
| 出纸槽 | `export slot tap -> direct export format=text`；`direct export ok .../carriage-1795941847946.txt` | `direct export ok .../carriage-1795941859588.txt` | hilog |
| 系统返回 | `home__hero=True`、`p26_stage=False` | 同 | 4135／4136 |

### 4.6 灯态落盘细节

关灯 → `aa force-stop` → `aa start` → 进打字页：关灯帧 4131／4132 与冷启动前 4121／4122 在**不含纸面文字的上部车架区**逐像素相同（mean 0.00、max 0），而该区开/关帧差 mean 0.95／0.59、max 14／15（暖色差）→ 灯态确实恢复为关，且关灯无冷池残留。随后点按恢复开灯（hilog 新进程 `pullchain lamp on=1`），门图全部在开灯态拍摄。

## 5. 构建与单测

- 依赖：本树初始无 `oh_modules`，`ohpm install --all` 0.2s（缓存命中）。
- 构建：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`（`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）
  → **BUILD SUCCESSFUL in 26 s 857 ms**，43 tasks、0 ERROR；WARN 均为既有（2in1 API、deprecated create、`document_view__body` 重复 id）。
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`，137,510,416 B；双机 `install -r` 返回 `install bundle successfully`。
- 单测：`node --experimental-strip-types --test tools/tests/*.mjs` → **179 tests / 170 pass / 9 fail**；失败名与 `c536344` 基线逐条相同（arch-single-drive-p20、frame-clock-p17、gpu-crash-fix、knob-static、customize 字号×2、CustomizePage、stats-static 每日目标、guide-keys anchorId）→ **新增红 0**。

## 6. 门图基线重拍

### 6.1 拍摄仪式与状态

每机每设备：冷启动 → 继续写作 → 设置切机（设置页「默认机器」行逐次点按循环：1950s→1960s→2020s→1920s→1930s）→ 系统返回 → 继续写作 → ↻ 换纸 → 等 ≥2.5s → A/B 连拍（间隔 1.7s）。

- 空纸 parts：平板 `grow=65.6 top=295.6`（paperBox 109.6），手机 `grow=58.0 top=124.9`（paperBox 87.0）——与标定表一致；8 轮换纸 hilog 全部同值。
- 字体：Courier Prime（`p26_font_plate` 文本）。
- 引导：关闭（截图无引导层）。
- 灯：开（暖光）。灯态自 16:43 恢复开灯后未再翻转；1950s 门图帧 4137／4145 与同机同空纸关灯帧 4121／4122 的差分仍给出暖池峰值（见 4.1），证明门图帧确为灯开。
- 逐机配色核实（frame_right 下半区 y0.55–0.62、x0.67–1.0 均值，旧→新逐值相同）：1920s 61.9,54.2,40.9／29.5,28.6,26.5；1930s 76.3,71.9,55.9／57.6,62.7,55.7；1950s 201.9,187.1,157.8／211.8,198.4,172.1；1960s 177.5,169.5,149.8／164.4,164.5,156.5 → 切机生效、机型正确。

### 6.2 八张新基线

| 机型 | 设备 | 基线文件 | 尺寸 | 文件大小 | 新 frame_left 均值（x0–0.33, y0.40–0.62） |
|---|---|---|---|---|---|
| 1920s | 平板 | `3578_1920s_gate_tablet.png` | 1600×2560 | 1,467,554 B | **55.1,51.3,44.5**（旧 57.9,53.1,45.6） |
| 1920s | 手机 | `3579_1920s_gate_phone.png` | 1224×2776 | 1,222,693 B | **63.4,58.2,53.9**（旧 65.1,59.4,54.5） |
| 1930s | 平板 | `1084_1930s_baseline30_tablet_v13b.png` | 1600×2560 | 1,400,734 B | **75.7,76.5,66.1**（旧 77.8,78.1,66.9） |
| 1930s | 手机 | `1017_1930s_baseline30_phone.png` | 1224×2776 | 1,157,255 B | **85.1,84.7,76.7**（旧 86.4,85.7,77.2） |
| 1950s | 平板 | `1085_1950s_baseline30_tablet_v13b.png` | 1600×2560 | 1,039,147 B | **208.1,194.9,169.1**（旧 208.3,194.8,168.6） |
| 1950s | 手机 | `1018_1950s_baseline30_phone.png` | 1224×2776 | 973,488 B | **208.9,194.1,170.9**（旧 208.9,194.0,170.5） |
| 1960s | 平板 | `1086_1960s_baseline30_tablet_v13b.png` | 1600×2560 | 1,158,705 B | **171.3,168.0,155.8**（旧 172.2,168.3,155.4） |
| 1960s | 手机 | `1019_1960s_baseline30_phone.png` | 1224×2776 | 965,181 B | **170.1,165.8,157.0**（旧 170.6,166.0,156.7） |

sha256（与对应 A 图逐对相同；完整清单 `baseline_sha256.txt`）：

```
3578 dc68669be4087a98d672580e0742f072502b713e728dca5779ad81070b4d47e6
3579 fa7fe0f7221193a61f4a464554306c73151681ceed456f3428dabf116d70bd7f
1084 cbdf44f93316ceeae6541ad286b03e42b2d0096751ad8878a47d094c072bfd5b
1017 8ad9f868980bb8f3fcc8453b846651efae92be6c1b22d56a92cbac9681986b76
1085 58951d6de7edb3bdcbdfe79448028c725db4e8c8be4b103254923108fd6c2044
1018 5bd4561fe51831c2573a54f64df17c974a2240df07ab26684ea069adbe20f69b
1086 85ae6d57383f29184ae3f963d701ca869e28bfbefd88d08a2809a34693723ffe
1019 ce19252d1d089a08014fa17dcf74d5a946d1aa9660f36947b030c583db6e4705
```

### 6.3 A/B 连拍与新基线复验

- A/B 八组（4137/4138、4139/4140、4141/4142、4143/4144、4145/4146、4147/4148、4149/4150、4151/4152）四区：keyboard／frame_left／frame_mid／frame_right 全部 **0.00%／max 0** → 8/8 PASS。
- 全图去状态栏：7 组 max 0；p1930 max 8、n>0=10601、n>30=0（JPEG 量化噪声，四区仍 max 0）。
- 新基线 vs 对应 B 帧：8/8 PASS，四区 0.00%／max 0。

### 6.4 vs 旧基线（本批改动量）

| 对比 | keyboard | frame_left | frame_mid | frame_right |
|---|---|---|---|---|
| t1920 | 0.00%／0 | **0.83%／51** | 0.00%／14 | 0.00%／5 |
| p1920 | 0.00%／0 | **0.13%／40** | **0.38%／42** | 0.00%／9 |
| t1930 | 0.00%／0 | **0.27%／45** | 0.00%／17 | 0.00%／7 |
| p1930 | 0.00%／0 | **0.09%／42** | **0.24%／44** | 0.00%／26 |
| t1950 | 0.00%／0 | 0.00%／11 | 0.00%／7 | 0.00%／5 |
| p1950 | 0.00%／0 | 0.00%／19 | 0.00%／12 | 0.00%／5 |
| t1960 | 0.00%／0 | 0.00%／19 | 0.00%／7 | 0.00%／6 |
| p1960 | 0.00%／0 | 0.00%／20 | 0.00%／16 | 0.00%／3 |

- keyboard 与 frame_right 八组全部 0.00%（max ≤26，均未达 30）。
- 暗机身（1920s／1930s）frame_left／frame_mid 的超阈像素来自**旧光池圆盘尾部退去**：旧池中心 (608,828)px、直径 1680px，覆盖到 y≈1668px，正好进入 frame 区上沿（y0.40≈1024px）；本批中心移到 (132,143) 后该区域回到无池状态。1950s／1960s 旧池尾部低于阈值，四区仍全 0.00%。
- 全图 >30 差异 0.554–8.641%，bbox 均在左上链子/光池区与状态栏，frame 区只在 y≤1139 的上沿（详见 `diff_localization.txt`）。

## 7. 缺口与限制（如实报缺）

1. **纸面收不到暖光（按任务书尺寸的几何结果）**：光池半径＝0.525×机器宽（手机 642px、平板 840px）；挂点到纸顶：手机 720px（完全够不到）、平板 559px（纸顶处 alpha≤10）。所以开/关纸面差为 0（平板逐像素 0，手机 JPEG ≤7），不是「暖色褪去」。关灯纸面均匀、无深色块成立。若希望纸面可见暖光，需要放大光池或把纸抬高/池中心下移——均超出本批「尺寸保持 1.05×机器宽」的约束，未擅改。
2. **可见最亮点被链座板遮挡**：几何中心严格在挂点，但挂点处正被链座板/吊环覆盖，像素上能看到的最亮点落在板边缘（平板 −29.9,+19.4vp；手机 −15.7,−0.6vp）。这是遮挡而非定位偏差。
3. **PaperPanel 的局部坐标存在 1.5vp 级既有偏移**：两层共用 Index 同一中心值，但 Carriage26 把机器坐标换算到纸局部时按 `paperAreaH+topBar−paperH` 计算，实际纸面板顶还差一个 1.5vp 纸顶阴影；dump 中两层光池 Image 中心相差约 4px（1.2vp）。此偏移在上一批已存在、肉眼不可见，本批未动 `Carriage26`（任务限定只改三处）。
4. **`lamp-glow-cool.png` 资产保留**：两处引用已删，`ASSET-MANIFEST.md` 仍登记该文件（未改资源清单）。如要清库可另行删除资产并更新清单。
5. **中间帧抓不到**：snapshot_display 单帧约 380–500ms，大于亮 80ms／灭 260ms 与收回 110–270ms 窗口；本批只用端点帧＋hilog 参数取证，渐变观感仍需用户目视/录屏。
6. **门图 A/B 的 p1930 非逐字节**：去状态栏 max 8、10,601 个像素有 ≤8 的 JPEG 量化差（n>30=0，四区 max 0）。其余 7 组去状态栏 max 0。
7. **切机流程用设置页回显导航 + 截图配色复核**：按 R6 陷阱教训，机器身份以 frame_right 配色签名核实（见 §6.1），未只信设置页回显；但设置页回显本轮与截图一致。
8. **音效未耳听**：拉链咔哒仍复用既有 `playChainClick()`，本批未改（「需用户实际参与」项）。
9. **未跑三折叠设备**：本批双机（平板＋手机）验真；折叠模拟器基线不在任务范围。

## 8. 复现与回滚

```powershell
$env:DEVECO_SDK_HOME='G:\DevEco Studio 26\DevEco Studio\sdk'
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
hdc -t 192.168.5.133:42355 install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc -t 2UCUT24724009680 install -r entry/build/default/outputs/default/entry-default-signed.hap
python tools/gate-compare.py docs/shots/3578_1920s_gate_tablet.png docs/shots/4142_lampfix_tablet_1920s_gate_b.png
# 其余 7 组同理；四区判据与阈值见 tools/gate-compare.py
```

- 拉到底取证：`uinput -T -m <球心x> <球心y> <球心x> <球心y+450..500> 5000`，手势期间另开 hdc `snapshot_display`。
- 回滚：`git revert` 本分支提交；或恢复 `lampCenterX/Y` 为 `machineWidth*0.38` / `chainBallYVp()+10yk`、恢复 Parts26 冷池图层、`CHAIN_LEN_VP` 回 170，并按 §5 仪式恢复旧门图基线。

## 9. 证据清单

截图（`docs/shots/`）：

| 号 | 文件 | 内容 |
|---|---|---|
| 4119／4120 | `*_lampfix_tablet/phone_on_empty.png` | 空纸、灯开（新光池） |
| 4121／4122 | `*_lampfix_tablet/phone_off_empty.png` | 空纸、灯关（无冷池） |
| 4125／4126 | `*_pull_cap_held.png` | 1950s 按住满行程（灯已翻转） |
| 4127–4130 | `*_after_release_a/b.png` | 1950s 松手 A/B（链区 max 0） |
| 4131／4132 | `*_persist_off.png` | 关灯冷启动后 |
| 4133／4134 | `*_typing_smoke.png` | Q 键入 |
| 4135／4136 | `*_back_home.png` | 系统返回主页 |
| 4137–4152 | `*_<machine>_gate_a/b.png` | 8 组门图 A/B 连拍 |
| 4153／4154 | `*_pull_cap_held_1930s.png` | 1930s 按住满行程复跑 |
| 4155–4158 | `*_after_release_a/b_1930s.png` | 1930s 松手 A/B（max 0） |

证据目录（`docs/evidence/audit/fix-lamp-topleft-shortchain/`）：

| 文件 | 内容 |
|---|---|
| `baseline_sha256.txt` | 8 张新基线与对应 A 图 sha256（逐对相同） |
| `four_region_means.txt/.json` | 8 张新/旧基线四区均值 |
| `gate_results.txt` | A/B 8 组、基线 vs B 8 组、旧 vs 新 8 组四区占比 |
| `gate_*_ab.json`／`gate_baseline_*_vs_b.json`／`gate_old_vs_new_*.json` | `tools/gate-compare.py` 原始输出 |
| `measurements.txt` | 暖池峰值/衰减、纸面均匀性、链长、拉程、静止、落盘、旧冷池对照 |
| `diff_localization.txt` | 旧 vs 新全图 >30 差异 bbox、A/B 全图静止统计 |
| `hilog_extract.txt` | 空纸几何、灯态、trigger/cap/recoil、回归 hilog 原文 |
