// components/StatusDot.ets
// 在线状态指示灯 — 圆点，绿色在线 / 灰色离线

@Component
export struct StatusDot {
  @Prop online: boolean = false;
  @Prop dotSize: number = 10;

  build() {
    Circle({ width: this.dotSize, height: this.dotSize })
      .fill(this.online ? '#4CAF50' : '#BDBDBD')
      .shadow({
        radius: this.online ? 4 : 0,
        color: this.online ? '#404CAF50' : '#00000000'
      })
  }
}
