/**
 * 回车 · 收藏详情页（§3）+ 沉浸式（§2.10）
 *
 * 顶部 hero 槽位为 3D 查看器（P1，D1）；中部 keyboard 与 carriage 特写左右并排；
 * 下部史实文字 15vp/行高 24vp；史实之后是「进度」区（总字数／连续天数／用过纸张种类，F14 非阈值项）
 * ＋"待定"条件行；底部「设为当前机器」深色按钮（全宽 48vp，底距 = bottomInset）。
 * 锁定态铁律：本页只对已解锁机器开放（入口在 CollectionPage 已拦）。
 * 阈值项 Q2 未决期间一律显示"待定（阈值待批准）"，不显示 5000 字/7 天/3 次等数字。
 *
 * P1/P2 新增区块按设计稿 D11 顺序：viewer → 零件信息条（未选中时为提示）→ 视角 chip 行
 * → 拆解 Slider → 自动旋转/复位行 → 零件 List（6 行，Toggle 显隐＋行点按定位）。
 * 加载失败（D3）时与模型绑定的全部控件一并隐藏，只留回落图与原有区块。
 */

import { PageShell } from './PageShell';
import { SpotlightStep } from './SpotlightOverlay';
import { TypewriterViewer, ViewerController } from './TypewriterViewer';

// P2-5：史实文字走 string.json
const M_INFO: Record<string, Resource> = {
  '1920s-upright': $r('app.string.machine_info_1920s'),
  '1930s-portable': $r('app.string.machine_info_1930s'),
  '1950s-streamlined': $r('app.string.machine_info_1950s'),
  '1960s-electric': $r('app.string.machine_info_1960s'),
  '2020s-modern': $r('app.string.machine_info_modern'),
};

// P1：6 个视角预设文案（顺序与 ViewerCore.VIEWER_PRESETS 一致）
const PRESET_LABELS: Resource[] = [
  $r('app.string.viewer_preset_front'),
  $r('app.string.viewer_preset_right_front'),
  $r('app.string.viewer_preset_left'),
  $r('app.string.viewer_preset_back'),
  $r('app.string.viewer_preset_top'),
  $r('app.string.viewer_preset_keyboard'),
];

const PRESET_INDEXES: number[] = [0, 1, 2, 3, 4, 5];

// P2：6 个零件名／说明（顺序与 ViewerCore.VIEWER_PARTS 一致）
const PART_LABELS: Resource[] = [
  $r('app.string.viewer_part_body_frame'),
  $r('app.string.viewer_part_top_cover'),
  $r('app.string.viewer_part_typebar_basket'),
  $r('app.string.viewer_part_carriage_platen'),
  $r('app.string.viewer_part_keyboard'),
  $r('app.string.viewer_part_paper_sheet'),
];

const PART_DESCS: Resource[] = [
  $r('app.string.viewer_part_body_frame_desc'),
  $r('app.string.viewer_part_top_cover_desc'),
  $r('app.string.viewer_part_typebar_basket_desc'),
  $r('app.string.viewer_part_carriage_platen_desc'),
  $r('app.string.viewer_part_keyboard_desc'),
  $r('app.string.viewer_part_paper_sheet_desc'),
];

@Component
export struct CollectionDetailPage {
  @Prop widthVp: number = 673.7;
  @Prop heightVp: number = 720;
  @Prop machineKind: string = '1920s-upright';
  /** 第 4 批 F14：进度区数据（StatsService 单一派生层；非阈值项）。 */
  @Prop totalWords: number = 0;
  @Prop streakDays: number = 0;
  @Prop paperKindsUsed: number = 0;
  @State topInset: number = 28;
  @State bottomInset: number = 0;
  onBack: () => void = (): void => {};
  onSetCurrent: (kind: string) => void = (): void => {};

  @State revealN: number = 0;

  // P1：查看器状态。控件只在模型就绪后出现；失败时全部隐藏（D3）。
  @State viewerReady: boolean = false;
  @State viewerFailed: boolean = false;
  @State chipIndex: number = -1;
  @State autoRotate: boolean = true;
  // P2：爆炸与零件交互状态（宿主页持有，viewer 侧为执行端）。
  @State explodePercent: number = 0;
  @State selectedPart: number = -1;
  @State partVisible: boolean[] = [true, true, true, true, true, true];

  private viewerCtl: ViewerController = new ViewerController();

  aboutToAppear(): void {
    // D6：收藏详情补入场动画（60ms 逐块）；第 4 批扩到 4 块（进度区为第 4 块）
    // P1：viewer 与新增控件并入第 1 块（revealN > 0），后续编号不动。
    this.revealN = 0;
    for (let i = 0; i < 4; i++) {
      setTimeout(() => { this.revealN = i + 1; }, i * 60);
    }
  }

  /** hero 高度：手机 260vp / 平板 320vp（D1，P0 定稿）。 */
  private heroHeight(): number {
    return this.widthVp >= 600 ? 320 : 260;
  }

  @Builder
  modelControls() {
    // 零件信息条（D11 第 2 块）：选中时显示零件名＋说明，未选中时显示提示。
    if (this.selectedPart >= 0 && this.selectedPart < PART_LABELS.length) {
      Column() {
        Text(PART_LABELS[this.selectedPart])
          .fontSize(13).fontColor('#c9a45c').width('100%').maxLines(1)
        Text(PART_DESCS[this.selectedPart])
          .fontSize(12).fontColor('rgba(232,221,201,0.6)')
          .width('100%').margin({ top: 2 }).maxLines(2)
      }
      .width('100%').margin({ top: 8 })
    } else {
      Text($r('app.string.viewer_hint'))
        .fontSize(12).fontColor('rgba(232,221,201,0.5)')
        .width('100%').margin({ top: 8 }).maxLines(1)
    }

    // 视角 chip 行（D5，第 3 块）
    // P3：手机 6 个 chip 需完整入画（原 14vp 内边距＋8vp 间距导致「键盘」右端被裁）；
    // 收紧到 12vp／6vp 后 6 个总宽 318vp ≤ 手机内容宽 322.7vp，窄屏仍可横向滚动。
    Scroll() {
      Row() {
        ForEach(PRESET_INDEXES, (i: number) => {
          Text(PRESET_LABELS[i])
            .fontSize(12)
            .fontColor(this.chipIndex === i ? '#1a1713' : '#e8ddc9')
            .backgroundColor(this.chipIndex === i ? '#c9a45c' : '#2e2620')
            .borderRadius(16)
            .padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .margin({ right: 6 })
            .onClick(() => {
              this.viewerCtl.applyPreset(i);
            })
        }, (i: number) => i.toString())
      }
      .padding({ right: 2 })
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%').margin({ top: 12 })

    // 拆解 Slider（D6，第 4 块）：0＝整机，100＝全散。
    Row() {
      Text($r('app.string.viewer_explode'))
        .fontSize(12).fontColor('rgba(232,221,201,0.75)').width(40)
      Slider({ value: this.explodePercent, min: 0, max: 100, step: 1 })
        .layoutWeight(1)
        .selectedColor('#c9a45c')
        .trackColor('#2e2620')
        .onChange((v: number) => {
          this.explodePercent = v;
          this.viewerCtl.setExplode(v);
        })
      Text(Math.round(this.explodePercent).toString() + '%')
        .fontSize(12).fontColor('rgba(232,221,201,0.75)')
        .width(44).textAlign(TextAlign.End)
    }
    .width('100%').margin({ top: 12 })

    // 自动旋转 + 复位（D8，第 5 块）
    Row() {
      Text($r('app.string.viewer_autorotate'))
        .fontSize(15).fontColor('#e8ddc9')
      Toggle({ type: ToggleType.Switch, isOn: this.autoRotate })
        .selectedColor('#c9a45c')
        .margin({ left: 8 })
        .onChange((on: boolean) => {
          this.autoRotate = on;
          this.viewerCtl.setAutoRotate(on);
        })
      Blank()
      Button() {
        Row() {
          SymbolGlyph($r('sys.symbol.arrow_counterclockwise'))
            .fontSize(14).fontColor(['#e8ddc9'])
          Text($r('app.string.viewer_reset'))
            .fontSize(12).fontColor('#e8ddc9').margin({ left: 4 })
        }
      }
      .backgroundColor('#2e2620').borderRadius(16)
      .height(32).padding({ left: 12, right: 12 })
      .onClick(() => {
        // D8 复位语义：视角＋爆炸＋高亮全复位（显隐保持用户设置）。
        this.viewerCtl.reset();
        this.explodePercent = 0;
        this.selectedPart = -1;
      })
    }
    .width('100%').margin({ top: 12 })

    // 零件 List（D7，第 6 块）：6 行，左侧点按定位高亮，右侧 Toggle 显隐。
    // 左侧点按区与 Toggle 是兄弟节点，避免 Toggle 点击冒泡触发定位（显隐与点选互不干扰）。
    Column() {
      ForEach(PRESET_INDEXES, (i: number) => {
        Row() {
          Row() {
            Column() {
              Text(PART_LABELS[i])
                .fontSize(15)
                .fontColor(this.selectedPart === i ? '#c9a45c' : '#e8ddc9')
              Text(PART_DESCS[i])
                .fontSize(12).fontColor('rgba(232,221,201,0.5)')
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .layoutWeight(1)
          .height(48)
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.viewerCtl.highlight(i);
            this.selectedPart = i;
          })

          Toggle({ type: ToggleType.Switch, isOn: this.partVisible[i] })
            .selectedColor('#c9a45c')
            .onChange((on: boolean) => {
              const next: boolean[] = this.partVisible.slice();
              next[i] = on;
              this.partVisible = next;
              this.viewerCtl.setPartVisible(i, on);
            })
        }
        .width('100%')
      }, (i: number) => i.toString())
    }
    .width('100%').margin({ top: 16 })
  }

  @Builder
  body() {
    Column() {
        Scroll() {
          Column() {
            // 第 1 块（P1）：3D 查看器 + 模型控件
            Column() {
              Column() {
                TypewriterViewer({
                  machineKind: this.machineKind,
                  heroHeight: this.heroHeight(),
                  contentWidth: this.widthVp - 40,
                  controller: this.viewerCtl,
                  onReadyChange: (ready: boolean, failed: boolean): void => {
                    this.viewerReady = ready;
                    this.viewerFailed = failed;
                  },
                  onChipChange: (index: number): void => {
                    this.chipIndex = index;
                  },
                  onPick: (index: number): void => {
                    this.selectedPart = index;
                  },
                  onClearPick: (): void => {
                    this.selectedPart = -1;
                  },
                })
              }
              .width('100%')
              .id('collection_detail__viewer')

              if (this.viewerReady && !this.viewerFailed) {
                this.modelControls()
              }
            }
            .width('100%')
            .opacity(this.revealN > 0 ? 1 : 0)
            .animation({ duration: 180, curve: Curve.EaseOut })

            // 中部两张特写并排（第 2 块）
            Row() {
              Image($rawfile('machine/' + this.machineKind + '-keyboard.jpg'))
                .layoutWeight(1).height(150).objectFit(ImageFit.Cover).borderRadius(12)
              Column().width(12)
              Image($rawfile('machine/' + this.machineKind + '-carriage.jpg'))
                .layoutWeight(1).height(150).objectFit(ImageFit.Cover).borderRadius(12)
            }.width('100%').margin({ top: 12 })
            .opacity(this.revealN > 1 ? 1 : 0)
            .animation({ duration: 180, curve: Curve.EaseOut })

            // 史实文字（第 3 块）
            Text(M_INFO[this.machineKind])
              .fontSize(15).lineHeight(24).fontColor('rgba(232,221,201,0.75)')
              .width('100%').margin({ top: 16 })
              .opacity(this.revealN > 2 ? 1 : 0)
              .animation({ duration: 180, curve: Curve.EaseOut })

            // 进度区（F14，第 4 块）：只显示非阈值事实；阈值条件行统一"待定"（B-3）
            // 注：三行直接写在本页 build 里（不用 @Builder 按值传参——本仓 2026-11-09 真机定位
            // 过"@Builder 按值传参不建立依赖，值变化不刷新"，进度数字必须随 stats props 刷新）
            Column() {
              Column().width('100%').height(1).backgroundColor('rgba(232,221,201,0.25)')
              Row() {
                Text($r('app.string.collection_total_words'))
                  .fontSize(15).fontColor('rgba(232,221,201,0.75)')
                Blank()
                Text(this.totalWords.toString())
                  .fontSize(15).fontColor('#c9a45c')
              }.width('100%').height(40)
              Row() {
                Text($r('app.string.collection_streak'))
                  .fontSize(15).fontColor('rgba(232,221,201,0.75)')
                Blank()
                Text(this.streakDays.toString())
                  .fontSize(15).fontColor('#c9a45c')
              }.width('100%').height(40)
              Row() {
                Text($r('app.string.collection_paper_kinds'))
                  .fontSize(15).fontColor('rgba(232,221,201,0.75)')
                Blank()
                Text(this.paperKindsUsed.toString())
                  .fontSize(15).fontColor('#c9a45c')
              }.width('100%').height(40)
              Row() {
                Text($r('app.string.collection_pending'))
                  .fontSize(13).fontColor('rgba(232,221,201,0.5)')
              }
              .width('100%').height(32)
            }
            .width('100%').margin({ top: 16 })
            .id('collection_detail__progress')
            .opacity(this.revealN > 3 ? 1 : 0)
            .animation({ duration: 180, curve: Curve.EaseOut })
          }
          .width('100%').padding({ left: 20, right: 20 })
        }
        .id('collection_detail__intro')
        .layoutWeight(1).width('100%').scrollBar(BarState.Off)

        // 底部「设为当前机器」（底距交给 PageShell）
        Text('设为当前机器')
          .id('collection_detail__set_btn')
          .fontSize(17).fontColor('#e8ddc9')
          .width('100%').height(56).textAlign(TextAlign.Center)
          .borderRadius(28).backgroundColor('#2e2620')
          .margin({ left: 20, right: 20, bottom: 8 })
          .onClick(() => { this.onSetCurrent(this.machineKind); })
    }
    .width('100%').height('100%')
  }

  build() {
    PageShell({
        guidePage: 'collection_detail',
      widthVp: this.widthVp,
      heightVp: this.heightVp,
      title: '收藏',
      onBack: () => { this.onBack(); },
      subtitle: $r('app.string.guide_collection_detail_hint'),
      showSubtitle: true,
      content: (): void => { this.body() },
    })
  }
}

/** CollectionDetail 页首次引导（与功能同处一源；文案键见 string.json）。 */
export function guideStepsForCollectionDetail(): SpotlightStep[] {
  return [
    { text: $r('app.string.guide_collection_detail_1'), anchorId: 'collection_detail__intro' },
    { text: $r('app.string.guide_collection_detail_2'), anchorId: 'collection_detail__progress' },
    { text: $r('app.string.guide_collection_detail_3'), anchorId: 'collection_detail__set_btn' },
    { text: $r('app.string.guide_collection_detail_4'), anchorId: 'collection_detail__viewer' },
  ];
}
