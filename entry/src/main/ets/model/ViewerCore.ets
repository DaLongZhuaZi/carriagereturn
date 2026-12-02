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
}

export const VIEWER_PARTS: ViewerPartDef[] = [
  { node: 'body_frame', labelKey: 'viewer_part_body_frame', descKey: 'viewer_part_body_frame_desc' },
  { node: 'top_cover', labelKey: 'viewer_part_top_cover', descKey: 'viewer_part_top_cover_desc' },
  { node: 'typebar_basket', labelKey: 'viewer_part_typebar_basket', descKey: 'viewer_part_typebar_basket_desc' },
  { node: 'carriage_platen', labelKey: 'viewer_part_carriage_platen', descKey: 'viewer_part_carriage_platen_desc' },
  { node: 'keyboard', labelKey: 'viewer_part_keyboard', descKey: 'viewer_part_keyboard_desc' },
  { node: 'paper_sheet', labelKey: 'viewer_part_paper_sheet', descKey: 'viewer_part_paper_sheet_desc' },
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

/** 复位：视角回到默认、chip 清空（P1 无爆炸/高亮，P2 在此扩展清全部）。 */
export function rigReset(_state: CameraRigState): CameraRigState {
  return defaultRig();
}
