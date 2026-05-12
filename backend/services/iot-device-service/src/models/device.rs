// IoT Device Service — 设备相关模型

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use zervi_connection::types::ConnectionType;

/// 设备信息
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Device {
    pub id: String,
    pub org_id: String,
    pub name: String,
    pub device_type: String,
    pub connection_type: Option<ConnectionType>,
    pub mqtt_client_id: Option<String>,
    pub firmware_ver: Option<String>,
    pub metadata: HashMap<String, serde_json::Value>,
    pub state: serde_json::Value,
    pub status: DeviceStatus,
    pub last_seen_at: Option<chrono::DateTime<chrono::Utc>>,
    pub created_at: chrono::DateTime<chrono::Utc>,
}

/// 设备状态
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum DeviceStatus {
    Online,
    Offline,
    Provisioning,
}

impl Default for DeviceStatus {
    fn default() -> Self {
        Self::Offline
    }
}

/// 设备影子
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceShadow {
    pub device_id: String,
    pub desired: serde_json::Value,
    pub reported: serde_json::Value,
    pub delta: Option<serde_json::Value>,
    pub version: i64,
    pub updated_at: chrono::DateTime<chrono::Utc>,
}

/// BluFi 配网请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BluFiProvisionRequest {
    pub device_id: String,
    pub blufi_frame: String,  // Base64 编码的 BluFi 帧
}

/// BluFi 配网响应
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BluFiProvisionResponse {
    pub success: bool,
    pub device_id: String,
    pub ssid: Option<String>,
    pub password: Option<String>,
    pub error: Option<String>,
}

/// 设备控制请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceControlRequest {
    /// 控制动作（兼容 Flutter / 小程序 / 鸿蒙使用的 `command` 字段）
    #[serde(alias = "command")]
    pub action: String,
    #[serde(default)]
    pub params: serde_json::Value,
    /// 连接方式（可选，默认 "wifi"）
    /// 取值：wifi / ble / starflash / hybrid
    pub connection_type: Option<String>,
}

/// 设备状态更新
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceStateUpdate {
    pub device_id: String,
    pub state: serde_json::Value,
    pub timestamp: Option<chrono::DateTime<chrono::Utc>>,
}

/// MQTT 设备消息
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MqttDeviceMessage {
    pub device_id: String,
    pub topic: String,
    pub payload: serde_json::Value,
    pub timestamp: i64,
}
