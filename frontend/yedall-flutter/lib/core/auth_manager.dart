import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'app_config.dart';
import 'secure_storage.dart';

/// Token 生命周期管理器。
///
/// - 存储/读取 Token
/// - 过期前 5 分钟自动刷新
/// - 并发请求只触发一次 refresh（排队等待）
/// - 登录/登出通知 UI 层
class AuthManager extends ChangeNotifier {
  final SecureStorage _storage;
  final http.Client _httpClient;

  Timer? _refreshTimer;
  bool _isRefreshing = false;

  /// refresh 等待队列：当正在刷新时，其他请求等待同一结果
  Completer<String?>? _refreshCompleter;

  /// 当前是否已登录（有有效 Token）
  bool _isLoggedIn = false;
  bool get isLoggedIn => _isLoggedIn;

  String? _userId;
  String? get userId => _userId;

  /// 直接从存储读取当前 access token（不经 isLoggedIn 判断）
  Future<String?> get accessToken => _storage.accessToken;

  AuthManager({
    required SecureStorage storage,
    required http.Client httpClient,
  })  : _storage = storage,
        _httpClient = httpClient;

  // ---- init ---- //

  /// 启动时调用：从存储恢复 Token，有效则启动刷新定时器
  Future<bool> restoreSession() async {
    String? token;
    int? expiryMs;
    try {
      token = await _storage.accessToken;
      expiryMs = await _storage.tokenExpiryMs;
    } catch (e) {
      // flutter_secure_storage 在部分模拟器/真机环境下 Keychain 权限缺失，
      // 抛出 PlatformException(-34018)。此时静默降级到未登录状态。
      debugPrint('restoreSession: secure storage unavailable ($e), treating as logged out');
      return false;
    }

    if (token == null || expiryMs == null) return false;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (now >= expiryMs) {
      // Token 已过期，尝试用 refresh token 刷新
      try {
        await _doRefresh();
      } catch (_) {
        await _storage.clear();
        return false;
      }
    }

    _userId = await _storage.userId;
    _isLoggedIn = true;
    _startRefreshTimer();
    notifyListeners();
    return true;
  }

  // ---- login ---- //

  Future<void> handleLogin({
    required String accessToken,
    required String refreshToken,
    required String userId,
    required int expiresInSeconds,
  }) async {
    // expiresInSeconds 是剩余有效期，计算绝对过期时间戳
    final expiryMs = DateTime.now().millisecondsSinceEpoch +
        (expiresInSeconds * 1000);

    await _storage.saveLogin(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: userId,
      expiryMs: expiryMs,
    );

    _userId = userId;
    _isLoggedIn = true;
    _startRefreshTimer();
    notifyListeners();
  }

  // ---- refresh ---- //

  /// 外部调用刷新（如 401 拦截器）。已在刷新中则等待同一结果。
  Future<String?> refreshAccessToken() async {
    if (_isRefreshing) {
      return _refreshCompleter!.future;
    }
    return _doRefresh();
  }

  Future<String?> _doRefresh() async {
    _isRefreshing = true;
    _refreshCompleter = Completer<String?>();

    try {
      final rt = await _storage.refreshToken;
      if (rt == null) throw Exception('No refresh token');

      final uri = Uri.parse('${AppConfig.authBaseUrl}/api/auth/refresh');
      final res = await _httpClient.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: '{"refresh_token":"$rt"}',
      );

      if (res.statusCode == 200) {
        // 解析新 Token（Postman 已验证的响应结构）
        final body = _parseJson(res.body);
        final newToken = body['data']['token'] as String;
        final newRefreshToken =
            body['data']['refreshToken'] as String? ?? rt;
        final expiresIn = body['data']['expiresIn'] as int? ?? 7200;

        final expiryMs = DateTime.now().millisecondsSinceEpoch +
            (expiresIn * 1000);

        await _storage.saveLogin(
          accessToken: newToken,
          refreshToken: newRefreshToken,
          userId: _userId!,
          expiryMs: expiryMs,
        );

        _startRefreshTimer();
        _refreshCompleter!.complete(newToken);
        return newToken;
      }

      // refresh 失败 → 强制登出
      await _forceLogout();
      _refreshCompleter!.complete(null);
      return null;
    } catch (e) {
      _refreshCompleter!.complete(null);
      return null;
    } finally {
      _isRefreshing = false;
      _refreshCompleter = null;
    }
  }

  // ---- timer ---- //

  void _startRefreshTimer() {
    _refreshTimer?.cancel();

    // 获取当前 Token 过期时间，提前 5 分钟刷新
    _storage.tokenExpiryMs.then((expiryMs) {
      if (expiryMs == null) return;

      final now = DateTime.now().millisecondsSinceEpoch;
      final remainingMs = expiryMs - now;
      // 提前 5 分钟 = 300000ms
      final delayMs = remainingMs - 300000;

      if (delayMs <= 0) {
        // 已经该刷新了，立即刷新
        _doRefresh();
        return;
      }

      _refreshTimer = Timer(Duration(milliseconds: delayMs), _doRefresh);
    });
  }

  // ---- logout ---- //

  Future<void> logout() async {
    try {
      final token = await _storage.accessToken;
      if (token != null) {
        await _httpClient.post(
          Uri.parse('${AppConfig.authBaseUrl}/api/auth/logout'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        );
      }
    } catch (_) {
      // 登出请求失败不影响本地清理
    }
    await _forceLogout();
  }

  Future<void> _forceLogout() async {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _isLoggedIn = false;
    _userId = null;
    await _storage.clear();
    notifyListeners();
  }

  // ---- helpers ---- //

  Map<String, dynamic> _parseJson(String body) {
    return jsonDecode(body) as Map<String, dynamic>;
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }
}
