/**
 * 回车 · 换装页（§4）+ 沉浸式（§2.10）
 *
 * 五标签页：机器（含动画模式）／纸张（含纸张自定义入口）／色带／字体（含字号滑杆＋字体管理）／标准件。
 * 换装即时生效：回调回主屏，纸面与键盘立即换装（不重启、不重建编辑器）。
 *
 * 2026-12-01 主题页优化批：
 *  - 修标准件选中态不刷新：变体选中值改存本页 @State，点按即改本地选中，不再只靠非响应式 store 读取；
 *    同时按 machineKind 监听刷新，切机后选中态跟当前机一致。
 *  - 修字体切换看不出：字体回调改为同时写每机字体偏好并递增 fontPrefsRev（Index），选中行加金描边＋
 *    加深底色＋大号勾选三重标识。
 *  - 标签页化：五个标签各自独立说明与滚动区；字号滑杆固定在字体标签顶部（不随列表滚动），
 *    保住批 63「滑杆不挡列表滚动」的修法。
 *
 * 2026-12-01 主题设置即时预览批（customize/theme-preview）：
 *  - 所有选中项改由本页 @State 驱动（machineSel／animSel／paperSel／ribbonSel／fontSel／sizeValue／partSel）：
 *    点按当帧先改本地状态再回调，预览与选中态不再等 Index 回写 prop 才变化。
 *  - 机器标签：五机各给一张顶盖小样（真实烘焙素材 panel+dial+odometer+nameplate 合成，见
 *    tools/make-theme-preview-assets.py）；点按后金框与勾选当帧移到新机。
 *  - 标准件标签：两件每个变体一张实物缩略图（键帽帽形／机身颗粒），全部可见；
 *    键帽缩略图跟当前机走（2020s 自 2026-12-02 素材补齐批起有独立预览，见下）。
 *  - 字体标签：字号滑杆下方固定一张纸色整句样例卡，字体与字号随选中当帧变化（onSlideLive 同帧）。
 *  - 纸张与色带保留原预览形式，只补本地选中态（金框＋勾选当帧移动）。
 *
 * 2026-12-01 零件可用权与机型解锁对应批（customize/parts-unlock-map）：
 *  - 标准件只渲染**当前机型可用**的变体（CustomizeStore.partAvailableValues）；本机之外的专属涂装隐藏。
 *  - 切机后可用列表与选中态一起跟当前机走（machineSel 变化即重算 ForEach key 与 partSel）。
 *  - 缺省值由 PartVariants 显式登记五台机，2020s 不再回落到 1920s-black／1920s 件。
 *
 * 2026-12-02 零件机型严格对应批（parts/model-map）：
 *  - 标准件行的可用集改由 PartVariants 八件×五机显式表唯一决定（partAvailableValues 唯一入口）；
 *    key-grid 每机只列本机 cap3d 原生帽形，body-panel 每机只列本机原生涂装。
 *  - 删除 2020s→1920s 的缩略图隐式回落：键帽预览改显式 per-value 映射（2020s 当时借 1960s 方帽图；
 *    2026-12-02 素材补齐批已换为 2020s 独立预览 keygrid-rounded-rect-2020s.jpg）。
 *  - unlockedMachine 改 PART_MACHINES 显式判定（五机 true，未知 false），不再恒 true。
 */

import { MachineKind, PaperKind, RibbonKind, PaperFont } from '../model/DocModel';
import { MACHINES, PAPERS, RIBBONS, FONTS, FontSpec, MachineSpec, PaperSpec, RibbonSpec } from '../model/MachineCatalog';
import { FONT_SIZE_MIN, FONT_SIZE_MAX, FONT_SIZE_FALLBACK } from '../model/CustomizeCore';
import { PageShell } from './PageShell';
import { AppIcon } from './AppIcon';
import { SettingsRow } from './SettingsRow';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpotlightStep } from './SpotlightOverlay';
// 第 27 批（批 4）：标准件变体读写与登记
import { CustomizeStore } from '../services/CustomizeStore';
import { bodySlugOfVariant, PART_MACHINES } from '../model/PartVariants';

/** 换装页「标准件」分区只展示可切的两件（其余件本批无变体或由既有入口驱动）。 */
const PART_ROWS: string[] = ['key-grid', 'body-panel'];

/** 键帽原生变体显示名（值仍是 PartVariants 的 cap3d-<slug> 原始 id，仅卡片文字用中文短名）。 */
const KEYGRID_VALUE_LABEL: Record<string, string> = {
  'cap3d-1920s': '1920s 圆柱帽',
  'cap3d-1930s': '1930s 圆柱帽',
  'cap3d-1950s': '1950s 圆盘帽',
  'cap3d-1960s': '1960s 方碟帽',
  'cap3d-2020s': '2020s 方帽',
};

/**
 * 键帽原生 cap3d 值 → 主题页缩略图。
 * 2026-12-02 2020s 素材补齐批：2020s 有了独立 preview——由真实运行图 cap3d-2020s-matte.png
 * 按同一 fit_center＋flatten 管线生成 keygrid-rounded-rect-2020s.jpg；不再借 1960s 方帽图。
 */
const KEYGRID_PREVIEW: Record<string, string> = {
  'cap3d-1920s': 'theme-preview/keygrid-round-1920s.jpg',
  'cap3d-1930s': 'theme-preview/keygrid-round-1930s.jpg',
  'cap3d-1950s': 'theme-preview/keygrid-round-1950s.jpg',
  'cap3d-1960s': 'theme-preview/keygrid-rounded-rect-1960s.jpg',
  'cap3d-2020s': 'theme-preview/keygrid-rounded-rect-2020s.jpg',
};

/** 第 23 批（19 号稿 §4-7）：机型页动画模式四行。 */
interface AnimModeRow {
  machine: string;
  label: string;
  noteReal: string;
  noteSim: string;
  electric: boolean;
}

const ANIM_MODE_ROWS: AnimModeRow[] = [
  { machine: '1920s-upright', label: '1920s 直立式', noteReal: '写实：纸筒带纸全幅，拱固定', noteSim: '模拟：拱移动，纸筒小幅', electric: false },
  { machine: '1930s-portable', label: '1930s 便携式', noteReal: '写实：纸筒带纸全幅，拱固定', noteSim: '模拟：拱移动，纸筒小幅', electric: false },
  { machine: '1950s-streamlined', label: '1950s 流线型', noteReal: '写实：纸筒带纸全幅，拱固定', noteSim: '模拟：拱移动，纸筒小幅', electric: false },
  { machine: '1960s-electric', label: '1960s 电动式', noteReal: '电动单套动画：纸筒全幅、拱固定、回位 150ms', noteSim: '电动单套动画', electric: true },
];
const MACHINE_LABEL: Record<string, string> = {
  '1920s-upright': '1920s',
  '1930s-portable': '1930s',
  '1950s-streamlined': '1950s',
  '1960s-electric': '1960s',
  // 批 74：第 5 台现代机（不补这行，主题页那颗胶囊是空文本、点不到）
  '2020s-modern': '2020s',
};
/** 机型全名（机器标签行副标题；与动画行文案同源）。 */
const MACHINE_FULL_LABEL: Record<string, string> = {
  '1920s-upright': '1920s 直立式',
  '1930s-portable': '1930s 便携式',
  '1950s-streamlined': '1950s 流线型',
  '1960s-electric': '1960s 电动式',
  '2020s-modern': '2020s 现代式',
};

const PAPER_LABEL: Record<string, string> = {
  'letter': '信纸', 'manuscript': '稿纸', 'postcard': '明信片', 'memo': '便签',
};

/** 字体样例卡整句（英文全字母句＋中文，覆盖英文与中文两组字形）。 */
const FONT_SAMPLE_SENTENCE: string = 'The quick brown fox jumps over the lazy dog.\n回车打字机，永字八法。';

// P2-5：分组标题走 string.json
const GROUP_LABEL: Record<string, Resource> = {
  'english': $r('app.string.font_group_english'),
  'chinese': $r('app.string.font_group_chinese'),
  'handwriting': $r('app.string.font_group_handwriting'),
};

/** 主题页五标签（2026-12-01 主题页优化批）。 */
interface CustomizeTabDef {
  key: string;
  label: string;
  desc: string;
}

const CUSTOMIZE_TABS: CustomizeTabDef[] = [
  { key: 'machine', label: '机器', desc: '选择机型与换行动画；写实／模拟只影响换行时纸筒与拱的动作。' },
  { key: 'paper', label: '纸张', desc: '选择信纸／稿纸／明信片／便签；纸张自定义可调颜色、纹理与页边距。' },
  { key: 'ribbon', label: '色带', desc: '选择黑／蓝／红三色色带，落字墨色即时变化。' },
  { key: 'font', label: '字体', desc: '拖动字号或点选字体；字体管理可导入并应用自定义字体。' },
  { key: 'parts', label: '标准件', desc: '按当前机型调整键盘帽形与机身配色。' },
];

/** 机器 kind → 预览素材 slug（顶盖素材五机齐全：1920s/1930s/1950s/1960s/2020s）。 */
function previewSlug(kind: string): string {
  return kind.length >= 5 ? kind.substring(0, 5) : kind;
}

@Component
export struct CustomizePage {
  @Prop widthVp: number = 673.7;
  @Prop heightVp: number = 720;
  @Prop @Watch('onMachineKindProp') machineKind: string = '1920s-upright';
  /** 第 27 批：换一件变体（只换 token，几何不动）。 */
  onPickPart: (part: string, value: string) => void = (part: string, value: string): void => {};
  @Prop @Watch('onPaperKindProp') paperKind: string = 'LETTER';
  @Prop @Watch('onRibbonKindProp') ribbonKind: string = 'BLACK';
  @Prop @Watch('onFontKindProp') fontKind: string = '';

  /** 当前标签（五选一）。 */
  @State activeTab: string = 'machine';
  /**
   * 标准件两行的当前选中值（与 PART_ROWS 同序）。
   * 2026-12-01：选中态必须由本页 @State 驱动——CustomizeStore.partVariant 是非响应式静态读取，
   * 只把它写在渲染表达式里，点按后 ForEach 子项不会重算样式（旧实现即此 bug）。
   */
  @State partSel: string[] = ['', ''];
  /** 即时预览批：各标签的本地选中值（点按当帧先改这里，再回调 Index 落盘）。 */
  @State machineSel: string = '1920s-upright';
  @State paperSel: string = 'letter';
  @State ribbonSel: string = 'black';
  @State fontSel: string = '';
  @State animSel: string[] = ['realistic', 'realistic', 'realistic'];
  /** P1-4：注册失败的字体族名（行上标「未加载」，不许静默回落）。 */
  @Prop failedFonts: string[] = [];
  /** 第 2 批 F3：字号（0 = 未设置，沿用 measureStage 现算值）；当前机器。 */
  @Prop @Watch('onFontSizeProp') fontSize: number = 0;
  /** F6/R27：字号回显文本本地即时更新。 */
  @State sizeText: string = '';
  @State sizeValue: number = 0;
  /** 第 2 批 F3：各机器字体族名（与 MACHINES 同序；空串 = 未设置）。 */
  @Prop machineFonts: string[] = [];
  /** P2-14：点按缩放反馈（0.95／100ms）。 */
  @State pressedKey: string = '';
  onBack: () => void = (): void => {};
  onPickMachine: (k: string) => void = (): void => {};
  /** 第 23 批（19 号稿 §4-7）：三台手动机的模式回显（1920s／1930s／1950s）。 */
  @Prop @Watch('onAnimModesProp') animModes: string[] = ['realistic', 'realistic', 'realistic'];
  onPickAnimMode: (machine: string, mode: string) => void = (): void => {};
  onPickPaper: (k: string) => void = (): void => {};
  onPickRibbon: (k: string) => void = (): void => {};
  onPickFont: (f: string) => void = (): void => {};
  /** 第 2 批 F3：两个新覆盖层入口 + 字号回调（Index 接线）。 */
  onOpenFontManager: () => void = (): void => {};
  onOpenPaperCustom: () => void = (): void => {};
  onFontSize: (v: number) => void = (v: number): void => {};

  onFontSizeProp(): void {
    this.sizeValue = this.sliderFontSize();
    this.sizeText = this.sliderFontSize().toString();
  }

  /** 切机后标准件选中态与各标签本地选中值跟当前机器走（第 27 批缺的同步点）。 */
  onMachineKindProp(): void {
    this.machineSel = this.machineKind;
    this.refreshPartSel();
  }

  onPaperKindProp(): void {
    this.paperSel = this.paperKind;
  }

  onRibbonKindProp(): void {
    this.ribbonSel = this.ribbonKind;
  }

  onFontKindProp(): void {
    this.fontSel = this.fontKind;
  }

  onAnimModesProp(): void {
    this.animSel = this.animModes.slice();
  }

  aboutToAppear(): void {
    this.machineSel = this.machineKind;
    this.paperSel = this.paperKind;
    this.ribbonSel = this.ribbonKind;
    this.fontSel = this.fontKind;
    this.animSel = this.animModes.slice();
    this.sizeValue = this.sliderFontSize();
    this.sizeText = this.sliderFontSize().toString();
    this.refreshPartSel();
  }

  /** 从 store 读当前机（本地选中值优先）的两件选中值（进页／切机／点按换机时调用，非响应式读取只在此处）。 */
  private refreshPartSel(): void {
    const machine: string = this.machineSel.length > 0 ? this.machineSel : this.machineKind;
    const next: string[] = [];
    for (let i = 0; i < PART_ROWS.length; i++) {
      next.push(CustomizeStore.partVariant(PART_ROWS[i], machine));
    }
    this.partSel = next;
  }

  /**
   * 机器永不锁定：第 9 批 F5 起**永久全开**（成就只奖行为、不再开机器）。
   * 严格口径：只认 PartVariants 的五机登记表——五台机全部 true，未知机型 false，不再恒 true。
   */
  private unlockedMachine(kind: string): boolean {
    return PART_MACHINES.indexOf(kind) >= 0;
  }

  private groups(): string[] { return ['english', 'chinese', 'handwriting']; }

  private fontsOf(g: string): FontSpec[] {
    const out: FontSpec[] = [];
    for (let i = 0; i < FONTS.length; i++) {
      if (FONTS[i].group === g) { out.push(FONTS[i]); }
    }
    return out;
  }

  /** 第 2 批 F3：某台机的字体族名（越界返回空串）。 */
  private machineFamily(index: number): string {
    return this.machineFonts.length > index ? this.machineFonts[index] : '';
  }

  /** 字号滑杆显示值：0（未设置）显示回落值，避免滑杆停在范围外。 */
  private sliderFontSize(): number {
    return this.fontSize > 0 ? this.fontSize : FONT_SIZE_FALLBACK;
  }

  /** 当前标签的功能说明。 */
  private activeTabDesc(): string {
    for (let i = 0; i < CUSTOMIZE_TABS.length; i++) {
      if (CUSTOMIZE_TABS[i].key === this.activeTab) {
        return CUSTOMIZE_TABS[i].desc;
      }
    }
    return '';
  }

  /** 第 23 批：第 i 行的当前模式（1960s 不在回显数组里，恒写实）。 */
  private modeAt(i: number): string {
    return i < this.animSel.length ? this.animSel[i] : 'realistic';
  }

  // ---- 即时预览批：缩略图路径与字体样例 ----

  /** 机器标签：该机顶盖小样（panel+dial+odometer+nameplate 合成，真实烘焙素材）。 */
  private machineCoverPreview(kind: string): string {
    return 'theme-preview/topcover-' + previewSlug(kind) + '.jpg';
  }

  /** 标准件变体缩略图：两件各自的真实渲染（键帽面／机身颗粒），值映射全显式。 */
  private partPreviewPath(part: string, value: string): string {
    if (part === 'key-grid') {
      const p: string | undefined = KEYGRID_PREVIEW[value];
      return p !== undefined ? p : '';
    }
    const slug: string = bodySlugOfVariant(value);
    return slug.length > 0 ? 'theme-preview/body-' + slug + '.jpg' : '';
  }

  /** 标准件卡片文字：键帽原生值用中文短名，其余直接显示 token。 */
  private partValueLabel(value: string): string {
    const label: string | undefined = KEYGRID_VALUE_LABEL[value];
    return label !== undefined ? label : value;
  }

  /** 当前选中字体的 FontSpec（未设置／找不到回落 Courier Prime，与纸面缺省一致）。 */
  private selectedFont(): FontSpec {
    for (let i = 0; i < FONTS.length; i++) {
      if ((FONTS[i].font as string) === this.fontSel) { return FONTS[i]; }
    }
    for (let i = 0; i < FONTS.length; i++) {
      if (FONTS[i].font === PaperFont.COURIER_PRIME) { return FONTS[i]; }
    }
    return FONTS[0];
  }

  /** 字体样例卡行高：与纸面同口径（fontSize×30/17，见 lineHeightOf）。 */
  private sampleLineHeight(): number {
    const lh: number = Math.round(this.sizeValue * 30 / 17);
    return lh > 0 ? lh : 24;
  }

  @Builder
  sectionTitle(t: string) {
    // V1/I-U-1（D-1=A）：分区标题向设置页 groupTitle 收——12 号、常规字重、40% 灰
    Text(t).fontSize(12).fontColor('rgba(232,221,201,0.4)')
      .width('100%').margin({ top: 24, bottom: 6 })
  }

  /** 五标签页签条：金色实底＝当前标签。 */
  @Builder
  tabBar() {
    Row() {
      ForEach(CUSTOMIZE_TABS, (t: CustomizeTabDef) => {
        Text(t.label)
          .fontSize(14)
          .fontWeight(this.activeTab === t.key ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(this.activeTab === t.key ? '#1a1a1a' : 'rgba(232,221,201,0.7)')
          .textAlign(TextAlign.Center)
          .height(38)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor(this.activeTab === t.key ? '#c9a45c' : 'rgba(232,221,201,0.07)')
          .margin({ right: 6 })
          .onClick(() => { this.activeTab = t.key; })
      }, (t: CustomizeTabDef) => t.key)
    }
    .width('100%')
    .padding({ left: 14, right: 8, top: 6, bottom: 2 })
    .id('customize__tabs')
  }

  /** 机器一行：顶盖小样＋机型名＋选中勾（点按当帧切换金框与勾选）。 */
  @Builder
  machineOption(m: MachineSpec) {
    Row() {
      Image($rawfile(this.machineCoverPreview(m.kind as string)))
        .width(112).height(38).borderRadius(6).objectFit(ImageFit.Cover)
        .hitTestBehavior(HitTestMode.None)
      Column() {
        Text(MACHINE_LABEL[m.kind as string]).fontSize(15)
          .fontColor(this.machineSel === (m.kind as string) ? '#fff3dd' : '#e8ddc9')
        Text(MACHINE_FULL_LABEL[m.kind as string]).fontSize(10)
          .fontColor('rgba(232,221,201,0.5)').margin({ top: 1 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
      .layoutWeight(1)
      if (this.machineSel === (m.kind as string)) {
        AppIcon({ kind: 'check', iconSize: 20, color: '#e8c47a' })
      }
    }
    .width('100%').height(52)
    .padding({ left: 10, right: 12 })
    .borderRadius(12)
    .backgroundColor(this.machineSel === (m.kind as string) ? '#2e2620' : '#241c16')
    .border({ width: this.machineSel === (m.kind as string) ? 2 : 0, color: '#c9a45c' })
    .margin({ bottom: 6 })
    .onClick(() => {
      const k: string = m.kind as string;
      if (this.machineSel === k) { return; }
      // 即时预览：先改本地选中（当帧换金框/勾选/顶盖小样高亮），再回调 Index 落盘换装。
      this.machineSel = k;
      this.refreshPartSel();
      if (this.unlockedMachine(k)) {
        this.onPickMachine(k);
      }
    })
  }

  /** 机器标签：五机顶盖小样＋动画模式。 */
  @Builder
  machineTab() {
    Column() {
      // ① 机器：五机各一张顶盖小样（真实烘焙素材：面板／色带拨盘／计数器框／铭牌合成）
      Column() {
        this.sectionTitle('机器')
        ForEach(MACHINES, (m: MachineSpec) => {
          this.machineOption(m)
        }, (m: MachineSpec) => m.kind as string)
      }
      .width('100%')
      .id('customize__machine')

      // ② 动画模式（第 23 批／19 号稿 §4-7）：每机一行；1960s 行写「电动单套」，不留空
      Column() {
        this.sectionTitle('动画')
        ForEach(ANIM_MODE_ROWS, (r: AnimModeRow, i: number) => {
          Column() {
            Row() {
              Text(r.label).fontSize(13).fontColor('#e8ddc9').layoutWeight(1)
                .hitTestBehavior(HitTestMode.None)
              if (r.electric) {
                Text('电动单套').fontSize(12).fontColor('rgba(232,221,201,0.55)')
                  .hitTestBehavior(HitTestMode.None)
              } else {
                Row() {
                  Text('写实').fontSize(12)
                    .fontColor(this.modeAt(i) === 'realistic' ? '#1a1a1a' : '#8a7f70')
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(8)
                    .backgroundColor(this.modeAt(i) === 'realistic' ? '#e6d3ad' : '#f3ece0')
                    .onClick(() => { this.pickAnimMode(i, r.machine, 'realistic'); })
                  Text('模拟').fontSize(12)
                    .fontColor(this.modeAt(i) === 'simulated' ? '#1a1a1a' : '#8a7f70')
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(8)
                    .backgroundColor(this.modeAt(i) === 'simulated' ? '#e6d3ad' : '#f3ece0')
                    .margin({ left: 6 })
                    .onClick(() => { this.pickAnimMode(i, r.machine, 'simulated'); })
                }
              }
            }.width('100%')
            Text(r.electric ? r.noteReal : (this.modeAt(i) === 'simulated' ? r.noteSim : r.noteReal))
              .fontSize(11).fontColor('rgba(232,221,201,0.55)').margin({ top: 3 })
              .hitTestBehavior(HitTestMode.None)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          .borderRadius(12)
          .backgroundColor('#241c16')
          .margin({ bottom: 8 })
        }, (r: AnimModeRow, idx: number) => r.machine + ':' + this.modeAt(idx))
      }
      .width('100%').margin({ top: 24 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 20, right: 20, bottom: 20 })
    .id('customize__options')
  }

  /** 动画模式点按：先改本地选中（modeAt 当帧切换 chip 与说明），再回调落盘。 */
  private pickAnimMode(i: number, machine: string, mode: string): void {
    const next: string[] = this.animSel.slice();
    while (next.length <= i) { next.push('realistic'); }
    next[i] = mode;
    this.animSel = next;
    this.onPickAnimMode(machine, mode);
  }

  /** 纸张标签：四张纸卡＋纸张自定义入口。 */
  @Builder
  paperTab() {
    Column() {
      // 纸张自定义入口（第 2 批 F3）
      Column() {
        SettingsRow({
          label: '纸张自定义',
          mode: 'link',
          value: '',
          reveal: true,
          onRowClick: (): void => { this.onOpenPaperCustom(); },
        })
        Column().width('100%').height(1).backgroundColor('rgba(232,221,201,0.12)')
      }
      .width('100%')
      .id('customize__manage_entry')
      .margin({ top: 8, bottom: 8 })

      // ② 纸张：四张纸卡（保留原纸纹预览；补当帧选中金框＋勾选）
      Column() {
        this.sectionTitle('纸张')
        Row() {
          ForEach(PAPERS, (p: PaperSpec) => {
            Stack({ alignContent: Alignment.TopEnd }) {
              Column() {
                Image($rawfile(p.textureRawfile))
                  .width('100%').height(74).borderRadius(8).objectFit(ImageFit.Cover)
                  .hitTestBehavior(HitTestMode.None)
                Text(PAPER_LABEL[p.kind as string]).fontSize(12)
                  .fontColor(this.paperSel === (p.kind as string) ? '#1a1a1a' : '#4a4036')
                  .margin({ top: 6 })
                  .hitTestBehavior(HitTestMode.None)
              }
              .width('100%').height('100%')
              .alignItems(HorizontalAlign.Center)
              if (this.paperSel === (p.kind as string)) {
                Row() {
                  AppIcon({ kind: 'check', iconSize: 14, color: '#1a1a1a' })
                }
                .width(22).height(22).borderRadius(11).backgroundColor('#e8c47a')
                .justifyContent(FlexAlign.Center)
                .margin({ top: 6, right: 6 })
                .hitTestBehavior(HitTestMode.None)
              }
            }
            .layoutWeight(1).height(120)
            .borderRadius(12)
            .backgroundColor('#eee4ce')
            .border({ width: this.paperSel === (p.kind as string) ? 2 : 0, color: '#c9a45c' })
            .margin({ right: 10 })
            .onClick(() => {
              // 即时预览：金框与勾选当帧移动，再回调 Index 换纸。
              this.paperSel = p.kind as string;
              this.onPickPaper(p.kind as string);
            })
          }, (p: PaperSpec) => p.kind as string)
        }.width('100%')
      }
      .width('100%').margin({ top: 24 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 20, right: 20, bottom: 20 })
  }

  /** 色带标签：三枚胶囊（保留墨色预览；补当帧选中金框）。 */
  @Builder
  ribbonTab() {
    Column() {
      Column() {
        this.sectionTitle('色带')
        Row() {
          ForEach(RIBBONS, (r: RibbonSpec) => {
            Column() {
              Text(r.kind === 'black' ? '黑' : (r.kind === 'blue' ? '蓝' : '红'))
                .fontSize(15).fontColor('#eee4ce').textAlign(TextAlign.Center)
                .hitTestBehavior(HitTestMode.None)
            }
            .layoutWeight(1).height(48)
            .justifyContent(FlexAlign.Center)
            .borderRadius(28)
            .backgroundColor(r.inkColor)
            .border({ width: this.ribbonSel === (r.kind as string) ? 2 : 0, color: '#c9a45c' })
            .margin({ right: 10 })
            .onClick(() => {
              // 即时预览：金框当帧移动，再回调 Index 换墨色。
              this.ribbonSel = r.kind as string;
              this.onPickRibbon(r.kind as string);
            })
          }, (r: RibbonSpec) => r.kind as string)
        }.width('100%')
      }
      .width('100%').margin({ top: 24 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 20, right: 20, bottom: 20 })
  }

  /** 字体标签：字号滑杆＋整句样例固定在顶部（批 63 修法：不随列表滚动）＋字体列表。 */
  @Builder
  fontTab() {
    Column() {
      // 批 63 阶段 0（任务 4／F-6）：字号滑杆固定区，不随列表滚动。
      // 行级 onTouch 吞掉竖向拖拽 → 若放进 Scroll，列表滚不到底、平板上不可达；此处保持在 Scroll 外。
      Column() {
        SettingsRow({
          label: '字号',
          mode: 'slider',
          sliderValue: this.sizeValue,
          sliderMin: FONT_SIZE_MIN,
          sliderMax: FONT_SIZE_MAX,
          sliderStep: 1,
          sliderValueText: this.sizeText,
          reveal: true,
          onSlide: (v: number): void => {
            const sv: number = Math.round(v);
            this.sizeValue = sv;
            this.sizeText = sv.toString();
            this.onFontSize(sv);
          },
          onSlideLive: (v: number): void => {
            this.sizeValue = Math.round(v);
            this.sizeText = Math.round(v).toString();
          },
        })
        Column().width('100%').height(1).backgroundColor('rgba(232,221,201,0.12)')
      }
      .width('100%')
      .padding({ left: 14, right: 14 })
      .margin({ bottom: 4, top: 4 })

      // 即时预览批：整句样例卡（选中字体＋当前字号，onSlideLive 同帧；固定在 Scroll 外，滚动列表时也看得到）
      Column() {
        Row() {
          Text('整句预览').fontSize(11).fontColor('rgba(74,64,54,0.65)')
          Blank()
          Text(this.selectedFont().familyName + ' · ' + this.sizeText + 'vp')
            .fontSize(11).fontColor('rgba(74,64,54,0.75)')
        }
        .width('100%').margin({ bottom: 8 })
        Text(FONT_SAMPLE_SENTENCE)
          .fontFamily(this.selectedFont().familyName)
          .fontSize(this.sizeValue)
          .lineHeight(this.sampleLineHeight())
          .fontColor('#201a13')
          .width('100%')
          .maxLines(4)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 14 })
      .borderRadius(10)
      .backgroundColor('#efe6d2')
      .border({ width: 1, color: '#d8c9ab' })
      .margin({ left: 14, right: 14, bottom: 6 })
      .id('customize__font_sample')

      Scroll() {
        Column() {
          // 字体管理入口（第 2 批 F3）
          Column() {
            SettingsRow({
              label: '字体管理',
              mode: 'link',
              value: '',
              reveal: true,
              onRowClick: (): void => { this.onOpenFontManager(); },
            })
            Column().width('100%').height(1).backgroundColor('rgba(232,221,201,0.12)')
          }
          .width('100%')
          .margin({ top: 8, bottom: 8 })

          // ④ 字体：17 款分组列表
          Column() {
            this.sectionTitle('字体')
            ForEach(this.groups(), (g: string) => {
              Text(GROUP_LABEL[g]).fontSize(12).fontColor('rgba(232,221,201,0.6)')
                .width('100%').margin({ top: 12, bottom: 6 })
              ForEach(this.fontsOf(g), (f: FontSpec) => {
                Row() {
                  Text(f.sample).fontSize(17)
                    .fontFamily(f.familyName)
                    .fontColor('#e8ddc9')
                    .width(56)
                  Text(f.familyName).fontSize(15)
                    .fontColor(this.fontSel === (f.font as string) ? '#fff3dd' : 'rgba(232,221,201,0.75)')
                  Blank()
                  if (this.failedFonts.indexOf(f.familyName) >= 0) {
                    Text('未加载').fontSize(12).fontColor('#a33327')
                  } else if (this.fontSel === (f.font as string)) {
                    // 2026-12-01：选中标识三重——金描边＋更深底色＋大号勾选，肉眼一眼可辨
                    AppIcon({ kind: 'check', iconSize: 22, color: '#e8c47a' })
                  }
                }
                .width('100%').height(52).borderRadius(12)
                .padding({ left: 14, right: 14 })
                .backgroundColor(this.fontSel === (f.font as string) ? '#3a2f22' : '#241c16')
                .border({ width: this.fontSel === (f.font as string) ? 2 : 0, color: '#c9a45c' })
                .margin({ bottom: 6 })
                .onClick(() => {
                  // 即时预览：整句样例与行选中当帧切换，再回调 Index 落盘并刷新打字页。
                  this.fontSel = f.font as string;
                  this.onPickFont(f.font as string);
                })
              }, (f: FontSpec) => f.font as string)
            }, (g: string) => g)
          }
          .width('100%').margin({ top: 8 })

          // 第 2 批 F3：每机字体（只读展示；换字体走「字体管理」页）
          Column() {
            Text('每机字体').fontSize(15).fontColor('#e8ddc9')
              .width('100%').margin({ top: 16, bottom: 4 })
            ForEach(MACHINES, (m: MachineSpec, index: number) => {
              Row() {
                Text(MACHINE_LABEL[m.kind as string]).fontSize(13)
                  .fontColor('rgba(232,221,201,0.6)').width(72)
                Text(this.machineFamily(index))
                  .fontSize(14)
                  .fontColor('rgba(232,221,201,0.75)')
                  .fontFamily(this.machineFamily(index).length > 0
                    ? this.machineFamily(index) : 'CourierPrime')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
              }
              .width('100%').height(34)
            }, (m: MachineSpec) => m.kind as string)
          }
          .width('100%').margin({ top: 16 })
        }
        .width('100%').padding({ left: 20, right: 20, bottom: 20 })
      }
      .align(Alignment.Top).layoutWeight(1).width('100%').scrollBar(BarState.Off)
    }
    .layoutWeight(1).width('100%')
  }

  /** 标准件：一个变体选项卡（缩略图＝该变体的真实渲染，文字在下方）。 */
  @Builder
  variantCard(part: string, idx: number, v: string) {
    Column() {
      Image($rawfile(this.partPreviewPath(part, v)))
        .width('100%').height(58)
        .objectFit(ImageFit.Contain)
        .borderRadius(6)
        .hitTestBehavior(HitTestMode.None)
      Text(this.partValueLabel(v))
        .fontSize(10)
        .fontColor(this.partSel[idx] === v ? '#1a1a1a' : '#4a4036')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 4 })
        .hitTestBehavior(HitTestMode.None)
    }
    .width(104).height(88)
    .padding({ left: 4, right: 4, top: 4, bottom: 4 })
    .borderRadius(10)
    .backgroundColor(this.partSel[idx] === v ? '#e8c47a' : '#f3ead8')
    .border({ width: this.partSel[idx] === v ? 2 : 0, color: '#c9a45c' })
    .margin({ right: 8, bottom: 8 })
    .onClick(() => {
      // 2026-12-01：先改本地 @State（立即重算本行四个选项卡的选中样式），再回写 store/Index。
      const next: string[] = this.partSel.slice();
      next[idx] = v;
      this.partSel = next;
      this.onPickPart(part, v);
      hilog.info(0x0000, 'Customize', 'part pick %{public}s=%{public}s', part, v);
    })
  }

  /** 标准件标签：两件变体（按当前机型；每变体一张实物缩略图）。 */
  @Builder
  partsTab() {
    Column() {
      Column() {
        this.sectionTitle('标准件')
        ForEach(PART_ROWS, (part: string, idx: number) => {
          Column() {
            Text(part === 'key-grid' ? '键盘帽形' : '机身配色')
              .fontSize(13).fontColor('rgba(232,221,201,0.65)').width('100%')
              .hitTestBehavior(HitTestMode.None)
            Flex({ wrap: FlexWrap.Wrap }) {
              // 2026-12-01 可用权批：只列**当前机型可用**的变体；不可用变体隐藏（不显示锁态）。
              ForEach(CustomizeStore.partAvailableValues(part, this.machineSel),
                (v: string) => {
                  this.variantCard(part, idx, v)
                }, (v: string) => part + ':' + v + ':' + this.machineSel)
            }.width('100%').margin({ top: 6 })
          }.width('100%').margin({ top: 10 })
        }, (part: string) => part)
      }
      .width('100%').margin({ top: 8 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 20, right: 20, bottom: 20 })
  }

  @Builder
  body() {
    Column() {
      this.tabBar()
      // 每个标签自己的功能说明
      Text(this.activeTabDesc())
        .fontSize(12)
        .fontColor('rgba(232,221,201,0.55)')
        .lineHeight(17)
        .width('100%')
        .padding({ left: 20, right: 20, top: 6, bottom: 8 })
        .maxLines(2)
      Column() {
        if (this.activeTab === 'machine') {
          Scroll() { this.machineTab() }
            .align(Alignment.Top).layoutWeight(1).width('100%').scrollBar(BarState.Off)
        } else if (this.activeTab === 'paper') {
          Scroll() { this.paperTab() }
            .align(Alignment.Top).layoutWeight(1).width('100%').scrollBar(BarState.Off)
        } else if (this.activeTab === 'ribbon') {
          Scroll() { this.ribbonTab() }
            .align(Alignment.Top).layoutWeight(1).width('100%').scrollBar(BarState.Off)
        } else if (this.activeTab === 'font') {
          this.fontTab()
        } else {
          Scroll() { this.partsTab() }
            .align(Alignment.Top).layoutWeight(1).width('100%').scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%').height('100%')
  }

  build() {
    PageShell({
        guidePage: 'customize',
      widthVp: this.widthVp,
      heightVp: this.heightVp,
      title: $r('app.string.page_customize'),
      onBack: () => { this.onBack(); },
      subtitle: $r('app.string.guide_customize_hint'),
      showSubtitle: true,
      content: (): void => { this.body() },
    })
  }
}

/** Customize 页首次引导（与功能同处一源；文案键见 string.json）。 */
export function guideStepsForCustomize(): SpotlightStep[] {
  return [
    { text: $r('app.string.guide_customize_1'), anchorId: 'customize__machine' },
    { text: $r('app.string.guide_customize_2'), anchorId: 'customize__options' },
    { text: $r('app.string.guide_customize_3'), anchorId: 'customize__manage_entry' },
  ];
}
