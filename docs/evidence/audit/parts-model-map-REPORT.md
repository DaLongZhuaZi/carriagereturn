# 零件机型严格对应批（parts/model-map）— REPORT

- 分支：`parts/model-map`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\parts-model-map`）
- 基底：`origin/main` `9f208ba`（开工前 `git rev-parse HEAD` = `9f208ba97585…`，一致）
- 日期：2026-12-02
- 范围：只改零件—机型对应与成就挂钩。 **未动**：打字页素材、键帽图、铭牌、收藏图；打字页绘制逻辑与像素不动；成就文案与 14 项判定不动；基线未替换。
- 方案：`docs/evidence/audit/parts-model-map-proposal.md`（Kit 2026-12-02 审阅，仅纠正 2020s 键帽预览改借 1960s 方帽图，其余按方案实现）

---

## 0. 结论速览

1. **八件 × 五机全部显式化**：`PartVariants` 的 `available` 由可选升为必填，八件逐机五列；`defaults` 五机全显式。删除了 `availableVariants()` 未登记→全值域、`defaultVariant()` 缺省→本机首值两条最大隐式回落。
2. **key-grid 按五机 cap3d 原生件登记**：`values = cap3d-1920s…cap3d-2020s`，每机仅本机值可用/缺省即本机值；打字页 `KeyGrid` 仍按机型取同一批 `cap3d-<slug>-matte.png`，**打字页像素零改动**。
3. **body-panel 每机原生涂装**：五机各只有本机涂装可用（1920s-black/1930s-grey/1950s-cream/1960s-lightgrey/2020s-mint）。
4. **其余六件显式登记为五机通用**：paper-panel／function-row／ruler／strike-guide／lever／ribbon-strip 五机逐机列同一组 values，不再靠「未登记＝全开」。
5. **成就体系不参与零件解锁/弹窗**：14 项成就仍全部为行为指标、零零件引用；新增 `PartVariants.partSetOf()/partSetProgress()` 与 `AchievementService.partCollectionProgress()` 只作为本机 8 件套件的只读收集口径，不改成就定义/文案。
6. 双机实拍、门图、单测、构建结果见 §4–§8。

---

## 1. 审计（改前 `9f208ba`）

### 1.1 数据源与消费点

| 项 | 改前事实 |
|---|---|
| `model/PartVariants.ets` | `PART_VARIANTS` 8 件；`available` 仅 `body-panel` 登记；其余 7 件未登记，`availableVariants()` 返回全部 values。 |
| `model/PartContract.ets` | `PARTS` 7 件（ribbon-strip 不在契约表）；`body-panel.variants` 缺 2020s-mint；`key-grid.variants` 仍是 capShape/capColor，与五机 cap3d 运行时脱节。 |
| `components/CustomizePage.ets` | `PART_ROWS = ['key-grid','body-panel']` 两行；`partAvailableValues` 唯一可用集入口；`unlockedMachine()` 恒 true。 |
| 成就 | `AchievementDefs` 14 项全行为指标，无 part/machine 字段；`AchievementCore` 不 import PartVariants；`AchievementService` 无零件读取/弹窗。 |

### 1.2 每件零件的机型判定 / 隐式回落 / 缺省

| 件 | 改前按机型怎么定 | 隐式回落 | 缺省 |
|---|---|---|---|
| paper-panel | 未登记 available → 五机全部值；实际纸纹由 paperKind 驱动 | 有（未登记＝全值域） | 五机 letter（显式） |
| key-grid | 未登记 available → 五机两帽形；实际 cap3d 按机型五图，主题 token 不参与渲染 | 有（全值域 + 2020s 预览回落 1920s） | 五机 rounded-rect（显式但非五机原生帽形） |
| function-row | 未登记 → 五机两值；实际 FunctionCaps26 与机型无关 | 有 | 五机 gold-line |
| ruler | 未登记 → 五机一值 | 有 | 五机 plain |
| strike-guide | 未登记 → 五机一值 | 有 | 五机 triangle |
| lever | 未登记 → 五机一值 | 有 | 五机 vertical-handle |
| body-panel | available 每机仅本机涂装 | 无 available 回落；但 bodySlug/bodyColor 未知值默认 1920s | 五机原生涂装 |
| ribbon-strip | 未登记 → 五机三色；实际墨色由 ribbonKind 驱动 | 有 | 五机 black |

### 1.3 隐式回落完整清单（本批删除）

1. `availableVariants()`：未登记 `available` → 全部 `values`。
2. `defaultVariant()`：本机无显式缺省 → `availableVariants()[0]`。
3. `bodySlugOfVariant()`：未知值 → `'1920s'`。
4. `bodyColorOfVariant()`：未知值 → `'#312b24'`。
5. `CustomizePage.partPreviewSlug()`：2020s → 1920s 缩略图。
6. `CustomizePage.unlockedMachine()`：恒 `true`。

---

## 2. 方案要点（已由 Kit 审阅）

- `PartVariants.PartVariantSpec`：`available` 必填；新增 `scope: 'native' | 'universal'`。
- `PART_MACHINES`：五机型唯一顺序源。
- 每件 × 五机显式可用表与缺省表见 proposal §2.2；本节直接引用，不另抄一份。
- 成就判定口径：
  - **解锁**：零件/机型不设成就锁；五机永久全开；`CustomizePage.unlockedMachine()` 改 `PART_MACHINES` 显式判定（五机 true、未知 false）。
  - **收集进度**：`partSetOf(machine)` 返回本机 8 件套件（每件显式缺省值）；`partSetProgress(machine)` = 已登记且有可用缺省的件数 / 8，五机均 8/8；`AchievementService.partCollectionProgress(machine)` 是成就侧唯一读取入口。
  - **弹窗条件**：零件选择永不触发成就弹窗；14 项行为成就的弹窗条件不变。

---

## 3. 实现

### 3.1 `model/PartVariants.ets`

- `PartVariantSpec.available` 必填；`PartMachineScope` 类型；`PART_MACHINES`。
- 八件逐机 `defaults`/`available` 全显式（key-grid 五机 cap3d、body-panel 五机原生涂装、其余六件五机通用）。
- `availableVariants()` 只返回该机显式列表；`defaultVariant()` 只认显式缺省，缺省缺失/不可用返回 `''`。
- `bodySlugOfVariant()` / `bodyColorOfVariant()` 显式映射，未知返回 `''`。
- 新增 `partSetOf()` / `partSetProgress()` / `partRegistryIssues()`。

### 3.2 `model/PartContract.ets`

- 七件各加 `machineScope`：`key-grid`/`body-panel` = `native`，其余五件 = `universal`。
- `key-grid.variants` 改为五机 cap3d 原生值；`body-panel.variants` 补 `2020s-mint`。

### 3.3 `components/CustomizePage.ets`

- `unlockedMachine()` 改 `PART_MACHINES.indexOf(kind) >= 0`。
- `partPreviewPath()` 键帽改显式 per-value 映射；2020s 按 Kit 纠正借 **1960s rounded-rect 预览**；删除 `partPreviewSlug()`。
- 标准件行仍为 `key-grid`＋`body-panel` 两行（其余六件无打字页消费点，不新增假交互）；每行卡数因严格可用集收窄而变化，见 §4。

### 3.4 `services/CustomizeStore.ets`

- `partAvailableValues()` 保持唯一可用集入口，转发严格 `availableVariants()`。

### 3.5 `services/AchievementService.ets`

- 新增 `partCollectionProgress(machine)` 转发 `partSetProgress()`；`evaluate()` / 14 项定义 / 弹窗队列一字未改。

### 3.6 静态登记检查

- `tools/check-part-model-map.mjs`：8 件 × 5 机 defaults/available 全齐、default ∈ available、available ⊆ values、universal 五机列表逐项相同、key-grid/body-panel 每机仅本机值、未知机返回空、partSet 8/8。
- 结果：10/10 PASS（证据 `docs/evidence/audit/parts-model-map-static-check.txt`）。

---

## 4. 对应表全量（本批实现）

| 件 | 1920s-upright | 1930s-portable | 1950s-streamlined | 1960s-electric | 2020s-modern |
|---|---|---|---|---|---|
| paper-panel | letter/manuscript/postcard/memo | 同左 | 同左 | 同左 | 同左 |
| key-grid | cap3d-1920s | cap3d-1930s | cap3d-1950s | cap3d-1960s | cap3d-2020s |
| function-row | gold-line/gold-fill | 同左 | 同左 | 同左 | 同左 |
| ruler | plain | plain | plain | plain | plain |
| strike-guide | triangle | triangle | triangle | triangle | triangle |
| lever | vertical-handle | vertical-handle | vertical-handle | vertical-handle | vertical-handle |
| body-panel | 1920s-black | 1930s-grey | 1950s-cream | 1960s-lightgrey | 2020s-mint |
| ribbon-strip | black/red/blue | 同左 | 同左 | 同左 | 同左 |

缺省：

| 件 | 五机缺省 |
|---|---|
| paper-panel | letter（五机） |
| key-grid | 各机本机 cap3d（cap3d-1920s…cap3d-2020s） |
| function-row | gold-line（五机） |
| ruler | plain（五机） |
| strike-guide | triangle（五机） |
| lever | vertical-handle（五机） |
| body-panel | 各机原生涂装（1920s-black／1930s-grey／1950s-cream／1960s-lightgrey／2020s-mint） |
| ribbon-strip | black（五机） |

---

## 5. 双机实拍

### 5.1 平板 MLR-AL10（1600×2560，4667–4687）

| 编号 | 内容 | 验证 |
|---|---|---|
| 4667／4668 | A 构建打字页门图 A1／A2 | 空纸 parts `stageW=673.7 … paperTop=295.6 paperBox=109.6`；A1 vs A2 四区 0.00%／max 0 |
| 4669 | A 构建主题页机器标签 | 作为主题页门图 A |
| 4670–4674 | A 构建五机打字页（1920s/1930s/1950s/1960s/2020s） | 五机切换成功；作为 A/B 打字页对照底 |
| 4675／4676 | B 构建打字页门图 B1／B2 | 空纸 parts 同上；B1 vs B2 四区 0.00%／max 0 |
| 4677 | B 构建主题页机器标签 | 主题页门图 B；A vs B 四区 0.00%／max 0 |
| 4678–4682 | B 构建五机打字页 | 与 4670–4674 逐张比较（去顶部 5% 状态栏）：五机均超阈 0／max 0 |
| 4683–4687 | B 构建五机主题页「标准件」行 | 每机键盘帽形仅本机值（1920s 圆柱帽／1930s 圆柱帽／1950s 圆盘帽／1960s 方碟帽／2020s 方帽）；机身配色仅本机原生值（1920s-black／1930s-grey／1950s-cream／1960s-lightgrey／2020s-mint） |

- 状态 JSON：`docs/evidence/audit/parts-model-map-state-tablet.json`；逐项核对 `parts-model-map-shots-check-tablet.txt` **PASS all**。
- 主题页行数变化：标准件标签仍为 **2 行**（键盘帽形／机身配色）。行内卡片数变化：键盘帽形 **2→1**（原 `rounded-rect`＋`round` 两卡 → 本机 cap3d 原生帽形一卡），机身配色 **1→1**；原因是每机原生件一一对应、主题页只显示本机可用集。Flex 单行不换行，整页纵向行数不变。
- 2020s 键帽卡缩略图按 Kit 纠正借 1960s rounded-rect 图（方帽，色差待补独立素材）。

### 5.2 手机 ADA-AL00U（1224×2776，4688–4708）

| 编号 | 内容 | 验证 |
|---|---|---|
| 4688／4689 | A 构建打字页门图 A1／A2 | 空纸 parts `paperTop=124.9 paperBox=87.0`；A1 vs A2 四区 0.00%／max 0 |
| 4690 | A 构建主题页机器标签 | 作为主题页门图 A |
| 4691–4695 | A 构建五机打字页 | 五机切换成功；作为 A/B 打字页对照底 |
| 4696／4697 | B 构建打字页门图 B1／B2 | 空纸 parts 同上；B1 vs B2 四区 0.00%／max 0 |
| 4698 | B 构建主题页机器标签 | 主题页门图 B；A vs B 四区 0.00%／max 0 |
| 4699–4703 | B 构建五机打字页 | 与 4691–4695 逐张比较（去顶部 5% 状态栏）：五机均超阈 0／max 0 |
| 4704–4708 | B 构建五机主题页「标准件」行 | 每机键盘帽形仅本机值（1920s 圆柱帽／1930s 圆柱帽／1950s 圆盘帽／1960s 方碟帽／2020s 方帽）；机身配色仅本机原生值（1920s-black／1930s-grey／1950s-cream／1960s-lightgrey／2020s-mint） |

- 状态 JSON：`docs/evidence/audit/parts-model-map-state-phone.json`；逐项核对 `parts-model-map-shots-check-phone.txt` **PASS all**。

---

## 6. 门图 A/B

口径：同会话「改动前构建 A」→ 装本批构建 B（`install -r` 保留数据）；1920s 空纸、Courier Prime、拉链灯开暖光；门图四区按 AGENTS.md 回归门口径（keyboard x0–1/y0.62–0.98；frame_left/mid/right y0.40–0.62）。**基线未替换**。主题页门图取主题页「机器」标签（本批未改该标签内容，故可与打字页同口径比对）；主题页「标准件」行的改动按 §5 逐机实拍单独核对，不混入门图四区。

### 6.1 平板 MLR-AL10

| 对比 | keyboard | frame_left | frame_mid | frame_right | 判定 |
|---|---|---|---|---|---|
| 打字页 A1 vs A2（4667/4668） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 打字页 A1 vs B1（4667/4675） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 打字页 B1 vs B2（4675/4676） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 主题页 A vs B（4669/4677） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |

### 6.2 手机 ADA-AL00U

| 对比 | keyboard | frame_left | frame_mid | frame_right | 判定 |
|---|---|---|---|---|---|
| 打字页 A1 vs A2（4688/4689） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 打字页 A1 vs B1（4688/4696） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |
| 打字页 B1 vs B2（4696/4697） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 主题页 A vs B（4690/4698） | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS |

- 详细 JSON：`parts-model-map-gate-tablet-AA/AB/BB.json`、`parts-model-map-gate-theme-tablet-AB.json`（平板）；`parts-model-map-gate-phone-AA/AB/BB.json`、`parts-model-map-gate-theme-phone-AB.json`（手机）。汇总见 `parts-model-map-gate.txt`。

---

## 7. 单元测试

- 命令：`node --experimental-strip-types --test tools/tests/*.mjs`
- 改前基线（`9f208ba`，同 worktree）：**179 tests / 171 pass / 8 fail**（`parts-model-map-tests-pre.txt`）
- 本批：**179 tests / 171 pass / 8 fail**（`parts-model-map-tests-post.txt`）
- 8 个失败名与基线逐名相同，**零新增、零修复**：`arch-single-drive-p20`、`frame-clock-p17`、`gpu-crash-fix`、`字号：范围 12–26`、`生效字号`、`CustomizePage：两个入口行`、`anchorId 全仓唯一`、`SettingsPage / SettingsRow：每日目标行`。

---

## 8. 构建

- 命令：`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap --no-daemon`
- 结果：**BUILD SUCCESSFUL in 13 s 979 ms**（43 tasks，0 ERROR；仅存量 WARN）
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`，135,912,226 B，MD5 `fe5d99a7b68b71ebf818b5cd90be3ded`
- 改动前对照构建（同 worktree、基底 `9f208ba`）：135,898,645 B，MD5 `45e0d539c2383391e08787cb3b34af4f`（BUILD SUCCESSFUL 16 s 728 ms）

---

## 9. 未动项与已知限制

- 未动：打字页绘制逻辑与像素、cap3d/键帽图/铭牌/收藏图、成就文案与 14 项判定、门图基线、其它页面。
- 已知限制：
  1. 2020s 键帽缩略图无独立素材，按 Kit 2026-12-02 纠正显式借 1960s rounded-rect 预览，色差待后续补独立素材。
  2. `ui.part.key-grid.<machine>` 旧值（rounded-rect/round）会被 `sanitizeVariant()` 按新值域净化回本机 cap3d 缺省；不做写回迁移。
  3. 六件通用件仍无打字页读取点（历史缺口，本批按范围不动渲染），其登记为全机通用只影响主题页/数据口径。
  4. 标准件行仍只展示 key-grid/body-panel 两件；其余六件不在主题页制造假交互。
  5. 单测 8 项既有失败与基线同名同数，非本批引入。

---

## 10. 提交与远端

- 本批代码/证据/截图提交：`6a34975`（分支 `parts/model-map`），未合 main。
- 推送：`git push origin parts/model-map` 成功（新建远端分支；首次 HTTP 408 后加 `http.postBuffer=524288000`／`http.version=HTTP/1.1` 重试成功）。
- 回执：本地 HEAD `6a349757d0605b6c3fdfc58c3e260203da1fff73`；`git ls-remote origin refs/heads/parts/model-map` 与 `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/parts/model-map` 均返回 `6a349757d0605b6c3fdfc58c3e260203da1fff73`，远端 HEAD 与本地一致。详见 `parts-model-map-push-receipt.txt`。
- 本 REPORT 的回执补记随后作为单独提交追加；追加后仍保持本地与远端一致。
- 等 Kit 复核；不自行替换基线、不合 main。
