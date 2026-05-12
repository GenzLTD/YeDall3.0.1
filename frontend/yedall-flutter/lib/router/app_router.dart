import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../pages/home/home_page.dart';
import '../pages/login/login_page.dart';
import '../pages/splash/splash_page.dart';
import '../pages/devices/device_list_page.dart';
import '../pages/devices/device_detail_page.dart';
import '../providers/auth_provider.dart';

/// 应用路由配置。
///
/// - `/` → SplashPage（启动恢复）
/// - `/login` → LoginPage
/// - `/home` → HomePage（需登录）
final appRouterProvider = Provider<GoRouter>((ref) {
  final authManager = ref.watch(authManagerProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isLoggedIn = authManager.isLoggedIn;
      final isLoginRoute = state.matchedLocation == '/login';
      final isSplashRoute = state.matchedLocation == '/';

      // splash 页不拦截（它自己判断跳转）
      if (isSplashRoute) return null;

      // 已登录访问登录页 → 跳首页
      if (isLoggedIn && isLoginRoute) return '/home';

      // 未登录访问需要鉴权的页面 → 跳登录页
      if (!isLoggedIn && !isLoginRoute) return '/login';

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: '/devices',
        builder: (context, state) => const DeviceListPage(),
      ),
      GoRoute(
        path: '/devices/:id',
        builder: (context, state) => DeviceDetailPage(
          deviceId: state.pathParameters['id']!,
        ),
      ),
    ],
  );
});
