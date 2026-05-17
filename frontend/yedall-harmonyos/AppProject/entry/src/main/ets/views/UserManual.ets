// UserManual.ets - 用户手册：安全上网 + 防窥保护
import { safetyDetect } from '@kit.DeviceSecurityKit';
import { dlpAntiPeep } from '@kit.DeviceSecurityKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import hilog from '@ohos.hilog';

const TAG = 'Ctrl4U_UserManual';

@Builder
export function UserManualBuilder() {
  UserManual()
}

@Component
struct UserManual {
  @State urlToCheck: string = 'https://www.baidu.com';
  @State checkResult: string = '请输入网址并点击检测';
  @State antiPeepOn: boolean = false;
  @State peepStatus: string = '正在查询防窥状态...';
  private pageStack: NavPathStack = new NavPathStack()
  private peepCallback: ((status: dlpAntiPeep.DlpAntiPeepStatus) => void) | null = null;

  // ---------- 安全上网：URL 威胁检测 ----------
  private async checkUrl(): Promise<void> {
    if (!this.urlToCheck.startsWith('http')) {
      this.checkResult = '请输入以 http/https 开头的网址';
      return;
    }
    this.checkResult = '正在检测...';
    try {
      const req: safetyDetect.UrlCheckRequest = {
        urls: [this.urlToCheck]
      };
      hilog.info(0x0000, TAG, 'checkUrlThreat begin: %{public}s', this.urlToCheck);
      const data: safetyDetect.UrlCheckResponse = await safetyDetect.checkUrlThreat(req);

      const result = data.results[0];
      let threatDesc = '未知';
      switch (result.threat) {
        case safetyDetect.UrlThreatType.NORMAL:
          threatDesc = '安全 ✓（NORMAL）';
          break;
        case safetyDetect.UrlThreatType.PHISHING:
          threatDesc = '⚠️ 钓鱼网站（PHISHING）';
          break;
        case safetyDetect.UrlThreatType.MALWARE:
          threatDesc = '⚠️ 恶意软件（MALWARE）';
          break;
        default:
          threatDesc = `风险类型：${result.threat}`;
      }
      this.checkResult = `检测结果：${threatDesc}\nURL：${result.url}`;
      hilog.info(0x0000, TAG, 'checkUrlThreat success: %{public}s', threatDesc);
    } catch (err) {
      const e = err as BusinessError;
      this.checkResult = `检测失败（${e.code}）：${e.message}`;
      hilog.error(0x0000, TAG, 'checkUrlThreat failed: %{public}d %{public}s', e.code, e.message);
    }
  }

  // ---------- 防窥保护 ----------
  private async initAntiPeep(): Promise<void> {
    try {
      this.antiPeepOn = await dlpAntiPeep.isDlpAntiPeepSwitchOn();
      if (this.antiPeepOn) {
        this.peepStatus = '防窥保护已开启 ✓';
        this.subscribePeep();
      } else {
        this.peepStatus = '防窥保护未开启';
      }
    } catch (err) {
      const e = err as BusinessError;
      this.peepStatus = `查询防窥状态失败（${e.code}）`;
    }
  }

  private subscribePeep(): void {
    this.peepCallback = (status: dlpAntiPeep.DlpAntiPeepStatus): void => {
      if (status === dlpAntiPeep.DlpAntiPeepStatus.PASS) {
        this.peepStatus = '无人窥屏 ✓';
      } else if (status === dlpAntiPeep.DlpAntiPeepStatus.HIDE) {
        this.peepStatus = '⚠️ 检测到有人窥屏！已触发隐私保护';
      }
    };
    try {
      dlpAntiPeep.on('dlpAntiPeep', this.peepCallback);
      hilog.info(0x0000, TAG, 'Subscribed to anti-peep status');
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(0x0000, TAG, 'Failed to subscribe: %{public}d', e.code);
    }
  }

  private async requestAntiPeep(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const result = await dlpAntiPeep.requestAntiPeepOptions(context);
      if (result === dlpAntiPeep.AntiPeepOptionsResult.SUCCESS ||
          result === dlpAntiPeep.AntiPeepOptionsResult.ALREADY_ON) {
        this.antiPeepOn = true;
        this.peepStatus = '防窥保护已开启 ✓';
        this.subscribePeep();
      }
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(0x0000, TAG, 'requestAntiPeepOptions failed: %{public}d', e.code);
    }
  }

  private unsubscribePeep(): void {
    if (this.peepCallback) {
      try {
        dlpAntiPeep.off('dlpAntiPeep', this.peepCallback);
        this.peepCallback = null;
      } catch (err) {
        const e = err as BusinessError;
        hilog.error(0x0000, TAG, 'off failed: %{public}d', e.code);
      }
    }
  }

  // ---------- 生命周期 ----------
  aboutToAppear(): void {
    this.initAntiPeep();
  }

  aboutToDisappear(): void {
    this.unsubscribePeep();
  }

  // ---------- UI ----------
  build() {
    NavDestination() {
      Scroll() {
      Column({ space: 20 }) {
        Text('用户手册')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .margin({ top: 40 })

        // ===== 第一节：安全上网 =====
        this.sectionHeader('🌐 安全上网（URL 威胁检测）')

        Text('设备安全服务会对您访问的网址进行威胁检测，识别钓鱼、恶意软件等风险站点，保护您的上网安全。')
          .fontSize(13)
          .fontColor(Color.Gray)
          .textAlign(TextAlign.Start)
          .width('90%')
          .margin({ top: 4 })

        TextInput({ placeholder: '输入要检测的网址', text: this.urlToCheck })
          .width('90%')
          .margin({ top: 8 })
          .onChange((val: string) => { this.urlToCheck = val; })

        Button('检测此网址')
          .width('90%')
          .margin({ top: 8 })
          .onClick(() => { this.checkUrl(); })

        Text(this.checkResult)
          .fontSize(13)
          .textAlign(TextAlign.Start)
          .width('90%')
          .backgroundColor('#F5F5F5')
          .padding(12)
          .borderRadius(8)
          .margin({ top: 8 })

        Divider().margin({ top: 16 })

        // ===== 第二节：防窥保护 =====
        this.sectionHeader('🔒 防窥保护（DLP Anti-Peep）')

        Text('当系统检测到有他人在窥视您的屏幕时，可自动触发隐私保护措施，防止敏感信息泄露。')
          .fontSize(13)
          .fontColor(Color.Gray)
          .textAlign(TextAlign.Start)
          .width('90%')
          .margin({ top: 4 })

        Text('当前状态：' + this.peepStatus)
          .fontSize(14)
          .width('90%')
          .margin({ top: 12 })

        if (!this.antiPeepOn) {
          Button('开启防窥保护')
            .width('90%')
            .margin({ top: 8 })
            .onClick(() => { this.requestAntiPeep(); })
        }

        Divider().margin({ top: 16 })

        // ===== 第三节：安全地理位置说明 =====
        this.sectionHeader('📍 安全地理位置')

        Text('应用启动后已自动完成安全地理位置确认，该位置信息经过设备 attestation 签名，可被后端服务用于可信位置校验。')
          .fontSize(13)
          .fontColor(Color.Gray)
          .textAlign(TextAlign.Start)
          .width('90%')
          .margin({ top: 4 })

        Button('返回首页')
          .width('90%')
          .margin({ top: 24, bottom: 40 })
          .backgroundColor('#0x317AF7')
          .onClick(() => {
            this.pageStack.pop();
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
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
  private sectionHeader(title: string) {
    Text(title)
      .fontSize(18)
      .fontWeight(FontWeight.Medium)
      .width('90%')
      .margin({ top: 16 })
      .textAlign(TextAlign.Start)
  }
}
