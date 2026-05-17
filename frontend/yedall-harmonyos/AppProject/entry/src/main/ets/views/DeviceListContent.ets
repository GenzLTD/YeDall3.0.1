// pages/DeviceListContent.ets
// 设备列表内容组件 — BLE 蓝牙扫描发现附近 IoT 设备（对齐原 Ctrl4U）

import { ApiService } from '../services/ApiService';
import { DeviceInfo } from '../models/YeDallModels';
import { DeviceCard } from '../components/DeviceCard';
import { LoadingOverlay } from '../components/LoadingOverlay';
import { promptAction } from '@kit.ArkUI';
import { setDetailDeviceId } from './DeviceDetailPage';
import { ble } from '@kit.ConnectivityKit';
import { access } from '@kit.ConnectivityKit';
import { abilityAccessCtrl, common } from '@kit.AbilityKit';

interface BleDiscoveredDevice {
  deviceId: string;
  deviceName: string;
  rssi: number;
}

@Component
export struct DeviceListContent {
  @State devices: DeviceInfo[] = [];
  @State isLoading: boolean = true;
  @State isRefreshing: boolean = false;
  @State errorMessage: string = '';
  @State isScanning: boolean = false;
  @State bleDevices: BleDiscoveredDevice[] = [];
  @State bleScanMessage: string = '';
  @Prop parentPageStack?: NavPathStack

  aboutToAppear(): void {
    this.loadDevices();
  }

  async loadDevices(): Promise<void> {
    this.errorMessage = '';
    try {
      this.devices = await ApiService.getDevices();
    } catch (err) {
      const apiErr: Error = err as Error;
      this.errorMessage = apiErr.message || '加载失败';
      promptAction.showToast({ message: this.errorMessage, duration: 2000 });
    } finally {
      this.isLoading = false;
      this.isRefreshing = false;
    }
  }

  async onRefresh(): Promise<void> {
    this.isRefreshing = true;
    await this.loadDevices();
  }

  navigateToDetail(deviceId: string): void {
    setDetailDeviceId(deviceId)
    if (this.parentPageStack) {
      this.parentPageStack.pushPathByName('DeviceDetailPage', undefined)
    }
  }

  private startBleScan(): void {
    try {
      const state: access.BluetoothState = access.getState();
      if (state !== access.BluetoothState.STATE_ON &&
        state !== access.BluetoothState.STATE_BLE_ON) {
        promptAction.showToast({ message: '请先打开蓝牙' });
        return;
      }
    } catch (_err) {
      // 状态检查失败，继续尝试
    }

    if (this.isScanning) {
      this.stopBleScan();
      return;
    }

    const acl: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    acl.requestPermissionsFromUser(ctx, ['ohos.permission.ACCESS_BLUETOOTH']).then(() => {
      this.bleDevices = [];
      this.bleScanMessage = '正在扫描蓝牙设备...';
      this.isScanning = true;

      ble.on('BLEDeviceFind', (data: Array<ble.ScanResult>) => {
        if (!this.isScanning) return;
        for (const result of data) {
          const name: string = result.deviceName || '未知设备';
          const id: string = result.deviceId || '';
          const rssi: number = result.rssi ?? 0;

          const exists: boolean = this.bleDevices.some((d: BleDiscoveredDevice) => d.deviceId === id);
          if (!exists && id.length > 0) {
            const newDev: BleDiscoveredDevice = { deviceId: id, deviceName: name, rssi: rssi };
            const updated: BleDiscoveredDevice[] = this.bleDevices.concat([newDev]);
            this.bleDevices = updated;
          }
        }
        if (this.bleDevices.length > 0) {
          this.bleScanMessage = `找到 ${this.bleDevices.length} 个蓝牙设备`;
        }
      });

      const scanOptions: ble.ScanOptions = {
        interval: 500,
        dutyMode: ble.ScanDuty.SCAN_MODE_LOW_LATENCY,
        matchMode: ble.MatchMode.MATCH_MODE_AGGRESSIVE
      };

      try {
        ble.startBLEScan(null, scanOptions);
        setTimeout(() => {
          if (this.isScanning) {
            this.stopBleScan();
          }
        }, 30000);
      } catch (err) {
        this.bleScanMessage = `扫描启动失败: ${JSON.stringify(err)}`;
        this.isScanning = false;
      }
    }).catch(() => {
      promptAction.showToast({ message: '蓝牙权限未授权' });
    });
  }

  private stopBleScan(): void {
    if (!this.isScanning) return;
    try {
      ble.off('BLEDeviceFind');
      ble.stopBLEScan();
    } catch (_err) {
      // ignore
    }
    this.isScanning = false;
    this.bleScanMessage = `扫描结束，发现 ${this.bleDevices.length} 个设备`;
  }

  build() {
    Column() {
      Row() {
        Text('我的设备')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')

        Blank()

        Badge({
          count: this.devices.filter((d: DeviceInfo) => d.online).length,
          position: BadgePosition.RightTop,
          style: { badgeSize: 18, badgeColor: '#4CAF50' }
        }) {
          Text(`${this.devices.length} 台`)
            .fontSize(13)
            .fontColor('#666')
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 16, bottom: 8 })

      if (this.isLoading) {
        LoadingOverlay({ visible: true, message: '正在加载设备列表...' })
      } else if (this.devices.length === 0) {
        this.EmptyView()
      } else {
        Refresh({ refreshing: $$this.isRefreshing }) {
          List({ space: 12 }) {
            ForEach(this.devices, (device: DeviceInfo) => {
              ListItem() {
                DeviceCard({
                  device: device,
                  onTap: () => this.navigateToDetail(device.deviceId)
                })
              }
            }, (device: DeviceInfo) => device.deviceId)
          }
          .padding({ left: 16, right: 16, top: 8 })
          .width('100%')
          .layoutWeight(1)
          .edgeEffect(EdgeEffect.Spring)
        }
        .onRefreshing(() => {
          this.onRefresh();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
    .linearGradient({
      direction: GradientDirection.Bottom,
      colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
    })
  }

  @Builder
  EmptyView() {
    Column({ space: 16 }) {
      Text('🏠')
        .fontSize(64)
        .opacity(0.4)

      Text('还没有添加设备')
        .fontSize(16)
        .fontColor('#999')

      Text('点击下方按钮开始添加你的第一个智能设备')
        .fontSize(13)
        .fontColor('#BBB')

      Button(this.isScanning ? '⏳ 扫描中...' : '🔍 搜索蓝牙设备')
        .fontSize(15)
        .backgroundColor(this.isScanning ? '#FF9800' : '#4A90D9')
        .borderRadius(24)
        .padding({ left: 32, right: 32 })
        .onClick(() => this.startBleScan())

      if (this.bleScanMessage.length > 0) {
        Text(this.bleScanMessage)
          .fontSize(12)
          .fontColor('#666666')
          .textAlign(TextAlign.Center)
          .width('80%')
      }

      if (this.bleDevices.length > 0) {
        List({ space: 8 }) {
          ForEach(this.bleDevices, (dev: BleDiscoveredDevice) => {
            ListItem() {
              this.BleDeviceItem(dev)
            }
          }, (dev: BleDiscoveredDevice) => dev.deviceId)
        }
        .width('85%')
        .height(180)
        .margin({ top: 8 })
      }

      if (this.isScanning && this.bleDevices.length > 0) {
        Button('停止扫描')
          .fontSize(13)
          .backgroundColor('#F44336')
          .borderRadius(20)
          .padding({ left: 24, right: 24 })
          .onClick(() => this.stopBleScan())
      }
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  BleDeviceItem(dev: BleDiscoveredDevice) {
    Row() {
      Text('📶')
        .fontSize(18)
        .margin({ right: 10 })

      Column({ space: 2 }) {
        Text(dev.deviceName)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')
        Text(`RSSI: ${dev.rssi} dBm`)
          .fontSize(10)
          .fontColor('#999999')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button('连接')
        .fontSize(12)
        .backgroundColor('#4A90D9')
        .borderRadius(12)
        .width(52)
        .height(30)
        .onClick(() => {
          promptAction.showToast({ message: `正在连接 ${dev.deviceName}...` });
        })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(10)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }
}
