/**
 * 拉链灯开关（2026-11-29 批）· 打字页左上角。
 *
 * 造型依据 `pullchain-ref-brass-asset`（做旧黄铜链座＋珠链＋圆球拉头），
 * 按 Parts26 的现行做法**全部用代码画**（Column／linearGradient／borderRadius），不贴概念图。
 *
 * 交互（2026-11-29 修正批，依据 `pullchain-real-motion-notes.md` 用户亲试规格）：
 *  - 按住球往下拉：链子全程绷直（无左右摆），拉程封顶 22vp；超过满行程拉头停住不跟手；
 *  - 下拉越过 18vp 即咔哒触发一次（拉到底那一刻触发，不是松手）；
 *  - 松手：链长 110ms 弹簧抽回并越过静止位（上过冲）；链身因长度富余松垮成 S 形波浪，
 *    随后球下落、链子绷直，球头上下弹 1–2 次（约 160ms）后完全静止；
 *  - 静止后链子一动不动：不摆钟、不做 ±0.6° 微摆；
 *  - 点按＝轻拽 12vp 后走同一条收回链。
 *
 * 灯本身由 Index 持有（@State lampOn，落盘 Prefs），本组件只报 onToggle。
 * 光池不在这里：机身侧在 Lid26（白顶光＋挂点暖池合为一张光图）、纸面侧在 PaperPanel26
 * 内部用同一光场的预渲染贴图绘制（纸面光斑放宽；全屏覆盖层会吞掉纸面拖动／键盘原始触摸，
 * 已实测，见 fix-pullchain-switch 报告 §8）。
 * 为什么不用 ArkUI radialGradient：批 40 实证真机 radial／blur 会渲染成亮黄色块
 * （见 docs/designs/26-增补-6-批40.md），光影一律走预渲染 PNG 叠加。
 */
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BRASS, BRASS_HI } from './Parts26';

/**
 * 日志 domain 必须在应用域 [0x0, 0xffff] 内：原 0xA00100 超出范围，hilogd 的
 * domain 校验会把本组件的日志整条丢掉（2026-11-29 实测：同文件改 0x0100 后即出现，
 * 与 Parts26 的 LID_LOG_DOMAIN 同口径）。
 */
const DOMAIN: number = 0x0100;
const TAG: string = 'PullChain26';

/** 触发阈值（设计基准 vp；乘 sy 使用）。 */
const TRIGGER_VP: number = 18;
/** 最大下拉量（设计基准 vp）：拉到底即停，拉头不再跟手。 */
const MAX_PULL_VP: number = 22;
/** 点按轻拽量（设计基准 vp）。 */
const TAP_PULL_VP: number = 12;
/** 松手弹簧抽回的上过冲量（设计基准 vp，球越过静止位向上）。 */
const RECOIL_OVER_VP: number = 12;
/** 弹簧抽回时长（ms）：100–120ms 区间取下沿。 */
const RECOIL_MS: number = 110;
/** 球下落越过静止位的幅度（设计基准 vp）。 */
const FALL_VP: number = 4;
/** 第一次回弹向上的幅度（设计基准 vp）。 */
const RISE_VP: number = 2;
/** 下落／回弹／收尾时长（ms）：合计约 160ms（规格 150–200ms）。 */
const FALL_MS: number = 70;
const RISE_MS: number = 50;
const SETTLE_MS: number = 40;
/** 松垮波浪的横向幅度占富余链长的比例（S 形要看得出来：富余 12vp → 峰值约 10vp）。 */
const WAVE_RATIO: number = 1.15;
/**
 * 基准链长（设计基准 vp）：挂点下方到球顶。
 * 2026-11-29 修正批：170 → 85（缩短一半）；球头、珠链、波浪包络、组高全部由它派生。
 */
const CHAIN_LEN_VP: number = 85;
/** 珠距与珠径（设计基准 vp）。 */
const BEAD_PITCH_VP: number = 5.2;
const BEAD_D_VP: number = 4.6;
/** 黄铜球直径（设计基准 vp）。 */
const BALL_D_VP: number = 24;
/** 热区最小边（vp，任务书要求不小于 44×44）。 */
const HIT_MIN_VP: number = 44;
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

  /**
   * 球头相对静止位的竖直偏移（vp，已乘 sy）：
   * >0 下拉（链子绷直）；<0 松手过冲／回弹（链长富余，链身出波浪）；0 静止。
   */
  @State dropVp: number = 0;
  private dragging: boolean = false;
  private triggered: boolean = false;
  private pullStartVp: number = 0;
  private maxPullVp: number = 0;
  private capLogged: boolean = false;
  private lastDragEndMs: number = 0;
  private timers: number[] = [];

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

  /** 挂点到球顶的直线距离。 */
  private chainLen(): number {
    return this.baseLen() + this.dropVp;
  }

  /** 链长富余（球被抽到静止位之上时的量），驱动 S 形波浪。 */
  private sagVp(): number {
    const s: number = -this.dropVp;
    return s > 0 ? s : 0;
  }

  /** 波浪横向幅度（vp）：富余多少就弯多少，封顶防止出框。 */
  private waveAmp(): number {
    const s: number = this.sagVp();
    const cap: number = RECOIL_OVER_VP * this.sy;
    return (s > cap ? cap : s) * WAVE_RATIO;
  }

  /** 可见链子的弧长目标：下拉时变长（球从链座里抽出来），松垮时不缩短。 */
  private visLen(): number {
    return this.baseLen() + (this.dropVp > 0 ? this.dropVp : 0);
  }

  private beadCount(): number {
    const n: number = Math.floor(this.visLen() / this.pitch());
    return n < 1 ? 1 : n;
  }

  private beads(): number[] {
    return beadRange(this.beadCount());
  }

  /**
   * 链上第 i 个节点（i=0 挂点下沿，i=N 球顶）的 x：
   * 静止／下拉时摆幅为 0（一条直线）；松垮时呈一个完整 S 波，两端固定。
   */
  private pointX(i: number): number {
    const n: number = this.beadCount();
    const f: number = i / n;
    return this.groupW() / 2 + this.waveAmp() * Math.sin(f * Math.PI * 2) * Math.sin(f * Math.PI);
  }

  private pointY(i: number): number {
    const n: number = this.beadCount();
    return this.chainLen() * i / n;
  }

  /** 相邻节点之间的绳段长度。 */
  private segLen(i: number): number {
    const dx: number = this.pointX(i + 1) - this.pointX(i);
    const dy: number = this.pointY(i + 1) - this.pointY(i);
    return Math.sqrt(dx * dx + dy * dy);
  }

  /** 绳段倾角（度，正＝顺时针）。 */
  private segDeg(i: number): number {
    const dx: number = this.pointX(i + 1) - this.pointX(i);
    const dy: number = this.pointY(i + 1) - this.pointY(i);
    return Math.atan2(dx, dy) * 180 / Math.PI;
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

  /** 按住球：停掉回收链，记下抓取时的偏移。 */
  private onBallDown(): void {
    this.clearTimers();
    this.dragging = true;
    this.triggered = false;
    this.pullStartVp = this.dropVp > 0 ? this.dropVp : 0;
    this.maxPullVp = this.pullStartVp;
    this.capLogged = false;
  }

  /** 拖动：只跟竖直方向（链子绷直，不做钟摆横移），封顶后停住；越阈值触发一次。 */
  private onBallMove(dy: number): void {
    if (!this.dragging) {
      return;
    }
    const max: number = MAX_PULL_VP * this.sy;
    let v: number = this.pullStartVp + dy;
    if (v < 0) { v = 0; }
    if (v > max) { v = max; }
    this.dropVp = v;
    if (v > this.maxPullVp) {
      this.maxPullVp = v;
    }
    // 取证打点：拉头到达满行程后停住（手指继续走，链路只到 max）。
    if (v >= max && !this.capLogged) {
      this.capLogged = true;
      hilog.info(DOMAIN, TAG, 'cap pull=%{public}s dy=%{public}s', v.toFixed(1), dy.toFixed(1));
    }
    if (!this.triggered && this.maxPullVp >= TRIGGER_VP * this.sy) {
      this.triggered = true;
      hilog.info(DOMAIN, TAG, 'trigger pull=%{public}s', this.maxPullVp.toFixed(1));
      this.onToggle();
    }
  }

  /** 松手：弹簧抽回（带过冲）＋链身松垮＋球头弹两下。 */
  private onBallUp(): void {
    if (!this.dragging) {
      return;
    }
    this.dragging = false;
    this.lastDragEndMs = Date.now();
    this.recoil();
  }

  /** 点按＝轻拽一下，再走同一条收回链。 */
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
      this.dropVp = TAP_PULL_VP * this.sy;
    });
    const t: number = setTimeout(() => {
      this.recoil();
    }, 100);
    this.timers.push(t);
  }

  /**
   * 收回链（刷新规格）：
   *  110ms 弹簧抽回到静止位之上 RECOIL_OVER_VP（链身富余 → S 形松垮）；
   *  随后 70ms 下落到静止位之下 FALL_VP（波浪收敛、绷直）；
   *  再 50ms 上弹 RISE_VP、40ms 归零，完全静止。
   * 全程不做左右钟摆，结束后也不留微摆。
   */
  private recoil(): void {
    this.clearTimers();
    const over: number = RECOIL_OVER_VP * this.sy;
    const fall: number = FALL_VP * this.sy;
    const rise: number = RISE_VP * this.sy;
    // 取证打点：收回链参数（screenCap 抓不到 110–270ms 窗口，以此证参数）。
    hilog.info(DOMAIN, TAG,
      'recoil over=%{public}s fall=%{public}s rise=%{public}s overMs=%{public}d fallMs=%{public}d riseMs=%{public}d settleMs=%{public}d',
      over.toFixed(1), fall.toFixed(1), rise.toFixed(1), RECOIL_MS, FALL_MS, RISE_MS, SETTLE_MS);
    this.getUIContext().animateTo({ duration: RECOIL_MS, curve: Curve.Friction }, () => {
      this.dropVp = -over;
    });
    const t1: number = setTimeout(() => {
      this.getUIContext().animateTo({ duration: FALL_MS, curve: Curve.EaseIn }, () => {
        this.dropVp = fall;
      });
    }, RECOIL_MS);
    const t2: number = setTimeout(() => {
      this.getUIContext().animateTo({ duration: RISE_MS, curve: Curve.EaseOut }, () => {
        this.dropVp = -rise;
      });
    }, RECOIL_MS + FALL_MS);
    const t3: number = setTimeout(() => {
      this.getUIContext().animateTo({ duration: SETTLE_MS, curve: Curve.EaseInOut }, () => {
        this.dropVp = 0;
      });
    }, RECOIL_MS + FALL_MS + RISE_MS);
    this.timers.push(t1);
    this.timers.push(t2);
    this.timers.push(t3);
  }

  /** 链座（不随下拉移动；做旧黄铜：底板＋左右耳座＋螺丝＋中央鼓包＋链孔）。 */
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
      // 链绳＋珠链＋吊环＋球＋热区（不再挂钟摆／微摆外壳，静止后零动画）。
      Stack({ alignContent: Alignment.TopStart }) {
        // 绳段：逐段连接相邻节点；静止／下拉是直线，松垮时随节点横向偏移成 S 形。
        ForEach(this.beads(), (i: number) => {
          Column()
            .width(1.2 * this.sx)
            .height(this.segLen(i))
            .backgroundColor('#4e3d1b')
            .position({ x: this.pointX(i) - 0.6 * this.sx, y: this.pointY(i) })
            .rotate({ angle: this.segDeg(i), centerX: 0.6 * this.sx, centerY: 0 })
            .hitTestBehavior(HitTestMode.None)
        }, (i: number) => 'seg' + i.toString())
        ForEach(this.beads(), (i: number) => {
          Column()
            .width(this.beadD()).height(this.beadD())
            .linearGradient({
              direction: GradientDirection.Bottom,
              colors: [['#f3dda0', 0.0], [BRASS_HI, 0.35], [BRASS, 0.72], ['#5d471d', 1.0]],
            })
            .borderRadius(this.beadD() / 2)
            .position({ x: this.pointX(i) - this.beadD() / 2, y: this.pointY(i) })
            .hitTestBehavior(HitTestMode.None)
        }, (i: number) => 'bead' + i.toString())
        // 吊环：上半弧露在球顶之上（球后画，会盖住环的下半）。
        Column().width(11 * this.sx).height(11 * this.sx)
          .borderRadius(6 * this.sx)
          .border({ width: 1.6, color: BRASS_HI })
          .backgroundColor('#00000000')
          .position({ x: this.groupW() / 2 - 5.5 * this.sx, y: this.chainLen() - 6 * this.sy })
          .hitTestBehavior(HitTestMode.None)
        Column()
          .width(this.ballD()).height(this.ballD())
          .linearGradient({
            direction: GradientDirection.Bottom,
            colors: [['#f7e2ad', 0.0], ['#d9b471', 0.28], [BRASS, 0.55], ['#7a5c28', 0.82], ['#4e3a17', 1.0]],
          })
          .borderRadius(this.ballD() / 2)
          .shadow({ radius: 9, color: '#00000073', offsetX: 2, offsetY: 3 })
          .position({ x: this.groupW() / 2 - this.ballD() / 2, y: this.chainLen() })
          .hitTestBehavior(HitTestMode.None)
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
              .onActionUpdate((e: GestureEvent) => { this.onBallMove(e.offsetY); })
              .onActionEnd(() => { this.onBallUp(); })
              .onActionCancel(() => { this.onBallUp(); })
          )
      }
      .width(this.groupW()).height(this.groupH())
      .position({ x: this.groupX(), y: this.mountBottom() })

      this.mountView()
    }
    .width(this.rootW()).height(this.rootH())
    .clip(false)
    // 空白处不挡下层纸的拖拽；只有球热区参与命中。
    .hitTestBehavior(HitTestMode.Transparent)
  }
}