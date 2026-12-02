/**
 * 3D 查看器 P0 · 测试页（临时，P1 开工前删除）
 *
 * 只回答三个问题：能不能加载、能不能交互、性能够不够。
 * E1 自动场景已实测：双机空白（框架默认环境加载失败），故 E2 起走自定义场景。
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { display } from '@kit.ArkUI';
import { applyImmersive, Insets } from '../services/Immersive';
import { PART_DEFS, PartDef, ViewerScene, ViewerCallbacks } from './ViewerScene';

const DOMAIN: number = 0x0000;
const TAG: string = 'ViewerP0';

const PRESET_LABELS: string[] = ['正面', '右前', '左侧', '背面', '俯视', '键盘'];

@Entry
@Component
struct ViewerTestPage {
  @State topInset: number = 28;
  @State bottomInset: number = 0;
  @State winWidthVp: number = 400;
  @State winHeightVp: number = 800;
  @State viewerW: number = 300;
  @State viewerH: number = 260;

  @State ready: boolean = false;
  @State failed: boolean = false;
  @State errorText: string = '';
  @State density: number = 1;
  @State loadMs: number = 0;
  @State infoText: string = '';
  @State nodeInfo: string = '';
  @State fps: number = 0;
  @State explode: number = 0;
  @State selectedPart: number = -1;
  @State presetIndex: number = -1;
  @State autoRotate: boolean = true;
  @State partVisible: boolean[] = [true, true, true, true, true, true];

  private viewer: ViewerScene = new ViewerScene();
  private sceneOpt: SceneOptions | null = null;
  private lastPanX: number = 0;
  private lastPanY: number = 0;
  private lastPinchScale: number = 1;
  /** 拖动/捏合一旦发生就抑制本次点选，避免拖完又误触 raycast。 */
  private gestureMoved: boolean = false;

  aboutToAppear(): void {
    hilog.info(DOMAIN, TAG, 'ViewerTestPage aboutToAppear mode=custom');
    try {
      this.density = display.getDefaultDisplaySync().densityPixels;
    } catch (e) {
      this.density = 1;
    }
    hilog.info(DOMAIN, TAG, 'display density=%{public}s', this.density.toFixed(2));
    this.setupImmersive();
    this.startLoadWith($rawfile('3d/1920s-upright-p0.glb'));
  }

  /** D2/N6：像素比上限 2.0，按 hero 的 vp 尺寸换算渲染目标像素。 */
  private renderScale(): number {
    return this.density > 2.0 ? 2.0 : this.density;
  }

  private renderWpx(): number {
    return Math.round((this.winWidthVp - 40) * this.renderScale());
  }

  private renderHpx(): number {
    return Math.round(this.heroHeightVp() * this.renderScale());
  }


  aboutToDisappear(): void {
    this.viewer.dispose();
  }

  private async setupImmersive(): Promise<void> {
    const insets: Insets = await applyImmersive(this.getUIContext());
    this.topInset = insets.top;
    this.bottomInset = insets.bottom;
    hilog.info(DOMAIN, TAG, 'insets top=%{public}s bottom=%{public}s',
      this.topInset.toFixed(1), this.bottomInset.toFixed(1));
  }

  private startLoadWith(res: Resource): void {
    const cb: ViewerCallbacks = {
      onReady: (ms: number, info: string): void => {
        const s = this.viewer.getScene();
        if (s === null) {
          this.errorText = 'scene null after ready';
          return;
        }
        this.sceneOpt = { scene: s, modelType: ModelType.SURFACE };
        this.loadMs = ms;
        this.infoText = info;
        this.ready = true;
        hilog.info(DOMAIN, TAG, 'hero vp=%{public}sx%{public}s renderPx=%{public}sx%{public}s density=%{public}s',
          (this.winWidthVp - 40).toFixed(1), this.heroHeightVp().toFixed(1),
          this.renderWpx().toString(), this.renderHpx().toString(), this.density.toFixed(2));
        hilog.info(DOMAIN, TAG, 'page ready ms=%{public}s', ms.toString());
      },
      onError: (msg: string): void => {
        this.errorText = msg;
        this.ready = false;
        this.failed = true;
        hilog.error(DOMAIN, TAG, 'page load error, fallback to side.jpg: %{public}s', msg);
      },
      onPick: (idx: number, path: string): void => {
        this.selectedPart = idx;
        this.nodeInfo = PART_DEFS[idx].label + ' ← ' + path;
      },
      onClearPick: (): void => {
        this.selectedPart = -1;
        this.nodeInfo = '';
      },
      onFps: (f: number): void => {
        this.fps = f;
      },
    };
    this.viewer.load(res, cb);
  }

  private heroHeightVp(): number {
    return this.winWidthVp >= 600 ? 320 : 260;
  }

  private onTouchStart(): void {
    this.gestureMoved = false;
    this.viewer.onUserTouchStart();
  }

  private onTouchEnd(): void {
    this.viewer.onUserTouchEnd();
  }

  @Builder
  viewerArea() {
    Column() {
      if (this.failed) {
        // D3：加载失败静默回落现有 side.jpg；与模型绑定的控件由 controlsArea 一并隐藏。
        Image($rawfile('machine/1920s-upright-side.jpg'))
          .width('100%').height('100%')
          .objectFit(ImageFit.Cover)
          .borderRadius(12)
      } else if (this.ready && this.sceneOpt !== null) {
        Component3D(this.sceneOpt)
          .width('100%').height('100%')
          // 自定义场景没有内置手势；surface 不参与命中测试，触摸交给外层手势与页面 Scroll。
          .hitTestBehavior(HitTestMode.None)
          // 像素比上限 2.0：渲染目标按 hero vp 尺寸 × min(density, 2.0)。
          .renderWidth(this.getUIContext().px2vp(this.renderWpx()))
          .renderHeight(this.getUIContext().px2vp(this.renderHpx()))
      } else {
        Column() {
          LoadingProgress().width(36).height(36).color('#c9a45c')
          Text('正在加载模型').fontSize(15).fontColor('rgba(232,221,201,0.75)')
            .margin({ top: 12 })
        }.justifyContent(FlexAlign.Center).width('100%').height('100%')
      }
    }
    .width('100%').height(this.heroHeightVp())
    .backgroundColor('#241c16')
    .borderRadius(12)
    .clip(true)
    .onAreaChange((oldArea: Area, newArea: Area) => {
      const w: number = newArea.width as number;
      const h: number = newArea.height as number;
      if (w > 0 && h > 0) {
        this.viewerW = w;
        this.viewerH = h;
      }
    })
    .onTouch((e: TouchEvent) => {
      if (e.type === TouchType.Down) {
        this.onTouchStart();
      } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
        this.onTouchEnd();
      }
    })
    .gesture(
      GestureGroup(GestureMode.Parallel,
        PanGesture({ direction: PanDirection.Horizontal, distance: 2 })
          .onActionStart(() => {
            this.lastPanX = 0;
            this.gestureMoved = false;
          })
          .onActionUpdate((e: GestureEvent) => {
            const dx: number = e.offsetX - this.lastPanX;
            this.lastPanX = e.offsetX;
            this.gestureMoved = true;
            this.viewer.orbit(dx, 0);
            this.presetIndex = -1;
          }),
        PinchGesture({ fingers: 2, distance: 5 })
          .onActionStart(() => {
            this.lastPinchScale = 1;
            this.gestureMoved = false;
          })
          .onActionUpdate((e: GestureEvent) => {
            const ratio: number = e.scale / this.lastPinchScale;
            this.lastPinchScale = e.scale;
            this.gestureMoved = true;
            this.viewer.zoomBy(ratio);
          }),
        PanGesture({ fingers: 2, direction: PanDirection.Vertical, distance: 2 })
          .onActionStart(() => {
            this.lastPanY = 0;
            this.gestureMoved = false;
          })
          .onActionUpdate((e: GestureEvent) => {
            const dy: number = e.offsetY - this.lastPanY;
            this.lastPanY = e.offsetY;
            this.gestureMoved = true;
            this.viewer.pitch(dy);
            this.presetIndex = -1;
          }),
        TapGesture({ count: 1 })
          .onAction((e: GestureEvent) => {
            if (this.gestureMoved) {
              hilog.info(DOMAIN, TAG, 'tap suppressed after drag');
              return;
            }
            if (e.fingerList.length === 0 || this.viewerW <= 0 || this.viewerH <= 0) {
              return;
            }
            const nx: number = e.fingerList[0].localX / this.viewerW;
            const ny: number = e.fingerList[0].localY / this.viewerH;
            hilog.info(DOMAIN, TAG, 'tap local=%{public}s,%{public}s norm=%{public}s,%{public}s',
              e.fingerList[0].localX.toFixed(1), e.fingerList[0].localY.toFixed(1),
              nx.toFixed(3), ny.toFixed(3));
            this.viewer.pick(nx, ny);
          })
      )
    )
  }

  @Builder
  controlsArea() {
    Column() {
      // 零件信息条
      Text(this.nodeInfo.length > 0 ? this.nodeInfo : '拖动旋转 · 点选零件')
        .fontSize(12).fontColor(this.nodeInfo.length > 0 ? '#c9a45c' : 'rgba(232,221,201,0.5)')
        .width('100%').margin({ top: 8 }).maxLines(2)

      // 视角预设
      Scroll() {
        Row() {
          ForEach(PRESET_LABELS, (label: string, i: number) => {
            Text(label)
              .fontSize(12)
              .fontColor(this.presetIndex === i ? '#1a1713' : '#e8ddc9')
              .backgroundColor(this.presetIndex === i ? '#c9a45c' : '#2e2620')
              .borderRadius(16)
              .padding({ left: 14, right: 14, top: 7, bottom: 7 })
              .margin({ right: 8 })
              .onClick(() => {
                this.viewer.applyPreset(i);
                this.presetIndex = i;
              })
          }, (label: string) => label)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%').margin({ top: 12 })

      // 拆解
      Row() {
        Text('拆解').fontSize(12).fontColor('rgba(232,221,201,0.75)').width(40)
        Slider({ value: this.explode, min: 0, max: 100, step: 1 })
          .layoutWeight(1)
          .selectedColor('#c9a45c')
          .trackColor('#2e2620')
          .onChange((v: number) => {
            this.explode = v;
            this.viewer.setExplode(v);
          })
        Text(this.explode.toFixed(0) + '%')
          .fontSize(12).fontColor('rgba(232,221,201,0.75)').width(44).textAlign(TextAlign.End)
      }
      .width('100%').margin({ top: 12 })

      // 自动旋转 + 复位
      Row() {
        Text('自动旋转').fontSize(15).fontColor('#e8ddc9')
        Toggle({ type: ToggleType.Switch, isOn: this.autoRotate })
          .selectedColor('#c9a45c')
          .onChange((on: boolean) => {
            this.autoRotate = on;
            this.viewer.setAutoRotate(on);
          })
        Blank()
        Button('复位视角')
          .fontSize(12).fontColor('#e8ddc9')
          .backgroundColor('#2e2620').borderRadius(16)
          .height(32).padding({ left: 14, right: 14 })
          .onClick(() => {
            this.viewer.reset();
            this.explode = 0;
            this.presetIndex = -1;
            this.selectedPart = -1;
            this.nodeInfo = '';
            this.autoRotate = true;
            this.viewer.setAutoRotate(true);
            const next: boolean[] = [true, true, true, true, true, true];
            this.partVisible = next;
          })
      }
      .width('100%').margin({ top: 12 })

      // 零件列表（6 行，显隐开关 + 行点按定位）
      Column() {
        ForEach(PART_DEFS, (def: PartDef, i: number) => {
          Row() {
            Text(def.label)
              .fontSize(15)
              .fontColor(this.selectedPart === i ? '#c9a45c' : '#e8ddc9')
            Blank()
            Toggle({ type: ToggleType.Switch, isOn: this.partVisible[i] })
              .selectedColor('#c9a45c')
              .onChange((on: boolean) => {
                const next: boolean[] = this.partVisible.slice();
                next[i] = on;
                this.partVisible = next;
                this.viewer.setPartVisible(i, on);
              })
          }
          .width('100%').height(44)
          .onClick(() => {
            this.viewer.highlight(i);
            this.selectedPart = i;
            this.nodeInfo = PART_DEFS[i].label + '（列表定位）';
          })
        }, (def: PartDef) => def.name)
      }
      .width('100%').margin({ top: 16 })

      // 量测读数
      Text('加载 ' + this.loadMs.toString() + 'ms · 旋转 ' + this.fps.toString() + 'fps')
        .fontSize(12).fontColor('rgba(232,221,201,0.5)').width('100%').margin({ top: 12 })
      Text('自动场景（E1）双机实测空白：框架默认环境加载失败，无 Scene 句柄可操作节点。')
        .fontSize(12).fontColor('rgba(232,221,201,0.5)').width('100%').margin({ top: 4 })
      Text(this.infoText)
        .fontSize(10).fontColor('rgba(232,221,201,0.35)').width('100%').margin({ top: 4 })
    }
    .width('100%')
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Text('3D 查看器 P0')
            .fontSize(17).fontColor('#e8ddc9').fontWeight(FontWeight.Medium)
          Blank()
          Text(this.ready ? '自定义场景' : (this.errorText.length > 0 ? '加载失败' : '加载中'))
            .fontSize(12).fontColor('rgba(232,221,201,0.5)')
        }
        .width('100%')
        .height(56 + this.topInset)
        .padding({ left: 20, right: 20, top: this.topInset })
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            this.viewerArea()
            if (!this.failed) {
              this.controlsArea()
            }

            ForEach([1, 2, 3, 4, 5, 6], (n: number) => {
              Text('滚动填充段落 ' + n.toString() + '：验证纵向拖动归页面 Scroll，横向拖动归转台。')
                .fontSize(15).lineHeight(24).fontColor('rgba(232,221,201,0.5)')
                .width('100%').margin({ top: 12 })
            }, (n: number) => n.toString())
          }
          .width('100%')
          .constraintSize({ minHeight: '100%' })
          .justifyContent(FlexAlign.Start)
          .padding({ left: 20, right: 20, bottom: this.bottomInset + 24 })
        }
        .layoutWeight(1).width('100%').scrollBar(BarState.Auto)
      }
      .width('100%').height('100%')
    }
    .width('100%').height('100%')
    .backgroundColor('#1a1713')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAreaChange((oldArea: Area, newArea: Area) => {
      const w: number = newArea.width as number;
      const h: number = newArea.height as number;
      if (w > 0 && h > 0) {
        this.winWidthVp = w;
        this.winHeightVp = h;
      }
    })
  }
}
