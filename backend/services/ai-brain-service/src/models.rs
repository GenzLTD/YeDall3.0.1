// AI Brain Service — 核心模型

use serde::{Deserialize, Serialize};
use std::sync::Arc;

// ============ 请求 / 响应模型 ============

/// 自然语言设备对话请求
#[derive(Debug, Deserialize)]
pub struct ChatRequest {
    /// 用户 ID（来自 JWT 鉴权头）
    pub user_id: Option<String>,
    /// 会话 ID（为空则创建新会话）
    pub session_id: Option<String>,
    /// 用户消息
    pub message: String,
    /// 是否启用深度推理（v4-pro + thinking）
    pub deep_reasoning: Option<bool>,
}

/// SSE 流式聊天响应
#[derive(Debug, Serialize)]
pub struct ChatStreamEvent {
    #[serde(rename = "type")]
    pub event_type: String,
    pub content: Option<String>,
    pub done: Option<bool>,
    pub error: Option<String>,
}

/// 设备描述请求
#[derive(Debug, Deserialize)]
pub struct DescribeDeviceRequest {
    pub device_id: String,
    pub include_capabilities: Option<bool>,
}

/// 场景生成请求
#[derive(Debug, Deserialize)]
pub struct GenerateSceneRequest {
    pub org_id: String,
    pub natural_description: String,
    pub available_devices: Vec<DeviceInfo>,
}

#[derive(Debug, Serialize, Deserialize)]
pub struct DeviceInfo {
    pub id: String,
    pub name: String,
    pub device_type: String,
    pub state_schema: serde_json::Value,
}

/// 意图路由等设备解析使用的轻量设备视图
#[derive(Debug, Clone)]
pub struct Device {
    pub id: String,
    pub name: String,
}

// ============ AI 对话历史 ============

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConversationMessage {
    pub role: String,      // "user" | "assistant" | "system"
    pub content: String,
    pub timestamp: chrono::DateTime<chrono::Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Conversation {
    pub id: String,
    pub user_id: String,
    pub session_id: String,
    pub messages: Vec<ConversationMessage>,
    pub created_at: chrono::DateTime<chrono::Utc>,
}

// ============ 设备上下文 ============

/// 注入给 AI 的设备上下文快照
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceContext {
    pub device_id: String,
    pub name: String,
    pub device_type: String,
    pub org_id: String,
    pub status: String,
    pub state: serde_json::Value,
    pub last_seen: Option<chrono::DateTime<chrono::Utc>>,
    pub description: Option<String>,
    pub capabilities: Vec<DeviceCapability>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceCapability {
    pub name: String,
    pub action_type: String,
    pub params: Vec<serde_json::Value>,
    pub description: String,
}

/// AI 生成的场景方案
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GeneratedScene {
    pub name: String,
    pub trigger: SceneTrigger,
    pub actions: Vec<SceneAction>,
    pub ai_confidence: f32,
    pub explanation: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SceneTrigger {
    #[serde(rename = "type")]
    pub trigger_type: String,  // "time" | "device_state" | "location" | "manual"
    pub condition: serde_json::Value,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SceneAction {
    pub device_id: String,
    pub command: String,
    pub params: serde_json::Value,
    pub delay_ms: Option<u32>,
}

// ============ App State ============

pub struct AppState {
    pub deepseek: crate::services::deepseek::DeepSeekClient,
    pub device_ctx: Arc<crate::services::device_context::DeviceContextManager>,
    pub scene_executor: Arc<crate::services::scene_executor::SceneExecutor>,
    pub config: crate::config::AppConfig,
}
