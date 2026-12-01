/**
 * 第 27 批（23 号稿批 4／§5.4／R-m24）：标准件变体登记（10 件 × 5 机型的数据源；2020s 批 74 加入）。
 *
 * 口径：变体只换 token 不换几何（§3.1）——换帽形不改帽心、换字篮档不改 Pw、换旋钮面不改任何动画量。
 * 本批登记 10 件（含设计稿 §3.2 第 10 件色带条；与 §3 的 9 件差异按冻结事项第 5 条如实记）。
 *
 * 2026-12-01 零件可用权与机型解锁对应批（customize/parts-unlock-map）：
 *  - 补齐 2020s-modern 的全部件缺省。此前 defaults 只登记四台老机，defaultVariant 对 2020s
 *    回落 values[0]，于是「机身配色」在 2020s 上显示成 1920s-black（本次盘点的直接原因）。
 *  - body-panel 新增 2020s-mint（现代机薄荷绿机身，与 MachineCatalog tier base #adc4b8 同源）。
 *  - 新增 available：**零件可用权按机型定**。变体值若以别的机型命名（＝该机专属涂装），只对该机可用；
 *    本机之外的涂装对该机不可用。机器永久全开（第 9 批 F5 起），不再用成就开机器，可用权只跟当前机型走。
 *  - 不可用变体的显示形式取「隐藏」而非锁态：本设计下不存在跨机解锁动作，锁态会暗示一条不存在的解锁路径；
 *    隐藏让本机可用件一眼可辨（理由详见 REPORT）。
 *  - 其余九件为通用 token（帽形／字篮材质／旋钮面／色带墨色／纸张纹理），不登记 available 即五机全开。
 */
import { MachineKind } from './DocModel';

export interface PartVariantSpec {
  /** 件 id（与 PartContract.ets 的 id 对齐；色带条为 ribbon-strip）。 */
  part: string;
  /** 可选值（第一个为缺省）。 */
  values: string[];
  /** 每机缺省（键为 MachineKind 字符串）；必须覆盖五台机，不许隐式回落到别的机。 */
  defaults: Record<string, string>;
  /**
   * 每机可用变体子集（可用权）。缺省不登记＝该件的全部 values 对五机都可用；
   * 一旦登记，则只有列出的值对该机可用，未列出的变体对该机不可用（主题页隐藏）。
   */
  available?: Record<string, string[]>;
}

/** 10 件；环色带条单独一件（§3.2 #10）。 */
export const PART_VARIANTS: PartVariantSpec[] = [
  {
    part: 'paper-panel', values: ['letter', 'manuscript', 'postcard', 'memo'],
    defaults: {
      '1920s-upright': 'letter', '1930s-portable': 'letter', '1950s-streamlined': 'letter',
      '1960s-electric': 'letter', '2020s-modern': 'letter',
    },
  },
  {
    part: 'key-grid', values: ['rounded-rect', 'round'],
    defaults: {
      '1920s-upright': 'rounded-rect', '1930s-portable': 'rounded-rect', '1950s-streamlined': 'rounded-rect',
      '1960s-electric': 'rounded-rect', '2020s-modern': 'rounded-rect',
    },
  },
  {
    part: 'function-row', values: ['gold-line', 'gold-fill'],
    defaults: {
      '1920s-upright': 'gold-line', '1930s-portable': 'gold-line', '1950s-streamlined': 'gold-line',
      '1960s-electric': 'gold-line', '2020s-modern': 'gold-line',
    },
  },
  {
    part: 'ruler', values: ['plain'],
    defaults: {
      '1920s-upright': 'plain', '1930s-portable': 'plain', '1950s-streamlined': 'plain',
      '1960s-electric': 'plain', '2020s-modern': 'plain',
    },
  },
  {
    part: 'strike-guide', values: ['triangle'],
    defaults: {
      '1920s-upright': 'triangle', '1930s-portable': 'triangle', '1950s-streamlined': 'triangle',
      '1960s-electric': 'triangle', '2020s-modern': 'triangle',
    },
  },
  {
    part: 'basket', values: ['flat-line', 'metal-gradient'],
    defaults: {
      '1920s-upright': 'flat-line', '1930s-portable': 'flat-line', '1950s-streamlined': 'flat-line',
      '1960s-electric': 'flat-line', '2020s-modern': 'flat-line',
    },
  },
  {
    part: 'lever', values: ['vertical-handle'],
    defaults: {
      '1920s-upright': 'vertical-handle', '1930s-portable': 'vertical-handle', '1950s-streamlined': 'vertical-handle',
      '1960s-electric': 'vertical-handle', '2020s-modern': 'vertical-handle',
    },
  },
  {
    part: 'knob', values: ['metal-knurl', 'matte-black'],
    defaults: {
      '1920s-upright': 'metal-knurl', '1930s-portable': 'metal-knurl', '1950s-streamlined': 'metal-knurl',
      '1960s-electric': 'metal-knurl', '2020s-modern': 'metal-knurl',
    },
  },
  {
    part: 'body-panel', values: ['1920s-black', '1930s-grey', '1950s-cream', '1960s-lightgrey', '2020s-mint'],
    defaults: {
      '1920s-upright': '1920s-black', '1930s-portable': '1930s-grey', '1950s-streamlined': '1950s-cream',
      '1960s-electric': '1960s-lightgrey', '2020s-modern': '2020s-mint',
    },
    // 机身配色＝机型身份（时代涂装）：每台机只有本机原生配色可用，别的机型涂装对本机不可用（隐藏）。
    available: {
      '1920s-upright': ['1920s-black'],
      '1930s-portable': ['1930s-grey'],
      '1950s-streamlined': ['1950s-cream'],
      '1960s-electric': ['1960s-lightgrey'],
      '2020s-modern': ['2020s-mint'],
    },
  },
  {
    part: 'ribbon-strip', values: ['black', 'red', 'blue'],
    defaults: {
      '1920s-upright': 'black', '1930s-portable': 'black', '1950s-streamlined': 'black',
      '1960s-electric': 'black', '2020s-modern': 'black',
    },
  },
];

/** 某件的登记项；未登记返回 undefined。 */
function specOf(part: string): PartVariantSpec | undefined {
  for (const s of PART_VARIANTS) {
    if (s.part === part) {
      return s;
    }
  }
  return undefined;
}

/**
 * 某件在某机的可用变体列表（可用权按机型定）。
 * 未登记 available 的件＝全部 values 五机全开；登记了但本机无条目＝本机无可用变体（返回空）。
 */
export function availableVariants(part: string, machine: string): string[] {
  const s: PartVariantSpec | undefined = specOf(part);
  if (s === undefined) {
    return [];
  }
  const av: Record<string, string[]> | undefined = s.available;
  if (av !== undefined) {
    const list: string[] | undefined = av[machine];
    if (list === undefined) {
      return [];
    }
    const out: string[] = [];
    for (const v of list) {
      if (s.values.indexOf(v) >= 0) {
        out.push(v);
      }
    }
    return out;
  }
  return s.values.slice();
}

/** 某变体对某机是否可用（可用权）。 */
export function isVariantAvailable(part: string, machine: string, value: string): boolean {
  return availableVariants(part, machine).indexOf(value) >= 0;
}

/**
 * 件 id 对应的机型缺省变体。
 * 该机无显式缺省时，只在本机可用值里取第一个；**绝不回落到别的机型的缺省**（本批修法）。
 */
export function defaultVariant(part: string, machine: string): string {
  const s: PartVariantSpec | undefined = specOf(part);
  if (s === undefined) {
    return '';
  }
  const d: string | undefined = s.defaults[machine];
  if (d !== undefined) {
    return d;
  }
  const av: string[] = availableVariants(part, machine);
  return av.length > 0 ? av[0] : '';
}

/** 变体合法性（按本机可用权校验；不可用／非法值回本机缺省，不抛）。 */
export function sanitizeVariant(part: string, machine: string, value: string): string {
  if (specOf(part) === undefined) {
    return '';
  }
  return isVariantAvailable(part, machine, value) ? value : defaultVariant(part, machine);
}

/** 持久化键：ui.part.<part>.<machine>（10 件 × 5 机型；2020s 沿用同键式，旧四机键不变）。 */
export function partPrefKey(part: string, machine: string): string {
  return 'ui.part.' + part + '.' + machine;
}

/** 机身配色变体 → 机身 slug（用于 theme-preview/body-<slug>.jpg 与机身色）。 */
export function bodySlugOfVariant(variant: string): string {
  if (variant === '1930s-grey') { return '1930s'; }
  if (variant === '1950s-cream') { return '1950s'; }
  if (variant === '1960s-lightgrey') { return '1960s'; }
  if (variant === '2020s-mint') { return '2020s'; }
  return '1920s';
}

/** 机身配色变体 → 机身色（§2.5 第 5 条；2020s-mint 与 MachineCatalog tier base 同源）。 */
export function bodyColorOfVariant(variant: string): string {
  if (variant === '1930s-grey') { return '#3d3732'; }
  if (variant === '1950s-cream') { return '#c8b9a6'; }
  if (variant === '1960s-lightgrey') { return '#928b82'; }
  if (variant === '2020s-mint') { return '#adc4b8'; }
  return '#312b24';
}
