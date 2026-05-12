import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token 安全存储封装。
///
/// Android: EncryptedSharedPreferences
/// iOS/macOS: Keychain
class SecureStorage {
  static const _accessTokenKey = 'yedall_access_token';
  static const _refreshTokenKey = 'yedall_refresh_token';
  static const _userIdKey = 'yedall_user_id';
  static const _tokenExpiryKey = 'yedall_token_expiry';

  final FlutterSecureStorage _storage;

  SecureStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  // ---- access token ---- //

  Future<String?> get accessToken => _storage.read(key: _accessTokenKey);

  Future<void> setAccessToken(String token) =>
      _storage.write(key: _accessTokenKey, value: token);

  // ---- refresh token ---- //

  Future<String?> get refreshToken => _storage.read(key: _refreshTokenKey);

  Future<void> setRefreshToken(String token) =>
      _storage.write(key: _refreshTokenKey, value: token);

  // ---- user id ---- //

  Future<String?> get userId => _storage.read(key: _userIdKey);

  Future<void> setUserId(String id) =>
      _storage.write(key: _userIdKey, value: id);

  // ---- token expiry (Unix ms) ---- //

  Future<int?> get tokenExpiryMs async {
    final v = await _storage.read(key: _tokenExpiryKey);
    return v != null ? int.tryParse(v) : null;
  }

  Future<void> setTokenExpiryMs(int ms) =>
      _storage.write(key: _tokenExpiryKey, value: ms.toString());

  // ---- batch ---- //

  /// 登录成功后批量写入
  Future<void> saveLogin({
    required String accessToken,
    required String refreshToken,
    required String userId,
    required int expiryMs,
  }) async {
    await Future.wait([
      setAccessToken(accessToken),
      setRefreshToken(refreshToken),
      setUserId(userId),
      setTokenExpiryMs(expiryMs),
    ]);
  }

  /// 登出时清空所有凭据
  Future<void> clear() async {
    await _storage.deleteAll();
  }
}
