// pages/AiChatContent.ets

import { ApiService } from '../services/ApiService';
import { SseClient, SseState, DeepSeekMessage } from '../services/SseClient';
import { ChatMessage, Conversation } from '../models/YeDallModels';
import { ChatBubble } from '../components/ChatBubble';
import { Config } from '../common/Config';
import { promptAction } from '@kit.ArkUI';

@Component
export struct AiChatContent {
  @State messages: ChatMessage[] = [];
  @State inputText: string = '';
  @State isLoading: boolean = false;
  @State isStreaming: boolean = false;
  @State streamingContent: string = '';
  @State conversationId: string | null = null;
  @State sseState: SseState = SseState.DONE;
  @State showSidebar: boolean = false;
  @State conversations: Conversation[] = [];
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.loadConversations();
    this.addSystemMessage('你好！我是 YeDall 智能助手，可以帮你管理设备、规划场景。试试说"打开客厅的灯"或"帮我设置回家模式"。');
  }

  async loadConversations(): Promise<void> {
    try {
      this.conversations = await ApiService.getConversations();
    } catch (err) {
      // 静默失败
    }
  }

  async loadHistory(convId: string): Promise<void> {
    try {
      const history: ChatMessage[] = await ApiService.getMessages(convId);
      this.messages = history;
      this.conversationId = convId;
      this.scrollToBottom();
    } catch (err) {
      promptAction.showToast({ message: '加载历史失败' });
    }
  }

  addSystemMessage(content: string): void {
    this.messages.push({
      messageId: `sys_${Date.now()}`,
      conversationId: '',
      role: 'system',
      content: content,
      createdAt: Date.now()
    });
  }

  async sendMessage(): Promise<void> {
    const text: string = this.inputText.trim();
    if (!text || this.isStreaming) return;

    const userMsg: ChatMessage = {
      messageId: `user_${Date.now()}`,
      conversationId: this.conversationId || '',
      role: 'user',
      content: text,
      createdAt: Date.now()
    };
    this.messages = [...this.messages, userMsg];
    this.inputText = '';
    this.scrollToBottom();

    const aiMsg: ChatMessage = {
      messageId: `ai_${Date.now()}`,
      conversationId: this.conversationId || '',
      role: 'assistant',
      content: '',
      createdAt: Date.now()
    };
    this.messages = [...this.messages, aiMsg];
    this.isLoading = true;
    this.isStreaming = true;
    this.streamingContent = '';

    // 根据 AI 端点模式选择调用方式
    if (Config.isDeepSeekDirect) {
      // DeepSeek 直连模式：构建完整 messages 数组（含历史上下文）
      const dsMessages: DeepSeekMessage[] = this.buildDeepSeekMessages(text);
      SseClient.streamChatDeepSeek(dsMessages, {
        onToken: (token: string) => {
          this.streamingContent += token;
          const updatedMessages: ChatMessage[] = [...this.messages];
          const lastMsg: ChatMessage = updatedMessages[updatedMessages.length - 1];
          if (lastMsg.role === 'assistant') {
            lastMsg.content = this.streamingContent;
          }
          this.messages = updatedMessages;
          this.scrollToBottom();
        },

        onDone: (fullText: string, _convId: string) => {
          const finalMessages: ChatMessage[] = [...this.messages];
          const lastMsg: ChatMessage = finalMessages[finalMessages.length - 1];
          if (lastMsg.role === 'assistant') {
            lastMsg.content = fullText;
          }
          this.messages = finalMessages;
          this.isLoading = false;
          this.isStreaming = false;
          this.streamingContent = '';
        },

        onError: (err: Error) => {
          promptAction.showToast({ message: `对话失败: ${err.message}` });
          this.isLoading = false;
          this.isStreaming = false;
          const filtered: ChatMessage[] = this.messages.filter(m => m.content !== '');
          this.messages = filtered;
        },

        onStateChange: (state: SseState) => {
          this.sseState = state;
        }
      });
    } else {
      // 后端代理模式（原有逻辑）
      SseClient.streamChat(text, this.conversationId, {
        onToken: (token: string) => {
          this.streamingContent += token;
          const updatedMessages: ChatMessage[] = [...this.messages];
          const lastMsg: ChatMessage = updatedMessages[updatedMessages.length - 1];
          if (lastMsg.role === 'assistant') {
            lastMsg.content = this.streamingContent;
          }
          this.messages = updatedMessages;
          this.scrollToBottom();
        },

        onDone: (fullText: string, convId: string) => {
          if (convId && !this.conversationId) {
            this.conversationId = convId;
          }
          const finalMessages: ChatMessage[] = [...this.messages];
          const lastMsg: ChatMessage = finalMessages[finalMessages.length - 1];
          if (lastMsg.role === 'assistant') {
            lastMsg.content = fullText;
            lastMsg.conversationId = convId || this.conversationId || '';
          }
          this.messages = finalMessages;
          this.isLoading = false;
          this.isStreaming = false;
          this.streamingContent = '';
          this.loadConversations();
        },

        onError: (err: Error) => {
          promptAction.showToast({ message: `对话失败: ${err.message}` });
          this.isLoading = false;
          this.isStreaming = false;
          const filtered: ChatMessage[] = this.messages.filter(m => m.content !== '');
          this.messages = filtered;
        },

        onStateChange: (state: SseState) => {
          this.sseState = state;
        }
      });
    }
  }

  scrollToBottom(): void {
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom);
    }, 100);
  }

  /**
   * 将本地消息历史转为 DeepSeek API 格式的 messages 数组
   * DeepSeek 要求: [{ role: 'user'|'assistant', content: string }]
   * 过滤掉 system 消息（role 为 system 的消息用于 UI 欢迎语，不参与对话上下文）
   */
  buildDeepSeekMessages(currentText: string): DeepSeekMessage[] {
    const dsMessages: DeepSeekMessage[] = [];
    // 遍历现有消息历史，过滤 system 消息
    for (let i = 0; i < this.messages.length; i++) {
      const msg: ChatMessage = this.messages[i];
      if (msg.role === 'system') continue;
      if (msg.role === 'user' || msg.role === 'assistant') {
        dsMessages.push({ role: msg.role, content: msg.content });
      }
    }
    // 追加当前用户输入
    dsMessages.push({ role: 'user', content: currentText });
    return dsMessages;
  }

  startNewChat(): void {
    this.conversationId = null;
    this.messages = [];
    this.addSystemMessage('开始新对话。试试说"打开客厅的灯"或"帮我设置回家模式"。');
    this.showSidebar = false;
  }

  build() {
    Stack() {
      Column() {
        this.Toolbar()
        this.MessageList()
        this.InputArea()
      }
      .width('100%')
      .height('100%')
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })

      if (this.showSidebar) {
        this.Sidebar()
      }
    }
  }

  @Builder
  Toolbar() {
    Row() {
      Button() {
        Text('☰')
          .fontSize(20)
          .fontColor('#333')
      }
      .width(40).height(40)
      .backgroundColor(Color.Transparent)
      .onClick(() => { this.showSidebar = !this.showSidebar })

      Text(this.conversationId ? '对话中' : '新对话')
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)

      Button() {
        Text('＋')
          .fontSize(20)
          .fontColor('#4A90D9')
      }
      .width(40).height(40)
      .backgroundColor(Color.Transparent)
      .onClick(() => this.startNewChat())
    }
    .width('100%')
    .height(56)
    .padding({ left: 8, right: 8 })
    .backgroundColor('rgba(255, 255, 255, 0.65)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  MessageList() {
    List({ scroller: this.scroller }) {
      ForEach(this.messages, (msg: ChatMessage, index: number) => {
        ListItem() {
          ChatBubble({
            message: msg,
            isStreaming: this.isStreaming &&
              index === this.messages.length - 1 &&
              msg.role === 'assistant'
          })
        }
      }, (msg: ChatMessage) => msg.messageId)
    }
    .layoutWeight(1)
    .width('100%')
    .padding({ top: 8, bottom: 8 })
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  InputArea() {
    Row() {
      TextArea({ placeholder: '输入消息，如"打开客厅的灯"...' })
        .placeholderColor('#BBB')
        .fontSize(15)
        .backgroundColor('#F0F0F0')
        .borderRadius(20)
        .padding({ left: 16, right: 16, top: 10, bottom: 10 })
        .layoutWeight(1)
        .maxLines(4)
        .onChange((value: string) => {
          this.inputText = value;
        })
        .onSubmit(() => {
          this.sendMessage();
        })

      Button() {
        if (this.isLoading) {
          LoadingProgress()
            .width(20).height(20)
            .color(Color.White)
        } else {
          Text('↑')
            .fontSize(18)
            .fontColor(Color.White)
        }
      }
      .width(40).height(40)
      .borderRadius(20)
      .backgroundColor(this.inputText.trim() && !this.isLoading ? '#4A90D9' : '#CCC')
      .margin({ left: 8 })
      .enabled(!!this.inputText.trim() && !this.isLoading)
      .onClick(() => this.sendMessage())
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 8, bottom: 12 })
    .backgroundColor('rgba(255, 255, 255, 0.65)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { top: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  Sidebar() {
    Row() {
      Column() {
        Row() {
          Text('对话列表')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)

          Blank()

          Button() {
            Text('✕')
              .fontSize(16)
              .fontColor('#666')
          }
          .width(32).height(32)
          .backgroundColor(Color.Transparent)
          .onClick(() => { this.showSidebar = false })
        }
        .width('100%')
        .padding(16)

        Button('+ 新对话')
          .fontSize(14)
          .width('100%')
          .backgroundColor('#4A90D9')
          .borderRadius(10)
          .margin({ left: 16, right: 16, bottom: 12 })
          .onClick(() => this.startNewChat())

        List({ space: 4 }) {
          ForEach(this.conversations, (conv: Conversation) => {
            ListItem() {
              Row() {
                Column({ space: 4 }) {
                  Text(conv.title || '新对话')
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(conv.lastMessage || '')
                    .fontSize(12)
                    .fontColor('#999')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 10 })
              .borderRadius(8)
              .backgroundColor(this.conversationId === conv.conversationId ? '#E3F2FD' : Color.Transparent)
              .onClick(() => {
                this.loadHistory(conv.conversationId);
                this.showSidebar = false;
              })
            }
          }, (conv: Conversation) => conv.conversationId)
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('80%')
      .height('100%')
      .backgroundColor('rgba(255, 255, 255, 0.88)')
      .backgroundBlurStyle(BlurStyle.Thick, { colorMode: ThemeColorMode.SYSTEM })
      .border({ width: { left: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })

      Column()
        .width('20%')
        .height('100%')
        .onClick(() => { this.showSidebar = false })
    }
    .width('100%')
    .height('100%')
    .zIndex(100)
  }
}
