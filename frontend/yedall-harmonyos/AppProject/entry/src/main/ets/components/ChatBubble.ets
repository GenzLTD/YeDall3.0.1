// components/ChatBubble.ets
// AI 对话气泡 — 区分用户/AI 消息

import { ChatMessage } from '../models/YeDallModels';

@Component
export struct ChatBubble {
  @Prop message: ChatMessage;
  @Prop isStreaming: boolean = false;  // 流式打字中的闪烁光标

  build() {
    Row() {
      if (this.message.role === 'user') {
        Blank()
      }

      Column() {
        // 角色标签
        Text(this.message.role === 'user' ? '我' : 'YeDall')
          .fontSize(11)
          .fontColor(this.message.role === 'user' ? '#4A90D9' : '#7C4DFF')
          .fontWeight(FontWeight.Medium)
          .margin({ bottom: 4 })

        // 消息内容
        Text(this.message.content + (this.isStreaming ? '▌' : ''))
          .fontSize(15)
          .fontColor('#1A1A1A')
          .lineHeight(22)
          .textAlign(this.message.role === 'user' ? TextAlign.End : TextAlign.Start)
          .width('100%')
      }
      .padding({ left: 14, right: 14, top: 10, bottom: 10 })
      .borderRadius({
        topLeft: this.message.role === 'user' ? 16 : 4,
        topRight: this.message.role === 'user' ? 4 : 16,
        bottomLeft: 16,
        bottomRight: 16
      })
      .backgroundColor(this.message.role === 'user' ? '#E3F2FD' : '#F5F0FF')
      .constraintSize({ maxWidth: '75%' })
      .margin({ bottom: 8 })

      if (this.message.role === 'assistant' || this.message.role === 'system') {
        Blank()
      }
    }
    .width('100%')
    .padding({ left: 8, right: 8 })
  }
}
