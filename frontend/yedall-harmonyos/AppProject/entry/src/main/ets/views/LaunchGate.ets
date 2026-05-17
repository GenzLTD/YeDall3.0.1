// LaunchGate.ets — 启动安全验证页（从 Ctrl4U-HarmonyOS 源码找回补齐）
// 启动流程：DLP 防窥验证（机主注视检测） → 安全地理位置确认 → 进入应用
// 用户手册（安全上网/URL威胁检测）可从 ☰ 快捷菜单进入
//
// 路由参数：通过 NavDestinationContext.param 获取 nextPage，默认为 'LoginPage'

import { abilityAccessCtrl, common, Permissions, PermissionRequestResult } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { dlpAntiPeep } from '@kit.DeviceSecurityKit';
import { SecureLocationService } from '../services/SecureLocationService';
import { Config } from '../common/Config';

const DOMAIN = 0x0000;
const TAG = 'LaunchGate';

/** DLP 防窥状态：null=未知，true=机主注视(PASS)，false=非机主(HIDE) */
type PeepUiState = boolean | null;

interface LaunchGateParams {
  nextPage?: string;
}

// 模块级参数存储，用于 Index.ets 向 LaunchGate 传递参数
let launchGateNextPage: string = 'LoginPage'

// Index.ets 在 pushPathByName 时通过此函数设置参数
export function setLaunchGateNextPage(page: string): void {
  launchGateNextPage = page
}

@Builder
export function LaunchGateBuilder(param: ESObject) {
  LaunchGate()
  // 参数通过 setLaunchGateNextPage 预设，aboutToAppear 中读取
}

@Component
export struct LaunchGate {
  @State isChecking: boolean = true;
  @State statusText: string = '正在验证机主身份...';
  @State showOpenSettingsBtn: boolean = false;
  @State showSkipBtn: boolean = false;
  @State peepStatus: PeepUiState = null;
  @State verificationStep: number = 0;
  @State locationResult: string = '';
  private secureLocationStarted: boolean = false;
  private antiPeepListening: boolean = false;
  private nextPage: string = launchGateNextPage;
  private pageStack: NavPathStack = new NavPathStack()

  aboutToAppear(): void {
    this.nextPage = launchGateNextPage
    hilog.info(DOMAIN, TAG, 'LaunchGate 启动，目标页面: %{public}s', this.nextPage);
    void this.startVerification();
  }

  // DLP 防窥状态回调
  private readonly dlpCallback = (status: dlpAntiPeep.DlpAntiPeepStatus): void => {
    hilog.info(DOMAIN, TAG, '防窥状态变更: %{public}d', status);
    if (status === dlpAntiPeep.DlpAntiPeepStatus.PASS) {
      this.peepStatus = true;
      this.verificationStep = 3;
      void this.checkSecureLocation();
    } else {
      this.peepStatus = false;
      this.statusText = '检测到非机主注视，请由机主本人操作';
      this.isChecking = false;
      this.showSkipBtn = true;
      try {
        this.getUIContext().getPromptAction().showToast({ message: '请由机主本人注视屏幕' });
      } catch (_) {
        // ignore
      }
    }
  };

  aboutToDisappear(): void {
    if (this.antiPeepListening) {
      try {
        dlpAntiPeep.off('dlpAntiPeep', this.dlpCallback);
      } catch (error) {
        hilog.error(DOMAIN, TAG, 'off listener: %{public}s', JSON.stringify(error));
      }
      this.antiPeepListening = false;
    }
  }

  // ========== 权限申请 ==========

  private async requestPermissions(): Promise<boolean> {
    this.verificationStep = 1;
    this.statusText = '正在申请位置权限...';
    const permissions: Permissions[] = [
      'ohos.permission.LOCATION',
      'ohos.permission.APPROXIMATELY_LOCATION'
    ];
    try {
      const acl = abilityAccessCtrl.createAtManager();
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const grantStatus = await acl.requestPermissionsFromUser(context, permissions) as PermissionRequestResult;
      const denied: string[] = [];
      grantStatus.authResults.forEach((auth: number, index: number) => {
        if (auth !== 0) {
          denied.push(permissions[index]);
        }
      });
      if (denied.length > 0) {
        hilog.warn(DOMAIN, TAG, '位置权限被拒绝: %{public}s', denied.join(', '));
        try {
          this.getUIContext().getPromptAction()
            .showToast({ message: '部分权限未授权，安全能力可能受限' });
        } catch (_) { /* ignore */ }
        return false;
      }
      return true;
    } catch (error) {
      hilog.error(DOMAIN, TAG, '权限申请失败: %{public}s', JSON.stringify(error));
      return false;
    }
  }

  // ========== DLP 防窥 ==========

  private async checkAntiPeep(): Promise<void> {
    this.verificationStep = 2;
    this.statusText = '正在验证机主身份...';

    // 先移除旧的监听
    if (this.antiPeepListening) {
      try {
        dlpAntiPeep.off('dlpAntiPeep', this.dlpCallback);
      } catch (_) { /* ignore */ }
      this.antiPeepListening = false;
    }

    try {
      const isOpen = await dlpAntiPeep.isDlpAntiPeepSwitchOn();
      if (!isOpen) {
        // DLP 未开启 → 自动降级跳过，直接进入定位验证
        hilog.warn(DOMAIN, TAG, 'DLP 未启用，自动降级跳过防窥验证');
        this.statusText = '防窥保护未开启，自动跳过...';
        // 短暂显示提示后自动进入定位验证
        setTimeout(() => {
          void this.checkSecureLocation();
        }, 800);
        return;
      }

      // 订阅防窥状态变化
      dlpAntiPeep.on('dlpAntiPeep', this.dlpCallback);
      this.antiPeepListening = true;

      // 立即获取当前状态
      const currentStatus = dlpAntiPeep.getDlpAntiPeepInfo();
      this.dlpCallback(currentStatus);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(DOMAIN, TAG, '防窥检查失败: %{public}d %{public}s', err.code, err.message);
      // DLP 不可用，降级继续
      this.statusText = '防窥保护暂不可用，跳过验证';
      void this.checkSecureLocation();
    }
  }

  private async openAntiPeepSettings(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const result = await dlpAntiPeep.requestAntiPeepOptions(context);
      if (result === dlpAntiPeep.AntiPeepOptionsResult.SUCCESS ||
        result === dlpAntiPeep.AntiPeepOptionsResult.ALREADY_ON) {
        this.showOpenSettingsBtn = false;
        this.showSkipBtn = false;
        this.isChecking = true;
        await this.checkAntiPeep();
      }
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(DOMAIN, TAG, 'requestAntiPeepOptions: %{public}d %{public}s', err.code, err.message);
      try {
        this.getUIContext().getPromptAction().showToast({ message: '无法打开防窥设置，请手动在系统设置中开启' });
      } catch (_) { /* ignore */ }
    }
  }

  // ========== 安全地理位置 ==========

  private async checkSecureLocation(): Promise<void> {
    if (this.secureLocationStarted) return;
    this.secureLocationStarted = true;
    this.verificationStep = 3;
    this.isChecking = true;
    this.statusText = '正在验证安全地理位置...';

    try {
      const locationResult = await SecureLocationService.getSecureLocation();

      if (locationResult.success && locationResult.data) {
        this.locationResult = `✓ 位置已验证 ` +
          `(${locationResult.data.latitude.toFixed(4)}, ${locationResult.data.longitude.toFixed(4)})`;
        this.verificationStep = 4;
        this.statusText = '验证通过，正在进入应用...';
        setTimeout(() => {
          this.pageStack.replacePathByName(this.nextPage, undefined);
        }, 800);
        return;
      }

      // 安全定位不可用，降级跳过
      this.locationResult = `⚠️ ${locationResult.message}`;
      this.statusText = '安全定位暂不可用，自动跳过验证';
      this.isChecking = false;
      this.showSkipBtn = true;

      // 自动降级放行（调试环境常见）
      setTimeout(() => {
        this.pageStack.replacePathByName(this.nextPage, undefined);
      }, 600);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'checkSecureLocation: %{public}s', JSON.stringify(error));
      this.statusText = '安全定位服务暂不可用，跳过验证';
      this.isChecking = false;
      this.showSkipBtn = true;
      setTimeout(() => {
        this.pageStack.replacePathByName(this.nextPage, undefined);
      }, 600);
    }
  }

  // ========== 主流程 ==========

  private async startVerification(): Promise<void> {
    await this.requestPermissions();
    await this.checkAntiPeep();
  }

  private skipVerification(): void {
    this.pageStack.replacePathByName(this.nextPage, undefined);
  }

  private async confirmSkipVerification(): Promise<void> {
    try {
      const dlg = await this.getUIContext().getPromptAction().showDialog({
        title: '跳过安全验证',
        message: '确定要跳过安全验证吗？这可能降低应用安全性。',
        buttons: [
          { text: '取消', color: '#666666' },
          { text: '确定跳过', color: '#007DFF' }
        ]
      });
      if (dlg.index === 1) {
        this.pageStack.replacePathByName(this.nextPage, undefined);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'skip dialog: %{public}s', JSON.stringify(e));
      this.pageStack.replacePathByName(this.nextPage, undefined);
    }
  }

  // ========== UI ==========

  build() {
    NavDestination() {
      Column() {
        // 顶部标题栏
        Row() {
          Text('安全验证')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
        }
        .width('100%')
        .height(72)
        .backgroundColor('#007DFF')
        .justifyContent(FlexAlign.Center)

        Column({ space: 24 }) {
          // 步骤指示器
          Row({ space: 12 }) {
            this.StepDot(1, '权限', this.verificationStep)
            this.StepLine()
            this.StepDot(2, '防窥', this.verificationStep)
            this.StepLine()
            this.StepDot(3, '定位', this.verificationStep)
            this.StepLine()
            this.StepDot(4, '完成', this.verificationStep)
          }
          .margin({ top: 28, bottom: 8 })

          // 加载动画
          if (this.isChecking) {
            LoadingProgress()
              .width(48)
              .height(48)
              .color('#007DFF')
          }

          // 状态文字
          Text(this.statusText)
            .fontSize(16)
            .fontColor('#333333')
            .textAlign(TextAlign.Center)
            .maxLines(4)
            .width('85%')
            .margin({ top: 12 })

          // 防窥状态图标
          if (this.peepStatus !== null) {
            Row({ space: 8 }) {
              Text(this.peepStatus === true ? '✓' : '⚠️')
                .fontSize(20)
                .fontColor(this.peepStatus === true ? '#52C41A' : '#FF4D4F')
                .fontWeight(FontWeight.Bold)
              Text(this.peepStatus === true ? '机主已确认' : '非机主注视')
                .fontSize(13)
                .fontColor(this.peepStatus === true ? '#52C41A' : '#FF4D4F')
            }
            .margin({ top: 8 })
          }

          // 安全定位结果
          if (this.locationResult.length > 0) {
            Text(this.locationResult)
              .fontSize(12)
              .fontColor('#666666')
              .textAlign(TextAlign.Center)
              .width('85%')
              .margin({ top: 8 })
          }

          // 开启防窥按钮
          if (this.showOpenSettingsBtn) {
            Button('前往开启防窥保护')
              .width('70%')
              .height(48)
              .fontSize(15)
              .fontColor('#FFFFFF')
              .backgroundColor('#007DFF')
              .borderRadius(24)
              .margin({ top: 20 })
              .onClick(() => {
                void this.openAntiPeepSettings();
              })
          }

          // 跳过按钮
          if (this.showSkipBtn) {
            Button(Config.isDev ? '跳过验证（开发模式）' : '跳过验证')
              .width('65%')
              .height(40)
              .fontSize(14)
              .fontColor('#666666')
              .backgroundColor('#F5F5F5')
              .borderRadius(20)
              .margin({ top: 12 })
              .onClick(() => {
                if (Config.isDev) {
                  this.skipVerification();
                } else {
                  void this.confirmSkipVerification();
                }
              })
          }
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ left: 28, right: 28 })

        // 底部说明
        Column() {
          Text('🔒 安全验证保障您的数据和设备安全')
            .fontSize(11)
            .fontColor('#BBBBBB')
          Text('YeDall · HarmonyOS 安全网关')
            .fontSize(10)
            .fontColor('#D5D5D5')
            .margin({ top: 4 })
        }
        .width('100%')
        .padding({ bottom: 32 })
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
    .hideTitleBar(true)
  }

  @Builder
  StepDot(step: number, label: string, current: number) {
    Column({ space: 6 }) {
      Column() {
        if (current > step) {
          Text('✓')
            .fontSize(14)
            .fontColor('#FFFFFF')
        } else if (current === step) {
          Text(`${step}`)
            .fontSize(13)
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
        } else {
          Text(`${step}`)
            .fontSize(13)
            .fontColor('#CCCCCC')
        }
      }
      .width(30)
      .height(30)
      .borderRadius(15)
      .backgroundColor(current > step ? '#52C41A' : current === step ? '#007DFF' : '#E8E8E8')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Text(label)
        .fontSize(10)
        .fontColor(current >= step ? '#333333' : '#CCCCCC')
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  StepLine() {
    Column()
      .width(24)
      .height(2)
      .backgroundColor('#E8E8E8')
  }
}
