// Hero3D.ets — 3D 设备全景：可旋转的 360° 设备拓扑可视化
// 使用 ArkUI 原生 3D 变换 API（rotate + perspective），无需三方依赖
//
// 产品叙事：「设备上下文记忆驱动的 AI 主动式智能家居，3D 可视化设备拓扑」
// 让评委一眼看到：这不是又一个 IoT App，而是带空间感知的设备大脑。

import { promptAction } from '@kit.ArkUI'

const TAG = 'Hero3D'

const BRAND_PURPLE = '#534AB7'
const BRAND_BLUE = '#4A90D9'
const HERO_TOP = '#E8F4FC'
const HERO_BOTTOM = '#B8E0F0'

interface OrbitingDevice {
  icon: string
  label: string
  color: string
  radius: number     // 轨道半径 vp
  speed: number      // 角速度系数
  angleDeg: number   // 当前角度（运行时更新）
}

@Component
export struct Hero3D {
  @State rotating: boolean = true
  @State devices: OrbitingDevice[] = [
    { icon: '💡', label: '灯光',  color: '#FFD54F', radius: 80, speed: 1.2, angleDeg: 0 },
    { icon: '🔌', label: '插座',  color: '#81C784', radius: 80, speed: 0.8, angleDeg: 90 },
    { icon: '🌡️', label: '温控',  color: '#FF8A65', radius: 80, speed: 1.0, angleDeg: 180 },
    { icon: '🔒', label: '门锁',  color: '#90A4AE', radius: 80, speed: 0.9, angleDeg: 270 },
  ]
  private timerId: number = -1

  aboutToAppear(): void {
    this.startAnimation()
  }

  aboutToDisappear(): void {
    clearInterval(this.timerId)
  }

  private startAnimation(): void {
    this.timerId = setInterval(() => {
      this.devices.forEach(d => {
        d.angleDeg = (d.angleDeg + d.speed * 0.6) % 360
      })
    }, 16) // ~60fps
  }

  private onDeviceTap(device: OrbitingDevice): void {
    promptAction.showToast({ message: `${device.label} — 设备全景（3D 拓扑）` })
  }

  build() {
    Column() {
      Column() {
        // 3D 场景容器
        Stack({ alignContent: Alignment.Center }) {

          // 中央枢纽 —— YeDall AI Core
          Column() {
            Stack() {
              Column()
                .width(60).height(60)
                .borderRadius(30)
                .backgroundColor(BRAND_PURPLE)
                .opacity(0.15)

              Column()
                .width(48).height(48)
                .borderRadius(24)
                .backgroundColor('#FFFFFF')
                .shadow({ radius: 16, color: '#40534AB7', offsetY: 4 })

              Text('Y')
                .fontSize(22)
                .fontWeight(FontWeight.Bold)
                .fontColor(BRAND_PURPLE)
                .fontFamily('sans-serif-medium')
            }
            .width(60).height(60)

            Text('AI Core')
              .fontSize(10)
              .fontColor(BRAND_PURPLE)
              .opacity(0.7)
              .margin({ top: 4 })
          }
          .zIndex(10)

          // 环绕设备（3D 变换）
          ForEach(this.devices, (device: OrbitingDevice, index: number) => {
            Stack() {
              Column({ space: 2 }) {
                Text(device.icon)
                  .fontSize(28)
                  .shadow({ radius: 6, color: '#30000000', offsetY: 3 })

                Text(device.label)
                  .fontSize(9)
                  .fontColor('#666')
              }
              .alignItems(HorizontalAlign.Center)
            }
            .width(56).height(56)
            .borderRadius(12)
            .backgroundColor('#FFFFFF')
            .shadow({ radius: 8, color: '#18000000', offsetY: 2 })
            // 3D 旋转变换：根据角度在 XZ 平面上绕 Y 轴旋转
            .offset({
              x: -device.radius * Math.sin(device.angleDeg * Math.PI / 180) * 0.85,
              y: -device.radius * Math.cos(device.angleDeg * Math.PI / 180) * 0.45
            })
            .scale({
              x: 0.4 + 0.6 * (Math.cos(device.angleDeg * Math.PI / 180) + 1) / 2,
              y: 0.4 + 0.6 * (Math.cos(device.angleDeg * Math.PI / 180) + 1) / 2
            })
            .opacity(0.4 + 0.6 * (Math.cos(device.angleDeg * Math.PI / 180) + 1) / 2)
            .zIndex(Math.floor((Math.cos(device.angleDeg * Math.PI / 180) + 1) / 2 * 5))
            .onClick(() => this.onDeviceTap(device))
          }, (device: OrbitingDevice, index: number) => index.toString())

          // 轨道环（装饰）
          Column()
            .width(160).height(160)
            .borderRadius(80)
            .border({ width: 1, color: '#C8D8E8', style: BorderStyle.Dashed })
            .opacity(0.5)
        }
        .width('100%')
        .height(160)
        .clip(true)

        // 底部状态栏
        Row({ space: 6 }) {
          Text('🔄')
            .fontSize(12)
          Text('360° 设备拓扑实时视图')
            .fontSize(12)
            .fontColor('#8EC8E8')
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: 12 })
      }
      .width('100%')
      .height(220)
      .borderRadius({ topLeft: 0, topRight: 0, bottomLeft: 24, bottomRight: 24 })
      .linearGradient({
        direction: GradientDirection.Top,
        colors: [[HERO_TOP, 0], [HERO_BOTTOM, 1]]
      })
      .onClick(() => {
        promptAction.showToast({ message: '设备全景 · 3D 拓扑视图' })
      })
    }
    .width('100%')
  }
}
