/**
 * Token 安全存储 — 对齐 Flutter `core/secure_storage.dart`
 *
 * 使用 @ohos.data.preferences 持久化。
 * 正式环境建议结合 HUKS 加密存储。
 */
import { preferences } from '@kit.ArkData'
import { BusinessError } from '@kit.BasicServicesKit'
import hilog from '@ohos.hilog'

const TAG = 'YeDall_TokenStorage'
const STORE_NAME = 'yedall_auth_store'

interface StorageKeys {
  ACCESS_TOKEN: string;
  REFRESH_TOKEN: string;
  USER_ID: string;
  TOKEN_EXPIRY: string;
}

const KEYS: StorageKeys = {
  ACCESS_TOKEN: 'yedall_access_token',
  REFRESH_TOKEN: 'yedall_refresh_token',
  USER_ID: 'yedall_user_id',
  TOKEN_EXPIRY: 'yedall_token_expiry' // Unix ms
}

export interface SaveLoginParams {
  accessToken: string;
  refreshToken: string;
  userId: string;
  expiryMs: number;
}

let store: preferences.Preferences | null = null

async function getStore(): Promise<preferences.Preferences> {
  if (store) return store
  try {
    store = await preferences.getPreferences(getContext(), STORE_NAME)
    return store
  } catch (err) {
    const e = err as BusinessError
    hilog.error(0x0000, TAG, 'Failed to get preferences: %{public}d %{public}s', e.code, e.message)
    throw new Error('Failed to get preferences')
  }
}

// ---- Token 读写 ---- //

export async function getAccessToken(): Promise<string | null> {
  const s = await getStore()
  const v = await s.get(KEYS.ACCESS_TOKEN, '')
  return v ? v as string : null
}

export async function setAccessToken(token: string): Promise<void> {
  const s = await getStore()
  await s.put(KEYS.ACCESS_TOKEN, token)
  await s.flush()
}

export async function getRefreshToken(): Promise<string | null> {
  const s = await getStore()
  const v = await s.get(KEYS.REFRESH_TOKEN, '')
  return v ? v as string : null
}

export async function setRefreshToken(token: string): Promise<void> {
  const s = await getStore()
  await s.put(KEYS.REFRESH_TOKEN, token)
  await s.flush()
}

// ---- userId ---- //

export async function getUserId(): Promise<string | null> {
  const s = await getStore()
  const v = await s.get(KEYS.USER_ID, '')
  return v ? v as string : null
}

export async function setUserId(id: string): Promise<void> {
  const s = await getStore()
  await s.put(KEYS.USER_ID, id)
  await s.flush()
}

// ---- token expiry (Unix ms) ---- //

export async function getTokenExpiryMs(): Promise<number | null> {
  const s = await getStore()
  const v = await s.get(KEYS.TOKEN_EXPIRY, 0)
  return v ? Number(v) : null
}

export async function setTokenExpiryMs(ms: number): Promise<void> {
  const s = await getStore()
  await s.put(KEYS.TOKEN_EXPIRY, ms)
  await s.flush()
}

// ---- batch ---- //

export async function saveLogin(params: SaveLoginParams): Promise<void> {
  await setAccessToken(params.accessToken)
  await setRefreshToken(params.refreshToken)
  await setUserId(params.userId)
  await setTokenExpiryMs(params.expiryMs)
}

// ---- clear ---- //

export async function clearAll(): Promise<void> {
  const s = await getStore()
  await s.delete(KEYS.ACCESS_TOKEN)
  await s.delete(KEYS.REFRESH_TOKEN)
  await s.delete(KEYS.USER_ID)
  await s.delete(KEYS.TOKEN_EXPIRY)
  await s.flush()
}
