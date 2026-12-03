/**
 * 回车 · 3D 查看器纯逻辑（P1/P2/P3）
 *
 * 只放可 Node 单测的纯数据与纯函数：逐台相机取景表、6 个顶层零件映射表、
 * 逐台零件包围盒表、相机状态机。不 import 任何 @kit，不碰渲染。
 * 渲染侧（TypewriterViewer.ets）以此为唯一状态来源。
 *
 * 铁律：用户可见中文名走 string.json；本文件只存键名，不存中文。
 * typebar_basket 的用户可见名为「字臂组」，内部节点英文名不改。
 *
 * P3：五台模型包围盒与朝向不同，默认视角、6 预设距离、高亮框住中心/半径
 * 全部按 kind 查表（VIEWER_MODELS），不再五台共用 1920s 量测值。
 * 表内数值由 GLB 离线世界坐标 AABB 量测生成（见 REPORT 量测口径）。
 */

const DEG: number = Math.PI / 180;

/** 一个视角预设：yaw/elev 为弧度；距离按机型查表（ViewerModelDef.presetDists）。 */
export interface ViewerPresetDef {
  /** 资源键后缀：viewer_preset_<key>。 */
  key: string;
  yaw: number;
  elev: number;
}

/**
 * 6 个视角预设，朝向五台通用（GLB 根节点均无旋转，+Y 向上、正面朝 +Z）。
 * 距离不在此表：逐台见 VIEWER_MODELS[kind].presetDists。
 */
export const VIEWER_PRESETS: ViewerPresetDef[] = [
  { key: 'front', yaw: 0 * DEG, elev: 17.6 * DEG },
  { key: 'right_front', yaw: 40.2 * DEG, elev: 14.8 * DEG },
  { key: 'left', yaw: -89.6 * DEG, elev: 7.0 * DEG },
  { key: 'back', yaw: 180 * DEG, elev: 13.0 * DEG },
  { key: 'top', yaw: 0 * DEG, elev: 83.0 * DEG },
  { key: 'keyboard', yaw: 0 * DEG, elev: 22.5 * DEG },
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
  /** P3：点选框住的固定机位（俯角抬高，避免前方键盘/纸张挡住内部零件）。 */
  focusYaw: number;
  focusElev: number;
}

export const VIEWER_PARTS: ViewerPartDef[] = [
  {
    node: 'body_frame', labelKey: 'viewer_part_body_frame', descKey: 'viewer_part_body_frame_desc',
    explodeX: 0, explodeY: -0.02, explodeZ: 0.01,
    focusYaw: 0, focusElev: 12 * DEG,
  },
  {
    node: 'top_cover', labelKey: 'viewer_part_top_cover', descKey: 'viewer_part_top_cover_desc',
    explodeX: 0, explodeY: 0.08, explodeZ: 0.02,
    focusYaw: 0, focusElev: 42 * DEG,
  },
  {
    node: 'typebar_basket', labelKey: 'viewer_part_typebar_basket',
    descKey: 'viewer_part_typebar_basket_desc',
    explodeX: 0, explodeY: 0.03, explodeZ: 0.07,
    focusYaw: 0, focusElev: 44 * DEG,
  },
  {
    node: 'carriage_platen', labelKey: 'viewer_part_carriage_platen',
    descKey: 'viewer_part_carriage_platen_desc',
    explodeX: 0, explodeY: 0.06, explodeZ: -0.08,
    focusYaw: 0, focusElev: 30 * DEG,
  },
  {
    node: 'keyboard', labelKey: 'viewer_part_keyboard', descKey: 'viewer_part_keyboard_desc',
    explodeX: 0, explodeY: -0.01, explodeZ: 0.09,
    focusYaw: 0, focusElev: 22 * DEG,
  },
  {
    node: 'paper_sheet', labelKey: 'viewer_part_paper_sheet', descKey: 'viewer_part_paper_sheet_desc',
    explodeX: 0, explodeY: 0.11, explodeZ: -0.06,
    focusYaw: 0, focusElev: 30 * DEG,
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

// ---- P3：逐台取景表 ----

/** 单个零件的世界坐标包围盒中心与包围球半径（GLB 离线量测，逐台不同）。 */
export interface PartMetric {
  centerX: number;
  centerY: number;
  centerZ: number;
  radius: number;
}

/** 一台模型的取景参数：整体包围盒、默认/预设距离、6 个零件包围盒。 */
export interface ViewerModelDef {
  kind: string;
  /** 整机世界包围盒中心（默认相机目标点）。 */
  targetX: number;
  targetY: number;
  targetZ: number;
  /** 整机包围球半径（限制最近距离、高亮最小距离用）。 */
  radius: number;
  defaultDist: number;
  minDist: number;
  maxDist: number;
  /** 6 个预设的相机距离，顺序与 VIEWER_PRESETS 一致。 */
  presetDists: number[];
  /** 6 个零件包围盒，顺序与 VIEWER_PARTS 一致。 */
  parts: PartMetric[];
}

/**
 * 五台逐台取景表（P3）。
 * 量测口径：GLB 节点树世界坐标 AABB（含根节点与部件矩阵变换），
 * 零件半径＝AABB 半对角线（包围球），整机半径同理。
 * 默认距离＝按手机 hero 最窄宽高比（322.7×260）与整机竖向投影留约 84% 画幅取紧者，
 * 矮胖机型同时受手机横向约束（约 84% 宽），故五台手机端画幅接近、平板端短机型上下留白更多。
 */
export const VIEWER_MODELS: Record<string, ViewerModelDef> = {
  '1920s-upright': {
    kind: '1920s-upright',
    targetX: 0, targetY: 0.1726, targetZ: 0.014,
    radius: 0.3194, defaultDist: 0.89, minDist: 0.3833, maxDist: 1.60,
    presetDists: [0.8464, 0.8028, 0.8028, 0.8144, 0.7921, 0.5131],
    parts: [
      { centerX: 0, centerY: 0.0955, centerZ: 0.014, radius: 0.2539 }, // body_frame
      { centerX: 0, centerY: 0.1991, centerZ: -0.0125, radius: 0.1833 }, // top_cover
      { centerX: -0.0002, centerY: 0.1458, centerZ: -0.017, radius: 0.0920 }, // typebar_basket
      { centerX: 0, centerY: 0.2215, centerZ: -0.0845, radius: 0.2173 }, // carriage_platen
      { centerX: 0, centerY: 0.0496, centerZ: 0.1042, radius: 0.1603 }, // keyboard
      { centerX: 0, centerY: 0.2769, centerZ: -0.0968, radius: 0.1281 }, // paper_sheet
    ],
  },
  '1930s-portable': {
    kind: '1930s-portable',
    targetX: -0.0122, targetY: 0.1090, targetZ: 0.0000,
    radius: 0.2636, defaultDist: 0.61, minDist: 0.3500, maxDist: 1.60,
    presetDists: [0.5801, 0.5502, 0.5502, 0.5582, 0.5429, 0.4959],
    parts: [
      { centerX: 0, centerY: 0.0524, centerZ: 0.0000, radius: 0.2201 }, // body_frame
      { centerX: 0, centerY: 0.0995, centerZ: -0.0293, radius: 0.1676 }, // top_cover
      { centerX: 0, centerY: 0.0913, centerZ: -0.0371, radius: 0.1190 }, // typebar_basket
      { centerX: -0.0122, centerY: 0.1278, centerZ: -0.0865, radius: 0.1996 }, // carriage_platen
      { centerX: -0.0007, centerY: 0.0456, centerZ: 0.0726, radius: 0.1550 }, // keyboard
      { centerX: 0, centerY: 0.1662, centerZ: -0.0948, radius: 0.1315 }, // paper_sheet
    ],
  },
  '1950s-streamlined': {
    kind: '1950s-streamlined',
    targetX: -0.0109, targetY: 0.0946, targetZ: 0.0025,
    radius: 0.2786, defaultDist: 0.68, minDist: 0.3500, maxDist: 1.60,
    presetDists: [0.6467, 0.6134, 0.6134, 0.6222, 0.6052, 0.4955],
    parts: [
      { centerX: 0, centerY: 0.0482, centerZ: 0.0025, radius: 0.2317 }, // body_frame
      { centerX: 0, centerY: 0.1095, centerZ: -0.0350, radius: 0.1895 }, // top_cover
      { centerX: 0, centerY: 0.1109, centerZ: -0.0570, radius: 0.1231 }, // typebar_basket
      { centerX: -0.0109, centerY: 0.1317, centerZ: -0.1005, radius: 0.2226 }, // carriage_platen
      { centerX: 0.0007, centerY: 0.0447, centerZ: 0.0759, radius: 0.1548 }, // keyboard
      { centerX: 0, centerY: 0.1548, centerZ: -0.1007, radius: 0.1372 }, // paper_sheet
    ],
  },
  '1960s-electric': {
    kind: '1960s-electric',
    targetX: 0.0463, targetY: 0.0977, targetZ: -0.0063,
    radius: 0.2961, defaultDist: 0.75, minDist: 0.3553, maxDist: 1.60,
    presetDists: [0.7133, 0.6765, 0.6765, 0.6863, 0.6675, 0.4823],
    parts: [
      { centerX: 0.0622, centerY: 0.0500, centerZ: -0.0063, radius: 0.2706 }, // body_frame
      { centerX: 0, centerY: 0.1016, centerZ: -0.0345, radius: 0.1735 }, // top_cover
      { centerX: 0, centerY: 0.1063, centerZ: -0.0570, radius: 0.1220 }, // typebar_basket
      { centerX: -0.0005, centerY: 0.1057, centerZ: -0.0999, radius: 0.1988 }, // carriage_platen
      { centerX: 0.0001, centerY: 0.0430, centerZ: 0.0735, radius: 0.1507 }, // keyboard
      { centerX: 0, centerY: 0.1470, centerZ: -0.1096, radius: 0.1350 }, // paper_sheet
    ],
  },
  '2020s-modern': {
    kind: '2020s-modern',
    targetX: -0.0064, targetY: 0.0997, targetZ: -0.0024,
    radius: 0.2644, defaultDist: 0.62, minDist: 0.3500, maxDist: 1.60,
    presetDists: [0.5896, 0.5592, 0.5592, 0.5673, 0.5518, 0.5114],
    parts: [
      { centerX: 0, centerY: 0.0501, centerZ: -0.0011, radius: 0.2284 }, // body_frame
      { centerX: 0, centerY: 0.0985, centerZ: -0.0416, radius: 0.1791 }, // top_cover
      { centerX: 0, centerY: 0.1040, centerZ: -0.0570, radius: 0.1216 }, // typebar_basket
      { centerX: -0.0064, centerY: 0.1037, centerZ: -0.1008, radius: 0.2045 }, // carriage_platen
      { centerX: 0.0014, centerY: 0.0455, centerZ: 0.0706, radius: 0.1598 }, // keyboard
      { centerX: 0, centerY: 0.1479, centerZ: -0.1125, radius: 0.1428 }, // paper_sheet
    ],
  },
};

/** 未知机型回落 1920s（详情页只对已解锁机型开放，正常不会走到）。 */
export function modelForKind(kind: string): ViewerModelDef {
  const def: ViewerModelDef | undefined = VIEWER_MODELS[kind];
  return def === undefined ? VIEWER_MODELS['1920s-upright'] : def;
}

export function modelKinds(): string[] {
  return Object.keys(VIEWER_MODELS);
}

/** 某机型某预设的相机距离；非法索引返回默认距离。 */
export function presetDist(model: ViewerModelDef, index: number): number {
  if (index < 0 || index >= model.presetDists.length) {
    return model.defaultDist;
  }
  return model.presetDists[index];
}

export function partMetricAt(model: ViewerModelDef, index: number): PartMetric | null {
  if (index < 0 || index >= model.parts.length) {
    return null;
  }
  return model.parts[index];
}

// ---- 相机状态机（D11：任何手动拖动/行点按清 chip；复位清全部）----

export const DEFAULT_YAW: number = 0;
export const DEFAULT_ELEV: number = 12 * DEG;
export const MAX_ELEV: number = 35 * DEG;
/** 横向拖动灵敏度：每 vp 的 yaw 弧度（P0 实测值）。 */
export const ORBIT_YAW_PER_VP: number = 0.010;
/** 双指纵向拖动灵敏度：每 vp 的俯仰弧度（P0 实测值）。 */
export const ORBIT_ELEV_PER_VP: number = 0.006;
/** P3：捏合缩放阻尼（指数）。1.0 为原样跟随，越小越稳；0.6 修正「灵敏度偏高」。 */
export const ZOOM_SENSITIVITY: number = 0.6;

/** 相机状态：yaw/elev 弧度、dist 距离、chipIndex 当前选中的预设（-1 无）。 */
export interface CameraRigState {
  yaw: number;
  elev: number;
  dist: number;
  chipIndex: number;
}

export function defaultRig(model: ViewerModelDef): CameraRigState {
  return { yaw: DEFAULT_YAW, elev: DEFAULT_ELEV, dist: model.defaultDist, chipIndex: -1 };
}

/** 应用预设：相机位姿取表，chip 选中该预设。非法索引原样返回。 */
export function rigApplyPreset(state: CameraRigState, model: ViewerModelDef,
  index: number): CameraRigState {
  const p: ViewerPresetDef | null = presetAt(index);
  if (p === null) {
    return state;
  }
  return { yaw: p.yaw, elev: p.elev, dist: presetDist(model, index), chipIndex: index };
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

/** 双指捏合缩放：dist 反比于 ratio^ZOOM_SENSITIVITY 并按机型限幅，清除 chip 选中态。 */
export function rigZoom(state: CameraRigState, model: ViewerModelDef,
  ratio: number): CameraRigState {
  if (!(ratio > 0) || !Number.isFinite(ratio)) {
    return state;
  }
  let d: number = state.dist / Math.pow(ratio, ZOOM_SENSITIVITY);
  if (d < model.minDist) {
    d = model.minDist;
  }
  if (d > model.maxDist) {
    d = model.maxDist;
  }
  return { yaw: state.yaw, elev: state.elev, dist: d, chipIndex: -1 };
}

/** 复位：视角回到该机型默认、chip 清空。爆炸与高亮在 ViewerInteraction 侧清空。 */
export function rigReset(model: ViewerModelDef): CameraRigState {
  return defaultRig(model);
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

// ---- P2/P3：点选高亮框住（D7）----

/** 高亮相机距离＝部件包围球半径 × 该系数。P3 由 3.2 调到 3.4，小部件不再贴进模型。 */
export const HIGHLIGHT_RADIUS_FACTOR: number = 3.4;
/**
 * 高亮最小距离＝整机包围球半径 × 该系数。
 * 小部件（字臂组等）位于机壳内部，若只按自身半径取距，相机会穿进机身；
 * 以整机半径兜底，保证相机始终在模型外框之外（P3 修正）。
 */
export const HIGHLIGHT_MIN_MODEL_FACTOR: number = 1.5;
/** 缩放脉冲幅度：1.0 → 1.03 → 1.0（节点 transform，不碰材质）。 */
export const HIGHLIGHT_PULSE_SCALE: number = 0.03;
/** 缩放脉冲时长（两轮，P0 实测）。 */
export const HIGHLIGHT_PULSE_MS: number = 480;

/** 高亮框住参数：目标点（含当前爆炸位移）、相机距离与固定机位。 */
export interface PartFocus {
  targetX: number;
  targetY: number;
  targetZ: number;
  dist: number;
  yaw: number;
  elev: number;
}

/**
 * 高亮某部件时的相机目标与距离（逐台零件表）。
 * amount 为爆炸量（0–1）：部件被炸开后目标点随之平移，避免相机框住空位。
 */
export function partFocus(model: ViewerModelDef, index: number, amount: number): PartFocus | null {
  const def: PartMetric | null = partMetricAt(model, index);
  const part: ViewerPartDef | null = partAt(index);
  if (def === null || part === null) {
    return null;
  }
  const t: number = explodeAmount(amount * EXPLODE_MAX);
  let d: number = def.radius * HIGHLIGHT_RADIUS_FACTOR;
  const floor: number = model.radius * HIGHLIGHT_MIN_MODEL_FACTOR;
  if (d < floor) {
    d = floor;
  }
  if (d < model.minDist) {
    d = model.minDist;
  }
  return {
    targetX: def.centerX + part.explodeX * t,
    targetY: def.centerY + part.explodeY * t,
    targetZ: def.centerZ + part.explodeZ * t,
    dist: d,
    yaw: part.focusYaw,
    elev: part.focusElev,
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
