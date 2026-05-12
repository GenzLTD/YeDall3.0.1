import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth_manager.dart';
import '../../providers/auth_provider.dart';
import '../devices/device_list_page.dart';

// ── Design tokens — aligned with HarmonyOS HomePage.ets ─────────────────────

abstract final class _Ht {
  static const bg = Color(0xFFF5F6F8);
  static const white = Color(0xFFFFFFFF);
  static const topBarBorder = Color(0xFFE8E8E8);
  static const tabBorderTop = Color(0xFFE0E0E0);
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

/// 主导航壳：固定 TopBar + BottomTabBar + 中部 IndexedStack（与 HarmonyOS HomePage 一致）。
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
      backgroundColor: _Ht.bg,
      body: SafeArea(
        bottom: false,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                _TopBar(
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
                SafeArea(
                  top: false,
                  child: _BottomTabBar(
                    current: _currentTab,
                    onChanged: (i) => setState(() => _currentTab = i),
                  ),
                ),
              ],
            ),
            if (_showQuickMenu) _buildQuickMenuOverlay(context, auth),
          ],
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
              child: Material(
                elevation: 8,
                shadowColor: _Ht.menuShadow,
                borderRadius: BorderRadius.circular(12),
                color: _Ht.white,
                child: SizedBox(
                  width: 240,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: _Ht.avatarBg,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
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
                                      color: _Ht.bodyGray,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _userIdLine(auth),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _Ht.hintGray,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 0.5, thickness: 0.5, color: _Ht.divider),
                      _QuickMenuRow(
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
                      _QuickMenuRow(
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
                      _QuickMenuRow(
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
                      const Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: _Ht.divider,
                        indent: 16,
                        endIndent: 16,
                      ),
                      _QuickMenuRow(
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
                          style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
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

class _TopBar extends StatelessWidget {
  final VoidCallback onMenu;
  final VoidCallback onLogoTap;
  final VoidCallback onBell;

  const _TopBar({
    required this.onMenu,
    required this.onLogoTap,
    required this.onBell,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: _Ht.white,
        border: Border(
          bottom: BorderSide(color: _Ht.topBarBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onMenu,
              child: const SizedBox(
                width: 36,
                height: 36,
                child: Center(
                  child: Text('☰', style: TextStyle(fontSize: 20, color: Color(0xFF3D3D3D))),
                ),
              ),
            ),
          ),
          const Spacer(),
          InkWell(
            onTap: onLogoTap,
            child: Image.asset(
              'assets/images/alaph.png',
              width: 108,
              height: 30,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Text(
                'YeDall',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _Ht.primaryBlue,
                ),
              ),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: 36,
            height: 36,
            child: InkWell(
              onTap: onBell,
              customBorder: const CircleBorder(),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  const Text('🔔', style: TextStyle(fontSize: 18)),
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _Ht.badgeRed,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '3',
                        style: TextStyle(fontSize: 10, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomTabBar extends StatelessWidget {
  final int current;
  final ValueChanged<int> onChanged;

  const _BottomTabBar({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: _Ht.white,
        border: Border(top: BorderSide(color: _Ht.tabBorderTop, width: 0.5)),
      ),
      child: Row(
        children: [
          _TabCell(
            emoji: '📱',
            label: '设备',
            selected: current == 0,
            onTap: () => onChanged(0),
          ),
          _TabCell(
            emoji: '🏠',
            label: '首页',
            selected: current == 1,
            onTap: () => onChanged(1),
          ),
          _TabCell(
            emoji: '👤',
            label: '我的',
            selected: current == 2,
            onTap: () => onChanged(2),
          ),
        ],
      ),
    );
  }
}

class _TabCell extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabCell({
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
            Opacity(
              opacity: selected ? 1 : 0.6,
              child: Text(emoji, style: const TextStyle(fontSize: 18)),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w500 : FontWeight.normal,
                color: selected ? _Ht.primaryBlue : _Ht.hintGray,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          children: [
            const _WelcomeCard(),
            const SizedBox(height: 14),
            _BrandVideoPanel(runClipActive: runClipActive, onTap: onVideoTap),
            const SizedBox(height: 14),
            _QuickDeviceGrid(
              onSeeAll: onSeeAllDevices,
              onAddDevice: onAddDevice,
            ),
            const SizedBox(height: 14),
            _AiPreviewCard(onTap: onAiTap),
            const SizedBox(height: 14),
            _QuickEntryRow(
              onDeviceControl: onDeviceControl,
              onCtrl4U: onCtrl4U,
              onMembers: onMembers,
              onMessages: onMessages,
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: _Ht.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: _Ht.cardShadow,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: _Ht.welcomeIconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const Text('🏠', style: TextStyle(fontSize: 27)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Home',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _Ht.titleDark,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _miniStat('📱', '8 设备'),
                    const SizedBox(width: 16),
                    _miniStat('🟢', '2 在线'),
                    const SizedBox(width: 16),
                    _miniStat('👥', '3 成员'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _miniStat(String icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(icon, style: TextStyle(fontSize: icon == '🟢' ? 8 : 12)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: _Ht.secondaryGray),
        ),
      ],
    );
  }
}

class _BrandVideoPanel extends StatelessWidget {
  final bool runClipActive;
  final VoidCallback onTap;

  const _BrandVideoPanel({required this.runClipActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Material(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (runClipActive)
                    Container(
                      alignment: Alignment.center,
                      color: Colors.black,
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.movie_creation_outlined, color: Colors.white70, size: 40),
                          SizedBox(height: 8),
                          Text(
                            'run.mp4',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      alignment: Alignment.center,
                      color: Colors.black,
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.visibility_outlined, color: Colors.white54, size: 44),
                          SizedBox(height: 8),
                          Text(
                            'eye.mp4 · loop',
                            style: TextStyle(color: Color(0x62FFFFFF), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            runClipActive ? '🎬 设备交互动画中…' : '💍 环形设备实时状态',
            style: const TextStyle(fontSize: 11, color: _Ht.hintGray),
          ),
        ),
      ],
    );
  }
}

class _QuickDeviceGrid extends StatelessWidget {
  final VoidCallback onSeeAll;
  final VoidCallback onAddDevice;

  const _QuickDeviceGrid({required this.onSeeAll, required this.onAddDevice});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _Ht.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: _Ht.cardShadow, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                '快捷控制',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _Ht.titleDark,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onSeeAll,
                child: const Text(
                  '全部设备 ›',
                  style: TextStyle(fontSize: 12, color: _Ht.primaryBlue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              const gridHeight = 180.0;
              final innerW = constraints.maxWidth;
              final cellW = (innerW - gap) / 2;
              final cellH = (gridHeight - gap) / 2;
              final aspect = cellW / cellH;
              return SizedBox(
                height: gridHeight,
                child: GridView(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: gap,
                    crossAxisSpacing: gap,
                    childAspectRatio: aspect,
                  ),
                  children: [
                    _DeviceGridCell(emoji: '💡', name: '智能灯带', isOn: true),
                    _DeviceGridCell(emoji: '❄️', name: '客厅空调', isOn: false),
                    _DeviceGridCell(emoji: '🔌', name: '智能插座', isOn: true),
                    _AddDeviceCell(onTap: onAddDevice),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DeviceGridCell extends StatelessWidget {
  final String emoji;
  final String name;
  final bool isOn;

  const _DeviceGridCell({
    required this.emoji,
    required this.name,
    required this.isOn,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: isOn ? const Color(0xFFF0F9FF) : const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: const TextStyle(fontSize: 28)),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: _Ht.bodyGray),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isOn ? const Color(0xFFE8F5E9) : const Color(0xFFF0F0F0),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                isOn ? 'ON' : 'OFF',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: isOn ? _Ht.onlineGreen : _Ht.hintGray,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AddDeviceCell extends StatelessWidget {
  final VoidCallback onTap;

  const _AddDeviceCell({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFAFAFA),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE8E8E8)),
          ),
          alignment: Alignment.center,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('+', style: TextStyle(fontSize: 30, color: Color(0xFFC0C0C0))),
              SizedBox(height: 4),
              Text(
                '添加设备',
                style: TextStyle(fontSize: 12, color: _Ht.hintGray),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiPreviewCard extends StatelessWidget {
  final VoidCallback onTap;

  const _AiPreviewCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _Ht.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      shadowColor: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(color: _Ht.cardShadow, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _Ht.aiIconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Text('🧠', style: TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI 智能助手',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _Ht.titleDark,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '问我任何问题，帮你管理设备…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: _Ht.hintGray),
                    ),
                  ],
                ),
              ),
              const Text('→', style: TextStyle(fontSize: 18, color: Color(0xFFBBBBBB))),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickEntryRow extends StatelessWidget {
  final VoidCallback onDeviceControl;
  final VoidCallback onCtrl4U;
  final VoidCallback onMembers;
  final VoidCallback onMessages;

  const _QuickEntryRow({
    required this.onDeviceControl,
    required this.onCtrl4U,
    required this.onMembers,
    required this.onMessages,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _QuickEntry(icon: '📱', label: '设备控制', onTap: onDeviceControl)),
        const SizedBox(width: 12),
        Expanded(child: _QuickEntry(icon: '🛡️', label: 'Ctrl4U', onTap: onCtrl4U)),
        const SizedBox(width: 12),
        Expanded(child: _QuickEntry(icon: '👥', label: '成员管理', onTap: onMembers)),
        const SizedBox(width: 12),
        Expanded(child: _QuickEntry(icon: '🔔', label: '消息中心', onTap: onMessages)),
      ],
    );
  }
}

class _QuickEntry extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;

  const _QuickEntry({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _Ht.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(color: _Ht.cardShadow, blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
            alignment: Alignment.center,
            child: Text(icon, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: _Ht.secondaryGray),
          ),
        ],
      ),
    );
  }
}

class _QuickMenuRow extends StatelessWidget {
  final String icon;
  final String label;
  final bool danger;
  final VoidCallback onTap;

  const _QuickMenuRow({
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
                    color: danger ? _Ht.badgeRed : _Ht.bodyGray,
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
    return ColoredBox(
      color: _Ht.bg,
      child: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: _Ht.white,
              padding: const EdgeInsets.only(top: 32, bottom: 28),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: _Ht.avatarBg,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text('👤', style: TextStyle(fontSize: 40)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    userName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: _Ht.bodyGray,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    userIdLine,
                    style: const TextStyle(fontSize: 12, color: _Ht.hintGray),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              color: _Ht.white,
              child: Column(
                children: [
                  _ProfileRow(icon: '🛡️', label: 'Ctrl4U 安全控制台', onTap: onCtrl4U),
                  _ProfileRow(icon: '📱', label: '设备管理', onTap: onDevices),
                  _ProfileRow(icon: '⚙️', label: '设置', onTap: onSettings),
                  _ProfileRow(icon: '❓', label: '帮助与反馈', onTap: onHelp),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: MediaQuery.sizeOf(context).width * 0.9,
              height: 44,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _Ht.logoutBg,
                  foregroundColor: _Ht.badgeRed,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => onLogout(),
                child: const Text('退出登录', style: TextStyle(fontSize: 14)),
              ),
            ),
            const SizedBox(height: 30),
            Text(
              appVersionLabel,
              style: const TextStyle(fontSize: 11, color: Color(0xFFCCCCCC)),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;

  const _ProfileRow({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 15, color: _Ht.bodyGray),
                ),
              ),
              const Text('›', style: TextStyle(fontSize: 18, color: Color(0xFFCCCCCC))),
            ],
          ),
        ),
      ),
    );
  }
}
