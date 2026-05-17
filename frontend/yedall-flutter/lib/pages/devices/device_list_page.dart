import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/device.dart';
import '../../providers/device_provider.dart';
import '../../theme/glass_theme.dart';

/// 设备列表页（参照 HarmonyOS DeviceListContent.ets）
class DeviceListPage extends ConsumerStatefulWidget {
  /// 为 true 时嵌入 [HomePage] 外壳：无独立 AppBar，背景与主导航一致。
  final bool embedInHomeShell;

  const DeviceListPage({super.key, this.embedInHomeShell = false});

  @override
  ConsumerState<DeviceListPage> createState() => _DeviceListPageState();
}

class _DeviceListPageState extends ConsumerState<DeviceListPage> {
  Future<void> _refresh() async {
    ref.invalidate(devicesProvider);
  }

  void _openDetail(DeviceInfo d) {
    context.go('/devices/${d.id}');
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(devicesProvider);

    Widget body;
    if (widget.embedInHomeShell) {
      // 嵌入在 HomePage 内：只显示内容
      body = _buildBody(devicesAsync);
    } else {
      // 独立页面：玻璃渐变背景
      body = GlassGradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              // 玻璃 AppBar
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: buildGlassAppBar(
                  context,
                  '我的设备',
                  actions: [
                    GlassContainer(
                      blur: 10,
                      opacity: 0.15,
                      borderRadius: 10,
                      padding: const EdgeInsets.all(6),
                      child: IconButton(
                        icon: const Icon(Icons.bluetooth_searching, color: Colors.white, size: 22),
                        tooltip: '扫描设备（开发中）',
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('BLE 扫描（Phase 2 后补）')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildBody(devicesAsync)),
            ],
          ),
        ),
      );
    }

    return widget.embedInHomeShell ? body : Scaffold(body: body);
  }

  Widget _buildBody(AsyncValue<List<DeviceInfo>> devicesAsync) {
    return devicesAsync.when(
      loading: () => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('正在加载设备列表...', style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
      error: (e, _) => _GlassErrorView(onRetry: _refresh),
      data: (devices) {
        if (devices.isEmpty) {
          return _GlassEmptyView(onScan: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('BLE 扫描（Phase 2 后补）')),
            );
          });
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          color: Colors.white,
          backgroundColor: Colors.white24,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: devices.length,
            itemBuilder: (context, i) {
              final d = devices[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _GlassDeviceCard(
                  device: d,
                  onTap: () => _openDetail(d),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// 玻璃设备卡片
class _GlassDeviceCard extends StatelessWidget {
  final DeviceInfo device;
  final VoidCallback onTap;

  const _GlassDeviceCard({required this.device, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isOnline = device.status == 'online';

    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          GlassContainer(
            blur: 10,
            opacity: 0.2,
            borderRadius: 14,
            padding: const EdgeInsets.all(12),
            child: Icon(
              _deviceIcon(device.deviceType),
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  device.deviceType,
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isOnline ? Colors.greenAccent : Colors.grey,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isOnline ? '在线' : '离线',
                style: TextStyle(
                  fontSize: 11,
                  color: isOnline ? Colors.greenAccent : Colors.white38,
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: Colors.white30, size: 22),
        ],
      ),
    );
  }

  IconData _deviceIcon(String type) {
    switch (type.toLowerCase()) {
      case 'light':
      case '灯':
        return Icons.lightbulb_outline;
      case 'switch':
      case '开关':
        return Icons.toggle_on_outlined;
      case 'sensor':
      case '传感器':
        return Icons.sensors;
      case 'camera':
      case '摄像头':
        return Icons.videocam_outlined;
      default:
        return Icons.devices;
    }
  }
}

/// 玻璃空状态
class _GlassEmptyView extends StatelessWidget {
  final VoidCallback onScan;

  const _GlassEmptyView({required this.onScan});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassContainer(
              blur: 20,
              opacity: 0.15,
              borderRadius: 28,
              padding: const EdgeInsets.all(20),
              child: const Icon(Icons.devices_other, size: 60, color: Colors.white54),
            ),
            const SizedBox(height: 24),
            const Text(
              '还没有添加设备',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              '点击下方按钮开始添加你的第一个智能设备',
              style: TextStyle(fontSize: 13, color: Colors.white60),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            GlassButton(
              label: '搜索设备',
              icon: Icons.search,
              isActive: true,
              onPressed: onScan,
            ),
          ],
        ),
      ),
    );
  }
}

/// 玻璃错误状态
class _GlassErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _GlassErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassContainer(
              blur: 15,
              opacity: 0.2,
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              borderColor: Colors.orange.withValues(alpha: 0.3),
              child: const Icon(Icons.error_outline, size: 48, color: Colors.orangeAccent),
            ),
            const SizedBox(height: 20),
            const Text('加载失败', style: TextStyle(fontSize: 16, color: Colors.white)),
            const SizedBox(height: 20),
            GlassButton(
              label: '重试',
              icon: Icons.refresh,
              isActive: true,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
