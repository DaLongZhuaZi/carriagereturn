/**
 * 拉链灯开关（2026-11-29 批）· 打字页左上角。
 *
 * 造型依据 `pullchain-ref-brass-asset`（做旧黄铜链座＋珠链＋圆球拉头），
 * 按 Parts26 的现行做法**全部用代码画**（Column／linearGradient／borderRadius），不贴概念图。
 *
 * 交互（任务书）：
 *  - 按住球往下拉，链子绷直跟手走（链长 = 基准链长 + 下拉量，角度跟手横移）；
 *  - 拉过约 18vp 触发一次（下拉过程中越过阈值即触发，与真拉链一致），松手回弹；
 *  - 也可直接点按（点按＝轻拽 12vp 后回弹）；
 *  - 松手后 2–3 次递减摆动约 500ms；静止时 ±0.6° 极轻微摆动。
 *
 * 灯本身由 Index 持有（@State lampOn，落盘 Prefs），本组件只报 onToggle。
 * 光池不在这里：机身侧在 Lid26、纸面侧在 PaperPanel26 内部用同一张预渲染贴图绘制
 * （全屏覆盖层会吞掉纸面拖动／键盘原始触摸，已实测，见 fix-pullchain-switch 报告 §8）。
 * 为什么不用 ArkUI radialGradient：批 40 实证真机 radial／blur 会渲染成亮黄色块
 * （见 docs/designs/26-增补-6-批40.md），光影一律走预渲染 PNG 叠加。
 */
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BRASS, BRASS_HI } from './Parts26';

const DOMAIN: number = 0xA00100;
const TAG: string = 'PullChain26';

/** 触发阈值（设计基准 vp；乘 sy 使用）。 */
const TRIGGER_VP: number = 18;
/** 最大下拉量（设计基准 vp）。 */
const MAX_PULL_VP: number = 64;
/** 基准链长（设计基准 vp）：挂点下方到球顶。 */
const CHAIN_LEN_VP: number = 170;
/** 珠距与珠径（设计基准 vp）。 */
const BEAD_PITCH_VP: number = 5.2;
const BEAD_D_VP: number = 4.6;
/** 黄铜球直径（设计基准 vp）。 */
const BALL_D_VP: number = 24;
/** 热区最小边（vp，任务书要求不小于 44×44）。 */
const HIT_MIN_VP: number = 44;
/** 松手摆动时长（ms）：合计约 500ms。 */
const SWING_MS: number[] = [95, 85, 80, 70, 65, 60];
/** 链座几何（设计基准 vp）。 */
const MOUNT_PLATE_W: number = 34;
const MOUNT_PLATE_H: number = 15;
const MOUNT_HOLE_Y: number = 19;
const MOUNT_BOTTOM_VP: number = 23;

/** 珠链序号数组（ForEach 用；长度随链长变化）。 */
function beadRange(n: number): number[] {
  const out: number[] = [];
  for (let i = 0; i < n; i++) {
    out.push(i);
  }
  return out;
}

@Component
export struct PullChain26 {
  /** 横向／纵向缩放（与 Parts26 其余零件同口径）。 */
  @Prop sx: number = 1;
  @Prop sy: number = 1;
  /** 挂点中心 x（本组件坐标，vp）。 */
  @Prop mountXVp: number = 30;
  /** 链座顶 y（本组件坐标，vp）。 */
  @Prop mountYVp: number = 46;
  /** 灯态（只用于无障碍文案，视觉由 LampGlow26 负责）。 */
  @Prop lightOn: boolean = true;
  onToggle: () => void = (): void => {};

  /** 当前下拉量（vp，已乘 sy）。 */
  @State pullVp: number = 0;
  /** 摆动角（度）。 */
  @State swingDeg: number = 0;
  /** 静止微摆角（度）：-0.6 ⇄ +0.6 无限往复。 */
  @State idleDeg: number = -0.6;
  private dragging: boolean = false;
  private triggered: boolean = false;
  private maxPullVp: number = 0;
  private lastDragEndMs: number = 0;
  private timers: number[] = [];

  aboutToAppear(): void {
    // 静止时极轻微摆动（任务书）：±0.6°，一个来回约 7.2s，组件卸载即停。
    setTimeout(() => {
      this.getUIContext().animateTo({
        duration: 3600,
        curve: Curve.EaseInOut,
        iterations: -1,
        playMode: PlayMode.Alternate,
      }, () => {
        this.idleDeg = 0.6;
      });
    }, 1200);
  }

  aboutToDisappear(): void {
    this.clearTimers();
  }

  private clearTimers(): void {
    for (let i = 0; i < this.timers.length; i++) {
      clearTimeout(this.timers[i]);
    }
    this.timers = [];
  }

  private baseLen(): number {
    return CHAIN_LEN_VP * this.sy;
  }

  private chainLen(): number {
    return this.baseLen() + this.pullVp;
  }

  private pitch(): number {
    return BEAD_PITCH_VP * this.sy;
  }

  private beadD(): number {
    return BEAD_D_VP * this.sx;
  }

  private ballD(): number {
    return BALL_D_VP * this.sx;
  }

  private hitSize(): number {
    const v: number = Math.max(HIT_MIN_VP, this.ballD());
    return v;
  }

  private groupW(): number {
    return this.hitSize();
  }

  private beadCount(): number {
    const n: number = Math.floor(this.chainLen() / this.pitch());
    return n < 1 ? 1 : n;
  }

  private beads(): number[] {
    return beadRange(this.beadCount());
  }

  private mountBottom(): number {
    return this.mountYVp + MOUNT_BOTTOM_VP * this.sy;
  }

  private groupX(): number {
    return this.mountXVp - this.groupW() / 2;
  }

  private ballCenterY(): number {
    return this.chainLen() + this.ballD() / 2;
  }

  private groupH(): number {
    return this.ballCenterY() + this.hitSize() / 2 + 4;
  }

  private rootW(): number {
    const w: number = 170 * this.sx;
    return w > 120 ? w : 120;
  }

  private rootH(): number {
    return this.mountBottom() + this.baseLen() + MAX_PULL_VP * this.sy + this.ballD() + 32 * this.sy;
  }

  /** 按住球：清摆动、复位本次拖动状态。 */
  private onBallDown(): void {
    this.clearTimers();
    this.dragging = true;
    this.triggered = false;
    this.maxPullVp = 0;
  }

  /** 拖动：链长跟手下拉，角度跟手横移，越阈值触发一次。 */
  private onBallMove(dx: number, dy: number): void {
    if (!this.dragging) {
      return;
    }
    const max: number = MAX_PULL_VP * this.sy;
    let v: number = dy;
    if (v < 0) { v = 0; }
    if (v > max) { v = max; }
    this.pullVp = v;
    if (v > this.maxPullVp) {
      this.maxPullVp = v;
    }
    const len: number = this.baseLen() + v;
    let deg: number = Math.atan2(dx, len) * 180 / Math.PI;
    if (deg > 26) { deg = 26; }
    if (deg < -26) { deg = -26; }
    this.swingDeg = deg;
    if (!this.triggered && this.maxPullVp >= TRIGGER_VP * this.sy) {
      this.triggered = true;
      hilog.info(DOMAIN, TAG, 'trigger pull=%{public}s', this.maxPullVp.toFixed(1));
      this.onToggle();
    }
  }

  /** 松手：回弹 + 递减摆动。 */
  private onBallUp(): void {
    if (!this.dragging) {
      return;
    }
    this.dragging = false;
    this.lastDragEndMs = Date.now();
    this.springBack();
  }

  /** 点按＝轻拽一下再回弹（与拖动共用回弹链）。 */
  private onBallTap(): void {
    // 刚结束拖动后的合成 click 不当作点按（那次交互已按拖动处理）。
    if (Date.now() - this.lastDragEndMs < 400) {
      return;
    }
    this.clearTimers();
    this.triggered = true;
    hilog.info(DOMAIN, TAG, 'tap');
    this.onToggle();
    this.getUIContext().animateTo({ duration: 90, curve: Curve.EaseOut }, () => {
      this.pullVp = 12 * this.sy;
    });
    const t: number = setTimeout(() => {
      this.springBack();
    }, 100);
    this.timers.push(t);
  }

  /** 回弹：链长 170ms 回到基准；同时起摆（2–3 次递减，约 500ms）。 */
  private springBack(): void {
    this.clearTimers();
    const startDeg: number = this.swingDeg;
    this.getUIContext().animateTo({ duration: 170, curve: Curve.EaseOut }, () => {
      this.pullVp = 0;
    });
    const base: number = Math.abs(startDeg) > 1.2 ? Math.abs(startDeg) : 5.4;
    const sign: number = startDeg >= 0 ? 1 : -1;
    const targets: number[] = [
      -base * sign, base * 0.66 * sign, -base * 0.42 * sign,
      base * 0.24 * sign, -base * 0.12 * sign, 0,
    ];
    this.swingStep(targets, 0, 0);
  }

  private swingStep(targets: number[], idx: number, delay: number): void {
    if (idx >= targets.length) {
      return;
    }
    const t: number = setTimeout(() => {
      const d: number = idx === 0 ? 100 : SWING_MS[idx];
      this.getUIContext().animateTo({ duration: d, curve: Curve.EaseInOut }, () => {
        this.swingDeg = targets[idx];
      });
      this.swingStep(targets, idx + 1, 0);
    }, delay);
    this.timers.push(t);
  }

  /** 链座（不随摆动；做旧黄铜：底板＋左右耳座＋螺丝＋中央鼓包＋链孔）。 */
  @Builder
  mountView() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width(MOUNT_PLATE_W * this.sx).height(MOUNT_PLATE_H * this.sy)
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [[BRASS_HI, 0.0], [BRASS, 0.5], ['#6b5226', 1.0]],
        })
        .border({ width: 1, color: '#4a3817' })
        .borderRadius(2 * this.sx)
        .position({ x: 2 * this.sx, y: 0 })
      Column().width(5 * this.sx).height(9 * this.sy)
        .backgroundColor('#7a5c28')
        .border({ width: 1, color: '#4a3817' })
        .borderRadius(1)
        .position({ x: 0, y: 3 * this.sy })
      Column().width(5 * this.sx).height(9 * this.sy)
        .backgroundColor('#7a5c28')
        .border({ width: 1, color: '#4a3817' })
        .borderRadius(1)
        .position({ x: 33 * this.sx, y: 3 * this.sy })
      Column().width(3 * this.sx).height(3 * this.sx)
        .backgroundColor('#2f2410')
        .borderRadius(1.5 * this.sx)
        .position({ x: 5 * this.sx, y: 6 * this.sy })
      Column().width(3 * this.sx).height(3 * this.sx)
        .backgroundColor('#2f2410')
        .borderRadius(1.5 * this.sx)
        .position({ x: 30 * this.sx, y: 6 * this.sy })
      Column().width(18 * this.sx).height(8 * this.sy)
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [['#e6c988', 0.0], [BRASS, 0.55], ['#5b451d', 1.0]],
        })
        .border({ width: 1, color: '#4a3817' })
        .borderRadius(2 * this.sx)
        .position({ x: 10 * this.sx, y: 13 * this.sy })
      Column().width(5 * this.sx).height(4 * this.sy)
        .backgroundColor('#1e1608')
        .borderRadius(1)
        .position({ x: 16.5 * this.sx, y: MOUNT_HOLE_Y * this.sy })
    }
    .width(38 * this.sx).height(24 * this.sy)
    .position({ x: this.mountXVp - 19 * this.sx, y: this.mountYVp })
    .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 静止微摆外壳：与摆动组同一枢轴（挂点链孔）。
      Stack({ alignContent: Alignment.TopStart }) {
        // 摆动组：链绳＋珠链＋吊环＋球＋热区。
        Stack({ alignContent: Alignment.TopStart }) {
          Column().width(1.2 * this.sx).height(this.chainLen())
            .backgroundColor('#4e3d1b')
            .position({ x: this.groupW() / 2 - 0.6 * this.sx, y: 0 })
          ForEach(this.beads(), (i: number) => {
            Column()
              .width(this.beadD()).height(this.beadD())
              .linearGradient({
                direction: GradientDirection.Bottom,
                colors: [['#f3dda0', 0.0], [BRASS_HI, 0.35], [BRASS, 0.72], ['#5d471d', 1.0]],
              })
              .borderRadius(this.beadD() / 2)
              .position({ x: this.groupW() / 2 - this.beadD() / 2, y: i * this.pitch() })
          }, (i: number) => 'bead' + i.toString())
          // 吊环：上半弧露在球顶之上（球后画，会盖住环的下半）。
          Column().width(11 * this.sx).height(11 * this.sx)
            .borderRadius(6 * this.sx)
            .border({ width: 1.6, color: BRASS_HI })
            .backgroundColor('#00000000')
            .position({ x: this.groupW() / 2 - 5.5 * this.sx, y: this.chainLen() - 6 * this.sy })
          Column()
            .width(this.ballD()).height(this.ballD())
            .linearGradient({
              direction: GradientDirection.Bottom,
              colors: [['#f7e2ad', 0.0], ['#d9b471', 0.28], [BRASS, 0.55], ['#7a5c28', 0.82], ['#4e3a17', 1.0]],
            })
            .borderRadius(this.ballD() / 2)
            .shadow({ radius: 9, color: '#00000073', offsetX: 2, offsetY: 3 })
            .position({ x: this.groupW() / 2 - this.ballD() / 2, y: this.chainLen() })
          Column().width(this.ballD() * 0.3).height(this.ballD() * 0.22)
            .backgroundColor('#fff4d2').opacity(0.55)
            .borderRadius(this.ballD() * 0.15)
            .position({
              x: this.groupW() / 2 - this.ballD() * 0.28,
              y: this.chainLen() + this.ballD() * 0.16,
            })
            .hitTestBehavior(HitTestMode.None)
          // 热区 ≥44×44（任务书）；id 同时作引导锚点（typewriter 第 1 步）。
          Stack()
            .width(this.hitSize()).height(this.hitSize())
            .backgroundColor('#00000000')
            .borderRadius(this.hitSize() / 2)
            .position({
              x: this.groupW() / 2 - this.hitSize() / 2,
              y: this.ballCenterY() - this.hitSize() / 2,
            })
            .id('typewriter__pullchain')
            .accessibilityText(this.lightOn ? '拉链灯开关 已开' : '拉链灯开关 已关')
            .accessibilityLevel('yes')
            .onClick(() => { this.onBallTap(); })
            .gesture(
              PanGesture({ fingers: 1, distance: 2 })
                .onActionStart(() => { this.onBallDown(); })
                .onActionUpdate((e: GestureEvent) => { this.onBallMove(e.offsetX, e.offsetY); })
                .onActionEnd(() => { this.onBallUp(); })
                .onActionCancel(() => { this.onBallUp(); })
            )
        }
        .width(this.groupW()).height(this.groupH())
        .position({ x: this.groupX(), y: this.mountBottom() })
        .rotate({ angle: this.swingDeg, centerX: this.groupW() / 2, centerY: 0 })
      }
      .width('100%').height('100%')
      .rotate({ angle: this.idleDeg, centerX: this.mountXVp, centerY: this.mountBottom() })
      .hitTestBehavior(HitTestMode.Transparent)

      this.mountView()
    }
    .width(this.rootW()).height(this.rootH())
    .clip(false)
    // 空白处不挡下层纸的拖拽；只有球热区参与命中。
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
