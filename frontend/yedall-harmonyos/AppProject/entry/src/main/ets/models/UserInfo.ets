/**
 * 用户信息 — 对齐 openapi.rs § UserInfoResponse
 */
export class UserInfo {
  id: string
  name: string
  phone: string | null
  avatar: string | null
  createdAt: string | null

  constructor(data: Record<string, Object>) {
    this.id = (data['id'] as string) || ''
    this.name = (data['name'] as string) || ''
    this.phone = (data['phone'] as string) || null
    this.avatar = (data['avatar'] as string) || null
    this.createdAt = (data['created_at'] as string) || null
  }

  static fromJson(data: Record<string, Object>): UserInfo {
    return new UserInfo(data)
  }
}
