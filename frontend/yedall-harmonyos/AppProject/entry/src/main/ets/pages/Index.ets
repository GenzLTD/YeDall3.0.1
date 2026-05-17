// Index.ets — 步骤4：恢复 restoreSession + LaunchGate 导航

import hilog from '@ohos.hilog'
import * as AuthManager from 'kasaya'
import { handleLogin, type LoginParams } from 'kasaya'
import { Config } from '../common/Config'
import { LaunchGateBuilder, setLaunchGateNextPage } from '../views/LaunchGate'
import { LoginPageBuilder } from '../views/LoginPage'
import { HomePageBuilder } from '../views/HomePage'
import { Ctrl4UIndexBuilder } from '../views/Ctrl4UIndex'
import { DeviceListPageBuilder } from '../views/DeviceListPage'
import { DeviceDetailPageBuilder } from '../views/DeviceDetailPage'
import { SettingsPageBuilder } from '../views/SettingsPage'
import { AiChatPageBuilder } from '../views/AiChatPage'
import { UserManualBuilder } from '../views/UserManual'
import { MemberPageBuilder } from '../views/MemberPage'
import { MessageCenterPageBuilder } from '../views/MessageCenterPage'
import { HelpFeedbackPageBuilder } from '../views/HelpFeedbackPage'
// 骑行模块
import { RideHomePageBuilder } from '../cycling/views/RideHomePage'
import { FindBikePageBuilder } from '../cycling/views/FindBikePage'
import { ConfirmUnlockPageBuilder } from '../cycling/views/ConfirmUnlockPage'
import { RideTrackingPageBuilder } from '../cycling/views/RideTrackingPage'
import { RideReportPageBuilder } from '../cycling/views/RideReportPage'

const TAG = 'YeDall_Splash'
const RESTORE_TIMEOUT_MS = 8000

@Entry
@Component
struct Index {
  @State message: string = '正在恢复会话...'
  @State loading: boolean = true
  private pageStack: NavPathStack = new NavPathStack()

  async aboutToAppear(): Promise<void> {
    hilog.info(0x0000, TAG, '启动恢复: env=%{public}s', Config.ENV_MODE)

    const sessionOk: boolean = await new Promise<boolean>(async (resolve) => {
      const timer = setTimeout(() => {
        hilog.warn(0x0000, TAG, 'restoreSession 超时(%{public}dms)，跳过恢复', RESTORE_TIMEOUT_MS)
        this.message = '网络连接超时，跳过会话恢复...'
        resolve(false)
      }, RESTORE_TIMEOUT_MS)

      try {
        const ok = await AuthManager.restoreSession()
        clearTimeout(timer)
        resolve(ok)
      } catch (e) {
        clearTimeout(timer)
        hilog.error(0x0000, TAG, 'restoreSession 异常: %{public}s', JSON.stringify(e))
        this.message = '会话恢复异常，进入登录页...'
        resolve(false)
      }
    })

    // 等待 splash 显示一瞬后，根据会话状态导航
    setTimeout(async () => {
      if (sessionOk) {
        this.message = '会话已恢复，进入安全验证...'
        setLaunchGateNextPage('HomePage')
      } else if (Config.isDev) {
        // Dev 模式：自动模拟登录，跳过 LoginPage，直达 HomePage
        this.message = '离线模式，自动进入...'
        try {
          const mockParams: LoginParams = {
            accessToken: 'mock_access_token_dev_' + Date.now(),
            refreshToken: 'mock_refresh_token_dev_' + Date.now(),
            userId: 'dev_user_' + Date.now(),
            expiresInSeconds: 86400
          }
          await handleLogin(mockParams)
          setLaunchGateNextPage('HomePage')
        } catch (e) {
          hilog.warn(0x0000, TAG, 'Mock login failed, fallback: %{public}s', JSON.stringify(e))
          setLaunchGateNextPage('LoginPage')
        }
      } else {
        this.message = '需要登录，进入安全验证...'
        setLaunchGateNextPage('LoginPage')
      }
      this.pageStack.pushPathByName('LaunchGate', undefined)
    }, 600)
  }

  @Builder
  pageMap(name: string, param: Object) {
    if (name === 'LaunchGate') {
      LaunchGateBuilder(param)
    } else if (name === 'LoginPage') {
      LoginPageBuilder()
    } else if (name === 'HomePage') {
      HomePageBuilder()
    } else if (name === 'Ctrl4UIndex') {
      Ctrl4UIndexBuilder()
    } else if (name === 'DeviceListPage') {
      DeviceListPageBuilder()
    } else if (name === 'DeviceDetailPage') {
      DeviceDetailPageBuilder(param)
    } else if (name === 'SettingsPage') {
      SettingsPageBuilder()
    } else if (name === 'AiChatPage') {
      AiChatPageBuilder()
    } else if (name === 'UserManual') {
      UserManualBuilder()
    } else if (name === 'MemberPage') {
      MemberPageBuilder()
    } else if (name === 'MessageCenterPage') {
      MessageCenterPageBuilder()
    } else if (name === 'HelpFeedbackPage') {
      HelpFeedbackPageBuilder()
    } else if (name === 'RideHomePage') {
      RideHomePageBuilder()
    } else if (name === 'FindBikePage') {
      FindBikePageBuilder()
    } else if (name === 'ConfirmUnlockPage') {
      ConfirmUnlockPageBuilder()
    } else if (name === 'RideTrackingPage') {
      RideTrackingPageBuilder()
    } else if (name === 'RideReportPage') {
      RideReportPageBuilder()
    } else {
      Column() {
        Text('404: ' + name)
      }
    }
  }

  build() {
    Navigation(this.pageStack) {
      Column() {
        Image($r('app.media.icon'))
          .width(64)
          .height(64)
          .margin({ bottom: 24 })

        Text('YeDall')
          .fontSize(28)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1a1a2e')

        Text('设备上下文记忆 · AI 主动式智能家居')
          .fontSize(11)
          .fontColor('#8EC8E8')
          .margin({ top: 4 })

        Row({ space: 8 }) {
          if (this.loading) {
            LoadingProgress()
              .width(18)
              .height(18)
              .color('#4A90D9')
          }
          Text(this.message)
            .fontSize(14)
            .fontColor('#999999')
        }
        .margin({ top: 32 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#E8EEF4', 0], ['#F0F4F8', 0.5], ['#E3EAF2', 1]]
      })
    }
    .hideTitleBar(true)
    .navDestination(this.pageMap)
  }
}
