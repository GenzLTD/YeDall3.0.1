/**
 * 组织信息 — 对齐 backend openapi.rs § OrgResponse
 */
export class OrgInfo {
  id: string
  name: string
  role: string | null
  createdAt: string | null

  constructor(data: Record<string, Object>) {
    this.id = (data['id'] as string) || ''
    this.name = (data['name'] as string) || ''
    this.role = (data['role'] as string) || null
    this.createdAt = (data['created_at'] as string) || null
  }

  static fromJson(data: Record<string, Object>): OrgInfo {
    return new OrgInfo(data)
  }
}
