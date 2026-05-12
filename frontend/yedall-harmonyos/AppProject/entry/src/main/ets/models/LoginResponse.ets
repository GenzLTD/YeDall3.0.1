/**
 * 登录响应 — 对齐 backend openapi.rs § LoginResponse
 *
 * 字段 camelCase（与 #[serde(rename_all = "camelCase")] 一致）
 */
import { UserInfo } from './UserInfo'

export class LoginResponse {
  token: string
  refreshToken: string
  expiresIn: number
  userInfo: UserInfo | null

  constructor(data: Record<string, Object>) {
    this.token = (data['token'] as string) || ''
    this.refreshToken = (data['refreshToken'] as string) || ''
    this.expiresIn = (data['expiresIn'] as number) || 7200
    this.userInfo = data['userInfo']
      ? new UserInfo(data['userInfo'] as Record<string, Object>)
      : null
  }

  static fromJson(data: Record<string, Object>): LoginResponse {
    return new LoginResponse(data)
  }
}
