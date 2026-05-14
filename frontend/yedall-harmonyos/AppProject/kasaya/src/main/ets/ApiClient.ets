/**
 * 通用 HTTP 传输层 — 对齐 Flutter `core/api_client.dart`。
 *
 * - 默认注入 `Authorization: Bearer`（读取 `TokenStorage`）
 * - 401 时调用 `refreshAccessToken()` 后重试一次
 * - 不包含业务 JSON 解析；业务层自行处理 `HttpResponse`
 *
 * ArkTS 兼容说明：禁止 index signature / bracket 访问 / object spread / delete / 嵌套函数。
 * 所有 headers 均通过编译期已知 key 的对象字面量构建。
 */

import { http } from '@kit.NetworkKit'
import { getAccessToken } from './TokenStorage'
import * as AuthManager from './AuthManager'
import { getKasayaRequestTimeoutMs } from './KasayaBootstrap'

/** 默认 HTTP 请求头（ArkTS 兼容：显式 interface 替代 Record<string, string>） */
interface DefaultHeaders {
  'Content-Type': string;
  'Authorization': string;
}

export class ApiClient {
  /**
   * 发起请求。
   * 如调用方传入 `options.header`，则原样使用（需自行包含 Content-Type）。
   * 否则使用默认 `{ 'Content-Type': 'application/json' }` 并自动注入 Authorization。
   */
  static async request(
    url: string,
    options: http.HttpRequestOptions = {}
  ): Promise<http.HttpResponse> {
    const timeoutDefault: number = getKasayaRequestTimeoutMs()
    const httpRequest: http.HttpRequest = http.createHttp()

    try {
      const token: string | null = await getAccessToken()
      const authValue: string = token ? 'Bearer ' + token : ''

      const defaultHeaders: DefaultHeaders = {
        'Content-Type': 'application/json',
        'Authorization': authValue
      }

      const headerObj: Object = options.header ? options.header : defaultHeaders

      const res = await httpRequest.request(url, {
        method: options.method ?? http.RequestMethod.GET,
        header: headerObj,
        extraData: options.extraData,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: options.connectTimeout ?? timeoutDefault,
        readTimeout: options.readTimeout ?? timeoutDefault
      })

      if (res.responseCode === 401) {
        const newToken: string | null = await AuthManager.refreshAccessToken()
        if (newToken) {
          const retryAuthValue: string = 'Bearer ' + newToken
          const retryHeaders: DefaultHeaders = {
            'Content-Type': 'application/json',
            'Authorization': retryAuthValue
          }
          return httpRequest.request(url, {
            method: options.method ?? http.RequestMethod.GET,
            header: options.header ? options.header : retryHeaders,
            extraData: options.extraData,
            expectDataType: http.HttpDataType.STRING,
            connectTimeout: options.connectTimeout ?? timeoutDefault,
            readTimeout: options.readTimeout ?? timeoutDefault
          })
        }
      }

      return res
    } finally {
      httpRequest.destroy()
    }
  }

  static async get(url: string, headers?: Object): Promise<http.HttpResponse> {
    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.GET
    }
    if (headers) {
      opts.header = headers
    }
    return ApiClient.request(url, opts)
  }

  static async post(url: string, data?: Object, headers?: Object): Promise<http.HttpResponse> {
    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.POST
    }
    if (headers) {
      opts.header = headers
    }
    if (data) {
      opts.extraData = JSON.stringify(data)
    }
    return ApiClient.request(url, opts)
  }

  static async put(url: string, data?: Object, headers?: Object): Promise<http.HttpResponse> {
    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.PUT
    }
    if (headers) {
      opts.header = headers
    }
    if (data) {
      opts.extraData = JSON.stringify(data)
    }
    return ApiClient.request(url, opts)
  }
}
