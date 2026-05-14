/**
 * Token 持久化 — 跨产品线复用。
 *
 * - 使用 `@kit.ArkData` preferences；键名保持稳定以便升级后仍可读本地会话。
 * - 不包含业务模型；仅 access / refresh / userId / 过期时间。
 * - 生产环境可再叠 HUKS 加密（由宿主安全策略决定，本模块保持薄实现）。
 */
import { preferences } from '@kit.ArkData'
import { BusinessError } from '@kit.BasicServicesKit'
import hilog from '@ohos.hilog'

const TAG = 'Kasaya_TokenStorage'
/** 与历史 entry 内实现一致，避免已安装用户丢失本地 Token */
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
  TOKEN_EXPIRY: 'yedall_token_expiry'
}

export interface SaveLoginParams {
  accessToken: string;
  refreshToken: string;
  userId: string;
  expiryMs: number;
}

let store: preferences.Preferences | null = null

async function getStore(): Promise<preferences.Preferences> {
  if (store) {
    return store
  }
  try {
    store = await preferences.getPreferences(getContext(), STORE_NAME)
    return store
  } catch (err) {
    const e = err as BusinessError
    hilog.error(0x0000, TAG, 'Failed to get preferences: %{public}d %{public}s', e.code, e.message)
    throw new Error('Failed to get preferences')
  }
}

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

export async function saveLogin(params: SaveLoginParams): Promise<void> {
  await setAccessToken(params.accessToken)
  await setRefreshToken(params.refreshToken)
  await setUserId(params.userId)
  await setTokenExpiryMs(params.expiryMs)
}

export async function clearAll(): Promise<void> {
  const s = await getStore()
  await s.delete(KEYS.ACCESS_TOKEN)
  await s.delete(KEYS.REFRESH_TOKEN)
  await s.delete(KEYS.USER_ID)
  await s.delete(KEYS.TOKEN_EXPIRY)
  await s.flush()
}
