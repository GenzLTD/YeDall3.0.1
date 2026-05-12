/**
 * API 统一响应模型 — 对齐 Flutter core/api_response.dart + backend zervi-common
 *
 * 结构：{ code, message, success, data }
 */
export class ApiResponse<T> {
  code: number
  message: string
  success: boolean
  data: T | null

  constructor(json: Record<string, Object>, fromJsonT?: (data: Object) => T) {
    this.code = (json['code'] as number) || 0
    this.message = (json['message'] as string) || ''
    this.success = (json['success'] as boolean) || false

    if (json['data'] != null && fromJsonT) {
      this.data = fromJsonT(json['data'] as Object)
    } else {
      this.data = (json['data'] as T) || null
    }
  }

  get isSuccess(): boolean {
    return this.success && this.code >= 200 && this.code < 300
  }

  toString(): string {
    return `ApiResponse(code:${this.code}, success:${this.success}, message:${this.message})`
  }
}
