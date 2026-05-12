import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/device.dart';
import 'auth_provider.dart';
import '../services/device_service.dart';

// ---- service provider ----

final deviceServiceProvider = Provider<DeviceService>((ref) {
  return DeviceService(client: ref.watch(apiClientProvider));
});

// ---- 设备列表 ----

/// 设备列表
final devicesProvider = FutureProvider<List<DeviceInfo>>((ref) async {
  final service = ref.watch(deviceServiceProvider);
  final res = await service.getDevices();
  return res.data ?? <DeviceInfo>[];
});

// ---- 单设备详情 ----

/// 单设备详情（family，按 deviceId 缓存）
final deviceDetailProvider =
    FutureProvider.family<DeviceInfo, String>((ref, id) async {
  final service = ref.watch(deviceServiceProvider);
  final res = await service.getDeviceDetail(id);
  return res.data!;
});

// ---- 设备影子 ----

/// 设备影子（family，按 deviceId 缓存）
final deviceShadowProvider =
    FutureProvider.family<DeviceShadow, String>((ref, id) async {
  final service = ref.watch(deviceServiceProvider);
  final res = await service.getShadow(id);
  return res.data!;
});
