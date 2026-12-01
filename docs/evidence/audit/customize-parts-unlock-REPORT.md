# 零件可用权与机型解锁对应批 — REPORT

- 分支：`customize/parts-unlock-map`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\parts-unlock`）
- 基底：`origin/main` `a7b21df`（HEAD 与 a7b21dfc845… 一致，开工前已核对）
- 日期：2026-12-01
- 范围：主题页 `CustomizePage.ets`、`PartVariants.ets`、`CustomizeStore.ets`，另补一张 2020s 机身预览缩略图及其生成器分支
- 不动：打字页渲染（`Index`／`KeyGrid`／`TopCover26`）、成就判定；**基线未替换**

---

## 0. 结论速览

1. 改前 2020s 的**全部十件**都没有登记缺省，`defaultVariant` 对未知机型回落 `values[0]`，于是 2020s 机身配色显示为 `1920s-black`、键帽/字篮显示 1920s 件；`body-panel` 值域里也根本没有 2020s 的薄荷绿。
2. 本批把「可用权」显式化为 `PartVariants.available`：**机器永久全开，零件可用权按机型定**；缺省显式覆盖五台机，不再跨机回落。
3. 不可用变体取**隐藏**（不显示锁态）：本设计下不存在跨机解锁动作，锁态会暗示一条不存在的解锁路径；隐藏让本机可用件一眼可辨。
4. 现有四件标准件（键帽帽形／字篮风格／旋钮面／机身配色）在打字页**本来就没有生效读取点**（详见 §4），本批不动渲染，只把主题页的可用权与缺省修正到位，并给出后续接线方案。

---

## 1. 现状盘点（改前，`a7b21df`）

### 1.1 数据结构

- `model/PartVariants.ets`：登记 10 件（`paper-panel` / `key-grid` / `function-row` / `ruler` / `strike-guide` / `basket` / `lever` / `knob` / `body-panel` / `ribbon-strip`），每件有 `values` 与 `defaults`。
- `defaults` 只登记四台老机：`1920s-upright` / `1930s-portable` / `1950s-streamlined` / `1960s-electric`，**没有 `2020s-modern`**。
- `body-panel.values` 只有四个值：`1920s-black` / `1930s-grey` / `1950s-cream` / `1960s-lightgrey`，**没有 2020s 配色**。
- 改前没有「可用权」概念：`CustomizePage.partsTab()` 直接 `PART_VARIANTS.filter(...)[0].values`，任何机型都列出全部值。

### 1.2 2020s 机身配色为什么回落 `1920s-black`

改前 `defaultVariant` 的写法是：

```
const d = s.defaults[machine];
return d !== undefined ? d : s.values[0];   // ← 没有该机缺省就取全局第一个值
```

`body-panel` 的 `values[0]` 就是 `1920s-black`；`bodySlugOfVariant('1920s-black')` 返回 `1920s`，于是主题页缩略图取 `theme-preview/body-1920s.jpg`。`bodyColorOfVariant('1920s-black')` 返回 `#312b24`（1920s 黑），也不是 2020s 的薄荷绿 `#adc4b8`。**这是一次「缺登记 → 全局首值兜底」的跨机回落，不是 2020s 的设计缺省。**

补充：`Index.machineBodyColor()` 是死代码（无调用点，见 §4），所以该回落此前只在主题页缩略图上肉眼可见，打字页机身并未因此变黑。

### 1.3 键帽与字篮在 2020s 上为什么显示 1920s 件

- `PartVariants` 未登记 2020s 缺省（同 §1.2），`key-grid` 回落 `rounded-rect`、`basket` 回落 `flat-line`——这本身是值层面的回落。
- 预览层面：`CustomizePage.partPreviewSlug()` 对 2020s 显式回落 `1920s`，注释写明「2020s 从未出过独立变体素材（批 74 定 2020s 几何与色板同 1920s）」。仓内 `theme-preview/` 也确实只有四台老机的 `keygrid-*`／`basket-*` 缩略图，没有 2020s 版本。
- 因此 2020s 的键帽/字篮**显示的是 1920s 同型件**：这是素材缺口，本批按任务书如实记为已知限制（§9），未伪造 2020s 素材。

### 1.4 缺登记清单（改前）

| 件 | 值域 | 四老机缺省 | 2020s 缺省 | 2020s 专属值 | 备注 |
|---|---|---|---|---|---|
| paper-panel | letter/manuscript/postcard/memo | 有 | **缺** | — | 纸张实际由纸张标签与 `paperKind` 驱动，本件未参与主题页渲染 |
| key-grid | rounded-rect/round | 有 | **缺** | **无素材** | 2020s 预览回落 1920s |
| function-row | gold-line/gold-fill | 有 | **缺** | — | 未进主题页四行 |
| ruler | plain | 有 | **缺** | — | 未进主题页四行 |
| strike-guide | triangle | 有 | **缺** | — | 未进主题页四行 |
| basket | flat-line/metal-gradient | 有 | **缺** | **无素材** | 2020s 预览回落 1920s |
| lever | vertical-handle | 有 | **缺** | — | 未进主题页四行 |
| knob | metal-knurl/matte-black | 有 | **缺** | — | 缩略图通用（两张，无机型维） |
| body-panel | 4 个年代配色 | 有 | **缺** | **值本身缺 2020s-mint** | 回落 `1920s-black` 的直接原因 |
| ribbon-strip | black/red/blue | 有 | **缺** | — | 墨色由色带标签驱动 |

### 1.5 解锁与成就现状

- `CustomizePage.unlockedMachine(kind)` **恒返回 `true`**（第 9 批 F5 起机器永久全开）。
- `AchievementService` 的职责注释明确只做「达成落盘／弹窗排队」，**不出现「解锁」词汇，也没有机器解锁判定**；成就与机型无耦合。
- 即：改前「机器可用权」这一层实际上不存在——所有机器都开，所有变体对所有人都列。用户问的「把零件的可用权与机型解锁对应起来」，落到实现就是把「零件可用权」从「全局值域」改成「按当前机型」。

---

## 2. 对应关系设计

### 2.1 规则

1. **机器永久全开**：不再用成就开机器（`unlockedMachine` 保持恒 true）。
2. **零件可用权按机型定**：每台机对每件登记一个可用变体子集 `available[machine]`。
3. **缺省显式覆盖五台机**：`defaults` 必须含 `2020s-modern`；`defaultVariant` 在缺登记时**只在本机可用值里取第一个，绝不回落到别的机的缺省**。
4. **不可用变体＝隐藏**（二选一中的隐藏）。
   - 理由：本设计下没有「跨机解锁」这个动作（机器已永久全开），显示锁态会让用户以为还能解锁某条路径；隐藏则不制造不存在的期待，主题页每行只剩本机真正可用的件。
   - 反面代价：用户看不到「别的机有哪些涂装」。本批接受该代价，因为可用权本来就跟当前机型绑定；切机后整行会换成新机的可用集。
5. 读写链同一口径：`partVariant()` 读出时按可用权净化，`setPartVariant()` 写入时按可用权拒绝；旧的跨机偏好（如 1920s 上存过 `1950s-cream`）读出即回本机缺省，不需要迁移脚本。

### 2.2 每机可用变体表（本批实现）

| 件 | 1920s | 1930s | 1950s | 1960s | 2020s |
|---|---|---|---|---|---|
| paper-panel | letter/manuscript/postcard/memo | 同左 | 同左 | 同左 | 同左 |
| key-grid | rounded-rect / round | 同左 | 同左 | 同左 | 同左 |
| function-row | gold-line / gold-fill | 同左 | 同左 | 同左 | 同左 |
| ruler | plain | plain | plain | plain | plain |
| strike-guide | triangle | triangle | triangle | triangle | triangle |
| basket | flat-line / metal-gradient | 同左 | 同左 | 同左 | 同左 |
| lever | vertical-handle | 同左 | 同左 | 同左 | 同左 |
| knob | metal-knurl / matte-black | 同左 | 同左 | 同左 | 同左 |
| **body-panel** | **1920s-black** | **1930s-grey** | **1950s-cream** | **1960s-lightgrey** | **2020s-mint** |
| ribbon-strip | black / red / blue | 同左 | 同左 | 同左 | 同左 |

缺省（`defaults`，五机全覆盖）：

| 件 | 五机缺省 |
|---|---|
| paper-panel | letter |
| key-grid | rounded-rect |
| function-row | gold-line |
| ruler | plain |
| strike-guide | triangle |
| basket | flat-line |
| lever | vertical-handle |
| knob | metal-knurl |
| body-panel | 各机原生涂装（1920s-black／1930s-grey／1950s-cream／1960s-lightgrey／2020s-mint） |
| ribbon-strip | black |

设计口径说明：

- **机身配色是机型身份**（时代涂装），因此只有本机原生涂装可用，别的机型涂装对本机隐藏。这是本批唯一引入「不可用变体」的件，也是用户所说的「对应起来」最直接的落点。
- 其余九件是通用 token（帽形／字篮材质／旋钮面／墨色／纸纹），不登记 `available` 即五机全开；这是沿用设计稿 §3.4「跨机型自由搭配」的既有决定，不因本批收窄。
- 2020s 的机身色新增 `2020s-mint`（与 `MachineCatalog` 的 2020s tier base `#adc4b8` 同源），从此 2020s 有**自己的显式缺省**，不再借用 1920s 的黑。

---

## 3. 实现

### 3.1 `model/PartVariants.ets`

- `PartVariantSpec` 新增可选 `available?: Record<string, string[]>`（可用权表）。
- 十件的 `defaults` 全部补齐 `2020s-modern`。
- `body-panel` 新增 `2020s-mint`，`bodySlugOfVariant` → `2020s`，`bodyColorOfVariant` → `#adc4b8`。
- 新增 `availableVariants(part, machine)` 与 `isVariantAvailable(part, machine, value)`：
  - 未登记 `available` 的件 → 返回全部 `values`（五机全开）；
  - 登记了但本机无条目 → 返回空（本机无可用变体）。
- `defaultVariant`：有显式缺省用显式；没有时**只在本机可用值里取第一个**，取不到返回空，**删掉了 `s.values[0]` 的跨机兜底**。
- `sanitizeVariant`：改用 `isVariantAvailable` 校验，不可用值回本机缺省。

### 3.2 `services/CustomizeStore.ets`

- 新增 `partAvailableValues(part, machine)`，换装页唯一读取可用集的入口。
- `partVariant()` / `setPartVariant()` 仍走 `sanitizeVariant`，因此读、写、显示三处同一口径。
- `partValues()` 保留为「全值域」查询（管理／静态检查用），不改语义。

### 3.3 `components/CustomizePage.ets`

- 标准件标签的 `ForEach` 从「全局 `values`」改为 `CustomizeStore.partAvailableValues(part, this.machineSel)`。
- `ForEach` key 从 `part + ':' + v + ':' + partPreviewSlug(machineSel)` 改为 `part + ':' + v + ':' + this.machineSel`：2020s 与 1920s 的预览 slug 相同，旧 key 在切机时不会重建；改用原始机种保证切机后该行当帧重算。
- 选中态仍由本页 `@State partSel` 驱动，`onMachineKindProp` 里 `refreshPartSel()` 跟当前机走（沿用上一批修法）。

### 3.4 预览素材

- 新增 `entry/src/main/resources/rawfile/theme-preview/body-2020s.jpg`（320×160，深底圆角）。
- 来源：`ui-parts/topcover-panel-2020s-v1.png` 的真实烘焙面板左下干净区块（裁 `(300,370)-(1100,770)`，避开中上黑弧与两侧螺钉），保留真实拉丝纹理，未叠程序渐变。
- `tools/make-theme-preview-assets.py` 增加 2020s 机身分支与源素材校验；重跑后**其余 26 张缩略图逐字节未变**（仅新增 `body-2020s.jpg`）。

---

## 4. 打字页接线缺口（如实记，本批不动渲染）

四件标准件在打字页目前都没有真正生效的读取点，选中变体**不改变整机外观**：

| 变体 | 打字页现状 | 证据 |
|---|---|---|
| 键帽帽形 `key-grid` | `Index.capShape()` 读 store 并作为 `KeyGrid.capShape` 传入，但 `KeyGrid.ets` 只在 L86 声明 `@Prop capShape`，渲染分支仍硬编码 `shape: 'rounded-rect'`；**读取值未被消费** | `Index.ets` L1848／L5158；`KeyGrid.ets` L86、L308 |
| 字篮风格 `basket` | 打字页没有 `CustomizeStore.partVariant('basket', …)` 读取点；字篮由 `Parts26.basketFanImage()` 按机种取图 | 全仓 grep 无 basket 变体读取 |
| 旋钮面 `knob` | `Index.knobRawfile()` 读 store 后返回文件名，但**整个方法无调用点**（死代码） | `Index.ets` L1842 |
| 机身配色 `body-panel` | `Index.machineBodyColor()` 读 store 并映射色值，但**整个方法无调用点**；机身实际由 `tierToken(machineKind, …)` 与 `tierTile()` 按机种渲染 | `Index.ets` L1928 |
| 重绘触发 | `Index.partsRev` 只在 `onPickPart` 里自增，未作为任何组件 key／if 条件被消费 | `Index.ets` L240、L5335 |

**后续接线方案（建议单独立批，需重拍门图）**：

1. `KeyGrid` 渲染分支真正消费 `capShape`（按 `rounded-rect` / `round` 选帽形参数或素材）。
2. `Parts26` 增加 `basket` 变体读取（`flat-line` / `metal-gradient` 两套扇图的现有素材已在 `theme-preview` 的来源提交里，需评估是否重新入 HAP）。
3. `Index` 旋钮处改用 `knobRawfile()` 的输出（旋钮贴片已有 `ui-parts/knob-metal.png` / `knob-matteblack.png`）。
4. 机身色改由 `bodyColorOfVariant(partVariant('body-panel', machine))` 或按机型原生色驱动，二者取其一并统一。
5. 把 `partsRev` 接到打字页根节点（例如作为 `if` 分支 key 或 `@Watch`），保证主题页点选后返回打字页能重算。
6. 该批会改变打字页静止像素，必须按 AGENTS.md §5 仪式申请重拍基线；本批不重拍。

---

## 5. 真机实拍（4535–4544）

设备：平板 MLR-AL10 `192.168.5.133:42355`；手机 ADA-AL00U `2UCUT24724009680`。
构建：`assembleHap` 产出的 signed HAP，双机 `install -r` 后 `aa force-stop` → `aa start` 冷启。
截图均为设备原始分辨率，存 `docs/shots/`。

| 编号 | 设备 | 内容 | 验证点 |
|---|---|---|---|
| 4535 | 平板 | 标准件 · 1920s | 键帽 2／字篮 2／旋钮 2；机身只列 `1920s-black` |
| 4536 | 平板 | 机器 · 选中 2020s | 切机成功（金框与勾选移到 2020s） |
| 4537 | 平板 | 标准件 · 2020s | 机身只列 `2020s-mint`（**不再回落 1920s-black**）；键帽/字篮/旋钮可用 |
| 4538 | 手机 | 标准件 · 1920s | 同 4535（手机版式） |
| 4539 | 手机 | 机器 · 选中 2020s | 切机成功 |
| 4540 | 手机 | 标准件 · 2020s | 机身只列 `2020s-mint` |
| 4541 | 平板 | 标准件 · 2020s 点选 `matte-black` 旋钮 | 点选当帧金框移动 |
| 4542 | 平板 | 切回 1920s · 标准件 | 旋钮回到 `metal-knurl`、机身回到 `1920s-black`——选中态跟当前机走 |
| 4543 | 手机 | 2020s 点选 `matte-black` 后**冷启**再进主题页 | 旋钮仍 `matte-black`、机身仍 `2020s-mint`——store 已落盘 |
| 4544 | 平板 | 标准件 · 1960s | 机身只列 `1960s-lightgrey`（第三台机交叉验证） |

---

## 6. 门图 A/B（4545–4548）

- 状态：1920s、空纸、Courier Prime、拉链灯开暖光、App 前台停在打字机页。
- 基线（**未替换**）：平板 `docs/shots/3578_1920s_gate_tablet.png`；手机 `docs/shots/3579_1920s_gate_phone.png`。
- 连拍：4545/4546（平板 A/B）、4547/4548（手机 A/B），间隔 2s。

| 比对 | keyboard | frame_left | frame_mid | frame_right | 结果 |
|---|---|---|---|---|---|
| 平板 3578 vs A | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 平板 3578 vs B | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 平板 A vs B | 0.00% | 0.00% | 0.00% | 0.00% | PASS（静止） |
| 手机 3579 vs A | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 手机 3579 vs B | 0.00% | 0.00% | 0.00% | 0.00% | PASS |
| 手机 A vs B | 0.00% | 0.00% | 0.00% | 0.00% | PASS（静止） |

- 整图去掉顶部 5% 状态栏后：平板 3,891,200 px 中超阈 **0**（max 0）；手机 3,228,912 px 中超阈 **0**（max 0）。
- **增量差异只在主题页改动区**：打字页整图与基线逐像素一致，门图四区自然 0.00%。
- 详细数字见 `docs/evidence/audit/customize-parts-unlock-gate.txt`。

---

## 7. 单测

- 命令：`node --experimental-strip-types --test tools/tests/*.mjs`
- 基线（改动前，同一 worktree）：179 项 / pass 170 / fail 9。
- 改动后：**179 项 / pass 170 / fail 9**。
- 9 个失败逐条比对完全一致，**零新增、零修复**（沿用既有失败集，任务书要求「失败数与基线一致」）。
- 明细见 `docs/evidence/audit/customize-parts-unlock-tests.txt`。

---

## 8. 构建

- 命令：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap --no-daemon`
- 环境：DevEco 26，`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`
- 结果：**BUILD SUCCESSFUL in 23s 255ms**（CompileArkTS 12s 985ms，SignHap 4s 21ms，0 ERROR；仅存量 WARN）
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`（140,744,607 B）
- 前置：worktree 首次构建时 `ngf_framework` 未解析，执行 `ohpm install --all` 后通过；`oh_modules` 已被 `.gitignore` 忽略。

---

## 9. 已知限制与后续

1. **2020s 键帽/字篮缩略图仍回落 1920s**：仓内无 2020s 专属 `keycap-face*` / `basket-fan*` 变体素材（批 74 定 2020s 几何与色板同 1920s）。本批只保证「可用权与缺省」正确，不伪造素材。后续若要做真 2020s 缩略图，需先出素材再扩生成器。
2. **打字页四件变体未接线**：见 §4。这是历史缺口，不是本批引入；本批的范围明确不动渲染。选中值已经正确写入 store，后续接线即可生效。
3. **机身配色行只有一张卡**：可用权收窄后，每台机的「机身配色」只显示本机原生涂装（选中态即当前涂装）。这是「涂装＝机型身份」的直接结果；如产品希望保留跨机换漆，应把 `body-panel.available` 放开，但那就与「可用权按机型定」相冲突，需产品裁决。
4. **旧偏好兼容**：改前若在 1920s 上存过 `body-panel=1950s-cream`，本批读出即净化回 `1920s-black`；不做写回迁移，行为确定。
5. **未验项**：本批不涉及音效、动画手感、碰一碰，无相关主观验收。
6. **基线**：本批**未替换任何门图基线**；等 Kit 复核后如需重拍，按 AGENTS.md §5 仪式另起。

---

## 10. 提交与远端

- 本批代码与证据提交：`c8a29d6`（分支 `customize/parts-unlock-map`），未合 main。
- 批次提交 `c8a29d6`（代码与全部证据）首次推送后，`git ls-remote origin refs/heads/customize/parts-unlock-map` 与
  `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/customize/parts-unlock-map` 均返回
  `c8a29d62a6cd2262f7ac8762281f098e75ecaf2a`，与本地 HEAD 一致。
- 本 REPORT 的远端回执随后作为单独提交追加；追加后本地 HEAD 与远端分支仍保持一致。
- 等 Kit 复核；本批不自行替换基线、不合 main。
- 等 Kit 复核；本批不自行替换基线、不合 main。
