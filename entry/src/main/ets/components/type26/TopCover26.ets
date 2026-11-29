/**
 * 顶盖 TopCover26（2026-11-30 顶盖重构 阶段 1）
 *
 * 字篮井槽位（Stage26.basketZone）的整块替换：与机身同色的圆角微弧金属顶盖 + 5 个静态子模块。
 * 静态视觉层全部是 Kit 生成的 PNG（`entry/src/main/resources/rawfile/ui-parts/topcover-*.png`，
 * 见 docs/evidence/audit/topcover-assets-REPORT.md），动态层（V 叉挑起、计数器滚动、拨片滑动）
 * 由代码驱动；本阶段只做静态壳，无动画、无手势、无命中。
 *
 * 资产 → vp 映射（与 tools/make-topcover-assets.py 同源，阶段 0 锁定）：
 *  - 除滚花轮外，全部资产是**整槽画布**（手机 2448×813、平板 3200×692，透明区全 0），
 *    子件按槽位分数绘制；运行时一律挂在 (0,0)、width=槽宽、height=槽高、ImageFit.Fill，
 *    资产分数 = 槽位分数严格成立（两类设备槽位比与画布比在 3 位小数内一致，实际 1:1）。
 *  - 滚花轮是**整功能行画布**（手机 2448×452、平板 3200×318），轮在画布左端 0.75%W、
 *    宽 4.5%W；挂载在功能行槽位（Index.stageFuncRow，§3.4 A），容器宽 6%W、clip 到槽位。
 *
 * 层叠约定（资产 REPORT §5）：
 *  - 面板 PNG 自带凹槽内底；代码色带（上黑 4vp + 下红 4vp）画在面板之上，
 *    按凹槽椭圆下半拱裁剪（EllipseShape 中心在盖板顶沿，rx=21.5%W、ry=42%H；真弧不是矩形）；
 *  - V 叉 PNG 在色带之上（本组件最后挂 RibbonVibrator26，叉压在色带与盖面之上）；
 *  - 拨片滑块、计数器数字、铭牌文字全部代码绘制，PNG 里只有空槽/黑窗/空铭牌底。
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

/** 面板/凹槽分数（render_panel 同源；凹槽实际是中心 50%、rx 21.5%，见进度文件 1.2）。 */
const GROOVE_CX_FRAC: number = 0.50;
const GROOVE_RX_FRAC: number = 0.215;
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

/** 拨片滑槽（§3.1a）：x8% y15% w5% h35%；三档 1/6、3/6、5/6。 */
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

/** 铭牌（§3.1a）：x36% y48% w28% h37%。 */
const PLATE_X_FRAC: number = 0.36;
const PLATE_Y_FRAC: number = 0.48;
const PLATE_W_FRAC: number = 0.28;
const PLATE_H_FRAC: number = 0.37;

/** 功能行高（vp，与 FunctionCaps26/Stage26 同源）。 */
const FUNC_ROW_H: number = 67;
/** 行内轮位槽宽（6%W；滚花轮 4.5%W + 轮键间隙 1.5%W）。 */
const WHEEL_SLOT_FRAC: number = 0.06;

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
 * 顶盖根组件：面板 PNG + 4 个静态子模块 + 色带/V 叉层。
 * 阶段 1 无交互：整层 HitTestMode.None，不挡下层任何事件。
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

  aboutToAppear(): void {
    hilog.info(DOMAIN, TAG,
      'cover geom W=%{public}s H=%{public}s wide=%{public}d panel=%{public}s forkX=%{public}s',
      this.widthVp.toFixed(1), this.heightVp.toFixed(1), this.wide() ? 1 : 0,
      this.panelRawfile(), this.forkXVp.toFixed(2));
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
      // 1) 盖板：PNG 自带镀铬边、内阴影、凹槽内底、左右螺丝与外投影（D5：Lid26 的 y=390 两颗已跳过）
      Image($rawfile(this.panelRawfile()))
        .width('100%').height('100%').objectFit(ImageFit.Fill)
        .hitTestBehavior(HitTestMode.None)
      // 2) 色带拨片滑槽（PNG 底 + 代码滑块/三色指示点）
      RibbonDial26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
        activeIndex: 0,
      })
      // 3) 4 位滚轮计数器（PNG 框 + 代码数字；阶段 1 静态 0000）
      Odometer26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
        value: 0,
      })
      // 4) 拉丝铭牌（PNG 底 + 代码刻字）
      Nameplate26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
      })
      // 5) 色带段 + V 叉：最后挂 ⇒ 叉压在色带与盖面之上（层叠约定）
      RibbonVibrator26({
        widthVp: this.widthVp, heightVp: this.heightVp, sx: this.sx, sy: this.sy,
        forkXVp: this.forkXVp,
      })
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.None)
  }
}

/**
 * 中央半圆凹槽：代码色带段（按凹槽拱形裁剪）+ V 型色带叉。
 * 阶段 1 静态：叉只做 translateX（Q9 分支 A 占位），无 translateY 挑起、无残影。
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

  /**
   * 裁剪带高：色带顶偏移 2 + 色带 8 = 10vp（只覆盖色带所在的一段拱）。
   */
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
 * 左侧色带颜色拨片（静态）：PNG 滑槽底 + 代码滑块 + 三色指示点。
 * 三档自上而下 BLACK / BLUE / RED（与 RIBBONS 同序）；阶段 1 停在 BLACK（activeIndex=0）。
 */
@Component
export struct RibbonDial26 {
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 0=BLACK / 1=BLUE / 2=RED。 */
  @Prop activeIndex: number = 0;

  private slotX(): number { return DIAL_X_FRAC * this.widthVp; }
  private slotY(): number { return DIAL_Y_FRAC * this.heightVp; }
  private slotW(): number { return DIAL_W_FRAC * this.widthVp; }
  private slotH(): number { return DIAL_H_FRAC * this.heightVp; }
  private sliderW(): number { return this.slotW() * 0.55; }
  private sliderH(): number { return this.slotH() * 0.13; }
  private dotD(): number { return 0.009 * this.widthVp; }

  /** 第 i 档的槽内中心 y：三档在滑槽 1/6、3/6、5/6 处（与 PNG 卡口同源）。 */
  private detentY(i: number): number {
    return this.slotY() + this.slotH() * (i * 2 + 1) / 6;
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
      // 拨片滑块（代码画：立体高光金属块）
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
          y: this.detentY(this.activeIndex) - this.sliderH() / 2,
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
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.None)
  }
}

/**
 * 右侧 4 位机械滚轮计数器（静态）：PNG 金属框 + 代码数字。
 * 阶段 1 固定 0000（无滚动）；阶段 3 接当前文档字符数。
 */
@Component
export struct Odometer26 {
  @Prop widthVp: number = 362.7;
  @Prop heightVp: number = 120.5;
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 4 位数值（0–9999）。 */
  @Prop value: number = 0;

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

  private digitStr(): string {
    let v: number = Math.floor(this.value);
    if (v < 0) { v = 0; }
    if (v > 9999) { v = 9999; }
    let s: string = v.toString();
    while (s.length < 4) {
      s = '0' + s;
    }
    return s;
  }

  private cells(): number[] {
    return [0, 1, 2, 3];
  }

  private digitAt(i: number): string {
    return this.digitStr().charAt(i);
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
      // 数字：一位一格；字号 = 0.75 × 窗高（§3.1a）
      Row() {
        ForEach(this.cells(), (i: number) => {
          Text(this.digitAt(i))
            .width(this.winW() / 4).height(this.winH())
            .fontSize(this.winH() * 0.75)
            .fontColor('#e9e6dc')
            .fontFamily('CourierPrime')
            .textAlign(TextAlign.Center)
            .align(Alignment.Center)
            .maxLines(1)
        }, (i: number) => 'ododigit' + i.toString())
      }
      .width(this.winW()).height(this.winH())
      .position({ x: this.winX(), y: this.winY() })
      .hitTestBehavior(HitTestMode.None)
    }
    .width(this.widthVp).height(this.heightVp)
    .hitTestBehavior(HitTestMode.None)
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
 * 左下滚花调节轮（静态，§3.4 A）：功能行左侧预留轮位（6%W）。
 * PNG 是整功能行画布（machineW × 67vp @2x），轮在画布左端 0.75%W、宽 4.5%W；
 * 容器裁到 6%W 槽位 ⇒ 轮恰好落在槽内（左右各 0.75%W 余量），与首键 6%W 起排对齐。
 * 阶段 1 无手势；滚动位移/惯性留给后续阶段。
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

  private wheelRawfile(): string {
    return this.wide ? 'ui-parts/topcover-wheel-v1-wide.png' : 'ui-parts/topcover-wheel-v1.png';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($rawfile(this.wheelRawfile()))
        .width(this.canvasWVp).height(this.heightVp).objectFit(ImageFit.Fill)
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.slotWVp).height(this.heightVp)
    .clip(true)
    .hitTestBehavior(HitTestMode.None)
  }
}
