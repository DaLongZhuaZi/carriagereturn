/**
 * 回车 · 3D 查看器纯逻辑（P1）
 *
 * 只放可 Node 单测的纯数据与纯函数：视角预设相机参数表、6 个顶层零件映射表、
 * 相机状态机（chip 选中态的清除规则）。不 import 任何 @kit，不碰渲染。
 * 渲染侧（TypewriterViewer.ets）以此为唯一状态来源。
 *
 * 铁律：用户可见中文名走 string.json；本文件只存键名，不存中文。
 * typebar_basket 的用户可见名为「字臂组」，内部节点英文名不改。
 */

const DEG: number = Math.PI / 180;

/** 一个视角预设：yaw/elev 为弧度，dist 为相机距离（模型本地单位）。 */
export interface ViewerPresetDef {
  /** 资源键后缀：viewer_preset_<key>。 */
  key: string;
  yaw: number;
  elev: number;
  dist: number;
}

/**
 * 6 个视角预设，参数移植自 P0 preview.html 反算值（1920s 基准）。
 * 逐台取景属 P3，P1 五台共用同一套（任务书：相机按 D3 接入）。
 */
export const VIEWER_PRESETS: ViewerPresetDef[] = [
  { key: 'front', yaw: 0 * DEG, elev: 17.6 * DEG, dist: 0.78 },
  { key: 'right_front', yaw: 40.2 * DEG, elev: 14.8 * DEG, dist: 0.74 },
  { key: 'left', yaw: -89.6 * DEG, elev: 7.0 * DEG, dist: 0.74 },
  { key: 'back', yaw: 180 * DEG, elev: 13.0 * DEG, dist: 0.75 },
  { key: 'top', yaw: 0 * DEG, elev: 83.0 * DEG, dist: 0.73 },
  { key: 'keyboard', yaw: 0 * DEG, elev: 22.5 * DEG, dist: 0.29 },
];

export function presetCount(): number {
  return VIEWER_PRESETS.length;
}

export function presetAt(index: number): ViewerPresetDef | null {
  if (index < 0 || index >= VIEWER_PRESETS.length) {
    return null;
  }
  return VIEWER_PRESETS[index];
}

/** 预设文案资源键（P1 新增 6 键之一）。 */
export function presetLabelKey(index: number): string {
  const p: ViewerPresetDef | null = presetAt(index);
  return p === null ? '' : 'viewer_preset_' + p.key;
}

/** 6 个顶层零件的映射：GLB 节点名 → 文案键（键名，不含 $r）。 */
export interface ViewerPartDef {
  node: string;
  labelKey: string;
  descKey: string;
  /** preview.html PART_DEFINITIONS.explodeDir（模型本地坐标，单位与场景一致）。 */
  explodeX: number;
  explodeY: number;
  explodeZ: number;
  /** GLB 离线量测的包围盒中心／半径（1920s 基准；P3 逐台调）。 */
  centerX: number;
  centerY: number;
  centerZ: number;
  radius: number;
}

export const VIEWER_PARTS: ViewerPartDef[] = [
  {
    node: 'body_frame', labelKey: 'viewer_part_body_frame', descKey: 'viewer_part_body_frame_desc',
    explodeX: 0, explodeY: -0.02, explodeZ: 0.01,
    centerX: 0, centerY: 0.0955, centerZ: 0.0140, radius: 0.1683,
  },
  {
    node: 'top_cover', labelKey: 'viewer_part_top_cover', descKey: 'viewer_part_top_cover_desc',
    explodeX: 0, explodeY: 0.08, explodeZ: 0.02,
    centerX: 0, centerY: 0.1991, centerZ: -0.0125, radius: 0.1740,
  },
  {
    node: 'typebar_basket', labelKey: 'viewer_part_typebar_basket',
    descKey: 'viewer_part_typebar_basket_desc',
    explodeX: 0, explodeY: 0.03, explodeZ: 0.07,
    centerX: 0, centerY: 0.1541, centerZ: -0.0238, radius: 0.0785,
  },
  {
    node: 'carriage_platen', labelKey: 'viewer_part_carriage_platen',
    descKey: 'viewer_part_carriage_platen_desc',
    explodeX: 0, explodeY: 0.06, explodeZ: -0.08,
    centerX: 0, centerY: 0.1292, centerZ: -0.0682, radius: 0.2075,
  },
  {
    node: 'keyboard', labelKey: 'viewer_part_keyboard', descKey: 'viewer_part_keyboard_desc',
    explodeX: 0, explodeY: -0.01, explodeZ: 0.09,
    centerX: 0, centerY: 0.0044, centerZ: 0.0762, radius: 0.0935,
  },
  {
    node: 'paper_sheet', labelKey: 'viewer_part_paper_sheet', descKey: 'viewer_part_paper_sheet_desc',
    explodeX: 0, explodeY: 0.11, explodeZ: -0.06,
    centerX: 0, centerY: 0.2769, centerZ: -0.0968, radius: 0.1040,
  },
];

export function partCount(): number {
  return VIEWER_PARTS.length;
}

export function partByNode(node: string): ViewerPartDef | null {
  for (let i = 0; i < VIEWER_PARTS.length; i++) {
    if (VIEWER_PARTS[i].node === node) {
      return VIEWER_PARTS[i];
    }
  }
  return null;
}

export function partIndexOfNode(node: string): number {
  for (let i = 0; i < VIEWER_PARTS.length; i++) {
    if (VIEWER_PARTS[i].node === node) {
      return i;
    }
  }
  return -1;
}

// ---- 相机状态机（D11：任何手动拖动/行点按清 chip；复位清全部）----

export const DEFAULT_YAW: number = 0;
export const DEFAULT_ELEV: number = 12 * DEG;
export const DEFAULT_DIST: number = 0.82;
export const MIN_DIST: number = 0.24;
export const MAX_DIST: number = 1.60;
export const MAX_ELEV: number = 35 * DEG;
/** 横向拖动灵敏度：每 vp 的 yaw 弧度（P0 实测值）。 */
export const ORBIT_YAW_PER_VP: number = 0.010;
/** 双指纵向拖动灵敏度：每 vp 的俯仰弧度（P0 实测值）。 */
export const ORBIT_ELEV_PER_VP: number = 0.006;

/** 相机状态：yaw/elev 弧度、dist 距离、chipIndex 当前选中的预设（-1 无）。 */
export interface CameraRigState {
  yaw: number;
  elev: number;
  dist: number;
  chipIndex: number;
}

export function defaultRig(): CameraRigState {
  return { yaw: DEFAULT_YAW, elev: DEFAULT_ELEV, dist: DEFAULT_DIST, chipIndex: -1 };
}

/** 应用预设：相机位姿取表，chip 选中该预设。非法索引原样返回。 */
export function rigApplyPreset(state: CameraRigState, index: number): CameraRigState {
  const p: ViewerPresetDef | null = presetAt(index);
  if (p === null) {
    return state;
  }
  return { yaw: p.yaw, elev: p.elev, dist: p.dist, chipIndex: index };
}

/** 横向拖动转台：yaw 累加，清除 chip 选中态（D11）。 */
export function rigOrbit(state: CameraRigState, dxVp: number): CameraRigState {
  return {
    yaw: state.yaw + dxVp * ORBIT_YAW_PER_VP,
    elev: state.elev,
    dist: state.dist,
    chipIndex: -1,
  };
}

/** 双指纵向拖动俯仰：限幅 ±MAX_ELEV，清除 chip 选中态。 */
export function rigPitch(state: CameraRigState, dyVp: number): CameraRigState {
  let e: number = state.elev - dyVp * ORBIT_ELEV_PER_VP;
  if (e > MAX_ELEV) {
    e = MAX_ELEV;
  }
  if (e < -MAX_ELEV) {
    e = -MAX_ELEV;
  }
  return { yaw: state.yaw, elev: e, dist: state.dist, chipIndex: -1 };
}

/** 双指捏合缩放：dist 反比于 ratio 并限幅，清除 chip 选中态。 */
export function rigZoom(state: CameraRigState, ratio: number): CameraRigState {
  if (!(ratio > 0) || !Number.isFinite(ratio)) {
    return state;
  }
  let d: number = state.dist / ratio;
  if (d < MIN_DIST) {
    d = MIN_DIST;
  }
  if (d > MAX_DIST) {
    d = MAX_DIST;
  }
  return { yaw: state.yaw, elev: state.elev, dist: d, chipIndex: -1 };
}

/** 复位：视角回到默认、chip 清空。P2 起复位语义为「视角＋爆炸＋高亮」，爆炸与高亮
 *  在 ViewerInteraction 侧清空，见 interactionReset。 */
export function rigReset(_state: CameraRigState): CameraRigState {
  return defaultRig();
}

// ---- P2：爆炸（D6）----

/** 爆炸滑杆上限（0＝整机，100＝全散）。 */
export const EXPLODE_MAX: number = 100;

/** 三维位移（模型本地坐标）。 */
export interface Vec3Like {
  x: number;
  y: number;
  z: number;
}

/** 滑杆 0–100 → 0–1；NaN／越界钳制。 */
export function explodeAmount(percent: number): number {
  if (!Number.isFinite(percent)) {
    return 0;
  }
  if (percent <= 0) {
    return 0;
  }
  if (percent >= EXPLODE_MAX) {
    return 1;
  }
  return percent / EXPLODE_MAX;
}

/** 部件爆炸位移＝explodeDir × amount；非法索引返回零位移。 */
export function partExplodeOffset(index: number, amount: number): Vec3Like {
  const def: ViewerPartDef | null = partAt(index);
  if (def === null) {
    return { x: 0, y: 0, z: 0 };
  }
  const t: number = explodeAmount(amount * EXPLODE_MAX);
  return { x: def.explodeX * t, y: def.explodeY * t, z: def.explodeZ * t };
}

/** 按节点名查爆炸位移；未知节点返回零位移。 */
export function nodeExplodeOffset(node: string, amount: number): Vec3Like {
  return partExplodeOffset(partIndexOfNode(node), amount);
}

function partAt(index: number): ViewerPartDef | null {
  if (index < 0 || index >= VIEWER_PARTS.length) {
    return null;
  }
  return VIEWER_PARTS[index];
}

// ---- P2：点选高亮框住（D7）----

/** 高亮相机距离＝部件半径 × 该系数（P0 实测值）。 */
export const HIGHLIGHT_RADIUS_FACTOR: number = 3.2;
/** 缩放脉冲幅度：1.0 → 1.03 → 1.0（节点 transform，不碰材质）。 */
export const HIGHLIGHT_PULSE_SCALE: number = 0.03;
/** 缩放脉冲时长（两轮，P0 实测）。 */
export const HIGHLIGHT_PULSE_MS: number = 480;

/** 高亮框住参数：目标点（含当前爆炸位移）与相机距离。 */
export interface PartFocus {
  targetX: number;
  targetY: number;
  targetZ: number;
  dist: number;
}

/**
 * 高亮某部件时的相机目标与距离。
 * amount 为爆炸量（0–1）：部件被炸开后目标点随之平移，避免相机框住空位。
 */
export function partFocus(index: number, amount: number): PartFocus | null {
  const def: ViewerPartDef | null = partAt(index);
  if (def === null) {
    return null;
  }
  const t: number = explodeAmount(amount * EXPLODE_MAX);
  const d: number = def.radius * HIGHLIGHT_RADIUS_FACTOR;
  return {
    targetX: def.centerX + def.explodeX * t,
    targetY: def.centerY + def.explodeY * t,
    targetZ: def.centerZ + def.explodeZ * t,
    dist: d < MIN_DIST ? MIN_DIST : d,
  };
}

// ---- P2：点选/爆炸交互状态机（纯逻辑，可单测）----

/** 交互状态：爆炸百分比 + 当前选中部件（-1 无）。 */
export interface ViewerInteraction {
  explodePercent: number;
  selectedPart: number;
}

export function defaultInteraction(): ViewerInteraction {
  return { explodePercent: 0, selectedPart: -1 };
}

/** 设爆炸值：0–100 钳制，不改选中态。 */
export function interactionSetExplode(state: ViewerInteraction, percent: number): ViewerInteraction {
  let p: number = percent;
  if (!Number.isFinite(p)) {
    p = 0;
  }
  if (p < 0) {
    p = 0;
  }
  if (p > EXPLODE_MAX) {
    p = EXPLODE_MAX;
  }
  return { explodePercent: p, selectedPart: state.selectedPart };
}

/** 选中部件：合法索引才生效，否则清除选中。 */
export function interactionSelectPart(state: ViewerInteraction, index: number): ViewerInteraction {
  const valid: boolean = index >= 0 && index < VIEWER_PARTS.length;
  return { explodePercent: state.explodePercent, selectedPart: valid ? index : -1 };
}

/** 点空白处：只清选中，不动爆炸。 */
export function interactionClearPick(state: ViewerInteraction): ViewerInteraction {
  return { explodePercent: state.explodePercent, selectedPart: -1 };
}

/** 复位：爆炸归零、选中清空（视角由 rigReset 负责）。 */
export function interactionReset(_state: ViewerInteraction): ViewerInteraction {
  return defaultInteraction();
}
