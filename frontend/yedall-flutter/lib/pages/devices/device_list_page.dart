import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/device.dart';
import '../../providers/device_provider.dart';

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

    return Scaffold(
      backgroundColor:
          widget.embedInHomeShell ? const Color(0xFFF5F6F8) : null,
      appBar: widget.embedInHomeShell
          ? null
          : AppBar(
              title: const Text('我的设备'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.bluetooth_searching),
                  tooltip: '扫描设备（开发中）',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('BLE 扫描（Phase 2 后补）')),
                    );
                  },
                ),
              ],
            ),
      body: devicesAsync.when(
        loading: () => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('正在加载设备列表...'),
            ],
          ),
        ),
        error: (e, _) => _ErrorView(onRetry: _refresh),
        data: (devices) {
          if (devices.isEmpty) {
            return _EmptyView(onScan: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('BLE 扫描（Phase 2 后补）')),
              );
            });
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: devices.length,
              itemBuilder: (context, i) {
                final d = devices[i];
                return _DeviceCard(
                  device: d,
                  onTap: () => _openDetail(d),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// 设备卡片
class _DeviceCard extends StatelessWidget {
  final DeviceInfo device;
  final VoidCallback onTap;

  const _DeviceCard({required this.device, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOnline = device.status == 'online';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.devices, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.name,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      device.deviceType,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isOnline ? Colors.green : Colors.grey,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isOnline ? '在线' : '离线',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isOnline ? Colors.green : Colors.grey,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 空状态
class _EmptyView extends StatelessWidget {
  final VoidCallback onScan;

  const _EmptyView({required this.onScan});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.devices_other, size: 80, color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 24),
          Text('还没有添加设备', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            '点击下方按钮开始添加你的第一个智能设备',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onScan,
            icon: const Icon(Icons.search),
            label: const Text('搜索设备'),
          ),
        ],
      ),
    );
  }
}

/// 错误状态
class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.orange),
          const SizedBox(height: 16),
          const Text('加载失败'),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
