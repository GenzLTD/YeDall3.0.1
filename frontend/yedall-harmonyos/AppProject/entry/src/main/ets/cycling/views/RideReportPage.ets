// cycling/views/RideReportPage.ets
// 骑行报告页 — 骑行完成后数据总结 + 轨迹回放

import { RideStatsCard } from '../components/RideStatsCard';
import { RIDE_CONSTANTS } from '../models/RideModels';
import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';

const BLUE = '#2196F3';
const BG = '#F5F6F8';
const WHITE = '#FFFFFF';
const TEXT_PRIMARY = '#212121';
const TEXT_HINT = '#999999';
const GREEN = '#4CAF50';
const ORANGE = '#FF9800';

@Builder
export function RideReportPageBuilder() {
  RideReportPage()
}

@Component
struct RideReportPage {
  private pageStack: NavPathStack = new NavPathStack();

  @State distance: number = 0;
  @State duration: number = 0;
  @State avgSpeed: number = 0;
  @State maxSpeed: number = 0;
  @State calories: number = 0;
  @State carbonReduction: number = 0;
  @State bikeId: string = '';

  aboutToAppear(): void {
    const bikeIdRaw = AppStorage.get<string>('rideReport_bikeId');
    const distRaw = AppStorage.get<number>('rideReport_distance');
    const durRaw = AppStorage.get<number>('rideReport_duration');
    const avgRaw = AppStorage.get<number>('rideReport_avgSpeed');
    const maxRaw = AppStorage.get<number>('rideReport_maxSpeed');
    const calRaw = AppStorage.get<number>('rideReport_calories');

    this.bikeId = (typeof bikeIdRaw === 'string') ? bikeIdRaw : '';
    this.distance = (typeof distRaw === 'number') ? distRaw : 0;
    this.duration = (typeof durRaw === 'number') ? durRaw : 0;
    this.avgSpeed = (typeof avgRaw === 'number') ? avgRaw : 0;
    this.maxSpeed = (typeof maxRaw === 'number') ? maxRaw : 0;
    this.calories = (typeof calRaw === 'number') ? calRaw : 0;
    this.carbonReduction = Math.floor(this.distance * RIDE_CONSTANTS.CARBON_PER_KM);
  }

  private formatDuration(seconds: number): string {
    const h = Math.floor(seconds / 3600);
    const m = Math.floor((seconds % 3600) / 60);
    if (h > 0) return `${h}h ${m}min`;
    return `${m}分钟`;
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 20 }) {
          // 完成横幅
          this.CompletionBanner();

          // 数据概览
          this.DataOverview();

          // 轨迹地图占位
          this.RoutePreview();

          // 成绩评价
          this.Achievement();

          // 操作按钮
          this.ActionButtons();
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 0, bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(BG)
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })
      .scrollBar(BarState.Off)
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack;
    })
    .hideTitleBar(true)
  }

  @Builder
  CompletionBanner() {
    Column({ space: 12 }) {
      Text('🏆')
        .fontSize(48)

      Text('骑行完成！')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)

      Text('太棒了，继续保持环保出行')
        .fontSize(14)
        .fontColor('#BBDEFB')
    }
    .width('100%')
    .padding({ top: 40, bottom: 30 })
    .borderRadius({ bottomLeft: 28, bottomRight: 28 })
    .backgroundColor(BLUE)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  DataOverview() {
    Column({ space: 12 }) {
      Text('骑行数据')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width('100%')

      Row({ space: 8 }) {
        RideStatsCard({
          icon: '🛣️',
          value: this.distance.toFixed(2),
          unit: 'km',
          label: '总里程'
        })
        RideStatsCard({
          icon: '⏱️',
          value: this.formatDuration(this.duration),
          unit: '',
          label: '时长',
          accentColor: GREEN
        })
      }
      .width('100%')

      Row({ space: 8 }) {
        RideStatsCard({
          icon: '⚡',
          value: this.avgSpeed.toFixed(1),
          unit: 'km/h',
          label: '均速',
          accentColor: ORANGE
        })
        RideStatsCard({
          icon: '🔥',
          value: this.calories.toString(),
          unit: 'kcal',
          label: '消耗',
          accentColor: '#F44336'
        })
      }
      .width('100%')

      Row({ space: 8 }) {
        RideStatsCard({
          icon: '🚀',
          value: this.maxSpeed.toFixed(1),
          unit: 'km/h',
          label: '极速'
        })
        RideStatsCard({
          icon: '🌳',
          value: (this.carbonReduction / 1000).toFixed(2),
          unit: 'kg',
          label: '碳减排',
          accentColor: '#8BC34A'
        })
      }
      .width('100%')
    }
  }

  @Builder
  RoutePreview() {
    Column({ space: 12 }) {
      Text('骑行轨迹')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width('100%')

      Column() {
        Column() {
          Text('🗺️')
            .fontSize(36)
          Text('轨迹地图预览')
            .fontSize(14)
            .fontColor(TEXT_HINT)
        }
        .width('100%')
        .height(160)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .borderRadius(16)
      .backgroundColor('#E3F2FD')
    }
  }

  @Builder
  Achievement() {
    Column({ space: 12 }) {
      Text('骑行评价')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width('100%')

      Row({ space: 12 }) {
        this.BadgeItem('🌱', '环保先锋', '骑行减排达标', GREEN)
        this.BadgeItem('⚡', '速度之星', `最高 ${this.maxSpeed.toFixed(1)} km/h`, ORANGE)
        this.BadgeItem('🔥', '卡路里杀手', `消耗 ${this.calories} kcal`, '#F44336')
      }
      .width('100%')
    }
  }

  @Builder
  BadgeItem(icon: string, title: string, desc: string, color: string) {
    Column({ space: 8 }) {
      Column() {
        Text(icon).fontSize(28)
      }
      .width(56).height(56).borderRadius(28)
      .backgroundColor(color + '20')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Text(title)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(TEXT_PRIMARY)

      Text(desc)
        .fontSize(11)
        .fontColor(TEXT_HINT)
        .maxLines(1)
    }
    .layoutWeight(1)
    .padding({ top: 14, bottom: 14 })
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  ActionButtons() {
    Column({ space: 12 }) {
      Button('📤 分享骑行记录')
        .width('100%')
        .height(48)
        .backgroundColor(BLUE)
        .fontColor(Color.White)
        .borderRadius(24)
        .onClick(() => {
          promptAction.showToast({ message: '分享功能开发中' });
        })

      Button('返回首页')
        .width('100%')
        .height(48)
        .backgroundColor(WHITE)
        .fontColor(TEXT_PRIMARY)
        .borderRadius(24)
        .onClick(() => {
          this.pageStack.clear();
          this.pageStack.pushPathByName('HomePage', undefined);
        })
    }
    .width('100%')
    .margin({ top: 8 })
  }
}
