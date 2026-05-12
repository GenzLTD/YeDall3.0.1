//! # 连接层核心类型定义

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::Value as JsonValue;
use uuid::Uuid;

/// 设备连接方式
#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq, Hash)]
#[serde(rename_all = "lowercase")]
pub enum ConnectionType {
    /// 蓝牙低功耗（设备通过 BLE 与网关/手机通信，再经 MQTT 上云）
    BLE,
    /// WiFi 直连（设备直接连 MQTT）
    WiFi,
    /// 星闪（NearLink，华为新一代短距通信，未来扩展）
    StarFlash,
    /// 双模（BLE + WiFi 同时在线）
    Hybrid,
}

impl Default for ConnectionType {
    fn default() -> Self {
        Self::WiFi
    }
}

impl std::fmt::Display for ConnectionType {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let s = match self {
            ConnectionType::BLE => "ble",
            ConnectionType::WiFi => "wifi",
            ConnectionType::StarFlash => "starflash",
            ConnectionType::Hybrid => "hybrid",
        };
        write!(f, "{}", s)
    }
}

/// 设备控制命令
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceCommand {
    pub id: Uuid,
    pub device_id: String,
    pub action: String,
    pub params: JsonValue,
    pub timeout_ms: Option<u64>,
    pub created_at: DateTime<Utc>,
}

impl DeviceCommand {
    pub fn new(device_id: impl Into<String>, action: impl Into<String>, params: JsonValue) -> Self {
        Self {
            id: Uuid::new_v4(),
            device_id: device_id.into(),
            action: action.into(),
            params,
            timeout_ms: None,
            created_at: Utc::now(),
        }
    }
}

/// 设备命令响应
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceResponse {
    pub success: bool,
    pub data: Option<JsonValue>,
    pub error: Option<String>,
    pub latency_ms: Option<u64>,
}

impl DeviceResponse {
    pub fn success(data: Option<JsonValue>) -> Self {
        Self {
            success: true,
            data,
            error: None,
            latency_ms: None,
        }
    }

    pub fn error(msg: impl Into<String>) -> Self {
        Self {
            success: false,
            data: None,
            error: Some(msg.into()),
            latency_ms: None,
        }
    }
}

/// 设备上报消息（来自设备 → 后端）
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceMessage {
    pub id: Uuid,
    pub device_id: String,
    pub topic: String,
    pub payload: JsonValue,
    pub connection_type: ConnectionType,
    pub rssi: Option<i16>,
    pub timestamp: DateTime<Utc>,
}

impl DeviceMessage {
    pub fn from_device(
        device_id: impl Into<String>,
        topic: impl Into<String>,
        payload: JsonValue,
        connection_type: ConnectionType,
    ) -> Self {
        Self {
            id: Uuid::new_v4(),
            device_id: device_id.into(),
            topic: topic.into(),
            payload,
            connection_type,
            rssi: None,
            timestamp: Utc::now(),
        }
    }
}

/// 设备在线状态检查请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PingRequest {
    pub device_id: String,
    pub timeout_ms: Option<u64>,
}

/// 设备在线状态检查响应
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PingResponse {
    pub device_id: String,
    pub online: bool,
    pub latency_ms: Option<u64>,
    pub error: Option<String>,
}
