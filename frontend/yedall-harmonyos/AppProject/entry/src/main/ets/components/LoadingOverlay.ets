// components/LoadingOverlay.ets
// 全屏加载遮罩 — 带 LoadingProgress 和可选提示文字

@Component
export struct LoadingOverlay {
  @Prop visible: boolean = false;
  @Prop message: string = '加载中...';

  build() {
    if (this.visible) {
      Stack() {
        Column({ space: 16 }) {
          LoadingProgress()
            .width(40)
            .height(40)
            .color('#4A90D9')
          Text(this.message)
            .fontSize(14)
            .fontColor('#666')
        }
        .padding(32)
        .backgroundColor(Color.White)
        .borderRadius(16)
        .shadow({ radius: 12, color: '#20000000' })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#40000000')  // 半透明遮罩
      .zIndex(999)
    }
  }
}
