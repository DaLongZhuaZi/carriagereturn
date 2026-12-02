/**
 * 回车 · 文档视图（§5.3）+ 沉浸式（§2.10）
 *
 * 标题页与正文页并排（间距 16vp、左右边距 20vp）；底栏加页/分享/删除各占 1/3；
 * 点正文页进主屏编辑。沉浸式：两纸顶距 = topInset、底栏底距 = bottomInset。
 */

import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { DocData, DocLine, DocSummary } from '../model/DocModel';
import { DocModel } from '../model/DocModelCore';
import { docStore } from '../services/DocStore';
import { dossierStore, Dossier } from '../services/DossierStore';
import { FileHelper, PickedFile } from '../services/FileHelper';
import { PageShell } from './PageShell';
import { AppDialog } from './AppDialog';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpotlightStep } from './SpotlightOverlay';

/** 照片插入 封面批：封面照片上限 10 MB（超限拒收，不写模型、不动旧图）。 */
const PHOTO_MAX_BYTES: number = 10 * 1024 * 1024;
/** 封面照片错误类别（复用纸纹导入的 errKind 形态）。 */
const PHOTO_ERR_NONE: number = 0;
const PHOTO_ERR_CTX: number = 1;
const PHOTO_ERR_COPY: number = 2;
const PHOTO_ERR_SIZE: number = 3;
const PHOTO_ERR_SAVE: number = 4;
const PHOTO_ERR_GENERIC: number = 5;

const PAPER_RAW: Record<string, string> = {
  'letter': 'paper/paper-letter.jpg',
  'manuscript': 'paper/paper-manuscript.jpg',
  'postcard': 'paper/paper-postcard.jpg',
  'memo': 'paper/paper-memo.jpg',
};

@Component
export struct DocumentViewPage {
  @Prop widthVp: number = 673.7;
  @Prop heightVp: number = 720;
  @Prop docId: string = '';
  /** 第 6 批 F10：删除方式三档（'direct'|'ask'|'trash'）；确认归页面，文案按档（M-4）。 */
  @Prop deleteMode: string = 'trash';
  /** 第 6 批 F10：删除二次确认弹窗开关。 */
  @State confirmDel: boolean = false;
  /** D6：入场 stagger 计数。 */
  @State revealN: number = 0;
  @State title: string = '';
  @State lines: string[] = [];
  /** 照片插入 正文批：与 lines 同步的逐行结构（含照片行），供正文按行渲染。 */
  @State docLines: DocLine[] = [];
  /** 文内照片行显示高缓存（key＝路径＋可用宽）。 */
  private docPhotoHeightCache: Map<string, number> = new Map<string, number>();
  @State dossierName: string = '';
  /** P2-7：默认值改 'letter'（PAPER_RAW 的键是小写，'LETTER' 查不到会回落成空图） */
  @State paperKey: string = 'letter';
  @State dateText: string = '';
  /** 照片插入 封面批：封面照片沙箱路径（空＝无照片）。 */
  @State coverPhoto: string = '';
  /** 照片插入 封面批：选图/拷贝进行中（重入守卫，连点不开两个 picker）。 */
  @State photoBusy: boolean = false;
  /** 照片插入 封面批：错误类别（PHOTO_ERR_*；0＝无错误）。 */
  @State photoErrKind: number = 0;
  /** 照片插入 封面批：移除照片二次确认弹窗开关。 */
  @State confirmRemovePhoto: boolean = false;
  onBack: () => void = (): void => {};
  onEdit: (id: string) => void = (): void => {};
  onDelete: (id: string) => void = (): void => {};
  /** P1-5：加页（文档末尾加一行并落盘）。 */
  onAddPage: (id: string) => void = (): void => {};
  /** 第 13 批 ⑥：文档视图页导出入口（Index 置 exportTarget 后压导出页）。 */
  onExport: (docId: string) => void = (): void => {};

  aboutToAppear(): void {
    this.load();
    // insets 交给 PageShell；D6：两纸 60ms 逐块淡入
    this.revealN = 0;
    for (let i = 0; i < 2; i++) {
      setTimeout(() => { this.revealN = i + 1; }, i * 60);
    }
  }

  /**
   * 核查⑤-2 W1（Q-2）：正文改读结构化 JSON，不再读 `.txt` 孪生。
   * `.txt` 是导出/搜索的存储格式（归档纸后带 `--- 第 n / N 纸 ---` 分隔行），
   * 直接显示会把分隔行泄漏进阅读视图。结构化数据本身不含分隔行。
   */
  private load(): void {
    const data: DocData | null = docStore.load(this.docId);
    this.lines = data === null ? [] : this.displayLinesOf(data);
    this.docLines = data === null ? [] : this.flattenDocLines(data);
    this.coverPhoto = this.existingCoverPhotoOf(data);
    const sum: DocSummary | null = this.findSummary();
    // 照片插入 正文批：标题取第一行非空文本（照片行 text 为空，自然跳过）。
    let first: string = '';
    for (const s of this.lines) {
      if (s.trim().length > 0) {
        first = s;
        break;
      }
    }
    this.title = sum !== null && sum.title.length > 0 ? sum.title
      : (first.length > 0 ? first : '未命名');
    this.paperKey = sum === null ? 'letter' : (sum.paper as string);
    const ts: number = sum === null ? Date.now() : sum.updatedAt;
    const d: Date = new Date(ts);
    this.dateText = '写于 ' + (d.getMonth() + 1).toString() + ' 月 ' + d.getDate().toString() + ' 日';
    const did: string | null | undefined = sum === null ? null : sum.dossierId;
    const ds: Dossier | null = (did === undefined || did === null) ? null : dossierStore.find(did);
    this.dossierName = ds === null ? '未归档' : ds.name;
  }

  /**
   * 照片插入 封面批（S13）：读封面照片路径并做存在性检查。
   * 文件不存在时内存视为无照片（不回写磁盘），视图按无照片显示、不崩。
   */
  private existingCoverPhotoOf(data: DocData | null): string {
    if (data === null || data.meta === undefined || data.meta.coverPhoto === undefined) {
      return '';
    }
    const path: string = data.meta.coverPhoto;
    if (path.length === 0) {
      return '';
    }
    try {
      if (!fileIo.accessSync(path)) {
        hilog.warn(0x0000, 'DocumentView', 'cover photo missing %{public}s', path);
        return '';
      }
      return path;
    } catch (e) {
      hilog.warn(0x0000, 'DocumentView', 'cover photo stat failed %{public}s', path);
      return '';
    }
  }

  /** 照片错误行文案（无错误返回空串，调用方按空不渲染）。 */
  private photoErrorText(): ResourceStr {
    if (this.photoErrKind === PHOTO_ERR_SIZE) {
      return $r('app.string.photo_error_size');
    }
    if (this.photoErrKind === PHOTO_ERR_NONE) {
      return '';
    }
    return $r('app.string.photo_error');
  }

  private fallbackTitle(): string {
    return this.title.length > 0 ? this.title : '未命名';
  }

  /** 回读校验：取磁盘上此刻的 coverPhoto（取不到为空串）。 */
  private savedCoverPhoto(): string {
    const data: DocData | null = docStore.load(this.docId);
    if (data === null || data.meta === undefined || data.meta.coverPhoto === undefined) {
      return '';
    }
    return data.meta.coverPhoto;
  }

  /**
   * 照片插入 封面批（C2）：添加／换图同一条显式链。
   * picker → copyToSandbox('photo') → 超 10 MB 删拷贝拒收 → DocModel.setCoverPhoto →
   * DocStore.save → 回读校验（不一致回退旧照片＋错误行）→ 成功后删旧图。
   * 用户取消／失败均不动原状态；新拷但未落盘的文件由启动清扫收（设计稿 A1/S8）。
   */
  private async pickCoverPhoto(): Promise<void> {
    if (this.photoBusy) {
      return;
    }
    this.photoBusy = true;
    this.photoErrKind = PHOTO_ERR_NONE;
    const previous: string = this.coverPhoto;
    try {
      const host = this.getUIContext().getHostContext();
      if (host === undefined || host === null) {
        this.photoErrKind = PHOTO_ERR_CTX;
        return;
      }
      const ctx: common.UIAbilityContext = host as common.UIAbilityContext;
      const picked: PickedFile | null = await FileHelper.pickImage(ctx);
      if (picked === null) {
        return; // 用户取消：不动任何状态
      }
      const dest: string | null = await FileHelper.copyToSandbox(ctx, picked.uri, 'photo');
      if (dest === null) {
        this.photoErrKind = PHOTO_ERR_COPY;
        return;
      }
      if (FileHelper.statOf(dest) > PHOTO_MAX_BYTES) {
        docStore.deletePhotoFile(dest);
        this.photoErrKind = PHOTO_ERR_SIZE;
        return;
      }
      const data: DocData | null = docStore.load(this.docId);
      if (data === null) {
        this.photoErrKind = PHOTO_ERR_SAVE;
        return;
      }
      const model: DocModel = new DocModel(data);
      model.setCoverPhoto(dest);
      docStore.save(this.docId, model.toDocData(), this.fallbackTitle());
      // M10 回读校验：落盘后重新 load 比对 coverPhoto
      if (this.savedCoverPhoto() !== dest) {
        hilog.error(0x0000, 'DocumentView', 'cover photo readback mismatch doc=%{public}s', this.docId);
        this.photoErrKind = PHOTO_ERR_SAVE;
        this.coverPhoto = previous;
        return;
      }
      this.coverPhoto = dest;
      // 换图成功后才删旧文件（旧图落盘失败时保留，见设计稿 A1）
      if (previous.length > 0 && previous !== dest) {
        docStore.deletePhotoFile(previous);
      }
      hilog.info(0x0000, 'DocumentView', 'cover photo set doc=%{public}s path=%{public}s',
        this.docId, dest);
    } catch (e) {
      hilog.error(0x0000, 'DocumentView', 'cover photo pick failed: %{public}s', JSON.stringify(e));
      this.photoErrKind = PHOTO_ERR_GENERIC;
      this.coverPhoto = previous;
    } finally {
      this.photoBusy = false;
    }
  }

  /**
   * 照片插入 封面批（C2）：移除链（AppDialog 确认后调用）。
   * clearCoverPhoto → save → 回读校验 → 删文件；失败回退旧照片＋错误行。
   */
  private removeCoverPhoto(): void {
    const previous: string = this.coverPhoto;
    this.photoErrKind = PHOTO_ERR_NONE;
    try {
      const data: DocData | null = docStore.load(this.docId);
      if (data === null) {
        this.photoErrKind = PHOTO_ERR_SAVE;
        return;
      }
      const model: DocModel = new DocModel(data);
      model.clearCoverPhoto();
      docStore.save(this.docId, model.toDocData(), this.fallbackTitle());
      if (this.savedCoverPhoto().length > 0) {
        hilog.error(0x0000, 'DocumentView', 'cover photo remove readback mismatch doc=%{public}s',
          this.docId);
        this.photoErrKind = PHOTO_ERR_SAVE;
        this.coverPhoto = previous;
        return;
      }
      this.coverPhoto = '';
      if (previous.length > 0) {
        docStore.deletePhotoFile(previous);
      }
      hilog.info(0x0000, 'DocumentView', 'cover photo removed doc=%{public}s', this.docId);
    } catch (e) {
      hilog.error(0x0000, 'DocumentView', 'cover photo remove failed: %{public}s',
        JSON.stringify(e));
      this.photoErrKind = PHOTO_ERR_GENERIC;
      this.coverPhoto = previous;
    }
  }

  private findSummary(): DocSummary | null {
    const all: DocSummary[] = docStore.list();
    for (let i = 0; i < all.length; i++) {
      if (all[i].id === this.docId) {
        return all[i];
      }
    }
    return null;
  }

  /**
   * 核查⑤-2 W1：显示行＝归档纸（按换纸顺序）＋当前纸。
   * 不插入任何分隔行；旧文档无 sheets 字段时只展平当前纸。
   * 照片插入 正文批：照片行不产生文字行（正文渲染走 docLines 的 Image 分支）。
   */
  private displayLinesOf(data: DocData): string[] {
    const out: string[] = [];
    const sheets: DocLine[][] = data.sheets === undefined ? [] : data.sheets;
    for (let i = 0; i < sheets.length; i++) {
      const sheet: DocLine[] = sheets[i];
      for (let j = 0; j < sheet.length; j++) {
        const ln: DocLine = sheet[j];
        if (ln.photo !== undefined && ln.photo.length > 0) {
          continue;
        }
        out.push(ln.text);
      }
    }
    for (let k = 0; k < data.lines.length; k++) {
      const ln: DocLine = data.lines[k];
      if (ln.photo !== undefined && ln.photo.length > 0) {
        continue;
      }
      out.push(ln.text);
    }
    return out;
  }

  private bodyText(): string {
    let out: string = '';
    for (let i = 0; i < this.lines.length; i++) {
      out += this.lines[i];
      if (i < this.lines.length - 1) { out += '\n'; }
    }
    return out.length > 0 ? out : ' ';
  }

  /**
   * 照片插入 正文批：逐行结构＝归档纸（按换纸顺序）＋当前纸，顺序与 displayLinesOf 一致。
   * 照片行保留 photo 路径，供正文按行渲染 Image；文件缺失时 DocStore.load 已把 photo 归一化为空。
   */
  private flattenDocLines(data: DocData): DocLine[] {
    const out: DocLine[] = [];
    const sheets: DocLine[][] = data.sheets === undefined ? [] : data.sheets;
    for (let i = 0; i < sheets.length; i++) {
      for (let j = 0; j < sheets[i].length; j++) {
        out.push(sheets[i][j]);
      }
    }
    for (let k = 0; k < data.lines.length; k++) {
      out.push(data.lines[k]);
    }
    return out;
  }

  /** 文内照片行显示高：按可用宽算显示高，取整为 24vp 行高的整数倍（1..8），与打字页 A2 同口径。 */
  private docPhotoHeight(photo: string, widthVp: number): number {
    const key: string = photo + '|' + widthVp.toFixed(0);
    const cached: number | undefined = this.docPhotoHeightCache.get(key);
    if (cached !== undefined) {
      return cached;
    }
    const lineH: number = 24;
    let span: number = 1;
    try {
      let src: image.ImageSource | null = null;
      try {
        src = image.createImageSource(photo);
      } catch (e) {
        src = image.createImageSource('file://' + photo);
      }
      if (src !== null) {
        const info: image.ImageInfo = src.getImageInfoSync(0);
        src.release();
        const iw: number = info.size.width;
        const ih: number = info.size.height;
        const dispW: number = widthVp - 32 > 40 ? widthVp - 32 : 40;
        if (iw > 0 && ih > 0) {
          span = Math.ceil((dispW * ih / iw) / lineH);
          if (span < 1) { span = 1; }
          if (span > 8) { span = 8; }
        }
      }
    } catch (e) {
      span = 1;
    }
    const h: number = span * lineH;
    this.docPhotoHeightCache.set(key, h);
    return h;
  }

  /** 删除确认文案按档：direct＝不可恢复；ask/trash＝进回收站可恢复（M-4）。 */
  private deleteConfirmText(): ResourceStr {
    return this.deleteMode === 'direct'
      ? $r('app.string.delete_direct_confirm')
      : $r('app.string.delete_trash_confirm');
  }

  @Builder
  titleSheet(w: number, h: Length) {
    // 照片插入 封面批返修：标题、照片卡片、日期改为**同一条流式布局**。
    // 原先日期是底边锚定的全幅覆盖层，手机有照片时标题页被父容器压短，
    // 日期随底边上移压到照片/移除行上（4821 缺陷）。流式布局下日期永远在
    // 移除行之后，配合 flexShrink(0) 保证标题页不被压短。
    Column() {
      Text(this.title).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1a1a1a')
        .textAlign(TextAlign.Center).width('100%')
      Text(this.dossierName).fontSize(12).fontColor('#1a1a1a')
        .textAlign(TextAlign.Center).width('100%').margin({ top: 8 })

      // 照片卡片位放在标题与日期之间。
      // 盒模型：宽＝封面内容宽，照片定高 120vp、objectFit Cover 居中裁剪、圆角 8。
      // 无照片显「添加照片」行（与纸纹导入行同视觉，金字）；有照片显图＋红色移除行。
      Column() {
        if (this.coverPhoto.length === 0) {
          Row() {
            Text($r('app.string.photo_add')).fontSize(15).fontColor('#c9a45c')
              .opacity(this.photoBusy ? 0.5 : 1)
            Blank()
          }
          .width('100%').height(52)
          .id('document_view__photo_add')
          .onClick(() => { this.pickCoverPhoto(); })
        } else {
          Column() {
            // 点照片图本身换图（与添加同一条链）；加载失败按无照片显示，不崩。
            Image('file://' + this.coverPhoto)
              .width('100%').height(120).objectFit(ImageFit.Cover).borderRadius(8)
              .id('document_view__photo_image')
              .onClick(() => { this.pickCoverPhoto(); })
              .onError(() => {
                hilog.warn(0x0000, 'DocumentView', 'cover photo load failed %{public}s', this.coverPhoto);
                this.coverPhoto = '';
              })
            Text($r('app.string.photo_remove')).fontSize(13).fontColor('#a33327')
              .id('document_view__photo_remove')
              .width('100%').textAlign(TextAlign.Center).margin({ top: 6 })
              .onClick(() => { this.confirmRemovePhoto = true; })
          }
          .width('100%')
        }
        if (this.photoErrKind !== PHOTO_ERR_NONE) {
          Text(this.photoErrorText()).fontSize(11).fontColor('#a33327')
            .width('100%').margin({ top: 6 })
        }
      }
      .width('100%').margin({ top: 14 })

      // P2-8：题注先留空（无题注不显示「题注」二字）。
      // Blank 在空间富余时把日期压到底部（保持原视觉）；空间不足时收缩为 0，
      // 日期紧跟移除行之后，天然不会与照片重叠。
      Blank()
      Text(this.dateText).fontSize(12).fontColor('rgba(232,221,201,0.6)')
        .width('100%').textAlign(TextAlign.Start).margin({ top: 8, bottom: 24 })
    }
    .width(w).height(h)
    // 手机有照片时标题页需 360vp；父列里的 Scroll 带 layoutWeight，会挤压固定高度子项，
    // minHeight 与 height 同值兜住，防止标题页被压短（缺陷根因），日期因此不再上移。
    .constraintSize({ minHeight: h })
    .padding({ top: 28, left: 18, right: 18 })
    .alignItems(HorizontalAlign.Start)
    .opacity(this.revealN > 0 ? 1 : 0)
    .animation({ duration: 180, curve: Curve.EaseOut })
    .backgroundColor('#eee4ce').borderRadius(8)
  }

  /**
   * 平板（核查⑤ W2 / Q-1 / D-1 A）：正文按内容撑高，由外层 Scroll 独立滚动读全文；
   * 去掉旧的 maxLines(20) 固定行数封顶。纸纹走 backgroundImage（与手机 F1 同一做法），
   * 避免 height 100% 的 Image 在自适应高度容器里把正文压成 0 高；短内容仍撑满可视高度。
   */
  @Builder
  paperBodyTablet(w: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      // 照片插入 正文批：按 docLines 逐行渲染（文字 Text / 照片 Image 块），顺序与归档纸＋当前纸一致。
      Column() {
        ForEach(this.docLines, (line: DocLine, i: number) => {
          this.bodyLine(line, w, i)
        }, (line: DocLine, i: number) => i.toString() + ':' + line.text + ':'
          + (line.photo === undefined ? '' : line.photo))
      }
      .padding(16).width('100%')
      .alignItems(HorizontalAlign.Start)
      .hitTestBehavior(HitTestMode.None)
    }
    .width(w)
    .constraintSize({ minHeight: '100%' })
    .id('document_view__body')
    .backgroundImage($rawfile(PAPER_RAW[this.paperKey]))
    .backgroundImageSize(ImageSize.FILL)
    .opacity(this.revealN > 1 ? 1 : 0)
    .animation({ duration: 180, curve: Curve.EaseOut })
    .clip(true).borderRadius(8)
    .onClick(() => {
      hilog.info(0x0000, 'DocumentView', 'body tapped doc=%{public}s', this.docId);
      this.onEdit(this.docId);
    })
  }

  /** 正文单行：照片行渲染 Image 块，文字行渲染 Text（空行保留一行高）。 */
  @Builder
  bodyLine(line: DocLine, w: number, i: number) {
    if (line.photo !== undefined && line.photo.length > 0) {
      Image('file://' + line.photo)
        .width('100%')
        .height(this.docPhotoHeight(line.photo, w))
        .objectFit(ImageFit.Cover)
        .borderRadius(8)
        .margin({ top: 4, bottom: 4 })
    } else {
      Text(line.text.length > 0 ? line.text : ' ')
        .fontSize(15).lineHeight(24).fontColor('#1a1a1a')
        .fontFamily('CourierPrime, Noto Serif SC')
        .width('100%')
    }
  }

  /**
   * F1 手机：正文页按内容撑高（放进 Scroll 可上下读全文），纸纹走 backgroundImage，
   * 避免 height 100% 的 Image 在自适应高度容器里把正文压成 0 高。
   */
  @Builder
  paperBodyPhone(w: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      // 照片插入 正文批：按 docLines 逐行渲染，与平板同一结构。
      Column() {
        ForEach(this.docLines, (line: DocLine, i: number) => {
          this.bodyLine(line, w, i)
        }, (line: DocLine, i: number) => i.toString() + ':' + line.text + ':'
          + (line.photo === undefined ? '' : line.photo))
      }
      .padding(16).width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width(w)
    .constraintSize({ minHeight: 360 })
    .id('document_view__body')
    .backgroundImage($rawfile(PAPER_RAW[this.paperKey]))
    .backgroundImageSize(ImageSize.FILL)
    .opacity(this.revealN > 1 ? 1 : 0)
    .animation({ duration: 180, curve: Curve.EaseOut })
    .clip(true).borderRadius(8)
    .onClick(() => {
      hilog.info(0x0000, 'DocumentView', 'body tapped doc=%{public}s', this.docId);
      this.onEdit(this.docId);
    })
  }

  @Builder
  body() {
    Column() {
        // F1：手机竖排＝标题页按内容高度（240）＋正文页占剩余并可滚动；
        // 原先标题页 height('100%') 会吃掉全部高度，把正文页挤出容器裁掉。
        Column() {
          if (this.widthVp < 600) {
            // 照片插入 封面批：手机封面有照片时 240 → 360（照片占 120vp）；平板保持 100%
            this.titleSheet(this.widthVp - 40, this.coverPhoto.length > 0 ? 360 : 240)
            Column().width('100%').height(12)
            Scroll() {
              Column() {
                this.paperBodyPhone(this.widthVp - 40)
              }
              .width('100%')
            }
            .width('100%').layoutWeight(1)
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.None)
          } else {
            // 核查⑤ W2（Q-1 / D-1 A）：标题页固定左列，正文列独立滚动读全文（与手机一致）。
            Flex({ direction: FlexDirection.Row }) {
              this.titleSheet((this.widthVp - 56) / 2, '100%')
              Column().width(16).height(16)
              Scroll() {
                this.paperBodyTablet((this.widthVp - 56) / 2)
              }
              .width((this.widthVp - 56) / 2)
              .height('100%')
              .align(Alignment.TopStart)
              .scrollBar(BarState.Off)
              .edgeEffect(EdgeEffect.None)
            }
            .width('100%').layoutWeight(1)
          }
        }
        .width('100%').layoutWeight(1)
        .id('document_view__content')
        .padding({ left: 20, right: 20 })


        // 底栏：加页 / 分享 / 删除，各 1/3
        // D13：三段文字钮改为深色按钮（与其余页底部主操作同重量）
        Row() {
          Text('加页').fontSize(15).fontColor('#e8ddc9')
            .id('dv_addpage')
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .borderRadius(28).backgroundColor('#2e2620')
            .margin({ right: 8 })
            .onClick(() => { this.onAddPage(this.docId); })
          Text($r('app.string.page_export')).fontSize(15).fontColor('#e8ddc9')
            .id('dv_export')
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .borderRadius(28).backgroundColor('#2e2620')
            .margin({ right: 8 })
            .onClick(() => { this.onExport(this.docId); })
          Text($r('app.string.delete')).fontSize(15).fontColor('rgba(232,221,201,0.6)')
            .id('dv_del')
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .borderRadius(28).backgroundColor('#241c16')
            // F6/R8：trash 档直接进回收站，不弹确认；ask/direct 仍确认（direct 才真删）
            .onClick(() => {
              if (this.deleteMode === 'trash') {
                this.onDelete(this.docId);
              } else {
                this.confirmDel = true;
              }
            })
        }
        .width('100%').height(56)
        .id('document_view__delete_btn')
        .padding({ left: 20, right: 20 })
    }
    .width('100%').height('100%')
  }

  /** 第 6 批 F10：删除确认弹窗（遮罩/卡片由 AppDialog 内部同层兄弟实现）。 */
  @Builder
  delBody() {
    Column() {
      Text($r('app.string.delete_paper_title')).fontSize(17).fontWeight(FontWeight.Bold)
        .fontColor('#e8ddc9')
      Text(this.deleteConfirmText()).fontSize(12).fontColor('rgba(232,221,201,0.75)')
        .margin({ top: 10 })
      Text($r('app.string.delete')).fontSize(15).fontColor('#a33327')
        .id('dv_dlg_del')
        .width('100%').textAlign(TextAlign.Center).margin({ top: 18 })
        .onClick(() => {
          const id: string = this.docId;
          this.confirmDel = false;
          this.onDelete(id);
        })
      Text($r('app.string.cancel')).fontSize(15).fontColor('rgba(232,221,201,0.6)')
        .id('dv_dlg_cancel')
        .width('100%').textAlign(TextAlign.Center).margin({ top: 16 })
        .onClick(() => { this.confirmDel = false; })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  /** 照片插入 封面批：移除封面照片二次确认（AppDialog，R35 同做法：确认/取消两行）。 */
  @Builder
  photoRemoveBody() {
    Column() {
      Text($r('app.string.photo_remove_title')).fontSize(17).fontWeight(FontWeight.Bold)
        .fontColor('#e8ddc9')
      Text($r('app.string.photo_remove_confirm')).fontSize(12).fontColor('rgba(232,221,201,0.75)')
        .margin({ top: 10 })
      Text($r('app.string.photo_remove')).fontSize(15).fontColor('#a33327')
        .id('document_view__photo_remove_confirm')
        .width('100%').textAlign(TextAlign.Center).margin({ top: 18 })
        .onClick(() => {
          this.confirmRemovePhoto = false;
          this.removeCoverPhoto();
        })
      Text($r('app.string.cancel')).fontSize(15).fontColor('rgba(232,221,201,0.6)')
        .id('document_view__photo_remove_cancel')
        .width('100%').textAlign(TextAlign.Center).margin({ top: 16 })
        .onClick(() => { this.confirmRemovePhoto = false; })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    // D2：根节点多余的 backgroundColor('#171310') 已删（渐变由 PageShell 统一给）
    Stack({ alignContent: Alignment.TopStart }) {
      PageShell({
        guidePage: 'document_view',
        widthVp: this.widthVp,
        heightVp: this.heightVp,
        title: $r('app.string.page_document'),
        onBack: () => { this.onBack(); },
        subtitle: $r('app.string.guide_document_view_hint'),
        showSubtitle: true,
        content: (): void => { this.body() },
      })
      AppDialog({
        visible: this.confirmDel,
        widthVp: this.widthVp,
        heightVp: this.heightVp,
        onClose: () => { this.confirmDel = false; },
        content: (): void => { this.delBody() },
      })
      // 照片插入 封面批：移除照片二次确认（遮罩/卡片由 AppDialog 内部同层兄弟实现）
      AppDialog({
        visible: this.confirmRemovePhoto,
        widthVp: this.widthVp,
        heightVp: this.heightVp,
        onClose: () => { this.confirmRemovePhoto = false; },
        content: (): void => { this.photoRemoveBody() },
      })
    }
    .width(this.widthVp).height(this.heightVp)
  }
}

/** DocumentView 页首次引导（与功能同处一源；文案键见 string.json）。 */
export function guideStepsForDocumentView(): SpotlightStep[] {
  return [
    { text: $r('app.string.guide_document_view_1'), anchorId: 'document_view__content' },
    { text: $r('app.string.guide_document_view_2'), anchorId: 'document_view__body' },
    { text: $r('app.string.guide_document_view_3'), anchorId: 'document_view__delete_btn' },
  ];
}
