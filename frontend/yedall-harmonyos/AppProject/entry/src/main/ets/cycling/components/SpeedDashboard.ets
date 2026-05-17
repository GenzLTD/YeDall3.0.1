// cycling/components/SpeedDashboard.ets
// 骑行速度仪表盘 — 实时速度 + 数据行

@Component
export struct SpeedDashboard {
  @Prop currentSpeed: number = 0;
  @Prop totalDistance: number = 0;
  @Prop rideDuration: number = 0;
  @Prop avgSpeed: number = 0;
  @Prop maxSpeed: number = 0;

  build() {
    Column({ space: 12 }) {
      // 速度主显示
      Text(this.currentSpeed.toFixed(1))
        .fontSize(72)
        .fontWeight(FontWeight.Bold)
        .fontColor('#2196F3')
        .fontFamily('sans-serif-medium')

      Text('公里/小时')
        .fontSize(16)
        .fontColor('#999')
        .margin({ top: -14 })

      Divider()
        .strokeWidth(1)
        .color('#F0F0F0')
        .margin({ top: 8, bottom: 8 })

      // 数据行
      Row({ space: 0 }) {
        this.StatItem('里程', `${this.totalDistance.toFixed(2)} km`)
        this.StatItem('时长', this.formatTime(this.rideDuration))
        this.StatItem('均速', `${this.avgSpeed.toFixed(1)} km/h`)
        this.StatItem('极速', `${this.maxSpeed.toFixed(1)} km/h`)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceEvenly)
    }
    .width('100%')
    .padding(20)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(20)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  StatItem(label: string, value: string) {
    Column({ space: 4 }) {
      Text(value)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor('#212121')
        .maxLines(1)
      Text(label)
        .fontSize(12)
        .fontColor('#999')
    }
    .alignItems(HorizontalAlign.Center)
  }

  private formatTime(seconds: number): string {
    const h = Math.floor(seconds / 3600);
    const m = Math.floor((seconds % 3600) / 60);
    const s = Math.floor(seconds % 60);
    if (h > 0) return `${h}:${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
    return `${m}:${s.toString().padStart(2, '0')}`;
  }
}
