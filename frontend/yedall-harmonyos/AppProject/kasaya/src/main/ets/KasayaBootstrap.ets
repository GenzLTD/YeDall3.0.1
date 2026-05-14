/**
 * Kasaya 运行时配置 — 由宿主应用（entry）在最早生命周期内注入。
 *
 * 设计目的：Kasaya HAR 不依赖各 App 的 `Config.ets`，避免 HAR → entry 反向依赖；
 * 各产品线在 `EntryAbility.onCreate` 中把与鉴权相关的基地址与超时传入即可。
 */

let authBaseUrl: string = ''
let requestTimeoutMs: number = 15000
let onLoggedInChanged: ((loggedIn: boolean) => void) | undefined = undefined

/** 调用 `initKasaya` 时传入的鉴权服务基地址与 HTTP 默认超时 */
export interface KasayaRuntimeConfig {
  /** 例如 `http://127.0.0.1:3001`，无尾部斜杠 */
  authBaseUrl: string
  /** `http.createHttp` 的 connect/read 超时（毫秒），与 Flutter `ApiClient` 对齐 */
  requestTimeoutMs: number
}

/**
 * 可选钩子：Kasaya 不引用 `@kit.ArkUI` / `AppStorage`，登录态同步由宿主实现。
 */
export interface KasayaInitOptions {
  /** 典型实现：`(v) => { AppStorage.setOrCreate('isLoggedIn', v) }` */
  onLoggedInChanged?: (loggedIn: boolean) => void
}

/**
 * 必须在任何 Kasaya API（含 `restoreSession`）之前调用一次，建议在 `EntryAbility.onCreate`。
 */
export function initKasaya(config: KasayaRuntimeConfig, options?: KasayaInitOptions): void {
  authBaseUrl = config.authBaseUrl.replace(/\/$/, '')
  requestTimeoutMs = config.requestTimeoutMs > 0 ? config.requestTimeoutMs : 15000
  onLoggedInChanged = options?.onLoggedInChanged
}

export function getKasayaAuthBaseUrl(): string {
  if (!authBaseUrl) {
    throw new Error('Kasaya: initKasaya() must run before auth/network calls (e.g. in EntryAbility.onCreate).')
  }
  return authBaseUrl
}

export function getKasayaRequestTimeoutMs(): number {
  return requestTimeoutMs
}

export function notifyKasayaLoggedInChanged(loggedIn: boolean): void {
  onLoggedInChanged?.(loggedIn)
}
