import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token 安全存储封装。
///
/// Android: EncryptedSharedPreferences
/// iOS/macOS: Keychain
///
/// Fallback：部分 iOS 模拟器（iOS 26.5 beta）Keychain 权限未签名时抛
/// PlatformException(-34018)，此时自动降级到内存存储，功能正常但重启丢失。
class SecureStorage {
  static const Duration _ioTimeout = Duration(seconds: 3);

  static const _accessTokenKey = 'yedall_access_token';
  static const _refreshTokenKey = 'yedall_refresh_token';
  static const _userIdKey = 'yedall_user_id';
  static const _tokenExpiryKey = 'yedall_token_expiry';

  final FlutterSecureStorage _storage;

  /// 内存 fallback（Keychain 不可用时使用）
  final Map<String, String> _memCache = {};
  bool _useMemFallback = false;

  SecureStorage({FlutterSecureStorage? storage, bool? forceMemoryFallback})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ) {
    // 对齐鸿蒙 TokenStorage（Preferences）：iOS 模拟器 Debug 下 Keychain 常卡死/无日志
    if (forceMemoryFallback ?? (kDebugMode && _preferMemoryOnThisPlatform)) {
      _useMemFallback = true;
      debugPrint('SecureStorage: using in-memory store (HarmonyOS Preferences equivalent)');
    }
  }

  /// iOS 模拟器 Debug 默认走内存；Release / 真机仍用 Keychain
  static bool get _preferMemoryOnThisPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  // ---- 内部读写（带 fallback）---- //

  Future<String?> _read(String key) async {
    if (_useMemFallback) return _memCache[key];
    try {
      return await _storage.read(key: key).timeout(
        _ioTimeout,
        onTimeout: () {
          _enableMemFallback('read timeout');
          return _memCache[key];
        },
      );
    } catch (e) {
      debugPrint('SecureStorage: Keychain read failed ($e), switching to memory fallback');
      _useMemFallback = true;
      return _memCache[key];
    }
  }

  Future<void> _write(String key, String value) async {
    if (_useMemFallback) {
      _memCache[key] = value;
      return;
    }
    try {
      await _storage.write(key: key, value: value).timeout(
        _ioTimeout,
        onTimeout: () {
          _enableMemFallback('write timeout');
          _memCache[key] = value;
        },
      );
    } catch (e) {
      debugPrint('SecureStorage: Keychain write failed ($e), switching to memory fallback');
      _useMemFallback = true;
      _memCache[key] = value;
    }
  }

  Future<void> _delete(String key) async {
    _memCache.remove(key);
    if (_useMemFallback) return;
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }

  // ---- access token ---- //

  Future<String?> get accessToken => _read(_accessTokenKey);

  Future<void> setAccessToken(String token) => _write(_accessTokenKey, token);

  // ---- refresh token ---- //

  Future<String?> get refreshToken => _read(_refreshTokenKey);

  Future<void> setRefreshToken(String token) => _write(_refreshTokenKey, token);

  // ---- user id ---- //

  Future<String?> get userId => _read(_userIdKey);

  Future<void> setUserId(String id) => _write(_userIdKey, id);

  // ---- token expiry (Unix ms) ---- //

  Future<int?> get tokenExpiryMs async {
    final v = await _read(_tokenExpiryKey);
    return v != null ? int.tryParse(v) : null;
  }

  Future<void> setTokenExpiryMs(int ms) =>
      _write(_tokenExpiryKey, ms.toString());

  // ---- batch ---- //

  /// 登录成功后批量写入
  Future<void> saveLogin({
    required String accessToken,
    required String refreshToken,
    required String userId,
    required int expiryMs,
  }) async {
    try {
      await Future.wait([
        setAccessToken(accessToken),
        setRefreshToken(refreshToken),
        setUserId(userId),
        setTokenExpiryMs(expiryMs),
      ]).timeout(_ioTimeout);
    } on TimeoutException {
      _enableMemFallback('saveLogin timeout');
      _memCache[_accessTokenKey] = accessToken;
      _memCache[_refreshTokenKey] = refreshToken;
      _memCache[_userIdKey] = userId;
      _memCache[_tokenExpiryKey] = expiryMs.toString();
    }
  }

  void _enableMemFallback(String reason) {
    debugPrint('SecureStorage: $reason, switching to memory fallback');
    _useMemFallback = true;
  }

  /// 登出时清空所有凭据
  Future<void> clear() async {
    _memCache.clear();
    if (_useMemFallback) return;
    try {
      await _storage.deleteAll();
    } catch (_) {}
  }
}
