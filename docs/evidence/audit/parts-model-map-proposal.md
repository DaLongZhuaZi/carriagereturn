# 零件机型严格对应批 — 审计与对应方案（proposal）

- 分支：`parts/model-map`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\parts-model-map`）
- 基底：`origin/main` `9f208ba`（开工前 `rev-parse HEAD` = `9f208ba97585…`，一致）
- 日期：2026-12-02
- 范围：只改零件—机型对应与成就挂钩。**不动**打字页素材、键帽图、铭牌、收藏图；打字页绘制逻辑与像素不动；主题页按机型显可用集。
- 本文件先交 Kit 审阅；无纠正即按此实现。

---

## 1. 现状审计（改前，`9f208ba`）

### 1.1 数据面盘点

| 项 | 事实 |
|---|---|
| `entry/src/main/ets/model/PartVariants.ets` | `PART_VARIANTS` 登记 **8 件**：`paper-panel`／`key-grid`／`function-row`／`ruler`／`strike-guide`／`lever`／`body-panel`／`ribbon-strip`。 |
| `PartVariantSpec` 字段 | `part`／`values`／`defaults: Record<string,string>`／可选 `available?: Record<string,string[]>`。 |
| `defaults` 覆盖 | **8 件都已显式覆盖五台机**（2020s 是上一批补齐的），这一点改前已成立。 |
| `available` 覆盖 | **只有 `body-panel` 一件登记了 available**（每机仅本机原生涂装）；其余 **7 件全部没登记**，靠 `availableVariants()` 的「未登记＝全部 values 五机全开」隐式通用。 |
| `PartContract.ets` | `PARTS` 登记 **7 件**：纸面板／键盘网格／功能行／横尺与页边标记／落字导件／拨杆控件／机身面板。**`ribbon-strip` 不在契约表**（设计稿 §3.2 第 10 行的色带条按实施提示词独立登记，只在 PartVariants 里）。 |
| `PartContract` 与运行时的一致性 | `body-panel.variants` 仍写 4 个年代涂装，**缺 2020s-mint**；`key-grid.variants` 写 `capShape: rounded-rect★/round`、`capColor: ivory★/dark/cream/lightgrey`，而运行时键帽已是五机各自的 `cap3d-<slug>-matte.png`，契约值与运行时脱节。 |
| `CustomizePage.ets` 标准件行 | `PART_ROWS = ['key-grid', 'body-panel']`，**只展示两件**；行标题为「键盘帽形」「机身配色」。 |
| `partAvailableValues` | `CustomizeStore.partAvailableValues(part, machine)` → `PartVariants.availableVariants()`，是页面渲染可用集的**唯一入口**（`CustomizePage.partsTab()` 的 ForEach 只经它取列表）。 |
| `unlockedMachine` | `CustomizePage.unlockedMachine(kind)` **恒返回 `true`**；`CollectionPage.unlocked(kind)` 同样恒 true（机器永久全开，成就只奖行为，第 9 批 F5 起的既定口径）。 |

### 1.2 每件零件现在按机型怎么定、有无隐式回落、有无缺省

| 件 | values（现行） | 按机型怎么定 | 隐式回落 | 缺省 |
|---|---|---|---|---|
| `paper-panel` | `letter/manuscript/postcard/memo` | 未登记 available → 五机都认为四个纸纹全可用；实际打字页纸纹由 `paperKind` 驱动，本件无读取点 | **有**：`available` 未登记时按全值域放行 | 五机均为 `letter`（显式） |
| `key-grid` | `rounded-rect/round` | 未登记 available → 五机都列出两个帽形；打字页 `KeyGrid.capImage()` 按机型硬选 `cap3d-<slug>-matte.png`（五机五图），**主题页这两个 token 对渲染不生效**（`KeyGrid.ets` 只声明 `@Prop capShape`，无消费点） | **有**：① available 未登记按全值域；② 2020s 缩略图 `partPreviewSlug()` 回落 1920s | 五机均为 `rounded-rect`（显式，但不代表各机原生帽形：1920s/1930s/1950s 实际是圆帽，1960s/2020s 是方帽） |
| `function-row` | `gold-line/gold-fill` | 未登记 available → 五机都列两值；打字页功能行由 `FunctionCaps26` 真文字按钮绘制，与机型无关、无 PartVariants 读取点 | **有**：available 未登记按全值域 | 五机均为 `gold-line`（显式） |
| `ruler` | `plain` | 未登记 available → 五机全开；打字页横尺代码绘制，无读取点 | **有** | 五机均为 `plain`（显式） |
| `strike-guide` | `triangle` | 同上 | **有** | 五机均为 `triangle`（显式） |
| `lever` | `vertical-handle` | 同上；拨杆几何按机型蓝图参数，变体 token 不参与 | **有** | 五机均为 `vertical-handle`（显式） |
| `body-panel` | `1920s-black/1930s-grey/1950s-cream/1960s-lightgrey/2020s-mint` | **已按机型定**：`available` 每机仅本机原生涂装；`Index.machineBodyColor()` 读取但为死代码（无调用点），实际机身色由 `tierToken(machine,'base')` 按机型给 | 无 available 回落（已显式）；但 `bodySlugOfVariant()` / `bodyColorOfVariant()` 对未知值默认返回 1920s，属**值级隐式回落** | 五机各本机原生涂装（显式） |
| `ribbon-strip` | `black/red/blue` | 未登记 available → 五机全开；打字页墨色由 `ribbonKind` 驱动，本件无读取点 | **有** | 五机均为 `black`（显式） |

### 1.3 `defaultVariant()` / `sanitizeVariant()` 的隐式回落点

```
defaultVariant(part, machine):
  const d = s.defaults[machine];
  if (d !== undefined) return d;
  const av = availableVariants(part, machine);   // ← 未登记 available 时会返回全部 values
  return av.length > 0 ? av[0] : '';             // ← 无显式缺省就取本机可用首值（隐式）
```

- 虽然当前八件的 `defaults` 都显式覆盖五机，这条「缺省缺失 → 本机可用首值」仍是**隐式回落通道**，必须在严格表下删除（缺省缺失应视为登记错误并返回空串，由静态检查拦截）。
- `availableVariants(part, machine)` 对未登记 `available` 的件返回 `s.values.slice()`——这是**最大面积的隐式放行**（七件默认全机全开）。

### 1.4 成就弹窗批的成就定义与零件引用（审计结论）

`model/AchievementDefs.ets` 共 **14 项成就**，全部为行为指标：

| id | metric | 阈值 | 是否引用零件/机型 |
|---|---|---|---|
| words_1000 / words_5000 / words_20000 | `words` | 1000 / 5000 / 20000 | 否 |
| streak_3 / streak_7 | `streak` | 3 / 7 | 否 |
| goal_1 | `goal` | 1 | 否 |
| share_1 / share_10 | `share` | 1 / 10 | 否 |
| paper_2 / paper_4 | `paper` | 2 / 4 | 否 |
| font_1 | `font` | 1 | 否 |
| ribbon_1 | `ribbon` | 1 | 否 |
| fold_1 | `fold` | 1（仅折叠设备） | 否 |
| docs_10 | `saved` | 10 | 否 |

事实核查：

- `AchievementDef` 字段只有 `id/nameRes/descRes/metric/threshold/foldOnly`，**没有 part / machine / model 字段**；
- `AchievementCore.evaluateAchieved()` 只按 `AchievementInputs` 的行为计数判定，**不 import PartVariants / MachineKind**；
- `AchievementService` 只做「取数 → 判定 → 落盘 → 排队弹窗」，**无任何零件读取或零件弹窗**；
- `string.json` 中 14 项成就的名称/说明**无一处零件文案**；全仓 `ach_*` 与 `part` 无交叉引用。

**结论：现状成就体系与零件表零引用；不存在「零件解锁」「零件收集进度」「零件弹窗条件」三种机制。** 本批不新增成就、不改成就文案、不改 14 项判定阈值；需要做的是把零件表做成成就/收集 UI 可直接消费的严格数据源，并把成就入口的兼容口径写死（见 §2.5）。

### 1.5 隐式回落清单（本批要删的全部项）

1. `availableVariants()`：未登记 `available` → 返回全部 values（七件受影响）。
2. `defaultVariant()`：本机无显式缺省 → 取本机可用首值（`values[0]` 的变体）。
3. `bodySlugOfVariant()`：未知变体 → `'1920s'`。
4. `bodyColorOfVariant()`：未知变体 → `'#312b24'`（1920s 黑）。
5. `CustomizePage.partPreviewSlug()`：2020s → 1920s 缩略图回落。
6. `CustomizePage.unlockedMachine()`：恒 `true`（不查登记表）。

---

## 2. 严格对应方案

### 2.1 原则

1. **一件一表、五机全列**：`PartVariants` 的每个件都必须显式登记 `available` 的五台机条目与 `defaults` 的五台机条目；`available` 从可选字段升为**必填**。
2. **机器原生件（native）**：变体值就是该机原生件身份，每机只有本机值可用、缺省就是本机值。本批两件：`key-grid`（cap3d 五机）、`body-panel`（五机原生涂装）。
3. **通用件（universal）**：同一组 values 对五台机全可用，但必须**逐机显式列出同一组值**，不许靠「未登记＝全开」的默认放行。本批六件：`paper-panel`／`function-row`／`ruler`／`strike-guide`／`lever`／`ribbon-strip`。
4. **无隐式回落**：任何一件、任何一机的 `available` 或 `defaults` 缺失/非法 → 静态检查判 FAIL；运行时 `defaultVariant()` 缺失即返回空串（不再取 `values[0]`、不再跨机借值）。
5. **不新增零件、不改零件名、不改打字页绘制逻辑、不改成就文案**。

### 2.2 每件零件 × 五机型 显式可用表（本批实现口径）

| 件 | 1920s-upright | 1930s-portable | 1950s-streamlined | 1960s-electric | 2020s-modern |
|---|---|---|---|---|---|
| paper-panel（通用） | letter/manuscript/postcard/memo | 同左 | 同左 | 同左 | 同左 |
| **key-grid（原生）** | **cap3d-1920s** | **cap3d-1930s** | **cap3d-1950s** | **cap3d-1960s** | **cap3d-2020s** |
| function-row（通用） | gold-line/gold-fill | 同左 | 同左 | 同左 | 同左 |
| ruler（通用） | plain | plain | plain | plain | plain |
| strike-guide（通用） | triangle | triangle | triangle | triangle | triangle |
| lever（通用） | vertical-handle | vertical-handle | vertical-handle | vertical-handle | vertical-handle |
| **body-panel（原生）** | **1920s-black** | **1930s-grey** | **1950s-cream** | **1960s-lightgrey** | **2020s-mint** |
| ribbon-strip（通用） | black/red/blue | 同左 | 同左 | 同左 | 同左 |

缺省（`defaults`，五机全显式）：

| 件 | 1920s | 1930s | 1950s | 1960s | 2020s |
|---|---|---|---|---|---|
| paper-panel | letter | letter | letter | letter | letter |
| key-grid | cap3d-1920s | cap3d-1930s | cap3d-1950s | cap3d-1960s | cap3d-2020s |
| function-row | gold-line | gold-line | gold-line | gold-line | gold-line |
| ruler | plain | plain | plain | plain | plain |
| strike-guide | triangle | triangle | triangle | triangle | triangle |
| lever | vertical-handle | vertical-handle | vertical-handle | vertical-handle | vertical-handle |
| body-panel | 1920s-black | 1930s-grey | 1950s-cream | 1960s-lightgrey | 2020s-mint |
| ribbon-strip | black | black | black | black | black |

### 2.3 三个必答问题

#### A. 键帽 `key-grid` 按机型 `cap3d` 已分五机后如何登记

- **cap3d 不是用户可选项，而是每机固有的键帽本体**：`KeyGrid.capImage()` 按 `machineKind` 分支取 `ui-parts/cap3d-<slug>-matte.png`（五机五图，键帽打磨批终版），空格同理 `cap3d-space-<slug>.png`。
- 因此本批把 `key-grid` 从「shape token 两值」改为 **五机原生 cap3d 变体**：
  `values = ['cap3d-1920s','cap3d-1930s','cap3d-1950s','cap3d-1960s','cap3d-2020s']`；
  `available[machine] = [该机 cap3d 值]`；`defaults[machine] = 该机 cap3d 值`。
- 主题页「键盘帽形」行每机只显示 **1 张本机帽形卡**（缩略图沿用既有 `theme-preview/keygrid-*.jpg`：1920s/1930s/1950s 用 round 图，1960s 用 rounded-rect 图，2020s 无独立预览素材、按 Kit 2026-12-02 审阅纠正显式借用 **1960s 的 rounded-rect 预览**，色差待后续补独立素材，记入 REPORT 已知限制）。
- 打字页像素零改动：`KeyGrid` 仍按机型取同一批 cap3d 图，`capShape` prop 继续无人消费；变体值只进主题页/持久化。

#### B. `body-panel` 每机原生涂装如何登记

- `values` 保留五个年代涂装，`available` 每机仅本机一项，`defaults` 每机本机一项：
  1920s→`1920s-black`、1930s→`1930s-grey`、1950s→`1950s-cream`、1960s→`1960s-lightgrey`、2020s→`2020s-mint`。
- `bodySlugOfVariant()` 改显式映射表，未知值返回空串；`bodyColorOfVariant()` 同样显式映射表，未知值返回空串。**不再默认 1920s**。
- 打字页实际机身色仍来自 `tierToken(machine,'base')`（本批不改绘制逻辑）；`2020s-mint` 与 `tierToken('2020s-modern','base')='#adc4b8'` 同源。

#### C. 其余六件按机型有无差异、无差异时如何显式登记为全机通用

| 件 | 机型差异 | 登记方式 |
|---|---|---|
| paper-panel | 无（UI-件清单明写「无 machine 维」；纸纹由 paperKind 驱动） | 五机全部显式列 `letter/manuscript/postcard/memo` |
| function-row | 无（FunctionCaps26 真文字按钮，五机同形） | 五机全部显式列 `gold-line/gold-fill` |
| ruler | 无（代码绘制，颜色随机身） | 五机全部显式列 `plain` |
| strike-guide | 无（固定倒三角＋虚线） | 五机全部显式列 `triangle` |
| lever | 无（token 不参与；几何随蓝图参数） | 五机全部显式列 `vertical-handle` |
| ribbon-strip | 无（墨色由 ribbonKind 驱动） | 五机全部显式列 `black/red/blue` |

### 2.4 前后对照示例

**例 1：2020s 的 `body-panel`**

- 改前：`defaults` 无 2020s → `defaultVariant` 取 `values[0]='1920s-black'`；`available` 无 2020s 条目 → `availableVariants` 返回空？不，`body-panel` 已登记 available，故 2020s 是空列表，但上一批已补 `2020s-mint`。以本步之前的历史口径：机身显示 `1920s-black`，颜色 `#312b24`。
- 改后：`defaults['2020s-modern']='2020s-mint'`、`available['2020s-modern']=['2020s-mint']`；主题页只显示 `2020s-mint` 一张卡，颜色 `#adc4b8`，无任何 1920s 借用。

**例 2：2020s 的 `key-grid`**

- 改前：`values=['rounded-rect','round']` 全机全列，缺省 `rounded-rect`；主题页对 2020s 显示两张 1920s 缩略图（`partPreviewSlug` 回落）。
- 改后：`values` 五值，`available['2020s-modern']=['cap3d-2020s']`；主题页只显示一张 `cap3d-2020s`（「2020s 方帽」），不再出现 `rounded-rect/round` 的跨机选项。

**例 3：任意未知机型/缺失登记**

- 改前：`availableVariants('paper-panel','unknown')` → 返回全部 values（隐式全开）；`defaultVariant` → `values[0]`。
- 改后：返回 `[]` / `''`；静态检查 `partRegistryIssues()` 会在构建前报出缺失项，不允许带病上线。

### 2.5 成就体系如何按此表判定（解锁、收集进度、弹窗条件）

本批遵守用户 2026-11-10 铁律「成就与使用行为绑定，不与特定机型绑定」以及本批「不改成就文案」：

| 判定项 | 口径（本批实现） | 落点 |
|---|---|---|
| **解锁** | 零件不设成就锁：五台机永久全开，每机原生件/通用件全部可用；`availableVariants()` 非空即「本机可用」。`CustomizePage.unlockedMachine(kind)` 改为**显式登记表判定**：`PART_MACHINES.indexOf(kind) >= 0`（五机 true，未知机型 false），不再恒 true。成就系统**不参与**任何零件/机型解锁。 | `PartVariants.PART_MACHINES`；`CustomizePage.unlockedMachine()` |
| **收集进度** | 新增纯函数 `PartVariants.partSetOf(machine)`（按 PART_VARIANTS 顺序返回该机 8 件套件，每件一个显式缺省值）与 `partSetProgress(machine)`（已登记且缺省可用的件数 / 8）。五机均为 8/8；未知机为 0/8。`AchievementService.partCollectionProgress(machine)` 作为**成就侧唯一读取入口**转发该值；不新增成就、不写 prefs、不弹窗。 | `PartVariants.partSetOf()/partSetProgress()`；`AchievementService.partCollectionProgress()` |
| **弹窗条件** | **零件选择永不触发成就弹窗**。成就弹窗仍只在 `AchievementService.evaluate()` 判定到 14 项行为成就首次达成时入队；`Index.onPickPart` 只写 `ui.part.*`，不调用 `evaluate()`、不入队、不弹。现有场景闸门（仅打字机页呈现、同一成就只弹一次）不变。 | `AchievementService.evaluate()` / `Index.onPickPart`（不改） |

> 说明：`partCollectionProgress` 是给未来「收集/图鉴」UI 预留的只读口径，不是新成就；它不会让零件反向影响成就达成。成就定义 14 项与文案一字不改。

### 2.6 落码清单（按已审方案）

1. `model/PartVariants.ets`
   - `PartVariantSpec` 的 `available` 改必填；新增 `scope: 'native' | 'universal'`。
   - 八件逐机写全 `available` 与 `defaults`；`key-grid` 值域改五机 cap3d。
   - `PART_MACHINES` 常量；`availableVariants` 删除「未登记＝全开」；`defaultVariant` 删除可用首值回落；新增 `partSetOf()`／`partSetProgress()`／`partRegistryIssues()`。
   - `bodySlugOfVariant`／`bodyColorOfVariant` 改显式映射，未知值返回 `''`。
2. `model/PartContract.ets`
   - `PartContract` 新增 `machineScope: 'native' | 'universal'`；七件逐件登记（key-grid／body-panel = native，其余 = universal）。
   - `key-grid.variants` 与运行时对齐为 `cap3d` 五机原生值；`body-panel.variants` 补 `2020s-mint`。
3. `components/CustomizePage.ets`
   - `unlockedMachine` 改 `PART_MACHINES` 显式判定。
   - `partPreviewPath` 的 key-grid 分支改显式 per-value 预览映射；删除 `partPreviewSlug()` 的 2020s→1920s 隐式回落（改为显式映射并注明）。
   - `PART_ROWS` 仍为 `['key-grid','body-panel']` 两行（打字页无消费点的六件不新增 UI 控制，避免制造假交互）；每行卡数随严格可用集变化，REPORT 写清。
4. `services/CustomizeStore.ets`
   - `partAvailableValues` 继续是唯一可用集入口，转发严格 `availableVariants`。
5. `services/AchievementService.ets`
   - 新增 `partCollectionProgress(machine)` 转发 `partSetProgress`（成就侧唯一读取入口）；不改 `evaluate()`、不改 14 项定义、不改弹窗队列。

### 2.7 验收口径

- 静态：`partRegistryIssues()` 为空（8 件 × 5 机 default/available 全齐、default ∈ available、available ⊆ values）。
- 主题页：五机逐机实拍「标准件」标签，键帽行仅本机 cap3d 一张、机身行仅本机涂装一张；切机后可用集与选中态跟当前机。
- 打字页：五机逐机实拍，与同会话改动前构建逐像素比对四区 0.00%。
- 门图：同会话 A（改动前构建）/B（本批构建）打字页四区 0.00%、max 0；主题页四区（同坐标口径）0.00%；基线不替换。
- 单测：`node --experimental-strip-types --test tools/tests/*.mjs` 179 项，失败数与基线（179/171/8）一致、零新增。
- 不改：打字页绘制逻辑、cap3d/键帽图/铭牌/收藏图、成就文案与 14 项判定、基线文件。
