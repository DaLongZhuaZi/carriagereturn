/**
 * 回车 · 导出页（§6.2）+ 沉浸式（§2.10）
 *
 * 第 3 批（F4 文件保存与分享＋F16 导出模板）：
 *   - 顶部纸面预览（高 480vp、圆角 12、不可点）＋三行格式（行高 110vp）；
 *   - 底部**双按钮**：保存到本地（主）／分享（次），高 56vp、圆角 28、左右边距 20vp；
 *   - 状态机 idle → building → saving|sharing → result，失败进 error，空文档进 empty；
 *   - 进度浮层：生成 <300ms 不显示；一旦显示最少展示 300ms（ExportCore.EXPORT_PROGRESS_MIN_MS）；
 *   - 结果态**常驻不淡出**（EXPORT_RESULT_FADE_MS = 0），文案到“已调起分享”为止；
 *   - busy（building/saving/sharing）时返回不响应；
 *   - 分享临时文件落 filesDir/export-tmp/，aboutToDisappear 统一清理。
 *
 * 文案一律 `$r('app.string.export_*')`（格式名/说明也在 string.json，不硬编码中文）。
 * 服务边界：字节构建＝ExportService，选位置写盘＝FileHelper.saveBytes（返回 SaveResult），
 * 分享＝ShareService（唯一入口），本页只做编排与状态。
 */

import { PageShell } from './PageShell';
import { AppIcon } from './AppIcon';
import { AppDialog } from './AppDialog';
import { DocData, DocLine, DocSummary, RibbonKind } from '../model/DocModel';
import { findRibbon } from '../model/MachineCatalog';
import { docStore } from '../services/DocStore';
import { ExportService } from '../services/ExportService';
import { FileHelper } from '../services/FileHelper';
import { dossierStore } from '../services/DossierStore';
import { CustomizeStore } from '../services/CustomizeStore';
import { ExportTargetData, getExportTarget } from '../model/ExportTarget';
import { ShareService, ShareResult } from '../services/ShareService';
import { ExportTemplate } from './ExportTemplate';
import { EXPORT_TEMPLATE_W, EXPORT_TEMPLATE_H } from '../model/ExportCore';
import { formatDateText } from '../model/ExportCore';
import { SpotlightStep } from './SpotlightOverlay';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { UIContext } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  ExportResult, ExportLine, SaveResult, safeFileName, resultText, machineTitleKey,
  EXPORT_PROGRESS_MIN_MS, EXPORT_TMP_DIR, EXPORT_BODY_LINES,
  assembleSheetText, assembleDossierText,
} from '../model/ExportCore';

const DOMAIN: number = 0x0000;
const TAG: string = 'ExportPage';
/** 第 13 批 ⑥：外观组缺省纸色（墨色缺省改由文档当前色带决定，见 templateInk）。 */
const PLATE_BG_DEFAULT: string = '#eee4ce';

const PHASE_IDLE: string = 'idle';
const PHASE_BUILDING: string = 'building';
const PHASE_SAVING: string = 'saving';
const PHASE_SHARING: string = 'sharing';
const PHASE_RESULT: string = 'result';
const PHASE_ERROR: string = 'error';
const PHASE_EMPTY: string = 'empty';

/** 一种导出格式。id 是回调 token（不随文案变），label/desc 全部走 string.json。 */
interface FormatSpec {
  id: string;
  label: Resource;
  desc: Resource;
  ext: string;
  utd: string;
}

const FORMATS: FormatSpec[] = [
  {
    id: 'image',
    label: $r('app.string.export_fmt_image'),
    desc: $r('app.string.export_fmt_image_desc'),
    ext: 'png',
    utd: 'general.png',
  },
  {
    id: 'pdf',
    label: $r('app.string.export_fmt_pdf'),
    desc: $r('app.string.export_fmt_pdf_desc'),
    ext: 'pdf',
    utd: 'general.pdf',
  },
  {
    id: 'text',
    label: $r('app.string.export_fmt_text'),
    desc: $r('app.string.export_fmt_text_desc'),
    ext: 'txt',
    utd: 'general.plain-text',
  },
];

/** 第 13 批 ⑥：一页的渲染计划（整篇/整卷宗统一口径；页码全局连续）。 */
interface PagePlan {
  docId: string;
  title: string;
  dateText: string;
  dossierName: string;
  /** 墨色系统批：逐行带 ribbon，模板按行上色。 */
  lines: ExportLine[];
  pageNo: number;
  pageTotal: number;
}

/** 一次构建的产物：字节＋（pdf 才有）沙箱内临时文件路径。 */
interface BuildOutcome {
  ok: boolean;
  bytes: ArrayBuffer | null;
  path: string;
  error: string;
}

@Component
export struct ExportPage {
  @Prop widthVp: number = 673.7;
  @Prop heightVp: number = 720;
  @Prop docId: string = '';
  /** 第 13 批 ⑥：导出范围来源 'paper' | 'doc' | 'dossier'（入口显式置，不留空）。 */
  @Prop scope: string = '';
  /** 第 13 批 ⑥：整卷宗导出时的卷宗 id（其它 scope 为空串）。 */
  @Prop dossierId: string = '';
  @Prop machineKind: string = '1920s-upright';
  /** 返回（页内返回按钮）；busy 时由本页拦下，不调用它。 */
  onBack: () => void = (): void => {};
  /** 保存/分享前问 Index：先 flushSave()，返回 false = 空文档（不可导出）。 */
  /** 第 13 批 ⑥：空态判定带范围（scope='dossier' 时不依赖 live docId）。 */
  onBeforeExport: (scope: string, dossierId: string) => boolean = (): boolean => true;
  onSaved: (format: string) => void = (): void => {};
  onShared: (format: string) => void = (): void => {};
  /** 第 3 批：busy 状态回传 Index（系统返回拦截用）。 */
  onBusyChange: (busy: boolean) => void = (busy: boolean): void => {};

  /** 第 13 批 ⑥：导出范围；由入口与空态决定（0=整篇首纸 / 1=逐纸……，见设计稿 §8.4）。 */
  /** 第 13 批 ⑥：范围 'paper' | 'doc' | 'dossier'，初值取 scope（'' → 'doc' 整篇）。 */
  @State range: string = '';
  /** 第 13 批 ⑥：生效的导出目标（优先模块级传递，兜底用挂载 props）。 */
  @State targetScope: string = '';
  @State targetDossierId: string = '';
  @State targetDocId: string = '';
  /** 第 13 批 ⑥：自定义区——内容组 5 开关。 */
  @State optTitle: boolean = true;
  @State optMachine: boolean = true;
  @State optDate: boolean = true;
  @State optBody: boolean = true;
  @State optPageNo: boolean = true;
  /** 第 13 批 ⑥：自定义区——外观组 3 开关。 */
  @State optPaper: boolean = true;
  @State optFont: boolean = true;
  @State optInk: boolean = true;
  /** 第 13 批 ⑥：自定义文件名（空＝用自动名）。 */
  @State nameDraft: string = '';
  @State picked: number = 1;
  @State previewOp: number = 0;
  @State rowN: number = 0;
  @State pressedRow: number = -1;
  @State btnPressed: string = '';
  /** idle | building | saving | sharing | result | error | empty */
  @State phase: string = PHASE_IDLE;
  /** 结果态资源键名（渲染时 if 分支映射到 $r；键名便于比较与单测）。 */
  @State resultKey: string = '';
  /** 失败标题资源键名（export_save_failed / export_share_failed）。 */
  @State failKey: string = 'export_save_failed';
  @State errorMsg: string = '';
  @State progressVisible: boolean = false;
  @State progressValue: number = 0;
  /** F16 模板渲染失败回退 preview 时，结果态补一行说明。 */
  @State templateFallback: boolean = false;
  /** 进入页面时算好的预览行（文本 + 色带；按行带色，跟文档色带）。 */
  @State previewLines: ExportLine[] = [];
  /** E1：当前范围下文档为空（预览仍显示空纸，额外加一行提示）。 */
  @State previewEmpty: boolean = false;
  @State docTitleState: string = '';
  @State dateText: string = '';
  /** 照片插入 封面批（C3）：含照片时导出前提示的弹窗与待续动作（save/share）。 */
  @State photoWarnVisible: boolean = false;
  @State photoWarnCount: number = 0;
  @State photoWarnAction: string = '';

  /** 本次页面写下的分享临时文件；aboutToDisappear 统一删。 */
  private tmpFiles: string[] = [];
  /** 第 13 批 ⑥：离屏逐纸渲染的当前页数据（非 @State：builder 一次性读取，无需触发重渲染）。 */
  private pageLines: ExportLine[] = [];
  private pageNo: number = 1;
  private pageTotal: number = 1;
  private pageTitle: string = '';
  private pageDate: string = '';
  private pageDossier: string = '';
  private progTimer: number = -1;
  private opStartMs: number = 0;
  private progressShownAt: number = 0;
  private disposed: boolean = false;

  aboutToAppear(): void {
    this.disposed = false;
    this.phase = PHASE_IDLE;
    // 第 13 批 ⑥：导出目标以模块级传递为准（@Prop 在「置状态＋立即压栈」时会拿到旧值）
    const tg: ExportTargetData = getExportTarget();
    this.targetScope = tg.scope.length > 0 ? tg.scope : this.scope;
    this.targetDossierId = tg.dossierId.length > 0 ? tg.dossierId : this.dossierId;
    this.targetDocId = tg.docId.length > 0 ? tg.docId : this.docId;
    // 第 13 批 ⑥：范围缺省整篇；非「当前纸」时 PNG 置灰并强制回 PDF（picked 0 → 1）
    this.range = this.targetScope.length === 0 ? 'doc' : this.targetScope;
    this.nameDraft = '';
    hilog.info(DOMAIN, TAG, 'export target scope=%{public}s dossier=%{public}s docId=%{public}s',
      this.targetScope, this.targetDossierId, this.targetDocId);
    if (this.range !== 'paper' && this.picked === 0) {
      this.picked = 1;
    }
    const d: DocData | null = this.targetDocId.length > 0 ? docStore.load(this.targetDocId) : null;
    this.refreshPreview();
    this.docTitleState = this.titleOf(d);
    this.dateText = this.templateDateText();
    // D6：入场 预览 200ms，三行格式间隔 60ms
    this.previewOp = 0;
    this.rowN = 0;
    setTimeout(() => { this.previewOp = 1; }, 30);
    for (let i = 0; i < 3; i++) {
      setTimeout(() => { this.rowN = i + 1; }, 200 + i * 60);
    }
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.stopTimer();
    this.cleanTmp();
  }

  /* --------------------------------------------------------------------- *
   * 文档 → 显示用字符串（只在进入页面时算一次）
   * --------------------------------------------------------------------- */

  private previewOf(d: DocData | null): ExportLine[] {
    const out: ExportLine[] = [];
    if (d === null) {
      return out;
    }
    for (let i = 0; i < d.lines.length; i++) {
      // 照片插入 正文批：照片行不进导出模板（v1 导出不含照片）。
      const ln: DocLine = d.lines[i];
      if (ln.photo !== undefined && ln.photo.length > 0) {
        continue;
      }
      out.push({ text: ln.text, ribbon: ln.ribbon as string });
    }
    return out;
  }

  private titleOf(d: DocData | null): string {
    if (d !== null) {
      for (let i = 0; i < d.lines.length; i++) {
        const t: string = d.lines[i].text.trim();
        if (t.length > 0) {
          return t.length > 24 ? t.substring(0, 24) : t;
        }
      }
    }
    return this.resolveString($r('app.string.doc_untitled'));
  }

  /** 第 13 批 ⑥：PNG 只在「当前纸」范围可用（整篇/整卷宗置灰）。 */
  private fmtDisabled(id: string): boolean {
    return id === 'image' && this.range !== 'paper';
  }

  /** 第 13 批 ⑥：范围切换后重算预览，并把 PNG 从「非当前纸」范围强制回 PDF。 */
  private refreshPreview(): void {
    const d: DocData | null = this.targetDocId.length > 0 ? docStore.load(this.targetDocId) : null;
    const rows: ExportLine[] = this.previewForRange(d);
    // 预览区高度固定：最多 16 行（与原单 Text 的 maxLines(16) 同口径）
    this.previewLines = rows.length > 16 ? rows.slice(0, 16) : rows;
    this.previewEmpty = this.isPreviewEmpty(d);
    if (this.range !== 'paper' && this.picked === 0) {
      this.picked = 1;
    }
  }

  /** E1：当前范围下是否有正文——空文档提示用，不改预览内容本身。 */
  private isPreviewEmpty(d: DocData | null): boolean {
    if (this.range === 'dossier' && this.targetDossierId.length > 0) {
      return docStore.listByDossier(this.targetDossierId).length === 0;
    }
    if (d === null) {
      return true;
    }
    const sheets: DocLine[][] = d.sheets === undefined ? [] : d.sheets;
    const first: DocLine[] = sheets.length > 0 ? sheets[0] : d.lines;
    for (let i = 0; i < first.length; i++) {
      if (first[i].text.trim().length > 0) {
        return false;
      }
    }
    return true;
  }

  /** 第 13 批 ⑥：预览跟随范围（当前纸 / 整篇 / 整卷宗；不跟随自定义开关）。 */
  private previewForRange(d: DocData | null): ExportLine[] {
    if (this.range === 'dossier' && this.targetDossierId.length > 0) {
      const docs: DocSummary[] = docStore.listByDossier(this.targetDossierId);
      const lines: ExportLine[] = [];
      for (const sum of docs) {
        const dd: DocData | null = docStore.load(sum.id);
        const sheets: DocLine[][] = dd === null || dd.sheets === undefined ? [] : dd.sheets;
        // 墨色系统批：整卷宗摘要行取该篇文档的当前色带（与导出口径一致）
        const ribbon: string = dd === null ? RibbonKind.BLACK as string : dd.meta.ribbon as string;
        lines.push({ text: sum.title + ' · ' + (sheets.length + 1).toString() + ' 纸', ribbon: ribbon });
      }
      if (lines.length > 16) {
        const head: ExportLine[] = [];
        for (let i = 0; i < 15; i++) {
          head.push(lines[i]);
        }
        head.push({ text: '……共 ' + lines.length.toString() + ' 篇', ribbon: RibbonKind.BLACK as string });
        return head;
      }
      if (lines.length > 0) {
        lines.push({ text: '', ribbon: RibbonKind.BLACK as string });
        lines.push({ text: '共 ' + lines.length.toString() + ' 篇', ribbon: RibbonKind.BLACK as string });
      }
      return lines;
    }
    if (d === null) {
      return [];
    }
    if (this.range === 'paper') {
      return this.previewOf(d);
    }
    const sheets: DocLine[][] = d.sheets === undefined ? [] : d.sheets;
    const first: DocLine[] = sheets.length > 0 ? sheets[0] : d.lines;
    const out: ExportLine[] = [];
    for (let i = 0; i < first.length; i++) {
      // 照片插入 正文批：照片行不占导出行（v1 导出不含照片）。
      const ln: DocLine = first[i];
      if (ln.photo !== undefined && ln.photo.length > 0) {
        continue;
      }
      out.push({ text: ln.text, ribbon: ln.ribbon as string });
    }
    out.push({ text: '', ribbon: RibbonKind.BLACK as string });
    out.push({ text: '共 ' + (sheets.length + 1).toString() + ' 纸', ribbon: RibbonKind.BLACK as string });
    return out;
  }

  /** 第 13 批 ⑥：最终文件名——自定义草稿优先（非法字符由 safeFileName 清掉，空则回落 '回车'）。 */
  private fileNameFor(ext: string): string {
    const draft: string = this.nameDraft.trim();
    const base: string = draft.length > 0 ? draft : this.docTitleState;
    return safeFileName(base.length > 0 ? base : '回车', ext, Date.now());
  }

  /** 第 13 批 ⑥：外观组——纸张底色（关＝白纸）。 */
  private templatePaperBg(): string {
    return this.optPaper ? PLATE_BG_DEFAULT : '#ffffff';
  }

  /** 第 13 批 ⑥：外观组——书写字体（关＝系统默认）。 */
  private templateFont(): string {
    return this.optFont ? this.fontFamilyOf() : '';
  }

  /**
   * 墨色系统批：外观组——墨色。
   * 开关开：缺省色取**文档当前色带**（正文再逐行按行 ribbon 上色，见 inkPerLine）；
   * 开关关：全黑（模板 inkPerLine=false，标题/正文一律 #000000）。
   */
  private templateInk(): string {
    return this.optInk ? findRibbon(this.currentRibbon()).inkColor : '#000000';
  }

  /** 文档当前色带：优先导出目标文档；整卷宗取首篇；都取不到回落黑色。 */
  private currentRibbon(): RibbonKind {
    let d: DocData | null = this.targetDocId.length > 0 ? docStore.load(this.targetDocId) : null;
    if (d === null && this.range === 'dossier' && this.targetDossierId.length > 0) {
      const docs: DocSummary[] = docStore.listByDossier(this.targetDossierId);
      if (docs.length > 0) {
        d = docStore.load(docs[0].id);
      }
    }
    return d === null ? RibbonKind.BLACK : d.meta.ribbon;
  }

  /** 预览行墨色：跟文档色带逐行取色（预览不跟随自定义开关，口径同第 13 批）。 */
  private previewInk(line: ExportLine): string {
    return findRibbon(line.ribbon as RibbonKind).inkColor;
  }

  /** 当前机型的书写字体族名（与打字机页一致；取不到回空串＝系统默认）。 */
  private fontFamilyOf(): string {
    const d: DocData | null = this.targetDocId.length > 0 ? docStore.load(this.targetDocId) : null;
    const kind: string = d === null ? this.machineKind : (d.meta.machine as string);
    const fam: string = CustomizeStore.fontFamily(kind);
    // F3/R31：未设置书写字体时回落默认 Courier Prime，「开」不再与「关」等价
    return fam.length > 0 ? fam : 'CourierPrime';
  }

  /** F3/R31：该机是否设置过书写字体（界面说明用）。 */
  private hasCustomFont(): boolean {
    const d: DocData | null = this.targetDocId.length > 0 ? docStore.load(this.targetDocId) : null;
    const kind: string = d === null ? this.machineKind : (d.meta.machine as string);
    return CustomizeStore.fontFamily(kind).length > 0;
  }

  /** 第 13 批 ⑥：整卷宗名（模板抬头用；非卷宗导出为空串）。 */
  private dossierNameOf(): string {
    if (this.targetDossierId.length === 0) {
      return '';
    }
    const list = dossierStore.list();
    for (const ds of list) {
      if (ds.id === this.targetDossierId) {
        return ds.name;
      }
    }
    return '';
  }

  /** 拆分一篇的逐纸行（归档纸在前＋当前纸最后）。墨色系统批：每行带 ribbon。 */
  private groupsOf(d: DocData | null): ExportLine[][] {
    const groups: ExportLine[][] = [];
    const sheets: DocLine[][] = d === null || d.sheets === undefined ? [] : d.sheets;
    for (let si = 0; si < sheets.length; si++) {
      const rows: ExportLine[] = [];
      for (const line of sheets[si]) {
        // 照片插入 正文批：照片行不进导出（TXT/PDF 均不含照片，也不留空行）。
        if (line.photo !== undefined && line.photo.length > 0) {
          continue;
        }
        rows.push({ text: line.text, ribbon: line.ribbon as string });
      }
      groups.push(rows);
    }
    const cur: ExportLine[] = [];
    if (d !== null) {
      for (const line of d.lines) {
        if (line.photo !== undefined && line.photo.length > 0) {
          continue;
        }
        cur.push({ text: line.text, ribbon: line.ribbon as string });
      }
    }
    groups.push(cur);
    return groups;
  }

  /** 墨色系统批：ExportLine[] → 纯文本行（TXT 导出不带色）。 */
  private textsOf(rows: ExportLine[]): string[] {
    const out: string[] = [];
    for (const line of rows) {
      out.push(line.text);
    }
    return out;
  }

  /** 墨色系统批：逐纸 ExportLine[][] → 逐纸 string[][]（TXT 导出用）。 */
  private textGroupsOf(groups: ExportLine[][]): string[][] {
    const out: string[][] = [];
    for (const g of groups) {
      out.push(this.textsOf(g));
    }
    return out;
  }

  /** 第 13 批 ⑥：逐页计划（整篇＝归档纸＋当前纸；整卷宗＝逐篇逐纸，页码全局连续）。 */
  private pagePlans(): PagePlan[] {
    const plans: PagePlan[] = [];
    if (this.range === 'dossier' && this.targetDossierId.length > 0) {
      const docs: DocSummary[] = docStore.listByDossier(this.targetDossierId);
      const dn: string = this.dossierNameOf();
      for (const sum of docs) {
        const dd: DocData | null = docStore.load(sum.id);
        const groups: ExportLine[][] = this.groupsOf(dd);
        const dateText: string = formatDateText(dd === null ? sum.createdAt : dd.meta.createdAt);
        for (let pi = 0; pi < groups.length; pi++) {
          plans.push({
            docId: sum.id, title: sum.title, dateText: dateText, dossierName: dn,
            lines: groups[pi], pageNo: 0, pageTotal: 0,
          });
        }
      }
    } else if (this.range === 'paper' && this.docId.length > 0) {
      // F3/A183：当前纸＝该篇归档纸之后的最后一组；单页，页码 1/1
      const dd: DocData | null = docStore.load(this.docId);
      const groups: ExportLine[][] = this.groupsOf(dd);
      const cur: ExportLine[] = groups.length > 0 ? groups[groups.length - 1] : [];
      const title: string = this.docTitleState.length > 0 ? this.docTitleState : this.titleOf(dd);
      plans.push({
        docId: this.docId, title: title, dateText: this.templateDateText(), dossierName: '',
        lines: cur, pageNo: 1, pageTotal: 1,
      });
    } else if (this.docId.length > 0) {
      const dd: DocData | null = docStore.load(this.docId);
      const groups: ExportLine[][] = this.groupsOf(dd);
      const title: string = this.docTitleState.length > 0 ? this.docTitleState : this.titleOf(dd);
      const dateText: string = this.templateDateText();
      for (let pi = 0; pi < groups.length; pi++) {
        plans.push({
          docId: this.docId, title: title, dateText: dateText, dossierName: '',
          lines: groups[pi], pageNo: 0, pageTotal: 0,
        });
      }
    }
    const total: number = plans.length;
    for (let i = 0; i < total; i++) {
      plans[i].pageNo = i + 1;
      plans[i].pageTotal = total;
    }
    return plans;
  }

  /** 第 13 批 ⑥：模板日期取文档 meta.createdAt（已批准的行为变更；无文档时回落当天）。 */
  private templateDateText(): string {
    const d: DocData | null = this.targetDocId.length > 0 ? docStore.load(this.targetDocId) : null;
    if (d === null) {
      return this.todayText();
    }
    return formatDateText(d.meta.createdAt);
  }

  private todayText(): string {
    const d: Date = new Date();
    const m: number = d.getMonth() + 1;
    const day: number = d.getDate();
    return d.getFullYear().toString() + '-' + (m < 10 ? '0' + m.toString() : m.toString()) +
      '-' + (day < 10 ? '0' + day.toString() : day.toString());
  }

  /** Resource → 本地化字符串（与 Index.resolveString 同口径；失败降级空串）。 */
  private resolveString(res: Resource): string {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx !== undefined && ctx !== null) {
        return ctx.resourceManager.getStringSync(res.id);
      }
    } catch (e) {
      // 资源缺失降级空串
    }
    return '';
  }

  /** 机名（PDF 抬头/日志用）：machineTitleKey → string.json 的本地化值。 */
  private machineLabel(): string {
    const ctx: common.UIAbilityContext | null = this.hostCtx();
    if (ctx === null) {
      return this.machineKind;
    }
    try {
      return ctx.resourceManager.getStringByNameSync(machineTitleKey(this.machineKind));
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'machineLabel resolve failed kind=%{public}s', this.machineKind);
      return this.machineKind;
    }
  }

  /* --------------------------------------------------------------------- *
   * 环境与临时目录
   * --------------------------------------------------------------------- */

  private hostCtx(): common.UIAbilityContext | null {
    const host = this.getUIContext().getHostContext();
    if (host === undefined || host === null) {
      return null;
    }
    return host as common.UIAbilityContext;
  }

  /** 分享/PDF 用的沙箱临时目录（filesDir/export-tmp）；失败返回空串。 */
  private ensureTmpDir(ctx: common.UIAbilityContext): string {
    try {
      const dir: string = ctx.filesDir + '/' + EXPORT_TMP_DIR;
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
      return dir;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'ensureTmpDir failed: %{public}s',
        err.message === undefined ? '' : err.message);
      return '';
    }
  }

  /** 写字节到沙箱文件；成功返回空串，失败返回原文错误。 */
  private writeBytes(path: string, data: ArrayBuffer): string {
    let file: fs.File | null = null;
    try {
      file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, data);
      return '';
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      const msg: string = err.message === undefined ? '' : err.message;
      hilog.error(DOMAIN, TAG, 'writeBytes failed path=%{public}s msg=%{public}s', path, msg);
      return msg.length > 0 ? msg : 'write failed';
    } finally {
      if (file !== null) {
        try {
          fs.closeSync(file);
        } catch (e2) {
          hilog.warn(DOMAIN, TAG, 'writeBytes close failed');
        }
      }
    }
  }

  /** aboutToDisappear：删掉本页写下的分享临时文件（失败只记日志）。 */
  private cleanTmp(): void {
    for (let i = 0; i < this.tmpFiles.length; i++) {
      const p: string = this.tmpFiles[i];
      try {
        fs.unlinkSync(p);
        hilog.info(DOMAIN, TAG, 'tmp cleaned path=%{public}s', p);
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'tmp clean failed path=%{public}s', p);
      }
    }
    this.tmpFiles = [];
  }

  /* --------------------------------------------------------------------- *
   * 状态机
   * --------------------------------------------------------------------- */

  private isBusy(): boolean {
    return this.phase === PHASE_BUILDING || this.phase === PHASE_SAVING ||
      this.phase === PHASE_SHARING;
  }

  private canExport(): boolean {
    return this.phase !== PHASE_EMPTY && !this.isBusy();
  }

  private currentFormat(): FormatSpec {
    return this.picked < 0 || this.picked >= FORMATS.length ? FORMATS[0] : FORMATS[this.picked];
  }

  private failWith(key: string, err: string): void {
    this.phase = PHASE_ERROR;
    this.failKey = key;
    this.errorMsg = err.length > 0 ? err : 'export failed';
    hilog.error(DOMAIN, TAG, 'export failed key=%{public}s err=%{public}s', key, this.errorMsg);
  }

  /**
   * 照片插入：按当前导出范围统计照片数（封面＋全部正文照片行；归档纸计入）。
   * 整卷宗范围把各篇相加。文案 N 由调用方格式化。
   */
  private photoCountForExport(): number {
    if (this.range === 'dossier') {
      if (this.targetDossierId.length === 0) {
        return 0;
      }
      const docs: DocSummary[] = docStore.listByDossier(this.targetDossierId);
      let n: number = 0;
      for (const sum of docs) {
        n += ExportService.coverPhotoCountOf(sum.id);
      }
      return n;
    }
    if (this.targetDocId.length === 0) {
      return 0;
    }
    return ExportService.coverPhotoCountOf(this.targetDocId);
  }

  /** 含照片则先弹提示并返回 true（本次导出暂停，等用户确认）。 */
  private warnPhotoIfNeeded(kind: string): boolean {
    const n: number = this.photoCountForExport();
    if (n <= 0) {
      return false;
    }
    this.photoWarnCount = n;
    this.photoWarnAction = kind;
    this.photoWarnVisible = true;
    hilog.info(DOMAIN, TAG, 'photo export warning shown count=%{public}s action=%{public}s',
      n.toString(), kind);
    return true;
  }

  /** 用户确认「继续导出」：按待续动作放行一次。 */
  private confirmPhotoWarn(): void {
    const action: string = this.photoWarnAction;
    this.photoWarnVisible = false;
    this.photoWarnAction = '';
    if (action === 'save') {
      this.runSave(true).catch((e: BusinessError) => {
        this.failWith('export_save_failed', e.message === undefined ? '' : e.message);
      });
    } else if (action === 'share') {
      this.runShare(true).catch((e: BusinessError) => {
        this.failWith('export_share_failed', e.message === undefined ? '' : e.message);
      });
    }
  }

  /** 保存：onBeforeExport → building → ExportService → FileHelper.saveBytes（ok/cancel/error）。 */
  private async runSave(skipPhotoWarn: boolean = false): Promise<void> {
    if (this.isBusy() || this.phase === PHASE_EMPTY) {
      return;
    }
    if (!skipPhotoWarn && this.warnPhotoIfNeeded('save')) {
      return;
    }
    if (!this.onBeforeExport(this.range, this.targetDossierId)) {
      this.phase = PHASE_EMPTY;
      hilog.info(DOMAIN, TAG, 'export blocked: empty document');
      return;
    }
    const ctx: common.UIAbilityContext | null = this.hostCtx();
    if (ctx === null) {
      this.failWith('export_save_failed', 'no context');
      return;
    }
    const fmt: FormatSpec = this.currentFormat();
    this.beginOp();
    this.phase = PHASE_BUILDING;
    hilog.info(DOMAIN, TAG, 'export save start format=%{public}s', fmt.id);
    try {
      const out: BuildOutcome = await this.buildFor(fmt);
      if (!out.ok) {
        this.failWith('export_save_failed', out.error);
        return;
      }
      const data: ArrayBuffer | null = out.bytes;
      if (data === null) {
        this.failWith('export_save_failed', 'no bytes');
        return;
      }
      this.phase = PHASE_SAVING;
      const name: string = this.fileNameFor(fmt.ext);
      const r: SaveResult = await FileHelper.saveBytes(ctx, name, fmt.ext, data);
      if (r.status === 'ok') {
        this.phase = PHASE_RESULT;
        this.resultKey = resultText(true, false);
        this.onSaved(fmt.id);
        hilog.info(DOMAIN, TAG, 'export save ok format=%{public}s uri=%{public}s', fmt.id, r.uri);
      } else if (r.status === 'cancel') {
        this.phase = PHASE_IDLE;
        hilog.info(DOMAIN, TAG, 'export save cancelled by user');
      } else {
        this.failWith('export_save_failed', r.error);
      }
    } finally {
      this.endOp();
    }
  }

  /** 分享：onBeforeExport → building → 写临时文件 → ShareService（已调起即成功）。 */
  private async runShare(skipPhotoWarn: boolean = false): Promise<void> {
    if (this.isBusy() || this.phase === PHASE_EMPTY) {
      return;
    }
    if (!skipPhotoWarn && this.warnPhotoIfNeeded('share')) {
      return;
    }
    if (!this.onBeforeExport(this.range, this.targetDossierId)) {
      this.phase = PHASE_EMPTY;
      hilog.info(DOMAIN, TAG, 'export blocked: empty document');
      return;
    }
    const ctx: common.UIAbilityContext | null = this.hostCtx();
    if (ctx === null) {
      this.failWith('export_share_failed', 'no context');
      return;
    }
    const fmt: FormatSpec = this.currentFormat();
    this.beginOp();
    this.phase = PHASE_BUILDING;
    hilog.info(DOMAIN, TAG, 'export share start format=%{public}s', fmt.id);
    try {
      const out: BuildOutcome = await this.buildFor(fmt);
      if (!out.ok) {
        this.failWith('export_share_failed', out.error);
        return;
      }
      let path: string = out.path;
      if (path.length === 0) {
        const data: ArrayBuffer | null = out.bytes;
        if (data === null) {
          this.failWith('export_share_failed', 'no bytes');
          return;
        }
        const dir: string = this.ensureTmpDir(ctx);
        if (dir.length === 0) {
          this.failWith('export_share_failed', 'no tmp dir');
          return;
        }
        path = dir + '/' + safeFileName(this.docTitleState, fmt.ext, Date.now());
        const werr: string = this.writeBytes(path, data);
        if (werr.length > 0) {
          this.failWith('export_share_failed', werr);
          return;
        }
        // 保留到 aboutToDisappear 统一清理（分享面板可能在后台读文件）
        this.tmpFiles.push(path);
      }
      this.phase = PHASE_SHARING;
      const sr: ShareResult = await ShareService.shareFile(ctx, path, fmt.utd);
      if (sr.shown) {
        this.phase = PHASE_RESULT;
        this.resultKey = resultText(false, true);
        this.onShared(fmt.id);
        hilog.info(DOMAIN, TAG, 'export share panel shown format=%{public}s path=%{public}s',
          fmt.id, path);
      } else {
        this.failWith('export_share_failed', sr.error);
      }
    } finally {
      this.endOp();
    }
  }

  /**
   * 按格式构建字节。
   * - 纯文本/PDF：ExportService 直接给字节；
   * - 图片：先走 F16 离屏模板（含机器框），失败回退现有 export_preview 快照（§5 R1）。
   */
  private async buildFor(fmt: FormatSpec): Promise<BuildOutcome> {
    if (fmt.id === 'text') {
      if (this.range === 'dossier' && this.targetDossierId.length > 0) {
        const docs: DocSummary[] = docStore.listByDossier(this.targetDossierId);
        const texts: string[] = [];
        for (const sum of docs) {
          const dd: DocData | null = docStore.load(sum.id);
          const groups: ExportLine[][] = this.groupsOf(dd);
          const archived: string[][] = groups.length > 0
            ? this.textGroupsOf(groups.slice(0, groups.length - 1)) : [];
          const cur: string[] = groups.length > 0 ? this.textsOf(groups[groups.length - 1]) : [];
          texts.push(assembleSheetText(archived, cur));
        }
        const rt: ExportResult = ExportService.buildTxtFromText(assembleDossierText(texts));
        return this.logOut('text', { ok: rt.ok, bytes: rt.bytes, path: '', error: rt.error });
      }
      // F3/R30：当前纸只出当前纸（归档纸最后一组），不再整篇
      if (this.range === 'paper') {
        const ddP: DocData | null = docStore.load(this.docId);
        const groupsP: ExportLine[][] = this.groupsOf(ddP);
        const curP: string[] = groupsP.length > 0 ? this.textsOf(groupsP[groupsP.length - 1]) : [];
        const rt: ExportResult = ExportService.buildTxtFromText(assembleSheetText([], curP));
        return this.logOut('text', { ok: rt.ok, bytes: rt.bytes, path: '', error: rt.error });
      }
      const r: ExportResult = ExportService.buildTxt(this.docId);
      return this.logOut('text', { ok: r.ok, bytes: r.bytes, path: '', error: r.error });
    }
    if (fmt.id === 'pdf') {
      const ctx: common.UIAbilityContext | null = this.hostCtx();
      const dir: string = ctx === null ? '' : this.ensureTmpDir(ctx);
      if (dir.length === 0) {
        return { ok: false, bytes: null, path: '', error: 'no tmp dir' };
      }
      const path: string = dir + '/' + this.fileNameFor('pdf');
      // 第 9 批 P1（用户真机反馈）：PDF 要**和图片导出同一视觉**（本机纸张＋机器框＋抬头），
      // 不再是一页默认字体的纯文本。做法＝先出 F16 模板 PNG，再把它铺进 A4 首页。
      // 第 13 批 ⑥：逐纸渲染（归档纸＋当前纸各一页），多页走 insertPageFromDocument 合并。
      const ui: UIContext = this.getUIContext();
      const plans: PagePlan[] = this.pagePlans();
      const total: number = plans.length;
      // 第 13 批 ⑥：自定义开关效果取证点（导出物验收用；开关不随预览）
      hilog.info(DOMAIN, TAG, 'export template vis=%{public}s machine=%{public}s date=%{public}s body=%{public}s page=%{public}s paper=%{public}s font=%{public}s ink=%{public}s pages=%{public}s',
        this.optTitle ? '1' : '0', this.optMachine ? '1' : '0', this.optDate ? '1' : '0',
        this.optBody ? '1' : '0', this.optPageNo ? '1' : '0',
        this.optPaper ? '1' : '0', this.optFont ? '1' : '0', this.optInk ? '1' : '0',
        total.toString());
      const pngPaths: string[] = [];
      let allOk: boolean = true;
      for (let pi = 0; pi < total; pi++) {
        const plan: PagePlan = plans[pi];
        this.pageLines = plan.lines.slice(0, EXPORT_BODY_LINES);
        this.pageNo = plan.pageNo;
        this.pageTotal = plan.pageTotal;
        this.pageTitle = plan.title;
        this.pageDate = plan.dateText;
        this.pageDossier = plan.dossierName;
        const t: ExportResult = await ExportService.buildPngTemplate(ui, plan.docId, this.machineKind,
          plan.title, plan.dateText, (): void => { this.templateBuilder(); });
        if (!t.ok || t.bytes === null) {
          hilog.warn(DOMAIN, TAG, 'pdf page %{public}s template failed: %{public}s',
            (pi + 1).toString(), t.error);
          allOk = false;
          break;
        }
        const pngPath: string = dir + '/' + safeFileName(this.docTitleState + '-' + (pi + 1).toString(),
          'png', Date.now());
        if (!ExportService.writeBytes(pngPath, t.bytes)) {
          hilog.warn(DOMAIN, TAG, 'pdf page %{public}s png write failed', (pi + 1).toString());
          allOk = false;
          break;
        }
        pngPaths.push(pngPath);
        this.tmpFiles.push(pngPath);
      }
      if (allOk && pngPaths.length > 0) {
        const r2: ExportResult = pngPaths.length > 1
          ? ExportService.buildPdfFromImages(pngPaths, path)
          : ExportService.buildPdfFromImage(pngPaths[0], path);
        if (r2.ok) {
          this.tmpFiles.push(path);
          hilog.info(DOMAIN, TAG, 'export pdf pages=%{public}s', pngPaths.length.toString());
          return this.logOut('pdf', { ok: true, bytes: r2.bytes, path: path, error: '' });
        }
        hilog.warn(DOMAIN, TAG, 'pdf image build failed, fallback to text: %{public}s', r2.error);
      } else {
        hilog.warn(DOMAIN, TAG, 'pdf template failed, fallback to text');
      }
      // 回退：仍用文字版（保证不会退化成空白页）
      const r: ExportResult = ExportService.buildPdf(this.docId, this.machineLabel(),
        this.docTitleState, this.dateText, path);
      if (r.ok) {
        this.tmpFiles.push(path);
      }
      return this.logOut('pdf', { ok: r.ok, bytes: r.bytes, path: r.ok ? path : '', error: r.error });
    }
    // 图片：F16 模板优先（含机器框）；当前纸取最后一组，整篇/整卷宗仍只出首纸
    const ui: UIContext = this.getUIContext();
    const imgPlans: PagePlan[] = this.pagePlans();
    const isPaper: boolean = this.range === 'paper';
    const pick: number = isPaper ? Math.max(0, imgPlans.length - 1) : 0;
    const plan0: PagePlan | null = imgPlans.length > pick ? imgPlans[pick] : null;
    this.pageLines = plan0 !== null ? plan0.lines.slice(0, EXPORT_BODY_LINES) : [];
    this.pageNo = plan0 !== null ? plan0.pageNo : 1;
    this.pageTotal = isPaper ? 1 : Math.max(1, imgPlans.length);
    this.pageTitle = plan0 !== null ? plan0.title : this.docTitleState;
    this.pageDate = plan0 !== null ? plan0.dateText : this.dateText;
    this.pageDossier = plan0 !== null ? plan0.dossierName : '';
    // F3 取证：图片用的是哪一页（验收看 page 与首行内容）
    hilog.info(DOMAIN, TAG, 'export image page=%{public}s/%{public}s lines=%{public}s first=%{public}s',
      this.pageNo.toString(), this.pageTotal.toString(), this.pageLines.length.toString(),
      this.pageLines.length > 0
        ? this.pageLines[0].text.substring(0, Math.min(8, this.pageLines[0].text.length)) : '');
    const t: ExportResult = await ExportService.buildPngTemplate(ui, this.docId, this.machineKind,
      this.docTitleState, this.dateText, (): void => { this.templateBuilder(); });
    if (t.ok) {
      return this.logOut('image', { ok: true, bytes: t.bytes, path: '', error: '' });
    }
    hilog.warn(DOMAIN, TAG, 'template failed, fallback to preview: %{public}s', t.error);
    const p: ExportResult = await ExportService.buildPngFromPreview(ui, 'export_preview');
    if (!p.ok) {
      return { ok: false, bytes: null, path: '', error: p.error };
    }
    this.templateFallback = true;
    return this.logOut('image', { ok: true, bytes: p.bytes, path: '', error: '' });
  }

  /** F3：导出产物取证（产物字节数入 hilog，验收用；不改产物）。 */
  private logOut(fmt: string, o: BuildOutcome): BuildOutcome {
    const n: number = o.bytes === null ? -1 : o.bytes.byteLength;
    hilog.info(DOMAIN, TAG, 'export out fmt=%{public}s range=%{public}s bytes=%{public}s',
      fmt, this.range, n.toString());
    return o;
  }

  /** 离屏模板 builder（createFromBuilder 要求组件作用域的 @Builder，服务拿不到）。 */
  @Builder
  templateBuilder() {
    // 第 7 批收尾（F16 修复）：离屏 builder 的根必须是**显式定尺容器**。
    // 直接放 ExportTemplate（其根已有 1080×1440）时，真机实测离屏渲染会被窗口约束
    // 成 640×1024vp，截出 1600×2560 px 的窗口图与裁切版式；这里再包一层定尺 Stack
    // 并把 clip 打开，让 createFromBuilder 拿到 1080×1440 的画布。
    Stack() {
      ExportTemplate({
        docId: this.docId,
        machineKind: this.machineKind,
        title: this.pageTitle,
        dateText: this.pageDate,
        dossierName: this.pageDossier,
        sheetLines: this.pageLines,
        pageNo: this.pageNo,
        pageTotal: this.pageTotal,
        paperBg: this.templatePaperBg(),
        fontFamily: this.templateFont(),
        inkColor: this.templateInk(),
        // 墨色系统批：开关开＝正文逐行按 ribbon 上色；关＝全黑（inkColor 已是 #000000）
        inkPerLine: this.optInk,
        visTitle: this.optTitle,
        visMachine: this.optMachine,
        visDate: this.optDate,
        visBody: this.optBody,
        visPageNo: this.optPageNo,
      })
    }
    .width(EXPORT_TEMPLATE_W)
    .height(EXPORT_TEMPLATE_H)
    .clip(true)
  }

  /* --------------------------------------------------------------------- *
   * 进度浮层：<300ms 不显示；显示后最少 300ms；结果态不淡出
   * --------------------------------------------------------------------- */

  private beginOp(): void {
    this.onBusyChange(true);
    this.opStartMs = Date.now();
    this.progressShownAt = 0;
    this.progressVisible = false;
    this.progressValue = 6;
    this.stopTimer();
    this.progTimer = setInterval(() => {
      if (this.disposed || !this.isBusy()) {
        return;
      }
      if (Date.now() - this.opStartMs >= EXPORT_PROGRESS_MIN_MS) {
        if (this.progressShownAt === 0) {
          this.progressShownAt = Date.now();
        }
        this.progressVisible = true;
        const v: number = this.progressValue + 6;
        this.progressValue = v > 92 ? 92 : v;
      }
    }, 120);
  }

  private stopTimer(): void {
    if (this.progTimer >= 0) {
      clearInterval(this.progTimer);
      this.progTimer = -1;
    }
  }

  private endOp(): void {
    this.onBusyChange(false);
    this.stopTimer();
    if (!this.progressVisible) {
      return;
    }
    const shownFor: number = Date.now() - this.progressShownAt;
    const wait: number = shownFor < EXPORT_PROGRESS_MIN_MS ? EXPORT_PROGRESS_MIN_MS - shownFor : 0;
    if (wait <= 0) {
      this.progressVisible = false;
      return;
    }
    setTimeout(() => {
      if (!this.disposed) {
        this.progressVisible = false;
      }
    }, wait);
  }

  /* --------------------------------------------------------------------- *
   * 返回拦截
   * --------------------------------------------------------------------- */

  private handleBack(): void {
    if (this.isBusy()) {
      hilog.info(DOMAIN, TAG, 'export busy, back ignored phase=%{public}s', this.phase);
      return;
    }
    this.onBack();
  }

  /* --------------------------------------------------------------------- *
   * 资源映射（渲染时 if 分支，避免把 Resource 存进状态比较）
   * --------------------------------------------------------------------- */

  private resultRes(): Resource {
    if (this.resultKey === 'export_result_shared') {
      return $r('app.string.export_result_shared');
    }
    if (this.resultKey === 'export_result_saved_shared') {
      return $r('app.string.export_result_saved_shared');
    }
    return $r('app.string.export_result_saved');
  }

  private failRes(): Resource {
    if (this.failKey === 'export_share_failed') {
      return $r('app.string.export_share_failed');
    }
    return $r('app.string.export_save_failed');
  }

  private phaseRes(): Resource {
    if (this.phase === PHASE_SAVING) {
      return $r('app.string.export_saving');
    }
    if (this.phase === PHASE_SHARING) {
      return $r('app.string.export_sharing');
    }
    return $r('app.string.export_building');
  }

  /* --------------------------------------------------------------------- *
   * 视图
   * --------------------------------------------------------------------- */

  /** 第 13 批 ⑥：自定义区（内容组 5 ＋ 外观组 3 ＋ 文件名），格式行之下、双按钮之上。 */
  @Builder
  customSection() {
    Column() {
      Text($r('app.string.export_custom_title')).fontSize(13)
        .fontColor('rgba(232,221,201,0.55)').width('100%').margin({ top: 14, bottom: 6 })
      // 文件名（可改；留空＝自动名）
      Row() {
        Text($r('app.string.export_opt_filename')).fontSize(14).fontColor('#e8ddc9').width(96)
        TextInput({ text: this.nameDraft, placeholder: this.docTitleState })
          .layoutWeight(1).height(36).fontSize(13)
          .backgroundColor('#241c16').borderRadius(8).fontColor('#e8ddc9')
          .placeholderColor('rgba(232,221,201,0.35)')
          .onChange((v: string) => { this.nameDraft = v === undefined ? '' : v; })
          .id('export__filename')
      }
      .width('100%').height(54)
      this.optRow($r('app.string.export_opt_title'), this.optTitle, (v: boolean) => { this.optTitle = v; })
      this.optRow($r('app.string.export_opt_machine'), this.optMachine, (v: boolean) => { this.optMachine = v; })
      this.optRow($r('app.string.export_opt_date'), this.optDate, (v: boolean) => { this.optDate = v; })
      this.optRow($r('app.string.export_opt_body'), this.optBody, (v: boolean) => { this.optBody = v; })
      this.optRow($r('app.string.export_opt_pageno'), this.optPageNo, (v: boolean) => { this.optPageNo = v; })
      Column().width('100%').height(1).backgroundColor('rgba(232,221,201,0.10)').margin({ top: 4, bottom: 4 })
      this.optRow($r('app.string.export_opt_paper'), this.optPaper, (v: boolean) => { this.optPaper = v; })
      this.optRow($r('app.string.export_opt_font'), this.optFont, (v: boolean) => { this.optFont = v; })
      if (!this.hasCustomFont()) {
        Text($r('app.string.export_opt_font_hint')).fontSize(11)
          .fontColor('rgba(232,221,201,0.45)').width('100%').margin({ bottom: 4 })
          .id('export__font_hint')
      }
      this.optRow($r('app.string.export_opt_ink'), this.optInk, (v: boolean) => { this.optInk = v; })
    }
    .width('100%').alignItems(HorizontalAlign.Start)
    .id('export__custom')
  }

  @Builder
  optRow(label: ResourceStr, on: boolean, setter: (v: boolean) => void) {
    Row() {
      Text(label).fontSize(14).fontColor('#e8ddc9').layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: on })
        .selectedColor('#c9a45c')
        .onChange((v: boolean) => { setter(v); })
    }
    .width('100%').height(46)
  }

  /** 第 13 批 ⑥：范围选择（当前纸／整篇／整卷宗；缺省整篇）。 */
  @Builder
  rangeRow() {
    Row() {
      this.rangeChip('paper', $r('app.string.export_range_paper'))
      this.rangeChip('doc', $r('app.string.export_range_doc'))
      if (this.targetDossierId.length > 0) {
        this.rangeChip('dossier', $r('app.string.export_range_dossier'))
      }
    }
    .width('100%')
    .margin({ top: 12, bottom: 4 })
  }

  @Builder
  rangeChip(key: string, label: ResourceStr) {
    Text(label)
      .fontSize(14)
      .fontColor(this.range === key ? '#e8ddc9' : 'rgba(232,221,201,0.55)')
      .layoutWeight(1).height(40).textAlign(TextAlign.Center)
      .borderRadius(28)
      .backgroundColor(this.range === key ? '#2e2620' : '#241c16')
      .border({ width: 1, color: this.range === key ? '#c9a45c' : 'rgba(232,221,201,0.12)' })
      .onClick(() => {
        if (this.isBusy() || this.range === key) {
          return;
        }
        this.range = key;
        this.refreshPreview();
      })
  }

  @Builder
  formatRows() {
    Column() {
      ForEach(FORMATS, (f: FormatSpec, idx: number) => {
        Row() {
          Column() {
            Text(f.label).fontSize(17).fontWeight(FontWeight.Bold)
              .fontColor(this.fmtDisabled(f.id) ? 'rgba(232,221,201,0.3)' : '#e8ddc9')
            Text(f.desc).fontSize(12).fontColor('rgba(232,221,201,0.6)').margin({ top: 4 })
            if (this.fmtDisabled(f.id)) {
              Text($r('app.string.export_range_png_hint')).fontSize(11)
                .fontColor('rgba(232,221,201,0.4)').margin({ top: 2 })
            }
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          AppIcon({ kind: 'chevron', iconSize: 18, color: 'rgba(232,221,201,0.6)' })
        }
        .width('100%').height(110).padding({ left: 16, right: 16 })
        .backgroundColor(this.picked === idx ? '#2e2620' : '#241c16')
        .animation({ duration: 100 })
        .scale({ x: this.pressedRow === idx ? 0.97 : 1, y: this.pressedRow === idx ? 0.97 : 1 })
        .animation({ duration: 120, curve: Curve.EaseOut })
        .onTouch((e: TouchEvent) => {
          if (e.type === TouchType.Down) {
            this.pressedRow = idx;
          } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
            this.pressedRow = -1;
          }
        })
        .opacity(this.rowN > idx ? 1 : 0)
        .animation({ duration: 180, curve: Curve.EaseOut })
        .onClick(() => {
          if (this.isBusy() || this.fmtDisabled(f.id)) {
            return;
          }
          this.picked = idx;
        })
      }, (f: FormatSpec, idx: number) => 'fmt' + idx.toString())
    }
    .width('100%')
    .borderRadius(12)
    .clip(true)
  }

  /** 结果/错误/空态行（常驻；不自动消失）。 */
  @Builder
  statusArea() {
    Column() {
      if (this.phase === PHASE_RESULT) {
        Text(this.resultRes()).fontSize(13).fontColor('#c9a45c')
        if (this.templateFallback) {
          Text($r('app.string.export_template_fallback'))
            .fontSize(11).fontColor('rgba(232,221,201,0.55)').margin({ top: 4 })
        }
      } else if (this.phase === PHASE_ERROR) {
        Text(this.failRes()).fontSize(13).fontColor('#d98a7c')
        Text(this.errorMsg).fontSize(11).fontColor('rgba(232,221,201,0.55)')
          .margin({ top: 4 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      } else if (this.phase === PHASE_EMPTY) {
        Text($r('app.string.export_empty')).fontSize(12).fontColor('rgba(232,221,201,0.6)')
      }
    }
    .width('100%').padding({ left: 20, right: 20 }).alignItems(HorizontalAlign.Center)
  }

  @Builder
  actionButtons() {
    Row() {
      // 主：保存到本地
      Row() {
        Text($r('app.string.export_save'))
          .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#e8ddc9')
      }
      .height(56).layoutWeight(1).justifyContent(FlexAlign.Center)
      .borderRadius(28).backgroundColor('#2e2620')
      .scale({ x: this.btnPressed === 'save' ? 0.97 : 1, y: this.btnPressed === 'save' ? 0.97 : 1 })
      .animation({ duration: 120, curve: Curve.EaseOut })
      .opacity(this.canExport() ? 1 : 0.45)
      .enabled(this.canExport())
      .onTouch((e: TouchEvent) => { this.pressBtn('save', e); })
      .onClick(() => {
        hilog.info(DOMAIN, TAG, 'save btn click can=%{public}s phase=%{public}s range=%{public}s',
          this.canExport() ? 'y' : 'n', this.phase, this.range);
        this.runSave().catch((e: BusinessError) => {
          this.failWith('export_save_failed', e.message === undefined ? '' : e.message);
        });
      })

      Column().width(12)

      // 次：分享（描边，不抢主按钮）
      Row() {
        Text($r('app.string.export_share'))
          .fontSize(17).fontColor('rgba(232,221,201,0.88)')
      }
      .height(56).layoutWeight(1).justifyContent(FlexAlign.Center)
      .borderRadius(28).border({ width: 1, color: 'rgba(232,221,201,0.32)' })
      .scale({ x: this.btnPressed === 'share' ? 0.97 : 1, y: this.btnPressed === 'share' ? 0.97 : 1 })
      .animation({ duration: 120, curve: Curve.EaseOut })
      .opacity(this.canExport() ? 1 : 0.45)
      .enabled(this.canExport())
      .onTouch((e: TouchEvent) => { this.pressBtn('share', e); })
      .onClick(() => {
        this.runShare().catch((e: BusinessError) => {
          this.failWith('export_share_failed', e.message === undefined ? '' : e.message);
        });
      })
      .id('export__share_btn')
    }
    .width('100%').padding({ left: 20, right: 20 }).margin({ bottom: 8 })
    .id('export__actions')
  }

  private pressBtn(kind: string, e: TouchEvent): void {
    if (e.type === TouchType.Down) {
      this.btnPressed = kind;
    } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
      this.btnPressed = '';
    }
  }

  @Builder
  progressOverlay() {
    Column() {
      Text(this.phaseRes()).fontSize(13).fontColor('#e8ddc9')
      Progress({ value: this.progressValue, total: 100, type: ProgressType.Linear })
        .width(180).height(4).color('#c9a45c').margin({ top: 12 })
    }
    .width(220).padding(16).borderRadius(8).backgroundColor('rgba(20,16,12,0.92)')
  }

  @Builder
  body() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        Scroll() {
          Column() {
            // 纸面预览：当前文档第一页（不可点、不可编辑）
            Stack({ alignContent: Alignment.TopStart }) {
              Image($rawfile('paper/paper-letter.jpg'))
                .width('100%').height(480).objectFit(ImageFit.Cover).borderRadius(12)
              // 墨色系统批：预览逐行按文档色带上色（不再整段写死 #1a1a1a）
              Column() {
                ForEach(this.previewLines, (line: ExportLine, i: number) => {
                  Text(line.text.length > 0 ? line.text : ' ')
                    .fontSize(12).lineHeight(22).fontColor(this.previewInk(line))
                    .width('100%')
                }, (line: ExportLine, i: number) => i.toString() + ':' + line.text + ':' + line.ribbon)
              }
              .width('100%').padding({ left: 22, right: 22, top: 26 })
              .alignItems(HorizontalAlign.Start)
              // E1：空文档提示（预览仍显示空纸）
              if (this.previewEmpty) {
                Text($r('app.string.export_empty_hint'))
                  .fontSize(12).fontColor('rgba(26,26,26,0.55)')
                  .width('100%').padding({ left: 22, right: 22 })
                  .position({ x: 0, y: 60 })
                  .id('export_preview__empty')
              }
            }
            .id('export_preview')
            .width('100%').height(480).clip(true).borderRadius(12)
            .opacity(this.previewOp)
            .animation({ duration: 200, curve: Curve.EaseOut })

            Column().width('100%').height(16)

            this.rangeRow()

            this.formatRows()

            this.customSection()
          }
          .width('100%').padding({ left: 20, right: 20 })
        }
        .id('export__formats')
        .layoutWeight(1).width('100%').scrollBar(BarState.Off)

        this.statusArea()

        // §2.10 第 7 条：小字在按钮上方；按钮行底距 = bottomInset（PageShell 内容区 padding 承担）
        Text($r('app.string.guide_export_hint'))
          .fontSize(12).fontColor('rgba(232,221,201,0.4)')
          .width('100%').textAlign(TextAlign.Center)
          .margin({ top: 10, bottom: 8 })

        this.actionButtons()
      }
      .width('100%').height('100%')

      if (this.progressVisible) {
        this.progressOverlay()
      }
    }
    .width('100%').height('100%')
  }

  /** 照片插入 封面批（C3）：含照片时的导出提示（确认后继续，取消不动状态）。 */
  @Builder
  photoWarnBody() {
    Column() {
      Text($r('app.string.photo_export_warning', this.photoWarnCount))
        .fontSize(15).fontColor('#e8ddc9').width('100%')
      Text($r('app.string.photo_export_continue')).fontSize(15).fontColor('#c9a45c')
        .id('export__photo_warn_confirm')
        .width('100%').textAlign(TextAlign.Center).margin({ top: 20 })
        .onClick(() => { this.confirmPhotoWarn(); })
      Text($r('app.string.cancel')).fontSize(15).fontColor('rgba(232,221,201,0.6)')
        .id('export__photo_warn_cancel')
        .width('100%').textAlign(TextAlign.Center).margin({ top: 16 })
        .onClick(() => {
          this.photoWarnVisible = false;
          this.photoWarnAction = '';
        })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      PageShell({
          guidePage: 'export',
        widthVp: this.widthVp,
        heightVp: this.heightVp,
        title: $r('app.string.page_export'),
        onBack: () => { this.handleBack(); },
        subtitle: $r('app.string.guide_export_hint'),
        showSubtitle: true,
        content: (): void => { this.body() },
      })
      AppDialog({
        visible: this.photoWarnVisible,
        widthVp: this.widthVp,
        heightVp: this.heightVp,
        onClose: () => {
          this.photoWarnVisible = false;
          this.photoWarnAction = '';
        },
        content: (): void => { this.photoWarnBody() },
      })
    }
    .width(this.widthVp).height(this.heightVp)
  }
}

/** Export 页首次引导（与功能同处一源；文案键见 string.json）。 */
export function guideStepsForExport(): SpotlightStep[] {
  return [
    { text: $r('app.string.guide_export_1'), anchorId: 'export__formats' },
    { text: $r('app.string.guide_export_2'), anchorId: 'export__actions' },
    { text: $r('app.string.guide_export_3'), anchorId: 'export__share_btn' },
  ];
}