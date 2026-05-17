import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth_manager.dart';
import '../../providers/auth_provider.dart';
import '../../theme/glass_theme.dart';
import '../devices/device_list_page.dart';

// ── Design tokens ────────────────────────────────────────────────────────────

abstract final class _Ht {
  static const bg = Color(0xFFF5F6F8);
  static const primaryBlue = Color(0xFF4A90D9);
  static const titleDark = Color(0xFF1A1A1A);
  static const bodyGray = Color(0xFF333333);
  static const secondaryGray = Color(0xFF666666);
  static const hintGray = Color(0xFF999999);
  static const divider = Color(0xFFF0F0F0);
  static const badgeRed = Color(0xFFE53935);
  static const onlineGreen = Color(0xFF4CAF50);
  static const welcomeIconBg = Color(0xFFEBF0FF);
  static const aiIconBg = Color(0xFFF3EEFF);
  static const avatarBg = Color(0xFFF0EEFF);
  static const logoutBg = Color(0xFFFFF5F5);
  static const cardShadow = Color(0x0D000000);
  static const menuShadow = Color(0x30000000);
}

/// 主导航壳：渐变背景 + 玻璃 TopBar + 玻璃 BottomTabBar + 中部 IndexedStack。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  static const _appVersionLabel = 'YeDall v3.0.1 · Flutter';

  int _currentTab = 1;

  bool _showQuickMenu = false;
  bool _menuOpen = false;

  bool _runClipActive = false;
  Timer? _runClipTimer;
  Timer? _menuHideTimer;

  @override
  void dispose() {
    _runClipTimer?.cancel();
    _menuHideTimer?.cancel();
    super.dispose();
  }

  void _openQuickMenu() {
    _menuHideTimer?.cancel();
    setState(() {
      _showQuickMenu = true;
      _menuOpen = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showQuickMenu) return;
      setState(() => _menuOpen = true);
    });
  }

  void _closeQuickMenu() {
    setState(() => _menuOpen = false);
    _menuHideTimer?.cancel();
    _menuHideTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted && !_menuOpen) setState(() => _showQuickMenu = false);
    });
  }

  void _playRunClipOnce() {
    if (_runClipActive) return;
    setState(() => _runClipActive = true);
    _runClipTimer?.cancel();
    _runClipTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _runClipActive = false);
    });
  }

  void _goCtrl4U(BuildContext context) {
    _closeQuickMenu();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ctrl4U 安全控制台（路由开发中）')),
    );
  }

  Future<void> _logout() async {
    _closeQuickMenu();
    final notifier = ref.read(authNotifierProvider);
    await notifier.logout();
    if (!mounted) return;
    context.go('/login');
  }

  String _userName(AuthManager m) {
    final uid = m.userId;
    if (uid == null || uid.isEmpty) return 'YeDall 用户';
    final suffix = uid.length > 12 ? uid.substring(uid.length - 6) : uid;
    return '用户 $suffix';
  }

  String _userIdLine(AuthManager m) {
    final uid = m.userId;
    if (uid == null || uid.isEmpty) return '未登录';
    final take = uid.length >= 8 ? 8 : uid.length;
    return 'ID: ${uid.substring(0, take)}…';
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authManagerProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: GlassGradientBackground(
        child: SafeArea(
          top: false,
          child: Stack(
            children: [
              Column(
                children: [
                  _GlassTopBar(
                    onMenu: _openQuickMenu,
                    onLogoTap: _playRunClipOnce,
                    onBell: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('消息中心开发中')),
                      );
                    },
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _currentTab,
                      children: [
                        const DeviceListPage(embedInHomeShell: true),
                        _HomeDashboard(
                          runClipActive: _runClipActive,
                          onVideoTap: _playRunClipOnce,
                          onSeeAllDevices: () => setState(() => _currentTab = 0),
                          onAddDevice: () => setState(() => _currentTab = 0),
                          onAiTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('AI 对话页开发中')),
                            );
                          },
                          onDeviceControl: () => setState(() => _currentTab = 0),
                          onCtrl4U: () => _goCtrl4U(context),
                          onMembers: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('成员管理开发中')),
                            );
                          },
                          onMessages: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('消息中心开发中')),
                            );
                          },
                        ),
                        _MyProfileTab(
                          userName: _userName(auth),
                          userIdLine: _userIdLine(auth),
                          appVersionLabel: _appVersionLabel,
                          onCtrl4U: () => _goCtrl4U(context),
                          onDevices: () => setState(() => _currentTab = 0),
                          onSettings: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('设置页开发中')),
                            );
                          },
                          onHelp: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('帮助与反馈开发中')),
                            );
                          },
                          onLogout: _logout,
                        ),
                      ],
                    ),
                  ),
                  _GlassBottomTabBar(
                    current: _currentTab,
                    onChanged: (i) => setState(() => _currentTab = i),
                  ),
                ],
              ),
              if (_showQuickMenu) _buildQuickMenuOverlay(context, auth),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickMenuOverlay(BuildContext context, AuthManager auth) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _closeQuickMenu,
            child: Container(color: Colors.black.withValues(alpha: 0.3)),
          ),
        ),
        Positioned(
          left: 12,
          top: 52,
          child: AnimatedOpacity(
            opacity: _menuOpen ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.fastOutSlowIn,
            child: AnimatedScale(
              scale: _menuOpen ? 1 : 0.85,
              duration: const Duration(milliseconds: 180),
              curve: Curves.fastOutSlowIn,
              alignment: Alignment.topLeft,
              child: GlassCard(
                blur: 30,
                opacity: 0.35,
                borderRadius: 16,
                padding: EdgeInsets.zero,
                child: SizedBox(
                  width: 240,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Row(
                          children: [
                            GlassContainer(
                              blur: 10,
                              opacity: 0.2,
                              borderRadius: 20,
                              padding: const EdgeInsets.all(8),
                              child: const Text('👤', style: TextStyle(fontSize: 22)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _userName(auth),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _userIdLine(auth),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.white54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, thickness: 0.5, color: Colors.white12),
                      _GlassMenuRow(
                        icon: '🛡️',
                        label: 'Ctrl4U 安全控制台',
                        danger: false,
                        onTap: () {
                          _closeQuickMenu();
                          Future.delayed(const Duration(milliseconds: 200), () {
                            if (context.mounted) _goCtrl4U(context);
                          });
                        },
                      ),
                      _GlassMenuRow(
                        icon: '👤',
                        label: '我的',
                        danger: false,
                        onTap: () {
                          _closeQuickMenu();
                          Future.delayed(const Duration(milliseconds: 200), () {
                            if (mounted) setState(() => _currentTab = 2);
                          });
                        },
                      ),
                      _GlassMenuRow(
                        icon: '⚙️',
                        label: '设置',
                        danger: false,
                        onTap: () {
                          _closeQuickMenu();
                          Future.delayed(const Duration(milliseconds: 200), () {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('设置页开发中')),
                              );
                            }
                          });
                        },
                      ),
                      const Divider(height: 1, thickness: 0.5, color: Colors.white12, indent: 16, endIndent: 16),
                      _GlassMenuRow(
                        icon: '🚪',
                        label: '退出登录',
                        danger: true,
                        onTap: () {
                          _closeQuickMenu();
                          Future.delayed(const Duration(milliseconds: 250), _logout);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 12),
                        child: Text(
                          _appVersionLabel,
                          style: const TextStyle(fontSize: 10, color: Colors.white38),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── 玻璃 TopBar ─────────────────────────────────────────────────────────────

class _GlassTopBar extends StatelessWidget {
  final VoidCallback onMenu;
  final VoidCallback onLogoTap;
  final VoidCallback onBell;

  const _GlassTopBar({
    required this.onMenu,
    required this.onLogoTap,
    required this.onBell,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 30,
      opacity: 0.25,
      borderRadius: 0,
      borderWidth: 0,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              GlassContainer(
                blur: 10,
                opacity: 0.15,
                borderRadius: 10,
                padding: const EdgeInsets.all(6),
                child: InkWell(
                  onTap: onMenu,
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Center(
                      child: Text('☰', style: TextStyle(fontSize: 18, color: Colors.white)),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onLogoTap,
                child: const Text(
                  'YeDall',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const Spacer(),
              GlassContainer(
                blur: 10,
                opacity: 0.15,
                borderRadius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: InkWell(
                  onTap: onBell,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      const Text('🔔', style: TextStyle(fontSize: 18)),
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          width: 16,
                          height: 16,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '3',
                            style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 玻璃 BottomTabBar ────────────────────────────────────────────────────────

class _GlassBottomTabBar extends StatelessWidget {
  final int current;
  final ValueChanged<int> onChanged;

  const _GlassBottomTabBar({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 30,
      opacity: 0.25,
      borderRadius: 0,
      borderWidth: 0,
      padding: EdgeInsets.zero,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _GlassTabCell(
                emoji: '📱',
                label: '设备',
                selected: current == 0,
                onTap: () => onChanged(0),
              ),
              _GlassTabCell(
                emoji: '🏠',
                label: '首页',
                selected: current == 1,
                onTap: () => onChanged(1),
              ),
              _GlassTabCell(
                emoji: '👤',
                label: '我的',
                selected: current == 2,
                onTap: () => onChanged(2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassTabCell extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GlassTabCell({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? Colors.white.withValues(alpha: 0.2) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 18)),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? Colors.white : Colors.white54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 主页仪表盘 ───────────────────────────────────────────────────────────────

class _HomeDashboard extends StatelessWidget {
  final bool runClipActive;
  final VoidCallback onVideoTap;
  final VoidCallback onSeeAllDevices;
  final VoidCallback onAddDevice;
  final VoidCallback onAiTap;
  final VoidCallback onDeviceControl;
  final VoidCallback onCtrl4U;
  final VoidCallback onMembers;
  final VoidCallback onMessages;

  const _HomeDashboard({
    required this.runClipActive,
    required this.onVideoTap,
    required this.onSeeAllDevices,
    required this.onAddDevice,
    required this.onAiTap,
    required this.onDeviceControl,
    required this.onCtrl4U,
    required this.onMembers,
    required this.onMessages,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        children: [
          const _GlassWelcomeCard(),
          const SizedBox(height: 14),
          _GlassBrandVideoPanel(runClipActive: runClipActive, onTap: onVideoTap),
          const SizedBox(height: 14),
          _GlassQuickDeviceGrid(
            onSeeAll: onSeeAllDevices,
            onAddDevice: onAddDevice,
          ),
          const SizedBox(height: 14),
          _GlassAiPreviewCard(onTap: onAiTap),
          const SizedBox(height: 14),
          _GlassQuickEntryRow(
            onDeviceControl: onDeviceControl,
            onCtrl4U: onCtrl4U,
            onMembers: onMembers,
            onMessages: onMessages,
          ),
        ],
      ),
    );
  }
}

class _GlassWelcomeCard extends StatelessWidget {
  const _GlassWelcomeCard();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: [
          GlassContainer(
            blur: 10,
            opacity: 0.2,
            borderRadius: 14,
            padding: const EdgeInsets.all(10),
            child: const Text('🏠', style: TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'My Home',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 6),
                Row(
                  children: [
                    _MiniStat(emoji: '📱', text: '8 设备'),
                    SizedBox(width: 14),
                    _MiniStat(emoji: '🟢', text: '2 在线'),
                    SizedBox(width: 14),
                    _MiniStat(emoji: '👥', text: '3 成员'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String emoji;
  final String text;

  const _MiniStat({required this.emoji, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(emoji, style: TextStyle(fontSize: emoji == '🟢' ? 8 : 12)),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12, color: Colors.white70)),
      ],
    );
  }
}

class _GlassBrandVideoPanel extends StatelessWidget {
  final bool runClipActive;
  final VoidCallback onTap;

  const _GlassBrandVideoPanel({required this.runClipActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          blur: 15,
          opacity: 0.15,
          borderRadius: 16,
          padding: EdgeInsets.zero,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Material(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      alignment: Alignment.center,
                      color: Colors.black,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            runClipActive ? Icons.movie_creation_outlined : Icons.visibility_outlined,
                            color: Colors.white54,
                            size: 44,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            runClipActive ? 'run.mp4' : 'eye.mp4 · loop',
                            style: const TextStyle(color: Color(0x62FFFFFF), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (runClipActive)
                      Container(
                        alignment: Alignment.center,
                        color: Colors.black54,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.movie_creation_outlined, color: Colors.white70, size: 40),
                            SizedBox(height: 8),
                            Text(
                              '🎬 设备交互动画中…',
                              style: TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            runClipActive ? '🎬 设备交互动画中…' : '💍 环形设备实时状态',
            style: const TextStyle(fontSize: 11, color: Colors.white60),
          ),
        ),
      ],
    );
  }
}

class _GlassQuickDeviceGrid extends StatelessWidget {
  final VoidCallback onSeeAll;
  final VoidCallback onAddDevice;

  const _GlassQuickDeviceGrid({required this.onSeeAll, required this.onAddDevice});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                '快捷控制',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onSeeAll,
                child: const Text(
                  '全部设备 ›',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _GlassDeviceCell(emoji: '💡', name: '智能灯带', isOn: true)),
              const SizedBox(width: 10),
              Expanded(child: _GlassDeviceCell(emoji: '❄️', name: '客厅空调', isOn: false)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _GlassDeviceCell(emoji: '🔌', name: '智能插座', isOn: true)),
              const SizedBox(width: 10),
              Expanded(child: _GlassAddDeviceCell(onTap: onAddDevice)),
            ],
          ),
        ],
      ),
    );
  }
}

class _GlassDeviceCell extends StatelessWidget {
  final String emoji;
  final String name;
  final bool isOn;

  const _GlassDeviceCell({
    required this.emoji,
    required this.name,
    required this.isOn,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 10,
      opacity: isOn ? 0.2 : 0.1,
      borderRadius: 12,
      padding: const EdgeInsets.all(12),
      borderColor: isOn ? Colors.white.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.1),
      child: Column(
        children: [
          GlassContainer(
            blur: 8,
            opacity: isOn ? 0.25 : 0.1,
            borderRadius: 10,
            padding: const EdgeInsets.all(10),
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
              GlassContainer(
                blur: 5,
                opacity: 0.2,
                borderRadius: 4,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  isOn ? 'ON' : 'OFF',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: isOn ? Colors.greenAccent : Colors.white54,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GlassAddDeviceCell extends StatelessWidget {
  final VoidCallback onTap;

  const _GlassAddDeviceCell({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 10,
      opacity: 0.1,
      borderRadius: 12,
      padding: const EdgeInsets.all(12),
      borderColor: Colors.white.withValues(alpha: 0.15),
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            GlassContainer(
              blur: 8,
              opacity: 0.15,
              borderRadius: 10,
              padding: const EdgeInsets.all(10),
              borderColor: Colors.white.withValues(alpha: 0.2),
              child: const Text(
                '+',
                style: TextStyle(fontSize: 28, color: Colors.white54, fontWeight: FontWeight.w300),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '添加设备',
              style: TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassAiPreviewCard extends StatelessWidget {
  final VoidCallback onTap;

  const _GlassAiPreviewCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          GlassContainer(
            blur: 10,
            opacity: 0.2,
            borderRadius: 12,
            padding: const EdgeInsets.all(10),
            child: const Text('🧠', style: TextStyle(fontSize: 24)),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI 智能助手',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '问我任何问题，帮我管理设备…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
          ),
          const Text('→', style: TextStyle(fontSize: 18, color: Colors.white38)),
        ],
      ),
    );
  }
}

class _GlassQuickEntryRow extends StatelessWidget {
  final VoidCallback onDeviceControl;
  final VoidCallback onCtrl4U;
  final VoidCallback onMembers;
  final VoidCallback onMessages;

  const _GlassQuickEntryRow({
    required this.onDeviceControl,
    required this.onCtrl4U,
    required this.onMembers,
    required this.onMessages,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _GlassQuickEntry(emoji: '📱', label: '设备控制', onTap: onDeviceControl)),
        const SizedBox(width: 12),
        Expanded(child: _GlassQuickEntry(emoji: '🛡️', label: 'Ctrl4U', onTap: onCtrl4U)),
        const SizedBox(width: 12),
        Expanded(child: _GlassQuickEntry(emoji: '👥', label: '成员管理', onTap: onMembers)),
        const SizedBox(width: 12),
        Expanded(child: _GlassQuickEntry(emoji: '🔔', label: '消息中心', onTap: onMessages)),
      ],
    );
  }
}

class _GlassQuickEntry extends StatelessWidget {
  final String emoji;
  final String label;
  final VoidCallback onTap;

  const _GlassQuickEntry({required this.emoji, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 15,
      opacity: 0.2,
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      onTap: onTap,
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

// ── 我的页面 ────────────────────────────────────────────────────────────────

class _MyProfileTab extends StatelessWidget {
  final String userName;
  final String userIdLine;
  final String appVersionLabel;
  final VoidCallback onCtrl4U;
  final VoidCallback onDevices;
  final VoidCallback onSettings;
  final VoidCallback onHelp;
  final Future<void> Function() onLogout;

  const _MyProfileTab({
    required this.userName,
    required this.userIdLine,
    required this.appVersionLabel,
    required this.onCtrl4U,
    required this.onDevices,
    required this.onSettings,
    required this.onHelp,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
      child: Column(
        children: [
          // 头像区
          GlassContainer(
            blur: 25,
            opacity: 0.25,
            borderRadius: 24,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                GlassContainer(
                  blur: 15,
                  opacity: 0.25,
                  borderRadius: 40,
                  padding: const EdgeInsets.all(12),
                  child: const Text('👤', style: TextStyle(fontSize: 36)),
                ),
                const SizedBox(height: 14),
                Text(
                  userName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  userIdLine,
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 功能列表
          GlassCard(
            blur: 20,
            opacity: 0.2,
            borderRadius: 16,
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                _GlassProfileRow(icon: '🛡️', label: 'Ctrl4U 安全控制台', onTap: onCtrl4U),
                const Divider(color: Colors.white12, height: 1),
                _GlassProfileRow(icon: '📱', label: '设备管理', onTap: onDevices),
                const Divider(color: Colors.white12, height: 1),
                _GlassProfileRow(icon: '⚙️', label: '设置', onTap: onSettings),
                const Divider(color: Colors.white12, height: 1),
                _GlassProfileRow(icon: '❓', label: '帮助与反馈', onTap: onHelp),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 退出登录
          GlassButton(
            label: '退出登录',
            icon: Icons.logout,
            width: MediaQuery.sizeOf(context).width * 0.85,
            height: 48,
            onPressed: () => onLogout(),
          ),
          const SizedBox(height: 16),
          Text(
            appVersionLabel,
            style: const TextStyle(fontSize: 11, color: Colors.white30),
          ),
        ],
      ),
    );
  }
}

class _GlassProfileRow extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;

  const _GlassProfileRow({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 15, color: Colors.white),
              ),
            ),
            const Text('›', style: TextStyle(fontSize: 18, color: Colors.white38)),
          ],
        ),
      ),
    );
  }
}

// ── 快捷菜单行 ──────────────────────────────────────────────────────────────

class _GlassMenuRow extends StatelessWidget {
  final String icon;
  final String label;
  final bool danger;
  final VoidCallback onTap;

  const _GlassMenuRow({
    required this.icon,
    required this.label,
    required this.danger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 46,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: danger ? Colors.redAccent.shade100 : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
