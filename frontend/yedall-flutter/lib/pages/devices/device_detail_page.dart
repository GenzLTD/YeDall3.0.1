import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/device.dart';
import '../../providers/device_provider.dart';
import '../../theme/glass_theme.dart';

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
      extendBodyBehindAppBar: true,
      body: GlassGradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              // 玻璃 AppBar
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: buildGlassAppBar(
                  context,
                  '设备详情',
                  actions: [
                    GlassContainer(
                      blur: 10,
                      opacity: 0.15,
                      borderRadius: 10,
                      padding: const EdgeInsets.all(6),
                      child: IconButton(
                        icon: const Icon(Icons.refresh, color: Colors.white, size: 22),
                        tooltip: '刷新状态',
                        onPressed: _refreshAll,
                      ),
                    ),
                  ],
                ),
              ),
              // 内容
              Expanded(
                child: deviceAsync.when(
                  loading: () => const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 16),
                        Text('加载中...', style: TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                  error: (e, _) => _GlassErrorView(onRetry: _refreshAll),
                  data: (device) {
                    _powerOn = device.status == 'online';
                    return _buildDetailContent(device, shadowAsync);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailContent(DeviceInfo device, AsyncValue<DeviceShadow> shadowAsync) {
    return RefreshIndicator(
      onRefresh: _refreshAll,
      color: Colors.white,
      backgroundColor: Colors.white24,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _GlassDeviceHeader(device: device),
          const SizedBox(height: 12),
          _GlassStatusCard(device: device),
          const SizedBox(height: 12),
          _GlassControlPanel(
            device: device,
            powerOn: _powerOn,
            brightness: _brightness,
            onPowerChanged: _onPowerChanged,
            onBrightnessChanged: _onBrightnessChanged,
          ),
          if (shadowAsync.hasValue && shadowAsync.value != null) ...[
            const SizedBox(height: 12),
            _GlassShadowCard(shadow: shadowAsync.value!),
          ],
          const SizedBox(height: 12),
          _GlassInfoCard(device: device),
        ],
      ),
    );
  }

  Future<void> _refreshAll() async {
    ref.invalidate(deviceDetailProvider(widget.deviceId));
    ref.invalidate(deviceShadowProvider(widget.deviceId));
  }

  void _onPowerChanged(bool on) {
    setState(() => _powerOn = on);
    _sendCommand(on ? 'turn_on' : 'turn_off', action: 'set_power');
  }

  void _onBrightnessChanged(double val) {
    setState(() => _brightness = val);
  }

  Future<void> _sendCommand(String command, {required String action, Map<String, dynamic>? params}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final service = ref.read(deviceServiceProvider);
      final res = await service.sendCommand(
        widget.deviceId,
        action,
        params: {
          'command': command,
          if (params != null) ...params,
        },
      );
      final data = res.data;
      if (data != null && data.success) {
        messenger.showSnackBar(
          const SnackBar(content: Text('指令发送成功'), backgroundColor: Colors.green),
        );
        _refreshAll();
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('指令失败: ${data?.message ?? res.message}')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('网络错误: $e')),
      );
    }
  }
}

/// 玻璃设备头部
class _GlassDeviceHeader extends StatelessWidget {
  final DeviceInfo device;

  const _GlassDeviceHeader({required this.device});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          GlassContainer(
            blur: 12,
            opacity: 0.2,
            borderRadius: 14,
            padding: const EdgeInsets.all(12),
            child: Icon(_deviceIcon(device.deviceType), color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  device.firmwareVersion ?? device.deviceType,
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
          ),
          GlassContainer(
            blur: 10,
            opacity: 0.15,
            borderRadius: 10,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: const Text(
              '编辑',
              style: TextStyle(fontSize: 13, color: Colors.white70),
            ),
          ),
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

/// 玻璃状态卡片
class _GlassStatusCard extends StatelessWidget {
  final DeviceInfo device;

  const _GlassStatusCard({required this.device});

  @override
  Widget build(BuildContext context) {
    final isOnline = device.status == 'online';
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 16,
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
                  color: isOnline ? Colors.greenAccent : Colors.grey,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isOnline ? '设备在线' : '设备离线',
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            ],
          ),
          const Spacer(),
          Text(
            '固件 v${device.firmwareVersion ?? '1.0.0'}',
            style: const TextStyle(fontSize: 12, color: Colors.white54),
          ),
        ],
      ),
    );
  }
}

/// 玻璃控制面板
class _GlassControlPanel extends StatelessWidget {
  final DeviceInfo device;
  final bool powerOn;
  final double brightness;
  final ValueChanged<bool> onPowerChanged;
  final ValueChanged<double> onBrightnessChanged;

  const _GlassControlPanel({
    required this.device,
    required this.powerOn,
    required this.brightness,
    required this.onPowerChanged,
    required this.onBrightnessChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = device.deviceType == 'light';
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '设备控制',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          // 电源开关
          GlassContainer(
            blur: 10,
            opacity: 0.15,
            borderRadius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Text(
                  powerOn ? '🔆' : '💡',
                  style: const TextStyle(fontSize: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    '电源开关',
                    style: TextStyle(fontSize: 14, color: Colors.white),
                  ),
                ),
                GlassSwitch(
                  value: powerOn,
                  onChanged: onPowerChanged,
                ),
              ],
            ),
          ),
          // 亮度调节（仅灯具）
          if (isLight) ...[
            const SizedBox(height: 14),
            GlassContainer(
              blur: 10,
              opacity: 0.15,
              borderRadius: 12,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text('☀️', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          '亮度调节',
                          style: TextStyle(fontSize: 14, color: Colors.white),
                        ),
                      ),
                      Text(
                        '${brightness.round()}%',
                        style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: Colors.amber.shade300,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                      overlayColor: Colors.amber.withValues(alpha: 0.2),
                    ),
                    child: Slider(
                      value: brightness,
                      min: 1,
                      max: 100,
                      divisions: 99,
                      onChanged: onBrightnessChanged,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 玻璃设备影子卡片
class _GlassShadowCard extends StatelessWidget {
  final DeviceShadow shadow;

  const _GlassShadowCard({required this.shadow});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '设备影子',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 12),
          _JsonBlock(label: 'Desired', data: shadow.desired ?? {}),
          const SizedBox(height: 10),
          _JsonBlock(label: 'Reported', data: shadow.reported ?? {}),
        ],
      ),
    );
  }
}

class _JsonBlock extends StatelessWidget {
  final String label;
  final Map<String, dynamic> data;

  const _JsonBlock({required this.label, required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.white54),
        ),
        const SizedBox(height: 6),
        GlassContainer(
          blur: 8,
          opacity: 0.15,
          borderRadius: 10,
          padding: const EdgeInsets.all(12),
          child: Text(
            const JsonEncoder.withIndent('  ').convert(data),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white70),
          ),
        ),
      ],
    );
  }
}

/// 玻璃设备信息卡片
class _GlassInfoCard extends StatelessWidget {
  final DeviceInfo device;

  const _GlassInfoCard({required this.device});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      blur: 20,
      opacity: 0.2,
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '设备信息',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 12),
          _GlassInfoRow(label: '设备 ID', value: device.id ?? ''),
          _GlassInfoRow(label: '设备类型', value: device.deviceType),
          _GlassInfoRow(label: '固件版本', value: 'v${device.firmwareVersion ?? '1.0.0'}'),
          _GlassInfoRow(
            label: '最后在线',
            value: device.lastSeen != null ? _formatTime(device.lastSeen!) : '从未上线',
          ),
        ],
      ),
    );
  }

  String _formatTime(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    String pad(n) => n.toString().padLeft(2, '0');
    return '${d.year}-${pad(d.month)}-${pad(d.day)} ${pad(d.hour)}:${pad(d.minute)}';
  }
}

class _GlassInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _GlassInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: Colors.white54)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w500),
          ),
        ],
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
          GlassButton(label: '重试', icon: Icons.refresh, isActive: true, onPressed: onRetry),
        ],
      ),
    );
  }
}
