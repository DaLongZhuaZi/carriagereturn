/**
 * 3D 查看器 P0 · 自定义场景控制器（临时，P1 开工前删除）
 *
 * 只做 P0 要回答的事：Scene.load 能否加载、相机/灯光能否手动控制、raycast 能否点选、
 * 节点显隐/爆炸是否生效、连续旋转帧率能否量测。
 * 不接业务、不复用打字页零件系统。
 */

import {
  Scene,
  SceneResourceFactory,
  Camera,
  Light,
  LightType,
  Node,
  NodeType,
  Geometry,
  Vec3,
  Quaternion,
  RaycastResult,
  RaycastParameters,
  EnvironmentBackgroundType,
} from '@kit.ArkGraphics3D';
import { displaySync } from '@kit.ArkGraphics2D';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x0000;
const TAG: string = 'ViewerP0';

export interface PartDef {
  name: string;
  label: string;
  /** preview.html PART_DEFINITIONS 的 explodeDir（模型本地坐标，单位与场景一致）。 */
  dirX: number;
  dirY: number;
  dirZ: number;
  /** 由 GLB 离线量测的世界坐标包围盒中心/半径（1920s）。 */
  centerX: number;
  centerY: number;
  centerZ: number;
  radius: number;
}

/** 6 个顶层部件：中文名按设计稿附录（typebar_basket = 字臂组）。 */
export const PART_DEFS: PartDef[] = [
  { name: 'body_frame', label: '机身', dirX: 0, dirY: -0.02, dirZ: 0.01,
    centerX: 0, centerY: 0.0955, centerZ: 0.0140, radius: 0.1683 },
  { name: 'top_cover', label: '顶盖', dirX: 0, dirY: 0.08, dirZ: 0.02,
    centerX: 0, centerY: 0.1991, centerZ: -0.0125, radius: 0.1740 },
  { name: 'typebar_basket', label: '字臂组', dirX: 0, dirY: 0.03, dirZ: 0.07,
    centerX: 0, centerY: 0.1541, centerZ: -0.0238, radius: 0.0785 },
  { name: 'carriage_platen', label: '字车滚筒', dirX: 0, dirY: 0.06, dirZ: -0.08,
    centerX: 0, centerY: 0.1292, centerZ: -0.0682, radius: 0.2075 },
  { name: 'keyboard', label: '键盘', dirX: 0, dirY: -0.01, dirZ: 0.09,
    centerX: 0, centerY: 0.0044, centerZ: 0.0762, radius: 0.0935 },
  { name: 'paper_sheet', label: '纸张', dirX: 0, dirY: 0.11, dirZ: -0.06,
    centerX: 0, centerY: 0.2769, centerZ: -0.0968, radius: 0.1040 },
];

/** 1920s 模型整体包围盒（GLB 离线量测）：中心与最大边。 */
const MODEL_CENTER: Vec3 = { x: 0, y: 0.1593, z: 0.0140 };
const MODEL_MAX_DIM: number = 0.4150;

/** preview.html：PerspectiveCamera(34°)，target (0, 0.146, 0.010)。 */
const DEFAULT_TARGET: Vec3 = { x: 0, y: 0.146, z: 0.010 };
const DEFAULT_DIST: number = 0.82;
const DEFAULT_YAW: number = 0;
const DEFAULT_ELEV: number = 12 * Math.PI / 180;
const MAX_ELEV: number = 35 * Math.PI / 180;
const MIN_DIST: number = 0.32;
const MAX_DIST: number = 1.60;

interface SavedTransform {
  partIndex: number;
  x: number;
  y: number;
  z: number;
}

export interface ViewerCallbacks {
  onReady: (loadMs: number, info: string) => void;
  onError: (msg: string) => void;
  onPick: (partIndex: number, nodePath: string) => void;
  onClearPick: () => void;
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
  // 旋转矩阵列 = xAxis / yAxis / zAxis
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

/** 把 Promise 套上超时（D3：加载挂起按失败处理）。 */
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

export class ViewerScene {
  private scene: Scene | null = null;
  private camera: Camera | null = null;
  private partNodes: Array<Node | null> = [];
  private saved: SavedTransform[] = [];
  private cb: ViewerCallbacks | null = null;

  private yaw: number = DEFAULT_YAW;
  private elev: number = DEFAULT_ELEV;
  private dist: number = DEFAULT_DIST;
  private target: Vec3 = { x: DEFAULT_TARGET.x, y: DEFAULT_TARGET.y, z: DEFAULT_TARGET.z };

  private explodeT: number = 0;
  private selected: number = -1;

  private autoRotateEnabled: boolean = true;
  private frameLoop: displaySync.DisplaySync | null = null;
  private resumeTimer: number = -1;
  private lastFrameNs: number = 0;
  private fpsFrames: number = 0;
  private fpsWindowStartNs: number = 0;
  private pulseTimer: number = -1;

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
      const loaded: Scene = await withTimeout<Scene>(Scene.load(uri), 8000);
      this.scene = loaded;
      const root: Node | null = loaded.root;
      const rootName: string = root === null ? 'null' : root.name;
      hilog.info(DOMAIN, TAG, 'Scene.load ok root=%{public}s ms=%{public}s',
        rootName, (Date.now() - t0).toString());

      const rf: SceneResourceFactory = loaded.getResourceFactory();
      const cam: Camera = await rf.createCamera({ name: 'P0Camera' });
      cam.fov = 34 * Math.PI / 180;
      cam.nearPlane = 0.02;
      cam.farPlane = 20;
      cam.enabled = true;
      cam.clearColor = { r: 0.141, g: 0.110, b: 0.086, a: 1.0 };
      this.camera = cam;

      // 环境：不画天空盒，间接光给一点底，避免背面全黑。
      loaded.environment.backgroundType = EnvironmentBackgroundType.BACKGROUND_NONE;
      loaded.environment.indirectDiffuseFactor = { x: 0.42, y: 0.40, z: 0.37, w: 1.0 };
      loaded.environment.indirectSpecularFactor = { x: 0.30, y: 0.29, z: 0.27, w: 1.0 };

      // 三灯（preview.html 的 key/fill/rim 方向）。
      await this.createLight(rf, 'P0Key', 0.45, 2.15, 1.25, 1.0, 0.957, 0.886, 3.0);
      await this.createLight(rf, 'P0Fill', -1.15, 1.05, 0.85, 0.91, 0.93, 0.97, 1.2);
      await this.createLight(rf, 'P0Rim', 0.15, 1.35, -1.50, 1.0, 0.95, 0.87, 2.0);

      // 6 个顶层部件：按名查找（不依赖路径前缀），记录原始位置。
      this.partNodes = [];
      this.saved = [];
      const foundNames: string[] = [];
      for (let i = 0; i < PART_DEFS.length; i++) {
        const def: PartDef = PART_DEFS[i];
        const node: Node | null = this.findNodeByName(root, def.name);
        if (node === null) {
          foundNames.push(def.name + '=MISSING');
          this.partNodes.push(null);
        } else {
          foundNames.push(def.name + '=' + node.path);
          this.partNodes.push(node);
          this.saved.push({ partIndex: i, x: node.position.x, y: node.position.y, z: node.position.z });
        }
      }
      hilog.info(DOMAIN, TAG, 'parts: %{public}s', foundNames.join(' | '));

      this.applyCamera();
      loaded.renderFrame();
      const loadMs: number = Date.now() - t0;
      hilog.info(DOMAIN, TAG, 'load done ms=%{public}s', loadMs.toString());
      cb.onReady(loadMs, 'root=' + rootName + ' parts=' + foundNames.join(','));
      this.startFrameLoop();
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : String(e);
      hilog.error(DOMAIN, TAG, 'load failed: %{public}s', msg);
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
    const q: Quaternion = lookAtQuat(pos, DEFAULT_TARGET, { x: 0, y: 1, z: 0 });
    light.position = pos;
    light.rotation = q;
  }

  private findNodeByName(root: Node | null, name: string): Node | null {
    if (root === null) {
      return null;
    }
    if (root.name === name) {
      return root;
    }
    const count: number = root.children.count();
    for (let i = 0; i < count; i++) {
      const child: Node | null = root.children.get(i);
      if (child !== null) {
        const hit: Node | null = this.findNodeByName(child, name);
        if (hit !== null) {
          return hit;
        }
      }
    }
    return null;
  }

  private applyCamera(): void {
    if (this.camera === null || this.scene === null) {
      return;
    }
    const ce: number = Math.cos(this.elev);
    const eye: Vec3 = {
      x: this.target.x + this.dist * ce * Math.sin(this.yaw),
      y: this.target.y + this.dist * Math.sin(this.elev),
      z: this.target.z + this.dist * ce * Math.cos(this.yaw),
    };
    this.camera.position = eye;
    this.camera.rotation = lookAtQuat(eye, this.target, { x: 0, y: 1, z: 0 });
    this.scene.renderFrame();
  }

  orbit(dxVp: number, dyVp: number): void {
    this.yaw += dxVp * 0.010;
    this.elev -= dyVp * 0.006;
    if (this.elev > MAX_ELEV) { this.elev = MAX_ELEV; }
    if (this.elev < -MAX_ELEV) { this.elev = -MAX_ELEV; }
    hilog.info(DOMAIN, TAG, 'orbit dx=%{public}s yaw=%{public}s',
      dxVp.toFixed(1), this.yaw.toFixed(3));
    this.applyCamera();
  }

  pitch(dyVp: number): void {
    this.elev -= dyVp * 0.006;
    if (this.elev > MAX_ELEV) { this.elev = MAX_ELEV; }
    if (this.elev < -MAX_ELEV) { this.elev = -MAX_ELEV; }
    hilog.info(DOMAIN, TAG, 'pitch dy=%{public}s elev=%{public}s',
      dyVp.toFixed(1), this.elev.toFixed(3));
    this.applyCamera();
  }

  zoomBy(ratio: number): void {
    if (ratio <= 0 || !Number.isFinite(ratio)) {
      return;
    }
    this.dist = this.dist / ratio;
    if (this.dist < MIN_DIST) { this.dist = MIN_DIST; }
    if (this.dist > MAX_DIST) { this.dist = MAX_DIST; }
    hilog.info(DOMAIN, TAG, 'zoom ratio=%{public}s dist=%{public}s',
      ratio.toFixed(3), this.dist.toFixed(3));
    this.applyCamera();
  }

  /** 预设：yaw/elev/dist 由 preview.html 的相机位置反算（target 固定为模型中心附近）。 */
  applyPreset(index: number): void {
    switch (index) {
      case 0: // 正面
        this.yaw = 0; this.elev = 17.6 * Math.PI / 180; this.dist = 0.78; break;
      case 1: // 右前
        this.yaw = 40.2 * Math.PI / 180; this.elev = 14.8 * Math.PI / 180; this.dist = 0.74; break;
      case 2: // 左侧
        this.yaw = -89.6 * Math.PI / 180; this.elev = 7.0 * Math.PI / 180; this.dist = 0.74; break;
      case 3: // 背面
        this.yaw = Math.PI; this.elev = 13.0 * Math.PI / 180; this.dist = 0.75; break;
      case 4: // 俯视
        this.yaw = 0; this.elev = 83.0 * Math.PI / 180; this.dist = 0.73; break;
      case 5: // 键盘
        this.yaw = 0; this.elev = 22.5 * Math.PI / 180; this.dist = 0.29; break;
      default:
        return;
    }
    this.target = { x: DEFAULT_TARGET.x, y: DEFAULT_TARGET.y, z: DEFAULT_TARGET.z };
    this.clearHighlightOnly();
    hilog.info(DOMAIN, TAG, 'preset index=%{public}s yaw=%{public}s elev=%{public}s dist=%{public}s',
      index.toString(), this.yaw.toFixed(3), this.elev.toFixed(3), this.dist.toFixed(3));
    this.applyCamera();
  }

  setExplode(percent: number): void {
    const t: number = Math.max(0, Math.min(100, percent)) / 100;
    this.explodeT = t;
    for (let i = 0; i < this.partNodes.length; i++) {
      const node: Node | null = this.partNodes[i];
      const def: PartDef = PART_DEFS[i];
      const base: SavedTransform | null = this.findSaved(i);
      if (node === null || base === null) {
        continue;
      }
      node.position = {
        x: base.x + def.dirX * t,
        y: base.y + def.dirY * t,
        z: base.z + def.dirZ * t,
      };
    }
    if (this.scene !== null) {
      this.scene.renderFrame();
    }
  }

  private findSaved(partIndex: number): SavedTransform | null {
    for (let i = 0; i < this.saved.length; i++) {
      if (this.saved[i].partIndex === partIndex) {
        return this.saved[i];
      }
    }
    return null;
  }

  setPartVisible(partIndex: number, visible: boolean): void {
    if (partIndex < 0 || partIndex >= this.partNodes.length) {
      return;
    }
    const node: Node | null = this.partNodes[partIndex];
    if (node !== null) {
      node.visible = visible;
      hilog.info(DOMAIN, TAG, 'visible part=%{public}s on=%{public}s',
        PART_DEFS[partIndex].name, visible.toString());
      if (this.scene !== null) {
        this.scene.renderFrame();
      }
    }
  }

  /** 点选：归一化屏幕坐标 → raycast → 上溯到 6 个顶层部件之一。 */
  async pick(nx: number, ny: number): Promise<void> {
    if (this.camera === null) {
      return;
    }
    const params: RaycastParameters = {};
    try {
      const hits: RaycastResult[] = await this.camera.raycast({ x: nx, y: ny }, params);
      if (hits.length === 0) {
        hilog.info(DOMAIN, TAG, 'raycast miss x=%{public}s y=%{public}s',
          nx.toFixed(3), ny.toFixed(3));
        this.clearHighlight();
        return;
      }
      const hitNode: Node = hits[0].node;
      const path: string = hitNode.path;
      hilog.info(DOMAIN, TAG, 'raycast hit node=%{public}s path=%{public}s count=%{public}s',
        hitNode.name, path, hits.length.toString());
      const partIndex: number = this.partIndexOf(hitNode);
      if (partIndex < 0) {
        this.clearHighlight();
        return;
      }
      this.highlight(partIndex);
      if (this.cb !== null) {
        this.cb.onPick(partIndex, path);
      }
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : String(e);
      hilog.error(DOMAIN, TAG, 'raycast failed: %{public}s', msg);
    }
  }

  private partIndexOf(node: Node): number {
    let cur: Node | null = node;
    while (cur !== null) {
      for (let i = 0; i < PART_DEFS.length; i++) {
        if (cur.name === PART_DEFS[i].name) {
          return i;
        }
      }
      cur = cur.parent;
    }
    return -1;
  }

  /** 高亮三件套：缩放脉冲 + 相机框住 + 信息条（材质不动）。 */
  highlight(partIndex: number): void {
    if (partIndex < 0 || partIndex >= this.partNodes.length) {
      return;
    }
    this.clearPulse();
    this.selected = partIndex;
    const def: PartDef = PART_DEFS[partIndex];
    // 相机框住：目标移到部件中心，距离按部件半径收紧。
    this.target = { x: def.centerX, y: def.centerY, z: def.centerZ };
    this.dist = Math.max(MIN_DIST, def.radius * 3.2);
    hilog.info(DOMAIN, TAG, 'highlight part=%{public}s dist=%{public}s',
      def.name, this.dist.toFixed(3));
    this.applyCamera();
    // 缩放脉冲：1.0 → 1.03 → 1.0，两轮，480ms。
    const node: Node | null = this.partNodes[partIndex];
    if (node === null) {
      return;
    }
    const start: number = Date.now();
    const duration: number = 480;
    this.pulseTimer = setInterval(() => {
      const elapsed: number = Date.now() - start;
      if (elapsed >= duration) {
        node.scale = { x: 1, y: 1, z: 1 };
        this.clearPulse();
        return;
      }
      const phase: number = elapsed / duration;
      const s: number = 1 + 0.03 * Math.abs(Math.sin(Math.PI * 2 * phase));
      node.scale = { x: s, y: s, z: s };
      if (this.scene !== null) {
        this.scene.renderFrame();
      }
    }, 16);
  }

  clearHighlight(): void {
    this.clearHighlightOnly();
    this.target = { x: DEFAULT_TARGET.x, y: DEFAULT_TARGET.y, z: DEFAULT_TARGET.z };
    this.dist = DEFAULT_DIST;
    this.applyCamera();
    if (this.cb !== null) {
      this.cb.onClearPick();
    }
  }

  private clearHighlightOnly(): void {
    this.clearPulse();
    if (this.selected >= 0 && this.selected < this.partNodes.length) {
      const node: Node | null = this.partNodes[this.selected];
      if (node !== null) {
        node.scale = { x: 1, y: 1, z: 1 };
      }
    }
    this.selected = -1;
  }

  private clearPulse(): void {
    if (this.pulseTimer >= 0) {
      clearInterval(this.pulseTimer);
      this.pulseTimer = -1;
    }
  }

  reset(): void {
    this.setExplode(0);
    for (let i = 0; i < PART_DEFS.length; i++) {
      this.setPartVisible(i, true);
    }
    this.clearHighlightOnly();
    this.yaw = DEFAULT_YAW;
    this.elev = DEFAULT_ELEV;
    this.dist = DEFAULT_DIST;
    this.target = { x: DEFAULT_TARGET.x, y: DEFAULT_TARGET.y, z: DEFAULT_TARGET.z };
    this.applyCamera();
  }

  setAutoRotate(enabled: boolean): void {
    this.autoRotateEnabled = enabled;
    if (enabled) {
      if (this.selected < 0) {
        this.startFrameLoop();
      }
    } else {
      this.stopFrameLoop();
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
    if (!this.autoRotateEnabled || this.selected >= 0) {
      return;
    }
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
    }
    this.resumeTimer = setTimeout(() => {
      this.resumeTimer = -1;
      if (this.autoRotateEnabled && this.selected < 0) {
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
        this.yaw += 0.45 * (dtNs / 1e9);
        this.applyCamera();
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
    this.clearPulse();
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
    if (this.scene !== null) {
      this.scene.destroy();
      this.scene = null;
    }
    this.camera = null;
    this.partNodes = [];
    hilog.info(DOMAIN, TAG, 'dispose');
  }
}
