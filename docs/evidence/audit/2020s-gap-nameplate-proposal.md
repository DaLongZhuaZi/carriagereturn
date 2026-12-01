# 2020s 素材缺口与铭牌分机型批 — 审计与方案（待 Kit 审）

- 分支：`theme/2020s-gap-nameplate`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\theme-2020s-gap-nameplate`）
- 基底：`origin/main` `4d79dfe`（开工前 `git rev-parse HEAD` = `4d79dfee340f…`，与协调方核对一致）
- 日期：2026-12-02
- 范围：只补 2020s 缺失素材与铭牌文字分机型。**不动**：键帽图、打字页绘制（铭牌文字除外）、零件机型对应、成就文案、收藏图；打字页除铭牌文字外像素不动。
- 证据口径：本方案所有"现状"均在 4d79dfe 工作树上用 `git ls-files`／`find`／源码检索实测；实施后另出 REPORT 与实拍。

---

## 1. 2020s 缺口清单核对（改前 4d79dfe）

### 1.1 三张机身贴片

`git ls-files 'entry/src/main/resources/rawfile/ui-parts/tile-*'` 实测：当前只有四台老机的 8 张 `tile-<machine>-{base,keybed}.png`，**没有任何 `tile-2020s-*`**：

| 期望文件 | 现状 | 运行期引用 |
|---|---|---|
| `rawfile/ui-parts/tile-2020s-base.png` | 不存在 | 无 |
| `rawfile/ui-parts/tile-2020s-keybed.png` | 不存在 | 无 |
| `rawfile/ui-parts/tile-2020s-paperwell.png` | 不存在 | 无 |

补充事实（须在 REPORT 写明，避免"四机都有三张"的误读）：

- 四台老机的 `tile-*-paperwell.png` 已于 2026-11-26 `afadd7d`（B2 返工）因零引用删除，当前 main 只剩 `base`／`keybed` 两档；`tools/tile-gen.py` 仍保留三档 schema（`paperwell/base/keybed`），可重生成三档。
- 贴片运行期确实无引用：`MachineCatalog.tierTileRawfile()` 的唯一调用方是 `Index.ets` 的私有方法 `tierTile()`（L1934），而 `tierTile()` **全仓无调用点**。本批不把贴片接进打字页渲染。
- 贴片的真实用途只有一处：`tools/make-theme-preview-assets.py` 的 `make_body()` 用 `tile-<slug>-base.png` 生成主题页"机身配色"缩略图（`theme-preview/body-<slug>.jpg`）。

### 1.2 主题页键盘帽形预览

`entry/src/main/resources/rawfile/theme-preview/` 现有 18 张：`topcover-*` 5、`keygrid-*` 8（4 机 × rounded-rect／round）、`body-*` 5。**没有 `keygrid-*-2020s.jpg`**。

`CustomizePage.ets` 的 `KEYGRID_PREVIEW` 显式写：

```
'cap3d-2020s': 'theme-preview/keygrid-rounded-rect-1960s.jpg',
```

即 2020s 的"键盘帽形"卡片当前借 1960s 方帽图（`parts/model-map` 批按 Kit 2026-12-02 审阅纠正的临时口径）。这是本批要补的缺口：2020s 有真实运行期帽图 `ui-parts/cap3d-2020s-matte.png`（503×512 RGBA），只是没有主题页缩略图。

### 1.3 机身配色 `body-2020s.jpg`

文件存在，但生成来源不对：`make-theme-preview-assets.py` 对 2020s 走特例——取 `topcover-panel-2020s-v1.png` 左下 `(300,370)-(1100,770)` 的 800×400 面板区块裁切，**不是机身颗粒贴片**（其余四机用 `tile-<slug>-base.png` + 左上顶光／右下压暗渐变，320×160）。因此 `body-2020s.jpg` 现在是横向拉丝面板质感，与其他四机的细颗粒机身卡不同源。补出 `tile-2020s-base.png` 后即可用其余四机同法重生。

### 1.4 主题页 basket 预览图引用核对

- `entry/src/main/resources/rawfile/theme-preview/` **没有** `basket-*` 文件（18 张清单见 §1.2）。
- 全仓 `entry/src`／`tools` 检索 `basket-`（含 `theme-preview/basket`、`basket-flat-line`、`basket-metal-gradient`）：**0 个引用**。`CustomizePage.PART_ROWS = ['key-grid','body-panel']`，无 basket 行；`make-theme-preview-assets.py` 无 basket 生成段。
- 8 张 `theme-preview/basket-*.jpg` 与 2 张 `knob-*.jpg` 已在 2026-12-01 清理批 `d4e35e6`（`cleanup/remove-basket-knob-typebar`，已在 main 祖先链上）删除并留档；`CustomizePage` 对应分支和生成器段同批删除。
- **结论：无引用、文件已不存在，本批无剩余清理项，也无运行期文件需要改动。** REPORT 里记录该核对结果即可。

### 1.5 其他 2020s 素材核对（不在本批缺口）

- `topcover-{panel,dial,odometer,nameplate,wheel}-2020s-v1(-wide).png` 五件齐全（2020s 顶盖小样已有），本批不动。
- `cap3d-2020s-matte.png`／`cap3d-space-2020s.png` 已有，打字页键帽正常；本批只做主题页缩略图，不改键帽图。

---

## 2. 四机贴片与键盘帽形预览的生成方法

### 2.1 四机机身贴片：程序化生成器 `tools/tile-gen.py`

- 不是手工图，是 **PIL/numpy 程序化生成**：每档 256×256 RGB，底色＝本档 token 色值；噪声为 FFT 低通白噪声（`σ=0.07`，相关长度约 14px，严格周期无接缝），亮度调制 ±15%（灰度标量场乘到 token 上，与色值解耦、无几何）。
- 随机种子固定（从 2800 起逐张递增），同输入同输出，可复现；`--check` 打印每张的 wrap 残差（判据 ≤1.35）。
- 输出命名 `ui-parts/tile-<machine>-<tier>.png`；tier 顺序 `paperwell/base/keybed`。
- 当前脚本的 `TOKENS` 表是批 28（24 号稿 §2.1）的四机值，早于批 75 把 `TIER_TOKENS.base` 改成各机真实年代色；四机贴片因零引用一直未重生成（**现有四机 `tile-*-base.png` 的均值仍是旧 token 色**，见下）。本批不重生成、不改动四机贴片文件。

### 2.2 2020s 贴片生成方法与薄荷色系取色来源（建议）

- **方法**：沿用 `tools/tile-gen.py` 同一函数 `make_tile()`（同一噪声参数、同一 256×256、同一 ±15%、同一种子序列风格），在 `TOKENS` 增加 `2020s` 行，并加 `--machines` 过滤参数，只生成 2020s 三张（避免顺手重生成四机贴片或复活已删的四机 paperwell 文件）。
- **取色来源（唯一权威）**：`entry/src/main/ets/model/MachineCatalog.ets` 的 `TIER_TOKENS['2020s-modern'] = ['#25201b', '#adc4b8', '#3b342b', '#5e5e5e']`（顺序 `paperwell/base/keybed/steel`）。本批三档取前三项：
  - `tile-2020s-paperwell.png` → `#25201b`
  - `tile-2020s-base.png` → **`#adc4b8`（薄荷绿；与 `PartVariants.BODY_COLORS['2020s-mint']` 同源，即 2020s 机身色）**
  - `tile-2020s-keybed.png` → `#3b342b`
- 说明：2020s 是当前唯一保留薄荷色的机型（批 75 其余四机 base 改回真实年代色）；"薄荷色系取色来源"即上述 `#adc4b8`，不是从 `topcover-panel-2020s-v1.png` 目测取色，也不新造颜色。
- 产物只作素材齐全与主题预览来源，**不接线**、不新增运行期引用。

### 2.3 键盘帽形预览：`tools/make-theme-preview-assets.py`

- 现有 8 张 `keygrid-<variant>-<slug>.jpg` 的生成方法：从 `tools/contract-assets/ui-parts/keycap-face(-round)-<slug>.png`（4 机画稿契约样张）`load_rgba()` → `fit_center(src, 264, 264)` 等比缩放居中到透明 264×264 → `flatten_jpeg()` 压到深底 `#241c16`，质量 88。确定性、无随机。
- **2020s 没有 `keycap-face*` 素材**（该家族只有 4 机，且是画稿契约、不参与渲染）。因此 2020s 预览的源改用**真实运行期帽图** `entry/src/main/resources/rawfile/ui-parts/cap3d-2020s-matte.png`（503×512 RGBA，`KeyGrid` 2020s 分支实际使用的就是它），仍走同一个 `fit_center(264×264)`＋`flatten_jpeg` 管线，输出 `theme-preview/keygrid-rounded-rect-2020s.jpg`。这是"真实件缩略图"，不是程序画的占位图，也不伪造 2020s `keycap-face`。
- `CustomizePage.KEYGRID_PREVIEW['cap3d-2020s']` 改指 `'theme-preview/keygrid-rounded-rect-2020s.jpg'`；其余四机映射不动。

### 2.4 `body-2020s.jpg` 重生

- 把 `make_body()` 的 2020s 特例删掉，改为五机统一：`tile-<slug>-base.png` → `resize(320×160)` → 叠同一条左上顶光／右下压暗渐变（±14 色阶）→ 圆角 18px → JPEG q90。
- 四机 `body-*.jpg` 由同一脚本原样重生成，目标字节应与改前逐字节相同（脚本确定性；若出现字节差会在 REPORT 里说明并只保留 2020s 的变更）。
- 输出仍为 `theme-preview/body-2020s.jpg`（同名替换），主题页 `partPreviewPath('body-panel','2020s-mint')` 无需改代码。

---

## 3. 铭牌分机型方案（建议）

### 3.1 每机取值表

| MachineKind | 品牌行 | 年份行 |
|---|---|---|
| `1920s-upright` | `REGEN` | `/ 1920 /` |
| `1930s-portable` | `REGEN` | `/ 1930 /` |
| `1950s-streamlined` | `REGEN` | `/ 1950 /` |
| `1960s-electric` | `REGEN` | `/ 1960 /` |
| `2020s-modern` | `REGEN` | `/ 2020 /` |

- 年份一律取机型年代的起始年（`MachineKind` 的 `1920s/1930s/1950s/1960s/2020s` 前缀），与 `MACHINE_FULL_LABEL`（1920s 直立式…2020s 现代式）同口径；不写真实品牌型号。
- 字号、字体（Courier Prime）、加粗斜体、`metalStyle(this.machine).nameplateText` 字色、铭牌底图、x36%/y48%/w28%/h37% 位置尺寸全部不变；本批只换两行 Text 的字符串来源。

### 3.2 品牌行为什么五机共用 `REGEN`（理由）

1. `REGEN` 是用户 2026-11-30 参考设计稿给定的品牌文案（`topcover-design-draft.md` §Q2 默认 `REGEN / 1980 /`），仓内没有第二品牌来源；自造 1930s/1950s 等独立品牌名没有依据，也违背"素材不得含品牌/型号"的既有规范（铭牌文字虽然是代码层，但同样不应编造真实品牌）。
2. 五台机是同一条产品线的不同年代款式，共用厂牌、以年份区分型号，符合真实打字机铭牌"厂牌＋年份"的惯例。
3. 共用品牌行保住既有取证工具/引导脚本的 `REGEN` 文本锚点（`tools/_topcover_opt_dev.py`、`_topcover_stage1.py`、`_topcover_removefork_shots.py`、`_ach_popup.py` 等），不会引入与本批无关的工具回归；只有年份行随机型变化，视觉上仍满足"铭牌文字每机不同"。

### 3.3 落点与数据结构（建议）

`entry/src/main/ets/components/type26/TopCover26.ets` 顶层：

```ts
/** 铭牌品牌行：五机共用（理由见 2020s-gap-nameplate-proposal.md §3.2）。 */
const NAMEPLATE_BRAND: string = 'REGEN';
/** 铭牌年份行：与机型年代一致；未知机型回落 1920s。 */
const NAMEPLATE_YEAR_BY_MACHINE: Record<string, string> = {
  '1920s-upright': '/ 1920 /',
  '1930s-portable': '/ 1930 /',
  '1950s-streamlined': '/ 1950 /',
  '1960s-electric': '/ 1960 /',
  '2020s-modern': '/ 2020 /',
};
function nameplateYear(m: MachineKind): string {
  const v: string | undefined = NAMEPLATE_YEAR_BY_MACHINE[m as string];
  return v !== undefined ? v : NAMEPLATE_YEAR_BY_MACHINE['1920s-upright'];
}
```

`Nameplate26.build()` 中两处 `Text(TOP_COVER_NAMEPLATE)` / `Text(TOP_COVER_NAMEPLATE_YEAR)` 改为 `Text(NAMEPLATE_BRAND)` / `Text(nameplateYear(this.machine))`；删除旧的两个写死常量。除文字外零改动。

---

## 4. 实施步骤（待审后执行）

1. `tools/tile-gen.py`：`TOKENS` 增 `2020s` 三档（`#25201b/#adc4b8/#3b342b`）；加 `--machines` 过滤；执行 `python -I tools/tile-gen.py --machines 2020s` 生成 3 张 256×256 贴片。
2. `tools/make-theme-preview-assets.py`：`make_keygrid()` 增 2020s 分支（源 `cap3d-2020s-matte.png`，264×264，输出 `keygrid-rounded-rect-2020s.jpg`）；`make_body()` 删 2020s 顶盖面板特例、五机统一用 `tile-*-base.png` + 渐变；执行脚本重生 18→19 张缩略图（只新增 1 张、替换 `body-2020s.jpg`，其余不变）。
3. `CustomizePage.ets`：`KEYGRID_PREVIEW['cap3d-2020s']` 改指新图；删除注释里"借 1960s 图"的已知限制说明，改为 2020s 原生预览。
4. `TopCover26.ets`：按 §3.3 换铭牌文字来源。
5. 双机实拍与门图 A/B（同会话改动前构建 vs 本批构建）；单测；REPORT。

## 5. 预期差异定位（供门图判定）

- **打字页**：仅铭牌文字区域的像素变化（车架中区内的铭牌框内）；`frame_left`／`frame_right`／`keyboard` 三区必须 0.00%。五机铭牌文字各不相同且年份与年代一致。
- **主题页标准件**：2020s 的"键盘帽形"卡（换新图）与"机身配色"卡（新贴片渐变）两处变化；其余四机标准件卡与默认图 0.00%。
- **主题页机器标签**：顶盖小样不含文字，五机均不变（`topcover-*.jpg` 不重生）。

## 6. 不动项与已知限制

- 不动：键帽图（`cap3d-*`）、打字页绘制代码（仅 `TopCover26` 铭牌字符串）、零件机型对应（`PartVariants`／`PartContract`）、成就文案、收藏图、门图基线（不自行替换）。
- 贴片不进运行时：`tierTile()` 仍是无调用死代码；本批只保证素材齐全和主题预览来源正确。
- 四机贴片保持现状（旧 token 色、只有 base/keybed）；这是历史遗留，不作为本批改动对象，REPORT 记录。
- `theme-preview` 的 basket 清理已在 main 的 `d4e35e6` 完成，本批无清理动作。

## 7. 待 Kit 确认的问题

1. 品牌行五机共用 `REGEN` 是否认可？（理由见 §3.2）
2. 年份行取 `/ 1920 /`、`/ 1930 /`、`/ 1950 /`、`/ 1960 /`、`/ 2020 /` 是否认可？
3. 2020s 键帽预览源用真实运行图 `cap3d-2020s-matte.png`（而非补画 `keycap-face-2020s`）是否认可？
4. 2020s 三档贴片取 `TIER_TOKENS['2020s-modern']` 前三项（paperwell `#25201b`／base `#adc4b8`／keybed `#3b342b`）是否认可？
