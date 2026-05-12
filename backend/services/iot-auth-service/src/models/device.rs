//! # 设备数据模型
//!
//! 对应 PostgreSQL devices / device_bindings / device_messages / device_shares 表
//! 和前端 device.js 结构

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::Value as JsonValue;
use uuid::Uuid;

/// 数据库设备记录
#[derive(Debug, Clone, Serialize, Deserialize)]
#[allow(dead_code)]
pub struct Device {
    pub id: Uuid,
    pub org_id: Uuid,
    pub name: String,
    pub device_type: String,
    pub model: Option<String>,
    pub mqtt_client_id: Option<String>,
    pub firmware_ver: Option<String>,
    pub metadata: JsonValue,
    pub state: JsonValue,
    pub status: String,
    pub last_seen_at: Option<DateTime<Utc>>,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// 数据库设备绑定记录（用户-设备关系）
#[derive(Debug, Clone, Serialize, Deserialize)]
#[allow(dead_code)]
pub struct DeviceBinding {
    pub id: Uuid,
    pub device_id: Uuid,
    pub user_id: Uuid,
    pub role: String,
    pub granted_at: DateTime<Utc>,
}

/// 数据库设备消息记录
#[derive(Debug, Clone, Serialize, Deserialize)]
#[allow(dead_code)]
pub struct DeviceMessage {
    pub id: Uuid,
    pub device_id: Uuid,
    pub topic: String,
    pub payload: JsonValue,
    pub direction: String,
    pub created_at: DateTime<Utc>,
}

/// 数据库设备分享记录
#[derive(Debug, Clone, Serialize, Deserialize)]
#[allow(dead_code)]
pub struct DeviceShare {
    pub id: Uuid,
    pub device_id: Uuid,
    pub share_code: String,
    pub shared_by: Uuid,
    pub shared_with: Option<Uuid>,
    pub expires_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}

/// 前端所需的设备列表项信息
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceInfo {
    pub id: String,
    pub org_id: String,
    pub name: String,
    pub device_type: String,
    pub model: String,
    pub status: String,
    pub state: JsonValue,
    pub firmware_ver: String,
    pub last_seen_at: String,
    pub created_at: String,
}

/// 前端所需的设备详情（含扩展信息）
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceDetailInfo {
    pub id: String,
    pub org_id: String,
    pub name: String,
    pub device_type: String,
    pub model: String,
    pub mqtt_client_id: String,
    pub firmware_ver: String,
    pub metadata: JsonValue,
    pub state: JsonValue,
    pub status: String,
    pub last_seen_at: String,
    pub is_active: bool,
    pub created_at: String,
    pub updated_at: String,
}

/// 前端所需的设备日志条目
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceLogInfo {
    pub id: String,
    pub topic: String,
    pub payload: JsonValue,
    pub direction: String,
    pub created_at: String,
}

/// 前端所需的固件信息
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FirmwareInfo {
    pub current_version: String,
    pub latest_version: String,
    pub has_update: bool,
}

/// 前端所需的分享信息
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ShareInfo {
    pub share_code: String,
    pub expires_at: Option<String>,
}
