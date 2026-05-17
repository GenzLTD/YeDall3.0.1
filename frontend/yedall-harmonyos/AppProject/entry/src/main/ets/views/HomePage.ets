// HomePage.ets — YeDall 3.0.1 首页 · 严格对齐设计规范
// 布局：Hero(3D吉祥物) → 快捷控制 → AI助手 → 功能网格

import { promptAction } from '@kit.ArkUI';
import hilog from '@ohos.hilog';
import * as AuthManager from 'kasaya';
import { DeviceListContent } from './DeviceListContent';
import { Hero3D } from '../components/Hero3D';

// ═══════════════════════════════════════════════
// Design Tokens（对齐规范第8节色彩规范 + Glass UI 升级）
// ═══════════════════════════════════════════════

const BRAND_BLUE = '#2196F3';
const BG_GRAY = '#F0F2F5';
const WHITE = '#FFFFFF';
const TEXT_PRIMARY = '#212121';
const TEXT_SECONDARY = '#666666';
const TEXT_HINT = '#999999';
const SUCCESS_GREEN = '#4CAF50';
const BADGE_RED = '#F44336';
const DIVIDER = '#F0F0F0';
const CARD_SHADOW = '#0D000000';
const HERO_TOP = '#E8F4FC';
const HERO_BOTTOM = '#B8E0F0';
const TOPBAR_BORDER = '#E8E8E8';
const TAB_BORDER = '#E0E0E0';

// Glass UI Tokens
const GLASS_BG = 'rgba(255, 255, 255, 0.65)';        // 半透明毛玻璃卡片背景
const GLASS_BG_LIGHT = 'rgba(255, 255, 255, 0.45)';   // 轻玻璃（更通透）
const GLASS_BG_HEAVY = 'rgba(255, 255, 255, 0.78)';   // 重玻璃（快接近白色）
const GLASS_MENU_BG = 'rgba(255, 255, 255, 0.88)';   // 菜单毛玻璃
const GLASS_TINT_BLUE = 'rgba(33, 150, 243, 0.08)';  // 蓝色调玻璃
const GLASS_TINT_GREEN = 'rgba(76, 175, 80, 0.08)';   // 绿色调玻璃
const GLASS_BORDER = 'rgba(255, 255, 255, 0.35)';     // 玻璃边框（高光边）

// Feature grid circle backgrounds
const FEATURE_BG_DEVICE = '#E3F2FD';   // 浅蓝
const FEATURE_BG_CTRL4U = '#FCE4EC';   // 浅粉/红
const FEATURE_BG_MEMBER = '#F5F5F5';   // 浅灰
const FEATURE_BG_MESSAGE = '#FFF8E1';  // 浅金/黄
const FEATURE_BG_RIDE = '#E8F5E9';     // 浅绿 — 骑行

interface QuickMenuItem {
  icon: string;
  label: string;
  action: () => void;
  danger?: boolean;
}

@Builder
export function HomePageBuilder() {
  HomePage()
}

@Component
struct HomePage {
  @State currentTab: number = 1;          // 0=设备, 1=首页, 2=我的
  @State showQuickMenu: boolean = false;
  @State menuOpacity: number = 0;
  @State menuScaleY: number = 0.85;
  private pageStack: NavPathStack = new NavPathStack()

  aboutToAppear(): void {
    this.menuOpacity = 0;
    this.menuScaleY = 0.85;
  }

  // ═══════════════ 业务逻辑 ═══════════════

  async onLogout(): Promise<void> {
    try {
      await AuthManager.logout();
    } catch (e) {
      // 即使 logout 失败，也要强制清除本地状态并跳回登录页
      hilog.warn(0x0000, 'HomePage', 'logout error: %{public}s', JSON.stringify(e))
    }
    // 清除导航栈，跳转到登录页
    this.pageStack.clear();
    this.pageStack.pushPathByName('LoginPage', undefined);
  }

  onGoToCtrl4U(): void {
    this.closeQuickMenu();
    this.pageStack.pushPathByName('Ctrl4UIndex', undefined);
  }

  getUserIdText(): string {
    const uid: string | null = AuthManager.getUserIdSync();
    return uid ? `ID: ${uid.substring(0, 8)}…` : '未登录';
  }

  getUserNameText(): string {
    const uid: string | null = AuthManager.getUserIdSync();
    if (!uid) return 'YeDall 用户';
    const suffix: string = uid.length > 12 ? uid.substring(uid.length - 6) : uid;
    return `用户 ${suffix}`;
  }

  // ═══════════════ 快捷菜单 ═══════════════

  openQuickMenu(): void {
    this.showQuickMenu = true;
    animateTo({ duration: 180, curve: Curve.FastOutSlowIn }, () => {
      this.menuOpacity = 1;
      this.menuScaleY = 1;
    });
  }

  closeQuickMenu(): void {
    animateTo({ duration: 150, curve: Curve.FastOutSlowIn }, () => {
      this.menuOpacity = 0;
      this.menuScaleY = 0.85;
    });
    setTimeout(() => {
      this.showQuickMenu = false;
    }, 180);
  }

  // ═══════════════ 主构建 ═══════════════

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.TopBar();
          if (this.currentTab === 0) {
            DeviceListContent({ parentPageStack: this.pageStack });
          } else if (this.currentTab === 1) {
            this.HomeDashboard();
          } else {
            this.MyProfileTab();
          }
          this.BottomTabBar();
        }
        .width('100%')
        .height('100%')
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
        });

        if (this.showQuickMenu) {
          this.QuickMenuOverlay();
        }
      }
      .width('100%')
      .height('100%');
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
    .hideTitleBar(true)
  }

  // ═══════════════ 导航栏（规范第2节 · 56px）══════════════

  @Builder
  TopBar() {
    Row() {
      // 汉堡菜单
      Column() {
        Text('☰')
          .fontSize(20)
          .fontColor(TEXT_PRIMARY);
      }
      .width(36)
      .height(36)
      .borderRadius(8)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .onClick(() => this.openQuickMenu());

      Blank();

      // 品牌 Logo：YEDALL 文字（渐变效果用层叠模拟）
      Stack({ alignContent: Alignment.Center }) {
        Text('YEDALL')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#534AB7')  // 近似紫色渐变主体
          .letterSpacing(2);
      }
      .onClick(() => promptAction.showToast({ message: 'YeDall v3.0.1' }));

      Blank();

      // 通知铃铛 + 红色角标
      Stack() {
        Text('🔔')
          .fontSize(18);

        Column() {
          Text('3')
            .fontSize(10)
            .fontColor(WHITE);
        }
        .width(16)
        .height(16)
        .borderRadius(8)
        .backgroundColor(BADGE_RED)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .position({ x: 20, y: -2 });
      }
      .width(36)
      .height(36)
      .alignContent(Alignment.Center);
    }
    .width('100%')
    .height(56)
    .padding({ left: 12, right: 12 })
    .backgroundColor(GLASS_BG)
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { bottom: 0.5 }, color: GLASS_BORDER });
  }

  // ═══════════════ 快捷菜单浮层 ═══════════════

  @Builder
  QuickMenuOverlay() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0, 0, 0, 0.3)')
        .onClick(() => this.closeQuickMenu());

      Column() {
        // 用户信息
        Column() {
          Row({ space: 10 }) {
            Column() {
              Text('👤').fontSize(22);
            }
            .width(40).height(40).borderRadius(20)
            .backgroundColor('#F0EEFF')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center);

            Column({ space: 2 }) {
              Text(this.getUserNameText())
                .fontSize(14).fontWeight(FontWeight.Medium).fontColor(TEXT_PRIMARY);
              Text(this.getUserIdText())
                .fontSize(11).fontColor(TEXT_HINT);
            }
            .alignItems(HorizontalAlign.Start);
          }
          .width('100%');
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 });

        Divider().strokeWidth(0.5).color(DIVIDER);

        Column({ space: 0 }) {
          this.MenuItem('🛡️', 'Ctrl4U 安全控制台', () => this.onGoToCtrl4U(), false);
          this.MenuItem('👤', '我的', () => {
            this.closeQuickMenu();
            setTimeout(() => { this.currentTab = 2; }, 200);
          }, false);
          this.MenuItem('⚙️', '设置', () => {
            this.closeQuickMenu();
            setTimeout(() => { this.pageStack.pushPathByName('SettingsPage', undefined); }, 200);
          }, false);

          Divider().strokeWidth(0.5).color(DIVIDER).margin({ left: 16, right: 16 });

          this.MenuItem('🚪', '退出登录', () => {
            this.closeQuickMenu();
            setTimeout(() => { this.onLogout(); }, 250);
          }, true);
        }
        .width('100%');

        Text('YeDall v3.0.1 · HarmonyOS')
          .fontSize(10).fontColor('#C0C0C0')
          .margin({ top: 8, bottom: 12 });
      }
      .width(240)
      .backgroundColor(GLASS_MENU_BG)
      .backgroundBlurStyle(BlurStyle.Thick, { colorMode: ThemeColorMode.SYSTEM })
      .backdropBlur(35)
      .borderRadius(16)
      .border({ width: 0.5, color: GLASS_BORDER })
      .position({ x: 12, y: 60 })
      .opacity(this.menuOpacity)
      .scale({ x: this.menuScaleY, y: this.menuScaleY });
    }
    .width('100%').height('100%');
  }

  @Builder
  MenuItem(icon: string, label: string, action: () => void, danger: boolean) {
    Row() {
      Text(icon).fontSize(16).margin({ right: 12 });
      Text(label)
        .fontSize(14)
        .fontColor(danger ? BADGE_RED : TEXT_PRIMARY)
        .layoutWeight(1);
    }
    .width('100%').height(46)
    .padding({ left: 16, right: 16 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => action());
  }

  // ═══════════════ 首页仪表盘 ═══════════════

  @Builder
  HomeDashboard() {
    Scroll() {
      Column({ space: 12 }) {  // 模块间距 12px（紧凑化）
        // 1. Hero 区域（3D 设备全景 · 360° 设备拓扑）
        Hero3D()

        // 2. AI 智能助手 — 提至首位，确保不滚动可见
        this.AiPreviewCard();

        // 3. 快捷控制（规范第4节）
        this.QuickDeviceGrid();

        // 4. 功能快捷入口（规范第6节）
        this.FeatureGrid();
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 0, bottom: 24 });
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring);
  }

  // ═══════════ 4. 快捷控制区 ═══════════

  @Builder
  QuickDeviceGrid() {
    Column({ space: 10 }) {
      // 标题行
      Row() {
        Text('快捷控制')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY);

        Blank();

        Text('全部设备 >')
          .fontSize(13)
          .fontColor(BRAND_BLUE)
          .onClick(() => { this.currentTab = 0; });
      }
      .width('100%');

      // 2×2 网格（卡片高度 ~100px · 圆角 16px）
      Grid() {
        GridItem() {
          this.DeviceCard('💡', '智能灯带', true, '#F0F8FF');
        }
        GridItem() {
          this.DeviceCard('❄️', '客厅空调', false, '#F5F5F5');
        }
        GridItem() {
          this.DeviceCard('🔌', '智能插座', true, '#F0F8FF');
        }
        GridItem() {
          this.AddDeviceCard();
        }
      }
      .columnsTemplate('1fr 1fr')
      .rowsGap(10)
      .columnsGap(10)
      .width('100%')
      .height(210); // 2×(100 + 10) = 220 → 210
    }
    .width('100%');
  }

  @Builder
  DeviceCard(icon: string, name: string, isOn: boolean, cardBg: string) {
    Column({ space: 8 }) {
      // 图标区
      Column() {
        Text(icon)
          .fontSize(28);
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center);

      // 底部行：名称 + 状态
      Row() {
        Text(name)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(TEXT_PRIMARY)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1);

        Text(isOn ? 'ON' : 'OFF')
          .fontSize(11)
          .fontColor(isOn ? WHITE : TEXT_SECONDARY)
          .fontWeight(FontWeight.Medium)
          .padding({ left: 10, right: 10, top: 2, bottom: 2 })
          .backgroundColor(isOn ? SUCCESS_GREEN : '#E0E0E0')
          .borderRadius(10);
      }
      .width('100%')
      .padding({ left: 2, right: 2 });
    }
    .width('100%')
    .height('100%')
    .padding({ left: 10, right: 10, top: 10, bottom: 8 })
    .backgroundColor(isOn ? GLASS_TINT_GREEN : GLASS_TINT_BLUE)
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(14)
    .border({ width: 0.5, color: GLASS_BORDER })
    .onClick(() => {
      promptAction.showToast({ message: `${name} 详情（开发中）` });
    });
  }

  @Builder
  AddDeviceCard() {
    Column({ space: 4 }) {
      Text('+')
        .fontSize(24)
        .fontColor('#C0C0C0');
      Text('添加设备')
        .fontSize(13)
        .fontColor(TEXT_HINT);
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(GLASS_BG_LIGHT)
    .backgroundBlurStyle(BlurStyle.Thin, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(14)
    .border({ width: 1, color: GLASS_BORDER, style: BorderStyle.Dashed })
    .onClick(() => { this.currentTab = 0; });
  }

  // ═══════════ 5. AI 智能助手入口（72px 高度）═══════════

  @Builder
  AiPreviewCard() {
    Row({ space: 14 }) {
      // 左侧图标 · 渐变背景圆
      Column() {
        Text('🧠')
          .fontSize(24);
      }
      .width(48)
      .height(48)
      .borderRadius(24)
      .backgroundColor('#F3EEFF')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center);

      // 中间文字
      Column({ space: 4 }) {
        Text('AI 智能助手')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY);

        Text('问我任何问题，帮你管理设备…')
          .fontSize(14)
          .fontColor(TEXT_HINT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      // 右侧箭头
      Text('>')
        .fontSize(18)
        .fontColor('#BBBBBB');
    }
    .width('100%')
    .height(72)
    .padding({ left: 16, right: 16 })
    .backgroundColor(GLASS_BG)
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: GLASS_BORDER })
    .onClick(() => {
      this.pageStack.pushPathByName('AiChatPage', undefined);
    });
  }

  // ═══════════ 6. 功能快捷入口（3×2 紧凑网格）═══════════

  @Builder
  FeatureGrid() {
    Column() {
      Grid() {
        GridItem() {
          this.FeatureItem('📱', '设备控制', FEATURE_BG_DEVICE, () => { this.currentTab = 0; });
        }
        GridItem() {
          this.FeatureItem('🛡️', 'Ctrl4U', FEATURE_BG_CTRL4U, () => this.onGoToCtrl4U());
        }
        GridItem() {
          this.FeatureItem('👤', '成员管理', FEATURE_BG_MEMBER, () => {
            this.pageStack.pushPathByName('MemberPage', undefined);
          });
        }
        GridItem() {
          this.FeatureItem('🔔', '消息中心', FEATURE_BG_MESSAGE, () => {
            this.pageStack.pushPathByName('MessageCenterPage', undefined);
          });
        }
        GridItem() {
          this.FeatureItem('🚲', '骑行助手', FEATURE_BG_RIDE, () => {
            this.pageStack.pushPathByName('RideHomePage', undefined);
          });
        }
        GridItem() {
          this.FeatureItem('📋', '用户手册', '#FFF3E0', () => {
            this.pageStack.pushPathByName('UserManual', undefined);
          });
        }
      }
      .columnsTemplate('1fr 1fr 1fr')
      .rowsGap(8)
      .columnsGap(4)
      .width('100%')
      .height(160); // 2×(~72 + 8) = 160
    }
    .width('100%')
    .padding({ top: 14, bottom: 14, left: 8, right: 8 })
    .backgroundColor(GLASS_BG)
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(16)
    .border({ width: 0.5, color: GLASS_BORDER });
  }

  @Builder
  FeatureItem(icon: string, label: string, bgColor: string, action: () => void) {
    Column({ space: 6 }) {
      // 圆形图标容器 44px × 44px
      Column() {
        Text(icon)
          .fontSize(20);
      }
      .width(44)
      .height(44)
      .borderRadius(22)
      .backgroundColor(bgColor)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center);

      // 文字标签 12px
      Text(label)
        .fontSize(12)
        .fontColor(TEXT_PRIMARY);
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .onClick(() => action());
  }

  // ═══════════════ 底部导航栏（64px · 渐变玻璃）══════════════

  @Builder
  BottomTabBar() {
    Row() {
      this.TabItem(0, '📱', '设备');
      this.TabItem(1, '🏠', '首页');
      this.TabItem(2, '👤', '我的');
    }
    .width('100%')
    .height(64)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [['rgba(255,255,255,0.7)', 0], ['rgba(255,255,255,0.92)', 1]]
    })
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .border({ width: { top: 0.5 }, color: GLASS_BORDER });
  }

  @Builder
  TabItem(index: number, icon: string, label: string) {
    Column({ space: 3 }) {
      Text(icon)
        .fontSize(18)
        .opacity(this.currentTab === index ? 1 : 0.6);

      Text(label)
        .fontSize(14)
        .fontColor(this.currentTab === index ? BRAND_BLUE : TEXT_HINT)
        .fontWeight(this.currentTab === index ? FontWeight.Medium : FontWeight.Normal);
    }
    .width('33.3%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => { this.currentTab = index; });
  }

  // ═══════════════ "我的" Tab ═══════════════

  @Builder
  MyProfileTab() {
    Scroll() {
      Column({ space: 0 }) {
        // 用户信息头部
        Column() {
          Column() {
            Text('👤').fontSize(40);
          }
          .width(72).height(72).borderRadius(36)
          .backgroundColor('#F0EEFF')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center);

          Text(this.getUserNameText())
            .fontSize(18).fontWeight(FontWeight.Medium).fontColor(TEXT_PRIMARY)
            .margin({ top: 10 });

          Text(this.getUserIdText())
            .fontSize(12).fontColor(TEXT_HINT)
            .margin({ top: 4 });
        }
        .width('100%')
        .padding({ top: 32, bottom: 28 })
        .backgroundColor(GLASS_BG)
        .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM });

        // 功能列表
        Column({ space: 0 }) {
          this.ProfileItem('🛡️', 'Ctrl4U 安全控制台', () => this.onGoToCtrl4U());
          this.ProfileItem('📱', '设备管理', () => { this.currentTab = 0; });
          this.ProfileItem('⚙️', '设置', () => {
            this.pageStack.pushPathByName('SettingsPage', undefined);
          });
          this.ProfileItem('❓', '帮助与反馈', () => {
            this.pageStack.pushPathByName('HelpFeedbackPage', undefined);
          });
        }
        .width('100%')
        .backgroundColor(GLASS_BG)
        .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
        .borderRadius(16)
        .margin({ top: 12 });

        // 退出登录
        Button('退出登录')
          .width('90%').height(44)
          .fontSize(14)
          .fontColor(BADGE_RED)
          .backgroundColor('#FFF5F5')
          .borderRadius(10)
          .margin({ top: 24, bottom: 40 })
          .onClick(() => this.onLogout());

        Text('YeDall v3.0.1 · HarmonyOS')
          .fontSize(11).fontColor('#CCCCCC')
          .margin({ bottom: 30 });
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center);
    }
    .layoutWeight(1)
    .width('100%')
    .backgroundColor(BG_GRAY)
    .scrollBar(BarState.Off);
  }

  @Builder
  ProfileItem(icon: string, label: string, action: () => void) {
    Row() {
      Text(icon).fontSize(18).margin({ right: 14 });
      Text(label)
        .fontSize(15).fontColor(TEXT_PRIMARY)
        .layoutWeight(1);
      Text('›').fontSize(18).fontColor('#CCCCCC');
    }
    .width('100%').height(52)
    .padding({ left: 20, right: 20 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => action());
  }
}
