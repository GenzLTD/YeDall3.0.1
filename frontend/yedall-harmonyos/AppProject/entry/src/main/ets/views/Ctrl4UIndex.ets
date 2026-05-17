// Ctrl4UIndex.ets - Ctrl4U 安全控制台：启动刷脸认证 + 确认安全地理位置（Glass UI）
import { userAuth, UserAuthIcon } from '@kit.UserAuthenticationKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { trustedAppService } from '@kit.DeviceSecurityKit';
import { common } from '@kit.AbilityKit';
import hilog from '@ohos.hilog';
import { BusinessError } from '@kit.BasicServicesKit';

const TAG = 'Ctrl4U_Index';

// Glass tokens
const GLASS_BG = 'rgba(255, 255, 255, 0.65)';
const GLASS_CARD_BG = 'rgba(255, 255, 255, 0.55)';
const GLASS_BORDER = 'rgba(255, 255, 255, 0.3)';

@Builder
export function Ctrl4UIndexBuilder() {
  Ctrl4UIndex()
}

@Component
struct Ctrl4UIndex {
  @State message: string = '正在启动...';
  @State faceAuthResult: string = '';
  @State locationInfo: string = '';
  @State authDone: boolean = false;
  private pageStack: NavPathStack = new NavPathStack()

  // ---------- 刷脸认证 ----------
  private async doFaceAuth(): Promise<boolean> {
    try {
      // 1. 检查设备是否支持人脸认证
      userAuth.getAvailableStatus(userAuth.UserAuthType.FACE, userAuth.AuthTrustLevel.ATL3);
      hilog.info(0x0000, TAG, 'FACE ATL3 available');
    } catch (e) {
      this.message = '设备不支持人脸认证，请使用密码登录';
      hilog.error(0x0000, TAG, 'FACE not available: %{public}s', JSON.stringify(e));
      return false;
    }

    // 2. 构造认证参数
    const authParam: userAuth.AuthParam = {
      challenge: cryptoFramework.createRandom().generateRandomSync(16).data,
      authType: [userAuth.UserAuthType.FACE, userAuth.UserAuthType.PIN],
      authTrustLevel: userAuth.AuthTrustLevel.ATL3,
    };
    const widgetParam: userAuth.WidgetParam = {
      title: '请进行身份核验',
    };

    // 3. 发起认证（返回 Promise）
    return new Promise((resolve) => {
      try {
        const authInstance = userAuth.getUserAuthInstance(authParam, widgetParam);

        authInstance.on('result', {
          onResult: (result: userAuth.UserAuthResult) => {
            hilog.info(0x0000, TAG, 'auth result code: %{public}d', result.result);
            if (result.result === 12500000) {
              this.faceAuthResult = '刷脸认证成功 ✓';
              this.message = '认证通过，正在获取安全位置...';
              authInstance.off('result');
              resolve(true);
            } else {
              this.faceAuthResult = `认证失败，错误码：${result.result}`;
              this.message = '认证未通过，请重试';
              authInstance.off('result');
              resolve(false);
            }
          }
        });

        authInstance.start();
      } catch (e) {
        const err = e as BusinessError;
        this.message = `认证异常：${err.message}`;
        hilog.error(0x0000, TAG, 'auth exception: %{public}d %{public}s', err.code, err.message);
        resolve(false);
      }
    });
  }

  // ---------- 安全地理位置 ----------
  private async doSecureLocation(): Promise<void> {
    try {
      // Step 1: 创建 AttestKey
      const createProps: Array<trustedAppService.AttestParam> = [
        { tag: trustedAppService.AttestTag.ATTEST_TAG_ALGORITHM, value: trustedAppService.AttestKeyAlg.ATTEST_ALG_ECC },
        { tag: trustedAppService.AttestTag.ATTEST_TAG_KEY_SIZE, value: trustedAppService.AttestKeySize.ATTEST_ECC_KEY_SIZE_256 },
      ];
      await trustedAppService.createAttestKey({ properties: createProps });
      hilog.info(0x0000, TAG, 'createAttestKey success');

      // Step 2: 初始化 AttestContext（安全地理位置类型）
      const initProps: Array<trustedAppService.AttestParam> = [
        { tag: trustedAppService.AttestTag.ATTEST_TAG_DEVICE_TYPE, value: trustedAppService.AttestType.ATTEST_TYPE_LOCATION },
        { tag: trustedAppService.AttestTag.ATTEST_TAG_DEVICE_ID, value: BigInt(0) },
      ];
      const initResult = await trustedAppService.initializeAttestContext(
        'ctrl4u_secure_location',
        { properties: initProps }
      );
      hilog.info(0x0000, TAG, 'initializeAttestContext success, certChains: %{public}d', initResult.certChains.length);

      // Step 3: 获取安全地理位置
      const timeout = 5000;
      const priority = trustedAppService.LocatingPriority.PRIORITY_ACCURACY;
      const location: trustedAppService.SecureLocation =
        await trustedAppService.getCurrentSecureLocation(timeout, priority);

      this.locationInfo = `安全位置获取成功 ✓\n位置数据：${JSON.stringify(location)}`;
      hilog.info(0x0000, TAG, 'secure location: %{public}s', JSON.stringify(location));

      // Step 4: 销毁会话
      await trustedAppService.finalizeAttestContext({ properties: initProps });
      await trustedAppService.destroyAttestKey();
      this.message = '所有安全检查已完成 ✅';

    } catch (err) {
      const error = err as BusinessError;
      if (error.code === trustedAppService.AttestExceptionErrCode.ATTEST_ERROR_LOCATION_SERVICE_UNAVAILABLE) {
        this.locationInfo = '当前设备不支持安全地理位置';
      } else {
        this.locationInfo = `安全位置获取失败（${error.code}）：${error.message}`;
      }
      hilog.error(0x0000, TAG, 'secure location error: %{public}d %{public}s', error.code, error.message);
      this.message = '位置确认完成（见下方详情）';
    }
  }

  // ---------- 页面生命周期 ----------
  async aboutToAppear(): Promise<void> {
    this.message = '正在核验身份...';
    const authOk = await this.doFaceAuth();
    if (authOk) {
      await this.doSecureLocation();
      this.authDone = true;
    }
  }

  build() {
    NavDestination() {
      Column({ space: 16 }) {
        Text('Ctrl4U · 安全控制台')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .margin({ top: 40 })

        Text(this.message)
          .fontSize(16)
          .fontColor(this.authDone ? Color.Green : Color.Orange)
          .margin({ top: 20 })

        if (this.faceAuthResult !== '') {
          Text(this.faceAuthResult)
            .fontSize(14)
            .fontColor(Color.Green)
            .margin({ top: 8 })
        }

        if (this.locationInfo !== '') {
          Text('安全地理位置')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .margin({ top: 24 })
          Text(this.locationInfo)
            .fontSize(13)
            .fontColor(Color.Gray)
            .textAlign(TextAlign.Start)
            .width('90%')
            .backgroundColor(GLASS_CARD_BG)
            .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
            .border({ width: 0.5, color: GLASS_BORDER })
            .padding(12)
            .borderRadius(12)
        }

        if (this.authDone) {
          Button('打开用户手册（安全上网）')
            .margin({ top: 32 })
            .width('80%')
            .onClick(() => {
              this.pageStack.pushPathByName('UserManual', undefined);
            })

          Button('进入设备控制')
            .margin({ top: 12 })
            .width('80%')
            .backgroundColor('#0x317AF7')
            .onClick(() => {
              this.pageStack.pushPathByName('DeviceListPage', undefined);
            })
        }
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(HorizontalAlign.Center)
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#F0F4F8', 0], ['#E8EEF4', 0.5], ['#F0F4F8', 1]]
      })
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
  }
}
