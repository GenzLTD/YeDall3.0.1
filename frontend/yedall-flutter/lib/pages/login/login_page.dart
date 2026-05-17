import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/app_config.dart';
import '../../providers/auth_provider.dart';
import '../../theme/glass_theme.dart';

/// 登录页 — 对齐 HarmonyOS `views/LoginPage.ets` + `kasaya/AuthApi.ets`。
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  bool _loading = false;
  String? _error;
  String _status = '等待点击登录';

  void _setStatus(String status) {
    _status = status;
    if (mounted) setState(() {});
  }

  /// 对齐鸿蒙 LoginPage 的网络错误文案
  String _formatError(Object e) {
    if (e is TimeoutException) {
      return '网络连接超时，请检查服务器是否运行，或切换网络环境';
    }
    if (e is ApiException) {
      if (e.statusCode == 0) return e.message;
      return e.message;
    }
    if (e is SocketException) {
      return '无法连接到服务器，请检查服务器地址和端口';
    }
    if (e is Error) return e.toString();
    return '登录异常: $e';
  }

  Future<void> _runLogin(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await action().timeout(
        AppConfig.requestTimeout + const Duration(seconds: 8),
        onTimeout: () => throw TimeoutException(
          '登录流程超时（网络或本地存储）。'
          'quick 登录无需预置用户/权限，后端会自动创建访客。',
        ),
      );
      _setStatus('登录成功，跳转首页...');
      if (!mounted) return;
      // ✅ 交给 GoRouter redirect 处理（authManager.notifyListeners() 触发 refreshListenable）
    } on TimeoutException catch (e) {
      _setStatus('超时');
      _error = _formatError(e);
    } catch (e) {
      _setStatus('失败');
      _error = _formatError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _quickLogin() async {
    _setStatus('1. 请求 quick 登录 API…');
    await _runLogin(() async {
      await ref.read(authNotifierProvider).quickLogin();
    });
  }

  /// 鸿蒙「本地模拟登录（无需服务器）」
  Future<void> _mockLogin() async {
    _setStatus('1. 写入本地模拟会话…');
    await _runLogin(() async {
      await ref.read(authNotifierProvider).mockLogin();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: GlassGradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const SizedBox(height: 48),
                // Logo + 标题
                GlassContainer(
                  blur: 30,
                  opacity: 0.3,
                  borderRadius: 28,
                  padding: const EdgeInsets.all(18),
                  child: const Icon(
                    Icons.devices_other,
                    size: 52,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'YeDall',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'AI-Native IoT 管理平台',
                  style: TextStyle(fontSize: 14, color: Colors.white70),
                ),
                const SizedBox(height: 48),

                // 快速登录按钮
                GlassButton(
                  label: '快速登录（开发测试）',
                  icon: Icons.flash_on,
                  width: double.infinity,
                  height: 52,
                  isActive: true,
                  onPressed: _loading ? null : _quickLogin,
                ),
                const SizedBox(height: 14),

                // 本地模拟登录按钮
                GlassContainer(
                  blur: 12,
                  opacity: 0.2,
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  borderColor: Colors.white.withValues(alpha: 0.3),
                  child: InkWell(
                    onTap: _loading ? null : _mockLogin,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('📱', style: TextStyle(fontSize: 20)),
                        const SizedBox(width: 10),
                        const Text(
                          '本地模拟登录（无需服务器）',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                        if (_loading) ...[
                          const SizedBox(width: 12),
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 手机验证码登录（开发中）
                GlassContainer(
                  blur: 10,
                  opacity: 0.15,
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  borderColor: Colors.white.withValues(alpha: 0.2),
                  child: InkWell(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('手机验证码登录（开发中）')),
                      );
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text('📲', style: TextStyle(fontSize: 20)),
                        SizedBox(width: 10),
                        Text(
                          '手机验证码登录',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 错误提示
                if (_error != null) ...[
                  const SizedBox(height: 20),
                  GlassContainer(
                    blur: 10,
                    opacity: 0.2,
                    borderRadius: 10,
                    padding: const EdgeInsets.all(14),
                    borderColor: Colors.red.withValues(alpha: 0.4),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 诊断状态
                const SizedBox(height: 20),
                GlassContainer(
                  blur: 10,
                  opacity: 0.15,
                  borderRadius: 10,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text('🔧', style: TextStyle(fontSize: 14)),
                          SizedBox(width: 8),
                          Text(
                            '诊断状态',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _status,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white60,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),

                // Glass UI 演示入口
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.push('/glass-demo'),
                  child: const Text(
                    '✨ Glass UI 示例',
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                ),

                const SizedBox(height: 24),
                Text(
                  'Auth: ${AppConfig.authBaseUrl}',
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
