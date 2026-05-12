/**
 * 登录响应 — 对齐 backend openapi.rs § LoginResponse
 *
 * 字段 camelCase（与 #[serde(rename_all = "camelCase")] 一致）
 */
class LoginResponse {
  /**
   * @param {Object} data - JSON data 字段
   */
  constructor(data) {
    this.token = data.token || ''
    this.refreshToken = data.refreshToken || ''
    this.expiresIn = data.expiresIn || 7200
    this.userInfo = data.userInfo ? new UserInfo(data.userInfo) : null
  }
}

/**
 * 用户信息（登录响应子对象）— 对齐 openapi.rs § UserInfoResponse
 */
class UserInfo {
  constructor(data) {
    this.id = data.id || ''
    this.name = data.name || ''
    this.phone = data.phone || null
    this.avatar = data.avatar || null
    this.createdAt = data.created_at || null
  }
}

module.exports = { LoginResponse, UserInfo }
