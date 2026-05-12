/// API 统一响应结构 — 与 iot-auth-service error format 对齐。
///
/// 各服务略有差异，根级字段为 [code]、[message]、[success]、[data]。
class ApiResponse<T> {
  final int code;
  final String message;
  final bool success;
  final T? data;

  const ApiResponse({
    required this.code,
    required this.message,
    required this.success,
    this.data,
  });

  bool get isSuccess => success && code >= 200 && code < 300;

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic json)? fromJsonT,
  ) {
    return ApiResponse(
      code: json['code'] as int? ?? 0,
      message: json['message'] as String? ?? '',
      success: json['success'] as bool? ?? false,
      data: json['data'] != null && fromJsonT != null
          ? fromJsonT(json['data'])
          : json['data'] as T?,
    );
  }

  /// 解析无 data 的响应（如 health check）
  factory ApiResponse.empty(Map<String, dynamic> json) {
    return ApiResponse<T>(
      code: json['code'] as int? ?? 0,
      message: json['message'] as String? ?? '',
      success: json['success'] as bool? ?? false,
    );
  }

  @override
  String toString() =>
      'ApiResponse(code: $code, success: $success, message: $message)';
}
