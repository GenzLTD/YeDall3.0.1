import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/api_response.dart';
import '../core/app_config.dart';
import '../models/user.dart';

/// 认证服务 — 对接 iot-auth-service :3001
class AuthService {
  final ApiClient _client;

  AuthService({required ApiClient client}) : _client = client;

  // ---- quick 登录 ---- //

  /// quick 快速登录（开发/测试用）
  ///
  /// 返回 `{ token, refreshToken, expiresIn, userId }`
  Future<Map<String, dynamic>> quickLogin() async {
    final uri = Uri.parse('${AppConfig.authBaseUrl}/api/auth/login');
    final res = await _client.post(
      uri,
      headers: {'X-Skip-Auth': 'true'},
      body: {'type': 'quick'},
    );

    _checkStatus(res);

    final data = _parseData(res);
    return data;
  }

  // ---- 手机验证码登录 ---- //

  /// 发送短信验证码
  Future<void> sendSms(String phone) async {
    final uri = Uri.parse('${AppConfig.authBaseUrl}/api/auth/sms');
    final res = await _client.post(
      uri,
      headers: {'X-Skip-Auth': 'true'},
      body: {'phone': phone},
    );
    _checkStatus(res);
  }

  /// 手机号 + 验证码登录
  Future<Map<String, dynamic>> loginWithSms(
    String phone,
    String code,
  ) async {
    final uri = Uri.parse('${AppConfig.authBaseUrl}/api/auth/login');
    final res = await _client.post(
      uri,
      headers: {'X-Skip-Auth': 'true'},
      body: {'phone': phone, 'code': code, 'type': 'sms'},
    );

    _checkStatus(res);

    final data = _parseData(res);
    return data;
  }

  // ---- 用户信息 ---- //

  /// 获取当前用户信息
  Future<ApiResponse<User>> getUserInfo() async {
    final uri = Uri.parse('${AppConfig.authBaseUrl}/api/user/info');
    final res = await _client.get(uri);

    return parseApiResponse(res, (json) => User.fromJson(json));
  }

  // ---- helpers ---- //

  void _checkStatus(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, '请求失败: ${res.body}');
    }
  }

  Map<String, dynamic> _parseData(http.Response res) {
    final body = _parseJson(res.body);
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw ApiException(500, '响应 data 字段格式异常');
    }
    return data;
  }

  Map<String, dynamic> _parseJson(String body) {
    return jsonDecode(body) as Map<String, dynamic>;
  }
}
