/**
 * Token 生命周期 — 对齐 Flutter `core/auth_manager.dart`。
 *
 * - `restoreSession()` 冷启动恢复
 * - `handleLogin()` 登录成功后写入存储并启动刷新定时器
 * - `refreshAccessToken()` 刷新（单飞 + 队列合并）
 * - 过期前 5 分钟主动刷新
 * - 401 时由 `ApiClient` 触发刷新并重试
 *
 * 登录态 UI 同步：不依赖 `AppStorage`；通过 `initKasaya(..., { onLoggedInChanged })` 由宿主注入。
 */
import { http } from '@kit.NetworkKit'
import hilog from '@ohos.hilog'
import { getKasayaAuthBaseUrl, getKasayaRequestTimeoutMs, notifyKasayaLoggedInChanged } from './KasayaBootstrap'
import * as Storage from './TokenStorage'
import { SaveLoginParams } from './TokenStorage'

const TAG = 'Kasaya_AuthManager'

let refreshTimerId: number | null = null
let isRefreshing: boolean = false
type ResolveFn = (token: string | null) => void
let refreshQueue: ResolveFn[] = []
let isLoggedIn: boolean = false
let currentUserId: string | null = null

export interface LoginParams {
  accessToken: string;
  refreshToken: string;
  userId: string;
  expiresInSeconds: number;
}

interface RefreshData {
  token: string;
  refreshToken?: string;
  expiresIn?: number;
}

interface RefreshResponse {
  data: RefreshData;
}

export async function restoreSession(): Promise<boolean> {
  const token = await Storage.getAccessToken()
  const expiryMs = await Storage.getTokenExpiryMs()

  if (!token || !expiryMs) {
    return false
  }

  const now = Date.now()
  if (now >= expiryMs) {
    try {
      const newToken = await doRefresh()
      if (!newToken) {
        await Storage.clearAll()
        return false
      }
    } catch (_e) {
      await Storage.clearAll()
      return false
    }
  }

  currentUserId = await Storage.getUserId()
  isLoggedIn = true
  notifyKasayaLoggedInChanged(true)
  startRefreshTimer()
  return true
}

export async function handleLogin(params: LoginParams): Promise<void> {
  const expiryMs = Date.now() + (params.expiresInSeconds * 1000)

  const saveParams: SaveLoginParams = {
    accessToken: params.accessToken,
    refreshToken: params.refreshToken,
    userId: params.userId,
    expiryMs: expiryMs
  }
  await Storage.saveLogin(saveParams)

  currentUserId = params.userId
  isLoggedIn = true
  notifyKasayaLoggedInChanged(true)
  startRefreshTimer()
}

export function refreshAccessToken(): Promise<string | null> {
  if (isRefreshing) {
    return new Promise<string | null>((resolve) => {
      refreshQueue.push(resolve)
    })
  }
  return doRefresh()
}

async function doRefresh(): Promise<string | null> {
  isRefreshing = true

  try {
    const rt = await Storage.getRefreshToken()
    if (!rt) {
      throw new Error('No refresh token')
    }

    const httpRequest = http.createHttp()
    const timeout = getKasayaRequestTimeoutMs()
    const resp = await httpRequest.request(
      `${getKasayaAuthBaseUrl()}/api/auth/refresh`,
      {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify({ refresh_token: rt }),
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: timeout,
        readTimeout: timeout
      }
    )
    httpRequest.destroy()

    if (resp.responseCode === 200) {
      const body = JSON.parse(resp.result as string) as RefreshResponse
      const data = body.data
      const newToken: string = data.token
      const newRefreshToken: string = data.refreshToken || rt
      const expiresIn: number = data.expiresIn || 7200

      const expiryMs = Date.now() + (expiresIn * 1000)

      const saveParams: SaveLoginParams = {
        accessToken: newToken,
        refreshToken: newRefreshToken,
        userId: currentUserId!,
        expiryMs: expiryMs
      }
      await Storage.saveLogin(saveParams)

      startRefreshTimer()
      resolveQueue(newToken)
      return newToken
    }

    await forceLogout()
    resolveQueue(null)
    return null
  } catch (e) {
    hilog.error(0x0000, TAG, 'Refresh failed: %{public}s', JSON.stringify(e))
    resolveQueue(null)
    return null
  } finally {
    isRefreshing = false
  }
}

function startRefreshTimer(): void {
  stopRefreshTimer()
  Storage.getTokenExpiryMs().then((expiryMs) => {
    if (!expiryMs) {
      return
    }

    const now = Date.now()
    const remainingMs = expiryMs - now
    const delayMs = remainingMs - 300000

    if (delayMs <= 0) {
      doRefresh()
      return
    }

    refreshTimerId = setTimeout(doRefresh, delayMs)
  })
}

function stopRefreshTimer(): void {
  if (refreshTimerId !== null) {
    clearTimeout(refreshTimerId)
    refreshTimerId = null
  }
}

export async function logout(): Promise<void> {
  try {
    const token = await Storage.getAccessToken()
    if (token) {
      const httpRequest = http.createHttp()
      const timeout = getKasayaRequestTimeoutMs()
      httpRequest.request(
        `${getKasayaAuthBaseUrl()}/api/auth/logout`,
        {
          method: http.RequestMethod.POST,
          header: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${token}`
          },
          connectTimeout: timeout,
          readTimeout: timeout
        }
      )
      httpRequest.destroy()
    }
  } catch (_e) {
    // 登出请求失败不影响本地清理
  }
  await forceLogout()
}

async function forceLogout(): Promise<void> {
  stopRefreshTimer()
  isLoggedIn = false
  currentUserId = null
  notifyKasayaLoggedInChanged(false)
  await Storage.clearAll()
}

function resolveQueue(token: string | null): void {
  const q = refreshQueue
  refreshQueue = []
  q.forEach((resolve) => resolve(token))
}

export function getIsLoggedIn(): boolean {
  return isLoggedIn
}

export function getUserIdSync(): string | null {
  return currentUserId
}
