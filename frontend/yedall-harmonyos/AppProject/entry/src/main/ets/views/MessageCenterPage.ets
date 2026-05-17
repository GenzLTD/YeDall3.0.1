// MessageCenterPage.ets — 消息中心：系统通知、设备告警、AI 建议聚合

import { promptAction } from '@kit.ArkUI'

const TAG = 'MessageCenter'

interface Message {
  id: string
  type: 'alert' | 'info' | 'ai' | 'system'
  icon: string
  title: string
  content: string
  time: string
  unread: boolean
}

@Builder
export function MessageCenterPageBuilder() {
  MessageCenterPage()
}

@Component
struct MessageCenterPage {
  @State messages: Message[] = [
    { id: '1', type: 'alert', icon: '⚠️', title: '设备离线告警', content: '客厅智能灯带已离线超过 10 分钟，请检查网络连接', time: '2分钟前', unread: true },
    { id: '2', type: 'ai', icon: '🧠', title: 'AI 节能建议', content: '根据您的使用习惯，建议将卧室空调定时在 23:00 自动关闭，每月可节省约 15% 电费', time: '1小时前', unread: true },
    { id: '3', type: 'info', icon: '📱', title: '新设备加入', content: '「厨房智能插座」已通过 BluFi 安全配网加入您的家庭组', time: '3小时前', unread: false },
    { id: '4', type: 'system', icon: '🔄', title: '固件更新可用', content: '客厅空调固件 v2.4.1 已发布，包含安全漏洞修复和性能优化', time: '昨天', unread: false },
    { id: '5', type: 'ai', icon: '🧠', title: '场景推荐', content: '检测到您每晚 22:00 后使用卧室设备频率最高，推荐创建「晚安模式」一键关闭全屋灯光', time: '昨天', unread: false },
    { id: '6', type: 'alert', icon: '🔒', title: '安全提醒', content: '检测到陌生设备尝试连接您的家庭网络，已被 Ctrl4U 安全网关拦截', time: '2天前', unread: false },
  ]
  private pageStack: NavPathStack = new NavPathStack()

  private typeColor(type: string): string {
    switch (type) {
      case 'alert': return '#FFF3F0'
      case 'ai': return '#F3EEFF'
      case 'info': return '#E8F5E9'
      case 'system': return '#F5F5F5'
      default: return '#FFF'
    }
  }

  build() {
    NavDestination() {
      Column() {
        // 标题栏
        Row() {
          Text('←')
            .fontSize(22)
            .fontColor('#333')
            .padding({ right: 12 })
            .onClick(() => this.pageStack.pop())

          Text('消息中心')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333')
            .layoutWeight(1)

          Text('全部已读')
            .fontSize(13)
            .fontColor('#4A90D9')
            .onClick(() => promptAction.showToast({ message: '已标记全部已读' }))
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .backgroundColor('rgba(255, 255, 255, 0.65)')
        .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
        .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })

        Scroll() {
          Column({ space: 0 }) {
            ForEach(this.messages, (msg: Message) => {
              Row() {
                Column() {
                  Text(msg.icon).fontSize(22)
                }
                .width(44).height(44)
                .borderRadius(12)
                .backgroundColor(this.typeColor(msg.type))
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)

                Column({ space: 4 }) {
                  Row({ space: 6 }) {
                    Text(msg.title)
                      .fontSize(15)
                      .fontWeight(msg.unread ? FontWeight.Bold : FontWeight.Medium)
                      .fontColor('#333')
                      .layoutWeight(1)

                    Text(msg.time)
                      .fontSize(11)
                      .fontColor('#BBB')
                  }
                  .width('100%')

                  Text(msg.content)
                    .fontSize(13)
                    .fontColor('#666')
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .margin({ left: 12 })

                if (msg.unread) {
                  Column()
                    .width(8).height(8)
                    .borderRadius(4)
                    .backgroundColor('#F44336')
                }
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 14, bottom: 14 })
              .backgroundColor('rgba(255, 255, 255, 0.58)')
              .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
              .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
              .onClick(() => {
                promptAction.showToast({ message: msg.title })
              })
            }, (msg: Message) => msg.id)

            Column().height(40)
          }
          .width('100%')
        }
        .layoutWeight(1)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F6F8')
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
    .hideTitleBar(true)
  }
}
