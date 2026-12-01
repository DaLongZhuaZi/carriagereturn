/**
 * 标准件变体登记（8 件 × 5 机型的数据源；2020s 批 74 加入）。
 *
 * 口径：变体只换 token 不换几何（§3.1）——换帽形不改帽心，通用 token 不改任何动画量。
 *
 * 2026-12-02 零件机型严格对应批（parts/model-map）：
 *  - `available` 由可选升为**必填**：八件都必须逐机显式列出可用变体，五台机一个不缺；
 *    未登记机器一律返回空集，不再走「未登记＝全量五机全开」的隐式放行。
 *  - `defaults` 同样五机全显式；`defaultVariant()` 缺显式缺省时返回空串，
 *    不再取 `availableVariants()[0]` 的隐式首值。
 *  - `scope`：`native`＝每机原生件（key-grid 五机 cap3d／body-panel 五机原生涂装，
 *    每机仅本机值可用）；`universal`＝五机通用件（其余六件，五机显式登记同一组 values）。
 *  - key-grid 值域改五机 cap3d 原生变体：`cap3d-1920s` … `cap3d-2020s`。
 *    `KeyGrid` 运行期按 machineKind 取 `cap3d-<slug>-matte.png`，本表记录的就是这五张原生件。
 *  - `bodySlugOfVariant()`／`bodyColorOfVariant()` 改显式映射表，未知值返回空串，不再默认 1920s。
 *
 * 成就口径（用户 2026-11-10 铁律：成就与使用行为绑定，不与机型绑定）：
 *  - 本表不参与任何成就解锁/弹窗判定；`partSetOf()`／`partSetProgress()` 只作为
 *    「本机 8 件套件」的只读收集口径，供成就/图鉴 UI 查询，不新增成就、不改成就文案。
 */
/** 件与机型的绑定范围：native＝每机原生件；universal＝五机通用件。 */
export type PartMachineScope = 'native' | 'universal';

export interface PartVariantSpec {
  /** 件 id（与 PartContract.ets 的 id 对齐；色带条为 ribbon-strip）。 */
  part: string;
  /** native＝每机原生件（每机仅本机值可用）；universal＝五机通用件（五机显式登记同一组值）。 */
  scope: PartMachineScope;
  /** 可选值（第一个仅为声明顺序，不再是任何机器的隐式缺省）。 */
  values: string[];
  /** 每机缺省（键为 MachineKind 字符串）；必须覆盖五台机，不许隐式回落到别的机。 */
  defaults: Record<string, string>;
  /** 每机可用变体子集（可用权）；**必填且五机全列**。未登记的机器返回空集，不回落到全量。 */
  available: Record<string, string[]>;
}

/** 五台机型（唯一机型顺序源；主题页切机、成就套件进度、静态检查共用）。 */
export const PART_MACHINES: string[] = [
  '1920s-upright',
  '1930s-portable',
  '1950s-streamlined',
  '1960s-electric',
  '2020s-modern',
];

/** 8 件；环色带条单独一件（§3.2 #10）。 */
export const PART_VARIANTS: PartVariantSpec[] = [
  {
    part: 'paper-panel', scope: 'universal', values: ['letter', 'manuscript', 'postcard', 'memo'],
    defaults: {
      '1920s-upright': 'letter', '1930s-portable': 'letter', '1950s-streamlined': 'letter',
      '1960s-electric': 'letter', '2020s-modern': 'letter',
    },
    // 纸面板无 machine 维（UI-件清单 §1）：五机显式登记同一组纸纹。
    available: {
      '1920s-upright': ['letter', 'manuscript', 'postcard', 'memo'],
      '1930s-portable': ['letter', 'manuscript', 'postcard', 'memo'],
      '1950s-streamlined': ['letter', 'manuscript', 'postcard', 'memo'],
      '1960s-electric': ['letter', 'manuscript', 'postcard', 'memo'],
      '2020s-modern': ['letter', 'manuscript', 'postcard', 'memo'],
    },
  },
  {
    // 键帽＝每机原生 cap3d 件：KeyGrid 按机型取 cap3d-<slug>-matte.png，五机五图。
    part: 'key-grid', scope: 'native',
    values: ['cap3d-1920s', 'cap3d-1930s', 'cap3d-1950s', 'cap3d-1960s', 'cap3d-2020s'],
    defaults: {
      '1920s-upright': 'cap3d-1920s', '1930s-portable': 'cap3d-1930s', '1950s-streamlined': 'cap3d-1950s',
      '1960s-electric': 'cap3d-1960s', '2020s-modern': 'cap3d-2020s',
    },
    available: {
      '1920s-upright': ['cap3d-1920s'],
      '1930s-portable': ['cap3d-1930s'],
      '1950s-streamlined': ['cap3d-1950s'],
      '1960s-electric': ['cap3d-1960s'],
      '2020s-modern': ['cap3d-2020s'],
    },
  },
  {
    part: 'function-row', scope: 'universal', values: ['gold-line', 'gold-fill'],
    defaults: {
      '1920s-upright': 'gold-line', '1930s-portable': 'gold-line', '1950s-streamlined': 'gold-line',
      '1960s-electric': 'gold-line', '2020s-modern': 'gold-line',
    },
    // 功能行＝FunctionCaps26 真文字按钮，五机同形。
    available: {
      '1920s-upright': ['gold-line', 'gold-fill'],
      '1930s-portable': ['gold-line', 'gold-fill'],
      '1950s-streamlined': ['gold-line', 'gold-fill'],
      '1960s-electric': ['gold-line', 'gold-fill'],
      '2020s-modern': ['gold-line', 'gold-fill'],
    },
  },
  {
    part: 'ruler', scope: 'universal', values: ['plain'],
    defaults: {
      '1920s-upright': 'plain', '1930s-portable': 'plain', '1950s-streamlined': 'plain',
      '1960s-electric': 'plain', '2020s-modern': 'plain',
    },
    available: {
      '1920s-upright': ['plain'],
      '1930s-portable': ['plain'],
      '1950s-streamlined': ['plain'],
      '1960s-electric': ['plain'],
      '2020s-modern': ['plain'],
    },
  },
  {
    part: 'strike-guide', scope: 'universal', values: ['triangle'],
    defaults: {
      '1920s-upright': 'triangle', '1930s-portable': 'triangle', '1950s-streamlined': 'triangle',
      '1960s-electric': 'triangle', '2020s-modern': 'triangle',
    },
    available: {
      '1920s-upright': ['triangle'],
      '1930s-portable': ['triangle'],
      '1950s-streamlined': ['triangle'],
      '1960s-electric': ['triangle'],
      '2020s-modern': ['triangle'],
    },
  },
  {
    part: 'lever', scope: 'universal', values: ['vertical-handle'],
    defaults: {
      '1920s-upright': 'vertical-handle', '1930s-portable': 'vertical-handle', '1950s-streamlined': 'vertical-handle',
      '1960s-electric': 'vertical-handle', '2020s-modern': 'vertical-handle',
    },
    available: {
      '1920s-upright': ['vertical-handle'],
      '1930s-portable': ['vertical-handle'],
      '1950s-streamlined': ['vertical-handle'],
      '1960s-electric': ['vertical-handle'],
      '2020s-modern': ['vertical-handle'],
    },
  },
  {
    // 机身配色＝机型身份（时代涂装）：每台机只有本机原生配色可用。
    part: 'body-panel', scope: 'native',
    values: ['1920s-black', '1930s-grey', '1950s-cream', '1960s-lightgrey', '2020s-mint'],
    defaults: {
      '1920s-upright': '1920s-black', '1930s-portable': '1930s-grey', '1950s-streamlined': '1950s-cream',
      '1960s-electric': '1960s-lightgrey', '2020s-modern': '2020s-mint',
    },
    available: {
      '1920s-upright': ['1920s-black'],
      '1930s-portable': ['1930s-grey'],
      '1950s-streamlined': ['1950s-cream'],
      '1960s-electric': ['1960s-lightgrey'],
      '2020s-modern': ['2020s-mint'],
    },
  },
  {
    part: 'ribbon-strip', scope: 'universal', values: ['black', 'red', 'blue'],
    defaults: {
      '1920s-upright': 'black', '1930s-portable': 'black', '1950s-streamlined': 'black',
      '1960s-electric': 'black', '2020s-modern': 'black',
    },
    // 墨色由色带标签（ribbonKind）驱动，色带条本体五机通用。
    available: {
      '1920s-upright': ['black', 'red', 'blue'],
      '1930s-portable': ['black', 'red', 'blue'],
      '1950s-streamlined': ['black', 'red', 'blue'],
      '1960s-electric': ['black', 'red', 'blue'],
      '2020s-modern': ['black', 'red', 'blue'],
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
 * 严格口径：只返回该机显式登记的列表；未登记机器返回空集，绝不回落到全部 values。
 */
export function availableVariants(part: string, machine: string): string[] {
  const s: PartVariantSpec | undefined = specOf(part);
  if (s === undefined) {
    return [];
  }
  const list: string[] | undefined = s.available[machine];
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

/** 某变体对某机是否可用（可用权）。 */
export function isVariantAvailable(part: string, machine: string, value: string): boolean {
  return availableVariants(part, machine).indexOf(value) >= 0;
}

/**
 * 件 id 对应的机型缺省变体。
 * **只认该机的显式缺省**：缺登记／缺省值不可用一律返回空串，不取 values[0]、不跨机借用。
 */
export function defaultVariant(part: string, machine: string): string {
  const s: PartVariantSpec | undefined = specOf(part);
  if (s === undefined) {
    return '';
  }
  const d: string | undefined = s.defaults[machine];
  if (d === undefined || d.length === 0) {
    return '';
  }
  return isVariantAvailable(part, machine, d) ? d : '';
}

/** 变体合法性（按本机可用权校验；不可用／非法值回本机缺省，不抛）。 */
export function sanitizeVariant(part: string, machine: string, value: string): string {
  if (specOf(part) === undefined) {
    return '';
  }
  return isVariantAvailable(part, machine, value) ? value : defaultVariant(part, machine);
}

/** 持久化键：ui.part.<part>.<machine>（8 件 × 5 机型；2020s 沿用同键式，旧四机键不变）。 */
export function partPrefKey(part: string, machine: string): string {
  return 'ui.part.' + part + '.' + machine;
}

/** 一件本机套件条目（成就/图鉴侧只读口径）。 */
export interface PartSetEntry {
  part: string;
  value: string;
}

/** 某机的 8 件套件：按 PART_VARIANTS 顺序，每件取本机显式缺省；无缺省的件不进入列表。 */
export function partSetOf(machine: string): PartSetEntry[] {
  const out: PartSetEntry[] = [];
  for (const s of PART_VARIANTS) {
    const v: string = defaultVariant(s.part, machine);
    if (v.length > 0) {
      out.push({ part: s.part, value: v });
    }
  }
  return out;
}

/** 本机套件登记完整度 0..1（已登记且有显式可用缺省的件数 / 8）。 */
export function partSetProgress(machine: string): number {
  if (PART_VARIANTS.length === 0) {
    return 0;
  }
  return partSetOf(machine).length / PART_VARIANTS.length;
}

/**
 * 登记完整性检查（构建前静态检查用）：返回空数组＝PASS。
 * 每件必须五机全列 defaults 与 available、default ∈ available、available ⊆ values。
 */
export function partRegistryIssues(): string[] {
  const out: string[] = [];
  if (PART_VARIANTS.length !== 8) {
    out.push('PART_VARIANTS count=' + PART_VARIANTS.length.toString() + ' (expect 8)');
  }
  const seen: string[] = [];
  for (const s of PART_VARIANTS) {
    if (seen.indexOf(s.part) >= 0) {
      out.push('duplicate part: ' + s.part);
    }
    seen.push(s.part);
    if (s.values.length === 0) {
      out.push(s.part + ': empty values');
    }
    for (const m of PART_MACHINES) {
      const d: string | undefined = s.defaults[m];
      if (d === undefined || d.length === 0) {
        out.push(s.part + '@' + m + ': missing default');
      } else if (s.values.indexOf(d) < 0) {
        out.push(s.part + '@' + m + ': default ' + d + ' not in values');
      }
      const list: string[] | undefined = s.available[m];
      if (list === undefined) {
        out.push(s.part + '@' + m + ': missing available');
        continue;
      }
      if (d !== undefined && list.indexOf(d) < 0) {
        out.push(s.part + '@' + m + ': default ' + d + ' not available');
      }
      for (const v of list) {
        if (s.values.indexOf(v) < 0) {
          out.push(s.part + '@' + m + ': available ' + v + ' not in values');
        }
      }
      // universal 件：五机可用列表必须逐项相同（显式登记同一组值）。
      if (s.scope === 'universal') {
        const first: string[] | undefined = s.available[PART_MACHINES[0]];
        if (first !== undefined) {
          if (first.length !== list.length) {
            out.push(s.part + '@' + m + ': universal list length differs');
          } else {
            for (let i = 0; i < first.length; i++) {
              if (first[i] !== list[i]) {
                out.push(s.part + '@' + m + ': universal list differs at ' + i.toString());
              }
            }
          }
        }
      }
    }
  }
  return out;
}

/** 机身配色变体 → 机身 slug（显式映射；未知值返回空串）。 */
const BODY_SLUG_BY_VARIANT: Record<string, string> = {
  '1920s-black': '1920s',
  '1930s-grey': '1930s',
  '1950s-cream': '1950s',
  '1960s-lightgrey': '1960s',
  '2020s-mint': '2020s',
};

/** 机身配色变体 → 机身 slug（用于 theme-preview/body-<slug>.jpg 与机身色）。 */
export function bodySlugOfVariant(variant: string): string {
  const slug: string | undefined = BODY_SLUG_BY_VARIANT[variant];
  return slug !== undefined ? slug : '';
}

/** 机身配色变体 → 机身色（§2.5 第 5 条；2020s-mint 与 MachineCatalog tier base 同源）。 */
const BODY_COLOR_BY_VARIANT: Record<string, string> = {
  '1920s-black': '#312b24',
  '1930s-grey': '#3d3732',
  '1950s-cream': '#c8b9a6',
  '1960s-lightgrey': '#928b82',
  '2020s-mint': '#adc4b8',
};

export function bodyColorOfVariant(variant: string): string {
  const color: string | undefined = BODY_COLOR_BY_VARIANT[variant];
  return color !== undefined ? color : '';
}
