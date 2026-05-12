# MQTT 设备上行 → Redis 设备影子

`iot-device-service` 在启动时订阅以下主题，将 **JSON 载荷** 合并写入 Redis 中对应设备的 `shadow.reported`（浅合并：顶层键以最新上报为准）。

## 主题约定

| 模式 | 说明 |
|------|------|
| `yedall/{org_id}/{device_id}/state` | 组织维度命名空间（与 `services/mqtt.rs` 中 `subscribe_device_state` 一致） |
| `devices/{device_id}/state` | WiFi 适配器默认前缀（见 `zervi-connection` WiFi 适配器） |

服务使用 MQTT 通配符订阅：`yedall/+/+/state`、`devices/+/state`。

## 载荷格式

以下三种等价，按顺序识别：

1. 根对象含 `"reported"`：取其值作为补丁写入 `reported`。
2. 根对象含 `"state"`：取其值作为补丁。
3. 否则将整个 JSON 对象作为补丁。

补丁会与现有 `reported` 做 **浅层对象合并**（嵌套对象整体替换），然后调用 `ShadowService::update_reported`。

## 运维提示

- EMQX 需允许后端客户端 ID（如 `yedall-device-service`）订阅上述主题。
- 设备侧发布建议使用 **QoS 1**，与后端订阅一致。
