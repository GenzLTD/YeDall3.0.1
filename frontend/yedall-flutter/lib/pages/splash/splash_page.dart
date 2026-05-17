import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../providers/auth_provider.dart';
import '../../theme/glass_theme.dart';

/// 启动页 — Token 恢复 + 自动跳转（对齐鸿蒙 Index.ets restoreSession）。
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  String _status = '正在恢复会话…';
  bool _aborted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restore();
    });
  }

  void _setStatus(String s) {
    _status = s;
    if (mounted) setState(() {});
  }

  void _go(String path, String statusText) {
    _setStatus(statusText);
    if (!mounted) return;
    GoRouter.of(context).go(path);
  }

  Future<void> _restore() async {
    if (_aborted) return;

    final authManager = ref.read(authManagerProvider);

    try {
      final restored = await authManager.restoreSession().timeout(
        AppConfig.restoreSessionTimeout,
        onTimeout: () {
          if (!_aborted) {
            _setStatus('会话恢复超时');
          }
          return false;
        },
      );

      if (!mounted || _aborted) return;

      if (restored) {
        _go('/home', '会话已恢复，进入首页…');
      } else {
        _go('/login', '未登录，进入登录页…');
      }
    } catch (e, st) {
      debugPrint('Splash._restore error: $e\n$st');
      if (!mounted || _aborted) return;
      _go('/login', '恢复异常: $e');
    }
  }

  void _skipToLogin() {
    _aborted = true;
    _go('/login', '已跳过恢复 → 登录页');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: GlassGradientBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo
                  GlassContainer(
                    blur: 30,
                    opacity: 0.3,
                    borderRadius: 28,
                    padding: const EdgeInsets.all(20),
                    child: const Icon(
                      Icons.devices_other,
                      size: 56,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // 标题
                  const Text(
                    'YeDall',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'AI-Native IoT Platform',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.white70,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 48),
                  // 加载动画
                  GlassContainer(
                    blur: 15,
                    opacity: 0.2,
                    borderRadius: 30,
                    padding: const EdgeInsets.all(16),
                    child: const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // 状态文本
                  GlassContainer(
                    blur: 10,
                    opacity: 0.15,
                    borderRadius: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Text(
                      _status,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  // 跳过按钮（调试模式）
                  TextButton(
                    onPressed: _skipToLogin,
                    child: const Text(
                      '跳过 → 登录页',
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
