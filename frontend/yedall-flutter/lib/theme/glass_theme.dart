import 'dart:ui';

import 'package:flutter/material.dart';

/// ── Glass UI Design Tokens ─────────────────────────────────────────────────
abstract final class GlassTokens {
  /// 渐变背景色
  static const gradientColors = [
    Color(0xFF667eea),
    Color(0xFF764ba2),
    Color(0xFFf093fb),
  ];

  /// 光晕装饰色
  static const orbColors = [
    Color(0xFFf093fb),
    Color(0xFF667eea),
    Color(0xFF764ba2),
  ];

  /// 文字色
  static const textLight = Colors.white;
  static const textLight70 = Colors.white70;
  static const textLight60 = Colors.white60;
}

/// ── GlassContainer — 核心毛玻璃容器 ─────────────────────────────────────────

/// 毛玻璃效果包装器，支持 blur、opacity、borderRadius 等参数。
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Color? borderColor;
  final double borderWidth;

  const GlassContainer({
    super.key,
    required this.child,
    this.blur = 20,
    this.opacity = 0.2,
    this.borderRadius = 16,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.borderColor,
    this.borderWidth = 0.5,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: opacity),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: borderColor ?? Colors.white.withValues(alpha: 0.2),
                width: borderWidth,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// ── GlassCard — 毛玻璃卡片 ─────────────────────────────────────────────────

/// 毛玻璃风格卡片，支持点击和自定义圆角。
class GlassCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final double blur;
  final double opacity;

  const GlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 16,
    this.blur = 20,
    this.opacity = 0.15,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: blur,
      opacity: opacity,
      borderRadius: borderRadius,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(borderRadius),
              child: Padding(padding: padding!, child: child),
            )
          : Padding(padding: padding!, child: child),
    );
  }
}

/// ── GlassButton — 毛玻璃按钮 ───────────────────────────────────────────────

/// 毛玻璃风格按钮，支持图标和激活状态。
class GlassButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isActive;
  final double? width;
  final double height;

  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.isActive = false,
    this.width,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      blur: isActive ? 15 : 10,
      opacity: isActive ? 0.3 : 0.2,
      borderRadius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      borderColor: isActive
          ? Colors.white.withValues(alpha: 0.5)
          : Colors.white.withValues(alpha: 0.2),
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: width,
          height: height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ── GlassSwitch — 毛玻璃开关 ───────────────────────────────────────────────

/// 毛玻璃风格开关。
class GlassSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const GlassSwitch({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onChanged != null ? () => onChanged!(!value) : null,
      child: GlassContainer(
        blur: 10,
        opacity: 0.2,
        borderRadius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 44,
          height: 24,
          decoration: BoxDecoration(
            color: value ? Colors.green : Colors.grey,
            borderRadius: BorderRadius.circular(20),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 250),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ── GlassAppBar — 毛玻璃应用栏 ─────────────────────────────────────────────

/// 构建毛玻璃风格 AppBar（返回 PreferredSize 可直接赋值给 Scaffold.appBar）。
PreferredSize buildGlassAppBar(BuildContext context, String title, {List<Widget>? actions}) {
  return PreferredSize(
    preferredSize: const Size.fromHeight(kToolbarHeight),
    child: GlassContainer(
      blur: 30,
      opacity: 0.3,
      borderRadius: 0,
      borderWidth: 0,
      child: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: actions,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              )
            : null,
      ),
    ),
  );
}

/// ── GlassGradientBackground — 渐变背景装饰 ─────────────────────────────────

/// 全局渐变背景 + 动态光晕装饰（用于 Scaffold.body）。
class GlassGradientBackground extends StatelessWidget {
  final Widget child;
  final List<Color>? colors;
  final List<Widget> orbs;

  const GlassGradientBackground({
    super.key,
    required this.child,
    this.colors,
    this.orbs = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors ?? GlassTokens.gradientColors,
        ),
      ),
      child: Stack(
        children: [
          // 默认光晕球
          if (orbs.isEmpty) ...[
            Positioned(
              top: -80,
              right: -80,
              child: _AnimatedOrb(
                color: Colors.pink.withValues(alpha: 0.35),
                size: 280,
              ),
            ),
            Positioned(
              bottom: -60,
              left: -100,
              child: _AnimatedOrb(
                color: Colors.cyan.withValues(alpha: 0.3),
                size: 240,
              ),
            ),
          ] else ...orbs,
          // 内容
          child,
        ],
      ),
    );
  }
}

/// ── 动态光晕球 ─────────────────────────────────────────────────────────────

class _AnimatedOrb extends StatefulWidget {
  final Color color;
  final double size;

  const _AnimatedOrb({required this.color, required this.size});

  @override
  State<_AnimatedOrb> createState() => _AnimatedOrbState();
}

class _AnimatedOrbState extends State<_AnimatedOrb>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 8),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scale = 1.0 + _sin(_controller.value * 2 * 3.14159) * 0.1;
        return Transform.scale(
          scale: scale,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  widget.color,
                  widget.color.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  double _sin(double x) {
    // 简单 sin 近似
    x = x % (2 * 3.14159);
    if (x > 3.14159) x -= 2 * 3.14159;
    return x - (x * x * x) / 6 + (x * x * x * x * x) / 120;
  }
}
