/**
 * 组织信息 — 对齐 backend openapi.rs § OrgResponse
 */
class OrgInfo {
  constructor(data) {
    this.id = data.id || ''
    this.name = data.name || ''
    this.role = data.role || null
    this.createdAt = data.created_at || null
  }

  static fromJson(data) {
    return new OrgInfo(data)
  }
}

module.exports = { OrgInfo }
