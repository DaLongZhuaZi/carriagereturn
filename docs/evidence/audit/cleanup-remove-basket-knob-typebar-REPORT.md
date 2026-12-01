# 清理批 REPORT：字篮／旋钮／字杆三件彻底删除

- 分支：`cleanup/remove-basket-knob-typebar`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\cleanup-parts`）
- 基底：`origin/main` `7e0fca758945f111ed5f36d503e8a89a3be5e0e8`（已核对）
- 日期：2026-12-01
- 环境：DevEco 26（`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）；平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`
- 盘点明细（逐文件行号）：`docs/evidence/audit/cleanup-remove-basket-knob-typebar-INVENTORY.md`

## 1. 盘点（交付 1）

基底上 `git grep -n -i -E "basket|knob|typebar"` 在 `entry/src`／`tools`／`assets`／`ngf_framework` 共 **234 行、40 文件**（已排除 `knurl` 滚花轮与 `entry/build` 产物）：

| 类别 | 行数 | 文件数 | 处置 |
|---|---:|---:|---|
| 代码（entry/src/main/ets） | 109 | 15 | 删除零件本体；顶盖槽位改名 |
| 素材／资源 | 38 | 1 | 素材删除；`ASSET-MANIFEST.md` 属历史文档保留 |
| 工具／单测 | 82 | 23 | 生成器删两段；dump id／变量改名；旧单测改写 |
| vendored 框架符号目录 | 5 | 1 | 红线例外①，不动 |
| 设计源 JPEG 字节偶然串 | 2 文件 | 2 | 红线例外②，不动 |

调用链要点（详见盘点 §3）：

- **字杆**：5 个 `TypebarLayer*` 组件 + `TypebarAssembly1920` 组装，但 `TypebarAssembly1920` 在 Index **无 import／挂载**（基底即死代码，真机不可见）；`strikePhase` 经 Carriage26 透传到 PaperPanel26 后**无任何读取**，`strikeTick` 无消费者。
- **旋钮**：`knobAngle` 只写不读（仅进 hilog）；`onKnobAdvance()` 无调用方；`knobDVp26()`／`knobRawfile()` 无调用方；`knobD` 只参与底座宽／左缘（`baseW`／`baseLeftRel`）。
- **字篮**：零件登记（PartVariants／PartContract／CustomizePage／MachineCatalog.basketAspect）为死登记；**在用的是槽位** `Stage26.basketH`／`basketZone` → `Index.stageBasket()` → `TopCover26`（顶盖），dump id `p26_basket` 被 19 个取证工具引用。

## 2. 删除与重接（交付 2）

### 2.1 删除清单（git 跟踪，共 25 个文件）

代码 6：

- `entry/src/main/ets/components/TypebarLayer.ets`
- `entry/src/main/ets/machines/1920s/TypebarAssembly1920.ets`
- `entry/src/main/ets/machines/1920s/TypebarLayer.ets`
- `entry/src/main/ets/machines/1930s/TypebarLayer1930.ets`
- `entry/src/main/ets/machines/1950s/TypebarLayer.ets`
- `entry/src/main/ets/machines/1960s/TypebarLayer.ets`

素材 17（HAP 内 16 个，共 4,609,090 B / 4.40 MiB；`tools/contract-assets` 1 个不进 HAP）：

- `rawfile/theme-preview/` 10 张：8 张 `basket-*.jpg` + 2 张 `knob-*.jpg`
- `rawfile/ui-parts/knob-metal.png`、`knob-matteblack.png`
- `rawfile/typebar/` 4 张 `*-typebar-vertical.png`（目录随之清空）
- `tools/contract-assets/ui-parts/basket-fan-1920s.png`

工具／单测 2：

- `tools/_p64_t2b.py`（第 64 批的一次性补丁脚本，内容就是写入旧槽位名，已不可重放）
- `tools/tests/knob-static.test.mjs`（引用的机件文件早已删除，长期加载失败；改写为 `tools/tests/stage-slot-geometry.test.mjs`，用例数不变）

### 2.2 改名清单（旧名不再出现）

| 旧名 | 新名 | 位置 |
|---|---|---|
| `StageLayout.basketH` | `StageLayout.topCoverH` | `components/type26/Stage26.ets`、`Index.ets` |
| `@BuilderParam basketZone` | `@BuilderParam topCoverZone` | `Stage26.ets`、`Index.ets` |
| `W_BASKET_ONLY`／`W_BASKET` | `W_TOPCOVER_ONLY`／`W_TOPCOVER` | `Stage26.ets`（数值 138／320 不变） |
| `Index.stageBasket()` | `Index.stageTopCover()` | `Index.ets` |
| dump id `p26_basket` | `p26_top_cover` | `Index.ets` + 19 个 `tools/_*.py` 取证脚本 |
| `Y_BASKET`／`H_BASKET` | 删除（无消费者） | `components/type26/Parts26.ets` |
| `knobD()` | `baseEndVp()`（等价几何，见 2.3） | `Index.ets` |
| `knobDVp26()`／`knobRawfile()`／`onKnobAdvance()`／`perLineDeg()`／`knobAngle`／`strikePhase`／`strikeTick` | 删除 | `Index.ets`、`Carriage26.ets`、`Parts26.ets` |
| `knobDOf`／`baseWOf`／`baseLeftOf` | 删除（无消费者） | `model/CanvasGeometry.ets` |
| `basketAspect`（5 机各一值） | 删除（无消费者） | `model/MachineCatalog.ets` |
| `PartContract.id='basket'/'knob'`、`H_basket`／`knobMargin`／`knobD` | 删除（契约表 9 件→7 件） | `model/PartContract.ets` |
| `PART_VARIANTS` 两件登记（10 件→8 件） | 删除 | `model/PartVariants.ets` |
| `CustomizePage.PART_ROWS` 四行→两行、缩略图分支、文案 | 删除／改写 | `components/CustomizePage.ets` |
| 生成器 `make_basket()`／`make_knob()`／`BASKET_COMMIT` 等 | 删除（产物 28→18 张） | `tools/make-theme-preview-assets.py` |
| 工具内 `BASKET`／`basket` 变量与状态键、`p26_basket` | `TOPCOVER`／`topcover`、`p26_top_cover` | `tools/_topcover_*.py`、`_p64_*.py`、`_ink_perline_dev.py`、`gate-compare.py`（p24／p25 profile 区名） |

中文注释同步清理：被改文件里的「字杆／字篮／旋钮」描述改为「落字链／顶盖槽位／筒面纹理」等现名；未触碰历史设计稿与 `machine_info` 文案。

### 2.3 几何重接（无旋钮等价几何）

原式（`Index.ets`）：

```
knobD()      = Hc × 0.92
baseW()      = paperWidth + 2 × knobD()
baseLeftRel()= (stageWidth − paperWidth)/2 − knobD()
```

重接后：

```
baseEndVp()  = Hc × 0.92          // 底座两端余量；名称不再指向零件
baseW()      = paperWidth + 2 × baseEndVp()
baseLeftRel()= (stageWidth − paperWidth)/2 − baseEndVp()
```

数值逐项相同 ⇒ 底座／沟槽／铭牌／支架／拨杆位置不变，纸宽算式（`paperWidthVp`）本身未参与该式、未改。双机实拍 `MainScreen: parts` 对照（同一会话 A＝改动前构建，B＝本批构建）：

| 设备 | A（改动前） | B（本批） |
|---|---|---|
| 平板 | `Pw=408.3 carrTop=403.2 paperTop=295.6 paperBox=109.6 Hc=69.4 Hg=104.1 knobD=63.9 leverH=173.5 typebarH=173.5 keybedH=69.4` | `Pw=408.3 carrTop=403.2 paperTop=295.6 paperBox=109.6 Hc=69.4 Hg=104.1 leverH=173.5 keybedH=69.4` |
| 手机 | `Pw=219.8 carrTop=209.9 paperTop=124.9 paperBox=87.0 Hc=37.4 Hg=56.0 knobD=34.4 leverH=93.4 typebarH=93.4 keybedH=37.4` | `Pw=219.8 carrTop=209.9 paperTop=124.9 paperBox=87.0 Hc=37.4 Hg=56.0 leverH=93.4 keybedH=37.4` |

纸宽／纸顶／纸盒完全一致；仅日志里删掉了 `knobD`／`typebarH` 两个已无意义的字段。

### 2.4 击打链

- 删除 `@State strikePhase`／`@State strikeTick` 与 Carriage26／PaperPanel26 的透传 prop。`strikePhase` 在 PaperPanel26 内**从未被读取**（基底即无效参数），删除不改变任何像素。
- 保留落字泵：`armStrike`（85ms 帧时钟）→ `strikeAtMs` → `onStrikeArrive` → `landHead`；打字节奏、音效、队列与兜底逻辑未动。
- 字杆击打动画随三件删除而消失属预期；因该层在基底已不挂载，A/B 门图逐像素 0.00%（见 §3.1）。

### 2.5 构建

```
DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
→ BUILD SUCCESSFUL in 46 s 724 ms（0 ERROR；警告均为既有 deprecated／2in1／media 能力提示）
```

产物 `entry-default-signed.hap` **136,132,114 B**，MD5 `9b8a532c183e3777ae1e1f6c9f19cff8`（改动前构建 140,751,660 B，MD5 `9dc3ae2d9125796b0954c656611642c0`；减少 4,619,546 B，与删除的 4,609,090 B 素材量吻合）。`unzip -l` 对 `basket|knob|typebar` **0 命中**。双机 `install -r` 均 `install bundle successfully`，冷启正常。

## 3. 双机实拍与门图（交付 3）

### 3.1 门图 A/B（同一会话，A＝改动前构建，B＝本批构建；基线不替换）

A 构建由基底 `7e0fca7` 的 `git archive` 纯净副本在本工作树 `.tmp/pre` 内现场构建（未切分支、未建工作树），MD5 见 §2.5。

| 设备 | 对比 | keyboard | frame_left | frame_mid | frame_right | 结论 |
|---|---|---|---|---|---|---|
| 平板 | A1 vs A2（静止） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 平板 | A1 vs B1（增量） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 平板 | 基线 3578 vs B1 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 手机 | A1 vs A2（静止） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 手机 | A1 vs B1（增量） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 手机 | 基线 3579 vs B1 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |

门图状态：空纸（平板 `paperTop=295.6 paperBox=109.6`、手机 `124.9／87.0`，与 AGENTS 当前版式登记一致）、Courier Prime、灯开暖光、引导关闭；连拍两张证明静止。**基线未自行替换。**

### 3.2 打字页五机逐机实拍（B 构建）

| 机型 | 平板 | 手机 |
|---|---|---|
| 1920s | 4625 | 4638 |
| 1930s | 4626 | 4639 |
| 1950s | 4627 | 4640 |
| 1960s | 4628 | 4641 |
| 2020s | 4629 | 4642 |

逐机 `parts` 日志几何一致、画面互不相同（平板两两全图 mean 24.70–113.74；手机 24.75–119.61），确认切机生效。逐图目视：顶盖、功能行、键盘、纸面均无三件残留；顶部左侧链子、色带拨盘、滚花轮为既有件，未动。

### 3.3 主题页标准件行 / 收藏页

| 内容 | 平板 | 手机 |
|---|---|---|
| 主题页·标准件 | 4632 | 4643 |
| 收藏页 | 4633 | 4644 |

标准件行只剩「键盘帽形（rounded-rect／round）」与「机身配色（本机原生涂装）」两行；旧两件的卡片、缩略图与文案全部消失。收藏页为五机展示图（见 §5 收藏素材规则）。

### 3.4 作废截图

- `void_4630_cleanup_parts_tablet_theme_parts_wrong_tab.png`：点「标准件」时命中了页首说明文字（含同词），未切标签，作废。
- `void_4631_cleanup_parts_tablet_collection_wrong_nav.png`：主题叠加层未弹出时 `ensure_home` 误判（主页常驻栈底，dump 仍含 home 节点），点「收藏」落在主题页，作废。
- 修正脚本后重拍 4632／4633；手机序列一次通过（4643／4644）。

状态证据：`docs/evidence/audit/cleanup-remove-parts-state-tablet.json`、`…-phone.json`（含 A/B parts 日志、五机日志与截图名）。

### 3.5 单测

```
node --experimental-strip-types --test tools/tests/*.mjs
```

| | tests | pass | fail |
|---|---:|---:|---:|
| 基线（改动前） | 179 | 170 | 9 |
| 本批（改动后） | 179 | 171 | 8 |

零新增失败；8 项与基线逐项同名：`arch-single-drive-p20`、`frame-clock-p17`、`gpu-crash-fix`（三者均因 `CanvasTypewriter.ets` 早已删除而加载失败）、字号范围、生效字号、CustomizePage 入口行、guide anchorId、SettingsPage 每日目标行。减少的 1 项失败即本批改写的 `knob-static.test.mjs`（其引用的 `CarriageLayers.ets`／`MetalAssembly1920.ets` 早已不存在，长期加载失败）；新文件 `stage-slot-geometry.test.mjs` 仍为 1 个用例，锁死顶盖槽位命名、320:138 权重与 8 件登记。

## 4. 红线验证（零件本体零命中）

```
grep -rn -i -E "basket|knob|typebar" entry/src tools assets ngf_framework | grep -v -i knurl
```

结果：**43 行**，全部落在红线例外（`ASSET-MANIFEST.md` 38 行 + `SystemSymbolCatalog.ets` 5 行）；另有 2 个 JPEG 的压缩字节偶然串。**我们自己的代码键名、素材文件、生成器、工具、单测：0 命中**（`entry/build/**` 构建产物不计，且新 HAP `unzip -l` 0 命中）。

## 5. 未动项

- 其他零件（键帽、功能行、横尺、落字导件、拨杆、纸面板、色带条）、成就、机型解锁、收藏、主题页其余逻辑：未动。
- **史实文案已保留（用户 2026-12-01 定）**：`string.json` 三处 `machine_info` 字杆描述一字未改（盘点 §4 列出）。
- **收藏素材规则（用户 2026-12-01 定）**：收藏展示图按真实历史打字机细节生成，说明里写清只选取了部分零件设计为互动和展示；**本批不动收藏图**。收藏页照片里可见的真实打字机字杆／旋钮属照片细节，不是本批三件的渲染残留。
- `rawfile/ASSET-MANIFEST.md` 为 2026-11-03／11-28 的历史清单，按「历史文档只列不改」保留。
- vendored 框架 `SystemSymbolCatalog.ets`（SDK 符号名）与两张 JPEG 的字节偶然串：红线例外，未动。

## 6. 已知限制

1. 旧预置键 `ui.part.<旧件>.<machine>` 可能仍留在设备 prefs 里；代码已不再读取，本批不做迁移清理（无功能影响）。
2. 历史取证 state JSON（`docs/evidence/audit/*-state.json`）里旧槽位键名仍为历史值；本批已把工具读取口径改为 `p26_top_cover`／`topcover`，重放 2026-12-01 之前的旧证据脚本需自行做键名映射。
3. 单测 8 项失败为基线既有（清单见 §3.5），不属本批。
4. 门图为静止像素门；字杆击打动画的消失属预期（该层基底未挂载，A/B 已 0.00%），未以录屏另证。

## 7. 复现命令

```powershell
$env:DEVECO_SDK_HOME='G:\DevEco Studio 26\DevEco Studio\sdk'
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
python -I tools/_cleanup_parts_shots.py tablet 4621 --pre <改动前构建 HAP>
python -I tools/_cleanup_parts_shots.py phone  4634 --pre <改动前构建 HAP>
python tools/gate-compare.py docs/shots/4621_cleanup_parts_tablet_gate_A1.png docs/shots/4623_cleanup_parts_tablet_gate_B1.png
python tools/gate-compare.py docs/shots/3578_1920s_gate_tablet.png docs/shots/4623_cleanup_parts_tablet_gate_B1.png
python tools/gate-compare.py docs/shots/4634_cleanup_parts_phone_gate_A1.png docs/shots/4636_cleanup_parts_phone_gate_B1.png
python tools/gate-compare.py docs/shots/3579_1920s_gate_phone.png docs/shots/4636_cleanup_parts_phone_gate_B1.png
node --experimental-strip-types --test tools/tests/*.mjs
```

## 8. 远端回执

- `git push origin cleanup/remove-basket-knob-typebar` → `* [new branch] cleanup/remove-basket-knob-typebar -> cleanup/remove-basket-knob-typebar`。
- 远端 HEAD（`gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/cleanup/remove-basket-knob-typebar --jq .object.sha`）：`d4e35e6283fceac8f8b3569bcb7014b66a1ac3a6`，与本地 `git rev-parse HEAD` 完全一致。
- 未合 main，等 Kit 复核。
