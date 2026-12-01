/**
 * 回车 · 共享弹窗 AppDialog（D3，§1.1 surface/dialog）
 *
 * 遮罩与卡片是 Stack 同层兄弟：点遮罩关、点卡片不关。
 * 出现动画由 visible 的 @Watch 驱动（不能用 aboutToAppear——组件在页面挂载时就存在，
 * visible 变真时不会再触发 aboutToAppear，op 会一直是 0，卡片永久透明）。
 *
 * 2026-12-01 成就弹窗统一批：
 *  - 动画改显式 `animateTo`（原 `.animation()` 隐式动画在「同一可见期内换内容」时
 *    无法干净重放：先 1→0 再 0→1 会互相打断）。显式写法参数不变（D6：200ms EaseOut），
 *    所有 AppDialog 使用者观感不变，但可用 `presentKey` 重放同一条入场动画。
 *  - `presentKey`：同一可见期内换下一条（成就队列连续弹）时自增，重放入场动画。
 *    缺省空串 = 不重放，旧调用方零改动。
 */

@Component
export struct AppDialog {
  @Prop @Watch('onVisible') visible: boolean = false;
  /** 同一可见期内的重放键：值变化即重放入场动画（成就队列逐条弹用）。 */
  @Prop @Watch('onPresentKey') presentKey: string = '';
  @Prop widthVp: number = 673.7;
  @Prop heightVp: number = 720;
  @State op: number = 0;
  onClose: () => void = (): void => {};
  @BuilderParam content: () => void;

  aboutToAppear(): void {
    this.onVisible();
  }

  onVisible(): void {
    if (this.visible) {
      this.playEnter();
    } else {
      this.op = 0;
    }
  }

  onPresentKey(): void {
    if (this.visible) {
      this.playEnter();
    }
  }

  /** D6 入场：先无动画归零，再 200ms EaseOut 淡入（重放时不会先播一次淡出）。 */
  private playEnter(): void {
    this.op = 0;
    setTimeout(() => {
      try {
        this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
          this.op = 1;
        });
      } catch (e) {
        this.op = 1;
      }
    }, 16);
  }

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('rgba(0,0,0,0.6)')
          .onClick(() => { this.onClose(); })
        Column() {
          this.content()
        }
        .width(320).padding(20).borderRadius(12).backgroundColor('#211b16')
        .opacity(this.op)
      }
      .width('100%').height('100%')
    }
  }
}
