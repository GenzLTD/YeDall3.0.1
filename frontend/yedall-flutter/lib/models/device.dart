/// 设备模型 — 对齐 backend openapi.rs § Device + handlers 响应
///
/// 设备注册时所需字段与列表/详情响应字段合并。
class DeviceInfo {
  final String id;
  final String name;
  final String deviceType;
  final String? connectionType;
  final String? orgId;
  final String? status;
  final String? createdAt;
  final String? firmwareVersion;
  final int? lastSeen;
  // --- HarmonyOS 对齐字段 ---
  final String? model;        // 设备型号
  final bool? online;         // 在线状态（HarmonyOS 使用 online 而非 status=online）

  DeviceInfo({
    required this.id,
    required this.name,
    required this.deviceType,
    this.connectionType,
    this.orgId,
    this.status,
    this.createdAt,
    this.firmwareVersion,
    this.lastSeen,
    this.model,
    this.online,
  });

  /// 兼容后端 snake_case 和前端驼峰命名
  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    // 处理 online 字段（HKO 风格）或 status（HarmonyOS 使用 online:bool）
    bool? onlineVal;
    if (json.containsKey('online')) {
      onlineVal = json['online'] as bool?;
    } else if (json['status'] != null) {
      onlineVal = json['status'] == 'online';
    }

    return DeviceInfo(
      id: json['id'] as String? ?? json['device_id'] as String? ?? '',
      name: json['name'] as String,
      deviceType: json['device_type'] as String? ?? json['deviceType'] as String? ?? json['type'] as String? ?? 'unknown',
      connectionType: json['connection_type'] as String? ?? json['connectionType'] as String?,
      orgId: json['org_id'] as String? ?? json['orgId'] as String?,
      status: json['status'] as String?,
      createdAt: json['created_at'] as String? ?? json['createdAt'] as String?,
      firmwareVersion: json['firmware_version'] as String? ?? json['firmwareVersion'] as String?,
      lastSeen: (json['last_seen'] as int?) ?? (json['lastSeen'] as int?),
      model: json['model'] as String?,
      online: onlineVal,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'device_type': deviceType,
        'connection_type': connectionType,
        'org_id': orgId,
        'status': status,
        'created_at': createdAt,
        'firmware_version': firmwareVersion,
        'last_seen': lastSeen,
        if (model != null) 'model': model,
        if (online != null) 'online': online,
      };

  Map<String, dynamic> toCreateJson() => {
        'name': name,
        'device_type': deviceType,
        'connection_type': connectionType,
        'org_id': orgId,
      };
}

/// 设备控制命令响应
class DeviceCommandResult {
  final bool success;
  final String message;

  const DeviceCommandResult({
    required this.success,
    required this.message,
  });

  factory DeviceCommandResult.fromJson(Map<String, dynamic> json) {
    return DeviceCommandResult(
      success: json['success'] as bool? ?? false,
      message: json['message'] as String? ?? '',
    );
  }
}

/// 设备影子（对齐后端 DeviceShadow schema）
/// 包含 desired（期望状态）、reported（上报状态）、delta（差异）
class DeviceShadow {
  final String? deviceId;
  final Map<String, dynamic>? desired;
  final Map<String, dynamic>? reported;
  final Map<String, dynamic>? delta;
  final int? version;
  final String? updatedAt;

  const DeviceShadow({
    this.deviceId,
    this.desired,
    this.reported,
    this.delta,
    this.version,
    this.updatedAt,
  });

  factory DeviceShadow.fromJson(Map<String, dynamic> json) {
    return DeviceShadow(
      deviceId: json['device_id'] as String?,
      desired: json['desired'] as Map<String, dynamic>?,
      reported: json['reported'] as Map<String, dynamic>?,
      delta: json['delta'] as Map<String, dynamic>?,
      version: json['version'] as int?,
      updatedAt: json['updated_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (deviceId != null) 'device_id': deviceId,
        if (desired != null) 'desired': desired,
        if (reported != null) 'reported': reported,
        if (delta != null) 'delta': delta,
        if (version != null) 'version': version,
        if (updatedAt != null) 'updated_at': updatedAt,
      };
}
