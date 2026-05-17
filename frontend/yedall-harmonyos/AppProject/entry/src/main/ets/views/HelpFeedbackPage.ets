// HelpFeedbackPage.ets — 帮助与反馈页面
// 包含 FAQ、使用指南、反馈入口、关于信息

import { promptAction } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'

interface FaqItem {
  question: string
  answer: string
  expanded: boolean
}

@Builder
export function HelpFeedbackPageBuilder() {
  HelpFeedbackPage()
}

@Component
struct HelpFeedbackPage {
  @State faqs: FaqItem[] = [
    {
      question: '如何添加新的 IoT 设备？',
      answer: '打开设备电源，确保设备处于配网模式。在 App 首页点击「添加设备」，YeDall 将自动通过 BluFi 协议扫描附近的设备。选择设备后，输入 Wi-Fi 密码即可完成配网。',
      expanded: false
    },
    {
      question: 'Ctrl4U 安全控制台是什么？',
      answer: 'Ctrl4U 是 YeDall 的安全驾驶舱，提供三大核心能力：\n1. 人脸认证 —— 确保只有机主本人可以控制关键设备\n2. 安全地理位置 —— 验证设备操作来自可信位置\n3. DLP 防窥保护 —— 在公共场合自动隐藏敏感信息',
      expanded: false
    },
    {
      question: 'AI 助手能做什么？',
      answer: 'AI 助手基于设备上下文记忆技术，可以：\n• 语音/文字控制所有设备\n• 根据使用习惯主动推荐节能方案\n• 异常检测与安全告警\n• 回答设备使用问题',
      expanded: false
    },
    {
      question: '支持哪些品牌设备？',
      answer: 'YeDall 采用开放协议，理论上支持所有支持 MQTT/BluFi 的 IoT 设备。我们正在与多家厂商合作，未来将通过 OTA 扩展更多品牌支持。',
      expanded: false
    },
  ]
  @State feedbackText: string = ''
  private pageStack: NavPathStack = new NavPathStack()

  private onSubmitFeedback(): void {
    if (this.feedbackText.trim() === '') {
      promptAction.showToast({ message: '请输入反馈内容' })
      return
    }
    promptAction.showToast({ message: '感谢您的反馈！我们会尽快处理' })
    this.feedbackText = ''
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

          Text('帮助与反馈')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333')
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .backgroundColor('rgba(255, 255, 255, 0.65)')
        .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
        .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })

        Scroll() {
          Column({ space: 0 }) {
            // ═══ 常见问题 ═══
            Text('常见问题')
              .fontSize(13)
              .fontColor('#999')
              .fontWeight(FontWeight.Medium)
              .width('100%')
              .padding({ left: 20, top: 20, bottom: 8 })

            ForEach(this.faqs, (faq: FaqItem, index: number) => {
              Column() {
                Row() {
                  Text(faq.question)
                    .fontSize(15)
                    .fontColor('#333')
                    .fontWeight(FontWeight.Medium)
                    .layoutWeight(1)

                  Text(faq.expanded ? '▲' : '▼')
                    .fontSize(12)
                    .fontColor('#BBB')
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 14, bottom: 14 })
                .onClick(() => {
                  faq.expanded = !faq.expanded
                })

                if (faq.expanded) {
                  Text(faq.answer)
                    .fontSize(13)
                    .fontColor('#666')
                    .lineHeight(20)
                    .padding({ left: 16, right: 16, top: 0, bottom: 14 })
                    .width('100%')
                    .textAlign(TextAlign.Start)
                }
              }
              .width('100%')
              .backgroundColor('rgba(255, 255, 255, 0.58)')
              .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
              .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
            }, (faq: FaqItem, index: number) => index.toString())

            // ═══ 意见反馈 ═══
            Text('意见反馈')
              .fontSize(13)
              .fontColor('#999')
              .fontWeight(FontWeight.Medium)
              .width('100%')
              .padding({ left: 20, top: 20, bottom: 8 })

            Column() {
              TextArea({ text: this.feedbackText, placeholder: '请输入您的建议或遇到的问题…' })
                .height(120)
                .fontSize(14)
                .padding(12)
                .backgroundColor('#FAFAFA')
                .borderRadius(8)
                .onChange((value: string) => {
                  this.feedbackText = value
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 0, bottom: 0 })
            .backgroundColor('rgba(255, 255, 255, 0.58)')
            .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })

            Button('提交反馈')
              .width('90%').height(44)
              .fontSize(15)
              .fontColor('#FFF')
              .backgroundColor('#534AB7')
              .borderRadius(10)
              .margin({ top: 16, bottom: 20 })
              .onClick(() => this.onSubmitFeedback())

            // ═══ 关于 ═══
            Text('关于')
              .fontSize(13)
              .fontColor('#999')
              .fontWeight(FontWeight.Medium)
              .width('100%')
              .padding({ left: 20, top: 0, bottom: 8 })

            Row() {
              Text('版本号').fontSize(15).fontColor('#333').layoutWeight(1)
              Text('YeDall v3.0.1').fontSize(14).fontColor('#999')
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 14 })
            .backgroundColor('rgba(255, 255, 255, 0.58)')
            .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })

            Row() {
              Text('开源协议').fontSize(15).fontColor('#333').layoutWeight(1)
              Text('Apache 2.0 / MIT').fontSize(14).fontColor('#4A90D9')
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 14 })
            .backgroundColor('rgba(255, 255, 255, 0.58)')
            .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
            .border({ width: { bottom: 0.5 }, color: '#F0F0F0' })
            .onClick(() => {
              promptAction.showToast({ message: 'github.com/yedall' })
            })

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
