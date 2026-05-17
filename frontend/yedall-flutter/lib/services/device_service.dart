import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/api_response.dart';
import '../core/app_config.dart';
import '../models/device.dart';

/// 设备服务 — 对接 iot-device-service :3002
class DeviceService {
  final ApiClient _client;

  DeviceService({required ApiClient client}) : _client = client;

  Uri _buildUrl(String path) => Uri.parse('${AppConfig.deviceBaseUrl}$path');

  // ---- 设备列表 ----

  /// 获取组织下全部设备
  Future<ApiResponse<List<DeviceInfo>>> getDevices() async {
    final res = await _client.get(_buildUrl('/api/devices'));
    return _parseList(res);
  }

  // ---- 设备详情 ----

  /// 获取单台设备详情
  Future<ApiResponse<DeviceInfo>> getDeviceDetail(String id) async {
    final res = await _client.get(_buildUrl('/api/devices/$id'));
    return parseApiResponse(
      res,
      (json) => DeviceInfo.fromJson(json as Map<String, dynamic>),
    );
  }

  // ---- 设备控制 ----

  /// 发送控制命令（对齐后端 ControlRequest.action）
  Future<ApiResponse<DeviceCommandResult>> sendCommand(
    String id,
    String action, {
    Map<String, dynamic>? params,
  }) async {
    final body = <String, dynamic>{
      'action': action, // 对齐后端: action 而非 command
      if (params != null) 'params': params,
    };
    final res = await _client.post(
      _buildUrl('/api/devices/$id/control'),
      body: body,
    );
    return parseApiResponse(
      res,
      (json) => DeviceCommandResult.fromJson(json as Map<String, dynamic>),
    );
  }

  // ---- 设备影子 ----

  /// 获取设备影子
  Future<ApiResponse<DeviceShadow>> getShadow(String id) async {
    final res = await _client.get(_buildUrl('/api/devices/$id/shadow'));
    return parseApiResponse(
      res,
      (json) => DeviceShadow.fromJson(json as Map<String, dynamic>),
    );
  }

  // ---- helpers ----

  ApiResponse<List<DeviceInfo>> _parseList(http.Response res) {
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final data = body['data'];
    final list = data is List
        ? data
            .map((e) => DeviceInfo.fromJson(e as Map<String, dynamic>))
            .toList()
        : <DeviceInfo>[];
    return ApiResponse<List<DeviceInfo>>(
      code: body['code'] as int? ?? 200,
      success: body['success'] as bool? ?? true,
      data: list,
      message: body['message'] as String? ?? '',
    );
  }
}
