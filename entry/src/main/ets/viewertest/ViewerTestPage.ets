/**
 * 3D 查看器 P0 · 测试页（临时，P1 开工前删除）
 *
 * 只回答三个问题：能不能加载、能不能交互、性能够不够。
 * 不接收藏流、不改打字页、不落正式文案。
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { applyImmersive, Insets } from '../services/Immersive';

const DOMAIN: number = 0x0000;
const TAG: string = 'ViewerP0';

@Entry
@Component
struct ViewerTestPage {
  @State topInset: number = 28;
  @State bottomInset: number = 0;
  @State winWidthVp: number = 400;
  @State winHeightVp: number = 800;
  @State statusText: string = 'E0 脚手架就绪';

  aboutToAppear(): void {
    hilog.info(DOMAIN, TAG, 'ViewerTestPage aboutToAppear');
    this.setupImmersive();
  }

  private async setupImmersive(): Promise<void> {
    const insets: Insets = await applyImmersive(this.getUIContext());
    this.topInset = insets.top;
    this.bottomInset = insets.bottom;
    hilog.info(DOMAIN, TAG, 'insets top=%{public}s bottom=%{public}s',
      this.topInset.toFixed(1), this.bottomInset.toFixed(1));
  }

  private heroHeightVp(): number {
    return this.winWidthVp >= 600 ? 320 : 260;
  }

  build() {
    Stack() {
      Column() {
        // 顶栏（沉浸式：顶距 = topInset）
        Row() {
          Text('3D 查看器 P0')
            .fontSize(17).fontColor('#e8ddc9').fontWeight(FontWeight.Medium)
          Blank()
          Text(this.statusText)
            .fontSize(12).fontColor('rgba(232,221,201,0.5)')
        }
        .width('100%')
        .height(56 + this.topInset)
        .padding({ left: 20, right: 20, top: this.topInset })
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            // E1 起在此放 Component3D
            Column() {
              Text('3D viewer 占位')
                .fontSize(15).fontColor('rgba(232,221,201,0.5)')
            }
            .width('100%').height(this.heroHeightVp())
            .backgroundColor('#241c16')
            .borderRadius(12)
            .justifyContent(FlexAlign.Center)

            Text('E0：独立测试 Ability／页面脚手架，模型已入 rawfile/3d。')
              .fontSize(15).lineHeight(24).fontColor('rgba(232,221,201,0.75)')
              .width('100%').margin({ top: 16 })

            // 滚动测试填充（E2 验证纵向手势归页面 Scroll）
            ForEach([1, 2, 3, 4, 5, 6, 7, 8], (n: number) => {
              Text('滚动填充段落 ' + n.toString())
                .fontSize(15).lineHeight(24).fontColor('rgba(232,221,201,0.5)')
                .width('100%').margin({ top: 12 })
            }, (n: number) => n.toString())
          }
          .width('100%').padding({ left: 20, right: 20, bottom: this.bottomInset + 24 })
        }
        .layoutWeight(1).width('100%').scrollBar(BarState.Auto)
      }
      .width('100%').height('100%')
    }
    .width('100%').height('100%')
    .backgroundColor('#1a1713')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAreaChange((oldArea: Area, newArea: Area) => {
      const w: number = newArea.width as number;
      const h: number = newArea.height as number;
      if (w > 0 && h > 0) {
        this.winWidthVp = w;
        this.winHeightVp = h;
      }
    })
  }
}
