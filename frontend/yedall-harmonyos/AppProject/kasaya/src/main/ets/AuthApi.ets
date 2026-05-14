/**
 * 鉴权 REST 封装 — 与 `iot-auth-service` 公共契约对齐。
 *
 * - 仅包含「未带 access token 或显式跳过鉴权」的登录类路径；避免与 `ApiClient` 默认 Bearer 行为纠缠。
 * - 成功返回结构化数据；失败抛出 `Error(message)` 供 UI 展示。
 */
import { http } from '@kit.NetworkKit'
import hilog from '@ohos.hilog'
import { getKasayaAuthBaseUrl, getKasayaRequestTimeoutMs } from './KasayaBootstrap'

const TAG = 'Kasaya_AuthApi'

/** `POST /api/auth/login` 成功体中的 `data`（YeDall quick 登录） */
export interface QuickLoginData {
  token: string;
  refreshToken: string;
  userId: string;
  expiresIn: number;
}

interface LoginResponseEnvelope {
  data: QuickLoginData;
  message?: string;
}

export class AuthApi {
  /**
   * 开发用 quick 登录：`POST /api/auth/login`，body `{ type: 'quick' }`。
   * 调用方在成功后应执行 `handleLogin(...)` 写入会话。
   */
  static async quickLogin(): Promise<QuickLoginData> {
    const httpRequest = http.createHttp()
    const timeout = getKasayaRequestTimeoutMs()
    try {
      const resp = await httpRequest.request(
        `${getKasayaAuthBaseUrl()}/api/auth/login`,
        {
          method: http.RequestMethod.POST,
          header: { 'Content-Type': 'application/json' },
          extraData: JSON.stringify({ type: 'quick' }),
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: timeout,
          readTimeout: timeout
        }
      )

      const raw = resp.result as string
      let body: LoginResponseEnvelope
      try {
        body = JSON.parse(raw) as LoginResponseEnvelope
      } catch (_parseErr) {
        throw new Error(`登录失败 (${resp.responseCode})`)
      }

      if (resp.responseCode !== 200) {
        const msg = body.message || `登录失败 (${resp.responseCode})`
        throw new Error(msg)
      }

      if (!body.data) {
        throw new Error(body.message || '登录响应无效')
      }

      return body.data
    } catch (e) {
      if (e instanceof Error) {
        throw e
      }
      hilog.warn(0x0000, TAG, 'quickLogin error: %{public}s', JSON.stringify(e))
      throw new Error('登录请求解析失败或服务不可达')
    } finally {
      httpRequest.destroy()
    }
  }
}
