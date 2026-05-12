/**
 * 完整用户信息 — 对齐 Flutter models/user.dart + backend /api/user/info
 */
class User {
  constructor(data) {
    this.id = data.id || ''
    this.nickname = data.nickname || data.name || ''
    this.phone = data.phone || null
    this.avatar = data.avatar || null
    this.email = data.email || null
    this.orgIds = Array.isArray(data.orgIds) ? data.orgIds : null
    this.createdAt = data.createdAt || data.created_at || null
  }

  static fromJson(data) {
    return new User(data)
  }
}

module.exports = { User }
