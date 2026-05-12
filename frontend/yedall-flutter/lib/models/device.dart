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
  });

  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    return DeviceInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      deviceType: json['device_type'] as String? ?? json['deviceType'] as String? ?? 'unknown',
      connectionType: json['connection_type'] as String? ?? json['connectionType'] as String?,
      orgId: json['org_id'] as String? ?? json['orgId'] as String?,
      status: json['status'] as String?,
      createdAt: json['created_at'] as String? ?? json['createdAt'] as String?,
      firmwareVersion: json['firmware_version'] as String? ?? json['firmwareVersion'] as String?,
      lastSeen: (json['last_seen'] as int?) ?? (json['lastSeen'] as int?),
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

/// 设备影子
class DeviceShadow {
  final Map<String, dynamic>? desired;
  final Map<String, dynamic>? reported;

  const DeviceShadow({
    this.desired,
    this.reported,
  });

  factory DeviceShadow.fromJson(Map<String, dynamic> json) {
    return DeviceShadow(
      desired: json['desired'] as Map<String, dynamic>?,
      reported: json['reported'] as Map<String, dynamic>?,
    );
  }
}
