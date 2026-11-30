# REPORT：顶盖按机型换色批（topcover/recolor-per-model）

- 日期：2026-11-30
- 分支：`topcover/recolor-per-model`
- 基底：`origin/main` = `00f7b7e`（顶盖去 V 叉终版推送回执）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\topcover-recolor`
- 任务：中央区**拨片、计数器框、铭牌、滚花轮**按机型主色换色；面板已跟机型 token；
  结构与尺寸不动；红线色带与去叉状态按 main `00f7b7e` 保持不动；**不合 main**，推远端分支等复核。
- 验真口径：执行端不自评；本报告供 Kit 按核查链 ①–⑤ 验真，合 main 由 Kit 做。
  验收以截图为准（AGENTS「识屏验收铁律」），hilog/dump/脚本日志只作辅助。

---

## 1. 目标与完成定义

1. 五机型四件硬件按机型主色换色：
   - 1920s 近黑面板配**黄铜**；1930s 深绿灰配**深灰钢**；1950s 暖奶油配**奶油黄铜**；
     1960s 浅灰配**浅银**；2020s 薄荷绿配**薄荷银**。
2. 计数器分机型：1920s 黄铜框黑轮米白字；1930s 深灰钢框黑轮白字；
   1950s 奶油黄铜框奶油轮深棕字；1960s 浅灰框白轮黑字；2020s 薄荷银框白轮深灰字。
3. 2020s 计数器下方无圆盘，下方为平整薄荷绿面板。
4. PNG 路径烘焙 50 张：面板 10 张已有；拨片/计数器/铭牌/滚花轮各 5 机型 × 2 画幅 = 40 张新。
5. 红线色带与去叉状态保持 main 00f7b7e 不动。
6. 双机实拍 + 像素验收 + 效果图逐机型取色核对；门图中间态；单测 179/170/9 零新增；
   报告 + 推远端 + gh api 确认远端 HEAD。

完成情况：资产 50 张 / 1,848,324 B；双机五机型实拍 4340–4351；每机像素验收
**37 PASS / 0 FAIL**；A/B 四区 **0.00%**；单测 **179/170/9（零新增）**；构建成功；
HAP **140,036,915 B**；已推远端并核对 HEAD（见 §10）。

---

## 2. 交付范围

| 文件 | 类型 | 改动 |
|---|---|---|
| `entry/src/main/ets/components/type26/TopCover26.ets` | 改 | 新增 `MetalStyle`/`METAL_STYLES` 与 `metalStyle()`；四个子组件加 `machine` prop 并由 TopCover26 透传；四件 rawfile 改分机型路径；滑块渐变、铭牌两行文字、计数器数字改用分机型色 |
| `entry/src/main/ets/pages/Index.ets` | 改 | `KnurlWheel26` 补 `machine: this.machineKind`（1 行） |
| `entry/src/main/resources/rawfile/ui-parts/topcover-<part>-<机>-v1(-wide).png` | 新 ×40 | 拨片/计数器/铭牌/滚花轮 × 5 机型 × 2 画幅 |
| `entry/src/main/resources/rawfile/ui-parts/topcover-{dial,odometer,nameplate,wheel}-v1(-wide).png` | 删 ×8 | 旧共享硬件 PNG（代码已无引用） |
| `tools/make-topcover-assets.py` | 改 | 四件渲染参数化（金属三档 + 轮窗方案）；40 个新 job；`--install`/`--check-dir`；小尺寸拉丝防越界 |
| `tools/_topcover_recolor_shots.py` | 新 | 双机五机型实拍 + A/B + state/hilog 落盘 |
| `tools/_topcover_recolor_px.py` | 新 | 双机像素验收（每机 37 项） |
| `tools/_topcover_recolor_refcheck.py` | 新 | 效果图逐机型取色核对 |
| `docs/shots/4340–4351_*` | 新 ×12 | 平板/手机五机型（1920s 各 A/B） |
| `docs/evidence/audit/topcover-recolor-*` | 新 | 状态、日志、像素、效果图核对、门图、单测、资产检查 |
| `topcover-recolor-progress.md` | 新 | 四阶段账本 |

**未改动**：面板 PNG（10 张）、红线色带段代码与几何、凹槽几何、四件位置/尺寸、
`KeyGrid/KeyboardPanel`、`FunctionCaps26`、`AudioService`、`PullChain26`/`LampField`、
`Stage26`、`AGENTS.md`、`ngf_framework/`、main。

代码差异（00f7b7e..HEAD）：`TopCover26.ets` +67/−16、`Index.ets` +1、`make-topcover-assets.py` +230/−125；
其余为资产/证据新增。四件的位置常量（`DIAL_*`、`ODO_*`、`PLATE_*`、`WHEEL_*`、`CANVAS_ASPECT_*`）
**一个字未动**。

---

## 3. 实现路径与色板

### 3.1 路径决策：按机型烘焙 PNG 变体（非代码 token 换色）

- 面板本来就是分机型烘焙拉丝金属；四件若用代码渐变重画，无法复刻同一套拉丝/云纹/高光，
  接缝会露代差；本仓另有 radial/blur 真机出黄块前科（`PullChain26` 注释、批 40）。
- 因此：**静态底按机型烘焙 40 张 PNG，动态层仍代码驱动**（滑块位移、计数器滚动、铭牌刻字、
  轮滚动位移）；代码只负责按机型选图 + 设置滑块渐变色/文字色。
- 与任务书「PNG 路径烘焙 50 张」一致：10 面板 + 40 硬件。

### 3.2 色板（素材源 `tools/materials-src` 中位色）

| 机型 | 面板（不动） | 主金属 | 拨片框/滑块 | 计数器框 | 铭牌 | 滚花轮 | 计数器窗 |
|---|---|---|---|---|---|---|---|
| 1920s | 近黑 `#1e1c1a` | 黄铜 (186,151,72) | 黄铜 | 黄铜 | 黄铜 | 黄铜 | 黑轮 / 米白字 `#e9e6dc` |
| 1930s | 深绿灰 `#3a4038` | 深灰钢 (70,74,77) | 深灰钢 | 深灰钢 | 深灰钢 | 深灰钢 | 黑轮 / 白字 `#f4f4f2` |
| 1950s | 暖奶油 `#d8cbb0` | 奶油黄铜 (228,207,155) | 奶油黄铜 | 奶油黄铜 | 奶油黄铜 | 奶油黄铜 | 奶油轮 / 深棕字 `#4a3720` |
| 1960s | 浅灰 `#a8a8a0` | 浅银 (206,206,206) | 浅银 | 浅银 | 浅银 | 浅银 | 白轮 / 黑字 `#17181a` |
| 2020s | 薄荷绿 `#adc4b8` | 薄荷银 (191,206,198) | 薄荷银 | 薄荷银 | 薄荷银 | 薄荷银 | 白轮 / 深灰字 `#333b37` |

- 铭牌字色：1920s `#241a0c`；1930s `#e8ecea`；1950s `#4a3720`；1960s `#23252a`；2020s `#28332e`。
- 轮窗：黑轮机型保持纯黑窗；奶油/白轮机型在窗内烘焙轮带底 + 3 道轮间隔缝 + 柱面明暗，
  数字仍由代码 `Text` 滚动（几何不变）。
- 2020s 计数器下方：实现只有矩形框 + 窗，无圆盘/背板；面板在计数器下方为平整薄荷绿。

### 3.3 效果图 vs 任务文字的差异（已由用户 2026-11-30 消息确认）

用户明确：**1920s 金属件按任务书做黄铜；效果图 1920s 呈银色是生图偏差，不要照抄；
其他机型仍按任务书与效果图一致的部分做。** 本批按此执行：

| 项 | 效果图 | 本批（文字口径） | 实拍（平板） |
|---|---|---|---|
| 1920s 拨片框 | (175,179,184) 银 | 黄铜 | (184,149,72) |
| 1920s 计数器框 | (183,186,191) 银 | 黄铜 | (182,146,68) |
| 1920s 铭牌 | (196,199,204) 银 | 黄铜 | (191,156,76) |
| 1920s 滚花轮 | (64,68,72) 暗钢 | 黄铜 | (196,162,88) |
| 2020s 计数器窗 | 黑窗白字 | 白轮深灰字 | 窗 p75 (231,237,232) / 字 `#333b37` |
| 1960s 滚花轮 | (68,72,76) 暗钢 | 浅银 | (209,209,209) |
| 1950s 铭牌 | (168,139,81) 深黄铜 | 奶油黄铜 | (224,204,154) |
| 2020s 滚花轮 | (144,176,169) 偏深薄荷 | 薄荷银 | (190,205,198) |

其余与文字一致的效果图部位逐项取色核对通过（`topcover-recolor-refcheck.txt`）：
1930s 五项 maxdiff 0–21；1950s 框/窗/拨片框 10–27；1960s 铭牌/框/窗/拨片框 18–45；
2020s 铭牌/框/拨片框 11–24。

---

## 4. 资产

| 组 | 张数 | 合计字节 | 单张范围 |
|---|---|---|---|
| 面板（未重烘焙） | 10 | 1,021,330 | 89,615–109,632 |
| 拨片/计数器/铭牌/滚花轮（新） | 40 | 826,994 | 13,113–32,820 |
| **合计** | **50** | **1,848,324** | — |

- 生成：`python -I tools/make-topcover-assets.py --stage 2 --install`；
  验收：`python -I tools/make-topcover-assets.py --check` → `topcover-recolor-assets-check.txt`
  （50 张全量，关键区均值 + outside 透明区 (0,0,0,0)）。
- 几何沿用旧共享件（只参数化颜色）：四件矩形/圆角/alpha 形状、滚花轮肋纹周期、计数器窗内缩
  均不变；新增 40 张与旧 8 张同画布尺寸（2448×813 / 3200×692；轮 2448×452 / 3200×318）。
- 预算：总增量 +687,317 B（设计稿旧口径总资产 ≤2MB；本批 1.85MB），单张 ≤32,820 B。

---

## 5. 双机验收（平板 MLR-AL10 / 手机 Nova ADA-AL00U）

### 5.1 实拍与状态

空纸、灯开、引导关闭；每机切换后 dump + hilog 确认面板资产：

| 设备 | 1920s | 1930s | 1950s | 1960s | 2020s |
|---|---|---|---|---|---|
| 平板 | 4340(A)/4341(B) | 4342 | 4343 | 4344 | 4345 |
| 手机 | 4346(A)/4347(B) | 4348 | 4349 | 4350 | 4351 |

hilog 逐机：`TopCover26: cover geom ... panel=ui-parts/topcover-panel-<机>-v1(-wide).png`
（state JSON `coverLog` 已落盘）。

### 5.2 像素验收（每机 37 PASS / 0 FAIL）

`python -I tools/_topcover_recolor_px.py all` → `topcover-recolor-pixels-<dev>.txt`

平板逐机实拍取样（中位 RGB；窗为 p75）：

| 机型 | 拨片框 | 拨片滑块 | 计数器框 | 计数器窗 | 铭牌 | 滚花轮 |
|---|---|---|---|---|---|---|
| 1920s | (184,149,72) | (202,167,96) | (182,146,68) | (10,10,12) | (191,156,76) | (196,162,88) |
| 1930s | (69,73,76) | (121,130,129) | (70,75,78) | (10,10,12) | (77,82,85) | (83,88,91) |
| 1950s | (221,201,151) | (227,206,154) | (217,200,148) | (234,222,179) | (224,204,154) | (225,208,161) |
| 1960s | (204,204,204) | (204,209,215) | (202,202,202) | (227,227,223) | (218,218,218) | (209,209,209) |
| 2020s | (186,201,194) | (192,216,203) | (185,201,194) | (231,237,232) | (198,213,206) | (190,205,198) |

- 每项 vs 同机型 PNG 同分数点位（滑块 vs 代码三点渐变均值）：maxdiff ≤14（平板滑块 13、
  手机 ≤14；其余 ≤8），全部 PASS。
- 五机型横向不同：拨片框 152/151、计数器框 147/151、铭牌 147/149、滚花轮 142/143、
  计数器窗 227/222（平板/手机 max 通道）→ 五台确实各不相同。
- 2020s 计数器下方平整薄荷绿：屏幕 (174,198,185) vs 面板 PNG (174,197,185)，maxdiff 1（平板）；
  手机 (173,197,184) vs (171,194,182)，maxdiff 3 → 无圆盘/背板。
- 红线色带/凹槽/面板未动：1920s 顶盖 y0–0.13H vs 去 V 叉批 4326/4330 逐像素：
  平板 mean 0.130 / max 31 / 超阈 0.0028%（2 px，JPEG 高对比边噪声）；
  手机 mean 0.018 / max 11 / 0.0000% → PASS。

---

## 6. 门图中间态

`topcover-recolor-gate.txt`：

| 设备 | A/B | keyboard | frame_left | frame_mid | frame_right | 结论 |
|---|---|---|---|---|---|---|
| 平板 | 4340 vs 4341 | 0.00%/max0 | 0.00%/max0 | 0.00%/max0 | 0.00%/max0 | **PASS** |
| 手机 | 4346 vs 4347 | 0.00%/max0 | 0.00%/max0 | 0.00%/max0 | 0.00%/max0 | **PASS** |

- **本批不重拍基线**（任务：门图中间态）；A/B 四区全 0.00% 即静止。
- 与现行 1920s 基线（3578/3579）比对仅作差异定位：
  平板 keyboard 0.00% PASS，frame 三区 8.14/28.31/5.98%（换色合法差异）；
  手机 keyboard 0.18%（2176 px，bbox x257–311 / y1721–1761，**完全落在滚花轮槽 x248–321 内**，
  键盘本体 0 px），frame 三区 12.49/41.51/11.98%。差异全部定位到顶盖四件换色。

---

## 7. 单测

`node --experimental-strip-types --test tools/tests/*.mjs` → `topcover-recolor-tests.txt`：

- **179 tests / 170 pass / 9 fail**，与基线 179/170/9 完全一致；
- 9 个失败项与既有基线逐条同名（arch-single-drive-p20、frame-clock-p17、gpu-crash-fix、
  knob-static、customize 字号×2、CustomizePage、stats-static 每日目标、guide-keys anchorId）
  → **零新增失败**。

---

## 8. 构建与体积

| 项 | 结果 |
|---|---|
| 构建 | `hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap` → **BUILD SUCCESSFUL**，0 ERROR |
| 警告 | 均为既有（2in1 API、`create` deprecated、`document_view__body` 重复 id），本批未新增 |
| HAP | **140,036,915 B**（上一批 139,338,795 → **+698,120 B**） |
| 安装 | 平板 `192.168.5.133:42355`、手机 `2UCUT24724009680` 均安装成功并冷启取证 |

复现前置：本工作树首次构建需 `ohpm install --all`（否则 `ngf_framework` 解析失败）；
`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`。

---

## 9. 已知缺口与注意事项

1. **效果图 1920s 银色为生图偏差**：已按用户 2026-11-30 消息改为黄铜，不照抄效果图。
2. **不重拍门图基线**：本批任务只要求中间态；基线更新按 AGENTS §5 仪式需批准人确认，
   本分支不合 main，留待合入前由 Kit 决定是否重拍。
3. 1950s 铭牌（奶油黄铜）比效果图的深黄铜浅、2020s 滚花轮（薄荷银）比效果图偏深薄荷浅、
   1960s 滚花轮按文字做浅银而效果图为暗钢——均按任务文字与素材源执行，refcheck 已标注。
4. 文字类颜色（铭牌两行、计数器数字）以代码色板 + 截图目视验收，未逐像素取字形内部颜色；
   像素验收取的是底材/滑块/窗内背景。
5. 手机 vs 基线 keyboard 0.18% 已定位为滚花轮槽底段（轮换黄铜），不是键盘本体。
6. `tools/materials-src/` 与 `tools/effect-refs/` 为任务提供的源素材，保留未提交（不进分支）；
   本报告与 refcheck 脚本按相对路径引用。
7. 本工作树为 Windows git worktree；构建生成的 `ngf_framework/BuildProfile.ets` 行尾变化已还原，
   未带入提交。

---

## 10. 推送与远端核对

- 推送：`git push -u origin topcover/recolor-per-model` → 新分支创建成功。
- 首次推送后 `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/topcover/recolor-per-model`：
  远端 `object.sha` = `d20f3dcc29cc830042b0f36136809cf8fa7ed35a`，与当时本地 HEAD 一致（**MATCH**）。
- 本回执提交推送后再次 `gh api` 复核：远端 HEAD 与本回执提交（本地 HEAD）一致（**MATCH**）。
- **未合 main**，等复核。

---

## 11. 复现命令

```bash
# 资产（脚本输出 tools/assets，--install 同步到 rawfile）
python -I tools/make-topcover-assets.py --stage 2 --install
python -I tools/make-topcover-assets.py --check

# 构建
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap

# 双机实拍（bm clean 冷启 → 空纸 → 五机型切换；1920s 含 A/B）
python -I tools/_topcover_recolor_shots.py tablet 4340
python -I tools/_topcover_recolor_shots.py phone  4346

# 像素 / 效果图核对 / 门图 / 单测
python -I tools/_topcover_recolor_px.py all
python -I tools/_topcover_recolor_refcheck.py
python tools/gate-compare.py docs/shots/4340_topcover_recolor_1920s_tablet_a.png docs/shots/4341_topcover_recolor_1920s_tablet_b.png
python tools/gate-compare.py docs/shots/4346_topcover_recolor_1920s_phone_a.png docs/shots/4347_topcover_recolor_1920s_phone_b.png
node --experimental-strip-types --test tools/tests/*.mjs
```

## 附：本批提交

- `d9edb29` 阶段 1：路径定案 + 现状量测
- `92b7714` 阶段 2：40 张分机型 PNG + 四件换色 + 双机实拍/像素
- `e4bf63b` 阶段 3：门图中间态 + 单测
- 本报告与推送回执：见后续提交
