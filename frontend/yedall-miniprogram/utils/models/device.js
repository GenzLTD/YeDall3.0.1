/**
 * 设备模型 — 对齐 backend openapi.rs § Device + POST /api/devices schema
 * 三端对齐: Flutter(device.dart) / HarmonyOS(DeviceInfo.ets) / 微信小程序(device.js)
 */
class DeviceInfo {
  constructor(data) {
    // 基础字段
    this.id = data.id || data.device_id || ''
    this.name = data.name || ''
    this.deviceType = data.device_type || data.deviceType || data.type || 'unknown'
    this.connectionType = data.connection_type || data.connectionType || null  // wifi/ble/starflash/hybrid
    this.orgId = data.org_id || data.orgId || null
    this.status = data.status || null

    // 元数据
    this.firmwareVersion = data.firmware_version || data.firmwareVersion || null
    this.createdAt = data.created_at || data.createdAt || null
    this.lastSeen = data.last_seen || data.lastSeen || null

    // 设备影子（DeviceShadow）
    this.shadow = data.shadow || null
  }

  /**
   * 设备影子模型（DeviceShadow）
   * 对齐 Flutter device.dart § DeviceShadow / HarmonyOS DeviceShadow.ets
   */
  getShadow() {
    if (!this.shadow) return null
    return {
      desired: this.shadow.desired || {},   // 期望状态
      reported: this.shadow.reported || {}, // 上报状态
      delta: this.shadow.delta || {},       // 差异（仅 HarmonyOS/小程序需要）
      version: this.shadow.version || 0,   // 版本号
      updatedAt: this.shadow.updated_at || this.shadow.updatedAt || null  // 更新时间
    }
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

  /**
   * 转为设备控制请求 body（POST /api/devices/{device_id}/control）
   * 对齐三端 API: 使用 action 而非 command
   */
  toControlBody(action, params = {}) {
    return {
      action,    // ✅ 三端对齐: action 而非 command
      params     // 可选参数对象
    }
  }
}

module.exports = { DeviceInfo }
