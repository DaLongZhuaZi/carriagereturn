/**
 * 回车 · 文档模型内核（纯逻辑，零平台依赖）
 *
 * 单独成文件的理由：本模块不 import 任何 @kit.* / @ohos.*，
 * 因此可以在本地单测（entry/src/test/LocalUnit.test.ets）里直接跑，
 * 不需要真机或模拟器。存储 I/O 在 services/DocStore.ets。
 *
 * 硬约束：文档按行存数组 + 元数据 JSON（技术架构设计 §2），绝不存图片。
 */

import { CursorPos, DocData, DocLine, DocMeta, MachineKind, PaperFont, PaperKind, RibbonKind, RibbonRun } from './DocModel';
import { DEFAULT_FONT, DEFAULT_MACHINE, DEFAULT_PAPER, DEFAULT_RIBBON } from './MachineCatalog';

/** 行内文本编辑结果，供上层决定是否触发行末预告铃。 */
export interface EditOutcome {
  /** 是否真的改变了文档内容。 */
  changed: boolean;
  /** 是否应响行末预告铃（距右边界约 8 字，且本行此前没响过）。 */
  marginBell: boolean;
  /** 是否发生了换行（上层做纸张弹簧上移 + 叮声）。 */
  lineBreak: boolean;
  /**
   * 照片插入 正文批：本次退格删掉的整行照片路径。
   * 非空时由 Index 调 DocStore.deletePhotoFile 删文件（槽位独占，无引用检查）。
   */
  removedPhoto?: string;
  /** 照片插入 正文批：本次退格只选中照片行（第一步删除），文档内容未变，界面需重绘高亮。 */
  photoSelected?: boolean;
}

export function emptyDoc(): DocData {
  const now: number = Date.now();
  const meta: DocMeta = {
    machine: DEFAULT_MACHINE,
    paper: DEFAULT_PAPER,
    ribbon: DEFAULT_RIBBON,
    font: DEFAULT_FONT,
    createdAt: now,
    updatedAt: now,
  };
  const lines: DocLine[] = [{ text: '', ribbon: DEFAULT_RIBBON }];
  return { lines: lines, cursor: { line: 0, offset: 0 }, meta: meta };
}

/**
 * 文档内存模型。所有编辑返回 EditOutcome，绝不静默吞掉输入。
 *
 * 光标语义：cursor.offset 是"插入点"，0 表示该行最前，text.length 表示行尾。
 * 跨行退格：行首退格把本行并入上一行（对齐真实打字机行为）。
 */
export class DocModel {
  private lines: DocLine[] = [{ text: '', ribbon: DEFAULT_RIBBON }];
  private cursorPos: CursorPos = { line: 0, offset: 0 };
  private meta: DocMeta = emptyDoc().meta;
  /** 已响过预告铃的行号，避免同一行反复响。 */
  private bellRungLines: Set<number> = new Set<number>();
  /** P0-3：所属卷宗 id（null＝未归档）。构造接住、toDocData 带回，否则存盘时丢归属。 */
  private dossierId: string | null = null;
  /** 第 13 批 ⑥：归档纸（换纸时把旧纸 push 进来；构造接住、toDocData 带回，否则存盘丢归档）。 */
  private sheets: DocLine[][] = [];
  /**
   * 照片插入 正文批（两步删除）：当前被选中的照片行下标，-1＝无选中。
   * 第一次退格只选中（2vp 金色描边），第二次退格才删行删文件；任何其它编辑入口清除。
   */
  private photoSelLine: number = -1;
  /** 删掉选中照片行后光标落点（按删除后的行号计）。 */
  private photoSelReturnLine: number = -1;
  private photoSelReturnOffset: number = 0;

  constructor(data?: DocData) {
    if (data !== undefined) {
      const src: DocLine[] = data.lines.length > 0 ? data.lines : [{ text: '', ribbon: DEFAULT_RIBBON }];
      // 照片插入 正文批（M15）：读盘归一化——photo 非空即照片行，忽略同行 text。
      this.lines = this.normalizeLines(src);
      this.cursorPos = this.clampCursor(data.cursor);
      this.meta = data.meta;
      this.dossierId = data.dossierId === undefined ? null : data.dossierId;
      this.sheets = data.sheets === undefined ? [] : data.sheets;
    }
  }

  /** 逐行归一化：照片行 text 一律清空；runs 长度对不上时丢弃（老文档单色行行为不变）。 */
  private normalizeLines(src: DocLine[]): DocLine[] {
    const out: DocLine[] = [];
    for (const line of src) {
      if (line.photo !== undefined && line.photo.length > 0) {
        out.push({ text: '', ribbon: line.ribbon, photo: line.photo });
      } else {
        const runs: RibbonRun[] | undefined = this.validRuns(line);
        const next: DocLine = { text: line.text, ribbon: line.ribbon };
        if (runs !== undefined) {
          next.runs = runs;
          next.ribbon = runs[0].ribbon;
        }
        if (line.soft === true) {
          next.soft = true;
        }
        out.push(next);
      }
    }
    return out;
  }

  /** 校验行内分段：段数非空、每段 n>0、总和等于 text 长度；否则返回 undefined（按整行单色）。 */
  private validRuns(line: DocLine): RibbonRun[] | undefined {
    const src: RibbonRun[] | undefined = line.runs;
    if (src === undefined || src.length === 0) {
      return undefined;
    }
    const out: RibbonRun[] = [];
    let total: number = 0;
    for (const r of src) {
      if (r.n <= 0) {
        return undefined;
      }
      out.push({ n: r.n, ribbon: r.ribbon });
      total += r.n;
    }
    if (total !== line.text.length) {
      return undefined;
    }
    return out;
  }

  /** 该行的分段（未写 runs 时用整行 ribbon 折算）；空行返回空数组。 */
  private runsOf(line: DocLine): RibbonRun[] {
    const valid: RibbonRun[] | undefined = this.validRuns(line);
    if (valid !== undefined) {
      return valid;
    }
    if (line.text.length > 0) {
      return [{ n: line.text.length, ribbon: line.ribbon }];
    }
    return [];
  }

  /** 写回分段：合并相邻同色段；只剩一段时省略 runs（保持老格式）。 */
  private applyRuns(line: DocLine, runs: RibbonRun[]): void {
    const merged: RibbonRun[] = [];
    for (const r of runs) {
      if (r.n <= 0) {
        continue;
      }
      if (merged.length > 0 && merged[merged.length - 1].ribbon === r.ribbon) {
        merged[merged.length - 1].n = merged[merged.length - 1].n + r.n;
      } else {
        merged.push({ n: r.n, ribbon: r.ribbon });
      }
    }
    if (merged.length === 0) {
      line.runs = undefined;
      return;
    }
    line.ribbon = merged[0].ribbon;
    if (merged.length === 1) {
      line.runs = undefined;
    } else {
      line.runs = merged;
    }
  }

  /** 在分段 offset 处插入 n 个指定墨色字符。 */
  private insertIntoRuns(runs: RibbonRun[], offset: number, n: number,
    ribbon: RibbonKind): RibbonRun[] {
    const out: RibbonRun[] = [];
    let pos: number = 0;
    let inserted: boolean = false;
    for (const r of runs) {
      const start: number = pos;
      const end: number = pos + r.n;
      if (!inserted && offset <= end) {
        if (offset > start) {
          out.push({ n: offset - start, ribbon: r.ribbon });
        }
        out.push({ n: n, ribbon: ribbon });
        inserted = true;
        if (end > offset) {
          out.push({ n: end - offset, ribbon: r.ribbon });
        }
      } else {
        out.push({ n: r.n, ribbon: r.ribbon });
      }
      pos = end;
    }
    if (!inserted) {
      out.push({ n: n, ribbon: ribbon });
    }
    return out;
  }

  /** 从分段中删掉下标 at 的一个字符。 */
  private removeFromRuns(runs: RibbonRun[], at: number): RibbonRun[] {
    const out: RibbonRun[] = [];
    let pos: number = 0;
    let removed: boolean = false;
    for (const r of runs) {
      const start: number = pos;
      const end: number = pos + r.n;
      if (!removed && at >= start && at < end) {
        const before: number = at - start;
        const after: number = end - at - 1;
        if (before > 0) {
          out.push({ n: before, ribbon: r.ribbon });
        }
        if (after > 0) {
          out.push({ n: after, ribbon: r.ribbon });
        }
        removed = true;
      } else {
        out.push({ n: r.n, ribbon: r.ribbon });
      }
      pos = end;
    }
    return out;
  }

  /** 在 offset 处把分段切成前后两段。 */
  private splitRuns(runs: RibbonRun[], offset: number): RibbonRun[][] {
    const head: RibbonRun[] = [];
    const tail: RibbonRun[] = [];
    let pos: number = 0;
    for (const r of runs) {
      const start: number = pos;
      const end: number = pos + r.n;
      if (end <= offset) {
        head.push({ n: r.n, ribbon: r.ribbon });
      } else if (start >= offset) {
        tail.push({ n: r.n, ribbon: r.ribbon });
      } else {
        const left: number = offset - start;
        head.push({ n: left, ribbon: r.ribbon });
        tail.push({ n: r.n - left, ribbon: r.ribbon });
      }
      pos = end;
    }
    return [head, tail];
  }

  /** 该行是否照片行（photo 非空）。 */
  private isPhotoLine(index: number): boolean {
    if (index < 0 || index >= this.lines.length) {
      return false;
    }
    const photo: string | undefined = this.lines[index].photo;
    return photo !== undefined && photo.length > 0;
  }

  /** 当前选中的照片行下标（-1＝无选中），供渲染层画金色描边。 */
  getSelectedPhotoLine(): number {
    return this.photoSelLine;
  }

  private clearPhotoSelection(): void {
    this.photoSelLine = -1;
    this.photoSelReturnLine = -1;
    this.photoSelReturnOffset = 0;
  }

  /** 第一步删除：只选中照片行（高亮），不删行、不删文件。 */
  private selectPhotoLine(index: number, returnLine: number, returnOffset: number): EditOutcome {
    this.photoSelLine = index;
    this.photoSelReturnLine = returnLine;
    this.photoSelReturnOffset = returnOffset;
    this.cursorPos = { line: index, offset: 0 };
    return { changed: false, marginBell: false, lineBreak: false, photoSelected: true };
  }

  /** 第二步删除：删掉选中的照片行并回填 removedPhoto，光标落到预先算好的落点。 */
  private deleteSelectedPhoto(): EditOutcome {
    const index: number = this.photoSelLine;
    const removed: DocLine = this.lines[index];
    const path: string = removed.photo === undefined ? '' : removed.photo;
    this.lines.splice(index, 1);
    if (this.lines.length === 0) {
      this.lines = [{ text: '', ribbon: this.meta.ribbon }];
    }
    let rl: number = this.photoSelReturnLine;
    let ro: number = this.photoSelReturnOffset;
    if (rl < 0) {
      rl = 0;
      ro = 0;
    }
    if (rl >= this.lines.length) {
      rl = this.lines.length - 1;
    }
    if (ro > this.lines[rl].text.length) {
      ro = this.lines[rl].text.length;
    }
    this.cursorPos = { line: rl, offset: ro };
    this.bellRungLines = this.shiftBellLines(index);
    this.clearPhotoSelection();
    this.meta.updatedAt = Date.now();
    return { changed: true, marginBell: false, lineBreak: false, removedPhoto: path };
  }


  getDossierId(): string | null {
    return this.dossierId;
  }

  setDossierId(id: string | null): void {
    this.dossierId = id;
  }

  getLines(): DocLine[] {
    return this.lines;
  }

  /** 第 13 批 ⑥：归档纸（只读快照，供导出/测试）。 */
  getSheets(): DocLine[][] {
    return this.sheets;
  }

  /** 第 13 批 ⑥：换纸前把当前纸整页归档（调用方保证只有「有内容」时调用）。 */
  pushSheet(lines: DocLine[]): void {
    this.sheets.push(lines);
  }

  /** 换纸：清空为一张空白新纸（单空行、光标归零）。 */
  clear(): void {
    this.lines = [{ text: '', ribbon: DEFAULT_RIBBON }];
    this.cursorPos = { line: 0, offset: 0 };
    this.bellRungLines.clear();
    this.clearPhotoSelection();
  }

  getCursor(): CursorPos {
    return this.cursorPos;
  }

  getMeta(): DocMeta {
    return this.meta;
  }

  setMachine(kind: MachineKind): void {
    this.meta.machine = kind;
  }

  setPaper(kind: PaperKind): void {
    this.meta.paper = kind;
  }

  setFont(font: PaperFont): void {
    this.meta.font = font;
  }

  setRibbon(kind: RibbonKind): void {
    this.meta.ribbon = kind;
  }

  /**
   * 照片插入 封面批：设置封面照片（沙箱绝对路径）。
   * 归整篇文档元数据，不归某页纸；空串按清空处理。
   */
  setCoverPhoto(path: string): void {
    this.meta.coverPhoto = path.length > 0 ? path : undefined;
    this.meta.updatedAt = Date.now();
  }

  /** 照片插入 封面批：清空封面照片（老文档缺省即无照片，JSON 自动省略该字段）。 */
  clearCoverPhoto(): void {
    this.meta.coverPhoto = undefined;
    this.meta.updatedAt = Date.now();
  }

  /** 当前文档是否只有一行且为空（用于判断"新纸"）。照片行即使无字也算有内容。 */
  isEmpty(): boolean {
    return this.lines.length === 1 && this.lines[0].text.length === 0 && !this.isPhotoLine(0);
  }

  /** 全文字符数（成就系统累计字数口径用，阶段3）。 */
  charCount(): number {
    let n: number = 0;
    for (const line of this.lines) {
      n += line.text.length;
    }
    return n;
  }

  /**
   * 插入字符到光标处（单字符；中文走逐字落字时上层逐次调用）。
   *
   * @param ch 非空单字符
   * @param charsPerLine 当前纸面一行可容纳的字符数估算（用于行末预告铃）
   */
  insertText(ch: string, charsPerLine: number): EditOutcome {
    if (ch.length === 0) {
      return { changed: false, marginBell: false, lineBreak: false };
    }
    this.clearPhotoSelection();
    let lineIndex: number = this.cursorPos.line;
    // 照片插入 正文批：在照片行上打字不在照片行里写字——在其后新建空文字行，光标进新行再落字。
    let createdLine: boolean = false;
    if (this.isPhotoLine(lineIndex)) {
      const created: DocLine = { text: '', ribbon: this.meta.ribbon };
      this.lines.splice(lineIndex + 1, 0, created);
      this.cursorPos = { line: lineIndex + 1, offset: 0 };
      this.bellRungLines = this.shiftBellLines(lineIndex + 1, 1);
      lineIndex = lineIndex + 1;
      createdLine = true;
    }
    let line: DocLine = this.lines[lineIndex];
    // 墨色系统批：空行尚无可见落字，整行跟随当前色带——否则「先切拨片、再落第一个字」
    // 会沿用建行时的旧色带。已有文字的字符各自保留原墨色（见 DocLine.runs），
    // 新落的字永远用当前色带：同一行内拨色带后继续打字，新字立即变色，旧字不变。
    if (line.text.length === 0) {
      line.ribbon = this.meta.ribbon;
      line.runs = undefined;
    }
    const offset: number = this.cursorPos.offset;
    const nextRuns: RibbonRun[] = this.insertIntoRuns(
      this.runsOf(line), offset, ch.length, this.meta.ribbon);
    line.text = line.text.substring(0, offset) + ch + line.text.substring(offset);
    this.applyRuns(line, nextRuns);
    this.cursorPos = { line: lineIndex, offset: offset + ch.length };
    this.meta.updatedAt = Date.now();

    let ring: boolean = false;
    const remaining: number = charsPerLine - this.cursorPos.offset;
    if (remaining <= 8 && remaining > 0 && !this.bellRungLines.has(lineIndex)) {
      this.bellRungLines.add(lineIndex);
      ring = true;
    }
    return { changed: true, marginBell: ring, lineBreak: createdLine };
  }

  /** 在当前行插入一个空格并前进光标。 */
  insertSpace(charsPerLine: number): EditOutcome {
    return this.insertText(' ', charsPerLine);
  }

  /**
   * 退格删左侧。行首退格把本行并入上一行。
   * 中文"无预编辑时 deleteLeft 才删正文"的语义由输入法通道层保证，本类只执行删除。
   */
  backspace(): EditOutcome {
    const lineIndex: number = this.cursorPos.line;
    const offset: number = this.cursorPos.offset;
    // 照片插入 正文批（两步删除）：已选中的照片行，第二次退格才真正删除。
    if (this.photoSelLine >= 0) {
      return this.deleteSelectedPhoto();
    }
    // 光标在照片行上：第一次退格只选中/高亮，光标留在该行 offset 0。
    if (this.isPhotoLine(lineIndex)) {
      let rl: number = lineIndex - 1;
      let ro: number = 0;
      if (rl >= 0) {
        ro = this.lines[rl].text.length;
      } else {
        rl = 0;
      }
      return this.selectPhotoLine(lineIndex, rl, ro);
    }
    const line: DocLine = this.lines[lineIndex];
    if (offset > 0) {
      const nextRuns: RibbonRun[] = this.removeFromRuns(this.runsOf(line), offset - 1);
      line.text = line.text.substring(0, offset - 1) + line.text.substring(offset);
      this.applyRuns(line, nextRuns);
      this.cursorPos = { line: lineIndex, offset: offset - 1 };
      this.meta.updatedAt = Date.now();
      return { changed: true, marginBell: false, lineBreak: false };
    }
    if (lineIndex === 0) {
      return { changed: false, marginBell: false, lineBreak: false };
    }
    // 照片插入 正文批：文字行行首且上一行是照片行——第一次退格选中上一照片行，不合并。
    // 第二次删除后，当前文字行前移一位，光标停在它的行首（returnLine 按删除后计）。
    if (this.isPhotoLine(lineIndex - 1)) {
      return this.selectPhotoLine(lineIndex - 1, lineIndex - 1, 0);
    }
    // 行首：本行并入上一行。两行各自的墨色分段按顺序拼接（已打字符颜色不变）。
    const prev: DocLine = this.lines[lineIndex - 1];
    const mergeAt: number = prev.text.length;
    const joined: RibbonRun[] = this.runsOf(prev);
    for (const r of this.runsOf(line)) {
      joined.push({ n: r.n, ribbon: r.ribbon });
    }
    prev.text = prev.text + line.text;
    this.applyRuns(prev, joined);
    this.lines.splice(lineIndex, 1);
    this.cursorPos = { line: lineIndex - 1, offset: mergeAt };
    this.bellRungLines = this.shiftBellLines(lineIndex);
    this.meta.updatedAt = Date.now();
    return { changed: true, marginBell: false, lineBreak: false };
  }

  /**
   * XXX 覆盖（§7.3 第 8 步）：光标回退一格并在该字上打 X，错字保留 X 痕，光标停在 X 之后。
   * 与现代删除的区别：不删字，只覆盖；行首无可覆盖字符时返回 changed=false。
   */
  overwriteBack(): EditOutcome {
    const lineIndex: number = this.cursorPos.line;
    const offset: number = this.cursorPos.offset;
    // 照片插入 正文批：照片行不打 X，走与退格相同的两步删除。
    if (this.photoSelLine >= 0) {
      return this.deleteSelectedPhoto();
    }
    if (this.isPhotoLine(lineIndex)) {
      let rl: number = lineIndex - 1;
      let ro: number = 0;
      if (rl >= 0) {
        ro = this.lines[rl].text.length;
      } else {
        rl = 0;
      }
      return this.selectPhotoLine(lineIndex, rl, ro);
    }
    if (offset <= 0) {
      return { changed: false, marginBell: false, lineBreak: false };
    }
    const line: DocLine = this.lines[lineIndex];
    line.text = line.text.substring(0, offset - 1) + 'X' + line.text.substring(offset);
    // 光标回退一格停在 X 上（§7.3 第 8 步：光标回退一格，错字保留 X 痕）
    this.cursorPos = { line: lineIndex, offset: offset - 1 };
    this.meta.updatedAt = Date.now();
    return { changed: true, marginBell: false, lineBreak: false };
  }

  /**
   * 回车：在光标处断行（光标之后的文本移到新行）。
   * @param soft 自动换行产生的续行（true）还是显式回车（false，缺省）。
   *   软换行标记用于换字体时合并续行重排；显式回车永远保留断行。
   */
  newline(soft: boolean = false): EditOutcome {
    this.clearPhotoSelection();
    const lineIndex: number = this.cursorPos.line;
    const offset: number = this.cursorPos.offset;
    const line: DocLine = this.lines[lineIndex];
    const tail: string = line.text.substring(offset);
    const parts: RibbonRun[][] = this.splitRuns(this.runsOf(line), offset);
    line.text = line.text.substring(0, offset);
    this.applyRuns(line, parts[0]);
    const created: DocLine = { text: tail, ribbon: this.meta.ribbon };
    // 已打字符（被折到下一行的尾部）保留原墨色；空尾行则跟随当前色带。
    if (tail.length > 0 && parts[1].length > 0) {
      created.ribbon = parts[1][0].ribbon;
      this.applyRuns(created, parts[1]);
    }
    if (soft) {
      created.soft = true;
    }
    this.lines.splice(lineIndex + 1, 0, created);
    this.cursorPos = { line: lineIndex + 1, offset: 0 };
    this.bellRungLines = this.shiftBellLines(lineIndex + 1, 1);
    this.meta.updatedAt = Date.now();
    return { changed: true, marginBell: false, lineBreak: true };
  }

  /**
   * 打字页换字体批：把一行按下标 cut 断开（供 Index 的超宽行重排用）。
   * 尾段继承原行墨色分段，并标记为软换行续行（soft=true）。
   * 光标数学由调用方按返回前后自行维护（Index rewrapOverwideLines 已有逻辑）。
   */
  splitLineAt(index: number, cut: number): void {
    const lines: DocLine[] = this.lines;
    if (index < 0 || index >= lines.length || cut <= 0 || cut >= lines[index].text.length) {
      return;
    }
    const cur: DocLine = lines[index];
    const tail: string = cur.text.substring(cut);
    const parts: RibbonRun[][] = this.splitRuns(this.runsOf(cur), cut);
    cur.text = cur.text.substring(0, cut);
    this.applyRuns(cur, parts[0]);
    const created: DocLine = { text: tail, ribbon: cur.ribbon, soft: true };
    if (parts[1].length > 0) {
      created.ribbon = parts[1][0].ribbon;
      this.applyRuns(created, parts[1]);
      // splitLineAt 折出来的一律是软换行续行；applyRuns 不会碰 soft。
      created.soft = true;
    }
    lines.splice(index + 1, 0, created);
  }

  /**
   * 打字页换字体批：把所有软换行续行并回上一行（显式回车行不动）。
   * 返回合并次数；调用方随后按新字宽跑一次 rewrapOverwideLines 重排。
   */
  mergeSoftLines(): number {
    let merged: number = 0;
    let c: CursorPos = this.cursorPos;
    let i: number = 1;
    while (i < this.lines.length) {
      const cur: DocLine = this.lines[i];
      const prev: DocLine = this.lines[i - 1];
      if (cur.soft === true && !this.isPhotoLine(i) && !this.isPhotoLine(i - 1)) {
        const prevLen: number = prev.text.length;
        const joined: RibbonRun[] = this.runsOf(prev);
        for (const r of this.runsOf(cur)) {
          joined.push({ n: r.n, ribbon: r.ribbon });
        }
        prev.text = prev.text + cur.text;
        this.applyRuns(prev, joined);
        if (c.line === i) {
          c = { line: i - 1, offset: prevLen + c.offset };
        } else if (c.line > i) {
          c = { line: c.line - 1, offset: c.offset };
        }
        this.lines.splice(i, 1);
        merged = merged + 1;
      } else {
        i = i + 1;
      }
    }
    if (merged > 0) {
      this.cursorPos = c;
      this.bellRungLines.clear();
      this.meta.updatedAt = Date.now();
    }
    return merged;
  }

  /**
   * 照片插入 正文批（M16）：在指定行后插入照片行，光标移到照片行 offset 0。
   * - @param photoPath 沙箱绝对路径（空串不插）
   * - @param atLine 插入位置的基准行（Index 异步选图用快照行）；-1／越界时用当前光标行。
   * - lineBreak = false（插入照片行不触发纸张弹簧上移＋叮声）；ribbon 取当前 meta.ribbon。
   * - 光标已在照片行上时（atLine = -1），在当前照片行后插新照片行（连续照片行允许）。
   */
  insertPhotoLine(photoPath: string, atLine: number = -1): EditOutcome {
    if (photoPath.length === 0) {
      return { changed: false, marginBell: false, lineBreak: false };
    }
    this.clearPhotoSelection();
    let base: number = atLine;
    if (base < 0 || base >= this.lines.length) {
      base = this.cursorPos.line;
    }
    if (base < 0 || base >= this.lines.length) {
      base = this.lines.length - 1;
    }
    const created: DocLine = { text: '', ribbon: this.meta.ribbon, photo: photoPath };
    this.lines.splice(base + 1, 0, created);
    this.cursorPos = { line: base + 1, offset: 0 };
    this.bellRungLines = this.shiftBellLines(base + 1, 1);
    this.meta.updatedAt = Date.now();
    return { changed: true, marginBell: false, lineBreak: false };
  }

  /** 设置光标（阶段3 文档库 / 点击纸面用）。 */
  setCursor(pos: CursorPos): void {
    this.clearPhotoSelection();
    this.cursorPos = this.clampCursor(pos);
  }

  /** 导出为可落盘 DocData。 */
  toDocData(): DocData {
    return {
      lines: this.lines, cursor: this.cursorPos, meta: this.meta,
      dossierId: this.dossierId, sheets: this.sheets,
    };
  }

  /** 纯文本视图：跳过照片行（照片行不产生输出行），行与行用换行相连，末尾补一个换行。 */
  toPlainText(): string {
    const parts: string[] = [];
    for (const line of this.lines) {
      if (line.photo !== undefined && line.photo.length > 0) {
        continue;
      }
      parts.push(line.text);
    }
    return parts.join('\n') + '\n';
  }

  /** 首行非空文本作标题，空则回退到调用方给的占位标题。 */
  title(fallback: string): string {
    for (const line of this.lines) {
      const t: string = line.text.trim();
      if (t.length > 0) {
        return t.length > 24 ? t.substring(0, 24) : t;
      }
    }
    return fallback;
  }

  private clampCursor(pos: CursorPos): CursorPos {
    const line: number = Math.max(0, Math.min(pos.line, this.lines.length - 1));
    const maxOffset: number = this.lines[line].text.length;
    return { line: line, offset: Math.max(0, Math.min(pos.offset, maxOffset)) };
  }

  /** 行插入后，把已响铃行号整体后移。 */
  private shiftBellLines(fromLine: number, delta: number = 1): Set<number> {
    const next: Set<number> = new Set<number>();
    this.bellRungLines.forEach((n: number) => {
      if (n >= fromLine) {
        next.add(n + delta);
      } else {
        next.add(n);
      }
    });
    return next;
  }
}
