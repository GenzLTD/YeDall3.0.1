// pages/DeviceListPage.ets
// 设备列表页面入口 — NavDestination 包装器（用于 Navigation 导航）

import { DeviceListContent } from './DeviceListContent';

@Builder
export function DeviceListPageBuilder() {
  DeviceListPage()
}

@Component
struct DeviceListPage {
  private pageStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      Column() {
        DeviceListContent({ parentPageStack: this.pageStack })
      }
      .width('100%')
      .height('100%')
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
  }
}
