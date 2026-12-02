/**
 * 回车 · 本地偏好（阶段1 只有"首次使用引导是否已看过"与音效/震动开关）。
 *
 * 全部落应用沙箱（@ohos.data.preferences），不联网、不上传、零遥测。
 * 键名集中在此，避免各组件各写一套字符串。
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

const STORE_NAME: string = 'carriagereturn_prefs';

/** 偏好键名。 */
export class PrefKeys {
  /** 首次使用引导是否已看过：true 后永久不再出现。 */
  static readonly ONBOARDING_SEEN: string = 'onboarding_seen';
  /** 音效开关。 */
  static readonly SOUND_ENABLED: string = 'sound_enabled';
  /** 音量 0..1。 */
  static readonly VOLUME: string = 'volume';
  /** 震动开关。 */
  static readonly VIBRATION_ENABLED: string = 'vibration_enabled';
  /** 中文输入引擎：'builtin'（默认，内置拼音）| 'system'（系统输入法通道）。 */
  static readonly CN_ENGINE: string = 'cn_engine';
  /** 选词学习记录 JSON：{拼音串: {词: 次数}}。 */
  static readonly CN_LEARN: string = 'cn_learn';
  /** 我的词库 JSON：{拼音串: [词]}。 */
  static readonly CN_USERWORDS: string = 'cn_userwords';
  /** 模糊拼音开关（默认关）。 */
  static readonly CN_FUZZY: string = 'cn_fuzzy';
  /** 字符级 bigram（用户本机语料，只存本地）。 */
  static readonly CN_BIGRAM: string = 'cn_bigram';
  /** §10：机型是全局偏好（文档不再记住自己的机型） */
  static readonly MACHINE: string = 'machine';
  /** 第 6 批 F6：默认纸张 id（letter/manuscript/postcard/memo）。 */
  static readonly PAPER: string = 'paper';
  /** 第 6 批 F10：删除方式稳定 id（direct/ask/trash）。 */
  static readonly DELETE_MODE: string = 'delete_mode';
  /** 第 16 批 Phase2：Canvas 主屏回滚开关（true=Canvas 主屏，false=ArkUI 主屏）。 */
  static readonly CANVAS_ENABLED: string = 'canvas.enabled';
  /** 2026-11-29 拉链灯批：打字页顶部灯光开关（true=暖光亮，false=冷暗）。 */
  static readonly TYPING_LAMP_ON: string = 'typing.lamp.on';
  /** 2026-12-03 导出槽重做批：上次导出格式（text／pdf／image；出纸槽直出沿用）。 */
  static readonly LAST_EXPORT_FORMAT: string = 'export.lastFormat';

  // ---- 第 0 批：命名空间与登记规则（新键一律走前缀；不许各组件裸写字符串）----
  /** 引导：`guide.<page>.seen`；首次启动引导复用既有 ONBOARDING_SEEN 键。 */
  static readonly GUIDE_PREFIX: string = 'guide.';
  /** 第 1 批：引导产品开关（默认 on）与测试模式（仅测试构建可置 true）。 */
  static readonly GUIDE_ENABLED: string = 'guide.enabled';
  static readonly GUIDE_TEST_MODE: string = 'guide.testMode';
  /** 自定义：`custom.font.<machine>.<field>`／`custom.paper.<paperKind>.<field>`。 */
  static readonly CUSTOM_FONT_PREFIX: string = 'custom.font.';
  static readonly CUSTOM_PAPER_PREFIX: string = 'custom.paper.';
  /** 第 2 批 F3：自定义功能总开关（默认 off；静态验收后批末改 on，移除点＝第 7 批）。 */
  static readonly CUSTOM_ENABLED: string = 'custom.enabled';
  /** 第 2 批 F3：导入字体列表 JSON（familyName／path／size／status），冷启动重注册的数据源。 */
  static readonly CUSTOM_FONT_IMPORTED: string = 'custom.font.imported';
  /** 第 2 批 F3：纸张预设 JSON（`{名称: 预设}`）。 */
  static readonly CUSTOM_PAPER_PRESETS: string = 'custom.paper.presets';
  /** 第 2 批 F15：候选栏选项。 */
  static readonly CUSTOM_CANDIDATE_COUNT: string = 'custom.candidate.count';
  static readonly CUSTOM_CANDIDATE_SIZE: string = 'custom.candidate.size';
  /** 统计：事件计数与日计数器。 */
  static readonly STATS_PREFIX: string = 'stats.';
  static readonly STATS_DAY_KEY: string = 'stats.day.key';
  static readonly STATS_DAY_CHARS: string = 'stats.day.chars';
  static readonly STATS_DAILY_GOAL: string = 'stats.daily_goal';
  /** 用过的纸张种类集合（逗号分隔，第 4 批 F14）。 */
  static readonly STATS_PAPER_KINDS: string = 'stats.paper.kinds';
  static readonly STATS_EVENT_PREFIX: string = 'stats.event.';
  /** 成就：`achieve.<id>`。 */
  static readonly ACHIEVE_PREFIX: string = 'achieve.';
  /** 第 23 批（19 号稿 §4-1）：每机动画模式 `anim.mode.<machine>` = realistic／simulated（缺省 realistic）。 */
  static readonly ANIM_MODE_PREFIX: string = 'anim.mode.';
  /**
   * 第 27 批（23 号稿批 4／R-m24）：标准件变体 `ui.part.<part>.<machine>`，共 40 键（10 件 × 4 机型）。
   * 值域由 model/PartVariants.ets 的 PART_VARIANTS 登记；非法值回落该机缺省。
   */
  static readonly UI_PART_PREFIX: string = 'ui.part.';

  /** 某件在某机的变体键。 */
  static uiPartKey(part: string, machine: string): string {
    return PrefKeys.UI_PART_PREFIX + part + '.' + machine;
  }

  /** 某台机的动画模式键。 */
  static animModeKey(machine: string): string {
    return PrefKeys.ANIM_MODE_PREFIX + machine;
  }

  /** 某页首次引导是否已看（页名用稳定英文 id，不用中文标题）。 */
  static guideSeen(page: string): string {
    return PrefKeys.GUIDE_PREFIX + page + '.seen';
  }

  /** 某台机的字体搭配键（field 例：family／size）。 */
  static customFont(machine: string, field: string): string {
    return PrefKeys.CUSTOM_FONT_PREFIX + machine + '.' + field;
  }

  /** 纸张自定义键（field 例：color／margin／texture）。 */
  static customPaper(field: string): string {
    return PrefKeys.CUSTOM_PAPER_PREFIX + field;
  }

  /** 某张纸的自定义键（第 2 批 M-3：`custom.paper.<paperKind>.<field>`；field 例：color／ruled／marginH／texture）。 */
  static customPaperOf(paperKind: string, field: string): string {
    return PrefKeys.CUSTOM_PAPER_PREFIX + paperKind + '.' + field;
  }

  /** 第 9 批 F5：持久化累计落字计数器（只增不减；用于成就 A1–A3，不是 totalWords）。 */
  static readonly STATS_TOTAL_CHARS: string = 'stats.total.chars';
  /** 第 9 批 F5：上线首次全量评估的「追认已完成」标志（只写一次）。 */
  static readonly ACHIEVE_MIGRATED: string = 'achieve.migrated';
  /** 统计事件计数键。 */
  static statsEvent(event: string): string {
    return PrefKeys.STATS_EVENT_PREFIX + event;
  }

  /** 成就键（kind 例：`words_1000`——第 9 批起成就按**行为**绑定，不再是 `machine_1950s`）。 */
  static achieve(kind: string): string {
    return PrefKeys.ACHIEVE_PREFIX + kind;
  }
}

/** 一个 prefs 键的登记项（类型／默认值／归属／说明）。 */
export interface PrefKeySpec {
  key: string;
  type: string;
  defaultValue: string;
  owner: string;
  note: string;
  /** 第 7 批：移除点（无则空串）；audit-switches --check 核对。 */
  removeAfter?: string;
}

/**
 * prefs 键登记表（第 0 批定，后面各批只增不改）。
 * 规则：新键必须在此登记；前缀键登记前缀本身，并由对应 key builder 生成具体键。
 */
export class PrefRegistry {
  static specs(): PrefKeySpec[] {
    return [
      { key: PrefKeys.ONBOARDING_SEEN, type: 'boolean', defaultValue: 'false', owner: 'F1', note: '首次启动引导 seen（复用旧键）' },
      { key: PrefKeys.SOUND_ENABLED, type: 'boolean', defaultValue: 'true', owner: 'F6', note: '音效开关' },
      { key: PrefKeys.VOLUME, type: 'number', defaultValue: '0.7', owner: 'F6', note: '音量 0..1（第 6 批接线；首次缺省 0.7）' },
      { key: PrefKeys.VIBRATION_ENABLED, type: 'boolean', defaultValue: 'true', owner: 'F6', note: '震动开关' },
      { key: PrefKeys.CN_ENGINE, type: 'string', defaultValue: 'builtin', owner: '既有', note: '中文引擎' },
      { key: PrefKeys.CN_LEARN, type: 'string', defaultValue: '', owner: '既有', note: '选词学习 JSON' },
      { key: PrefKeys.CN_USERWORDS, type: 'string', defaultValue: '', owner: '既有', note: '我的词库 JSON' },
      { key: PrefKeys.CN_FUZZY, type: 'boolean', defaultValue: 'false', owner: '既有', note: '模糊音开关' },
      { key: PrefKeys.CN_BIGRAM, type: 'string', defaultValue: '', owner: '既有', note: 'bigram JSON' },
      { key: PrefKeys.MACHINE, type: 'string', defaultValue: '1920s', owner: '既有', note: '默认机型（启动机）' },
      { key: PrefKeys.PAPER, type: 'string', defaultValue: 'letter', owner: 'F6', note: '默认纸张 id（启动纸）' },
      { key: PrefKeys.DELETE_MODE, type: 'string', defaultValue: 'trash', owner: 'F10', note: '删除方式：direct/ask/trash（缺省 trash）' },
      { key: PrefKeys.GUIDE_PREFIX, type: 'boolean', defaultValue: 'false', owner: 'F1／F2', note: '每页首次引导：guide.<page>.seen' },
      { key: PrefKeys.GUIDE_ENABLED, type: 'boolean', defaultValue: 'true', owner: 'F1', note: '引导产品开关（应急回滚；默认 on：F1 批内一次交付完整，无半成品窗口）', removeAfter: '用户真机验收签字后（第 8 轮）；核对：python tools/audit-switches.py --check' },
      { key: PrefKeys.GUIDE_TEST_MODE, type: 'boolean', defaultValue: 'false', owner: 'F1', note: '测试模式（仅测试构建可置 true）' },
      { key: PrefKeys.CUSTOM_FONT_PREFIX, type: 'string', defaultValue: '', owner: 'F3', note: '每机字体搭配：custom.font.<machine>.<field>' },
      { key: PrefKeys.CUSTOM_PAPER_PREFIX, type: 'string', defaultValue: '', owner: 'F3', note: '纸张自定义：custom.paper.<paperKind>.<field>' },
      { key: PrefKeys.CUSTOM_ENABLED, type: 'boolean', defaultValue: 'true', owner: 'F3', note: '自定义功能总开关（应急回滚；开发期默认 off，静态验收后批末改 on：第 2 批 M-14）', removeAfter: '用户真机验收签字后（第 8 轮）；核对：python tools/audit-switches.py --check' },
      { key: PrefKeys.CUSTOM_FONT_IMPORTED, type: 'string', defaultValue: '', owner: 'F3', note: '导入字体列表 JSON（familyName／path／size／status）' },
      { key: PrefKeys.CUSTOM_PAPER_PRESETS, type: 'string', defaultValue: '{}', owner: 'F3', note: '纸张预设 JSON（{名称: 预设}）' },
      { key: PrefKeys.CUSTOM_CANDIDATE_COUNT, type: 'number', defaultValue: '9', owner: 'F15', note: '候选数量 5–15，默认 9' },
      { key: PrefKeys.CUSTOM_CANDIDATE_SIZE, type: 'number', defaultValue: '15', owner: 'F15', note: '候选字号 12–20，默认 15' },
      { key: PrefKeys.STATS_PREFIX, type: 'number', defaultValue: '0', owner: 'F11／F5', note: '统计计数器（事件计数／日字数）' },
      { key: PrefKeys.STATS_DAILY_GOAL, type: 'number', defaultValue: '500', owner: 'F11', note: '每日目标字数，缺省 500' },
      { key: PrefKeys.STATS_DAY_KEY, type: 'string', defaultValue: '', owner: 'F11', note: '日计数器：当前自然日键' },
      { key: PrefKeys.STATS_DAY_CHARS, type: 'number', defaultValue: '0', owner: 'F11', note: '日计数器：今日落字数' },
      { key: PrefKeys.STATS_TOTAL_CHARS, type: 'number', defaultValue: '0', owner: 'F5', note: '持久化累计落字数（只增不减；成就 A1–A3 判定口径；≠ totalWords）' },
      { key: PrefKeys.STATS_PAPER_KINDS, type: 'string', defaultValue: '', owner: 'F14', note: '用过的纸张种类集合（逗号）' },
      { key: PrefKeys.ACHIEVE_MIGRATED, type: 'boolean', defaultValue: 'false', owner: 'F5', note: '上线首次全量评估/追认是否已跑过（只写一次；置位后不再弹汇总条）' },
      { key: PrefKeys.ACHIEVE_PREFIX, type: 'boolean', defaultValue: 'false', owner: 'F5', note: '成就达成状态（行为绑定口径：`achieve.<行为 id>`，例 `achieve.words_1000`；第 9 批起不再用机型 id）' },
      // 第 26 批（批 3）：Canvas 主屏开关随 CanvasTypewriter 退役删除（SWITCH_KEYS 4→3）
      { key: PrefKeys.UI_PART_PREFIX + '<part>.<machine>', type: 'string', defaultValue: '', owner: 'P27', note: '标准件变体 40 键（8 件×5 机型；值域 PartVariants）', removeAfter: '—' },
      { key: PrefKeys.ANIM_MODE_PREFIX, type: 'string', defaultValue: 'realistic', owner: 'B23', note: '每机动画模式：`anim.mode.<machine>` = realistic／simulated（19 号稿；缺省写实）' },
      { key: PrefKeys.TYPING_LAMP_ON, type: 'boolean', defaultValue: 'true', owner: 'PC-20261129', note: '拉链灯：打字页顶部灯光（true=暖光，false=冷暗；缺省开）' },
      { key: PrefKeys.LAST_EXPORT_FORMAT, type: 'string', defaultValue: 'text', owner: 'ED-20261203', note: '上次导出格式（text／pdf／image；出纸槽直出沿用）' },
    ];
  }

  /** key 是否已登记（固定键精确匹配；前缀键按前缀）。 */
  static isRegistered(key: string): boolean {
    const fixed: string[] = [
      PrefKeys.ONBOARDING_SEEN, PrefKeys.SOUND_ENABLED, PrefKeys.VOLUME,
      PrefKeys.VIBRATION_ENABLED, PrefKeys.CN_ENGINE, PrefKeys.CN_LEARN,
      PrefKeys.CN_USERWORDS, PrefKeys.CN_FUZZY, PrefKeys.CN_BIGRAM, PrefKeys.MACHINE,
      PrefKeys.STATS_DAY_KEY, PrefKeys.STATS_DAY_CHARS, PrefKeys.STATS_DAILY_GOAL,
      PrefKeys.GUIDE_ENABLED, PrefKeys.GUIDE_TEST_MODE,
      PrefKeys.CUSTOM_CANDIDATE_COUNT, PrefKeys.CUSTOM_CANDIDATE_SIZE,
      PrefKeys.PAPER, PrefKeys.DELETE_MODE,
      PrefKeys.STATS_PAPER_KINDS,
      PrefKeys.CUSTOM_ENABLED, PrefKeys.CUSTOM_FONT_IMPORTED, PrefKeys.CUSTOM_PAPER_PRESETS,
      PrefKeys.TYPING_LAMP_ON, PrefKeys.LAST_EXPORT_FORMAT,
    ];
    if (fixed.indexOf(key) >= 0) {
      return true;
    }
    const prefixes: string[] = [
      PrefKeys.GUIDE_PREFIX, PrefKeys.CUSTOM_FONT_PREFIX, PrefKeys.CUSTOM_PAPER_PREFIX,
      PrefKeys.STATS_EVENT_PREFIX, PrefKeys.ACHIEVE_PREFIX, PrefKeys.ANIM_MODE_PREFIX,
      // 第 27 批（批 4）：8 件 × 5 机型（值域在 PartVariants 登记；2026-12-01 清理批减两件）
      PrefKeys.UI_PART_PREFIX,
    ];
    for (let i = 0; i < prefixes.length; i++) {
      if (key.indexOf(prefixes[i]) === 0 && key.length > prefixes[i].length) {
        return true;
      }
    }
    return false;
  }
}

/** 偏好读写门面。初始化失败时全部走内存默认值，不阻断主屏。 */
export class AppPreferences {
  /** 按登记表取默认值（布尔）。未登记的键返回 false —— 让“默认值”只在 PrefRegistry 里写一次。 */
  static defaultBool(key: string): boolean {
    const specs: PrefKeySpec[] = PrefRegistry.specs();
    for (const sp of specs) {
      if (sp.key === key) {
        return sp.defaultValue === 'true';
      }
    }
    return false;
  }

  private static instance: AppPreferences | null = null;
  private store: preferences.Preferences | null = null;
  private memory: Map<string, string> = new Map<string, string>();

  static getInstance(): AppPreferences {
    if (AppPreferences.instance === null) {
      AppPreferences.instance = new AppPreferences();
    }
    return AppPreferences.instance;
  }

  /** Ability 启动时调一次（context 就绪后）。 */
  init(context: common.UIAbilityContext): void {
    try {
      const options: preferences.Options = { name: STORE_NAME };
      this.store = preferences.getPreferencesSync(context, options);
    } catch (e) {
      this.store = null;
    }
  }

  getBool(key: string, fallback: boolean): boolean {
    if (this.store !== null) {
      try {
        return this.store.getSync(key, fallback) as boolean;
      } catch (e) {
        return fallback;
      }
    }
    const raw: string | undefined = this.memory.get(key);
    return raw === undefined ? fallback : raw === 'true';
  }

  setBool(key: string, value: boolean): void {
    this.memory.set(key, value ? 'true' : 'false');
    if (this.store !== null) {
      try {
        this.store.putSync(key, value);
        this.store.flush();
      } catch (e) {
        // 落盘失败不阻断交互；内存值仍然生效
      }
    }
  }

  getNumber(key: string, fallback: number): number {
    if (this.store !== null) {
      try {
        return this.store.getSync(key, fallback) as number;
      } catch (e) {
        return fallback;
      }
    }
    const raw: string | undefined = this.memory.get(key);
    return raw === undefined ? fallback : Number(raw);
  }

  getString(key: string, fallback: string): string {
    if (this.store !== null) {
      try {
        return this.store.getSync(key, fallback) as string;
      } catch (e) {
        return fallback;
      }
    }
    const raw: string | undefined = this.memory.get(key);
    return raw === undefined ? fallback : raw;
  }

  setString(key: string, value: string): void {
    this.memory.set(key, value);
    if (this.store !== null) {
      try {
        this.store.putSync(key, value);
        this.store.flush();
      } catch (e) {
        // 落盘失败不阻断交互；内存值仍然生效
      }
    }
  }

  setNumber(key: string, value: number): void {
    this.memory.set(key, String(value));
    if (this.store !== null) {
      try {
        this.store.putSync(key, value);
        this.store.flush();
      } catch (e) {
        // 同上
      }
    }
  }
}

export const appPreferences: AppPreferences = AppPreferences.getInstance();
