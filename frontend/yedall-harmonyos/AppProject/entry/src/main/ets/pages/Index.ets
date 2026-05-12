// Index.ets — 步骤4：恢复 restoreSession + LaunchGate 导航

import hilog from '@ohos.hilog'
import * as AuthManager from '../common/AuthManager'
import { Config } from '../common/Config'
import { LaunchGateBuilder, setLaunchGateNextPage } from '../views/LaunchGate'
import { LoginPageBuilder } from '../views/LoginPage'
import { HomePageBuilder } from '../views/HomePage'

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

    if (sessionOk) {
      this.message = '会话已恢复，进入安全验证...'
      setTimeout(() => {
        setLaunchGateNextPage('HomePage')
        this.pageStack.pushPathByName('LaunchGate', undefined)
      }, 400)
    } else {
      this.message = '需要登录，进入安全验证...'
      setTimeout(() => {
        setLaunchGateNextPage('LoginPage')
        this.pageStack.pushPathByName('LaunchGate', undefined)
      }, 500)
    }
  }

  @Builder
  pageMap(name: string, param: Object) {
    if (name === 'LaunchGate') {
      LaunchGateBuilder(param)
    } else if (name === 'LoginPage') {
      LoginPageBuilder()
    } else if (name === 'HomePage') {
      HomePageBuilder()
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

        Text('Step 4: 运行时测试')
          .fontSize(12)
          .fontColor('#4A90D9')
          .margin({ top: 24 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(Color.White)
    }
    .hideTitleBar(true)
    .hideBackButton(true)
    .navDestination(this.pageMap)
  }
}
