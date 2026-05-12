/**
 * 设备模型 — 对齐 backend openapi.rs § Device + POST /api/devices schema
 */
class DeviceInfo {
  constructor(data) {
    this.id = data.id || ''
    this.name = data.name || ''
    this.deviceType = data.device_type || data.deviceType || 'unknown'
    this.connectionType = data.connection_type || data.connectionType || null
    this.orgId = data.org_id || data.orgId || null
    this.status = data.status || null
    this.createdAt = data.created_at || data.createdAt || null
  }

  static fromJson(data) {
    return new DeviceInfo(data)
  }

  /**
   * 转为创建设备的请求 body（POST /api/devices）
   */
  toCreateBody() {
    return {
      name: this.name,
      device_type: this.deviceType,
      connection_type: this.connectionType,
      org_id: this.orgId
    }
  }
}

module.exports = { DeviceInfo }
