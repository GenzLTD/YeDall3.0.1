/**
 * API 统一响应模型 — 对齐 Flutter `core/api_response.dart` + backend zervi-common
 *
 * 结构：{ code, message, success, data }
 */
class ApiResponse {
  /**
   * @param {Object} json - JSON 响应体
   * @param {Function} [fromJsonT] - data 字段的解析函数
   */
  constructor(json, fromJsonT) {
    this.code = json.code || 0
    this.message = json.message || ''
    this.success = json.success || false
    this.data = json.data != null && fromJsonT
      ? fromJsonT(json.data)
      : (json.data || null)
  }

  get isSuccess() {
    return this.success && this.code >= 200 && this.code < 300
  }

  toString() {
    return `ApiResponse(code:${this.code}, success:${this.success}, message:${this.message})`
  }
}

module.exports = { ApiResponse }
