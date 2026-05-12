import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/device.dart';
import '../../providers/device_provider.dart';

/// 设备详情与控制页（参照 HarmonyOS DeviceDetailPage.ets）
class DeviceDetailPage extends ConsumerStatefulWidget {
  final String deviceId;

  const DeviceDetailPage({super.key, required this.deviceId});

  @override
  ConsumerState<DeviceDetailPage> createState() => _DeviceDetailPageState();
}

class _DeviceDetailPageState extends ConsumerState<DeviceDetailPage> {
  bool _powerOn = false;
  double _brightness = 80;

  @override
  Widget build(BuildContext context) {
    final deviceAsync = ref.watch(deviceDetailProvider(widget.deviceId));
    final shadowAsync = ref.watch(deviceShadowProvider(widget.deviceId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('设备详情'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新状态',
            onPressed: () => _refreshAll(),
          ),
        ],
      ),
      body: deviceAsync.when(
        loading: () => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('加载中...'),
            ],
          ),
        ),
        error: (e, _) => _ErrorView(onRetry: _refreshAll),
        data: (device) {
          _powerOn = device.status == 'online';
          return RefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _DeviceHeader(device: device),
                const SizedBox(height: 12),
                _StatusCard(device: device),
                const SizedBox(height: 12),
                _ControlPanel(
                  device: device,
                  powerOn: _powerOn,
                  brightness: _brightness,
                  onPowerChanged: _onPowerChanged,
                  onBrightnessChanged: _onBrightnessChanged,
                ),
                if (shadowAsync.hasValue && shadowAsync.value != null) ...[
                  const SizedBox(height: 12),
                  _ShadowCard(shadow: shadowAsync.value!),
                ],
                const SizedBox(height: 12),
                _InfoCard(device: device),
                const SizedBox(height: 32),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _refreshAll() async {
    ref.invalidate(deviceDetailProvider(widget.deviceId));
    ref.invalidate(deviceShadowProvider(widget.deviceId));
  }

  void _onPowerChanged(bool on) {
    setState(() => _powerOn = on);
    _sendCommand(on ? 'turn_on' : 'turn_off');
  }

  void _onBrightnessChanged(double val) {
    setState(() => _brightness = val);
    // 实时上报（可选）
  }

  Future<void> _sendCommand(String command, {Map<String, dynamic>? params}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final service = ref.read(deviceServiceProvider);
      final res = await service.sendCommand(widget.deviceId, command, params: params);
      final data = res.data;
      if (data != null && data.success) {
        messenger.showSnackBar(
          const SnackBar(content: Text('指令发送成功')),
        );
        _refreshAll();
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('指令失败: ${data?.message ?? res.message}')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('网络错误')),
      );
    }
  }
}

/// 设备头部
class _DeviceHeader extends StatelessWidget {
  final DeviceInfo device;

  const _DeviceHeader({required this.device});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                  Text(device.name,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    device.firmwareVersion ?? device.deviceType,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            FilledButton.tonal(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('编辑功能开发中')),
                );
              },
              child: const Text('编辑'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 状态卡片
class _StatusCard extends StatelessWidget {
  final DeviceInfo device;

  const _StatusCard({required this.device});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOnline = device.status == 'online';
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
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
                const SizedBox(width: 8),
                Text(
                  isOnline ? '设备在线' : '设备离线',
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            const Spacer(),
            Text(
              '固件 v${device.firmwareVersion ?? '1.0.0'}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// 控制面板
class _ControlPanel extends StatelessWidget {
  final DeviceInfo device;
  final bool powerOn;
  final double brightness;
  final ValueChanged<bool> onPowerChanged;
  final ValueChanged<double> onBrightnessChanged;

  const _ControlPanel({
    required this.device,
    required this.powerOn,
    required this.brightness,
    required this.onPowerChanged,
    required this.onBrightnessChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = device.deviceType == 'light';
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('设备控制', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('电源开关'),
                Switch(
                  value: powerOn,
                  onChanged: onPowerChanged,
                ),
              ],
            ),
            if (isLight) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('亮度调节'),
                  Text('${brightness.round()}%'),
                ],
              ),
              Slider(
                value: brightness,
                min: 1,
                max: 100,
                divisions: 99,
                label: '${brightness.round()}%',
                onChanged: onBrightnessChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 设备影子卡片
class _ShadowCard extends StatelessWidget {
  final DeviceShadow shadow;

  const _ShadowCard({required this.shadow});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('设备影子', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text('期望状态 (Desired)',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                const JsonEncoder.withIndent('  ').convert(shadow.desired ?? {}),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            Text('上报状态 (Reported)',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                const JsonEncoder.withIndent('  ').convert(shadow.reported ?? {}),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 设备信息卡片
class _InfoCard extends StatelessWidget {
  final DeviceInfo device;

  const _InfoCard({required this.device});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('设备信息', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            _InfoRow(label: '设备 ID', value: device.id),
            _InfoRow(label: '设备类型', value: device.deviceType),
            _InfoRow(label: '固件版本', value: 'v${device.firmwareVersion ?? '1.0.0'}'),
            _InfoRow(label: '最后在线', value: device.lastSeen != null
                ? _formatTime(device.lastSeen!)
                : '从未上线'),
          ],
        ),
      ),
    );
  }

  String _formatTime(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    String pad(n) => n.toString().padLeft(2, '0');
    return '${d.year}-${pad(d.month)}-${pad(d.day)} ${pad(d.hour)}:${pad(d.minute)}';
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const Spacer(),
          Text(value, style: theme.textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w500)),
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
