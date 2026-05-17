import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../pages/home/home_page.dart';
import '../pages/login/login_page.dart';
import '../pages/splash/splash_page.dart';
import '../pages/devices/device_list_page.dart';
import '../pages/devices/device_detail_page.dart';
import '../pages/demo/glass_ui_page.dart';
import '../providers/auth_provider.dart';

/// 应用路由配置。
///
/// - `/` → SplashPage（启动恢复）
/// - `/login` → LoginPage
/// - `/home` → HomePage（需登录）
/// - `/simple-home` → 简单测试页
final appRouterProvider = Provider<GoRouter>((ref) {
  // 在 Provider 构建时捕获 AuthManager；redirect 内禁止 ref.watch（会触发 Riverpod 断言）
  // 登录态变化通过 refreshListenable 通知 GoRouter 重新执行 redirect（对齐鸿蒙 notifyKasayaLoggedInChanged）
  final authManager = ref.watch(authManagerProvider);

  return GoRouter(
    refreshListenable: authManager,
    initialLocation: '/',
    redirect: (context, state) {
      final isLoggedIn = authManager.isLoggedIn;
      final isLoginRoute = state.matchedLocation == '/login';
      final isSplashRoute = state.matchedLocation == '/';
      final isSimpleHomeRoute = state.matchedLocation == '/simple-home';
      final isGlassDemoRoute = state.matchedLocation == '/glass-demo';

      // splash 页和 demo 页不拦截
      if (isSplashRoute) return null;
      if (isGlassDemoRoute) return null;

      // 已登录访问登录页 → 跳首页
      if (isLoggedIn && isLoginRoute) return '/home';

      // 未登录访问需要鉴权的页面 → 跳登录页
      // 注意：/simple-home 是测试路由，未登录时允许访问（用于诊断）
      if (!isLoggedIn && !isLoginRoute && !isSimpleHomeRoute) return '/login';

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
        path: '/simple-home',
        builder: (context, state) => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.home, size: 80, color: Colors.green),
                SizedBox(height: 16),
                Text('✅ 登录成功！', style: TextStyle(fontSize: 24)),
                SizedBox(height: 8),
                Text('这是简单测试首页'),
              ],
            ),
          ),
        ),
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
      GoRoute(
        path: '/glass-demo',
        builder: (context, state) => const GlassUIPage(),
      ),
    ],
  );
});
