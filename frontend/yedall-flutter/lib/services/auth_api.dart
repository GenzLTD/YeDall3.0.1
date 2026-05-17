import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/app_config.dart';

/// 鉴权 REST — 对齐 HarmonyOS `kasaya/AuthApi.ets`。
///
/// 登录类请求**不经过** [ApiClient]，避免与 Bearer 注入、401 刷新纠缠。
class AuthApi {
  /// `POST /api/auth/login`，body `{ type: 'quick' }`
  static Future<Map<String, dynamic>> quickLogin() async {
    final uri = Uri.parse('${AppConfig.authBaseUrl}/api/auth/login');
    final client = http.Client();

    try {
      final res = await client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'type': 'quick'}),
          )
          .timeout(
            AppConfig.requestTimeout,
            onTimeout: () => throw const ApiException(
              0,
              '网络连接超时，请检查 iot-auth-service 是否已启动',
            ),
          );

      Map<String, dynamic> body;
      try {
        body = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {
        throw ApiException(res.statusCode, '登录失败 (${res.statusCode})');
      }

      if (res.statusCode != 200) {
        throw ApiException(
          res.statusCode,
          body['message'] as String? ?? '登录失败 (${res.statusCode})',
        );
      }

      final data = body['data'];
      if (data is! Map<String, dynamic>) {
        throw ApiException(
          500,
          body['message'] as String? ?? '登录响应无效',
        );
      }

      return data;
    } on SocketException {
      throw ApiException(
        0,
        '无法连接到服务器，请检查地址和端口（Auth: ${AppConfig.authBaseUrl}）',
      );
    } finally {
      client.close();
    }
  }
}
