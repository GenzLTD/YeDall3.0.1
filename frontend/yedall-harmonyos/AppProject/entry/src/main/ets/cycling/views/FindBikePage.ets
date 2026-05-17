// cycling/views/FindBikePage.ets
// 找车地图页 — 显示附近单车

import { MapComponent, mapCommon, map } from '@kit.MapKit';
import { geoLocationManager } from '@kit.LocationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { promptAction } from '@kit.ArkUI';
import { LatLng } from '../models/RideModels';

const DOMAIN = 0x0000;
const TAG = 'FindBike';
const BLUE = '#2196F3';
const WHITE = '#FFFFFF';
const TEXT_PRIMARY = '#212121';

// 附近单车信息
interface NearBike {
  id: string;
  lat: number;
  lng: number;
  distance: number;
}

// 模拟附近单车
function getMockBikes(): NearBike[] {
  return [
    { id: 'B001', lat: 39.915, lng: 116.404, distance: 120 },
    { id: 'B002', lat: 39.918, lng: 116.407, distance: 250 },
    { id: 'B003', lat: 39.912, lng: 116.401, distance: 380 },
  ];
}

@Builder
export function FindBikePageBuilder() {
  FindBikePage()
}

@Component
struct FindBikePage {
  private pageStack: NavPathStack = new NavPathStack();
  private mapController?: map.MapComponentController;
  @State myPosition: LatLng = { latitude: 39.916, longitude: 116.404 };
  @State selectedBike: string = '';
  @State nearbyBikes: NearBike[] = [];
  @State isMapReady: boolean = false;

  aboutToAppear(): void {
    this.nearbyBikes = getMockBikes();
  }

  private mapCallback = (err: BusinessError, controller: map.MapComponentController): void => {
    if (err) {
      hilog.error(DOMAIN, TAG, '地图初始化失败: %{public}s', err.message);
      return;
    }

    this.mapController = controller;
    this.mapController.on('mapLoad', () => {
      // 显示我的位置
      this.mapController?.setMyLocationEnabled(true);
      this.mapController?.setMyLocationControlsEnabled(true);

      // 获取当前位置
      geoLocationManager.getCurrentLocation().then((location) => {
        const gcj02 = map.convertCoordinateSync(
          mapCommon.CoordinateType.WGS84,
          mapCommon.CoordinateType.GCJ02,
          { latitude: location.latitude, longitude: location.longitude }
        );
        this.myPosition = { latitude: gcj02.latitude, longitude: gcj02.longitude };

        this.mapController?.moveCamera({
          target: { latitude: this.myPosition.latitude, longitude: this.myPosition.longitude },
          zoom: 15
        });

      }).catch(() => {
        this.mapController?.moveCamera({
          target: { latitude: this.myPosition.latitude, longitude: this.myPosition.longitude },
          zoom: 15
        });
      });

      // 添加附近单车标记
      this.addBikeMarkers();

      this.isMapReady = true;
    });
  };

  private addBikeMarkers(): void {
    for (let i = 0; i < this.nearbyBikes.length; i++) {
      const bike: NearBike = this.nearbyBikes[i];
      try {
        this.mapController?.addMarker({
          position: { latitude: bike.lat, longitude: bike.lng },
          title: bike.id
        });
      } catch (e) {
        hilog.warn(DOMAIN, TAG, '添加标记失败');
      }
    }
  }

  private navigateToBike(bike: NearBike): void {
    this.selectedBike = bike.id;
    this.mapController?.moveCamera({
      target: { latitude: bike.lat, longitude: bike.lng },
      zoom: 17
    });
    promptAction.showToast({ message: `已选中 ${bike.id}，约${bike.distance}m` });
  }

  build() {
    NavDestination() {
      Stack() {
        // 地图
        MapComponent({
          mapOptions: {
            position: {
              target: { latitude: 39.916, longitude: 116.404 },
              zoom: 15
            },
            mapType: mapCommon.MapType.STANDARD
          },
          mapCallback: this.mapCallback
        })
          .width('100%')
          .height('100%')

        // 顶部栏
        Row() {
          Text('←')
            .fontSize(24)
            .fontColor(Color.White)
            .onClick(() => this.pageStack.pop())

          Text('附近单车')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .margin({ left: 8 })

          Blank()

          Button() {
            Text('🔍')
          }
          .width(36).height(36)
          .borderRadius(18)
          .backgroundColor('#30FFFFFF')
          .onClick(() => {
            promptAction.showToast({ message: '刷新附近单车' });
          })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .position({ top: 0 })

        // 底部单车列表
        Column() {
          Scroll() {
            Row({ space: 12 }) {
              ForEach(this.nearbyBikes, (bike: NearBike) => {
                Column({ space: 6 }) {
                  Text('🚲')
                    .fontSize(28)
                  Text(bike.id)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(TEXT_PRIMARY)
                  Text(`${bike.distance}m`)
                    .fontSize(11)
                    .fontColor(BLUE)
                }
                .width(80)
                .height(90)
                .backgroundColor(this.selectedBike === bike.id ? '#E3F2FD' : WHITE)
                .borderRadius(12)
                .border({
                  width: this.selectedBike === bike.id ? 2 : 1,
                  color: this.selectedBike === bike.id ? BLUE : '#E0E0E0'
                })
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .onClick(() => this.navigateToBike(bike))
              })
            }
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .padding({ bottom: 8 })
        .backgroundColor('rgba(255,255,255,0.88)')
        .backgroundBlurStyle(BlurStyle.Thick, { colorMode: ThemeColorMode.SYSTEM })
        .borderRadius({ topLeft: 20, topRight: 20 })
        .border({ width: { top: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
        .position({ bottom: 0 })
      }
      .width('100%')
      .height('100%')
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack;
    })
    .hideTitleBar(true)
  }
}
