// cycling/components/RideStatsCard.ets
// 骑行数据卡片 — 可复用的统计展示

@Component
export struct RideStatsCard {
  @Prop icon: string = '🚴';
  @Prop value: string = '0';
  @Prop unit: string = '';
  @Prop label: string = '';
  @Prop accentColor: string = '#2196F3';

  build() {
    Column({ space: 6 }) {
      Text(this.icon)
        .fontSize(28)

      Row({ space: 2 }) {
        Text(this.value)
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.accentColor)
        if (this.unit) {
          Text(this.unit)
            .fontSize(12)
            .fontColor('#999')
            .margin({ top: 8 })
        }
      }

      Text(this.label)
        .fontSize(12)
        .fontColor('#999')
    }
    .width('100%')
    .padding({ top: 14, bottom: 14 })
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
