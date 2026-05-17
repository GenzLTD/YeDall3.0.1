// cycling/views/RideTrackingPage.ets
// 骑行追踪页 — 实时数据 + 速度仪表盘 + 控制

import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpeedDashboard } from '../components/SpeedDashboard';
import { LocationService } from '../services/LocationService';
import { LiveViewController } from '../services/LiveViewController';
import { LocationData, RideStatistics, RoutePoint, RIDE_CONSTANTS, RideStatus } from '../models/RideModels';

const DOMAIN = 0x0000;
const TAG = 'RideTracking';
const BLUE = '#2196F3';
const BG = '#F5F6F8';
const GREEN = '#4CAF50';
const RED = '#F44336';

@Builder
export function RideTrackingPageBuilder() {
  RideTrackingPage()
}

@Component
struct RideTrackingPage {
  private pageStack: NavPathStack = new NavPathStack();
  private liveViewController: LiveViewController = new LiveViewController();
  private startTime: number = 0;
  private elapsedTimer?: number;

  @State bikeId: string = '';
  @State bikeNumber: string = '';

  @State stats: RideStatistics = {
    status: RideStatus.RIDING,
    currentSpeed: 0,
    avgSpeed: 0,
    maxSpeed: 0,
    totalDistance: 0,
    rideDuration: 0,
    calories: 0,
    elevationGain: 0,
    currentPosition: { latitude: 0, longitude: 0 }
  };

  @State routePoints: RoutePoint[] = [];
  @State isPaused: boolean = false;
  @State elapsedSeconds: number = 0;

  aboutToAppear(): void {
    const bidRaw = AppStorage.get<string>('ride_bikeId');
    const bnumRaw = AppStorage.get<string>('ride_bikeNumber');
    this.bikeId = (typeof bidRaw === 'string') ? bidRaw : '';
    this.bikeNumber = (typeof bnumRaw === 'string') ? bnumRaw : '';
    this.startRide();
  }

  aboutToDisappear(): void {
    this.cleanup();
  }

  private startRide(): void {
    this.startTime = Date.now();
    LocationService.reset();

    // 启动实况窗
    this.liveViewController.checkSupport().then(() => {
      this.liveViewController.startRide(0, 0);
    }).catch(() => {
      hilog.warn(DOMAIN, TAG, '实况窗不支持');
    });

    // 启动连续定位
    LocationService.startTracking((loc: LocationData) => {
      this.onLocationUpdate(loc);
    });

    // 计时器刷新 UI
    this.elapsedTimer = setInterval(() => {
      const elapsed = Math.floor((Date.now() - this.startTime) / 1000);
      this.elapsedSeconds = elapsed;
      this.stats.rideDuration = elapsed;

      if (elapsed > 0) {
        this.stats.avgSpeed = (this.stats.totalDistance / (elapsed / 3600));
      }

      this.stats.calories = Math.floor(this.stats.totalDistance * RIDE_CONSTANTS.CALORIES_PER_KM);

      this.liveViewController.updateRide(
        this.stats.totalDistance,
        elapsed,
        this.stats.currentSpeed
      );
    }, 1000);

    hilog.info(DOMAIN, TAG, '骑行开始');
  }

  private onLocationUpdate(loc: LocationData): void {
    this.stats.currentPosition = {
      latitude: loc.latitude,
      longitude: loc.longitude
    };

    const speedKmh = loc.speed * 3.6;
    this.stats.currentSpeed = Math.max(0, speedKmh);

    if (speedKmh > this.stats.maxSpeed) {
      this.stats.maxSpeed = speedKmh;
    }

    this.stats.totalDistance = LocationService.getTotalDistance();

    if (speedKmh > RIDE_CONSTANTS.MIN_SPEED_THRESHOLD) {
      this.routePoints.push({
        latitude: loc.latitude,
        longitude: loc.longitude,
        speed: speedKmh,
        altitude: loc.altitude,
        timestamp: loc.timestamp
      });

      if (this.routePoints.length > 10000) {
        this.routePoints = this.routePoints.slice(-8000);
      }
    }
  }

  private togglePause(): void {
    this.isPaused = !this.isPaused;
    if (this.isPaused) {
      this.stats.status = RideStatus.PAUSED;
      LocationService.stopTracking();
      promptAction.showToast({ message: '骑行已暂停' });
    } else {
      this.stats.status = RideStatus.RIDING;
      LocationService.startTracking((loc: LocationData) => {
        this.onLocationUpdate(loc);
      });
      promptAction.showToast({ message: '骑行已继续' });
    }
  }

  private endRide(): void {
    promptAction.showDialog({
      title: '结束骑行',
      message: `已骑行 ${this.stats.totalDistance.toFixed(2)}km，确定结束？`,
      buttons: [
        { text: '继续骑行', color: BLUE },
        { text: '结束', color: RED }
      ]
    }).then((result) => {
      if (result.index === 1) {
        this.finishRide();
      }
    });
  }

  private finishRide(): void {
    this.cleanup();

    AppStorage.setOrCreate('rideReport_bikeId', this.bikeId);
    AppStorage.setOrCreate('rideReport_distance', this.stats.totalDistance);
    AppStorage.setOrCreate('rideReport_duration', this.elapsedSeconds);
    AppStorage.setOrCreate('rideReport_avgSpeed', this.stats.avgSpeed);
    AppStorage.setOrCreate('rideReport_maxSpeed', this.stats.maxSpeed);
    AppStorage.setOrCreate('rideReport_calories', this.stats.calories);

    this.pageStack.pushPathByName('RideReportPage', undefined);
  }

  private cleanup(): void {
    LocationService.stopTracking();
    this.liveViewController.endRide();
    if (this.elapsedTimer) {
      clearInterval(this.elapsedTimer);
      this.elapsedTimer = undefined;
    }
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.TopBar();

          Column() {
            Column() {
              Text('🗺️')
                .fontSize(40)
              Text('骑行轨迹地图')
                .fontSize(14)
                .fontColor('#999999')
              Text(`轨迹点数: ${this.routePoints.length}`)
                .fontSize(11)
                .fontColor('#BBBBBB')
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          }
          .width('100%')
          .height(180)
          .backgroundColor('#E3F2FD')
          .borderRadius({ bottomLeft: 24, bottomRight: 24 })

          SpeedDashboard({
            currentSpeed: this.stats.currentSpeed,
            totalDistance: this.stats.totalDistance,
            rideDuration: this.elapsedSeconds,
            avgSpeed: this.stats.avgSpeed,
            maxSpeed: this.stats.maxSpeed
          })
            .margin({ top: -40, left: 16, right: 16 })

          Row({ space: 16 }) {
            Button(this.isPaused ? '▶ 继续' : '⏸ 暂停')
              .layoutWeight(1)
              .height(48)
              .backgroundColor(this.isPaused ? GREEN : '#FF9800')
              .fontColor(Color.White)
              .borderRadius(24)
              .onClick(() => this.togglePause())

            Button('⏹ 结束')
              .layoutWeight(1)
              .height(48)
              .backgroundColor(RED)
              .fontColor(Color.White)
              .borderRadius(24)
              .onClick(() => this.endRide())
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 16 })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(BG)
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
        })
      }
      .width('100%')
      .height('100%')
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack;
    })
    .hideTitleBar(true)
  }

  @Builder
  TopBar() {
    Row() {
      Column() {
        Text(this.bikeNumber || '骑行中')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
      }
      Blank()
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .backgroundColor(BLUE)
  }
}
