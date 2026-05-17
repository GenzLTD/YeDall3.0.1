// pages/DeviceDetailPage.ets
// 设备详情与控制页面

import { ApiService } from '../services/ApiService';
import { DeviceInfo, DeviceCommandResult } from '../models/YeDallModels';
import { StatusDot } from '../components/StatusDot';
import { LoadingOverlay } from '../components/LoadingOverlay';
import { promptAction } from '@kit.ArkUI';

// 模块级参数存储
let detailDeviceId: string = ''

export function setDetailDeviceId(id: string): void {
  detailDeviceId = id
}

@Builder
export function DeviceDetailPageBuilder(param: ESObject) {
  DeviceDetailPage({})
}

@Component
struct DeviceDetailPage {
  @State device: DeviceInfo | null = null;
  @State isLoading: boolean = true;
  @State isSendingCommand: boolean = false;
  private deviceId: string = detailDeviceId;
  private pageStack: NavPathStack = new NavPathStack()

  aboutToAppear(): void {
    this.deviceId = detailDeviceId
    this.loadDeviceDetail()
  }

  async loadDeviceDetail(): Promise<void> {
    try {
      this.device = await ApiService.getDeviceDetail(this.deviceId);
    } catch (err) {
      promptAction.showToast({ message: '加载设备详情失败' });
    } finally {
      this.isLoading = false;
    }
  }

  async sendCommand(command: string, params?: Record<string, Object>): Promise<void> {
    this.isSendingCommand = true;
    try {
      if (this.device?.online) {
        // 在线：直接 POST /control
        const result: DeviceCommandResult = await ApiService.sendDeviceCommand(this.deviceId, {
          action: command,
          params: params,
          source: 'user'
        });
        if (result.success) {
          promptAction.showToast({ message: '指令发送成功' });
          await this.loadDeviceDetail();
        } else {
          promptAction.showToast({ message: result.message || '指令执行失败' });
        }
      } else {
        // 离线：写入设备影子 desired（设备上线后云端自动同步）
        const desired: Record<string, Object> = {};
        if (command === 'turn_on' || command === 'turn_off') {
          desired['power'] = command === 'turn_on' ? 'on' : 'off';
        }
        if (params) {
          const keys: string[] = Object.keys(params);
          for (let i = 0; i < keys.length; i++) {
            desired[keys[i]] = params[keys[i]];
          }
        }
        await ApiService.setDesiredState(this.deviceId, desired);
        promptAction.showToast({ message: '设备离线，指令已写入期望状态' });
        await this.loadDeviceDetail();
      }
    } catch (err) {
      promptAction.showToast({ message: (err as Error).message });
    } finally {
      this.isSendingCommand = false;
    }
  }

  build() {
    NavDestination() {
      Column() {
        if (this.isLoading) {
          LoadingOverlay({ visible: true })
        } else if (this.device) {
          Scroll() {
            Column({ space: 16 }) {
              this.DeviceHeader()
              this.StatusCard()
              this.ControlPanel()
              if (this.device!.shadow) {
                this.ShadowCard()
              }
              this.InfoCard()
            }
            .padding(16)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        } else {
          this.ErrorView()
        }

        if (this.isSendingCommand) {
          LoadingOverlay({ visible: true, message: '发送指令中...' })
        }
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

  @Builder
  DeviceHeader() {
    Row() {
      Text('📱')
        .fontSize(36)
        .width(64).height(64)
        .textAlign(TextAlign.Center)
        .backgroundColor('#F0F4FF')
        .borderRadius(16)

      Column({ space: 4 }) {
        Text(this.device!.name || '未命名')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
        Text(this.device!.model || '未知型号')
          .fontSize(13)
          .fontColor('#999')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })

      Button('编辑')
        .fontSize(13)
        .backgroundColor('#4A90D9')
        .borderRadius(16)
        .onClick(() => {
          promptAction.showToast({ message: '编辑功能开发中' });
        })
    }
    .width('100%')
    .padding(16)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  StatusCard() {
    Row() {
      StatusDot({ online: this.device!.online, dotSize: 12 })
      Text(this.device!.online ? '设备在线' : '设备离线')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .margin({ left: 8 })

      Blank()

      Text(`固件 v${this.device!.firmwareVersion || '1.0.0'}`)
        .fontSize(12)
        .fontColor('#999')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(12)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  ControlPanel() {
    Column({ space: 12 }) {
      Text('设备控制')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      Row() {
        Text('电源开关')
          .fontSize(15)

        Blank()

        Toggle({ type: ToggleType.Switch, isOn: this.device?.shadow?.reported?.['power'] === 'on' })
          .enabled(!this.isSendingCommand)
          .onChange((isOn: boolean) => {
            if (this.isSendingCommand) {
              return;
            }
            this.sendCommand(isOn ? 'turn_on' : 'turn_off');
          })
      }
      .width('100%')
      .padding(16)
      .backgroundColor('rgba(255, 255, 255, 0.58)')
      .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
      .borderRadius(12)
      .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })

      if (this.device?.type === 'light') {
        Column({ space: 8 }) {
          Row() {
            Text('亮度调节')
              .fontSize(15)
            Blank()
            Text(`${this.device?.shadow?.reported?.['brightness'] ?? 80}%`)
              .fontSize(14)
              .fontColor('#4A90D9')
          }
          Slider({
            value: (this.device?.shadow?.reported?.['brightness'] as number) ?? 80,
            min: 1,
            max: 100,
            step: 1
          })
            .enabled(!this.isSendingCommand)
            .trackColor('#E8E8E8')
            .selectedColor('#4A90D9')
            .onChange((value: number) => {
              if (this.isSendingCommand) {
                return;
              }
              const cmdParams: Record<string, Object> = { 'brightness': value };
              this.sendCommand('set_brightness', cmdParams);
            })
        }
        .width('100%')
        .padding(16)
        .backgroundColor('rgba(255, 255, 255, 0.58)')
        .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
        .borderRadius(12)
        .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
      }

      Button('刷新状态')
        .fontSize(14)
        .backgroundColor('#F0F4FF')
        .fontColor('#4A90D9')
        .borderRadius(20)
        .onClick(() => this.loadDeviceDetail())
    }
    .width('100%')
    .padding(16)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  ShadowCard() {
    Column({ space: 12 }) {
      Text('设备影子')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      Text('期望状态 (Desired)')
        .fontSize(12)
        .fontColor('#999')
        .width('100%')
      Text(JSON.stringify(this.device?.shadow?.desired ?? {}, null, 2))
        .fontSize(12)
        .fontColor('#333')
        .width('100%')
        .padding(12)
        .backgroundColor('#F9F9F9')
        .borderRadius(8)
        .fontFamily('monospace')

      Text('上报状态 (Reported)')
        .fontSize(12)
        .fontColor('#999')
        .width('100%')
        .margin({ top: 8 })
      Text(JSON.stringify(this.device?.shadow?.reported ?? {}, null, 2))
        .fontSize(12)
        .fontColor('#333')
        .width('100%')
        .padding(12)
        .backgroundColor('#F9F9F9')
        .borderRadius(8)
        .fontFamily('monospace')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  InfoCard() {
    Column({ space: 12 }) {
      Text('设备信息')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      this.InfoRow('设备 ID', this.device?.deviceId ?? '-')
      this.InfoRow('设备类型', this.device?.type ?? '-')
      this.InfoRow('固件版本', `v${this.device?.firmwareVersion || '1.0.0'}`)
      this.InfoRow('最后在线', this.formatTime(this.device?.lastSeen ?? 0))
    }
    .width('100%')
    .padding(16)
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor('#666')
      Blank()
      Text(value)
        .fontSize(14)
        .fontColor('#1A1A1A')
        .fontWeight(FontWeight.Medium)
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
  }

  @Builder
  ErrorView() {
    Column({ space: 16 }) {
      Text('⚠️')
        .fontSize(48)
      Text('加载失败')
        .fontSize(16)
        .fontColor('#666')
      Button('重试')
        .onClick(() => {
          this.isLoading = true;
          this.loadDeviceDetail();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  private formatTime(timestamp: number): string {
    if (timestamp <= 0) return '从未上线';
    const date: Date = new Date(timestamp);
    const pad = (n: number) => String(n).padStart(2, '0');
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`;
  }
}
