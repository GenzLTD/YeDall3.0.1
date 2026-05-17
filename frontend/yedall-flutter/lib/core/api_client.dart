import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'app_config.dart';
import 'api_response.dart';
import 'auth_manager.dart';

/// 统一 HTTP 客户端。
///
/// - 自动注入 `Authorization: Bearer <token>`
/// - 401 时调用 [AuthManager.refreshAccessToken] 后重试原请求 1 次
/// - 统一错误时抛出 [ApiException]
class ApiClient {
  static const Duration requestTimeout = AppConfig.requestTimeout;

  final http.Client _httpClient;
  final AuthManager _authManager;

  ApiClient({
    required http.Client httpClient,
    required AuthManager authManager,
  })  : _httpClient = httpClient,
        _authManager = authManager;

  // ---- GET ---- //

  Future<http.Response> get(Uri url, {Map<String, String>? headers}) async {
    return _withAuth(
      () async => _httpClient.get(url, headers: await _buildHeaders(headers)),
      () async => _httpClient.get(url, headers: await _buildHeaders(headers)),
    );
  }

  // ---- POST ---- //

  Future<http.Response> post(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    return _withAuth(
      () async => _httpClient.post(
        url,
        headers: await _buildHeaders(headers),
        body: body is String ? body : jsonEncode(body),
      ),
      () async => _httpClient.post(
        url,
        headers: await _buildHeaders(headers),
        body: body is String ? body : jsonEncode(body),
      ),
    );
  }

  // ---- PUT ---- //

  Future<http.Response> put(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    return _withAuth(
      () async => _httpClient.put(
        url,
        headers: await _buildHeaders(headers),
        body: body is String ? body : jsonEncode(body),
      ),
      () async => _httpClient.put(
        url,
        headers: await _buildHeaders(headers),
        body: body is String ? body : jsonEncode(body),
      ),
    );
  }

  // ---- DELETE ---- //

  Future<http.Response> delete(Uri url,
      {Map<String, String>? headers}) async {
    return _withAuth(
      () async =>
          _httpClient.delete(url, headers: await _buildHeaders(headers)),
      () async =>
          _httpClient.delete(url, headers: await _buildHeaders(headers)),
    );
  }

  // ---- internal ---- //

  /// 执行请求，401 时自动刷新 Token 并重试 1 次
  Future<http.Response> _withAuth(
    Future<http.Response> Function() request,
    Future<http.Response> Function() retryRequest,
  ) async {
    final res = await _timed(request);

    if (res.statusCode == 401) {
      final newToken = await _authManager.refreshAccessToken();
      if (newToken != null) {
        return _timed(retryRequest);
      }
    }

    return res;
  }

  Future<http.Response> _timed(Future<http.Response> Function() request) {
    return request().timeout(
      requestTimeout,
      onTimeout: () => throw const ApiException(
        0,
        '请求超时：无法连接后端。请确认 iot-auth-service 已启动，'
        '且已用 flutter run 完整重编（iOS 需允许本地 HTTP）',
      ),
    );
  }

  Future<Map<String, String>> _buildHeaders(
      Map<String, String>? extra) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      ...?extra,
    };

    // 仅对需要鉴权的请求注入 Token
    if (extra?['X-Skip-Auth'] == null) {
      final token = await _authManager.accessToken;
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  void dispose() {
    _httpClient.close();
  }
}

/// API 异常
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// 从 http.Response 解析 ApiResponse
ApiResponse<T> parseApiResponse<T>(
  http.Response response,
  T Function(dynamic json)? fromJsonT,
) {
  final body = jsonDecode(response.body) as Map<String, dynamic>;

  if (response.statusCode >= 200 && response.statusCode < 300) {
    return ApiResponse.fromJson(body, fromJsonT);
  }

  throw ApiException(
    response.statusCode,
    body['message'] as String? ?? '请求失败',
  );
}
