import { curves } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
/**
 * 26 号稿（打字页面推倒重来）· 零件层：整机一体的盖子／字车／顶盖／融盖控件／纸。
 *
 * 基准坐标系：手机 stageW=362.7vp、stageH=822.5vp（§6 y-map，绝对屏幕坐标）。
 * 组件一律收 (sx, sy) 两个缩放因子：sx＝stageW/362.7，sy＝stageH/822.5。
 * 所有 y 值以设计稿 §6 的 vp 数为准，乘 sy 使用。
 *
 * 层序（自下而上，由 Index 按挂载顺序实现）：
 *   Lid26 → Roller26 → PaperPanel26 → Curl26 → CarriageFront26（横尺／色带／压纸杆／拨杆）
 *   → TopCover26（独立文件，2026-11-30 顶盖重构阶段 1 替换旧顶盖井组件）→ 功能行／字体牌／候选条 → KeyWell → KeyGrid
 */

import { MachineKind, RibbonKind, RibbonRun } from '../../model/DocModel';
import { findRibbon, tierToken } from '../../model/MachineCatalog';
import { PaperRow } from '../../ui/PaperSheet';

/** §6 y-map（手机 vp，绝对屏幕坐标）。 */
export const T26_BASE_W: number = 362.7;
export const T26_BASE_H: number = 822.5;
export const Y_TOPDECK: number = 104;
export const Y_PAPER_BOTTOM: number = 362.4;
export const Y_RULER: number = 356;
export const H_RULER: number = 12;
export const Y_RIBBON: number = 370;
export const H_RIBBON: number = 4;
export const Y_FUNC: number = 514;
export const H_FUNC: number = 36;
export const Y_FONT: number = 550;
export const H_FONT: number = 28;
export const Y_CAND: number = 578;
export const H_CAND: number = 44;
export const Y_GRID: number = 622.3;
export const H_GRID: number = 172.6;
export const MACHINE_X0: number = 8;
export const MACHINE_X1: number = 354.7;

/** 机身基准色（§10）。 */
export function lidColor(machine: MachineKind): string {
  return tierToken(machine, 'base');
}

/** 机身基准色的更暗版本（顶栏黑区／井底邻接）。 */
export function darken(hex: string, k: number): string {
  const h: string = hex.charAt(0) === '#' ? hex.substring(1) : hex;
  if (h.length < 6) { return '#120f0c'; }
  const r: number = Math.round(parseInt(h.substring(0, 2), 16) * (1 - k));
  const g: number = Math.round(parseInt(h.substring(2, 4), 16) * (1 - k));
  const b: number = Math.round(parseInt(h.substring(4, 6), 16) * (1 - k));
  const t: (v: number) => string = (v: number): string => {
    const s: string = v.toString(16);
    return s.length < 2 ? '0' + s : s;
  };
  return '#' + t(r) + t(g) + t(b);
}

/** 亮化（负 k 为压暗）。 */
export function lighten(hex: string, k: number): string {
  const h: string = hex.charAt(0) === '#' ? hex.substring(1) : hex;
  if (h.length < 6) { return '#3a3330'; }
  const r0: number = parseInt(h.substring(0, 2), 16);
  const g0: number = parseInt(h.substring(2, 4), 16);
  const b0: number = parseInt(h.substring(4, 6), 16);
  const f: (v: number) => number = (v: number): number => {
    const x: number = Math.round(v + (255 - v) * k);
    return x < 0 ? 0 : (x > 255 ? 255 : x);
  };
  const t: (v: number) => string = (v: number): string => {
    const s: string = v.toString(16);
    return s.length < 2 ? '0' + s : s;
  };
  return '#' + t(f(r0)) + t(f(g0)) + t(f(b0));
}

/** 批 37：按通道等量加减（L 对称移动，均值不变——用于盖面清漆渐变）。 */
export function shiftColor(hex: string, d: number): string {
  const h: string = hex.charAt(0) === '#' ? hex.substring(1) : hex;
  if (h.length < 6) { return '#adc4b8'; }
  const f: (v: number) => string = (v: number): string => {
    const x: number = Math.round(v + d);
    const c: number = x < 0 ? 0 : (x > 255 ? 255 : x);
    const t: string = c.toString(16);
    return t.length < 2 ? '0' + t : t;
  };
  return '#' + f(parseInt(h.substring(0, 2), 16)) + f(parseInt(h.substring(2, 4), 16)) + f(parseInt(h.substring(4, 6), 16));
}

/** 黄铜token。 */
export const BRASS: string = '#b08d4f';
export const BRASS_HI: string = '#d8b874';
export const STEEL: string = '#8f8f92';
export const STEEL_HI: string = '#cfcfd2';
/** 红色分工（U-5，2026-11-27）：#c8322d 为拟物机身红，只用于机身 RETURN 键与拨杆等机件（本文件内同值字面量同义）；
 *  UI 危险操作红另用 #a33327（删除／清空／移除等，均不在本文件）。
 *  两者语义不同：拟物红是「机器的一部分」，UI 红是「界面上的危险提示」，不要统一、也不要互换。
 */
export const RED26: string = '#c8322d';

/** 机器顶部深色带（顶栏黑区 0–104vp 的底）。 */
interface CapArgs {
  label: string;
  idx: number;
  cb: () => void;
  active: boolean;
  /** 照片插入 正文批：照片键的稳定锚点 id（其它键留空，内部补唯一 id）。 */
  id: string;
}

@Component
export struct TopDeck26 {
  @Prop machine: MachineKind = MachineKind.UPRIGHT_1920S;
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 104;
  @Prop sx: number = 1;
  @Prop sy: number = 1;

  /**
   * 批 75：按**机盖 base 的明度**分浅/深两支（不再写死 1950s）。
   * 相对亮度 = 0.299R + 0.587G + 0.114B；>140 视为浅 base。
   * 实测：1920s #1e1c1a=28.3 深／1930s #3a4038=61.3 深／
   *       1950s #d8cbb0=203.9 浅／1960s #a8a8a0=167.0 浅／2020s #adc4b8=187.8 浅。
   */
  private isLightBase(): boolean {
    const hex: string = tierToken(this.machine, 'base');
    const h: string = hex.charAt(0) === '#' ? hex.substring(1) : hex;
    if (h.length < 6) { return false; }
    const r: number = parseInt(h.substring(0, 2), 16);
    const g: number = parseInt(h.substring(2, 4), 16);
    const b: number = parseInt(h.substring(4, 6), 16);
    return (0.299 * r + 0.587 * g + 0.114 * b) > 140;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 批 38 §3：顶栏去黑——与盖面同色薄荷绿（四机各用本机 token）
      Column()
        .width('100%').height('100%')
        .backgroundColor('#00000000')
      Column().width('100%').height(1.2 * this.sy)
        .backgroundColor(shiftColor(lidColor(this.machine), -12))
        .position({ x: 0, y: this.heightVp - 1.2 * this.sy })
    }
    .width(this.widthVp).height(this.heightVp)
  }
}

/** 边距三角标记（批 36 修正：ArkUI 的 Path/Polygon fill 在真机不显色，改用逐行 Column 叠出三角，颜色必生效）。 */
@Component
export struct TriMark26 {
  @Prop w: number = 7;
  @Prop h: number = 6;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop color: string = '#c8322d';

  private stepRows(): number[] {
    const a: number[] = [];
    for (let i = 0; i < 8; i++) {
      a.push(i);
    }
    return a;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      ForEach(this.stepRows(), (i: number) => {
        Column()
          .width((this.w * (8 - i) / 8) * this.sx)
          .height((this.h / 8) * this.sy)
          .backgroundColor(this.color)
          .position({
            x: (this.w * i / 16) * this.sx,
            y: (this.h * i / 8) * this.sy,
          })
      }, (i: number) => 'tri' + i.toString())
    }
    .width(this.w * this.sx).height(this.h * this.sy)
  }
}

// ---------------------------------------------------------------------------
// 顶区（黑区 0–104）：黄铜铭牌／出纸槽／库与菜单
// 2026-11-29 拉链灯批：左上角返回拨杆已拆除（页面返回只走系统全面屏手势／Index.onBackPress），
// 原位置改由 Stage26 的 chainZone 挂 PullChain26（拉链灯开关）；顶区本身只留右侧出纸槽。
// ---------------------------------------------------------------------------
@Component
export struct TopZone26 {
  @Prop machine: MachineKind = MachineKind.UPRIGHT_1920S;
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 104;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop docTitle: string = '';
  @Prop soundOn: boolean = true;
  @Prop guideEnabled: boolean = true;
  /** 成就解锁高亮（铭牌亮起）。 */
  @Prop achGlow: boolean = false;
  /** 2026-12-03 导出槽重做：纸张落槽时的槽口下沉回弹量（vp，0＝静止）。 */
  @Prop slotBump: number = 0;
  onExportSlot: () => void = (): void => {};

  build() {
    // 批 64（T8）：顶栏改 flex 行——左侧留给拉链灯（Stage26 chainZone 覆盖层），出纸槽在右（Blank 撑开），
    // 两者顶边都落在 48·sy（批 63 实测：y=14·sy 会被画到状态栏底下，节点 y≈76px、屏上不可见）。
    // 右内距 = 机器宽 − 350·sx，使槽口左缘仍落在 300·sx（N6 的 (1170,149) 不变）。
    Column() {
      Row() {
        Blank()

        // 出纸槽（行内右侧子项；点按行为＝导出 txt ＋ 300ms 纸片滑出，hilog 三连可证）
        Stack({ alignContent: Alignment.TopStart }) {
          Column().width(50 * this.sx).height(10 * this.sy)
            .backgroundColor('#0b0a09')
            .border({ width: 1, color: '#6d6d70' })
            .borderRadius(2)
          Column().width(44 * this.sx).height(3 * this.sy)
            .linearGradient({ direction: GradientDirection.Right, colors: [['#f2ead8', 0.0], ['#cfc4ad', 1.0]] })
            .position({ x: 3 * this.sx, y: 1 * this.sy })
        }
        .width(50 * this.sx).height(12 * this.sy)
        // 2026-12-03 导出槽重做：落槽回弹（只动渲染位移，不改命中区尺寸）
        .translate({ y: this.slotBump })
        .id('p26_export_slot')
        .accessibilityText('出纸槽')
        .accessibilityLevel('yes')
        .onClick(() => { this.onExportSlot(); })
      }
      .width('100%')
      .padding({ left: 8 * this.sx, right: this.padRightSlot() })
      .alignItems(VerticalAlign.Top)
    }
    .width(this.widthVp).height(this.heightVp)
    .padding({ top: 48 * this.sy })
    .alignItems(HorizontalAlign.Start)
    .clip(true)
    // 空白处不挡下面字车拨杆的拖拽（子件仍各自可点）
    .hitTestBehavior(HitTestMode.Transparent)
  }

  /** 出纸槽右内距：让槽口左缘落在 300·sx（机器宽不足时保底 4vp）。 */
  private padRightSlot(): number {
    const p: number = this.widthVp - 350 * this.sx;
    return p > 4 ? p : 4;
  }
}

// ---------------------------------------------------------------------------
// 盖子（机身）：木纹＋柔光＋顶盖区 4 颗螺丝（另 4 颗在钢板四角，由 KeyWell 开孔露出）
// ---------------------------------------------------------------------------

/**
 * 2026-11-29 光池合一（用户 18:14 纠正）：顶部白光与挂点暖池不再是两层叠加，
 * 合成一张预渲染光图，整盖面只留这一层光，由拉链灯单处控制。
 * 素材是同一设计的两种画幅（数值是**素材自身属性**，不是设备常量）：
 *   手机版 `lamp-field-v1.png`      1224×2776 ⇒ 0.4409
 *   平板宽版 `lamp-field-v1-wide.png` 1600×2560 ⇒ 0.625
 * 选图只比「盖板盒宽高比（widthVp/heightVp）更接近哪张」，再配 ImageFit.Contain——
 * 盒比与图比 1:1 ⇒ 铺满且零拉伸（不再需要 Fill 例外）。
 */
const LAMP_FIELD_ASPECT_PHONE: number = 1224 / 2776;
const LAMP_FIELD_ASPECT_WIDE: number = 1600 / 2560;
const LID_LOG_TAG: string = 'Lid26';
const LID_LOG_DOMAIN: number = 0x0100;

@Component
export struct Lid26 {
  @Prop machine: MachineKind = MachineKind.UPRIGHT_1920S;
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 822.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop topVp: number = 104;
  /**
   * 2026-11-29 光池合一：机身侧只有一张光图（白顶光＋挂点暖池合成），
   * 由拉链灯单处控制：亮 80ms／灭 260ms，关灯整层归零（盖面回到底色）。
   * 这一层在机身盖上，纸上与 UI 铬件（顶栏／键盘）都在它上面，所以只染机身、不挡任何交互。
   * 纸面那一半光场由 PaperPanel26 内部用同一色温／衰减的纸面光图绘制（见 make-lamp-field.py）。
   */
  @Prop lampOn: boolean = true;

  /** 选图打点（每次盖板组件创建一次，供真机取证）。 */
  aboutToAppear(): void {
    hilog.info(LID_LOG_DOMAIN, LID_LOG_TAG, 'lampField wide=%{public}d aspect=%{public}s',
      this.lampFieldWide() ? 1 : 0, this.lidAspect().toFixed(4));
  }

  /** 盖板盒宽高比：由布局量 widthVp/heightVp 派生（异常值回落手机画幅）。 */
  private lidAspect(): number {
    if (this.widthVp > 0 && this.heightVp > 0) {
      return this.widthVp / this.heightVp;
    }
    return LAMP_FIELD_ASPECT_PHONE;
  }

  /** 盒比更接近平板画幅（0.625）用宽版，否则用手机原图（0.4409）。 */
  private lampFieldWide(): boolean {
    const a: number = this.lidAspect();
    return Math.abs(a - LAMP_FIELD_ASPECT_WIDE) < Math.abs(a - LAMP_FIELD_ASPECT_PHONE);
  }

  /** 唯一光层：Contain＋等画幅图 ⇒ 1:1 铺满、不拉伸、无留白；opacity 由灯态驱动。 */
  @Builder
  lampField() {
    if (this.lampFieldWide()) {
      Image($rawfile('ui-parts/lamp-field-v1-wide.png'))
        .width('100%').height('100%').objectFit(ImageFit.Contain)
        .opacity(this.lampOn ? 1 : 0)
        .animation({ duration: this.lampOn ? 80 : 260, curve: Curve.EaseInOut })
        .hitTestBehavior(HitTestMode.None)
    } else {
      Image($rawfile('ui-parts/lamp-field-v1.png'))
        .width('100%').height('100%').objectFit(ImageFit.Contain)
        .opacity(this.lampOn ? 1 : 0)
        .animation({ duration: this.lampOn ? 80 : 260, curve: Curve.EaseInOut })
        .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  screw(cx: number, cy: number) {
    Stack({ alignContent: Alignment.Center }) {
      // 批 42：沉孔暗环（比盖面暗 L≈0.06）→ 盘面（上亮下暗）→ 一字槽（长 70%、带高光边）
      Column().width(11 * this.sx).height(11 * this.sx)
        .backgroundColor('#0e1a15').opacity(0.45).borderRadius(5.5 * this.sx)
        .position({ x: -2.5 * this.sx, y: -2 * this.sy })
      Column().width(7 * this.sx).height(7 * this.sx)
        .linearGradient({ direction: GradientDirection.Bottom,
          colors: [['#e6e6ea', 0.0], ['#a9a9b0', 0.45], ['#5f5f66', 1.0]] })
        .borderRadius(3.5 * this.sx)
      Column().width(4.9 * this.sx).height(1.2 * this.sy)
        .backgroundColor('#2b2b2e').rotate({ angle: 24 })
      Column().width(4.9 * this.sx).height(0.5 * this.sy)
        .backgroundColor('#f2f2f5').opacity(0.55).rotate({ angle: 24 })
        .translate({ x: 0, y: -0.8 * this.sy })
    }
    .width(6 * this.sx).height(6 * this.sx)
    .position({ x: cx * this.sx - 3 * this.sx, y: cy * this.sy - 3 * this.sx })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 批 38 §1a：光滑珐琅——纯色底＋边缘倒角线（1.5vp、比 token 亮 L+0.08）
      Column().width('100%').height('100%').backgroundColor(lidColor(this.machine))
        .hitTestBehavior(HitTestMode.None)
      // 2026-11-29 光池合一：白顶光＋挂点暖池合成一层（预渲染 PNG，真机 radial/blur 会出黄块）；
      // 亮 80ms／灭 260ms 不对称；关灯整层归零、盖面回到底色。层序：底色之上、倒角线／螺丝之下。
      this.lampField()

      // 批 38 §1b：边缘倒角线（最上层，1.5vp、比 token 亮 L+0.08，沿盖面边缘一圈）
      Column().width('100%').height('100%')
        .border({ width: 1.5 * this.sx, color: shiftColor(lidColor(this.machine), 26) })
        .hitTestBehavior(HitTestMode.None)

      // 顶盖区左右各两颗螺丝（上沿 y390、腰部 y470）
      this.screw(24, 200)
      this.screw(338, 200)
      // 2026-11-30 顶盖重构阶段 1（D5）：y=390 两颗落在新盖板矩形内，由盖板 PNG 自带螺丝取代，
      // 跳过不画；y=470 两颗在盖板外（平板落字体条带、手机落功能行带/EN 帽下），照常画。
      this.screw(24, 470)
      this.screw(338, 470)
      this.screw(24, 700)
      this.screw(338, 700)
    }
    .width(this.widthVp).height(this.heightVp)
    .clip(true)
  }
}

// ---------------------------------------------------------------------------
// 功能行（7 颗象牙键帽，融盖；照片插入正文批由六键扩为七键）
// ---------------------------------------------------------------------------
@Component
export struct FunctionCaps26 {
  /** 行实际跨度（七键总宽，手机基准 216vp；Index 传 216×xk）。 */
  @Prop widthVp: number = 216;
  @Prop heightVp: number = 67;
  /**
   * 2026-11-30 功能行改排批（Q10 滚花轮 A）：行左端预留轮位。
   * 手机基准 21.762vp = 6% 机宽（轮本体 4.5%W + 轮与首键间隙 1.5%W），Index 传 0.06×machineW。
   * 键列从 wheelSlotVp 起排，六键等分余下跨度；手机首键左缘 ≥ 20vp 门槛由此外推。
   */
  @Prop wheelSlotVp: number = 21.762;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop langActive: boolean = false;
  /** F5/R17：语言键标签直接订阅 AppStorage 字符串，切中英后必刷新。 */
  @StorageLink('langLabel') langDyn: string = 'EN';
  @StorageLink('langZh') zhState: boolean = false;
  @Prop symbolActive: boolean = false;
  /** 照片插入 正文批：第七键「照片」文案（Index 从资源键 photo_button 解析后传入）。 */
  @Prop photoLabel: string = '照片';
  /** 批 71：功能行按下态（-1＝无）。与 KeyGrid.pressedId 同口径，驱动下沉 2vp + scaleY 0.94。 */
  @State pressedIdx: number = -1;
  onLang: () => void = (): void => {};
  onDelete: () => void = (): void => {};
  onNewline: () => void = (): void => {};
  onPaper: () => void = (): void => {};
  onBackLine: () => void = (): void => {};
  onSymbols: () => void = (): void => {};
  /** 照片插入 正文批：第七键——在光标行后插入照片行。 */
  onPhoto: () => void = (): void => {};

  /** 键距＝键宽：行跨度扣掉轮位后七等分（双机同式，随 sx 缩放）。 */
  private pitchVp(): number {
    return (this.widthVp - this.wheelSlotVp) / 7;
  }

  /** 键帽等比缩小系数：相对原 36·sx 键距的缩放（2026-11-30 功能行改排批）。 */
  private capK(): number {
    const base: number = 36 * this.sx;
    return base > 0 ? this.pitchVp() / base : 1;
  }

  /** F5：@Builder 用单个对象参数（按引用），标签/按下态才会随状态刷新。 */
  @Builder
  cap(args: CapArgs) {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%')
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [['#f4efe3', 0.0], ['#eae5d9', 0.5], ['#bfb6a4', 1.0]],
        })
        .borderRadius(4 * this.capK())
        .border({ width: 1, color: args.active ? '#c8322d' : '#8f8677' })
        .shadow({ radius: 4, color: '#00000088', offsetX: 0, offsetY: 2 })
      if (args.label === 'BL') {
        // 退行：矢量箭头（不用 ↩ 字符，系统字体把它渲成蓝底 emoji）
        Stack({ alignContent: Alignment.TopStart }) {
          Path({ commands: 'M15 3 L4 3 L4 16' }).stroke('#241f1a').strokeWidth(1.6).fillOpacity(0)
            .width(17).height(18)
          Path({ commands: 'M0 0 L5 3.2 L0 6.4 Z' }).fill('#241f1a')
            .width(5).height(6.4).position({ x: 1.5, y: 12.4 })
        }
        .width(19 * this.sx).height(20 * this.sx)
        .translate({ y: -1.5 * this.sy })
      } else {
        Text(args.label)
          .fontSize((args.label.length > 1 ? 11 : 14) * this.sx * this.capK())
          .fontColor('#241f1a')
          .fontFamily('CourierPrime')
          .maxLines(1)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ left: 2, right: 2 })
          .translate({ y: -1.5 })
      }
      Column().width(38 * this.sx * this.capK()).height(2 * this.sx * this.capK()).backgroundColor('#2a221b')
        .position({ x: -1 * this.sx * this.capK(), y: 31 * this.sx * this.capK() })
    }
    // 2026-11-30 功能行改排批：键宽＝键距（行跨度扣轮位后六等分），键高与键内元素等比乘 capK；
    // 原批 66 的 36×30·sx 键距在行左端让出滚花轮位后缩至 32.37×26.98·sx。
    .width(this.pitchVp()).height(30 * this.sx * this.capK())
    .position({ x: this.wheelSlotVp + (args.idx * this.pitchVp()), y: 3 * this.sx })
    // 照片插入 正文批：照片键固定锚点 function_row__photo；其余键补唯一 id，避免空 id 重复。
    .id(args.id.length > 0 ? args.id : 'function_cap__' + args.idx.toString())
    // 批 71（用户 2026-11-22 定）：功能键要有**和键盘一样的按下效果**。
    // 口径与 KeyGrid.capCell 完全一致：下沉 2vp（绝对值，不随 sx 缩放——键盘在平板也是 2vp）、
    // scaleY 0.94、90ms springMotion(0.34, 0.9)；按下态由本组件的 pressedIdx 驱动。
    .translate({ y: this.pressedIdx === args.idx ? 2 : 0 })
    .scale({ y: this.pressedIdx === args.idx ? 0.94 : 1 })
    .animation({ duration: 90, curve: curves.springMotion(0.34, 0.9) })
    .onTouch((e: TouchEvent) => {
      if (e.type === TouchType.Down) {
        this.pressedIdx = args.idx;
      } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
        this.pressedIdx = -1;
      }
    })
    // 批 62 收尾：功能行六键的无障碍文本（读屏朗读名与按钮显示一致）
    .accessibilityText(args.label === 'BL' ? '退行' : args.label)
    .accessibilityLevel('yes')
    .onClick(() => { args.cb(); })
  }

  build() {
    // F5/R17：标签直接由语言状态决定，不依赖父级拼好的字符串（原先切中文后仍显示 EN）
    // 照片插入 正文批：六键改七键等分，第七键「照片」在行末。
    Stack({ alignContent: Alignment.TopStart }) {
      this.cap({ label: this.langDyn.length > 0 ? this.langDyn : 'EN', idx: 0,
        cb: this.onLang, active: this.langActive || this.zhState, id: '' })
      this.cap({ label: '⌫', idx: 1, cb: this.onDelete, active: false, id: '' })
      this.cap({ label: '⏎', idx: 2, cb: this.onNewline, active: false, id: '' })
      this.cap({ label: '↻', idx: 3, cb: this.onPaper, active: false, id: '' })
      this.cap({ label: 'BL', idx: 4, cb: this.onBackLine, active: false, id: '' })
      this.cap({ label: 'Aa', idx: 5, cb: this.onSymbols, active: this.symbolActive, id: '' })
      this.cap({ label: this.photoLabel, idx: 6, cb: this.onPhoto, active: false,
        id: 'function_row__photo' })
    }
    .width(this.widthVp).height(this.heightVp)
  }
}

// ---------------------------------------------------------------------------
// 字体条（盖上的刻字金属牌）
// ---------------------------------------------------------------------------
@Component
export struct FontPlate26 {
  @Prop widthVp: number = 346.7;
  @Prop heightVp: number = 28;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop label: string = 'Courier Prime';
  onFont: () => void = (): void => {};

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Row()
        .width(240 * this.sx).height(20 * this.sy)
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [[BRASS_HI, 0.0], [BRASS, 0.5], ['#7a5f2e', 1.0]],
        })
        .borderRadius(2)
        .border({ width: 1, color: '#5c4720' })
        .shadow({ radius: 3, color: '#00000099', offsetX: 0, offsetY: 1 })
      Text(this.label)
        .fontSize(11).fontColor('#2a1f10').fontFamily('CourierPrime').maxLines(1)
        .textAlign(TextAlign.Center).width(240 * this.sx)
        .translate({ y: -1 * this.sy })
    }
    .width(this.widthVp).height(this.heightVp)
    // 批 62 收尾：无障碍文本（读屏朗读名与元素一致）
    .accessibilityText('字体')
    .accessibilityLevel('yes')
    .onClick(() => { this.onFont(); })
  }
}

// ---------------------------------------------------------------------------
// 候选条（盖上的深色纸条；F5/R1：数量与字号跟设置走，超宽翻页；无候选留空）
// ---------------------------------------------------------------------------
@Component
export struct CandStrip26 {
  @Prop machine: MachineKind = MachineKind.UPRIGHT_1920S;
  @Prop widthVp: number = 346.7;
  @Prop heightVp: number = 44;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop candidates: string[] = [];
  @Prop pinyin: string = '';
  /** 打字页候选栏字体批：与纸面同源的渲染族名（候选词与拼音串共用）。 */
  @Prop candFontFamily: string = 'CourierPrime';
  /** F5/R1：候选字号与页码走 AppStorage（@Prop 经 Stage26 槽位不刷新）。 */
  @StorageLink('candFont') fontSizeVp: number = 15;
  @StorageLink('candPage') pageNo: number = 0;
  @StorageLink('candPages') pageCount: number = 0;
  onPick: (i: number) => void = (_i: number): void => {};
  onPrevPage: () => void = (): void => {};
  onNextPage: () => void = (): void => {};

  private shown(): string[] {
    // F5 返工（R1）：按实际宽度累加（字数×字号＋间隔 8vp），行宽 264vp（扣拼音串）即断页；
    // 与 Index.candRanges 同口径，这里只做兜底（Index 已按同规则切页）。
    const budget: number = 264;
    const out: string[] = [];
    let used: number = 0;
    for (let i = 0; i < this.candidates.length; i++) {
      const c: string = this.candidates[i];
      const w: number = c.length * this.fontSizeVp + 8;
      if (used > 0 && used + w > budget) { break; }
      used += w;
      out.push(c);
    }
    return out;
  }
  private canPage(): boolean {
    return this.pageCount > 1;
  }

  /** 翻页热区宽度：从候选栏左缘到候选词行起点（右侧对称），设计基准约 40vp。 */
  private pageHotW(): number {
    return (this.widthVp - 300 * this.sx) / 2 + 18 * this.sx;
  }

  /**
   * 批 75：按**机盖 base 的明度**分浅/深两支（不再写死 1950s）。
   * 相对亮度 = 0.299R + 0.587G + 0.114B；>140 视为浅 base。
   * 实测：1920s #1e1c1a=28.3 深／1930s #3a4038=61.3 深／
   *       1950s #d8cbb0=203.9 浅／1960s #a8a8a0=167.0 浅／2020s #adc4b8=187.8 浅。
   */
  private isLightBase(): boolean {
    const hex: string = tierToken(this.machine, 'base');
    const h: string = hex.charAt(0) === '#' ? hex.substring(1) : hex;
    if (h.length < 6) { return false; }
    const r: number = parseInt(h.substring(0, 2), 16);
    const g: number = parseInt(h.substring(2, 4), 16);
    const b: number = parseInt(h.substring(4, 6), 16);
    return (0.299 * r + 0.587 * g + 0.114 * b) > 140;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Row()
        .width(300 * this.sx).height(30 * this.sy)
        .backgroundColor(this.isLightBase() ? '#e8dfcc' : '#241f19')
        .border({ width: 1.2, color: this.isLightBase() ? '#7a6647' : '#0b0908' })
        .borderRadius(2)
        .shadow({ radius: 3, color: '#00000099', offsetX: 0, offsetY: 1 })
        .position({ x: (this.widthVp - 300 * this.sx) / 2, y: 7 * this.sy })
      Row({ space: 8 * this.sx }) {
        if (this.pinyin.length > 0 && this.candidates.length > 0) {
          Text(this.pinyin + ' ').fontSize(13)
            .fontFamily(this.candFontFamily)
            .fontColor(this.isLightBase() ? '#5a4a33' : '#b8a98f')
        }
        ForEach(this.shown(), (c: string, i: number) => {
          Text(c)
            .fontSize(this.fontSizeVp)
            .fontFamily(this.candFontFamily)
            .fontColor(this.isLightBase() ? '#241f19' : '#f0e8d8')
            .maxLines(1)
            // 批 62 收尾：候选格的无障碍文本＝候选词本身（读屏朗读与格内显示一致）
            .accessibilityText(c)
            .accessibilityLevel('yes')
            .onClick(() => { this.onPick(i); })
        }, (c: string, i: number) => this.pageNo.toString() + '_' + i.toString() + c)
      }
      .width(264 * this.sx)
      .clip(true)
      .justifyContent(FlexAlign.Center)
      .position({ x: (this.widthVp - 300 * this.sx) / 2 + 18 * this.sx, y: 14 * this.sy })
      // F4：翻页热区——左右各占一条从栏缘到候选词行起点的整高竖条，
      // 箭头字形居中；候选词行（x 41.35·sx 起，宽 264·sx）不被覆盖。
      if (this.canPage() && this.pageNo > 0) {
        Column() {
          Text('‹').fontSize(18)
            .fontFamily(this.candFontFamily)
            .fontColor(this.isLightBase() ? '#5a4a33' : '#d8c9ab')
        }
        .width(this.pageHotW())
        .height(this.heightVp)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor('#00000000')
        .position({ x: 0, y: 0 })
        .accessibilityText('上一页候选')
        .onClick(() => { this.onPrevPage(); })
      }
      if (this.canPage() && this.pageNo + 1 < this.pageCount) {
        Column() {
          Text('›').fontSize(18)
            .fontFamily(this.candFontFamily)
            .fontColor(this.isLightBase() ? '#5a4a33' : '#d8c9ab')
        }
        .width(this.pageHotW())
        .height(this.heightVp)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor('#00000000')
        .position({ x: this.widthVp - this.pageHotW(), y: 0 })
        .accessibilityText('下一页候选')
        .onClick(() => { this.onNextPage(); })
      }
    }
    .width(this.widthVp).height(this.heightVp)
  }
}

// ---------------------------------------------------------------------------
// 纸（活纸：纸纹＋真文字＋落字点；连续纸条，上端被卷曲覆盖）
// ---------------------------------------------------------------------------

/** 色带枚举归一化：未知值一律按黑色（默认色带），绝不崩。 */
function ribbonKindOf(value: string): RibbonKind {
  if (value === RibbonKind.BLUE) {
    return RibbonKind.BLUE;
  }
  if (value === RibbonKind.RED) {
    return RibbonKind.RED;
  }
  return RibbonKind.BLACK;
}

/** 该行的墨色：按行落字时记下的色带查目录（与 components/PaperSheet.ets 同口径）。 */
function inkColorOf(row: PaperRow): string {
  return findRibbon(ribbonKindOf(row.ribbon)).inkColor;
}

/** 纸面一行的墨色片段（行内多色时按 runs 切）。 */
interface PaperSeg {
  text: string;
  color: string;
}

/** 行内墨色片段：无 runs 即整行一段；有 runs 时逐段取色（越界防御性截断）。 */
function segmentsOf(row: PaperRow): PaperSeg[] {
  const out: PaperSeg[] = [];
  const runs: RibbonRun[] | undefined = row.runs;
  if (runs === undefined || runs.length === 0) {
    out.push({ text: row.text, color: inkColorOf(row) });
    return out;
  }
  let pos: number = 0;
  for (let i = 0; i < runs.length; i++) {
    let end: number = pos + runs[i].n;
    if (end > row.text.length) {
      end = row.text.length;
    }
    if (end > pos) {
      out.push({ text: row.text.substring(pos, end), color: findRibbon(runs[i].ribbon).inkColor });
    }
    pos = end;
  }
  return out;
}

@Component
export struct PaperPanel26 {
  @Prop leftVp: number = 156;
  @Prop topVp: number = 104;
  @Prop widthVp: number = 220;
  @Prop heightVp: number = 258.4;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 逐行数据（文本 + 该行落字时的色带）：墨色按行取 findRibbon，不再整纸单色。 */
  @Prop rows: PaperRow[] = [];
  @Prop fontSizeVp: number = 11.9;
  @Prop lineHeightVp: number = 21;
  @Prop marginLVp: number = 25;
  @Prop marginRVp: number = 30;
  @Prop marginTVp: number = 12;
  @Prop fontFamily: string = 'CourierPrime';
  @Prop cursorXVp: number = 25;
  @Prop cursorYVp: number = 12;
  /** 整卷上移量（光标行超出可见区时）。 */
  @Prop scrollYVp: number = 0;
  @Prop textureRawfile: string = 'paper-letter.png';
  /** 批 62（任务 3）：纸张自定义——底色／纹理／横线（空/未开则落回纸种默认）。 */
  @Prop customPaperColor: string = '';
  @Prop customTextureRawfile: string = '';
  @Prop ruledOn: boolean = false;
  /** 批 36 §4.3：纸面标题（文档名）与页码（右上）。 */
  @Prop docTitle: string = '';
  @Prop pageNo: string = '';
  /** 批 43：装纸/出纸时标题与光标淡入淡出（纸纹理不参与）。 */
  @Prop contentOpacity: number = 1;
  /**
   * 2026-11-29 光池合一：纸面侧光场（纸局部坐标，由 Carriage26 换算；裁到纸幅，文字在它上面）。
   * 纸面光图与盖面光图同一色温／衰减口径，但光斑放宽（见 tools/make-lamp-field.py）；
   * 按画布尺寸 1:1 屏幕对齐，只有 lampOn 一处透明度（亮 80ms／灭 260ms）。
   */
  @Prop lampOn: boolean = true;
  @Prop lampImageLeftVp: number = 0;
  @Prop lampImageTopVp: number = 0;
  @Prop lampImageWVp: number = 0;
  @Prop lampImageHVp: number = 0;
  @Prop lampPaperWide: boolean = false;

  private textW(): number {
    return this.widthVp - this.marginLVp - this.marginRVp;
  }

  /** ForEach key 用：行内墨色分段签名（分段变化时重建该行）。 */
  private runKey(row: PaperRow): string {
    const runs: RibbonRun[] | undefined = row.runs;
    if (runs === undefined) {
      return '';
    }
    let s: string = '';
    for (let i = 0; i < runs.length; i++) {
      s = s + runs[i].n.toString() + runs[i].ribbon;
    }
    return s;
  }

  @Builder
  texture() {
    // 批 39（任务 7）：统一换成 paper-cream-v1 中性纸纹理——opacity 1.0、Cover（等比缩放＋居中裁切，不 Fill 硬拉）
    // 批 44：纸 v2——顶缘卷曲＋厚度＋卷底淡影已烤进贴图（1484×2066，与纸盒 0.7183 一致）
    // 批 62（任务 3）：自定义底色（在最底层；空则透明，不干扰纸种）
    if (this.customPaperColor.length > 0) {
      Column().width('100%').height('100%')
        .backgroundColor(this.customPaperColor)
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.None)
    }
    // 批 64（T3）：纸盒改 flex 后，纸的宽高比＝Pw/纸高＝0.7183（与贴图 1484×2066 一致），
    // 所以贴图改回 Fill——Contain 在「窄高盒」里会留白（真机 2280 前身实测：纸顶/纸底各一条白带）。
    // F2/A142：导入纸纹是沙箱文件（绝对路径），$rawfile 只认 HAP 内资源名，会报 AceResource 9001005；
    // 自定义纸纹改走 file:// 路径加载（与 PaperStage／字体导入同一口径），内置四种纸纹仍走 $rawfile。
    if (this.customTextureRawfile.length > 0) {
      Image('file://' + this.customTextureRawfile)
        .width('100%').height('100%').objectFit(ImageFit.Fill).opacity(1.0)
        .onError(() => {
          hilog.error(0x0100, 'Paper26', 'custom texture load failed path=%{public}s', this.customTextureRawfile);
        })
    } else {
      Image($rawfile(this.textureRawfile.length > 0 ? this.textureRawfile : 'ui-parts/paper-cream-v5.png'))
        .width('100%').height('100%').objectFit(ImageFit.Fill).opacity(1.0)
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').backgroundColor('#faf8f2')
      this.texture()
      // 2026-11-29 光池合一：纸面侧光场——裁到纸幅，压在纸纹之上、横线／文字之下。
      // 与盖面同一光场：纸面光图按画布尺寸 1:1 屏幕对齐（左/上偏移由 Carriage26 换算），
      // 同一色温／衰减、光斑放宽；关灯整层归零，纸面回到底色。
      Stack() {
        if (this.lampPaperWide) {
          Image($rawfile('ui-parts/lamp-field-paper-v1-wide.png'))
            .width(this.lampImageWVp).height(this.lampImageHVp)
            .objectFit(ImageFit.Fill)
            .position({ x: this.lampImageLeftVp, y: this.lampImageTopVp })
            .opacity(this.lampOn ? 1 : 0)
            .animation({ duration: this.lampOn ? 80 : 260, curve: Curve.EaseInOut })
            .hitTestBehavior(HitTestMode.None)
        } else {
          Image($rawfile('ui-parts/lamp-field-paper-v1.png'))
            .width(this.lampImageWVp).height(this.lampImageHVp)
            .objectFit(ImageFit.Fill)
            .position({ x: this.lampImageLeftVp, y: this.lampImageTopVp })
            .opacity(this.lampOn ? 1 : 0)
            .animation({ duration: this.lampOn ? 80 : 260, curve: Curve.EaseInOut })
            .hitTestBehavior(HitTestMode.None)
        }
      }
      .width('100%').height('100%')
      .clip(true)
      .hitTestBehavior(HitTestMode.None)
      // 批 62（任务 3）：横线（与纸自定义预览同口径：每 lineHeightVp 一条，从上内边距起）
      if (this.ruledOn) {
        ForEach(new Array(Math.max(1, Math.floor((this.heightVp - this.marginTVp) / this.lineHeightVp))),
          (x: undefined, k: number) => {
            Column().width(this.widthVp - this.marginLVp * 2).height(0.6)
              .backgroundColor('#00000014')
              .position({ x: this.marginLVp, y: this.marginTVp + k * this.lineHeightVp })
              .hitTestBehavior(HitTestMode.None)
          }, (x: undefined, k: number) => 'rule' + k.toString())
      }
      // 批 39 任务 7：左右纸边极淡阴影（1.5vp、黑 9%），读得出纸有厚度
      Column().width(1.5 * this.sx).height('100%')
        .linearGradient({ direction: GradientDirection.Right, colors: [['#00000017', 0.0], ['#00000000', 1.0]] })
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.None)
      Column().width(1.5 * this.sx).height('100%')
        .linearGradient({ direction: GradientDirection.Left, colors: [['#00000017', 0.0], ['#00000000', 1.0]] })
        .position({ x: this.widthVp - 1.5 * this.sx, y: 0 })
        .hitTestBehavior(HitTestMode.None)
      // 批 39 任务 8：纸下沿静影（横尺压住纸下缘的上下关系，2vp）
      Column().width('100%').height(2 * this.sy)
        .linearGradient({ direction: GradientDirection.Top, colors: [['#0000001a', 0.0], ['#00000000', 1.0]] })
        .position({ x: 0, y: this.heightVp - 2 * this.sy })
        .hitTestBehavior(HitTestMode.None)
      // 纸面文字（行高 lineHeight，左内缩 marginL，上内缩 marginT；整卷随 typing 上移）
      // 墨色逐行取该行 ribbon（换色带只影响后续落字，已有行不变）；字体/字号/行高不变。
      Column() {
        ForEach(this.rows, (row: PaperRow, i: number) => {
          if (row.photo !== undefined && row.photo.length > 0) {
            // 照片插入 正文批：照片行渲染 Image 块（宽＝纸面文字区，高按 A2 的 N×行高，圆角 8）。
            // 不参与文字编辑；第一步退格选中时画 2vp 金色描边（与纸纹导入行同视觉）。
            Stack() {
              Image('file://' + row.photo)
                .width('100%').height('100%')
                .objectFit(ImageFit.Cover)
                .borderRadius(8)
                // 第一步退格选中：2vp 金色描边（与纸纹导入行同视觉）。
                .border({ width: row.photoSelected === true ? 2 : 0, color: '#c9a45c' })
            }
            .width(this.textW())
            .height(row.photoHeightVp !== undefined && row.photoHeightVp > 0
              ? row.photoHeightVp : this.lineHeightVp)
          } else if (row.runs !== undefined && row.runs.length > 1) {
            // 打字页换色批：同一行有多个墨色段时用 Span 逐段上色。
            Text() {
              ForEach(segmentsOf(row), (seg: PaperSeg, k: number) => {
                Span(seg.text)
                  .fontSize(this.fontSizeVp)
                  .fontFamily(this.fontFamily)
                  .fontColor(seg.color)
              }, (seg: PaperSeg, k: number) => k.toString() + ':' + seg.color)
            }
            .lineHeight(this.lineHeightVp)
            .width(this.textW())
            .textAlign(TextAlign.Start)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Clip })
          } else {
            Text(row.text.length > 0 ? row.text : ' ')
              .fontSize(this.fontSizeVp)
              .fontFamily(this.fontFamily)
              .fontColor(inkColorOf(row))
              .lineHeight(this.lineHeightVp)
              .width(this.textW())
              .textAlign(TextAlign.Start)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Clip })
          }
        }, (row: PaperRow, i: number) => i.toString() + ':' + row.text + ':' + row.ribbon +
          ':' + this.runKey(row) +
          ':' + (row.photo === undefined ? '' : row.photo) +
          ':' + (row.photoSelected === true ? '1' : '0') +
          ':' + (row.active ? '1' : '0'))
      }
      .width(this.textW())
      .alignItems(HorizontalAlign.Start)
      .position({
        x: this.marginLVp,
        y: this.marginTVp,   // 批 47：纸上无标题，正文从内边距处开始
      })
      .translate({ y: -this.scrollYVp })
      .hitTestBehavior(HitTestMode.None)

      // 落字点（细竖标）
      if (this.cursorYVp >= 0 && this.cursorYVp < this.heightVp) {
        Column().width(1.6).height(this.fontSizeVp + 2)
          .backgroundColor('#3a342c')
          .opacity(this.contentOpacity)
          // 批 48：光标垂直居中到字上（行高 31.5、光标 13.9 → 下移 ≈8.8vp）
          .position({ x: this.marginLVp + this.cursorXVp,
            y: this.cursorYVp + (this.lineHeightVp - (this.fontSizeVp + 2)) / 2 })
          .hitTestBehavior(HitTestMode.None)
      }
    }
    .width(this.widthVp).height(this.heightVp)
    .clip(true)
    .hitTestBehavior(HitTestMode.None)
  }
}