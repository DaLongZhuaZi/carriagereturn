# 清理批盘点：字篮／旋钮／字杆三件（基底 7e0fca7）

> 2026-12-01 · cleanup/remove-basket-knob-typebar · 盘点口径：`git grep -n -i -E "basket|knob|typebar" 7e0fca7 -- entry/src tools assets ngf_framework`，
> 排除 `knurl`（滚花轮，另一件，未动）与构建产物 `entry/build/**`。本文件只做盘点，不改任何历史文档。

## 1. 汇总

| 类别 | 命中行数 | 文件数 | 处理 |
|---|---:|---:|---|
| 代码 | 109 | 15 | 删除零件本体；顶盖槽位改名（旧名不再出现） |
| 素材／资源 | 38 | 1 | 素材文件删除；ASSET-MANIFEST.md 属历史文档，保留 |
| 工具／单测 | 82 | 23 | 生成器删两段；工具 dump id／变量改名；旧单测改写 |
| vendored 框架 | 5 | 1 | SDK 系统符号名，红线例外①，不动 |
| **合计** | **234** | **40** | — |

## 2. 素材文件（HEAD 已跟踪，文件名含三词）

| 文件 | 字节 | 处置 |
|---|---:|---|
| `entry/src/main/resources/rawfile/theme-preview/basket-flat-line-1920s.jpg` | 21,204 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-flat-line-1930s.jpg` | 21,303 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-flat-line-1950s.jpg` | 23,349 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-flat-line-1960s.jpg` | 21,025 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-metal-gradient-1920s.jpg` | 19,699 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-metal-gradient-1930s.jpg` | 22,801 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-metal-gradient-1950s.jpg` | 26,559 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/basket-metal-gradient-1960s.jpg` | 22,321 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/knob-matte-black.jpg` | 6,428 | 删除 |
| `entry/src/main/resources/rawfile/theme-preview/knob-metal-knurl.jpg` | 13,656 | 删除 |
| `entry/src/main/resources/rawfile/typebar/1920s-typebar-vertical.png` | 662,829 | 删除 |
| `entry/src/main/resources/rawfile/typebar/1930s-portable-typebar-vertical.png` | 488,743 | 删除 |
| `entry/src/main/resources/rawfile/typebar/1950s-streamlined-typebar-vertical.png` | 830,025 | 删除 |
| `entry/src/main/resources/rawfile/typebar/1960s-electric-typebar-vertical.png` | 784,897 | 删除 |
| `entry/src/main/resources/rawfile/ui-parts/knob-matteblack.png` | 472,810 | 删除 |
| `entry/src/main/resources/rawfile/ui-parts/knob-metal.png` | 1,171,441 | 删除 |
| `tools/contract-assets/ui-parts/basket-fan-1920s.png` | 1,664,285 | 删除 |

说明：`docs/shots/*`、`docs/evidence/*.jpeg`、`docs/previews/*` 里的同名文件是历史取证截图／预览，按「历史文档只列不改」保留，不在此表（它们不在 entry/src、tools、assets、ngf_framework 范围内）。

## 3. 调用链

### 3.1 字杆（typebar）

- 组件：`components/TypebarLayer.ets`（通用两机版）＋ `machines/1920s/TypebarLayer.ets`／`machines/1930s/TypebarLayer1930.ets`／`machines/1950s/TypebarLayer.ets`／`machines/1960s/TypebarLayer.ets`，共 5 个文件；均由 `machines/1920s/TypebarAssembly1920.ets` 组装，但**该总成在 Index 无任何 import／挂载**（基线即死代码，真机不可见）。
- 素材：`rawfile/typebar/*-vertical.png` 4 张（各机一张 2048×2048 透明 PNG）。
- 击打链（Index）：`queueChar` → `armStrike`（85ms 帧时钟）→ `tickFrame` 写 `strikePhase` → `onStrikeArrive` → `landHead`；`strikePhase` 仅透传 Carriage26 → PaperPanel26 的 `@Prop`，**PaperPanel26 内无任何读取**（基线即无效视觉参数）。本批删除 `strikePhase`／`strikeTick` 与 5 个 Typebar 组件、4 张素材；落字泵（`armStrike`／`strikeAtMs`／`onStrikeArrive`）保留，打字时序不变。

### 3.2 旋钮（knob）

- 登记：`PartVariants.part='knob'`（metal-knurl★／matte-black）、`PartContract.id='knob'`（含 knobD／knobMargin 几何）、`CustomizePage.PART_ROWS` 与 `partPreviewPath`、`Index.knobRawfile()`（变体→贴图）。
- 动画：`Index.knobAngle`（@State）由 `advancePaperOneLine`／换纸两段各 +180°／+perLineDeg 写入；**无任何组件读取**，只进 hilog。`onKnobAdvance()` 无调用方（死入口）；`perLineDeg()` 仅被它调用。
- 占位几何：`Index.knobD()=Hc×0.92` 只参与 `baseW=paperWidth+2×knobD` 与 `baseLeftRel=(stageWidth−paperWidth)/2−knobD`（底座／沟槽／铭牌／支架／拨杆的公共左缘）；`knobDVp26()` 无调用方。`CanvasGeometry.knobDOf/baseWOf/baseLeftOf` 无调用方。
- 素材：`rawfile/ui-parts/knob-metal.png`／`knob-matteblack.png`、`rawfile/theme-preview/knob-*.jpg` 2 张、`tools/contract-assets` 无 knob 样张。

### 3.3 字篮（basket）与顶盖槽位

- 零件登记：`PartVariants.part='basket'`（flat-line★／metal-gradient）、`PartContract.id='basket'`（H_basket）、`CustomizePage.PART_ROWS`／`partPreviewPath`、`MachineCatalog.basketAspect`（5 机各一值，无消费者）。
- 槽位（**在用，改名不删**）：`Stage26.StageLayout.basketH`＋`@BuilderParam basketZone` → `Index.stageBasket()` → `TopCover26`（顶盖）；`Index` dump id `p26_basket` 被 19 个取证工具引用。本批改名为 `topCoverH`／`topCoverZone`／`stageTopCover()`／`p26_top_cover`，权重 320:138 与数值不变。
- 素材：`rawfile/theme-preview/basket-*.jpg` 8 张、`tools/contract-assets/ui-parts/basket-fan-1920s.png` 1 张；`rawfile/ui-parts/basket-*.png` 已在 W4 清理批删除（历史）。

## 4. 史实文案（只列不改；用户 2026-12-01 定保留）

`entry/src/main/resources/base/element/string.json` 三处 `machine_info` 描述含「字杆」：

- `machine_info_1920s`（第 121 行）：「…字杆篮在纸前扇形展开，每击一次抬起一根字杆，经色带撞纸落墨…」
- `machine_info_1930s`（第 125 行）：「…字杆与键位被压缩到更紧凑的布局…」
- `machine_info_1960s`（第 133 行）：「…以电机驱动字杆与滚筒…」

## 5. 红线例外清单（非零件引用，按协调方 2026-12-01 裁决不动）

1. `ngf_framework/src/main/ets/resources/SystemSymbolCatalog.ets` 第 220／221／476／490／661 行：`basket`、`knob`、`basketball*` 是 SDK 系统符号名（vendored 框架副本），与打字机零件无关；删除会丢失购物篮／篮球等无关图标，且框架改动须回来源仓。
2. `assets/images/machines/1920s-upright-front.jpg`、`assets/images/papers/paper-manuscript-procedural.jpg`：JPEG 压缩字节中各 1 处 `KNOB`／`KnoB` 偶然串（`grep -a -o` 实测各 1 次），不是路径／键名引用；重编码会改像素。
3. 历史文档：`docs/**`（设计稿／审计／证据／截图名）、仓库根 `*-progress.md`／`desktop-prompt-*.md`、`AGENTS.md`、`entry/src/main/resources/rawfile/ASSET-MANIFEST.md`（38 行历史清单）。按任务书「历史文档与史实文案只列出、不改」保留。

## 6. 逐文件命中明细（基底 7e0fca7，排除 knurl 与构建产物）


### `entry/src/main/ets/components/CustomizePage.ets`

```
44:const PART_ROWS: string[] = ['key-grid', 'basket', 'knob', 'body-panel'];
270:    if (part === 'basket') {
271:      return 'theme-preview/basket-' + value + '-' + partPreviewSlug(this.machineSel) + '.jpg';
273:    if (part === 'knob') {
274:      return 'theme-preview/knob-' + value + '.jpg';
715:            Text(part === 'key-grid' ? '键盘帽形' : (part === 'basket' ? '字篮风格'
716:              : (part === 'knob' ? '旋钮面' : '机身配色')))
```

### `entry/src/main/ets/components/TypebarLayer.ets`

```
4: * 素材：typebar-vertical.png = **竖直击打态**，2048×2048，透明 PNG；
25:export struct TypebarLayer {
88:      hilog.info(0x0100, 'TypebarLayer', 'barTip y=%{public}s (offsetY=%{public}s h=%{public}s)',
98:        Image($rawfile('typebar/1930s-portable-typebar-vertical.png'))
110:        Image($rawfile('typebar/1920s-typebar-vertical.png'))
```

### `entry/src/main/ets/components/type26/Parts26.ets`

```
12: *   → TopCover26（独立文件，2026-11-30 顶盖重构阶段 1 替换旧 Basket26 扇井）→ 功能行／字体牌／候选条 → KeyWell → KeyGrid
28:export const Y_BASKET: number = 376;
29:export const H_BASKET: number = 138;
```

### `entry/src/main/ets/components/type26/Stage26.ets`

```
27:const W_BASKET_ONLY: number = 138;
28:const W_REST_SUM: number = W_PAPER_ONLY + W_BASKET_ONLY;   // 458
31:const W_BASKET: number = 138;
33:const W_SUM: number = W_PAPER + W_BASKET + W_KEYS;   // 630.6
49:  basketH: number = 0;
93:      this.basketH = rest - cap;
96:      this.basketH = rest * W_BASKET_ONLY / W_REST_SUM;
129:      + ' paperH=' + this.paperH.toFixed(1) + ' basketH=' + this.basketH.toFixed(1)
158:  @BuilderParam basketZone: () => void = this.emptyZone;
188:          Column() { this.basketZone() }.width('100%').height(this.layout.basketH)
```

### `entry/src/main/ets/components/type26/TopCover26.ets`

```
4: * 字篮井槽位（Stage26.basketZone）的整块替换：与机身同色的圆角微弧金属顶盖 + 5 个子模块。
28: * 坐标系：全部用槽位局部 vp（左上为原点），由 Index 传 machineW × basketH。
186:  /** 槽位高＝basketH（StageLayout 派生）。 */
```

### `entry/src/main/ets/machines/1920s/TypebarAssembly1920.ets`

```
1:import { TypebarLayer } from './TypebarLayer';
8:export struct TypebarAssembly1920 {
26:    TypebarLayer({
```

### `entry/src/main/ets/machines/1920s/TypebarLayer.ets`

```
4: * 素材：typebar-vertical.png = **竖直击打态**，2048×2048，透明 PNG；
24:export struct TypebarLayer {
85:      hilog.info(0x0100, 'TypebarLayer', 'barTip y=%{public}s (offsetY=%{public}s h=%{public}s)',
93:      Image($rawfile('typebar/1920s-typebar-vertical.png'))
```

### `entry/src/main/ets/machines/1930s/TypebarLayer1930.ets`

```
4: * 素材：typebar-vertical.png = **竖直击打态**，2048×2048，透明 PNG；
25:export struct TypebarLayer1930 {
88:      hilog.info(0x0100, 'TypebarLayer', 'barTip y=%{public}s (offsetY=%{public}s h=%{public}s)',
97:      Image($rawfile('typebar/1930s-portable-typebar-vertical.png'))
```

### `entry/src/main/ets/machines/1950s/TypebarLayer.ets`

```
4: * 素材：typebar-vertical.png = **竖直击打态**，2048×2048，透明 PNG；
25:export struct TypebarLayer1950 {
88:      hilog.info(0x0100, 'TypebarLayer', 'barTip y=%{public}s (offsetY=%{public}s h=%{public}s)',
97:      Image($rawfile('typebar/1950s-streamlined-typebar-vertical.png'))
```

### `entry/src/main/ets/machines/1960s/TypebarLayer.ets`

```
4: * 素材：typebar-vertical.png = **竖直击打态**，2048×2048，透明 PNG；
25:export struct TypebarLayer1960 {
88:      hilog.info(0x0100, 'TypebarLayer', 'barTip y=%{public}s (offsetY=%{public}s h=%{public}s)',
97:      Image($rawfile('typebar/1960s-electric-typebar-vertical.png'))
```

### `entry/src/main/ets/model/CanvasGeometry.ets`

```
35:export function knobDOf(carriageHeightVp: number): number {
40:  return paperWidthVp + 2 * knobDOf(carriageHeightVp);
44:  const x: number = (stageWidthVp - paperWidthVp) / 2 - knobDOf(carriageHeightVp);
```

### `entry/src/main/ets/model/MachineCatalog.ets`

```
5: * 素材节：machine/ 键带与服务端母版、keymap/ 键位坐标、carriage/ 字车条、typebar/ 动画层。
40:  basketAspect: number;
195:    basketAspect: 4.7,
222:    basketAspect: 3.1,
248:    basketAspect: 4.70,
274:    basketAspect: 2.94,
300:    basketAspect: 4.7,
```

### `entry/src/main/ets/model/PartContract.ets`

```
73:  H_basket: number;
80:  knobMargin: number;
81:  knobD: number;
106:  H_basket: 130,
112:  knobMargin: 8,
113:  // D14：knobD＝H_paperZone×0.18＝54.4vp（跨骑纸面板下沿两角）
114:  knobD: 54.4,
230:    id: 'basket',
235:    geometryFormula: 'w＝stageW×0.8；h＝H_basket（扇形几何，高≈宽×0.5）',
236:    material: 'basket-metal',
239:    variants: ['basketStyle: flat-line★/metal-gradient'],
244:    rawfile: 'ui-parts/basket-fan-1920s.png',
266:    id: 'knob',
268:    anchor: '左＝paperLeft＋knobMargin；右＝paperRight−knobD−knobMargin（D14）',
271:    geometryFormula: '直径 knobD＝H_paperZone×0.18；每进纸一行转 15°（D17，24 齿）',
280:    rawfile: 'ui-parts/knob-metal.png',
```

### `entry/src/main/ets/model/PartVariants.ets`

```
71:    part: 'basket', values: ['flat-line', 'metal-gradient'],
```

### `entry/src/main/ets/pages/Index.ets`

```
143:const H_BASKET_VP: number = 130;
193:  @State knobAngle: number = 0;
235:   * strikePhase＝打击相位 0..1（字杆/色带）。旋钮改读累积 knobAngle（第 31 批）。
1204:      const ids: string[] = ['p26_lid', 'p26_top_deck', 'p35_carriage', 'p35_paper', 'p26_basket', 'p33_key_well', 'p25_key_grid'];
1837:  private basketTopVp(): number { return this.t26y(376); }
1871:  private knobDVp26(): number { return 46.5 * this.xk(); }
1883:  private knobRawfile(): string {
1884:    const v: string = CustomizeStore.partVariant('knob', this.machineKind as string);
1885:    return v === 'matte-black' ? 'ui-parts/knob-matteblack.png' : 'ui-parts/knob-metal.png';
2039:    const candBottom: number = lay.topBarH + lay.paperH + lay.basketH + lay.funcRowH + lay.fontBarH + lay.candBarH;
2837:      'parts stageW=%{public}s geoW=%{public}s fs=%{public}s lh=%{public}s Pw=%{public}s H=%{public}s carrTop=%{public}s paperTop=%{public}s paperBox=%{public}s Hc=%{public}s Hg=%{public}s knobD=%{public}s leverH=%{public}s typebarH=%{public}s keybedH=%{public}s',
2923:  private knobD(): number {
2928:    return this.paperWidthVp + 2 * this.knobD();
2933:    return (this.stageWidth - this.paperWidthVp) / 2 - this.knobD();
3811:      this.knobAngle = this.knobAngle + this.perLineDeg();
3821:  private onKnobAdvance(): void {
3823:      hilog.info(DOMAIN, TAG, 'knob advance ignored: newline busy');
3828:    hilog.info(DOMAIN, TAG, 'knob advance line paperTop=%{public}s knob=%{public}s',
3829:      this.paperTopVp.toFixed(1), this.knobAngle.toFixed(1));
3882:      hilog.error(DOMAIN, TAG, 'typebar fallback head=%{public}s since=%{public}s',
4318:      this.knobAngle = this.knobAngle + 180;
4367:        this.knobAngle = this.knobAngle + 180;
4372:      hilog.info(DOMAIN, TAG, 'paperChange done at 600ms knob=%{public}s top=%{public}s',
4373:        this.knobAngle.toFixed(1), this.paperTopVp.toFixed(1));
4374:      this.pcTrace('step2-begin', pcT0, 'knob=' + this.knobAngle.toFixed(1));
4448:        hilog.info(DOMAIN, TAG, 'choreoTrace t=%{public}s offset=%{public}s paperTop=%{public}s knob=%{public}s',
4449:          ms.toString(), this.carriageOffsetVp.toFixed(2), this.paperTopVp.toFixed(1), this.knobAngle.toFixed(1));
5053:   * basketZone 槽位：TopCover26（2026-11-30 顶盖重构；优化批接三件；去 V 叉批删叉）。
5054:   * 槽位宽＝machineW、高＝basketH（StageLayout 同源）。
5055:   * dump id 沿用 `p26_basket`（Stage26 槽位名未变，既有取证脚本口径不变）。
5058:  stageBasket() {
5062:      heightVp: this.stageLayout26().basketH,
5069:      .id('p26_basket')
5563:          basketZone: (): void => { this.stageBasket() },
5592:        // 批 64（T2）：字篮井已搬进 Stage26 的 basketZone 槽位（见 @Builder stageBasket）
```

### `entry/src/main/resources/rawfile/ASSET-MANIFEST.md`

```
144:| `assets/images/animation/**`（含 2 张 `typebar-hero-edit-layer-*-draft.png`） | 阶段 1 不做动画层；两张 draft 明确禁用，全部不落位 |
189:| `typebar/` | 4 | 2,766,494 | 2.64 |
203:| `ui-parts/basket-fan-1920s.png` | 1,664,285 | 1.59 |
250:| `typebar/1920s-carriage-layer.png` | 1,772,070 | 1.69 |
251:| `typebar/1920s-lever-single.png` | 689,741 | 0.66 |
252:| `typebar/1920s-typebar-single.png` | 533,567 | 0.51 |
253:| `typebar/1930s-portable-carriage-layer.png` | 1,706,192 | 1.63 |
254:| `typebar/1930s-portable-lever-single.png` | 504,088 | 0.48 |
255:| `typebar/1950s-streamlined-carriage-layer.png` | 1,523,631 | 1.45 |
256:| `typebar/1950s-streamlined-lever-single.png` | 350,701 | 0.33 |
257:| `typebar/1960s-electric-carriage-layer.png` | 824,515 | 0.79 |
258:| `typebar/1960s-electric-lever-single.png` | 494,163 | 0.47 |
259:| `ui-parts/basket-fan-1930s.png` | 2,201,393 | 2.10 |
260:| `ui-parts/basket-fan-1950s.png` | 2,682,093 | 2.56 |
261:| `ui-parts/basket-fan-1960s.png` | 2,527,634 | 2.41 |
262:| `ui-parts/basket-fan-3d-v2.png` | 849,879 | 0.81 |
263:| `ui-parts/basket-fan-3d-v3.png` | 2,556,574 | 2.44 |
264:| `ui-parts/basket-fan-3d-v4.png` | 2,693,464 | 2.57 |
265:| `ui-parts/basket-fan-3d-v5-wide-1920s.png` | 2,528,271 | 2.41 |
266:| `ui-parts/basket-fan-3d-v5-wide-1930s.png` | 2,665,263 | 2.54 |
267:| `ui-parts/basket-fan-3d-v5-wide-1950s.png` | 2,567,197 | 2.45 |
268:| `ui-parts/basket-fan-3d-v5-wide-1960s.png` | 2,572,561 | 2.45 |
269:| `ui-parts/basket-fan-3d-v5-wide-20.png` | 2,569,349 | 2.45 |
270:| `ui-parts/basket-fan-3d-v5-wide-23.png` | 2,302,449 | 2.20 |
271:| `ui-parts/basket-fan-3d-v5-wide-26.png` | 2,418,652 | 2.31 |
272:| `ui-parts/basket-fan-3d.png` | 864,396 | 0.82 |
273:| `ui-parts/basket-fan-metal-1920s.png` | 2,500,518 | 2.38 |
274:| `ui-parts/basket-fan-metal-1930s.png` | 2,290,589 | 2.18 |
275:| `ui-parts/basket-fan-metal-1950s.png` | 2,587,508 | 2.47 |
276:| `ui-parts/basket-fan-metal-1960s.png` | 2,329,345 | 2.22 |
285:| `ui-parts/knob-disc-v2.png` | 1,699,967 | 1.62 |
286:| `ui-parts/knob-metal-v2.png` | 2,227,687 | 2.12 |
287:| `ui-parts/knob-side-v1.png` | 889,221 | 0.85 |
296:| `ui-parts/typebar-1920s.png` | 285,977 | 0.27 |
297:| `ui-parts/typebar-1930s.png` | 395,253 | 0.38 |
298:| `ui-parts/typebar-1950s.png` | 295,742 | 0.28 |
299:| `ui-parts/typebar-1960s.png` | 451,767 | 0.43 |
304:2. HAP 内容核对：清理后 signed HAP 内 `resources/rawfile/` 无上表删除项（抽检 `knob-metal-v2`／`tile-1920s-base-v2`／`1920s-carriage-layer`／`2020s-modern-hero` 均 0 命中）；保留项（`paper-cream-v5`／`cap3d-1920s-matte`／`1920s-typebar-vertical`／`2020s-modern-front`／`tile-1920s-keybed`）均在包内。
```

### `ngf_framework/src/main/ets/resources/SystemSymbolCatalog.ets`

```
220:      'figure_badge_exclamationmark', 'figure_badminton', 'figure_ballet', 'figure_baseball', 'figure_basketball', 'figure_basketball_avg_hang_time',
221:      'figure_basketball_vertical_jump_height', 'figure_beach_soccer', 'figure_beach_volleyball', 'figure_belly_dance', 'figure_bicycle_motocross', 'figure_billiard',
476:      'basketball', 'basketball_fill', 'cross', 'cross_case', 'cross_case_fill', 'cross_filled_square',
490:      'bag', 'bag_fill', 'bag_fill_1', 'barcode_viewfinder', 'basket', 'briefcase',
661:      'K_points_fill', 'kaleidoscope_fill', 'KM', 'KM_slash', 'knob', 'knowing_everything',
```

### `tools/_funcrow_phase2.py`

```
31:# 功能行槽顶（vp）：stage 56 + paperH + basketH；直接取 dump 容器顶更稳，见 key_centers。
```

### `tools/_ink_perline_dev.py`

```
175:    b = bbox_of_id('p26_basket')
177:        raise SystemExit('p26_basket not found')
```

### `tools/_p64_ev1.py`

```
28:    for i in ['p26_stage', 'p26_top_zone', 'p35_carriage', 'p26_basket', 'p26_function_caps',
```

### `tools/_p64_ev6.py`

```
64:    print('zones@12:', D.by_id('p35_carriage', wins), D.by_id('p33_key_well', wins), D.by_id('p26_basket', wins))
```

### `tools/_p64_n2check.py`

```
12:want = ('p35_carriage', 'p26_top_zone', 'p25_key_grid', 'p26_lid', 'p33_key_well', 'p26_basket')
```

### `tools/_p64_t2a_verify.py`

```
19:    for i in ['p26_stage', 'p26_top_zone', 'p26_export_slot', 'p35_carriage', 'p25_key_grid', 'p26_basket']:
```

### `tools/_p64_t2b.py`

```
10:    ('Basket26', 'basketZone', 'stageBasket', 'p26_basket',
11:     '        // 批 64（T2）：字篮井已搬进 Stage26 的 basketZone 槽位（见 @Builder stageBasket）\n'),
43:new = old + ("          basketZone: (): void => { this.stageBasket() },\n"
```

### `tools/_topcover_counter_gate.py`

```
45:BASKET = {'tablet': (0, 936, 1600, 1282), 'phone': (0, 1132, 1224, 1539)}
70:    bx0, by0, bx1, by1 = BASKET[dev]
```

### `tools/_topcover_counter_px.py`

```
105:            b = tuple(st['basket'])
112:            say('[%s] basket=%s W=%d H=%d' % (m, b, W, H))
```

### `tools/_topcover_counter_shots.py`

```
112:    b = L.by_id('p26_basket', wins)
126:        'basket': b[0] if b else None,
152:        say('[state] %s basket=%s wheel=%s' % (machine, st['basket'], st['wheel']))
```

### `tools/_topcover_opt_dev.py`

```
234:def basket():
235:    b = by_id('p26_basket')
237:        raise SystemExit('no p26_basket')
242:    b = basket()
272:    b = basket()
```

### `tools/_topcover_opt_px.py`

```
222:    basket = (yy >= sy0 - 20) & (yy <= sy1 + 20)
224:    rest = m & ~(status | basket | wheel)
226:        '未解释 %d' % (int(m.sum()), int((m & status).sum()), int((m & basket).sum()),
```

### `tools/_topcover_recolor_px.py`

```
3:读 docs/shots/4340-4351 与 state JSON，按 p26_basket 槽位分数取样：
112:            b = tuple(st['basket'])
160:        b = tuple(states[0]['basket'])
175:        b = tuple(st20['basket'])
```

### `tools/_topcover_recolor_refcheck.py`

```
84:            boxes = app_boxes(st['basket'])
```

### `tools/_topcover_recolor_shots.py`

```
113:    b = L.by_id('p26_basket', wins)
122:        'basket': b[0] if b else None,
152:        say('[state] %s basket=%s wheel=%s log=%s' %
153:            (machine, st['basket'], st['wheel'], st['coverLog'][:120]))
```

### `tools/_topcover_removefork_px.py`

```
76:        x0, y0, x1, y1 = state[key]['p26_basket']
206:    x0, y0, x1, y1 = state['empty']['p26_basket']
```

### `tools/audit-switches.py`

```
31:SWITCH_KEYS = {"guide.enabled", "custom.enabled", "custom.knob.enabled"}
```

### `tools/gate-compare.py`

```
52:    # 第 25 批（批 2）：五区重排后的实测分配（1224×2776；paper 351–1371、basket 1398–1837、
57:        ("basket",   0.00, 1.00, 1398 / 2776.0, 1837 / 2776.0),
64:        ("basket",   0.00, 1.00, 1370 / 2776.0, 1799 / 2776.0), # 字篮区（批 1 暂由旧字车层占位）1370–1799px
```

### `tools/lamp-paper-stage3.py`

```
214:        # sample the open lid area above the paper, away from chain/knobs/paper.
```

### `tools/make-theme-preview-assets.py`

```
15:  basket-<variant>-<slug>.jpg      8 张  字篮风格（flat-line / metal-gradient × 4 机）
16:      源：git 历史 f79227c:entry/src/main/resources/rawfile/ui-parts/basket-fan[-metal]-<slug>.png
19:      源：rawfile/ui-parts/knob-metal.png / knob-matteblack.png
28:  - 2020s 没有 key-grid/basket 变体素材（历史上从未出图），预览回落 1920s 同型件并在
59:BASKET_COMMIT = "f79227c"
87:def basket_source(variant: str, slug: str) -> Image.Image:
90:    name = "basket-fan%s-%s.png" % (suffix, slug)
95:    data = git_blob(BASKET_COMMIT, rel)
144:def make_basket() -> None:
147:            src = basket_source(variant, slug)
149:            flatten_jpeg(thumb, OUT / ("basket-%s-%s.jpg" % (variant, slug)))
153:def make_knob() -> None:
155:                           ("matte-black", "knob-matteblack.png")]:
158:        flatten_jpeg(thumb, OUT / ("knob-%s.jpg" % variant))
204:            rel = "entry/src/main/resources/rawfile/ui-parts/basket-fan%s-%s.png" % (suffix, slug)
205:            local = ROOT / "tools" / "theme-preview-src" / ("basket-fan%s-%s.png" % (suffix, slug))
208:            p = subprocess.run(["git", "cat-file", "-e", "%s:%s" % (BASKET_COMMIT, rel)],
211:                missing.append("%s:%s" % (BASKET_COMMIT, rel))
215:    for f in ["knob-metal.png", "knob-matteblack.png", "topcover-panel-2020s-v1.png"]:
233:    make_basket()
234:    make_knob()
```

### `tools/tests/frame-clock-p17.test.mjs`

```
131:  for (const dead of ['paperDelay', 'paperFromContainer', 'paperToContainer', 'strikeAnimator', 'ensureStrikeAnimator', 'typebarAngleAnimator']) {
```

### `tools/tests/knob-static.test.mjs`

```
2:// 事实源变更：旋钮原先由 components/KnobLayer.ets 在 Index 的一个子栈里挂载，
5:// Index → MetalAssembly1920 → CarriageLayers 的 knobVisible 透传。
19:test('旋钮：1920s 机件不再渲染 knob.png（第 12 批 ① 用户定「把那两个轮子删掉」）', () => {
20:  assert.ok(!layers.includes("$rawfile('layers/1920s-upright/knob.png')"), 'CarriageLayers 不许再引用 knob.png');
21:  assert.ok(!layers.includes('knobVisible'), 'knobVisible 闸门应随旋钮一起删除');
22:  assert.ok(!metal.includes('knobVisible'), 'MetalAssembly1920 不许再透传 knobVisible');
23:  assert.ok(!index.includes('knobEnabled'), 'Index 不许再有 knobEnabled 状态');
26:test('开关：CUSTOM_KNOB_ENABLED 已从登记表与 isRegistered() 固定列表删除', () => {
27:  assert.ok(!prefs.includes("CUSTOM_KNOB_ENABLED: string = 'custom.knob.enabled'"), '常量应删除');
28:  assert.ok(!/CUSTOM_KNOB_ENABLED/.test(prefs), '登记表与 isRegistered 都不许残留 CUSTOM_KNOB_ENABLED');
29:  assert.ok(!index.includes('knobVisible: this.knobEnabled'), 'Index 不许再传开关');
32:test('不碰几何：knobD／knobAngle 仍保留（滚筒转角与底座宽照旧用它们）', () => {
33:  assert.ok(layers.includes('knobAngleDeg'), '滚筒转角仍由 knobAngle 驱动');
34:  assert.ok(layers.includes('knobD()'), '底座宽/左缘仍用 knobD 几何');
35:  assert.ok(!layers.includes('if (this.knobVisible)'), '旋钮渲染块已删除');
```

### `tools/tests/switch-defaults.test.mjs`

```
33:  // 第 12 批 ①：旋钮已删除，CUSTOM_KNOB_ENABLED 不再存在于登记表
34:  assert.ok(!/CUSTOM_KNOB_ENABLED/.test(prefs), '旋钮开关应已整体删除');
41:  assert.ok(!index.includes('CUSTOM_KNOB_ENABLED'), 'Index 不许再读旋钮开关');
47:  assert.ok(!/CUSTOM_KNOB_ENABLED/.test(prefs), '旋钮开关登记项应删除（第 12 批 ①）');
```

