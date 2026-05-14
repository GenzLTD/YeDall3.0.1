/**
 * Kasaya — HAR 公共出口（跨产品线复用的鉴权与 HTTP 基座）。
 *
 * 职责边界与初始化约定见同目录上级 `README.md`。
 */

export { initKasaya, getKasayaAuthBaseUrl, getKasayaRequestTimeoutMs } from './KasayaBootstrap'

export type { KasayaRuntimeConfig, KasayaInitOptions } from './KasayaBootstrap'

export {
  getAccessToken,
  setAccessToken,
  getRefreshToken,
  setRefreshToken,
  getUserId,
  setUserId,
  getTokenExpiryMs,
  setTokenExpiryMs,
  saveLogin,
  clearAll
} from './TokenStorage'

export type { SaveLoginParams } from './TokenStorage'

export {
  restoreSession,
  handleLogin,
  refreshAccessToken,
  logout,
  getIsLoggedIn,
  getUserIdSync
} from './AuthManager'

export type { LoginParams } from './AuthManager'

export { ApiClient } from './ApiClient'

export { AuthApi } from './AuthApi'

export type { QuickLoginData } from './AuthApi'
