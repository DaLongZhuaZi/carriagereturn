/**
 * 批 64（阶段 1 / T3）· 纸区内容容器 Carriage26（flex 化后）
 *
 * 口径（设计稿 §3.3＋§3.4）：
 *  - 本组件是 **纸区（paperZone）** 的内容，不再自带绝对坐标：
 *    纸底由 `justifyContent(FlexAlign.End)` 贴住纸区底部，纸高＝内容高（story：Index 的 paperGrowVp
 *    就是「可见纸高」，31＋lh×行数＋6，封顶 306×Pw/220），纸向上生长。
 *  - 纸宽＝机器宽×0.606（`paperWVp`，Index 传 paperPanelWidthVp() 同源），水平居中于纸区。
 *  - 纸区底部 18vp 是「横尺 12 ＋ 间隙 2 ＋ 色带位 4」，纵向 flex 子项排布，不再钉 y=356/370；
 *    纸最大高＋18 ＝ 纸区高，所以纸到顶时纸顶正好落在纸区顶。
 *    （2026-11-30 顶盖重构 D6：静态红条已删，4vp 色带位保留为机身面，纸区几何不变。）
 *  - 字车组（纸／压纸杆／指针／横尺）整体 `translate({x: offsetXVp})` 一次位移；
 *    色带已移入顶盖（TopCover26），纸区底部不再有随/不随字车的色带件。
 *  - 横尺 700·sx 的绘制保留，但外层 `width('100%')`＋`clip(true)` 裁到机器宽（N2：右缘不再越界）。
 */
import { MachineKind } from '../../model/DocModel';
import { PaperRow } from '../../ui/PaperSheet';
import { PaperPanel26, TriMark26 } from './Parts26';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0xA00100;
const TAG: string = 'Carriage26';

/** 字车中心（V=0，vp）＝旧横尺对位口径。 */
const CX0: number = 266;
/** 纸区底部固定件（vp，手机／平板一致）。 */
const RULER_H: number = 12;
const RIB_GAP: number = 2;
const RIBBON_H: number = 4;
/** 纸区底部三段合计（设计稿 §3.2：纸最大高＋18 ＝ 纸区高）。 */
const BOTTOM_FURNITURE: number = RULER_H + RIB_GAP + RIBBON_H;   // 18

@Component
export struct Carriage26 {
  @Prop machine: MachineKind = MachineKind.UPRIGHT_1920S;
  /** 纸区宽（＝机器宽）。 */
  @Prop machineWVp: number = 475.3;
  /** 纸区高（StageLayout.paperH）。 */
  @Prop zoneHVp: number = 418.6;
  /**
   * 批 70（任务 1）：顶栏高（StageLayout.topBarH）。纸视口据此**向上长到屏顶**——
   * 视口高＝paperAreaH()＋topBarHVp、并上移 topBarHVp，使裁切上界从纸区顶（56vp）挪到屏顶（0vp）。
   * 不写死 56，由 Index 传 stageLayout26().topBarH。
   */
  @Prop topBarHVp: number = 56;
  /** 纸宽（＝机器宽×0.606）。 */
  @Prop paperWVp: number = 288.1;
  /** 可见纸高（内容高／装纸生长量，0＝还没出纸）。 */
  @Prop paperHVp: number = 306.4;
  /**
   * 2026-12-03 导出槽重做（E1）：导出飞行期间隐去真纸——
   * 飞行副本从纸的原位起飞，看起来是同一张纸离机，而不是纸上又叠一张。
   */
  @Prop paperHidden: boolean = false;
  @Prop @Watch('onGeomChange') sx: number = 1;
  @Prop @Watch('onGeomChange') sy: number = 1;
  /** 字车行程 V（vp，0 → −65）。 */
  @Prop offsetXVp: number = 0;

  // ---- 活纸 ----
  /** 逐行数据（文本 + 该行落字时的色带）：纸面墨色按行取 findRibbon。 */
  @Prop rows: PaperRow[] = [];
  @Prop fontSizeVp: number = 11.9;
  @Prop lineHeightVp: number = 21;
  @Prop marginLVp: number = 25;
  @Prop marginRVp: number = 30;
  @Prop marginTVp: number = 12;
  @Prop fontFamily: string = 'CourierPrime';
  @Prop cursorXVp: number = 0;
  @Prop cursorYVp: number = 12;
  @Prop scrollYVp: number = 0;
  @Prop textureRawfile: string = 'paper-letter.png';
  @Prop customPaperColor: string = '';
  @Prop customTextureRawfile: string = '';
  @Prop ruledOn: boolean = false;
  @Prop docTitle: string = '';
  @Prop contentOpacity: number = 1;
  @Prop pageNo: string = '';
  /**
   * 2026-11-29 光池合一：纸面光场（机器坐标，由 Index 传入）。
   * 机身侧光图在 Lid26；这里把「画布尺寸的纸面光图」换算到纸局部坐标交给 PaperPanel26，
   * 两者同一光场（同锚点、同色温／衰减，纸面光斑放宽）。
   */
  @Prop lampOn: boolean = true;
  @Prop lampCenterXVp: number = 0;
  @Prop lampCenterYVp: number = 0;
  /** 画布尺寸（＝Lid26 的 widthVp/heightVp），纸面光图按它 1:1 屏幕对齐。 */
  @Prop lampImageWVp: number = 0;
  @Prop lampImageHVp: number = 0;
  /**
   * 批 68（任务 2）：用户拖动纸的位移（vp）。0＝落字位；＞0＝纸被向下拉、露出上半截。
   * 上界由 Index 按「纸高 − 视口高」钳制（自适应，不写死）。
   */
  @Prop paperUserOffsetVp: number = 0;
  /** 批 68（任务 4）：换纸动画位移（vp）。负＝旧纸向上飞出；正＝新纸藏在视口下方。 */
  @Prop paperFlyVp: number = 0;
  /** 批 68（任务 2）：拖动回调——把手势位移交给 Index 钳制与存档。 */
  onPaperPanStart: () => void = (): void => {};
  onPaperPanUpdate: (dy: number) => void = (dy: number): void => {};

  /** 批 38（平板竖屏首验）：几何打点——用来对账「纸实际画在哪、多宽」。 */
  aboutToAppear(): void {
    hilog.info(DOMAIN, TAG, 'geom init zone=%{public}sx%{public}s paperW=%{public}s paperH=%{public}s offX=%{public}s',
      this.machineWVp.toFixed(1), this.zoneHVp.toFixed(1),
      this.paperWVp.toFixed(1), this.paperHVp.toFixed(1), this.offsetXVp.toFixed(1));
  }

  onGeomChange(): void {
    hilog.info(DOMAIN, TAG, 'geom change zone=%{public}sx%{public}s paperW=%{public}s paperH=%{public}s offX=%{public}s',
      this.machineWVp.toFixed(1), this.zoneHVp.toFixed(1),
      this.paperWVp.toFixed(1), this.paperHVp.toFixed(1), this.offsetXVp.toFixed(1));
  }

  /** 字车中心（局部，横尺对位用）。 */
  private cx(): number {
    return CX0 * this.sx;
  }

  /** 纸左缘（纸区局部坐标）。 */
  private paperLeft(): number {
    return (this.machineWVp - this.paperWVp) / 2;
  }

  /** 纸区上部（纸可视区）高＝纸区高 − 底部三段。 */
  private paperAreaH(): number {
    const h: number = this.zoneHVp - BOTTOM_FURNITURE;
    return h > 0 ? h : 0;
  }

  /** 可见纸高（clamp ≥0；装纸时从 0 长出来）。 */
  private paperH(): number {
    return this.paperHVp > 0 ? this.paperHVp : 0;
  }

  /** 拉链灯光池中心 x（纸局部坐标）：机器 x − 纸左缘。 */
  private lampLocalX(): number {
    return this.lampCenterXVp - this.paperLeft();
  }

  /**
   * 拉链灯光池中心 y（纸局部坐标）。
   * 纸视口顶部在屏 0（负 margin 上移到屏顶），纸底贴视口底，纸顶 = 视口底 − 可见纸高。
   */
  private lampLocalY(): number {
    const viewportBottom: number = this.paperAreaH() + this.topBarHVp;
    return this.lampCenterYVp - (viewportBottom - this.paperH());
  }

  /** 纸面光图（画布尺寸）在纸局部坐标的左上角＝画布原点相对纸的偏移。 */
  private lampImageLeft(): number {
    return this.lampLocalX() - this.lampCenterXVp;
  }

  private lampImageTop(): number {
    return this.lampLocalY() - this.lampCenterYVp;
  }

  /** 与 Lid26 同口径选画幅：画布盒比更接近平板画幅（0.625）用宽版。 */
  private lampPaperWide(): boolean {
    if (this.lampImageWVp > 0 && this.lampImageHVp > 0) {
      const a: number = this.lampImageWVp / this.lampImageHVp;
      return Math.abs(a - 1600 / 2560) < Math.abs(a - 1224 / 2776);
    }
    return false;
  }

  /** 落字指针 x（字车组局部坐标；不再乘 k、不再加 61 魔法数）。 */
  private strikeX(): number {
    return this.paperLeft() + this.marginLVp + this.cursorXVp;
  }

  /** 横尺刻度（每 4vp 一根，覆盖 700vp 宽）。 */
  private rulerTicksPath(): string {
    let d: string = '';
    const w: number = 700 * this.sx;
    let x: number = 6 * this.sx;
    while (x < w) {
      d += 'M' + x.toFixed(1) + ' 0 V5 ';
      x += 4 * this.sx;
    }
    return d;
  }

  /** 锯齿齿序列（175 齿 × 2vp ＋ 174 缝 × 2vp ＝ 698vp）。 */
  private teeth(): number[] {
    const out: number[] = [];
    for (let i = 0; i < 175; i++) {
      out.push(i);
    }
    return out;
  }

  build() {
    Column() {
      // ---- 字车组（纸／压纸杆／指针／横尺）：整体随字车一次位移 ----
      Column() {
        // 纸视口：纸底贴住这里的底部（justifyContent End），纸向上生长
        // 批 70（任务 2）：Stack 改贴底——纸底恒在视口底，纸顶随纸高向上走
        Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            // 纸上缘极淡阴影（批 39：滚筒删除后纸顶是干净直边）
            Column().width(this.paperWVp).height(1.5)
              .linearGradient({
                direction: GradientDirection.Bottom,
                colors: [['#00000014', 0.0], ['#00000000', 1.0]],
              })
              .shadow({ radius: 11, color: '#00000040', offsetX: 0, offsetY: 3 })
              .opacity(this.paperHidden ? 0 : 1)
              .flexShrink(0)
              .hitTestBehavior(HitTestMode.None)
            // 活纸：纸高＝内容高，底端由 justifyContent(End) 固定
            if (this.paperH() > 0) {
              PaperPanel26({
                widthVp: this.paperWVp,
                heightVp: this.paperH(),
                sx: this.sx, sy: this.sy,
                rows: this.rows,
                fontSizeVp: this.fontSizeVp,
                lineHeightVp: this.lineHeightVp,
                marginLVp: this.marginLVp,
                marginRVp: this.marginRVp,
                marginTVp: this.marginTVp,
                fontFamily: this.fontFamily,
                cursorXVp: this.cursorXVp,
                cursorYVp: this.cursorYVp,
                scrollYVp: this.scrollYVp,
                textureRawfile: this.textureRawfile,
                customPaperColor: this.customPaperColor,
                customTextureRawfile: this.customTextureRawfile,
                ruledOn: this.ruledOn,
                docTitle: this.docTitle,
                contentOpacity: this.contentOpacity,
                pageNo: this.pageNo,
                lampOn: this.lampOn,
                lampImageLeftVp: this.lampImageLeft(),
                lampImageTopVp: this.lampImageTop(),
                lampImageWVp: this.lampImageWVp,
                lampImageHVp: this.lampImageHVp,
                lampPaperWide: this.lampPaperWide(),
              })
                .id('p35_paper')
                // 2026-12-03 导出槽重做（E1）：飞行期间隐去真纸（副本从原位起飞）
                .opacity(this.paperHidden ? 0 : 1)
                .flexShrink(0)
                .hitTestBehavior(HitTestMode.None)
            }
            // 压纸杆（3D 钢杆贴图，压住纸下缘）：作为 flex 子项排在纸下方，负 margin 叠住纸底 4vp
            Image($rawfile('ui-parts/pressbar-steel-v1.png'))
              .width(this.paperWVp).height(4)
              .objectFit(ImageFit.Contain)
              .margin({ top: -4 })
              .flexShrink(0)
              .hitTestBehavior(HitTestMode.None)
          }
          // 批 79（任务 1）：拖拽/触摸面**只铺纸幅**（paperWVp），不再 `'100%'` 铺满整机宽。
          // 视口 Stack 已因批 70 上延到屏顶（负 margin），若 Column 仍铺满整机宽，
          // 纸层的触摸矩形会横跨整个顶栏带、压住返回拨杆的命中区（批 70 副作用）。
          // 改纸幅宽后：纸仍在 Stack 底-中位对齐，视觉不变；触摸面只剩纸自己，
          // 顶栏再配合 Stage26 的 zIndex(10) ⇒ 返回拨杆永远先命中。
          .width(this.paperWVp)
          // 批 68（任务 1）：必须是**确定的数**——`'100%'` 在 Stack 里落不到确定高度，
          // Column 按内容定高、justifyContent(End) 等于没生效，纸被顶锚定 ⇒ 纸一长就向下伸进顶盖槽位。
          // 用 paperAreaH()（＝zoneHVp−18，由 stageLayout 推导）后纸底才真正钉住视口底。
          // 批 70（任务 2）：**纸高还给内容**——Column 高＝paperH()（＝paperGrowVp），
          // 不再定高为视口高（那会把纸钳在 319.9vp、纸顶永远上不去）。
          .height(this.paperH())
          .flexShrink(0)
          .justifyContent(FlexAlign.End)
          .alignItems(HorizontalAlign.Center)
          // 批 68：滑动位移（任务 2）＋换纸飞行位移（任务 4）叠加，只动渲染位置，不改纸高/scrollY
          .translate({ y: this.paperUserOffsetVp + this.paperFlyVp })
          .gesture(
            PanGesture({ fingers: 1, distance: 8 })
              .onActionStart(() => { this.onPaperPanStart(); })
              .onActionUpdate((e: GestureEvent) => { this.onPaperPanUpdate(e.offsetY); })
          )

          // 落字指针（跟随光标：纸左缘 ＋ 左边距 ＋ 光标纸内 x ＋ 字车 O；由字车组统一位移）
          Column().width(2).height(10)
            .backgroundColor('#8f8f92')
            .position({ x: this.strikeX(), y: (this.paperAreaH() + this.topBarHVp) - 15 })
            .animation({ duration: 250, curve: Curve.EaseOut })
            .hitTestBehavior(HitTestMode.None)
          TriMark26({ w: 7, h: 6, sx: 1, sy: 1 })
            .position({ x: this.strikeX() - 3.5, y: (this.paperAreaH() + this.topBarHVp) - 6 })
            .animation({ duration: 250, curve: Curve.EaseOut })
            .hitTestBehavior(HitTestMode.None)
        }
        .width('100%')
        // 批 70（任务 1）：视口高＝纸区高＋顶栏高，并整体上移顶栏高 ⇒ **裁切上界从纸区顶(56vp)挪到屏顶(0vp)**。
        // 纸顶（屏顶之上）自然出屏、可一直向上走；纸底仍在视口底被裁住（批 68 下滑不画进顶盖槽位）。
        // 负 margin 抵消多出来的占位，避免把下面的横尺挤下去。
        .height(this.paperAreaH() + this.topBarHVp)
        .margin({ top: -this.topBarHVp })
        .clip(true)
        // 批 79（任务 1）：视口本身不参与命中（只有纸 Column 的拖拽面参与），
        // 这样即使视口矩形跨到顶栏带，也不会替子节点「接住」触摸。
        .hitTestBehavior(HitTestMode.None)

        // ---- 横尺（绘制宽 700·sx 保留；外层裁到机器宽，修 N2 越界）----
        Row() {
          Stack({ alignContent: Alignment.TopStart }) {
            // 杆身渐变
            Column().width(700 * this.sx).height(RULER_H)
              .linearGradient({
                direction: GradientDirection.Bottom,
                colors: [['#e6e6e8', 0.0], ['#b4b4b4', 0.45], ['#7d7d80', 1.0]],
              })
              .position({ x: 0, y: 0 })
            // 刻度：175 根，节距 4vp；次刻度 4vp 高／0.8vp 宽，主刻度每 5 根 7vp 高／1.2vp 宽
            Stack({ alignContent: Alignment.TopStart }) {
              ForEach(this.teeth(), (t: number, i: number) => {
                Column()
                  .width((i % 5 === 0 ? 1.2 : 0.8) * this.sx)
                  .height(i % 5 === 0 ? 7 : 4)
                  .backgroundColor(i % 5 === 0 ? '#2b2b2f' : '#3d3d40')
                  .position({ x: (i * 4) * this.sx, y: 0 })
              }, (t: number) => 'tick' + t.toString())
            }
            .width(700 * this.sx).height(RULER_H)
            .position({ x: 0, y: 0 })
            // 两个边距红三角（纸左缘／纸右缘，随纸宽走）
            TriMark26({ w: 7, h: 6, sx: 1, sy: 1 })
              .position({ x: this.paperLeft() - (this.cx() - 350 * this.sx) - 3.5, y: 6 })
            TriMark26({ w: 7, h: 6, sx: 1, sy: 1 })
              .position({ x: this.paperLeft() + this.paperWVp - (this.cx() - 350 * this.sx) - 3.5, y: 6 })
          }
          .width(700 * this.sx).height(RULER_H)
          .translate({ x: this.cx() - 350 * this.sx })
        }
        .width('100%').height(RULER_H)
        .clip(true)
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      .translate({ x: this.offsetXVp })

      // ---- 纸区底部家具：横尺 12 + 间隙 2 + 色带位 4（2026-11-30 顶盖重构 D6）----
      // 静态红条已删（色带只剩顶盖内段与打字墨色）；4vp 色带位保留为机身面，
      // 否则纸区可视高会 +4vp、纸顶/纸高（门图前置的 paperTop/paperBox）整体变位。
      Column().height(RIB_GAP)
      Column().height(RIBBON_H)
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .alignItems(HorizontalAlign.Center)
    // 空白处不挡下层的顶区按钮（子件各自可点）
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
