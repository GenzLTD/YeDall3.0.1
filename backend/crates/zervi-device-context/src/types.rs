//! Zervi Device Context - 类型定义

use serde::{Deserialize, Serialize};
use std::collections::HashMap;

/// 设备上下文
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct DeviceContext {
    /// 设备 ID
    pub device_id: String,
    /// 设备名称
    pub device_name: String,
    /// 设备类型
    pub device_type: String,
    /// 组织 ID
    #[serde(skip_serializing_if = "Option::is_none")]
    pub org_id: Option<String>,
    /// 设备状态
    #[serde(default)]
    pub state: serde_json::Value,
    /// 设备元数据
    #[serde(default)]
    pub metadata: HashMap<String, serde_json::Value>,
    /// 最后更新时间
    #[serde(skip_serializing_if = "Option::is_none")]
    pub last_updated: Option<chrono::DateTime<chrono::Utc>>,
    /// 设备描述（AI 生成）
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
    /// 设备能力列表（AI 推断）
    #[serde(skip_serializing_if = "Option::is_none")]
    pub capabilities: Option<Vec<String>>,
}

impl DeviceContext {
    /// 从设备信息创建上下文
    pub fn from_device(
        device_id: &str,
        device_name: &str,
        device_type: &str,
        state: serde_json::Value,
    ) -> Self {
        Self {
            device_id: device_id.to_string(),
            device_name: device_name.to_string(),
            device_type: device_type.to_string(),
            org_id: None,
            state,
            metadata: HashMap::new(),
            last_updated: Some(chrono::Utc::now()),
            description: None,
            capabilities: None,
        }
    }

    /// 设置组织 ID
    pub fn with_org(mut self, org_id: &str) -> Self {
        self.org_id = Some(org_id.to_string());
        self
    }

    /// 设置描述
    pub fn with_description(mut self, description: &str) -> Self {
        self.description = Some(description.to_string());
        self
    }

    /// 设置能力列表
    pub fn with_capabilities(mut self, capabilities: Vec<&str>) -> Self {
        self.capabilities = Some(capabilities.into_iter().map(|s| s.to_string()).collect());
        self
    }
}

/// 设备影子状态
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceShadow {
    /// 设备 ID
    pub device_id: String,
    /// 期望状态
    pub desired: serde_json::Value,
    /// 报告状态
    pub reported: serde_json::Value,
    /// 元数据
    #[serde(default)]
    pub metadata: ShadowMetadata,
}

/// 影子元数据
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ShadowMetadata {
    /// 期望状态时间戳
    #[serde(skip_serializing_if = "Option::is_none")]
    pub desired_timestamp: Option<i64>,
    /// 报告状态时间戳
    #[serde(skip_serializing_if = "Option::is_none")]
    pub reported_timestamp: Option<i64>,
}

/// 设备命令
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceCommand {
    /// 命令 ID
    pub command_id: String,
    /// 设备 ID
    pub device_id: String,
    /// 命令类型
    pub command_type: String,
    /// 命令参数
    pub params: serde_json::Value,
    /// 创建时间
    pub created_at: chrono::DateTime<chrono::Utc>,
}
