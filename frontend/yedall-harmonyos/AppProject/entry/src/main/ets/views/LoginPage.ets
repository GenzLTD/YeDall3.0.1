// LoginPage.ets — 登录页（对齐 Flutter LoginPage）
import { http } from '@kit.NetworkKit'
import hilog from '@ohos.hilog'
import { promptAction } from '@kit.ArkUI'
import { BusinessError } from '@kit.BasicServicesKit'
import { Config } from '../common/Config'
import * as AuthManager from '../common/AuthManager'
import { LoginParams } from '../common/AuthManager'

const TAG = 'YeDall_Login'

interface LoginData {
  token: string;
  refreshToken: string;
  userId: string;
  expiresIn: number;
}

interface LoginResponse {
  data: LoginData;
  message?: string;
}

@Builder
export function LoginPageBuilder() {
  LoginPage()
}

@Component
export struct LoginPage {
  @State loading: boolean = false
  @State errorText: string = ''
  private pageStack: NavPathStack = new NavPathStack()

  async onQuickLogin(): Promise<void> {
    this.loading = true
    this.errorText = ''

    try {
      const httpRequest = http.createHttp()
      const resp = await httpRequest.request(
        `${Config.AUTH_BASE_URL}/api/auth/login`,
        {
          method: http.RequestMethod.POST,
          header: { 'Content-Type': 'application/json' },
          extraData: JSON.stringify({ type: 'quick' }),
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: Config.REQUEST_TIMEOUT,
          readTimeout: Config.REQUEST_TIMEOUT
        }
      )
      httpRequest.destroy()

      if (resp.responseCode !== 200) {
        const body = JSON.parse(resp.result as string) as LoginResponse
        this.errorText = body.message || '登录失败'
        return
      }

      const body = JSON.parse(resp.result as string) as LoginResponse
      const data = body.data

      const params: LoginParams = {
        accessToken: data.token,
        refreshToken: data.refreshToken,
        userId: data.userId,
        expiresInSeconds: data.expiresIn || 7200
      }
      await AuthManager.handleLogin(params)

      hilog.info(0x0000, TAG, 'Quick login OK -> HomePage')
      this.pageStack.replacePathByName('HomePage', undefined)
    } catch (e) {
      const err = e as BusinessError
      if (err && typeof err === 'object' && (err as BusinessError).code !== undefined) {
        const code = err.code
        if (code === 2300028) {
          this.errorText = '网络连接超时，请检查服务器是否运行，或切换网络环境'
        } else if (code === 2300006) {
          this.errorText = '域名解析失败，请检查网络连接'
        } else if (code === 2300007) {
          this.errorText = '无法连接到服务器，请检查服务器地址和端口'
        } else {
          this.errorText = `网络错误(${code}): ${err.message}`
        }
      } else {
        this.errorText = `网络异常: ${JSON.stringify(e)}`
      }
      hilog.warn(0x0000, TAG, 'Quick login failed: %{public}s', JSON.stringify(e))
    } finally {
      this.loading = false
    }
  }

  // ---- 本地模拟登录（无需服务器） ---- //
  async onMockLogin(): Promise<void> {
    this.loading = true
    this.errorText = ''

    try {
      const mockParams: LoginParams = {
        accessToken: 'mock_access_token_dev_' + Date.now(),
        refreshToken: 'mock_refresh_token_dev_' + Date.now(),
        userId: 'dev_user_' + Date.now(),
        expiresInSeconds: 86400 // 24小时
      }
      await AuthManager.handleLogin(mockParams)

      hilog.info(0x0000, TAG, 'Mock login OK -> HomePage')
      this.pageStack.replacePathByName('HomePage', undefined)
    } catch (e) {
      this.errorText = '模拟登录异常: ' + JSON.stringify(e)
      hilog.error(0x0000, TAG, 'Mock login failed: %{public}s', JSON.stringify(e))
    } finally {
      this.loading = false
    }
  }

  onSmsLogin(): void {
    promptAction.showToast({ message: '手机验证码登录（开发中）' })
  }

  build() {
    NavDestination() {
      Column() {
      // Logo 区域
      Column() {
        Text('YeDall')
          .fontSize(32)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1a1a2e')

        Text('AI-Native IoT 管理平台')
          .fontSize(14)
          .fontColor('#888888')
          .margin({ top: 8 })
      }
      .margin({ bottom: 60 })

      // 按钮
      Button('快速登录（开发测试）')
        .width('80%')
        .height(44)
        .fontSize(16)
        .backgroundColor('#534AB7')
        .borderRadius(8)
        .enabled(!this.loading)
        .onClick(() => this.onQuickLogin())

      Button('📱 本地模拟登录（无需服务器）')
        .width('80%')
        .height(44)
        .fontSize(16)
        .backgroundColor('#E8F5E9')
        .fontColor('#2E7D32')
        .borderRadius(8)
        .margin({ top: 16 })
        .enabled(!this.loading)
        .onClick(() => this.onMockLogin())

      Button('手机验证码登录')
        .width('80%')
        .height(44)
        .fontSize(16)
        .backgroundColor(Color.Transparent)
        .fontColor('#534AB7')
        .border({ width: 1, color: '#534AB7' })
        .borderRadius(8)
        .margin({ top: 16 })
        .enabled(!this.loading)
        .onClick(() => this.onSmsLogin())

      // 错误提示
      if (this.errorText) {
        Row() {
          Text(this.errorText)
            .fontSize(13)
            .fontColor('#A32D2D')
        }
        .width('80%')
        .backgroundColor('#FCEBEB')
        .borderRadius(8)
        .padding(12)
        .margin({ top: 32 })
      }

      // 环境信息
      Text(`Auth: ${Config.AUTH_BASE_URL}`)
        .fontSize(12)
        .fontColor('#cccccc')
        .margin({ top: 48 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(Color.White)
    }
    .onReady((context: NavDestinationContext) => {
      this.pageStack = context.pathStack
    })
  }
}
