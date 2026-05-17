# YeDall 三端设备域互操作契约

> 版本: v1.0 | 日期: 2026-05-17 | 状态: 草稿

## 1. 设计原则

### 1.1 哲学分类（Phase 2）

```
Person-device（人对物）: 用户主动控制的设备（灯、开关、锁）
Thing-device（物对物）: 设备间自动联动（Matter/Zigbee 协议）
```

### 1.2 设计约束

| 约束 | 说明 |
|------|------|
| **向后兼容** | 后端保留 `command` 作为 `action` 的 alias |
| **命名统一** | 前端统一使用 `id`、`status`、`action` |
| **类型对齐** | `online: bool` vs `status: string` 需兼容处理 |

---

## 2. 统一数据模型

### 2.1 设备基础信息

```typescript
// 三端统一 DeviceInfo 模型
interface DeviceInfo {
  // --- 核心字段（必须） ---
  id: string;                    // 设备唯一ID（后端: id）
  name: string;                  // 设备名称
  device_type: DeviceType;       // 设备类型（见 2.2）
  status: DeviceStatus;          // 在线状态（见 2.3）

  // --- 可选字段 ---
  connection_type?: ConnectionType;  // 连接方式（见 2.4）
  model?: string;                    // 设备型号
  firmware_version?: string;         // 固件版本
  last_seen_at?: string;             // ISO8601 时间戳
  org_id?: string;                   // 所属组织
  created_at?: string;               // 创建时间

  // --- 设备影子（详情页） ---
  shadow?: DeviceShadow;
}

// --- 设备类型枚举 ---
enum DeviceType {
  LIGHT = 'light',           // 灯
  SWITCH = 'switch',         // 开关
  SENSOR = 'sensor',         // 传感器
  LOCK = 'lock',             // 门锁
  THERMOSTAT = 'thermostat', // 温控
  RING = 'ring',             // 骑行戒指（Ctrl4U）
  ACTUATOR = 'actuator',     // 执行器
  UNKNOWN = 'unknown'
}

// --- 设备状态枚举 ---
enum DeviceStatus {
  ONLINE = 'online',
  OFFLINE = 'offline',
  PROVISIONING = 'provisioning',  // 入网中
  FIRMWARE_UPDATE = 'firmware_update'
}

// --- 连接类型枚举 ---
enum ConnectionType {
  WIFI = 'wifi',
  BLE = 'ble',
  STARFLASH = 'starflash',    // 星闪（Ctrl4U NearLink）
  ZIGBEE = 'zigbee',
  MATTER = 'matter',
  HYBRID = 'hybrid'          // WiFi + BLE 双模
}
```

### 2.2 设备影子

```typescript
// 三端统一 DeviceShadow 模型
interface DeviceShadow {
  device_id: string;
  desired: Record<string, any>;   // 期望状态
  reported: Record<string, any>;   // 上报状态
  delta?: Record<string, any>;     // 差异（后端计算）
  version: number;                 // 影子版本（乐观锁）
  updated_at: string;              // ISO8601
}
```

### 2.3 设备控制命令

```typescript
// 三端统一 DeviceCommand 模型
interface DeviceCommand {
  action: string;                  // 动作名称（必须）
  params?: Record<string, any>;    // 参数（可选）
  connection_type?: ConnectionType; // 指定通道（可选）
}

interface DeviceCommandResult {
  success: boolean;
  message: string;
  // connection_type?: ConnectionType; // 实际下发通道
}
```

---

## 3. 统一 API 规范

### 3.1 基础信息

| 项目 | 值 |
|------|-----|
| 协议 | HTTP/1.1 |
| 格式 | JSON |
| 编码 | UTF-8 |
| 超时 | 15000ms |

### 3.2 认证

所有请求需携带 JWT Token：

```
Authorization: Bearer <access_token>
```

### 3.3 API 端点

| 方法 | 路径 | 描述 | 认证 |
|------|------|------|------|
| GET | `/api/devices` | 获取设备列表 | ✅ |
| GET | `/api/devices/:id` | 获取设备详情 | ✅ |
| POST | `/api/devices/:id/control` | 控制设备 | ✅ |
| GET | `/api/devices/:id/shadow` | 获取设备影子 | ✅ |
| PUT | `/api/devices/:id/shadow/desired` | 更新期望状态 | ✅ |

### 3.4 统一响应格式

```json
{
  "code": 0,
  "message": "Success",
  "data": { ... }
}
```

| code | 含义 |
|------|------|
| 0 | 成功 |
| 400 | 请求参数错误 |
| 401 | 未认证 |
| 403 | 无权限 |
| 404 | 设备不存在 |
| 500 | 服务器错误 |

---

## 4. 三端实现指南

### 4.1 Flutter（参考实现）

**DeviceInfo Dart 模型**:
```dart
class DeviceInfo {
  final String id;
  final String name;
  final String deviceType;
  final String status;
  final String? connectionType;
  final String? model;
  final String? firmwareVersion;
  final DateTime? lastSeenAt;
  final DeviceShadow? shadow;

  // fromJson 兼容 snake_case 和 camelCase
  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    return DeviceInfo(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      deviceType: json['device_type'] ?? json['deviceType'] ?? 'unknown',
      status: json['status'] ?? 'offline',
      connectionType: json['connection_type'] ?? json['connectionType'],
      model: json['model'],
      firmwareVersion: json['firmware_version'] ?? json['firmwareVersion'],
      lastSeenAt: json['last_seen_at'] != null
          ? DateTime.tryParse(json['last_seen_at'])
          : null,
      shadow: json['shadow'] != null
          ? DeviceShadow.fromJson(json['shadow'])
          : null,
    );
  }
}
```

**设备控制调用**:
```dart
Future<void> controlDevice(String id, String action, {Map<String, dynamic>? params}) async {
  await deviceService.sendCommand(id, action, params: params);
}
```

### 4.2 微信小程序（待修复）

**需修复项**:

1. **DeviceInfo 模型补充字段**:
```javascript
// utils/models/device.js
class DeviceInfo {
  constructor(data) {
    this.id = data.id || data.device_id || ''
    this.name = data.name || ''
    this.device_type = data.device_type || data.deviceType || 'unknown'
    this.status = data.status || 'offline'  // 确保有默认值
    this.connection_type = data.connection_type || data.connectionType
    this.model = data.model
    this.firmware_version = data.firmware_version || data.firmwareVersion
    this.last_seen_at = data.last_seen_at || data.lastSeenAt
  }
}
```

2. **控制命令改用 action**:
```javascript
// pages/device-detail/detail.js
// ❌ 错误
await api.post(`/api/devices/${deviceId}/control`, {
  command: 'turn_on',
  params: { ... }
})

// ✅ 正确（后端已兼容 command，但建议显式用 action）
await api.post(`/api/devices/${deviceId}/control`, {
  action: 'turn_on',
  params: { ... }
})
```

### 4.3 HarmonyOS（参考实现）

**DeviceInfo ArkTS 模型**:
```typescript
// models/DeviceModels.ets
export interface DeviceInfo {
  id: string;                      // 注意：用 id 而非 deviceId
  name: string;
  device_type: string;
  status: string;
  connection_type?: string;
  model?: string;
  firmware_version?: string;
  last_seen_at?: string;
  shadow?: DeviceShadow;
}

export interface DeviceCommand {
  action: string;                  // 必须用 action
  params?: Record<string, Object>;
  connection_type?: string;
}
```

---

## 5. 字段映射表

### 5.1 后端 → 前端

| 后端字段 | Flutter | 小程序 | HarmonyOS | 备注 |
|----------|---------|--------|-----------|------|
| `id` | `id` | `id` | `id` | 统一用 id |
| `device_id` | `id` | `id` | `id` | alias |
| `device_type` | `deviceType` | `deviceType` | `device_type` | - |
| `status` | `status` | `status` | `status` | online/offline |
| `connection_type` | `connectionType` | `connectionType` | `connection_type` | - |
| `firmware_ver` | `firmwareVersion` | `firmwareVersion` | `firmware_version` | - |
| `last_seen_at` | `lastSeenAt` | `last_seen_at` | `last_seen_at` | ISO8601 |
| `updated_at` | `updatedAt` | `updatedAt` | `updated_at` | ISO8601 |

### 5.2 控制命令字段

| 概念 | 后端 | Flutter | 小程序 | HarmonyOS |
|------|------|---------|--------|-----------|
| 动作 | `action` | `action` | `action` (兼容 `command`) | `action` |
| 参数 | `params` | `params` | `params` | `params` |
| 通道 | `connection_type` | `connectionType` | `connectionType` | `connection_type` |

---

## 6. 特殊场景处理

### 6.1 离线指令（离线控制）

设备离线时，通过设备影子 `desired` 预置指令：

```typescript
// 三端通用
async function setOfflineCommand(deviceId: string, action: string, params: Record<string, any>) {
  await api.put(`/api/devices/${deviceId}/shadow/desired`, {
    action,
    ...params
  });
}
```

### 6.2 跨设备联动

设备间联动状态（PENDING_HARDWARE_SDK）：

```typescript
interface DeviceLinkage {
  id: string;
  trigger_device_id: string;
  target_device_id: string;
  trigger_action: string;
  target_action: string;
  status: 'active' | 'paused' | 'PENDING_HARDWARE_SDK';
}
```

### 6.3 org.access_tier 分级

| Tier | 权限 | 设备操作 |
|------|------|---------|
| `tier_1` | 只读 | 查看设备 |
| `tier_2` | 控制 | 开关设备 |
| `tier_3` | 管理 | 添加/删除/升级固件 |

---

## 7. 待办事项

- [ ] 小程序：`command` → `action` 迁移
- [ ] HarmonyOS：`deviceId` → `id` 迁移
- [ ] 小程序：补充 `model`、`firmwareVersion` 字段
- [ ] 小程序：实现影子相关 API
- [ ] 三端：统一 MOCK 数据格式
- [ ] 三端：E2E 测试用例

---

## 附录 A：三端代码仓库

| 端 | 路径 |
|----|------|
| Flutter | `~/Documents/YeDall3.0.1/frontend/yedall-flutter/` |
| 微信小程序 | `~/Documents/YeDall3.0.1/frontend/yedall-miniprogram/` |
| HarmonyOS | `~/Documents/YeDall3.0.1/frontend/yedall-harmonyos/` |
| 后端 | `~/Documents/YeDall3.0.1/backend/services/iot-device-service/` |

## 附录 B：后端 API 文档

运行后端后访问：
- Swagger UI: `http://127.0.0.1:3002/docs`
- ReDoc: `http://127.0.0.1:3002/redoc`
