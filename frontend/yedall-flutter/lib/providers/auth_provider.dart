import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/auth_manager.dart';
import '../core/secure_storage.dart';
import '../models/user.dart';
import '../services/auth_service.dart';

// ---- 单例 providers ---- //

final secureStorageProvider = Provider<SecureStorage>((ref) => SecureStorage());

final httpClientProvider = Provider<http.Client>((ref) => http.Client());

final authManagerProvider = ChangeNotifierProvider<AuthManager>((ref) {
  final manager = AuthManager(
    storage: ref.watch(secureStorageProvider),
    httpClient: ref.watch(httpClientProvider),
  );
  ref.onDispose(() => manager.dispose());
  return manager;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    httpClient: ref.watch(httpClientProvider),
    authManager: ref.watch(authManagerProvider),
  );
  ref.onDispose(() => client.dispose());
  return client;
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(client: ref.watch(apiClientProvider));
});

// ---- 状态 providers ---- //

/// 当前登录状态
final isLoggedInProvider = Provider<bool>((ref) {
  return ref.watch(authManagerProvider).isLoggedIn;
});

/// 当前用户信息 (async, 需登录后请求)
final currentUserProvider = FutureProvider<User?>((ref) async {
  final isLoggedIn = ref.watch(isLoggedInProvider);
  if (!isLoggedIn) return null;

  final authService = ref.watch(authServiceProvider);
  final res = await authService.getUserInfo();
  return res.data;
});

/// 登录操作
final loginProvider = FutureProvider.family<bool, void>((ref, _) async {
  throw UnimplementedError('使用 loginNotifierProvider');
});

/// 登录通知器（非 provider，通过 ref.read 手动调用）
class AuthNotifier {
  final Ref _ref;

  AuthNotifier(this._ref);

  /// quick 登录
  Future<void> quickLogin() async {
    final authService = _ref.read(authServiceProvider);
    final authManager = _ref.read(authManagerProvider);

    final data = await authService.quickLogin();

    await authManager.handleLogin(
      accessToken: data['token'] as String,
      refreshToken: data['refreshToken'] as String,
      userId: data['userId'] as String? ?? data['id'] as String? ?? '',
      expiresInSeconds: data['expiresIn'] as int? ?? 7200,
    );

    // 刷新 user provider
    _ref.invalidate(currentUserProvider);
  }

  /// 登出
  Future<void> logout() async {
    final authManager = _ref.read(authManagerProvider);
    await authManager.logout();
    _ref.invalidate(currentUserProvider);
  }
}

final authNotifierProvider = Provider<AuthNotifier>((ref) {
  return AuthNotifier(ref);
});
