/**
 * 统一 HTTP 客户端 — 对齐 Flutter `core/api_client.dart`
 *
 * - 自动注入 Authorization: Bearer
 * - 401 时调用 AuthManager.refreshAccessToken() 后重试 1 次
 * - 统一错误处理
 */
import { http } from '@kit.NetworkKit'
import { getAccessToken } from './TokenStorage'
import * as AuthManager from './AuthManager'
import { Config } from './Config'

export class ApiClient {
  /**
   * 发起请求。options.extraData['X-Skip-Auth'] 跳过 Token 注入。
   */
  static async request(
    url: string,
    options: http.HttpRequestOptions = {}
  ): Promise<http.HttpResponse> {
    const skipAuth = options.extraData && options.extraData['X-Skip-Auth'] as boolean
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      ...(options.header as Record<string, string> || {})
    }

    if (skipAuth) {
      delete headers['X-Skip-Auth']
    }

    async function doRequest(skipToken: boolean): Promise<http.HttpResponse> {
      const finalHeaders = { ...headers }
      if (!skipAuth && !skipToken) {
        const token = await getAccessToken()
        if (token) {
          finalHeaders['Authorization'] = `Bearer ${token}`
        }
      }

      const httpRequest = http.createHttp()
      try {
        const res = await httpRequest.request(url, {
          method: options.method || http.RequestMethod.GET,
          header: finalHeaders,
          extraData: options.extraData,
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: options.connectTimeout ?? Config.REQUEST_TIMEOUT,
          readTimeout: options.readTimeout ?? Config.REQUEST_TIMEOUT
        })
        return res
      } finally {
        httpRequest.destroy()
      }
    }

    const res = await doRequest(false)

    if (res.responseCode === 401 && !skipAuth) {
      const newToken = await AuthManager.refreshAccessToken()
      if (newToken) {
        return doRequest(false)
      }
    }

    return res
  }

  // ---- 便捷方法 ---- //

  static async get(url: string, headers?: Record<string, string>): Promise<http.HttpResponse> {
    return ApiClient.request(url, {
      method: http.RequestMethod.GET,
      header: headers
    })
  }

  static async post(url: string, data?: Object, headers?: Record<string, string>): Promise<http.HttpResponse> {
    return ApiClient.request(url, {
      method: http.RequestMethod.POST,
      header: headers || {},
      extraData: data ? JSON.stringify(data) : undefined
    } as http.HttpRequestOptions)
  }

  static async put(url: string, data?: Object, headers?: Record<string, string>): Promise<http.HttpResponse> {
    return ApiClient.request(url, {
      method: http.RequestMethod.PUT,
      header: headers || {},
      extraData: data ? JSON.stringify(data) : undefined
    } as http.HttpRequestOptions)
  }
}
