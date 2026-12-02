/**
 * 回车 · 收藏详情页 3D 查看器（P1）
 *
 * 主链：ArkGraphics 3D 自定义场景（P0 定稿）。Component3D 渲染当前机型 GLB，
 * 自带相机、暖光、加载态、8 秒超时与失败静默回落 side.jpg。
 *
 * 职责边界：
 * - 本组件只负责 hero 区（渲染 + 手势 + 加载/回落）；视角 chip、复位、自动旋转
 *   的 UI 在宿主页 CollectionDetailPage，通过 ViewerController 驱动。
 * - 相机位姿的唯一状态来源是 model/ViewerCore 的 CameraRigState（纯逻辑、可单测）。
 * - P1 不含拆解/点选/零件列表（P2）。
 */

import {
  Scene,
  SceneResourceFactory,
  Camera,
  Light,
  LightType,
  Node,
  Vec3,
  Quaternion,
  EnvironmentBackgroundType,
} from '@kit.ArkGraphics3D';
import { displaySync } from '@kit.ArkGraphics2D';
import { display } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CameraRigState,
  defaultRig,
  rigApplyPreset,
  rigOrbit,
  rigPitch,
  rigZoom,
  rigReset,
} from '../model/ViewerCore';

const DOMAIN: number = 0x0000;
const TAG: string = 'TypewriterViewer';

/** 模型整体取景目标（P0 GLB 离线量测，1920s 基准；P3 逐台调）。 */
const DEFAULT_TARGET: Vec3 = { x: 0, y: 0.146, z: 0.010 };

/** D3：加载超时按失败处理。 */
const LOAD_TIMEOUT_MS: number = 8000;

/**
 * 机型 → GLB 资源。必须用字面量 $rawfile：拼接路径传给 Scene.load 时
 * 资源 id 为 0，场景会「加载成功但空」（实测 2026-12-03，root 只有自建相机/灯）。
 */
const MODEL_RES: Record<string, Resource> = {
  '1920s-upright': $rawfile('3d/1920s-upright.glb'),
  '1930s-portable': $rawfile('3d/1930s-portable.glb'),
  '1950s-streamlined': $rawfile('3d/1950s-streamlined.glb'),
  '1960s-electric': $rawfile('3d/1960s-electric.glb'),
  '2020s-modern': $rawfile('3d/2020s-modern.glb'),
};

export interface ViewerCallbacks {
  onReady: (loadMs: number) => void;
  onError: (msg: string) => void;
  onChipChange: (index: number) => void;
  onFps: (fps: number) => void;
}

function normalize(v: Vec3): Vec3 {
  const len: number = Math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
  if (len < 1e-9) {
    return { x: 0, y: 0, z: 0 };
  }
  return { x: v.x / len, y: v.y / len, z: v.z / len };
}

function cross(a: Vec3, b: Vec3): Vec3 {
  return {
    x: a.y * b.z - a.z * b.y,
    y: a.z * b.x - a.x * b.z,
    z: a.x * b.y - a.y * b.x,
  };
}

function sub(a: Vec3, b: Vec3): Vec3 {
  return { x: a.x - b.x, y: a.y - b.y, z: a.z - b.z };
}

/** 由相机位置与目标点求四元数（相机本地 -Z 指向目标，+Y 向上）。 */
function lookAtQuat(eye: Vec3, center: Vec3, up: Vec3): Quaternion {
  const zAxis: Vec3 = normalize(sub(eye, center));
  const xAxis: Vec3 = normalize(cross(up, zAxis));
  const yAxis: Vec3 = cross(zAxis, xAxis);
  const m00: number = xAxis.x;
  const m01: number = yAxis.x;
  const m02: number = zAxis.x;
  const m10: number = xAxis.y;
  const m11: number = yAxis.y;
  const m12: number = zAxis.y;
  const m20: number = xAxis.z;
  const m21: number = yAxis.z;
  const m22: number = zAxis.z;
  const trace: number = m00 + m11 + m22;
  let x: number = 0;
  let y: number = 0;
  let z: number = 0;
  let w: number = 1;
  if (trace > 0) {
    const s: number = Math.sqrt(trace + 1.0) * 2;
    w = 0.25 * s;
    x = (m21 - m12) / s;
    y = (m02 - m20) / s;
    z = (m10 - m01) / s;
  } else if (m00 > m11 && m00 > m22) {
    const s: number = Math.sqrt(1.0 + m00 - m11 - m22) * 2;
    w = (m21 - m12) / s;
    x = 0.25 * s;
    y = (m01 + m10) / s;
    z = (m02 + m20) / s;
  } else if (m11 > m22) {
    const s: number = Math.sqrt(1.0 + m11 - m00 - m22) * 2;
    w = (m02 - m20) / s;
    x = (m01 + m10) / s;
    y = 0.25 * s;
    z = (m12 + m21) / s;
  } else {
    const s: number = Math.sqrt(1.0 + m22 - m00 - m11) * 2;
    w = (m10 - m01) / s;
    x = (m02 + m20) / s;
    y = (m12 + m21) / s;
    z = 0.25 * s;
  }
  return { x: x, y: y, z: z, w: w };
}

/** 给 Promise 套超时（D3：加载挂起按失败处理）。 */
function withTimeout<T>(p: Promise<T>, ms: number): Promise<T> {
  return new Promise<T>((resolve: (v: T) => void, reject: (e: Error) => void) => {
    let settled: boolean = false;
    const timer: number = setTimeout(() => {
      if (!settled) {
        settled = true;
        reject(new Error('load timeout after ' + ms.toString() + 'ms'));
      }
    }, ms);
    p.then((v: T) => {
      if (!settled) {
        settled = true;
        clearTimeout(timer);
        resolve(v);
      }
    }).catch((e: Error) => {
      if (!settled) {
        settled = true;
        clearTimeout(timer);
        reject(e);
      }
    });
  });
}

/**
 * 场景控制器：加载、相机、三灯、自动旋转、手势状态。
 * 宿主页持有一个实例并传给 TypewriterViewer；未就绪时所有操作安全 no-op。
 */
export class ViewerController {
  private scene: Scene | null = null;
  private camera: Camera | null = null;
  private cb: ViewerCallbacks | null = null;

  private rig: CameraRigState = defaultRig();
  private autoRotateEnabled: boolean = true;
  private viewportVisible: boolean = true;

  private frameLoop: displaySync.DisplaySync | null = null;
  private resumeTimer: number = -1;
  private lastFrameNs: number = 0;
  private fpsFrames: number = 0;
  private fpsWindowStartNs: number = 0;

  getScene(): Scene | null {
    return this.scene;
  }

  isReady(): boolean {
    return this.scene !== null && this.camera !== null;
  }

  async load(uri: ResourceStr, cb: ViewerCallbacks): Promise<void> {
    this.cb = cb;
    const t0: number = Date.now();
    try {
      const loaded: Scene = await withTimeout<Scene>(Scene.load(uri), LOAD_TIMEOUT_MS);
      this.scene = loaded;
      const root: Node | null = loaded.root;
      const rootName: string = root === null ? 'null' : root.name;
      hilog.info(DOMAIN, TAG, 'Scene.load ok root=%{public}s children=%{public}s ms=%{public}s',
        rootName, root === null ? '-' : root.children.count().toString(), (Date.now() - t0).toString());

      const rf: SceneResourceFactory = loaded.getResourceFactory();
      const cam: Camera = await rf.createCamera({ name: 'DetailCamera' });
      cam.fov = 34 * Math.PI / 180;
      cam.nearPlane = 0.02;
      cam.farPlane = 20;
      cam.enabled = true;
      // 背景与卡片同色 #241c16（D9）。ArkGraphics 3D 的 clearColor 是线性色，
      // 直接填 sRGB 值会渲染成偏亮的 (105,92,83)；这里填 #241c16 的线性等价。
      cam.clearColor = { r: 0.0177, g: 0.0116, b: 0.0080, a: 1.0 };
      this.camera = cam;

      loaded.environment.backgroundType = EnvironmentBackgroundType.BACKGROUND_NONE;
      loaded.environment.indirectDiffuseFactor = { x: 0.42, y: 0.40, z: 0.37, w: 1.0 };
      loaded.environment.indirectSpecularFactor = { x: 0.30, y: 0.29, z: 0.27, w: 1.0 };

      // 暖光三灯（P0 实测参数：key/fill/rim；key 暖白 1.0/0.957/0.886）。
      await this.createLight(rf, 'DetailKey', 0.45, 2.15, 1.25, 1.0, 0.957, 0.886, 3.0);
      await this.createLight(rf, 'DetailFill', -1.15, 1.05, 0.85, 0.91, 0.93, 0.97, 1.2);
      await this.createLight(rf, 'DetailRim', 0.15, 1.35, -1.50, 1.0, 0.95, 0.87, 2.0);

      this.rig = defaultRig();
      this.applyCamera();
      loaded.renderFrame();
      if (this.camera !== null) {
        const cp: Vec3 = this.camera.position;
        hilog.info(DOMAIN, TAG, 'camera eye=%{public}s,%{public}s,%{public}s',
          cp.x.toFixed(3), cp.y.toFixed(3), cp.z.toFixed(3));
      }
      this.logHierarchy(loaded.root, 'after-init');
      const loadMs: number = Date.now() - t0;
      hilog.info(DOMAIN, TAG, 'load done ms=%{public}s', loadMs.toString());
      cb.onReady(loadMs);
      this.startFrameLoop();
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : String(e);
      hilog.error(DOMAIN, TAG, 'load failed, fallback to side.jpg: %{public}s', msg);
      this.scene = null;
      this.camera = null;
      cb.onError(msg);
    }
  }

  private async createLight(rf: SceneResourceFactory, name: string,
    px: number, py: number, pz: number,
    r: number, g: number, b: number, intensity: number): Promise<void> {
    const light: Light = await rf.createLight({ name: name }, LightType.DIRECTIONAL);
    light.enabled = true;
    light.color = { r: r, g: g, b: b, a: 1.0 };
    light.intensity = intensity;
    light.shadowEnabled = false;
    const pos: Vec3 = { x: px, y: py, z: pz };
    light.position = pos;
    light.rotation = lookAtQuat(pos, DEFAULT_TARGET, { x: 0, y: 1, z: 0 });
  }

  private applyCamera(): void {
    if (this.camera === null || this.scene === null) {
      return;
    }
    const ce: number = Math.cos(this.rig.elev);
    const eye: Vec3 = {
      x: DEFAULT_TARGET.x + this.rig.dist * ce * Math.sin(this.rig.yaw),
      y: DEFAULT_TARGET.y + this.rig.dist * Math.sin(this.rig.elev),
      z: DEFAULT_TARGET.z + this.rig.dist * ce * Math.cos(this.rig.yaw),
    };
    this.camera.position = eye;
    this.camera.rotation = lookAtQuat(eye, DEFAULT_TARGET, { x: 0, y: 1, z: 0 });
    this.scene.renderFrame();
  }

  private logHierarchy(root: Node | null, when: string): void {
    if (root === null) {
      hilog.info(DOMAIN, TAG, 'hier %{public}s root=null', when);
      return;
    }
    const n: number = root.children.count();
    const names: string[] = [];
    for (let i = 0; i < n && i < 12; i++) {
      const c: Node | null = root.children.get(i);
      names.push(c === null ? 'null' : c.name);
    }
    hilog.info(DOMAIN, TAG, 'hier %{public}s root=%{public}s children=%{public}s [%{public}s]',
      when, root.name, n.toString(), names.join(','));
  }

  /** 相机状态变化后统一：应用相机并同步 chip 选中态。 */
  private commit(next: CameraRigState): void {
    const prevChip: number = this.rig.chipIndex;
    this.rig = next;
    this.applyCamera();
    if (prevChip !== this.rig.chipIndex && this.cb !== null) {
      this.cb.onChipChange(this.rig.chipIndex);
    }
  }

  orbit(dxVp: number): void {
    if (!this.isReady()) {
      return;
    }
    this.commit(rigOrbit(this.rig, dxVp));
  }

  pitch(dyVp: number): void {
    if (!this.isReady()) {
      return;
    }
    this.commit(rigPitch(this.rig, dyVp));
  }

  zoomBy(ratio: number): void {
    if (!this.isReady()) {
      return;
    }
    this.commit(rigZoom(this.rig, ratio));
  }

  applyPreset(index: number): void {
    if (!this.isReady()) {
      return;
    }
    hilog.info(DOMAIN, TAG, 'preset index=%{public}s', index.toString());
    this.commit(rigApplyPreset(this.rig, index));
    // 选中预设即停转台，否则自动旋转下一帧就把视角带离预设、chip 立即失效。
    this.stopFrameLoop();
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
  }

  reset(): void {
    if (!this.isReady()) {
      return;
    }
    hilog.info(DOMAIN, TAG, 'reset');
    this.commit(rigReset(this.rig));
    this.stopFrameLoop();
    this.scheduleResume();
  }

  setAutoRotate(enabled: boolean): void {
    this.autoRotateEnabled = enabled;
    if (enabled) {
      if (this.viewportVisible) {
        this.startFrameLoop();
      }
    } else {
      this.stopFrameLoop();
    }
  }

  /** D8：viewer 滚出可视区时暂停渲染与旋转。 */
  setViewportVisible(visible: boolean): void {
    if (this.viewportVisible === visible) {
      return;
    }
    this.viewportVisible = visible;
    if (!visible) {
      this.stopFrameLoop();
    } else if (this.autoRotateEnabled) {
      this.startFrameLoop();
    }
  }

  onUserTouchStart(): void {
    this.stopFrameLoop();
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
  }

  onUserTouchEnd(): void {
    this.scheduleResume();
  }

  /** 停止 3 秒后恢复自动旋转（仅当 Toggle 开、可见、且没有选中预设）。 */
  private scheduleResume(): void {
    if (!this.autoRotateEnabled || !this.viewportVisible || this.rig.chipIndex >= 0) {
      return;
    }
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
    }
    this.resumeTimer = setTimeout(() => {
      this.resumeTimer = -1;
      if (this.autoRotateEnabled && this.viewportVisible && this.rig.chipIndex < 0) {
        this.startFrameLoop();
      }
    }, 3000);
  }

  private startFrameLoop(): void {
    if (this.frameLoop !== null || this.scene === null) {
      return;
    }
    const ds: displaySync.DisplaySync = displaySync.create();
    ds.setExpectedFrameRateRange({ min: 30, max: 120, expected: 60 });
    ds.on('frame', (info: displaySync.IntervalInfo) => {
      this.onFrame(info.timestamp);
    });
    this.frameLoop = ds;
    this.lastFrameNs = 0;
    this.fpsFrames = 0;
    this.fpsWindowStartNs = 0;
    ds.start();
    hilog.info(DOMAIN, TAG, 'frame loop start');
  }

  private stopFrameLoop(): void {
    if (this.frameLoop !== null) {
      this.frameLoop.stop();
      this.frameLoop.off('frame');
      this.frameLoop = null;
      hilog.info(DOMAIN, TAG, 'frame loop stop');
    }
  }

  private onFrame(timestampNs: number): void {
    if (this.lastFrameNs > 0) {
      const dtNs: number = timestampNs - this.lastFrameNs;
      if (dtNs > 0 && dtNs < 500000000) {
        // 自动旋转即相机偏离预设：按 D11 清除 chip 选中态，不撒谎。
        const prevChip: number = this.rig.chipIndex;
        this.rig = {
          yaw: this.rig.yaw + 0.45 * (dtNs / 1e9),
          elev: this.rig.elev,
          dist: this.rig.dist,
          chipIndex: -1,
        };
        this.applyCamera();
        if (prevChip !== -1 && this.cb !== null) {
          this.cb.onChipChange(-1);
        }
      }
    }
    this.lastFrameNs = timestampNs;
    if (this.fpsWindowStartNs === 0) {
      this.fpsWindowStartNs = timestampNs;
    }
    this.fpsFrames += 1;
    const windowNs: number = timestampNs - this.fpsWindowStartNs;
    if (windowNs >= 1000000000) {
      const fps: number = this.fpsFrames * 1e9 / windowNs;
      hilog.info(DOMAIN, TAG, 'rotate fps=%{public}s frames=%{public}s',
        fps.toFixed(1), this.fpsFrames.toString());
      if (this.cb !== null) {
        this.cb.onFps(Math.round(fps));
      }
      this.fpsFrames = 0;
      this.fpsWindowStartNs = timestampNs;
    }
  }

  dispose(): void {
    this.stopFrameLoop();
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
    if (this.scene !== null) {
      this.scene.destroy();
      this.scene = null;
    }
    this.camera = null;
    this.cb = null;
    hilog.info(DOMAIN, TAG, 'dispose');
  }
}

@Component
export struct TypewriterViewer {
  @Prop machineKind: string = '1920s-upright';
  /** hero 高度：手机 260vp / 平板 320vp（D1，P0 定稿）。 */
  @Prop heroHeight: number = 260;
  /** 内容宽度（宿主页 widthVp - 左右 padding），用于像素比换算。 */
  @Prop contentWidth: number = 360;
  controller: ViewerController = new ViewerController();
  onReadyChange: (ready: boolean, failed: boolean) => void =
    (_ready: boolean, _failed: boolean): void => {};
  onChipChange: (index: number) => void = (_index: number): void => {};
  onFps: (fps: number) => void = (_fps: number): void => {};

  @State sceneOpt: SceneOptions | null = null;
  @State ready: boolean = false;
  @State failed: boolean = false;
  @State renderW: number = 0;
  @State renderH: number = 0;
  @State density: number = 1;

  private lastPinchScale: number = 1;
  private lastPanX: number = 0;
  private lastPanY: number = 0;

  aboutToAppear(): void {
    try {
      this.density = display.getDefaultDisplaySync().densityPixels;
    } catch (e) {
      this.density = 1;
    }
    this.updateRenderSize();
    hilog.info(DOMAIN, TAG, 'viewer appear kind=%{public}s hero=%{public}s density=%{public}s',
      this.machineKind, this.heroHeight.toFixed(1), this.density.toFixed(2));
    this.startLoad();
  }

  aboutToDisappear(): void {
    this.controller.dispose();
  }

  /** D2/N6：像素比上限 2.0。renderWidth 以 vp 计，实际像素 = vp × density。 */
  private updateRenderSize(): void {
    const scale: number = this.density > 2.0 ? 2.0 : this.density;
    const d: number = this.density > 0 ? this.density : 1;
    this.renderW = this.contentWidth * scale / d;
    this.renderH = this.heroHeight * scale / d;
  }

  private startLoad(): void {
    const cb: ViewerCallbacks = {
      onReady: (ms: number): void => {
        const s: Scene | null = this.controller.getScene();
        if (s === null) {
          this.failed = true;
          this.ready = false;
          this.onReadyChange(false, true);
          return;
        }
        this.sceneOpt = { scene: s, modelType: ModelType.SURFACE };
        this.ready = true;
        this.failed = false;
        hilog.info(DOMAIN, TAG, 'viewer ready ms=%{public}s', ms.toString());
        this.onReadyChange(true, false);
      },
      onError: (msg: string): void => {
        this.ready = false;
        this.failed = true;
        hilog.error(DOMAIN, TAG, 'viewer fallback: %{public}s', msg);
        this.onReadyChange(false, true);
      },
      onChipChange: (index: number): void => {
        this.onChipChange(index);
      },
      onFps: (fps: number): void => {
        this.onFps(fps);
      },
    };
    this.controller.load(MODEL_RES[this.machineKind], cb);
  }

  private onTouchStart(): void {
    this.controller.onUserTouchStart();
  }

  private onTouchEnd(): void {
    this.controller.onUserTouchEnd();
  }

  build() {
    Column() {
      if (this.failed) {
        // D3：加载失败静默回落 side.jpg；与模型绑定的控件由宿主页一并隐藏。
        Image($rawfile('machine/' + this.machineKind + '-side.jpg'))
          .width('100%').height('100%')
          .objectFit(ImageFit.Cover)
          .borderRadius(12)
      } else if (this.ready && this.sceneOpt !== null) {
        Component3D(this.sceneOpt)
          .width('100%').height('100%')
          // 自定义场景无内置手势；surface 不参与命中测试，纵向手势交给页面 Scroll。
          .hitTestBehavior(HitTestMode.None)
          .renderWidth(this.renderW)
          .renderHeight(this.renderH)
      } else {
        Column() {
          LoadingProgress().width(36).height(36).color('#c9a45c')
          Text($r('app.string.viewer_loading'))
            .fontSize(15).fontColor('rgba(232,221,201,0.75)')
            .margin({ top: 12 })
        }.justifyContent(FlexAlign.Center).width('100%').height('100%')
      }
    }
    .width('100%').height(this.heroHeight)
    .backgroundColor('#241c16')
    .borderRadius(12)
    .clip(true)
    .onVisibleAreaChange([0.0, 0.01], (_isVisible: boolean, _ratio: number) => {
      this.controller.setViewportVisible(_isVisible);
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
          })
          .onActionUpdate((e: GestureEvent) => {
            const dx: number = e.offsetX - this.lastPanX;
            this.lastPanX = e.offsetX;
            this.controller.orbit(dx);
          }),
        PinchGesture({ fingers: 2, distance: 5 })
          .onActionStart(() => {
            this.lastPinchScale = 1;
          })
          .onActionUpdate((e: GestureEvent) => {
            const ratio: number = e.scale / this.lastPinchScale;
            this.lastPinchScale = e.scale;
            this.controller.zoomBy(ratio);
          }),
        PanGesture({ fingers: 2, direction: PanDirection.Vertical, distance: 2 })
          .onActionStart(() => {
            this.lastPanY = 0;
          })
          .onActionUpdate((e: GestureEvent) => {
            const dy: number = e.offsetY - this.lastPanY;
            this.lastPanY = e.offsetY;
            this.controller.pitch(dy);
          })
      )
    )
  }
}
