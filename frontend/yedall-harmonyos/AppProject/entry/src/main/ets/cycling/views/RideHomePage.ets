// cycling/views/RideHomePage.ets
// 骑行首页 — 入口导航 + 快捷功能

import { RideStatsCard } from '../components/RideStatsCard';

const BLUE = '#2196F3';
const BG = '#F5F6F8';
const WHITE = '#FFFFFF';
const TEXT_PRIMARY = '#212121';
const TEXT_HINT = '#999999';

@Builder
export function RideHomePageBuilder() {
  RideHomePage()
}

@Component
struct RideHomePage {
  private pageStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        // 顶部标题栏
        this.TopBar();

        Scroll() {
          Column({ space: 16 }) {
            // Hero 区域
            this.HeroBanner();

            // 快捷操作
            this.QuickActions();

            // 骑行统计
            this.RideStatistics();

            // 最近骑行
            this.RecentRides();
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 24 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(BG)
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

  @Builder
  TopBar() {
    Row() {
      Text('←')
        .fontSize(24)
        .fontColor(TEXT_PRIMARY)
        .onClick(() => this.pageStack.pop())

      Text('骑行助手')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .margin({ left: 8 })

      Blank()

      Text('📋')
        .fontSize(20)
        .onClick(() => this.pageStack.pushPathByName('RideReportPage', undefined))
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .backgroundColor('rgba(255, 255, 255, 0.65)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  HeroBanner() {
    Stack() {
      Column({ space: 8 }) {
        Text('🚴')
          .fontSize(48)

        Text('开始你的骑行之旅')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)

        Text('扫码解锁 · 实时追踪 · 安全守护')
          .fontSize(14)
          .fontColor(TEXT_HINT)
      }
      .width('100%')
      .padding({ top: 32, bottom: 32 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .borderRadius(20)
    .backgroundColor('#E3F2FD')
  }

  @Builder
  QuickActions() {
    Column({ space: 12 }) {
      Text('快捷操作')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width('100%')

      Row({ space: 12 }) {
        this.ActionCard('📷', '扫码解锁', BLUE, () => {
          this.pageStack.pushPathByName('ConfirmUnlockPage', undefined)
        })
        this.ActionCard('🗺️', '地图找车', '#FF9800', () => {
          this.pageStack.pushPathByName('FindBikePage', undefined)
        })
      }
      .width('100%')
    }
  }

  @Builder
  ActionCard(icon: string, label: string, color: string, action: () => void) {
    Column({ space: 10 }) {
      Column() {
        Text(icon).fontSize(32)
      }
      .width(56).height(56).borderRadius(28)
      .backgroundColor(color + '20')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Text(label)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(TEXT_PRIMARY)
    }
    .layoutWeight(1)
    .height(120)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => action())
  }

  @Builder
  RideStatistics() {
    Column({ space: 12 }) {
      Text('骑行统计')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width('100%')

      Row({ space: 8 }) {
        RideStatsCard({ icon: '🛣️', value: '0', unit: 'km', label: '总里程' })
        RideStatsCard({ icon: '⏱️', value: '0', unit: 'h', label: '总时长', accentColor: '#4CAF50' })
        RideStatsCard({ icon: '🌳', value: '0', unit: 'kg', label: '碳减排', accentColor: '#8BC34A' })
      }
      .width('100%')
    }
  }

  @Builder
  RecentRides() {
    Column({ space: 12 }) {
      Text('最近骑行')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width('100%')

      Column() {
        Text('暂无骑行记录')
          .fontSize(14)
          .fontColor(TEXT_HINT)
      }
      .width('100%')
      .height(80)
      .backgroundColor('rgba(255, 255, 255, 0.58)')
      .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
      .borderRadius(16)
      .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
  }
}
