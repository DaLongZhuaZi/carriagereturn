/**
 * 回车 · 收藏详情页 3D 查看器（P1/P2）
 *
 * 主链：ArkGraphics 3D 自定义场景（P0 定稿）。Component3D 渲染当前机型 GLB，
 * 自带相机、暖光、加载态、8 秒超时与失败静默回落 side.jpg。
 *
 * 职责边界：
 * - 本组件负责 hero 区（渲染 + 手势 + 加载/回落 + P2 点选/爆炸/显隐执行）；
 *   视角 chip、复位、自动旋转、拆解 Slider、零件 List 的 UI 在宿主页 CollectionDetailPage，
 *   通过 ViewerController 驱动。
 * - 相机位姿与交互状态的唯一纯逻辑来源是 model/ViewerCore（可 Node 单测）。
 * - 高亮走节点级三件套（缩放脉冲＋相机框住＋信息条），不改材质 emissive。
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
  RaycastResult,
  RaycastParameters,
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
  modelForKind,
  ViewerModelDef,
  ViewerInteraction,
  defaultInteraction,
  interactionSetExplode,
  interactionSelectPart,
  interactionClearPick,
  interactionReset,
  partFocus,
  partExplodeOffset,
  partIndexOfNode,
  Vec3Like,
  PartFocus,
  VIEWER_PARTS,
  HIGHLIGHT_PULSE_MS,
  HIGHLIGHT_PULSE_SCALE,
} from '../model/ViewerCore';

const DOMAIN: number = 0x0000;
const TAG: string = 'TypewriterViewer';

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
  /** 点选命中：部件索引（0–5）。 */
  onPick: (index: number) => void;
  /** 点空白或复位：清除高亮。 */
  onClearPick: () => void;
}

/** 部件原始位置（爆炸位移以它为基准，模型本地坐标）。 */
interface SavedPosition {
  index: number;
  x: number;
  y: number;
  z: number;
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

  /** P3：当前机型取景表（默认距离、最近距离、零件包围盒）。 */
  private model: ViewerModelDef = modelForKind('1920s-upright');
  private rig: CameraRigState = defaultRig(this.model);
  /** P2：爆炸百分比 + 选中部件（纯逻辑状态机的镜像）。 */
  private inter: ViewerInteraction = defaultInteraction();
  /** 6 个顶层部件节点（按 VIEWER_PARTS 顺序；缺失为 null）。 */
  private partNodes: Array<Node | null> = [];
  private savedPos: SavedPosition[] = [];
  /** 当前相机目标点（默认模型中心；高亮时移到部件中心）。 */
  private target: Vec3 = { x: this.model.targetX, y: this.model.targetY, z: this.model.targetZ };
  private pulseTimer: number = -1;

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

  async load(kind: string, uri: ResourceStr, cb: ViewerCallbacks): Promise<void> {
    this.cb = cb;
    this.model = modelForKind(kind);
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
      loaded.environment.indirectDiffuseFactor = { x: 0.68, y: 0.65, z: 0.59, w: 1.0 };
      loaded.environment.indirectSpecularFactor = { x: 0.32, y: 0.31, z: 0.29, w: 1.0 };

      // 暖光四灯（P0 三灯 + P3 左后补光；左侧/背面预设下暗机身不死黑）。
      await this.createLight(rf, 'DetailKey', 0.45, 2.15, 1.25, 1.0, 0.957, 0.886, 3.0);
      await this.createLight(rf, 'DetailFill', -1.15, 1.05, 0.85, 0.96, 0.94, 0.90, 2.6);
      await this.createLight(rf, 'DetailRim', 0.15, 1.35, -1.50, 1.0, 0.95, 0.87, 1.8);
      await this.createLight(rf, 'DetailLeft', -1.50, 1.00, -1.20, 1.0, 0.95, 0.90, 2.2);

      this.captureParts(root);

      this.rig = defaultRig(this.model);
      this.inter = defaultInteraction();
      this.target = { x: this.model.targetX, y: this.model.targetY, z: this.model.targetZ };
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
    light.rotation = lookAtQuat(pos,
      { x: this.model.targetX, y: this.model.targetY, z: this.model.targetZ },
      { x: 0, y: 1, z: 0 });
  }

  private applyCamera(): void {
    if (this.camera === null || this.scene === null) {
      return;
    }
    const ce: number = Math.cos(this.rig.elev);
    const eye: Vec3 = {
      x: this.target.x + this.rig.dist * ce * Math.sin(this.rig.yaw),
      y: this.target.y + this.rig.dist * Math.sin(this.rig.elev),
      z: this.target.z + this.rig.dist * ce * Math.cos(this.rig.yaw),
    };
    this.camera.position = eye;
    this.camera.rotation = lookAtQuat(eye, this.target, { x: 0, y: 1, z: 0 });
    this.scene.renderFrame();
  }

  /** 按名深度查找节点（6 个顶层部件按名字取，不依赖路径前缀）。 */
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

  /** 记录 6 个顶层部件节点与原始位置；缺失节点记 null（不阻断加载）。 */
  private captureParts(root: Node | null): void {
    this.partNodes = [];
    this.savedPos = [];
    const found: string[] = [];
    for (let i = 0; i < VIEWER_PARTS.length; i++) {
      const nodeName: string = VIEWER_PARTS[i].node;
      const node: Node | null = this.findNodeByName(root, nodeName);
      if (node === null) {
        found.push(nodeName + '=MISSING');
        this.partNodes.push(null);
        continue;
      }
      this.partNodes.push(node);
      this.savedPos.push({ index: i, x: node.position.x, y: node.position.y, z: node.position.z });
      found.push(nodeName + '=' + node.path);
    }
    hilog.info(DOMAIN, TAG, 'parts: %{public}s', found.join(' | '));
  }

  private savedFor(index: number): SavedPosition | null {
    for (let i = 0; i < this.savedPos.length; i++) {
      if (this.savedPos[i].index === index) {
        return this.savedPos[i];
      }
    }
    return null;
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
    this.commit(rigZoom(this.rig, this.model, ratio));
  }

  applyPreset(index: number): void {
    if (!this.isReady()) {
      return;
    }
    hilog.info(DOMAIN, TAG, 'preset index=%{public}s', index.toString());
    const hadPick: boolean = this.inter.selectedPart >= 0;
    this.clearHighlightOnly();
    this.target = { x: this.model.targetX, y: this.model.targetY, z: this.model.targetZ };
    this.commit(rigApplyPreset(this.rig, this.model, index));
    if (hadPick && this.cb !== null) {
      this.cb.onClearPick();
    }
    // 选中预设即停转台，否则自动旋转下一帧就把视角带离预设、chip 立即失效。
    this.stopFrameLoop();
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
  }

  /** P2 复位：爆炸归零、高亮清除、视角回默认（D8：视角＋爆炸＋高亮全复位）。 */
  reset(): void {
    if (!this.isReady()) {
      return;
    }
    hilog.info(DOMAIN, TAG, 'reset');
    this.setExplode(0);
    this.clearHighlightOnly();
    this.inter = interactionReset(this.inter);
    this.target = { x: this.model.targetX, y: this.model.targetY, z: this.model.targetZ };
    this.commit(rigReset(this.model));
    this.stopFrameLoop();
    this.scheduleResume();
    if (this.cb !== null) {
      this.cb.onClearPick();
    }
  }

  // ---- P2：爆炸（D6）----

  /** 爆炸：node.position = base + explodeDir × amount（模型本地坐标，纯展示位移）。 */
  setExplode(percent: number): void {
    this.inter = interactionSetExplode(this.inter, percent);
    const amount: number = this.inter.explodePercent / 100;
    for (let i = 0; i < this.partNodes.length; i++) {
      const node: Node | null = this.partNodes[i];
      const base: SavedPosition | null = this.savedFor(i);
      if (node === null || base === null) {
        continue;
      }
      const off: Vec3Like = partExplodeOffset(i, amount);
      node.position = { x: base.x + off.x, y: base.y + off.y, z: base.z + off.z };
    }
    if (this.scene !== null) {
      this.scene.renderFrame();
    }
  }

  getExplodePercent(): number {
    return this.inter.explodePercent;
  }

  // ---- P2：显隐（列表 Toggle）----

  setPartVisible(index: number, visible: boolean): void {
    if (index < 0 || index >= this.partNodes.length) {
      return;
    }
    const node: Node | null = this.partNodes[index];
    if (node === null) {
      return;
    }
    node.visible = visible;
    hilog.info(DOMAIN, TAG, 'visible part=%{public}s on=%{public}s',
      VIEWER_PARTS[index].node, visible.toString());
    if (this.scene !== null) {
      this.scene.renderFrame();
    }
  }

  // ---- P2：点选（D7：raycast → 上溯 6 顶层部件）----

  /** 归一化屏幕坐标点选；命中高亮，空白清除。 */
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
      hilog.info(DOMAIN, TAG, 'raycast hit node=%{public}s path=%{public}s count=%{public}s',
        hitNode.name, hitNode.path, hits.length.toString());
      const partIndex: number = this.partIndexOf(hitNode);
      if (partIndex < 0) {
        this.clearHighlight();
        return;
      }
      this.highlight(partIndex);
      if (this.cb !== null) {
        this.cb.onPick(partIndex);
      }
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : String(e);
      hilog.error(DOMAIN, TAG, 'raycast failed: %{public}s', msg);
    }
  }

  /** 沿节点树上溯，判断命中节点属于哪个顶层部件。 */
  private partIndexOf(node: Node): number {
    let cur: Node | null = node;
    while (cur !== null) {
      const idx: number = partIndexOfNode(cur.name);
      if (idx >= 0) {
        return idx;
      }
      cur = cur.parent;
    }
    return -1;
  }

  /**
   * 高亮三件套（D7）：缩放脉冲（节点 transform，不碰材质）＋相机框住＋信息条。
   * 信息条由宿主页按 onPick 渲染。
   */
  highlight(partIndex: number): void {
    if (partIndex < 0 || partIndex >= this.partNodes.length) {
      return;
    }
    this.clearPulse();
    this.inter = interactionSelectPart(this.inter, partIndex);
    const focus: PartFocus | null = partFocus(this.model, partIndex, this.inter.explodePercent / 100);
    if (focus === null) {
      return;
    }
    // 相机框住：目标移到部件中心（含爆炸位移），距离按半径收紧；
    // P3 机位按部件固定（内部零件抬高俯角，避免键盘/纸张遮挡），偏离预设即清 chip。
    this.target = { x: focus.targetX, y: focus.targetY, z: focus.targetZ };
    this.rig = {
      yaw: focus.yaw,
      elev: focus.elev,
      dist: focus.dist,
      chipIndex: -1,
    };
    hilog.info(DOMAIN, TAG, 'highlight part=%{public}s dist=%{public}s',
      VIEWER_PARTS[partIndex].node, focus.dist.toFixed(3));
    this.applyCamera();
    // 选中部件期间不自动旋转（信息条可见，用户正在看说明，D8）。
    this.stopFrameLoop();
    if (this.cb !== null) {
      this.cb.onChipChange(-1);
    }
    const node: Node | null = this.partNodes[partIndex];
    if (node === null) {
      return;
    }
    const start: number = Date.now();
    this.pulseTimer = setInterval(() => {
      const elapsed: number = Date.now() - start;
      if (elapsed >= HIGHLIGHT_PULSE_MS) {
        node.scale = { x: 1, y: 1, z: 1 };
        this.clearPulse();
        return;
      }
      const phase: number = elapsed / HIGHLIGHT_PULSE_MS;
      const s: number = 1 + HIGHLIGHT_PULSE_SCALE * Math.abs(Math.sin(Math.PI * 2 * phase));
      node.scale = { x: s, y: s, z: s };
      if (this.scene !== null) {
        this.scene.renderFrame();
      }
    }, 16);
  }

  /** 点空白：清高亮并回到默认取景（P0 已验行为）。 */
  clearHighlight(): void {
    const hadPick: boolean = this.inter.selectedPart >= 0;
    this.clearHighlightOnly();
    this.target = { x: this.model.targetX, y: this.model.targetY, z: this.model.targetZ };
    this.rig = {
      yaw: this.rig.yaw,
      elev: this.rig.elev,
      dist: this.model.defaultDist,
      chipIndex: -1,
    };
    this.applyCamera();
    if (this.cb !== null) {
      this.cb.onChipChange(-1);
      if (hadPick) {
        this.cb.onClearPick();
      }
    }
    this.scheduleResume();
  }

  private clearHighlightOnly(): void {
    this.clearPulse();
    const prev: number = this.inter.selectedPart;
    this.inter = interactionClearPick(this.inter);
    if (prev >= 0 && prev < this.partNodes.length) {
      const node: Node | null = this.partNodes[prev];
      if (node !== null) {
        node.scale = { x: 1, y: 1, z: 1 };
      }
    }
  }

  private clearPulse(): void {
    if (this.pulseTimer >= 0) {
      clearInterval(this.pulseTimer);
      this.pulseTimer = -1;
    }
  }

  setAutoRotate(enabled: boolean): void {
    this.autoRotateEnabled = enabled;
    if (enabled) {
      // D8：信息条可见（选中部件）时不恢复自动旋转。
      if (this.viewportVisible && this.inter.selectedPart < 0) {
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
    } else if (this.autoRotateEnabled && this.inter.selectedPart < 0) {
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

  /** 停止 3 秒后恢复自动旋转（仅当 Toggle 开、可见、无预设、无选中部件）。 */
  private scheduleResume(): void {
    if (!this.autoRotateEnabled || !this.viewportVisible ||
      this.rig.chipIndex >= 0 || this.inter.selectedPart >= 0) {
      return;
    }
    if (this.resumeTimer >= 0) {
      clearTimeout(this.resumeTimer);
    }
    this.resumeTimer = setTimeout(() => {
      this.resumeTimer = -1;
      if (this.autoRotateEnabled && this.viewportVisible &&
        this.rig.chipIndex < 0 && this.inter.selectedPart < 0) {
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
    this.cb = null;
    this.partNodes = [];
    this.savedPos = [];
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
  /** P2 点选命中／清除（宿主页据此更新信息条）。 */
  onPick: (index: number) => void = (_index: number): void => {};
  onClearPick: () => void = (): void => {};

  @State sceneOpt: SceneOptions | null = null;
  @State ready: boolean = false;
  @State failed: boolean = false;
  @State renderW: number = 0;
  @State renderH: number = 0;
  @State density: number = 1;
  /** 点选归一化用的实际布局尺寸（vp）。 */
  @State areaW: number = 0;
  @State areaH: number = 0;

  private lastPinchScale: number = 1;
  private lastPanX: number = 0;
  private lastPanY: number = 0;
  /** 拖动/捏合一旦发生就抑制本次点选，避免拖完又误触 raycast（P0 实发缺陷）。 */
  private gestureMoved: boolean = false;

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

  /** P3/N6：像素比上限 3.0（原 2.0 在手机 density=3 上偏软；按效果优先上调，
   *  渲染尺寸仍只有 hero 区大小，P3 实测帧率不受影响）。 */
  private updateRenderSize(): void {
    const scale: number = this.density > 3.0 ? 3.0 : this.density;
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
      onPick: (index: number): void => {
        this.onPick(index);
      },
      onClearPick: (): void => {
        this.onClearPick();
      },
    };
    this.controller.load(this.machineKind, MODEL_RES[this.machineKind], cb);
  }

  private onTouchStart(): void {
    this.gestureMoved = false;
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
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w: number = newArea.width as number;
      const h: number = newArea.height as number;
      if (w > 0 && h > 0) {
        this.areaW = w;
        this.areaH = h;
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
            this.controller.orbit(dx);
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
            this.controller.zoomBy(ratio);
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
            this.controller.pitch(dy);
          }),
        TapGesture({ count: 1 })
          .onAction((e: GestureEvent) => {
            if (this.gestureMoved) {
              hilog.info(DOMAIN, TAG, 'tap suppressed after drag');
              return;
            }
            if (e.fingerList.length === 0 || this.areaW <= 0 || this.areaH <= 0) {
              return;
            }
            const nx: number = e.fingerList[0].localX / this.areaW;
            const ny: number = e.fingerList[0].localY / this.areaH;
            hilog.info(DOMAIN, TAG, 'tap norm=%{public}s,%{public}s',
              nx.toFixed(3), ny.toFixed(3));
            this.controller.pick(nx, ny);
          })
      )
    )
  }
}
