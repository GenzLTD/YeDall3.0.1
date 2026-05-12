// pages/AiChatPage.ets
// AI 对话页面入口 — NavDestination 包装器（用于 Navigation 导航）

import { AiChatContent } from './AiChatContent';

@Builder
export function AiChatPageBuilder() {
  AiChatPage()
}

@Component
struct AiChatPage {
  private pageStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      Column() {
        AiChatContent()
      }
      .width('100%')
      .height('100%')
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
  }
}
