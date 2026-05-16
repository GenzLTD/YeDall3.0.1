// HomePage.ets — YeDall 3.0.1 首页 · 严格对齐设计规范
// 布局：Hero(3D吉祥物) → 快捷控制 → AI助手 → 功能网格

import { promptAction } from '@kit.ArkUI';
import hilog from '@ohos.hilog';
import * as AuthManager from 'kasaya';
import { DeviceListContent } from './DeviceListContent';
import { Hero3D } from '../components/Hero3D';

// ═══════════════════════════════════════════════
// Design Tokens（对齐规范第8节色彩规范）
// ═══════════════════════════════════════════════

const BRAND_BLUE = '#2196F3';
const BG_GRAY = '#F5F6F8';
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

// Feature grid circle backgrounds
const FEATURE_BG_DEVICE = '#E3F2FD';   // 浅蓝
const FEATURE_BG_CTRL4U = '#FCE4EC';   // 浅粉/红
const FEATURE_BG_MEMBER = '#F5F5F5';   // 浅灰
const FEATURE_BG_MESSAGE = '#FFF8E1';  // 浅金/黄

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
        .backgroundColor(BG_GRAY);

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
    .backgroundColor(WHITE)
    .border({ width: { bottom: 0.5 }, color: TOPBAR_BORDER });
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
      .backgroundColor(WHITE)
      .borderRadius(12)
      .shadow({ radius: 16, color: '#30000000', offsetX: 0, offsetY: 4 })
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
      Column({ space: 20 }) {  // 模块间距 20px（规范第10节）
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
    Column({ space: 14 }) {
      // 标题行
      Row() {
        Text('快捷控制')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY);

        Blank();

        Text('全部设备 >')
          .fontSize(14)
          .fontColor(BRAND_BLUE)
          .onClick(() => { this.currentTab = 0; });
      }
      .width('100%');

      // 2×2 网格（卡片高度 ~140px · 圆角 16px）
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
      .rowsGap(12)
      .columnsGap(12)
      .width('100%')
      .height(304); // 2×(140 + 12) = 304
    }
    .width('100%');
  }

  @Builder
  DeviceCard(icon: string, name: string, isOn: boolean, cardBg: string) {
    Column({ space: 10 }) {
      // 图标区
      Column() {
        Text(icon)
          .fontSize(36);
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center);

      // 底部行：名称 + 状态
      Row() {
        Text(name)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(TEXT_PRIMARY)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1);

        Text(isOn ? 'ON' : 'OFF')
          .fontSize(12)
          .fontColor(isOn ? WHITE : TEXT_SECONDARY)
          .fontWeight(FontWeight.Medium)
          .padding({ left: 12, right: 12, top: 4, bottom: 4 })
          .backgroundColor(isOn ? SUCCESS_GREEN : '#E0E0E0')
          .borderRadius(12);
      }
      .width('100%')
      .padding({ left: 4, right: 4 });
    }
    .width('100%')
    .height('100%')
    .padding({ left: 12, right: 12, top: 14, bottom: 12 })
    .backgroundColor(cardBg)
    .borderRadius(16)
    .onClick(() => {
      promptAction.showToast({ message: `${name} 详情（开发中）` });
    });
  }

  @Builder
  AddDeviceCard() {
    Column({ space: 4 }) {
      Text('+')
        .fontSize(30)
        .fontColor('#C0C0C0');
      Text('添加设备')
        .fontSize(14)
        .fontColor(TEXT_HINT);
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor('#FAFAFA')
    .borderRadius(16)
    .border({ width: 1, color: '#E8E8E8', style: BorderStyle.Dashed })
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
    .backgroundColor(WHITE)
    .borderRadius(16)
    .shadow({ radius: 8, color: CARD_SHADOW, offsetY: 2 })
    .onClick(() => {
      this.pageStack.pushPathByName('AiChatPage', undefined);
    });
  }

  // ═══════════ 6. 功能快捷入口（4列 · 圆形图标）═══════════

  @Builder
  FeatureGrid() {
    Column({ space: 0 }) {
      // 四列均匀分布
      Row({ space: 0 }) {
        this.FeatureItem('📱', '设备控制', FEATURE_BG_DEVICE, () => { this.currentTab = 0; });
        this.FeatureItem('🛡️', 'Ctrl4U', FEATURE_BG_CTRL4U, () => this.onGoToCtrl4U());
        this.FeatureItem('👤', '成员管理', FEATURE_BG_MEMBER, () => {
          this.pageStack.pushPathByName('MemberPage', undefined);
        });
        this.FeatureItem('🔔', '消息中心', FEATURE_BG_MESSAGE, () => {
          this.pageStack.pushPathByName('MessageCenterPage', undefined);
        });
      }
      .width('100%');
    }
    .width('100%')
    .padding({ top: 16, bottom: 16 })
    .backgroundColor(WHITE)
    .borderRadius(16)
    .shadow({ radius: 8, color: CARD_SHADOW, offsetY: 2 });
  }

  @Builder
  FeatureItem(icon: string, label: string, bgColor: string, action: () => void) {
    Column({ space: 8 }) {
      // 圆形图标容器 56px × 56px（规范第6节）
      Column() {
        Text(icon)
          .fontSize(24);
      }
      .width(56)
      .height(56)
      .borderRadius(28)
      .backgroundColor(bgColor)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center);

      // 文字标签 14px（规范第6节）
      Text(label)
        .fontSize(14)
        .fontColor(TEXT_PRIMARY);
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => action());
  }

  // ═══════════════ 底部导航栏（64px · #2196F3 选中）══════════════

  @Builder
  BottomTabBar() {
    Row() {
      this.TabItem(0, '📱', '设备');
      this.TabItem(1, '🏠', '首页');
      this.TabItem(2, '👤', '我的');
    }
    .width('100%')
    .height(64)
    .backgroundColor(WHITE)
    .border({ width: { top: 0.5 }, color: TAB_BORDER });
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
        .backgroundColor(WHITE);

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
        .backgroundColor(WHITE)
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
