/**
 * 顶盖 TopCover26（2026-11-30 顶盖重构 阶段 1 建立；顶盖优化批接线拨片/计数器/滚花轮）
 *
 * 字篮井槽位（Stage26.basketZone）的整块替换：与机身同色的圆角微弧金属顶盖 + 5 个子模块。
 * 静态视觉层全部是 Kit 生成的 PNG（`entry/src/main/resources/rawfile/ui-parts/topcover-*.png`，
 * 见 docs/evidence/audit/topcover-assets-REPORT.md），动态层（计数器滚动、拨片滑动、滚花轮滚动）
 * 由代码驱动。
 *
 * 优化批（凹槽 55%）：
 *  - 凹槽中心 50%W、半宽 27.5%W（x 22.5%–77.5%），面板资产 render_panel() 的 grx 同源；
 *  - 色带按放大后的拱形裁剪；V 叉 x 由 Index 按新钳制区间传入；
 *  - 拨片点按循环 / 拖拽吸附、计数器点按切模式 + 80ms 滚动、滚花轮拖动跟滚 + 每格 ±5 音量。
 *
 * 资产 → vp 映射（与 tools/make-topcover-assets.py 同源）：
 *  - 除滚花轮外，全部资产是**整槽画布**（手机 2448×813、平板 3200×692），
 *    运行时一律挂在 (0,0)、width=槽宽、height=槽高、ImageFit.Fill，资产分数 = 槽位分数。
 *  - 滚花轮是**整功能行画布**（手机 2448×452、平板 3200×318），轮在画布左端 0.75%W、
 *    宽 4.5%W；挂在功能行槽位左侧 6%W 轮位。
 *
 * 坐标系：全部用槽位局部 vp（左上为原点），由 Index 传 machineW × basketH。
 */
import { EllipseShape } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { MachineKind } from '../../model/DocModel';

const DOMAIN: number = 0x0100;
const TAG: string = 'TopCover26';

/** 铭牌文字（可配置常量；Q2 默认 REGEN / 1980 /）。 */
const TOP_COVER_NAMEPLATE: string = 'REGEN';
const TOP_COVER_NAMEPLATE_YEAR: string = '/ 1980 /';

/** 槽位画布宽高比（与生成脚本 FORMATS 同源：2448×813 / 3200×692）。 */
const CANVAS_ASPECT_PHONE: number = 2448 / 813;
const CANVAS_ASPECT_WIDE: number = 3200 / 692;

/** 面板/凹槽分数（render_panel 同源；D10：中心 50%、rx 27.5% ⇒ x 22.5%–77.5%）。 */
const GROOVE_CX_FRAC: number = 0.50;
const GROOVE_RX_FRAC: number = 0.275;
const GROOVE_TOP_FRAC: number = 0.05;
const GROOVE_RY_FRAC: number = 0.42;

/** 色带段（§3.1a）：宽 346.7·sx、上黑 4 + 下红 4；顶＝盖板顶沿 + 2vp。 */
const RIBBON_W_BASE: number = 346.7;
const RIBBON_HALF_H: number = 4;
const RIBBON_TOP_OFF: number = 2;

/** V 叉（render_fork 同源）：半角 25°、臂半宽 0.75%W、枢轴毂高 0.336H。 */
const FORK_RISE_FRAC: number = 0.80 * 0.42;
const FORK_ARM_HALF_FRAC: number = 0.0075;
/** 叉描边余量（0.2%W，钳制时留的安全边）。 */
const FORK_OUTLINE_FRAC: number = 0.002;

/**
 * V 叉挑起的记录值（vp）——本批只记录，不接动画。
 * 后续叉联动批：translateY = −strikePhase × lift，红档 lift 加 0.5vp（§3.1 / Q5）。
 */
export const TOPCOVER_LIFT_BASE_VP: number = 3.5;
export const TOPCOVER_LIFT_RED_BONUS_VP: number = 0.5;

/** 拨片档位：0=BLACK / 1=BLUE / 2=RED（自上而下，与 RIBBONS 同序）。 */
export const RIBBON_STOPS: number = 3;

/** 红档挑起更高（+0.5vp）；索引 2 = RED。 */
export function forkLiftVpForRibbon(index: number): number {
  return index === 2 ? TOPCOVER_LIFT_BASE_VP + TOPCOVER_LIFT_RED_BONUS_VP : TOPCOVER_LIFT_BASE_VP;
}

/** 拨片滑槽（§3.1a）：x8% y15% w5% h35%。 */
const DIAL_X_FRAC: number = 0.08;
const DIAL_Y_FRAC: number = 0.15;
const DIAL_W_FRAC: number = 0.05;
const DIAL_H_FRAC: number = 0.35;

/** 计数器（§3.1a）：x76% y13% w17% h27%；黑窗内缩与 render_odometer 同源。 */
const ODO_X_FRAC: number = 0.76;
const ODO_Y_FRAC: number = 0.13;
const ODO_W_FRAC: number = 0.17;
const ODO_H_FRAC: number = 0.27;
const ODO_INSET_X_FRAC: number = 0.075;
const ODO_INSET_Y_FRAC: number = 0.14;
/** 每位 0–9–0 共 11 格（第 11 格是 9→0 的回绕落点）。 */
const ODO_ROLL_CELLS: number[] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
/** 四位数字槽索引。 */
const ODO_DIGIT_SLOTS: number[] = [0, 1, 2, 3];
const ODO_ROLL_MS: number = 80;
const ODO_RESET_MS: number = 85;

/** 铭牌（§3.1a）：x36% y48% w28% h37%。 */
const PLATE_X_FRAC: number = 0.36;
const PLATE_Y_FRAC: number = 0.48;
const PLATE_W_FRAC: number = 0.28;
const PLATE_H_FRAC: number = 0.37;

/** 功能行高（vp，与 FunctionCaps26/Stage26 同源）。 */
const FUNC_ROW_H: number = 67;
/** 行内轮位槽宽（6%W；滚花轮 4.5%W + 轮键间隙 1.5%W）。 */
const WHEEL_SLOT_FRAC: number = 0.06;
/** 滚花轮肋纹画布高（px@2x；与 WHEEL_CANVAS 同源）。 */
const WHEEL_CANVAS_H_PHONE: number = 452;
const WHEEL_CANVAS_H_WIDE: number = 318;
/** 滚花轮画布内轮体上下各留 4px（render_wheel: y=4, h=H-8）。 */
const WHEEL_BODY_PAD_PX: number = 4;
const WHEEL_SNAP_MS: number = 120;

/** 三档色带颜色（RIBBONS 同源：黑 / 蓝 / 红）。 */
const RIBBON_COLORS: string[] = ['#1a1a1a', '#24407c', '#a33327'];

/** 槽位宽高比更接近平板宽版画布（4.6243）时用 -wide 资产。 */
function isWideSlot(w: number, h: number): boolean {
  const a: number = (w > 0 && h > 0) ? w / h : CANVAS_ASPECT_PHONE;
  return Math.abs(a - CANVAS_ASPECT_WIDE) < Math.abs(a - CANVAS_ASPECT_PHONE);
}

/** MachineKind → 资产 slug（'1920s-upright' → '1920s'，与 KeyGrid.slug() 同口径）。 */
function machineSlug(m: MachineKind): string {
  const k: string = m as string;
  const i: number = k.indexOf('-');
  return i > 0 ? k.substring(0, i) : k;
}

/**
 * 顶盖根组件：面板 PNG + 色带/V 叉 + 拨片 + 铭牌 + 计数器。
 * 根层 HitTestMode.Transparent：空白处不挡命中，拨片/计数器各自可点可拖。
 */
@Component
export struct TopCover26 {
  @Prop machine: MachineKind = MachineKind.UPRIGHT_1920S;
  /** 槽位宽＝machineW。 */
  @Prop widthVp: number = 362.7;
  /** 槽位高＝basketH（StageLayout 派生）。 */
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /**
   * Q9 分支 A：V 叉 x（槽位局部坐标，vp，已由 Index 钳制在凹槽内）。
   * ≤0 时回落槽位中心（正常路径不会出现）。
   */
  @Prop forkXVp: number = 0;
  /** 当前色带档位：0=BLACK / 1=BLUE / 2=RED。 */
  @Prop ribbonIndex: number = 0;
  /** 计数器显示值（Index 按当前模式算好的当前文档计数）。 */
  @Prop counterValue: number = 0;
  /** 拨片选中回调（Index 侧 applyRibbon）。 */
  onRibbonChange: (index: number) => void = (index: number): void => { };
  /** 计数器点按切模式回调（Index 侧 chars→words→lines 循环）。 */
  onCounterModeTap: () => void = (): void => { };

  aboutToAppear(): void {
    hilog.info(DOMAIN, TAG,
      'cover geom W=%{public}s H=%{public}s wide=%{public}d panel=%{public}s forkX=%{public}s ribbon=%{public}d count=%{public}d',
      this.widthVp.toFixed(1), this.heightVp.toFixed(1), this.wide() ? 1 : 0,
      this.panelRawfile(), this.forkXVp.toFixed(2), this.ribbonIndex, this.counterValue);
  }

  private wide(): boolean {
    return isWideSlot(this.widthVp, this.heightVp);
  }

  private panelRawfile(): string {
    const suffix: string = this.wide() ? '-wide' : '';
    return 'ui-parts/topcover-panel-' + machineSlug(this.machine) + '-v1' + suffix + '.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 1) 盖板：PNG 自带镀铬边、内阴影、凹槽内底、左右螺丝与外投影
      Image($rawfile(this.panelRawfile()))
        .width('100%').height('100%').objectFit(ImageFit.Fill)
        .hitTestBehavior(HitTestMode.None)
      // 2) 色带段 + V 叉（叉压在色带与盖面之上）
      RibbonVibrator26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
        forkXVp: this.forkXVp,
      })
      // 3) 色带拨片滑槽（PNG 底 + 代码滑块/三色指示点；点按循环、拖拽吸附）
      RibbonDial26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
        activeIndex: this.ribbonIndex,
        onSelect: (index: number): void => { this.onRibbonChange(index); },
      })
      // 4) 拉丝铭牌（PNG 底 + 代码刻字）
      Nameplate26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
      })
      // 5) 4 位滚轮计数器：最后挂 ⇒ 框体压在凹槽右缘之上（D10 交叠处置）
      Odometer26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
        value: this.counterValue,
        onModeTap: (): void => { this.onCounterModeTap(); },
      })
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/**
 * 中央半圆凹槽：代码色带段（按凹槽拱形裁剪）+ V 型色带叉。
 * 叉只做 translateX（Q9 分支 A）；挑起留给叉联动批（记录值见 forkLiftVpForRibbon）。
 */
@Component
export struct RibbonVibrator26 {
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  @Prop forkXVp: number = 0;

  private grooveLeft(): number {
    return (GROOVE_CX_FRAC - GROOVE_RX_FRAC) * this.widthVp;
  }

  private grooveW(): number {
    return GROOVE_RX_FRAC * 2 * this.widthVp;
  }

  private grooveTop(): number {
    return GROOVE_TOP_FRAC * this.heightVp;
  }

  private grooveRy(): number {
    return GROOVE_RY_FRAC * this.heightVp;
  }

  private bandW(): number {
    return RIBBON_W_BASE * this.sx;
  }

  /** 裁剪带高：色带顶偏移 2 + 色带 8 = 10vp。 */
  private clipH(): number {
    return RIBBON_TOP_OFF + RIBBON_HALF_H * 2;
  }

  private forkX(): number {
    return this.forkXVp > 0 ? this.forkXVp : this.widthVp * GROOVE_CX_FRAC;
  }

  private forkRawfile(): string {
    return isWideSlot(this.widthVp, this.heightVp)
      ? 'ui-parts/topcover-fork-v1-wide.png'
      : 'ui-parts/topcover-fork-v1.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 色带段：面板之上、凹槽拱形裁剪之内（上黑 4vp + 下红 4vp，中缝压暗）
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width(this.bandW()).height(RIBBON_HALF_H * 2)
          .linearGradient({
            direction: GradientDirection.Bottom,
            colors: [['#1f1f21', 0.0], ['#0d0d0f', 0.48], ['#8f1f1c', 0.52],
              ['#d23a33', 0.82], ['#a33327', 1.0]],
          })
          .position({
            x: (this.widthVp - this.bandW()) / 2 - this.grooveLeft(),
            y: RIBBON_TOP_OFF,
          })
          .hitTestBehavior(HitTestMode.None)
      }
      .width(this.grooveW()).height(this.clipH())
      .position({ x: this.grooveLeft(), y: this.grooveTop() })
      .clipShape(new EllipseShape({ width: this.grooveW(), height: this.grooveRy() * 2 })
        .position({ x: 0, y: -this.grooveRy() }))
      .hitTestBehavior(HitTestMode.None)

      // V 型叉：整槽画布（叉以 50%W 绘制），translateX 跟击打点（已钳制在凹槽内）
      Image($rawfile(this.forkRawfile()))
        .width(this.widthVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .translate({ x: this.forkX() - this.widthVp * GROOVE_CX_FRAC })
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.None)
  }
}

/**
 * 左侧色带颜色拨片：PNG 滑槽底 + 代码滑块 + 三色指示点。
 * 三档自上而下 BLACK / BLUE / RED；点按循环，上下拖拽松手吸附最近档，滑块 150ms EaseOut。
 */
@Component
export struct RibbonDial26 {
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 0=BLACK / 1=BLUE / 2=RED（已提交档位）。 */
  @Prop @Watch('onActiveIndexChanged') activeIndex: number = 0;
  onSelect: (index: number) => void = (index: number): void => { };

  /** 滑块显示位置（可为小数：拖拽时跟手；静止时等于档位）。 */
  @State visualIndex: number = 0;
  private dragging: boolean = false;
  private dragStartIndex: number = 0;

  aboutToAppear(): void {
    this.visualIndex = this.activeIndex;
  }

  onActiveIndexChanged(): void {
    if (this.dragging || this.visualIndex === this.activeIndex) {
      return;
    }
    this.animateToIndex(this.activeIndex);
  }

  private animateToIndex(index: number): void {
    this.getUIContext().animateTo({ duration: 150, curve: Curve.EaseOut }, (): void => {
      this.visualIndex = index;
    });
  }

  private clampIndex(v: number): number {
    if (v < 0) { return 0; }
    if (v > RIBBON_STOPS - 1) { return RIBBON_STOPS - 1; }
    return v;
  }

  private slotX(): number { return DIAL_X_FRAC * this.widthVp; }
  private slotY(): number { return DIAL_Y_FRAC * this.heightVp; }
  private slotW(): number { return DIAL_W_FRAC * this.widthVp; }
  private slotH(): number { return DIAL_H_FRAC * this.heightVp; }
  private sliderW(): number { return this.slotW() * 0.55; }
  private sliderH(): number { return this.slotH() * 0.13; }
  private dotD(): number { return 0.009 * this.widthVp; }
  /** 档距 = 滑槽高 / 2（三档两段）。 */
  private detentGap(): number { return this.slotH() / (RIBBON_STOPS - 1); }

  /** 第 i 档的槽内中心 y：三档在滑槽 1/6、3/6、5/6 处（与 PNG 卡口同源）。 */
  private detentY(i: number): number {
    return this.slotY() + this.slotH() * (i * 2 + 1) / (RIBBON_STOPS * 2);
  }

  private dots(): number[] {
    return [0, 1, 2];
  }

  private dialRawfile(): string {
    return isWideSlot(this.widthVp, this.heightVp)
      ? 'ui-parts/topcover-dial-v1-wide.png'
      : 'ui-parts/topcover-dial-v1.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($rawfile(this.dialRawfile()))
        .width(this.widthVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .hitTestBehavior(HitTestMode.None)
      // 拨片滑块（代码画：立体高光金属块；位置跟 visualIndex，150ms EaseOut）
      Column()
        .width(this.sliderW()).height(this.sliderH())
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [['#f2f4f6', 0.0], ['#c9ccd2', 0.45], ['#8f949b', 1.0]],
        })
        .borderRadius(this.sliderH() * 0.35)
        .border({ width: 0.8, color: '#3a3d42' })
        .shadow({ radius: 2, color: '#00000070', offsetX: 0, offsetY: 1 })
        .position({
          x: this.slotX() + (this.slotW() - this.sliderW()) / 2,
          y: this.detentY(this.visualIndex) - this.sliderH() / 2,
        })
        .hitTestBehavior(HitTestMode.None)
      // 三色指示点（滑槽右侧；当前档加亮环）
      ForEach(this.dots(), (i: number) => {
        Circle()
          .width(this.dotD()).height(this.dotD())
          .fill(RIBBON_COLORS[i])
          .stroke(i === this.activeIndex ? '#f2f4f6' : '#8a8f96')
          .strokeWidth(i === this.activeIndex ? 1.2 : 0.7)
          .position({
            x: this.slotX() + this.slotW() + this.dotD() * 0.9,
            y: this.detentY(i) - this.dotD() / 2,
          })
          .hitTestBehavior(HitTestMode.None)
      }, (i: number) => 'dialdot' + i.toString())
      // 命中层：覆盖滑槽 + 指示点；点按循环、拖拽吸附
      Column()
        .width(this.slotW() + this.dotD() * 3.2)
        .height(this.slotH() + 8)
        .position({ x: this.slotX() - 2, y: this.slotY() - 4 })
        .backgroundColor('#00000000')
        .onClick((): void => {
          const next: number = (this.activeIndex + 1) % RIBBON_STOPS;
          hilog.info(DOMAIN, TAG, 'dial tap %{public}d -> %{public}d', this.activeIndex, next);
          this.onSelect(next);
        })
        .gesture(
          PanGesture({ direction: PanDirection.Vertical, distance: 4 })
            .onActionStart((): void => {
              this.dragging = true;
              this.dragStartIndex = this.activeIndex;
            })
            .onActionUpdate((event: GestureEvent): void => {
              const next: number = this.clampIndex(
                this.dragStartIndex + event.offsetY / this.detentGap());
              this.visualIndex = next;
            })
            .onActionEnd((): void => {
              this.dragging = false;
              const snapped: number = this.clampIndex(Math.round(this.visualIndex));
              this.animateToIndex(snapped);
              if (snapped !== this.activeIndex) {
                hilog.info(DOMAIN, TAG, 'dial drag snap -> %{public}d', snapped);
                this.onSelect(snapped);
              }
            })
            .onActionCancel((): void => {
              this.dragging = false;
              this.animateToIndex(this.activeIndex);
            })
        )
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/**
 * 右侧 4 位机械滚轮计数器：PNG 金属框 + 代码滚动数字。
 * 每位 11 格（0–9 + 重复 0）；进位 80ms EaseOut 可打断；9→0 滚到第 11 格再无动画复位；
 * 9999→0000 取模翻卷；点按循环 字符→词→行（模式状态在 Index）。
 */
@Component
export struct Odometer26 {
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 显示值（0–9999 取模；超出按机械翻卷）。 */
  @Prop @Watch('onValueChanged') value: number = 0;
  onModeTap: () => void = (): void => { };

  /** 每位当前滚轮格位 0–10。 */
  @State digitPos: number[] = [0, 0, 0, 0];
  private prevRaw: number = 0;
  private rollTimer: number = -1;

  aboutToAppear(): void {
    const v: number = this.normValue(this.value);
    this.prevRaw = this.value;
    this.digitPos = this.digitsOf(v);
  }

  private normValue(v: number): number {
    let n: number = Math.floor(v) % 10000;
    if (n < 0) { n += 10000; }
    return n;
  }

  private digitsOf(v: number): number[] {
    let s: string = v.toString();
    while (s.length < 4) {
      s = '0' + s;
    }
    const out: number[] = [];
    for (let i = 0; i < 4; i++) {
      out.push(Number.parseInt(s.charAt(i), 10));
    }
    return out;
  }

  /** 把停在回绕格（10）的位复位到 0（下一次更新前先归位，避免反向滚）。 */
  private snapWrapped(): void {
    let changed: boolean = false;
    const next: number[] = this.digitPos.slice();
    for (let i = 0; i < next.length; i++) {
      if (next[i] >= 10) {
        next[i] = next[i] - 10;
        changed = true;
      }
    }
    if (changed) {
      this.digitPos = next;
    }
  }

  onValueChanged(): void {
    const rawDelta: number = this.value - this.prevRaw;
    const nv: number = this.normValue(this.value);
    const ov: number = this.normValue(this.prevRaw);
    const newD: number[] = this.digitsOf(nv);
    const oldD: number[] = this.digitsOf(ov);
    this.prevRaw = this.value;
    this.snapWrapped();
    if (this.rollTimer >= 0) {
      clearTimeout(this.rollTimer);
      this.rollTimer = -1;
    }

    // 只有 ±1 的连续变化做机械滚动；跳变（加载文档 / 切模式 / 一次删多字）直接落位。
    if (rawDelta !== 1) {
      this.digitPos = newD;
      return;
    }

    const next: number[] = [0, 0, 0, 0];
    const wrapped: number[] = [];
    for (let i = 0; i < 4; i++) {
      if (newD[i] === oldD[i]) {
        next[i] = oldD[i];
      } else if (newD[i] > oldD[i]) {
        next[i] = newD[i];
      } else {
        // 9→0（含 9999→0000 的每一位）：先滚到第 11 格，再无动画复位到 0
        next[i] = 10;
        wrapped.push(i);
      }
    }
    this.getUIContext().animateTo({ duration: ODO_ROLL_MS, curve: Curve.EaseOut }, (): void => {
      this.digitPos = next;
    });
    if (wrapped.length > 0) {
      this.rollTimer = setTimeout((): void => {
        const snap: number[] = this.digitPos.slice();
        for (let k = 0; k < wrapped.length; k++) {
          snap[wrapped[k]] = newD[wrapped[k]];
        }
        this.digitPos = snap;
        this.rollTimer = -1;
      }, ODO_RESET_MS);
    }
  }

  private winX(): number {
    return (ODO_X_FRAC + ODO_W_FRAC * ODO_INSET_X_FRAC) * this.widthVp;
  }

  private winY(): number {
    return (ODO_Y_FRAC + ODO_H_FRAC * ODO_INSET_Y_FRAC) * this.heightVp;
  }

  private winW(): number {
    return ODO_W_FRAC * (1 - 2 * ODO_INSET_X_FRAC) * this.widthVp;
  }

  private winH(): number {
    return ODO_H_FRAC * (1 - 2 * ODO_INSET_Y_FRAC) * this.heightVp;
  }

  private digitW(): number {
    return this.winW() / 4;
  }

  private cellHold(d: number): string {
    return (d % 10).toString();
  }

  private odoRawfile(): string {
    return isWideSlot(this.widthVp, this.heightVp)
      ? 'ui-parts/topcover-odometer-v1-wide.png'
      : 'ui-parts/topcover-odometer-v1.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($rawfile(this.odoRawfile()))
        .width(this.widthVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .hitTestBehavior(HitTestMode.None)
      // 数字：一位一格，11 格纵向排布，translateY = -位值 × 窗高
      Row() {
        ForEach(ODO_DIGIT_SLOTS, (i: number) => {
          Stack() {
            Column() {
              ForEach(ODO_ROLL_CELLS, (d: number) => {
                Text(this.cellHold(d))
                  .width(this.digitW()).height(this.winH())
                  .fontSize(this.winH() * 0.75)
                  .fontColor('#e9e6dc')
                  .fontFamily('CourierPrime')
                  .textAlign(TextAlign.Center)
                  .align(Alignment.Center)
                  .maxLines(1)
                  .hitTestBehavior(HitTestMode.None)
              }, (d: number) => 'odocell' + i.toString() + '_' + d.toString())
            }
            .translate({ y: -this.digitPos[i] * this.winH() })
          }
          .width(this.digitW()).height(this.winH())
          .clip(true)
          .hitTestBehavior(HitTestMode.None)
        }, (i: number) => 'ododigit' + i.toString())
      }
      .width(this.winW()).height(this.winH())
      .position({ x: this.winX(), y: this.winY() })
      .hitTestBehavior(HitTestMode.None)
      // 命中层：整个计数器框；点按循环 字符→词→行
      Column()
        .width(ODO_W_FRAC * this.widthVp)
        .height(ODO_H_FRAC * this.heightVp)
        .position({ x: ODO_X_FRAC * this.widthVp, y: ODO_Y_FRAC * this.heightVp })
        .backgroundColor('#00000000')
        .onClick((): void => {
          this.onModeTap();
        })
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/** 下方居中拉丝铭牌（静态）：PNG 底 + 代码刻字（两行，常量可配置）。 */
@Component
export struct Nameplate26 {
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;

  private plateX(): number { return PLATE_X_FRAC * this.widthVp; }
  private plateY(): number { return PLATE_Y_FRAC * this.heightVp; }
  private plateW(): number { return PLATE_W_FRAC * this.widthVp; }
  private plateH(): number { return PLATE_H_FRAC * this.heightVp; }

  private plateRawfile(): string {
    return isWideSlot(this.widthVp, this.heightVp)
      ? 'ui-parts/topcover-nameplate-v1-wide.png'
      : 'ui-parts/topcover-nameplate-v1.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($rawfile(this.plateRawfile()))
        .width(this.widthVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .hitTestBehavior(HitTestMode.None)
      Column() {
        Text(TOP_COVER_NAMEPLATE)
          .fontSize(this.heightVp * 0.13)
          .fontWeight(FontWeight.Bold)
          .fontStyle(FontStyle.Italic)
          .fontColor('#2a1f10')
          .fontFamily('CourierPrime')
          .maxLines(1)
        Text(TOP_COVER_NAMEPLATE_YEAR)
          .fontSize(this.heightVp * 0.085)
          .fontColor('#2a1f10')
          .fontFamily('CourierPrime')
          .maxLines(1)
      }
      .width(this.plateW()).height(this.plateH())
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .position({ x: this.plateX(), y: this.plateY() })
      .hitTestBehavior(HitTestMode.None)
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.None)
  }
}

/**
 * 左下滚花调节轮（§3.4 A）：功能行左侧预留轮位（6%W）。
 * PNG 是整功能行画布（machineW × 67vp @2x），轮在画布左端 0.75%W、宽 4.5%W；
 * 上下拖动：肋纹按周期取模跟滚（两份堆叠无缝平铺），每跨一肋回调 ±1 格音量，
 * 松手 120ms EaseOut 吸附最近纹位。
 */
@Component
export struct KnurlWheel26 {
  /** 整行画布宽（＝machineW，保证轮宽 4.5%W 与资产 1:1）。 */
  @Prop canvasWVp: number = 362.7;
  /** 行内轮位槽宽（6%W）。 */
  @Prop slotWVp: number = 0.06 * 362.7;
  @Prop heightVp: number = FUNC_ROW_H;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 平板宽版画布（3200×318）；手机原版（2448×452）。 */
  @Prop wide: boolean = false;
  /** 每跨一肋回调：+1=上拨（音量 +5）/ -1=下拨（音量 −5）。 */
  onStep: (delta: number) => void = (delta: number): void => { };

  /** 显示用位移（0..period，取模）。 */
  @State shift: number = 0;
  /** 手势起点处的累计位移（offsetY 是相对手势起点的总位移）。 */
  private dragStartOffset: number = 0;
  private wheelOffset: number = 0;
  private lastNotch: number = 0;

  /** 肋纹周期（vp）：画布内轮体高 h=H−8，k=round(h/8)，period_px=h/k，再按 heightVp/H 换算。 */
  private ribPeriod(): number {
    const H: number = this.wide ? WHEEL_CANVAS_H_WIDE : WHEEL_CANVAS_H_PHONE;
    const h: number = H - 2 * WHEEL_BODY_PAD_PX;
    const k: number = Math.max(6, Math.round(h / 8.0));
    return (h / k) * (this.heightVp / H);
  }

  private mod(v: number, m: number): number {
    let r: number = v % m;
    if (r < 0) { r += m; }
    return r;
  }

  private wheelRawfile(): string {
    return this.wide ? 'ui-parts/topcover-wheel-v1-wide.png' : 'ui-parts/topcover-wheel-v1.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 两份同辐画布上下堆叠，按 period 取模位移 ⇒ 窗口内始终被填满
      Image($rawfile(this.wheelRawfile()))
        .width(this.canvasWVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .position({ x: 0, y: -this.shift })
        .hitTestBehavior(HitTestMode.None)
      Image($rawfile(this.wheelRawfile()))
        .width(this.canvasWVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .position({ x: 0, y: this.heightVp - this.shift })
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.slotWVp).height(this.heightVp)
    .clip(true)
    .gesture(
      PanGesture({ direction: PanDirection.Vertical, distance: 1 })
        .onActionStart((): void => {
          this.dragStartOffset = this.wheelOffset;
          this.lastNotch = Math.floor(this.wheelOffset / this.ribPeriod());
        })
        .onActionUpdate((event: GestureEvent): void => {
          const period: number = this.ribPeriod();
          this.wheelOffset = this.dragStartOffset + event.offsetY;
          this.shift = this.mod(this.wheelOffset, period);
          const notch: number = Math.floor(this.wheelOffset / period);
          if (notch !== this.lastNotch) {
            // 上拨（offset 减小）音量 +5
            const steps: number = this.lastNotch - notch;
            let s: number = 0;
            while (s < Math.abs(steps)) {
              this.onStep(steps > 0 ? 1 : -1);
              s++;
            }
            this.lastNotch = notch;
          }
        })
        .onActionEnd((): void => {
          const period: number = this.ribPeriod();
          this.wheelOffset = Math.round(this.wheelOffset / period) * period;
          this.lastNotch = Math.round(this.wheelOffset / period);
          this.getUIContext().animateTo({ duration: WHEEL_SNAP_MS, curve: Curve.EaseOut }, (): void => {
            this.shift = 0;
          });
        })
        .onActionCancel((): void => {
          const period: number = this.ribPeriod();
          this.wheelOffset = Math.round(this.wheelOffset / period) * period;
          this.lastNotch = Math.round(this.wheelOffset / period);
          this.getUIContext().animateTo({ duration: WHEEL_SNAP_MS, curve: Curve.EaseOut }, (): void => {
            this.shift = 0;
          });
        })
    )
  }
}
