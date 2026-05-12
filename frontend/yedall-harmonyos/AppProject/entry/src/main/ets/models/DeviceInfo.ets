/**
 * 设备模型 — 对齐 backend openapi.rs § Device + POST /api/devices schema
 */
export class DeviceInfo {
  id: string
  name: string
  deviceType: string
  connectionType: string | null
  orgId: string | null
  status: string | null
  createdAt: string | null

  constructor(data: Record<string, Object>) {
    this.id = (data['id'] as string) || ''
    this.name = (data['name'] as string) || ''
    this.deviceType = (data['device_type'] as string) || (data['deviceType'] as string) || 'unknown'
    this.connectionType = (data['connection_type'] as string) || (data['connectionType'] as string) || null
    this.orgId = (data['org_id'] as string) || (data['orgId'] as string) || null
    this.status = (data['status'] as string) || null
    this.createdAt = (data['created_at'] as string) || (data['createdAt'] as string) || null
  }

  static fromJson(data: Record<string, Object>): DeviceInfo {
    return new DeviceInfo(data)
  }

  /**
   * 转为创建设备的请求 body（POST /api/devices）
   */
  toCreateBody(): Record<string, Object> {
    return {
      name: this.name,
      device_type: this.deviceType,
      connection_type: this.connectionType,
      org_id: this.orgId
    }
  }
}
