# REPORT：主题设置即时预览批（customize/theme-preview）

- 日期：2026-12-01
- 分支：`customize/theme-preview`（**不合 main**，等 Kit 复核）
- 基底：`origin/main` = `59e2dbe70573fbc5fd4adada1b4dc8e810ca0b6f`（开工前已核对 HEAD 完全一致）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\theme-preview`
- 用户原话（2026-12-01）：**主题里的所有设置项都要可以立即看到预览效果，或者可以看到零件实物图。**
- 范围：只改主题页 `CustomizePage.ets` 及它直接依赖的展示逻辑与预览缩略图生成脚本。
  **未动**：打字页渲染、导出、纸面渲染、机型模型、字体注册、`Index.ets`、`string.json`、基线图。
- 验真口径：执行端做活不自评；本报告供 Kit 按核查链 ①–⑤ 验真，验收以截图为准，hilog/dump 只作辅助。

---

## 1. 完成定义与结果一览

| 项 | 结果 |
|---|---|
| 交付 1：盘点 + 设计稿 | 见 §2／§3（六个设置项逐项盘点、素材清单、每缺口的设计形式） |
| 交付 2：预览实现 | 机器五行顶盖小样、标准件四件×全部变体实物缩略图、字体整句样例卡、纸张/色带保留原预览并补当帧选中；点按先改本地 `@State` 再回调 |
| 构建 | `assembleHap` **BUILD SUCCESSFUL**，signed HAP **140,737,953 B**，MD5 `77f3d02582e4ceee73f7a66311ca0e78` |
| 双机安装/冷启 | 平板 MLR-AL10、手机 ADA-AL00U 均 `install bundle successfully`，冷启正常 |
| 实拍 | 双机 **4502–4534**（30 张，编号连续区段内无旧批重号） |
| 门图 A/B | 平板 4530／4531、手机 4532／4533；vs 3578／3579 与 A/B 互比，**四区全部 0.00% / max 0** |
| 打字页增量 | 去掉顶部状态栏（y<120）后，平板/手机全图逐像素 **max 0**（无任何打字页像素变化） |
| 单测 | **179 / 170 / 9**，失败数与基线完全一致、**零新增**（基线版 `CustomizePage` 复跑 `customize-static` 同样 8 过 1 败，同一断言） |
| 基线 | **未替换**（3578／3579 原样保留） |

---

## 2. 交付 1：五标签预览现状盘点

盘点对象＝本批开工前的 `CustomizePage.ets`（标签页化之后的形态，见 4492／4497 旧图）。判定口径：
「即时」＝点按后本页当帧就能看到变化，不等 Index 回写 prop。

| 标签 | 设置项 | 批前预览形式 | 判定 | 缺口 |
|---|---|---|---|---|
| 机器 | 五机胶囊 | 纯文字胶囊（MACHINE_LABEL），无实物图；选中态读 `machineKind` prop | **缺口** | 看不到每台机的样子；选中态依赖回调回写 |
| 机器 | 动画模式四行 | 「写实／模拟」文字 Chip＋一行说明；`modeAt()` 读 `animModes` prop | **部分缺口** | 无任何静止动效预览；Chip 与说明等回调刷新 |
| 纸张 | 四纸卡 | 真实纸纹缩略图（`PaperSpec.textureRawfile`，74vp 高）＋纸名；金框读 `paperKind` prop | 有预览 | 纸纹是真实素材；但选中金框等回调 |
| 色带 | 三色胶囊 | 胶囊底色＝`RibbonSpec.inkColor`（#1a1a1a／#24407c／#a33327）＋「黑／蓝／红」；金框读 prop | 有预览 | 墨色真实；但选中金框等回调 |
| 字体 | 17 款列表 | 每行 1–2 字真实字体样例（`f.sample`＝Ag／永／回车），选中行三重标识 | 有预览 | 只有 1–2 字，看不到整句排版 |
| 字体 | 字号滑杆 | 数值回显（12–26），无视觉样例 | **缺口** | 拖动时看不到字号效果 |
| 标准件 | 四件变体 | 纯文字 chip（rounded-rect／round 等），无任何图 | **缺口** | 看不到零件实物，也看不到变体差异 |

### 2.1 可复用素材清点

| 素材 | 仓位 | 规格/事实 | 本批用途 |
|---|---|---|---|
| 顶盖烘焙图 | `rawfile/ui-parts/topcover-{panel,dial,odometer,nameplate}-<slug>-v1.png` | 5 机 × 4 件，均 2448×813 透明底；与 `TopCover26` 运行期同素材同槽位 | 合成每机「顶盖小样」（panel→dial→odometer→nameplate） |
| 纸纹 | `rawfile/paper/*.jpg`（经 `PaperSpec.textureRawfile`） | 信纸／稿纸／明信片／便签 | 纸张四卡沿用（原预览） |
| 字体样例渲染 | `rawfile/font/*.ttf`＋`FONTS[].familyName` | 17 款已注册字体 | 运行时 `Text` 整句样例（非图片） |
| 色带墨色 | `RIBBONS[].inkColor` | 黑 #1a1a1a／蓝 #24407c／红 #a33327 | 色带三胶囊沿用（原预览） |
| 键帽面（设计契约渲染） | `tools/contract-assets/ui-parts/keycap-face(-round)-<slug>.png` | 4 机 ×2 帽形；W4 清零引用时移出 HAP，只作契约样张 | 键帽帽形缩略图 |
| 字篮扇（历史运行素材） | `git f79227c:entry/.../ui-parts/basket-fan(-metal)-<slug>.png` | 4 机 ×2 风格；批 27 曾真实接入运行期，W4 移出 HAP | 字篮风格缩略图 |
| 旋钮面 | `rawfile/ui-parts/knob-metal.png`／`knob-matteblack.png` | 1370×1373／1172×1192 透明底，当前运行素材 | 旋钮面缩略图 |
| 机身颗粒 | `rawfile/ui-parts/tile-<slug>-base.png` | 256×256，当前构建的机身 base 贴片（真实材质） | 机身配色缩略图（叠左上高光/右下压暗） |

### 2.2 缩略图生成脚本

新增 `tools/make-theme-preview-assets.py`：**只做缩放/合成/压缩，不画纯色占位**。产物 27 张
（`rawfile/theme-preview/`，全部 JPEG，深底 `#241c16` 与换装页卡片同色）：

- `topcover-<slug>.jpg` ×5（816×271，panel+dial+odometer+nameplate 合成）
- `keygrid-<variant>-<slug>.jpg` ×8（264×264，rounded-rect／round × 4 机）
- `basket-<variant>-<slug>.jpg` ×8（336×200，flat-line／metal-gradient × 4 机）
- `knob-<variant>.jpg` ×2（248×248）
- `body-<slug>.jpg` ×4（320×160，机身颗粒＋左上顶光）

素材来源可选本地缓存 `tools/theme-preview-src/`，缺失时用 `git show f79227c:...` 从历史取字篮扇。
脚本 `--check` 只校验素材齐全，可重复执行、输出确定（无随机数）。

---

## 3. 交付 1：设计稿（每个缺口的预览形式）

口径：能即时生效的用「选中即变」实况小样；不能即时生效的用零件实物缩略图。

| 缺口 | 预览形式 | 放在哪里 / 多大 | 点后如何变 |
|---|---|---|---|
| 机器 | 每机一张**顶盖小样**（真实烘焙素材合成，不是色块） | 机器标签五行；缩略图 112×38vp（3.01:1），行高 52vp＋6vp 间距，行内：图＋机型短名＋全名＋勾选 | 点行→本地 `machineSel` 立即改：金框 2vp＋深底 `#2e2620`＋勾选**当帧**移到新行；随后回调 `onPickMachine` 换整机。切机后标准件缩略图与字体样例跟当前机走 |
| 动画模式 | 模式 Chip＋说明文字（无静止动效预览，见 §7 限制 3） | 原四行结构不变 | 点「写实／模拟」→本地 `animSel` 立即改：金底 Chip 与下方说明**当帧**切换；再回调落盘 |
| 纸张 | 保留原纸纹卡（真实纸纹 74vp 高）＋选中勾选徽章 | 四张纸卡一行，卡高 120vp | 点卡→本地 `paperSel` 立即改：金框＋右上 22vp 金底勾选**当帧**移动；再回调换纸 |
| 色带 | 保留原墨色胶囊（底色＝inkColor） | 三枚胶囊，高 48vp | 点胶囊→本地 `ribbonSel` 立即改：金框**当帧**移动；再回调换墨色 |
| 字体（字号） | **整句样例卡**：纸色卡片＋深色墨字，字体＝当前选中族，字号＝滑杆值 | 字体标签固定区（Scroll 之外，滑杆下方）；卡片宽＝页宽−28vp，内边距 16/12vp，圆角 10，纸色 `#efe6d2`；行高＝字号×30/17（与纸面同口径） | 拖动滑杆→`onSlideLive` 同步 `sizeValue`，样例字号**当帧**变；点字体行→`fontSel` 立即改，样例字族**当帧**变；卡头同时显示「族名 · Nvp」 |
| 标准件 | 四件**每变体一张实物缩略图卡**（全部常显） | 每件一行；卡 104×88vp（图区 104×58vp，Contain；标签 10vp）；键帽/字篮缩略图跟当前机（2020s→1920s，见 §7），旋钮/机身配色与机型无关 | 点卡→本地 `partSel` 立即改：金底＋金框**当帧**移动；再回调写 store |

字体样例句：`The quick brown fox jumps over the lazy dog.` ＋ `回车打字机，永字八法。`（英文全字母句＋中文，覆盖英文/中文两组字形）。

---

## 4. 交付 2：实现与代码改动

### 4.1 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/CustomizePage.ets` | 五标签全部补本地选中态（`machineSel／paperSel／ribbonSel／fontSel／animSel／sizeValue／partSel`）并在 `@Watch` 里跟 prop 同步；机器标签改五行顶盖小样；标准件改缩略图卡；字体标签新增固定整句样例卡；纸张/色带补勾选与当帧金框；四个短标签内容套 `Scroll` 并 `.align(Alignment.Top)`（修 Scroll 默认垂直居中导致内容悬空） |
| `entry/src/main/resources/rawfile/theme-preview/*.jpg` | 新增 27 张预览缩略图（由下方脚本生成） |
| `tools/make-theme-preview-assets.py` | 缩略图生成器（合成/缩放/压缩；确定性） |
| `tools/_theme_preview_dev.py` | 本批双机取证小工具（导航/dump/点按/截图，与既有 `_theme_tabs_dev.py` 同口径） |
| `tools/_theme_preview_shots.py` | 本批双机实拍+门图脚本（可重复执行） |

`Index.ets` **零改动**：机器/纸张/色带/字体/字号的回调签名全部沿用；标准件 `onPickPart` 沿用第 27 批链路。

### 4.2 「预览当帧就变」的实现口径

所有六个设置项都遵循同一顺序：

1. 点按回调里**先改本页 `@State`**（新数组引用或新字符串）；
2. 渲染表达式（选中态、缩略图/样例卡、说明文字）只读本页 `@State`，不读非响应式 store；
3. 之后再调 Index 回调落盘/换装。

因此预览不依赖 Index 的 prop 回写；`@Prop @Watch` 只用于「外部改变」（切机、字体管理页应用字体、顶部色带拨盘等）时反向同步本页状态。
字号样例额外走 `onSlideLive`（拖动过程中每帧刷新），落盘仍走 `onSlide`（松手时）。

### 4.3 切机后各标签跟当前机

- 机器：`@Watch machineKind` → `machineSel`＋`refreshPartSel()`；
- 标准件：键帽/字篮缩略图路径按 `machineSel` 的 slug 取图，`ForEach` key 内含 slug，切机即重建；
- 字体：`fontKind`／`fontSize` 都是每机偏好，`@Watch` 同步 `fontSel`／`sizeValue`；
- 实测：4513 切 1950s → 4514 标准件缩略图变奶油色 1950s 件；4515 字体样例回到该机默认 CourierPrime 20（1930s 上的 SpecialElite 26 不串机）。

---

## 5. 交付 2：构建、安装与双机实拍

### 5.1 构建

```
DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
→ BUILD SUCCESSFUL in 18 s 296 ms（0 ERROR；警告均为既有 deprecated／2in1／重复 id）
```

- 产物 `entry-default-signed.hap` **140,737,953 B**，MD5 `77f3d02582e4ceee73f7a66311ca0e78`（较批前 140,282,157 B 增加 455,796 B＝27 张缩略图）。
- `unzip -l` 确认 27 个 `resources/rawfile/theme-preview/*.jpg` 全部打入 HAP。
- 双机 `install -r` 均 `install bundle successfully`；`aa force-stop` → `aa start -a EntryAbility` 冷启正常。

### 5.2 截图清单（均在 `docs/shots/`，全部为最终构建实拍）

| # | 设备 | 内容 |
|---|---|---|
| 4502 | 平板 | 机器标签默认（1920s 选中，五机顶盖小样） |
| 4503 | 平板 | 点 1930s：金框/勾选移到 1930s，1920s 立即取消 |
| 4504 | 平板 | 标准件（1930s；键帽/字篮缩略图是 1930s 件，四件全部变体可见） |
| 4505 | 平板 | 点 round：round 卡金底，rounded-rect 立即取消 |
| 4506 | 平板 | 字体默认（1930s CourierPrime 20，整句样例卡） |
| 4507 | 平板 | 点 SpecialElite：样例字族与选中行当帧变 |
| 4508 | 平板 | 字号拖到 26：样例放大、卡头 26vp、纸面字号同步 |
| 4509 | 平板 | 纸张默认（信纸金框＋勾选） |
| 4510 | 平板 | 点稿纸：金框/勾选移到稿纸 |
| 4511 | 平板 | 色带默认（黑） |
| 4512 | 平板 | 点蓝：金框移到蓝胶囊 |
| 4513 | 平板 | 切 1950s：机器行选中移动 |
| 4514 | 平板 | 标准件跟 1950s：键帽/字篮缩略图变 1950s，机身配色默认 1950s-cream |
| 4515 | 平板 | 字体跟 1950s：样例回到 CourierPrime 20（不串 1930s 的 SpecialElite 26） |
| 4516 | 平板 | 回打字页：整机已换 1950s（换装即时生效） |
| 4520 | 手机 | 机器默认（1920s） |
| 4521 | 手机 | 标准件（1920s，四件缩略图） |
| 4522 | 手机 | 字体默认（CourierPrime 20） |
| 4523 | 手机 | 点 SpecialElite：样例当帧变 |
| 4524 | 手机 | 字号 26：样例放大 |
| 4525 | 手机 | 纸张默认 |
| 4526 | 手机 | 点便签：金框/勾选移动 |
| 4527 | 手机 | 点红：色带金框移动 |
| 4528 | 手机 | 切 1960s |
| 4529 | 手机 | 标准件跟 1960s：键帽/字篮缩略图变银白 1960s |
| 4534 | 手机 | 标准件下滑：机身配色四张卡（含 1950s-cream／1960s-lightgrey）全部可见 |
| 4530/4531 | 平板 | 门图 A/B |
| 4532/4533 | 手机 | 门图 A/B |

点按均有 hilog 佐证（`customize machine/font/ribbon/paper`、`part variant`、`fontSize apply`），完整时间线见 §6 的脚本输出与 `docs/evidence/audit/customize-theme-preview-gate.txt`。

### 5.3 预览确实变化的像素证据

`docs/evidence/audit/customize-theme-preview-pixels.txt`（阈值 30，按最终截图内容带取区）：

| 点按 | 区域 | 超阈占比 | max |
|---|---|---|---|
| 机器 1920s→1930s | y560–1250 | 3.4% | 255 |
| 标准件 rounded-rect→round | y600–900 | 14.5% | 241 |
| 字体 CourierPrime→SpecialElite | 样例卡 y600–900 | 3.7% | 251 |
| 字号 20→26 | 样例卡 y560–1150 | 14.4% | 252 |
| 纸张 信纸→稿纸 | 纸卡 y850–1100 | 2.3% | 239 |
| 色带 黑→蓝 | 胶囊 y600–780 | 3.7% | 194 |

缩略图真实性（非纯色块）：键帽两变体 pairΔ 49.5、字篮 47.1、旋钮 102.6、机身配色 12.0–128.3；
机器顶盖五机两两 Δ 11.7–91.4。亮度标准差说明卡片内有真实纹理/明暗，不是单色填充。

---

## 6. 交付 3：门图 A/B 与增量差异

**门图前置**（双机，`bm clean -n com.dlzz.carriagereturn -d` 后冷启→跳过引导→开始打字）：

- App 前台停在打字机页；1920s；空纸；默认 Courier Prime；字号未覆盖；拉链灯开（默认）。
- hilog `MainScreen: parts`：平板 `fs=16.21 lh=28.6 paperTop=295.6 paperBox=109.6`；
  手机 `fs=11.89 lh=21.0 paperTop=124.9 paperBox=87.0`——与 AGENTS 基线标定一致。
- 连拍 A/B 间隔 1.2s：平板 4530／4531，手机 4532／4533。

| 比对 | keyboard | frame_left | frame_mid | frame_right | 结论 |
|---|---|---|---|---|---|
| 平板 4530 vs 4531 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | PASS |
| 平板 3578 vs 4530 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | PASS |
| 平板 3578 vs 4531 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | PASS |
| 手机 4532 vs 4533 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | PASS |
| 手机 3579 vs 4532 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | PASS |
| 手机 3579 vs 4533 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | 0.00% / max0 | PASS |

**全图逐像素（去掉顶部状态栏 y<120）**：平板/手机、基线 vs A、A vs B 四组全部 **max 0、>0 像素 0 个**。
状态栏内有时钟与通知图标（平板 max 236／44、手机 max 141／41），属系统 UI，按既有口径排除。
结论：本批改动只落在主题页，打字页静止像素零变化。

完整 gate-compare 输出：`docs/evidence/audit/customize-theme-preview-gate.txt`。
基线 **未替换**：3578／3579 原样保留，等 Kit 按 §5 仪式决定。

---

## 7. 交付 3：单测

```
node --experimental-strip-types --test --test-reporter=tap tools/tests/*.mjs
→ # tests 179 / # pass 170 / # fail 9
```

- 与开工前基线（179／170／9）完全一致，**零新增失败**；完整 TAP 日志 `docs/evidence/audit/customize-theme-preview-tests.txt`。
- 9 项失败中 8 项在**本批完全未改的文件**上（`arch-single-drive-p20`、`frame-clock-p17`、`gpu-crash-fix`、
  `knob-static`、`SettingsPage`、`anchorId`、`customize-core` 两项）。
- 第 9 项 `customize-static` 的「CustomizePage：两个入口行…」用**基线版 `CustomizePage.ets`（HEAD 59e2dbe）**
  单独复跑：同样 8 过 1 败、同一断言（`@Prop fontSize: number = 0` 正则，实际声明带 `@Watch`，批前已失败）。
  复跑后已还原本批文件（MD5 一致），记录见测试日志。

---

## 8. 已知限制与说明（必须如实上报）

1. **标准件四件变体当前没有接入打字页渲染（既有缺口，非本批引入）**。
   逐项核对（grep 全仓）：
   - `key-grid`：`Index.capShape()` 传给 `KeyGrid` 的 `@Prop capShape`，但 `KeyGrid.ets` **从未读取**该 prop；
   - `basket`：`CustomizeStore.partVariant('basket', …)` 在全仓**无读取点**；TopCover26 重构替掉字篮扇后，原 `basket-fan` 资产已在 W4 移出 HAP；
   - `knob`：`Index.knobRawfile()` 有定义但**无调用**；
   - `body-panel`：`Index.machineBodyColor()`／`bodySlugOfVariant` 有定义但**无调用**。
   因此本批在「不动打字页」的范围内，按任务书要求交付的是**每变体的真实渲染缩略图**（键帽设计契约样张、
   字篮历史运行素材、旋钮/机身当前运行素材），点选仍按原链路写 store；**打字页不会随这四件变体变化**。
   要让选择真正改变整机外观，需要后续批次改 `Index`/`KeyGrid`/`TopCover26`（本批任务书明确禁止）。
2. **2020s 的键帽/字篮缩略图回落 1920s**：这两件 2020s 从未出过独立变体素材（批 74 定 2020s 几何与色板同 1920s），
   故 `keygrid-*`／`basket-*` 在 2020s 机上显示 1920s 件；顶盖小样有 2020s 独立素材，不回落。
3. **动画模式无静止动效预览**：写实/模拟的差异只在换行时出现，静止图无法表达；本批做到的是模式 Chip 与说明
   当帧切换（本地 `animSel`），真实运动仍需回打字页换行观察（4516 证明换机/换装链路正常，但不构成本项动效验收）。
4. **字体样例的中文回落**：英文打字机字体（如 SpecialElite）不含 CJK，样例里的中文由系统字体回落显示；
   纸面实际渲染同样走该族名，行为一致，不是本批新增问题。
5. **Scroll 默认垂直居中**：首轮构建发现四个短标签内容在 Scroll 里被垂直居中（内容悬空），已用 `.align(Alignment.Top)` 修正；
   首轮截图（同编号）全部作废重拍，最终证据均为修正后构建。
6. 门图全图比对排除顶部状态栏（y<120）：状态栏是系统 UI，含时钟/通知，按既有口径不计；四区门图不含状态栏。
7. HAP 体积增加 455,796 B（27 张 JPEG）；缩略图源素材仍留在 `tools/contract-assets` 与 git 历史，不进 HAP。

---

## 9. 推送回执

- 分支：`customize/theme-preview`（不合 main，等 Kit 复核）。
- `git push origin customize/theme-preview` 与 `gh api` 远端 HEAD 核对：见
  `docs/evidence/audit/customize-theme-preview-push-receipt.txt`。
- 基线未替换。
