//! # 消息中心数据模型
//!
//! 对应 PostgreSQL messages 表和前端 message.js 结构
//! 区别于 device_messages（设备上下行记录），本表用于站内通知/组织申请/系统消息

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// 数据库消息记录
#[derive(Debug, Clone, Serialize, Deserialize)]
#[allow(dead_code)]
pub struct Message {
    pub id: Uuid,
    pub user_id: Uuid,
    pub r#type: String,
    pub sub_type: Option<String>,
    pub title: String,
    pub content: Option<String>,
    pub is_read: bool,
    pub ref_id: Option<Uuid>,
    pub ref_type: Option<String>,
    pub handled: bool,
    pub handle_result: Option<String>,
    pub handle_reason: Option<String>,
    pub handled_at: Option<DateTime<Utc>>,
    pub handled_by: Option<Uuid>,
    pub created_at: DateTime<Utc>,
}

/// 前端所需的消息列表项
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MessageInfo {
    pub id: String,
    #[serde(rename = "type")]
    pub msg_type: String,
    pub sub_type: String,
    pub title: String,
    pub content: String,
    pub is_read: bool,
    pub handled: bool,
    pub handle_result: String,
    pub ref_id: String,
    pub ref_type: String,
    pub created_at: String,
}

/// 前端所需的消息详情（含处理信息）
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MessageDetailInfo {
    pub id: String,
    #[serde(rename = "type")]
    pub msg_type: String,
    pub sub_type: String,
    pub title: String,
    pub content: String,
    pub is_read: bool,
    pub handled: bool,
    pub handle_result: String,
    pub handle_reason: String,
    pub handled_at: String,
    pub handled_by: String,
    pub ref_id: String,
    pub ref_type: String,
    pub created_at: String,
}

/// 未读消息计数
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct UnreadCount {
    pub total: i64,
    pub system: i64,
    pub apply: i64,
    pub personal: i64,
    pub alert: i64,
}
