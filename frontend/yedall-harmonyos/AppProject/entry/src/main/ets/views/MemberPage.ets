// MemberPage.ets — 成员管理页面
// 展示家庭成员列表，支持角色管理（业主/管理员/普通成员）、设备共享权限

import { promptAction } from '@kit.ArkUI'

const TAG = 'MemberPage'

interface Member {
  id: string
  name: string
  role: 'owner' | 'admin' | 'member'
  avatar: string
  deviceCount: number
  lastActive: string
}

@Builder
export function MemberPageBuilder() {
  MemberPage()
}

@Component
struct MemberPage {
  @State members: Member[] = [
    { id: '1', name: '张三', role: 'owner', avatar: '👤', deviceCount: 12, lastActive: '刚刚' },
    { id: '2', name: '李四', role: 'admin', avatar: '👩', deviceCount: 8, lastActive: '5分钟前' },
    { id: '3', name: '王五', role: 'member', avatar: '👨', deviceCount: 3, lastActive: '1小时前' },
    { id: '4', name: '赵六', role: 'member', avatar: '👧', deviceCount: 5, lastActive: '昨天' },
  ]
  private pageStack: NavPathStack = new NavPathStack()

  private roleLabel(role: string): string {
    switch (role) {
      case 'owner': return '业主'
      case 'admin': return '管理员'
      case 'member': return '成员'
      default: return role
    }
  }

  private roleColor(role: string): string {
    switch (role) {
      case 'owner': return '#534AB7'
      case 'admin': return '#4A90D9'
      case 'member': return '#81C784'
      default: return '#999'
    }
  }

  private onInvite(): void {
    promptAction.showToast({ message: '邀请成员功能开发中' })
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

          Text('成员管理')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333')
            .layoutWeight(1)
            .textAlign(TextAlign.Start)

          Text('+ 邀请')
            .fontSize(14)
            .fontColor('#4A90D9')
            .fontWeight(FontWeight.Medium)
            .onClick(() => this.onInvite())
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .backgroundColor('rgba(255, 255, 255, 0.65)')
        .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
        .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })

        Scroll() {
          Column({ space: 12 }) {
            // 统计卡片
            Row({ space: 0 }) {
              this.StatItem('👥', '家庭成员', `${this.members.length}`)
              this.StatItem('📱', '共享设备', '28')
              this.StatItem('🏠', '家庭组', '1')
            }
            .width('100%')
            .padding(16)
            .backgroundColor('rgba(255, 255, 255, 0.58)')
            .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
            .borderRadius(12)
            .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
            .margin({ top: 16 })

            // 成员列表标题
            Row() {
              Text('成员列表')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#333')
            }
            .width('100%')
            .padding({ left: 4, top: 8 })

            // 成员卡片
            ForEach(this.members, (member: Member) => {
              Row() {
                Column() {
                  Text(member.avatar)
                    .fontSize(28)
                }
                .width(48).height(48)
                .borderRadius(24)
                .backgroundColor('#F5F6F8')
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)

                Column({ space: 3 }) {
                  Row({ space: 6 }) {
                    Text(member.name)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor('#333')

                    Text(this.roleLabel(member.role))
                      .fontSize(10)
                      .fontColor('#FFF')
                      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                      .backgroundColor(this.roleColor(member.role))
                      .borderRadius(8)
                  }

                  Text(`${member.deviceCount} 台设备 · ${member.lastActive}`)
                    .fontSize(12)
                    .fontColor('#999')
                }
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 12 })
                .layoutWeight(1)

                Text('›')
                  .fontSize(20)
                  .fontColor('#CCC')
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 14, bottom: 14 })
              .backgroundColor('rgba(255, 255, 255, 0.58)')
              .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
              .borderRadius(12)
              .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
              .onClick(() => {
                promptAction.showToast({ message: `${member.name} 详情（开发中）` })
              })
            }, (member: Member) => member.id)

            Column().height(40)
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
        }
        .layoutWeight(1)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F6F8')
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
    .hideTitleBar(true)
  }

  @Builder
  StatItem(icon: string, label: string, value: string) {
    Column({ space: 4 }) {
      Text(icon).fontSize(20)
      Text(value).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#333')
      Text(label).fontSize(11).fontColor('#999')
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }
}
