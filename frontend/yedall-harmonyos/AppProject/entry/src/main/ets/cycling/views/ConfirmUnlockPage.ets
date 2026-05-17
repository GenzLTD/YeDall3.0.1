// cycling/views/ConfirmUnlockPage.ets
// 扫码解锁确认页 — 扫码 → 确认解锁 → 开始骑行

import { promptAction } from '@kit.ArkUI';
import { ScanService } from '../services/ScanService';
import { ScanResult } from '../models/RideModels';

const BLUE = '#2196F3';
const BG = '#F5F6F8';
const WHITE = '#FFFFFF';
const TEXT_PRIMARY = '#212121';
const TEXT_HINT = '#999999';
const GREEN = '#4CAF50';

@Builder
export function ConfirmUnlockPageBuilder() {
  ConfirmUnlockPage()
}

@Component
struct ConfirmUnlockPage {
  private pageStack: NavPathStack = new NavPathStack();
  @State bikeId: string = '';
  @State bikeNumber: string = '';
  @State isScanned: boolean = false;
  @State isUnlocking: boolean = false;
  @State isUnlocked: boolean = false;
  @State errorMsg: string = '';

  build() {
    NavDestination() {
      Column() {
        this.TopBar();

        Column({ space: 24 }) {
          if (!this.isScanned) {
            this.ScanPrompt();
          } else if (!this.isUnlocked) {
            this.ConfirmSection();
          } else {
            this.UnlockSuccess();
          }
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .justifyContent(FlexAlign.Center)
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
      this.pageStack = context.pathStack;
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

      Text('扫码解锁')
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
        .margin({ left: 8 })
    }
    .width('100%').height(56)
    .padding({ left: 16, right: 16 })
    .backgroundColor('rgba(255, 255, 255, 0.65)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
  }

  @Builder
  ScanPrompt() {
    Column({ space: 20 }) {
      Column() {
        Text('📷')
          .fontSize(64)
      }
      .width(120).height(120).borderRadius(60)
      .backgroundColor('#E3F2FD')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Text('扫描单车二维码')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)

      Text('对准车身二维码即可解锁')
        .fontSize(14)
        .fontColor(TEXT_HINT)

      Button('打开扫码')
        .width('80%')
        .height(48)
        .backgroundColor(BLUE)
        .borderRadius(24)
        .fontColor(Color.White)
        .fontSize(16)
        .onClick(() => this.startScan())
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  ConfirmSection() {
    Column({ space: 20 }) {
      Column() {
        Text('🚲')
          .fontSize(64)
      }
      .width(120).height(120).borderRadius(60)
      .backgroundColor('#E8F5E9')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Text(this.bikeNumber || this.bikeId)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)

      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Text('🔋 电量').fontSize(14).fontColor(TEXT_HINT)
          Text('85%').fontSize(14).fontColor(GREEN)
        }
        Row({ space: 8 }) {
          Text('🛣️ 续航').fontSize(14).fontColor(TEXT_HINT)
          Text('约 45km').fontSize(14).fontColor(BLUE)
        }
        Row({ space: 8 }) {
          Text('💰 费用').fontSize(14).fontColor(TEXT_HINT)
          Text('¥1.5/30分钟').fontSize(14).fontColor(TEXT_PRIMARY)
        }
      }
      .padding(16)
      .backgroundColor('rgba(255, 255, 255, 0.58)')
      .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
      .borderRadius(12)
      .border({ width: 0.5, color: 'rgba(255, 255, 255, 0.35)' })

      if (this.errorMsg) {
        Text(this.errorMsg)
          .fontSize(13)
          .fontColor('#F44336')
      }

      Row({ space: 16 }) {
        Button('重新扫码')
          .layoutWeight(1)
          .height(48)
          .backgroundColor('#F5F5F5')
          .fontColor(TEXT_PRIMARY)
          .borderRadius(24)
          .onClick(() => {
            this.isScanned = false;
            this.bikeId = '';
            this.bikeNumber = '';
            this.errorMsg = '';
          })

        Button(this.isUnlocking ? '解锁中...' : '确认解锁')
          .layoutWeight(2)
          .height(48)
          .backgroundColor(this.isUnlocking ? '#90CAF9' : BLUE)
          .fontColor(Color.White)
          .borderRadius(24)
          .enabled(!this.isUnlocking)
          .onClick(() => this.confirmUnlock())
      }
      .width('100%')
    }
    .alignItems(HorizontalAlign.Center)
    .width('100%')
  }

  @Builder
  UnlockSuccess() {
    Column({ space: 20 }) {
      Column() {
        Text('✅')
          .fontSize(64)
      }
      .width(120).height(120).borderRadius(60)
      .backgroundColor('#E8F5E9')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Text('解锁成功')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(GREEN)

      Text('请开始骑行，注意安全')
        .fontSize(14)
        .fontColor(TEXT_HINT)

      Button('开始骑行 🚴')
        .width('80%')
        .height(48)
        .backgroundColor(BLUE)
        .fontColor(Color.White)
        .borderRadius(24)
        .fontSize(16)
        .onClick(() => {
          AppStorage.setOrCreate('ride_bikeId', this.bikeId);
          AppStorage.setOrCreate('ride_bikeNumber', this.bikeNumber);
          this.pageStack.pushPathByName('RideTrackingPage', undefined)
        })
    }
    .alignItems(HorizontalAlign.Center)
  }

  private startScan(): void {
    ScanService.startScan(this.getUIContext(), (result, error) => {
      if (result) {
        this.bikeId = result.bikeId;
        this.bikeNumber = result.bikeNumber;
        this.isScanned = true;
        this.errorMsg = '';
      } else {
        promptAction.showToast({
          message: error || '扫码失败',
          duration: 2000
        });
      }
    });
  }

  private async confirmUnlock(): Promise<void> {
    this.isUnlocking = true;
    this.errorMsg = '';

    // 模拟解锁请求
    await new Promise<void>((resolve) => {
      setTimeout(() => {
        resolve();
      }, 1500);
    });

    this.isUnlocking = false;
    this.isUnlocked = true;
  }
}
