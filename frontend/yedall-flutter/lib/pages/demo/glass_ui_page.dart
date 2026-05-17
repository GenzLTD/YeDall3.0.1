import 'package:flutter/material.dart';

import '../../theme/glass_theme.dart';

/// Glass UI 示例页 - 展示毛玻璃效果的各种组件
///
/// 使用方法:
/// ```dart
/// Navigator.push(context, MaterialPageRoute(builder: (_) => const GlassUIPage()));
/// ```
class GlassUIPage extends StatelessWidget {
  const GlassUIPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: buildGlassAppBar(context, 'Glass UI 示例'),
      body: GlassGradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                _SectionTitle('Glass Card 毛玻璃卡片'),
                _GlassCardDemo(),
                SizedBox(height: 24),
                _SectionTitle('Glass Button 毛玻璃按钮'),
                _GlassButtonDemo(),
                SizedBox(height: 24),
                _SectionTitle('Glass ListTile 毛玻璃列表项'),
                _GlassListDemo(),
                SizedBox(height: 24),
                _SectionTitle('Glass Bottom Nav 毛玻璃导航栏'),
                _GlassBottomNavDemo(),
                SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const _GlassBottomNavBar(),
    );
  }
}

// ── 示例组件 ───────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GlassCardDemo extends StatelessWidget {
  const _GlassCardDemo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 基础设备卡片
        GlassCard(
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.lightbulb, color: Colors.amber, size: 28),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '智能灯带',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '在线 · 已开启',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const GlassSwitch(value: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 高级设备卡片
        GlassCard(
          blur: 25,
          opacity: 0.18,
          borderRadius: 20,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GlassContainer(
                    blur: 10,
                    opacity: 0.2,
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('🟢', style: TextStyle(fontSize: 10)),
                        SizedBox(width: 4),
                        Text(
                          '在线',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'Ctrl4U Ring',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '骑行安全控制器',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '支持方向灯、喇叭控制、无人机跟拍',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _StatChip(emoji: '📶', value: '星闪'),
                  const SizedBox(width: 12),
                  _StatChip(emoji: '🔋', value: '85%'),
                  const SizedBox(width: 12),
                  _StatChip(emoji: '📡', value: '3m'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final String emoji;
  final String value;

  const _StatChip({required this.emoji, required this.value});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 10,
      opacity: 0.15,
      borderRadius: 8,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 12)),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _GlassButtonDemo extends StatelessWidget {
  const _GlassButtonDemo();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        GlassButton(
          label: '主要按钮',
          icon: Icons.flash_on,
          isActive: true,
          onPressed: () {},
        ),
        GlassButton(
          label: '次要按钮',
          icon: Icons.settings,
          onPressed: () {},
        ),
        GlassButton(
          label: '危险操作',
          icon: Icons.delete,
          onPressed: () {},
        ),
        GlassButton(
          label: '只文字',
          onPressed: () {},
        ),
      ],
    );
  }
}

class _GlassListDemo extends StatelessWidget {
  const _GlassListDemo();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.15,
      borderRadius: 16,
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          _ListItem(
            icon: Icons.wifi,
            title: 'WiFi 设置',
            subtitle: '已连接 Home-WiFi',
            trailing: const Icon(Icons.chevron_right, color: Colors.white54),
          ),
          const Divider(color: Colors.white12, height: 1),
          _ListItem(
            icon: Icons.bluetooth,
            title: '蓝牙设备',
            subtitle: '3 个设备已配对',
            trailing: const Icon(Icons.chevron_right, color: Colors.white54),
          ),
          const Divider(color: Colors.white12, height: 1),
          _ListItem(
            icon: Icons.security,
            title: '安全中心',
            subtitle: '上次扫描: 今天 10:30',
            trailing: const Icon(Icons.chevron_right, color: Colors.white54),
          ),
        ],
      ),
    );
  }
}

class _ListItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  const _ListItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white70, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _GlassBottomNavDemo extends StatelessWidget {
  const _GlassBottomNavDemo();

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: 30,
      opacity: 0.25,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            '毛玻璃底部导航栏预览',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(icon: Icons.home, label: '首页', isActive: true),
              _NavItem(icon: Icons.grid_view, label: '应用'),
              _NavItem(icon: Icons.explore, label: '发现'),
              _NavItem(icon: Icons.person, label: '我的'),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;

  const _NavItem({
    required this.icon,
    required this.label,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {},
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isActive ? Colors.white : Colors.white60,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white60,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassBottomNavBar extends StatelessWidget {
  const _GlassBottomNavBar();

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
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(icon: Icons.home, label: '首页', isActive: true),
              _NavItem(icon: Icons.apps, label: '应用'),
              _NavItem(icon: Icons.explore, label: '发现'),
              _NavItem(icon: Icons.person, label: '我的'),
            ],
          ),
        ),
      ),
    );
  }
}
