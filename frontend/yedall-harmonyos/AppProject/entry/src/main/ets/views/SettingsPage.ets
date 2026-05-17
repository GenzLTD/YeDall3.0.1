// pages/SettingsPage.ets
// 设置页面 — 隐私权限配置 + 调试模式 + 用户手册入口
// 对齐原 Ctrl4U-HarmonyOS settingsPage 功能

import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';

interface PermissionItem {
  name: string;
  label: string;
  description: string;
}

const PRIVACY_PERMISSIONS: PermissionItem[] = [
  {
    name: 'location',
    label: '位置信息',
    description: '用于获取设备位置以推荐附近设备和安全地理位置验证'
  },
  {
    name: 'bluetooth',
    label: '蓝牙',
    description: '用于扫描和连接附近的 IoT 智能设备（Ring、音箱等）'
  },
  {
    name: 'biometric',
    label: '生物特征识别',
    description: '用于机主身份验证（DLP 防窥保护）'
  },
  {
    name: 'internet',
    label: '网络访问',
    description: '用于与后端服务通信、AI 对话和 OTA 固件升级'
  }
];

@Builder
export function SettingsPageBuilder() {
  SettingsPage()
}

@Component
struct SettingsPage {
  @State debugMode: boolean = true;
  @State findDeviceEnabled: boolean = true;
  private pageStack: NavPathStack = new NavPathStack()

  private openSystemPermissionSettings(): void {
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const wantInfo: Record<string, Object> = {
      'bundleName': 'com.huawei.hmos.settings',
      'abilityName': 'com.huawei.hmos.settings.MainAbility',
      'uri': 'application_info_entry'
    };
    ctx.startAbility(wantInfo).catch(() => {
      promptAction.showToast({ message: '请在系统设置中手动配置权限' });
    });
  }

  private openLocationSettings(): void {
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const wantInfo: Record<string, Object> = {
      'bundleName': 'com.huawei.hmos.settings',
      'abilityName': 'com.huawei.hmos.settings.MainAbility',
      'uri': 'location_manager_settings'
    };
    ctx.startAbility(wantInfo).catch(() => {
      promptAction.showToast({ message: '请手动打开系统定位设置' });
    });
  }

  build() {
    NavDestination() {
      Column() {
      // 标题栏
      Row() {
        Text('←')
          .fontSize(22)
          .fontColor('#333333')
          .padding({ right: 12 })
          .onClick(() => {
            this.pageStack.pop();
          })

        Text('设置')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        Blank()
          .width(34)
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor('rgba(255, 255, 255, 0.65)')
      .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
      .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })

      Scroll() {
        Column({ space: 0 }) {
          // ===== 设备管理 =====
          this.SectionHeader('设备管理')

          this.SettingRowWithToggle({
            title: '查找设备',
            subtitle: '扫描并发现附近的 IoT 智能设备',
            isOn: this.findDeviceEnabled,
            onChange: (value: boolean) => {
              this.findDeviceEnabled = value;
            }
          })

          this.SettingRow({
            title: '用户手册',
            subtitle: '安全上网、防窥保护说明',
            showArrow: false,
            titleColor: '#007DFF',
            onClick: () => {
              this.pageStack.pushPathByName('UserManual', undefined);
            }
          })

          // ===== 隐私权限配置 =====
          this.SectionHeader('隐私权限配置')

          Text('以下权限用于保障应用的安全功能正常运行，您可以在系统设置中随时管理')
            .fontSize(11)
            .fontColor('#999999')
            .padding({ left: 20, right: 20, top: 6, bottom: 4 })
            .width('100%')

          ForEach(PRIVACY_PERMISSIONS, (item: PermissionItem) => {
            this.PermissionStatusRow(item)
          }, (item: PermissionItem) => item.name)

          this.SettingRow({
            title: '在系统设置中管理所有权限',
            subtitle: '打开系统应用信息页进行完整权限管理',
            showArrow: true,
            titleColor: '#4A90D9',
            onClick: () => this.openSystemPermissionSettings()
          })

          // ===== 调试选项 =====
          this.SectionHeader('调试选项')

          this.SettingRowWithToggle({
            title: '调试模式',
            subtitle: '开启后显示 Toast 提示和详细日志',
            isOn: this.debugMode,
            onChange: (value: boolean) => {
              this.debugMode = value;
              promptAction.showToast({ message: `调试模式已${value ? '开启' : '关闭'}` });
            }
          })

          // ===== 关于 =====
          this.SectionHeader('关于')

          this.SettingRow({
            title: '应用版本',
            subtitle: 'YeDall v3.0.1 · HarmonyOS',
            showArrow: false,
            titleColor: '#333333',
            onClick: undefined
          })

          this.SettingRow({
            title: 'Build',
            subtitle: '2026-05-10 (dev)',
            showArrow: false,
            titleColor: '#333333',
            onClick: undefined
          })

          Column().height(40)
        }
        .width('100%')
      }
      .layoutWeight(1)
      .width('100%')
      .backgroundColor('#F5F6F8')
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F6F8')
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
    .hideTitleBar(true)
  }

  @Builder
  SectionHeader(title: string) {
    Text(title)
      .fontSize(12)
      .fontColor('#999999')
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 20, right: 20, top: 20, bottom: 6 })
      .textAlign(TextAlign.Start)
  }

  @Builder
  SettingRow(config: SettingRowConfig) {
    Row() {
      Column({ space: 2 }) {
        Text(config.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(config.titleColor || '#333333')

        if (config.subtitle) {
          Text(config.subtitle)
            .fontSize(11)
            .fontColor('#999999')
            .maxLines(2)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (config.showArrow !== false) {
        Text('›')
          .fontSize(20)
          .fontColor('#CCCCCC')
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 14, bottom: 14 })
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
    .onClick(() => {
      if (config.onClick) {
        config.onClick();
      }
    })
  }

  @Builder
  SettingRowWithToggle(config: ToggleRowConfig) {
    Row() {
      Column({ space: 2 }) {
        Text(config.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        if (config.subtitle) {
          Text(config.subtitle)
            .fontSize(11)
            .fontColor('#999999')
            .maxLines(2)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: config.isOn })
        .selectedColor('#4A90D9')
        .onChange((value: boolean) => {
          config.onChange(value);
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 14, bottom: 14 })
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
  }

  @Builder
  PermissionStatusRow(item: PermissionItem) {
    Row() {
      Column({ space: 2 }) {
        Text(item.label)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Text(item.description)
          .fontSize(11)
          .fontColor('#999999')
          .maxLines(2)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Column({ space: 2 }) {
        Text('已授权')
          .fontSize(11)
          .fontColor('#4CAF50')
          .fontWeight(FontWeight.Medium)
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .backgroundColor('#E8F5E9')
          .borderRadius(4)

        Text('›')
          .fontSize(20)
          .fontColor('#CCCCCC')
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
    .backgroundColor('rgba(255, 255, 255, 0.58)')
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { bottom: 0.5 }, color: 'rgba(255, 255, 255, 0.35)' })
    .onClick(() => {
      if (item.name === 'location') {
        this.openLocationSettings();
      } else {
        this.openSystemPermissionSettings();
      }
    })
  }
}

interface SettingRowConfig {
  title: string;
  subtitle?: string;
  showArrow?: boolean;
  titleColor?: string;
  onClick?: () => void;
}

interface ToggleRowConfig {
  title: string;
  subtitle?: string;
  isOn: boolean;
  onChange: (value: boolean) => void;
}
