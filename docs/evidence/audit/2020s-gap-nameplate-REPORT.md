# REPORT：2020s 素材缺口与铭牌分机型批（theme/2020s-gap-nameplate）

- 分支：`theme/2020s-gap-nameplate`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\theme-2020s-gap-nameplate`）
- 基底：`origin/main` `4d79dfe`（开工前 `git rev-parse HEAD` = `4d79dfee340f…`，与协调方核对一致）
- 日期：2026-12-02
- 环境：DevEco 26（`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）；平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`（hdc 用 DevEco 自带）
- 方案：`docs/evidence/audit/2020s-gap-nameplate-proposal.md`（Kit 2026-12-02 批准；两处修正：① `nameplateYear` 未知机型返回空串，不回落 1920s；② 提交前恢复 `ngf_framework/BuildProfile.ets` 行尾伪修改）
- 范围：只补 2020s 缺失素材与铭牌文字分机型。**未动**：键帽图、打字页绘制（铭牌文字除外）、零件机型对应、成就文案、收藏图；门图基线未替换。

---

## 0. 结果速览

| 项 | 结果 |
|---|---|
| 缺口核对 | 三张 2020s 贴片全无；主题页无 2020s keygrid 预览（原借 1960s 图）；`body-2020s.jpg` 原取顶盖面板裁切；basket 预览无引用且文件已在 main 清理 |
| 2020s 贴片 | `tile-2020s-base/keybed/paperwell.png` 3 张，256×256，程序化生成，wrap 0.870–1.073 PASS |
| 2020s 键帽预览 | `theme-preview/keygrid-rounded-rect-2020s.jpg`（源 `cap3d-2020s-matte.png`） |
| body-2020s | 用 `tile-2020s-base.png` 按四机同法重生 |
| 铭牌 | 五机品牌行共用 `REGEN`；年份行 `/ 1920 /`、`/ 1930 /`、`/ 1950 /`、`/ 1960 /`、`/ 2020 /` |
| 构建 | A（4d79dfe）BUILD SUCCESSFUL，signed HAP 135,994,111 B；B（本批）BUILD SUCCESSFUL，136,129,222 B |
| 双机实拍 | 44 张，`docs/shots/4753–4796`（平板 4753–4774、手机 4775–4796） |
| 门图 A/B | 打字页五机×双机：keyboard／frame_left／frame_right 全部 **0.00% / max 0**；frame_mid 仅铭牌年份文字区变化。主题页四机与默认图 **0.00%**（>30 像素 0）；2020s 仅两张卡变化 |
| 单测 | `179 / 171 / 8`，改前改后完全一致、零新增失败（基线失败 8 项同集合） |
| 远端 | 已推 `theme/2020s-gap-nameplate`，`gh api` 核对远端 HEAD 与本地一致（见推送回执）；不合 main |

---

## 1. 缺口核对与生成方法（交付 1）

### 1.1 三张机身贴片

改前 `git ls-files 'entry/src/main/resources/rawfile/ui-parts/tile-*'` 实测只有四台老机 8 张（`base`／`keybed`），无任何 `tile-2020s-*`。四台老机的 `tile-*-paperwell.png` 已于 2026-11-26 `afadd7d`（B2 返工）因零引用删除；`tools/tile-gen.py` 仍保留三档 schema。

- 运行期引用核对：`MachineCatalog.tierTileRawfile()` 唯一调用方是 `Index.ets` 私有方法 `tierTile()`（L1934），而 `tierTile()` 全仓无调用点；贴片只被 `tools/make-theme-preview-assets.py` 的 `make_body()` 用作主题页缩略图来源。**本批不把贴片接进打字页渲染。**
- 生成方法（四机）：`tools/tile-gen.py`，PIL/numpy 程序化生成，每档 256×256 RGB；底色＝本档 token 色值；FFT 频域低通白噪声（σ=0.07，相关长度约 14px，严格周期无接缝），亮度调制 ±15%；固定种子可复现；`--check` 打印 wrap 残差（判据 ≤1.35）。
- 2020s 生成：同一 `make_tile()`／同一参数／同一 256×256；`TOKENS` 增 `2020s` 行，取 `MachineCatalog.TIER_TOKENS['2020s-modern']` 前三项：
  - `tile-2020s-paperwell.png` ← `#25201b`
  - `tile-2020s-base.png` ← **`#adc4b8`（薄荷绿；与 `PartVariants.BODY_COLORS['2020s-mint']` 同源）**
  - `tile-2020s-keybed.png` ← `#3b342b`
- 生成命令：`python -I tools/tile-gen.py --machines 2020s`（新增 `--machines` 过滤，避免顺手重生成四机贴片或复活已删的四机 paperwell 文件）。实测：

```
tile-2020s-paperwell.png     token=#25201b wrap=0.870 PASS
tile-2020s-base.png          token=#adc4b8 wrap=1.073 PASS
tile-2020s-keybed.png        token=#3b342b wrap=1.066 PASS
```

- 三张图 MD5：base `edb10055a7c5b4c0bb977896f74f4416`、keybed `f22af6810c4364a37a8b5067b713b0f2`、paperwell `d3d327dac1ac27e183e0e3e549a7112c`。

### 1.2 2020s 键帽预览

- 改前 `theme-preview/` 18 张：`topcover-*` 5、`keygrid-*` 8（4 机 × rounded-rect／round）、`body-*` 5；无 2020s keygrid。`CustomizePage.KEYGRID_PREVIEW['cap3d-2020s']` 原指 `keygrid-rounded-rect-1960s.jpg`。
- 现有 8 张 keygrid 的生成方法：`tools/make-theme-preview-assets.py` 从 `tools/contract-assets/ui-parts/keycap-face(-round)-<slug>.png` → `fit_center(264×264)` → `flatten_jpeg`（深底 `#241c16`，q88）。
- 2020s 无 `keycap-face*` 素材（该家族只有 4 机，且是画稿契约、不参与渲染）。本批改用真实运行图 `rawfile/ui-parts/cap3d-2020s-matte.png`（`KeyGrid` 2020s 分支同一张），走同一 `fit_center`＋`flatten_jpeg` 管线，输出 `theme-preview/keygrid-rounded-rect-2020s.jpg`（4,808 B，MD5 `e2e4ffa87335685969fc3c8fc4766cdd`）。不伪造 2020s `keycap-face`。

### 1.3 `body-2020s.jpg`

- 改前 `make_body()` 对 2020s 特例：取 `topcover-panel-2020s-v1.png` 左下 `(300,370)-(1100,770)` 800×400 裁切（横向拉丝面板质感），不是机身颗粒贴片。
- 本批删除特例，五机统一：`tile-<slug>-base.png` → `resize(320×160)` → 左上顶光／右下压暗渐变（±14 色阶）→ 圆角 18px → JPEG q90。`body-2020s.jpg` 8,310 B，MD5 `31a23706260b4dbe556f75d46c3ba2c4`。其余四机 `body-*.jpg` 重生成后逐字节未变（生成前后 MD5 对比，仅 body-2020s 与新增 keygrid 变化）。

### 1.4 主题页 basket 预览引用核对

- `theme-preview/` 无 `basket-*` 文件；`entry/src`／`tools` 检索 `basket-` 0 引用；`CustomizePage.PART_ROWS = ['key-grid','body-panel']` 无 basket 行；`make-theme-preview-assets.py` 无 basket 生成段。
- 8 张 `theme-preview/basket-*.jpg` 与 2 张 `knob-*.jpg` 已在 2026-12-01 清理批 `d4e35e6`（已在 main 祖先链上）删除并留档。
- **结论：无引用、文件已不存在，本批无剩余清理项，也未改任何运行期文件。**

---

## 2. 铭牌分机型（交付 2）

### 2.1 每机取值（实际实现）

| MachineKind | 品牌行 | 年份行 |
|---|---|---|
| `1920s-upright` | `REGEN` | `/ 1920 /` |
| `1930s-portable` | `REGEN` | `/ 1930 /` |
| `1950s-streamlined` | `REGEN` | `/ 1950 /` |
| `1960s-electric` | `REGEN` | `/ 1960 /` |
| `2020s-modern` | `REGEN` | `/ 2020 /` |

- 品牌行五机共用理由：`REGEN` 是用户参考设计稿给定文案（`topcover-design-draft.md` §Q2），仓内无第二品牌来源；五机是同一条虚构产品线的不同年代款式，共用厂牌、以年份区分型号；同时保住既有取证工具/引导的 `REGEN` 文本锚点。
- 年份取机型年代起始年，与 `MachineKind`／`MACHINE_FULL_LABEL` 同口径；不写真实品牌型号。

### 2.2 落点

`entry/src/main/ets/components/type26/TopCover26.ets`：

- 删除 `TOP_COVER_NAMEPLATE`／`TOP_COVER_NAMEPLATE_YEAR` 两个写死常量。
- 新增 `NAMEPLATE_BRAND = 'REGEN'` 与 `NAMEPLATE_YEAR_BY_MACHINE` 五机表；`nameplateYear(m)` 查表，**未知机型返回空串**（按 Kit 修正，不回落 1920s）。
- `Nameplate26.build()` 两处 Text 改为 `Text(NAMEPLATE_BRAND)`／`Text(nameplateYear(this.machine))`。
- 字号、字体（Courier Prime）、加粗斜体、`metalStyle(this.machine).nameplateText` 字色、铭牌底图、x36%/y48%/w28%/h37% 位置尺寸全部未动；只换文字字符串来源。

---

## 3. 实现清单（交付 2）

| 文件 | 改动 |
|---|---|
| `entry/src/main/resources/rawfile/ui-parts/tile-2020s-base.png` | 新增 256×256 RGB |
| `entry/src/main/resources/rawfile/ui-parts/tile-2020s-keybed.png` | 新增 256×256 RGB |
| `entry/src/main/resources/rawfile/ui-parts/tile-2020s-paperwell.png` | 新增 256×256 RGB |
| `entry/src/main/resources/rawfile/theme-preview/keygrid-rounded-rect-2020s.jpg` | 新增 264×264 |
| `entry/src/main/resources/rawfile/theme-preview/body-2020s.jpg` | 同名替换（新贴片＋渐变） |
| `entry/src/main/ets/components/CustomizePage.ets` | `KEYGRID_PREVIEW['cap3d-2020s']` 改指新图；同步注释 |
| `entry/src/main/ets/components/type26/TopCover26.ets` | 铭牌文字改分机型表 |
| `tools/tile-gen.py` | 增 2020s token 行、`--machines` 过滤、种子按机型固定、docstring 修正 |
| `tools/make-theme-preview-assets.py` | keygrid 增 2020s 分支；body 五机统一用 tile；`--check` 更新；删除无用的 `SLUG_FALLBACK` |
| `tools/_2020s_gap_shots.py` | 本批双机 A/B 实拍脚本 |
| `tools/_2020s_gap_analyze.py` | 本批门图/像素分析脚本 |
| `tools/_2020s_gap_montage.py` | 本批证据拼图脚本 |

- 生成命令：`python -I tools/tile-gen.py --machines 2020s`；`python -I tools/make-theme-preview-assets.py`（`--check` 通过：顶盖 20、键帽契约 8、2020s 帽图 1、机身贴片 5）。
- `theme-preview/` 由 18 张增至 19 张；HAP 内 `resources/rawfile/theme-preview/` 实测 19 个文件，新增 3 张 tile 与 1 张 keygrid 均在包内。
- 未把贴片接进运行时：`tierTile()` 仍无调用点。

---

## 4. 构建与安装（交付 3）

- A（改动前构建，HEAD `4d79dfe`）：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap` → **BUILD SUCCESSFUL in 17 s 604 ms**；signed HAP **135,994,111 B**，MD5 `8918c22b9e34d373faa0277d7886b375`。
- B（本批构建）：**BUILD SUCCESSFUL in 9 s 148 ms**；signed HAP **136,129,222 B**（+135,111 B），MD5 `ed1babbb7e52e54c815100953872a3ce`。
- 双机 `install -r` 均成功（A、B 各一次；脚本日志见 `2020s-gap-shots-tablet.txt`／`2020s-gap-shots-phone.txt`）。
- `ngf_framework/BuildProfile.ets` 在构建后出现行尾伪修改，已在提交前 `git checkout -- ngf_framework/BuildProfile.ets` 恢复；本批提交不含该文件。
- 完整构建记录：`docs/evidence/audit/2020s-gap-nameplate-build.txt`。

---

## 5. 双机实拍（交付 3）

44 张，编号连续 `4753–4796`，全部为最终构建（B）或同会话改动前构建（A）实拍：

| 设备 | A 打字页 5 机 | A 主题默认 | A 主题标准件 5 机 | B 打字页 5 机 | B 主题默认 | B 主题标准件 5 机 |
|---|---|---|---|---|---|---|
| 平板 MLR-AL10 | 4753–4757 | 4758 | 4759–4763 | 4764–4768 | 4769 | 4770–4774 |
| 手机 ADA-AL00U | 4775–4779 | 4780 | 4781–4785 | 4786–4790 | 4791 | 4792–4796 |

- 铭牌五机拼图（B 构建）：`docs/evidence/audit/2020s-gap-nameplates-tablet-B.png`、`2020s-gap-nameplates-phone-B.png`。五机均显示 `REGEN`＋对应年代年份（1920/1930/1950/1960/2020），文字颜色随 `metalStyle` 分机型。
- 主题页 2020s 两卡 A/B 拼图：`2020s-gap-theme-parts-2020s-tablet-AB.png`、`2020s-gap-theme-parts-2020s-phone-AB.png`。A 为旧 1960s 帽图＋顶盖面板裁切，B 为 2020s 真实帽图＋新贴片渐变。
- 逐机状态 JSON：`2020s-gap-shots-state-tablet.json`、`2020s-gap-shots-state-phone.json`（含 `MainScreen: parts`／`Stage26: zone` hilog）。

---

## 6. 门图与像素验收（交付 3）

口径：A＝改动前构建（4d79dfe），B＝本批构建；同设备同会话 A/B 增量对照，**未替换任何门图基线**。阈值 30（max 通道差），区域按 `tools/gate-compare.py` legacy 四区；状态栏（顶部 5%，平板/手机均取 140px）排除。完整数据：`2020s-gap-gate-tablet.json`／`2020s-gap-gate-phone.json`、`2020s-gap-pixels-tablet.txt`／`2020s-gap-pixels-phone.txt`。

### 6.1 打字页五机 A/B

| 设备 | 机型 | keyboard | frame_left | frame_mid | frame_right | 差异 bbox（状态栏外） | 铭牌区外 >30 |
|---|---|---|---:|---:|---:|---|---:|
| 平板 | 1920s | 0.00% / 0 | 0.00% / 0 | 0.04% / 145 | 0.00% / 0 | [800,1181,816,1200] | 0 |
| 平板 | 1930s | 0.00% / 0 | 0.00% / 0 | 0.02% / 206 | 0.00% / 0 | [801,1181,814,1198] | 0 |
| 平板 | 1950s | 0.00% / 0 | 0.00% / 0 | 0.03% / 181 | 0.00% / 0 | [802,1180,814,1198] | 0 |
| 平板 | 1960s | 0.00% / 0 | 0.00% / 0 | 0.03% / 169 | 0.00% / 0 | [802,1180,815,1197] | 0 |
| 平板 | 2020s | 0.00% / 0 | 0.00% / 0 | 0.10% / 212 | 0.00% / 0 | [767,1180,816,1199] | 0 |
| 手机 | 1920s | 0.00% / 0 | 0.00% / 0 | 0.06% / 171 | 0.00% / 0 | [608,1419,632,1440] | 0 |
| 手机 | 1930s | 0.00% / 0 | 0.00% / 0 | 0.03% / 195 | 0.00% / 0 | [615,1419,630,1439] | 0 |
| 手机 | 1950s | 0.00% / 0 | 0.00% / 0 | 0.05% / 177 | 0.00% / 0 | [614,1418,632,1439] | 0 |
| 手机 | 1960s | 0.00% / 0 | 0.00% / 0 | 0.05% / 186 | 0.00% / 0 | [615,1418,630,1440] | 0 |
| 手机 | 2020s | 0.00% / 0 | 0.00% / 0 | 0.17% / 185 | 0.00% / 0 | [573,1418,630,1440] | 0 |

- 五机 A/B 差异并集 bbox（铭牌年份文字区）：平板 `[767,1180,816,1200]`、手机 `[573,1418,632,1440]`。
- 铭牌区外 >30 像素：十组全部 0；区外 >0 像素最大 27（平板）／26（手机），均为 `snapshot_display` JPEG 重编码微噪（低于阈值 30），不构成可见变化。
- 结论：打字页除铭牌年份文字外像素未动；车架左/右区与键盘区全部 0.00%。

### 6.2 主题页标准件 A/B

| 设备 | 机型 | 状态栏外 >30 像素 | max 通道差 | 判定 |
|---|---|---:|---:|---|
| 平板 | 1920s | 0 | 5 | 0.00%（JPEG 微噪） |
| 平板 | 1930s | 0 | 5 | 0.00%（JPEG 微噪） |
| 平板 | 1950s | 0 | 0 | 0.00% |
| 平板 | 1960s | 0 | 0 | 0.00% |
| 平板 | 2020s | 11,879 | 237 | 仅两张卡变化：keygrid 簇 `[97,673,238,815]`、body 簇 `[60,988,278,1098]` |
| 手机 | 1920s | 0 | 0 | 0.00% |
| 手机 | 1930s | 0 | 4 | 0.00%（JPEG 微噪） |
| 手机 | 1950s | 0 | 7 | 0.00%（JPEG 微噪） |
| 手机 | 1960s | 0 | 4 | 0.00%（JPEG 微噪） |
| 手机 | 2020s | 23,619 | 232 | 仅两张卡变化：keygrid 簇 `[145,1008,338,1201]`、body 簇 `[86,1454,398,1611]` |

- 主题页机器标签默认图 A/B：平板 `>30=0、>0=0、max=0`；手机 `>30=0、>0=1295、max=7`（JPEG 微噪），均 0.00%。
- 结论：2020s 两张卡变化是本批改动本身（独立帽图＋新贴片机身卡）；其余四机与默认图 0.00%。

---

## 7. 单测（交付 3）

```
node --experimental-strip-types --test --test-reporter=tap tools/tests/*.mjs
改前（4d79dfe）：# tests 179 / # pass 171 / # fail 8 / # skipped 0
改后（本批）：  # tests 179 / # pass 171 / # fail 8 / # skipped 0
失败集合逐项 diff：完全一致，零新增。
```

- 8 项既有失败（与基线同集合）：`arch-single-drive-p20`、`字号：范围 12–26…`、`生效字号：userSize<=0／NaN…`、`CustomizePage：两个入口行…`、`frame-clock-p17`、`gpu-crash-fix`、`anchorId 全仓唯一…`、`SettingsPage / SettingsRow：每日目标行`。
- 完整 TAP：`2020s-gap-nameplate-tests-pre.txt`、`2020s-gap-nameplate-tests-post.txt`。

---

## 8. 未动项与已知限制

1. **贴片不进运行时**：`tierTile()` 仍无调用点；三张 2020s 贴片与四机贴片一样只作素材齐全与主题预览来源。
2. **四机贴片保持现状**：现有四机 `tile-*-base/keybed.png` 仍是批 28/32 的旧 token 色（批 75 只改 `MachineCatalog` base token，未重生成，因零引用）；本批不重生成、不改动，避免超出范围。
3. **四机 paperwell 贴片不在仓**：2026-11-26 已按零引用删除；本批按任务书补齐 2020s 三档（含 paperwell），但不复活四机 paperwell。
4. **2020s 键帽预览源**：`cap3d-2020s-matte.png` 是 3D 运行图（含侧壁与阴影），与四机的平面 `keycap-face` 画稿契约在观感上略有差异；这是仓内唯一真实 2020s 帽图，不伪造 `keycap-face-2020s`。
5. **铭牌品牌行共用**：五机均 `REGEN`，只有年份行分机型；若后续要求每机独立品牌名，需产品另给文案。
6. **未知机型**：`nameplateYear` 返回空串（Kit 修正口径），不回落 1920s；现有五机均显式登记。
7. **基线未替换**：门图只做同会话 A/B 增量，未改 `docs/shots` 任何既有基线文件。
8. **basket 清理**：已在 main 的 `d4e35e6` 完成，本批无文件可删、无引用改动。

---

## 9. 提交与远端（交付 4）

- 本批提交与远端 HEAD 见 `docs/evidence/audit/2020s-gap-nameplate-push-receipt.txt`；推送后以 `gh api repos/DaLongZhuaZi/carriagereturn/git/ref/heads/theme/2020s-gap-nameplate` 核对远端 ref 与本地 HEAD 一致。
- 不合 main，等 Kit 复核。
