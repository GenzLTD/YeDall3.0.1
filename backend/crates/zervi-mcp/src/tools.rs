//! Zervi MCP - 工具定义

use serde::{Deserialize, Serialize};

/// MCP 工具定义
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Tool {
    /// 工具名称（唯一标识）
    pub name: String,
    /// 工具描述
    pub description: String,
    /// 输入 JSON Schema
    pub input_schema: serde_json::Value,
}

impl Tool {
    /// 创建新工具
    pub fn new(name: impl Into<String>, description: impl Into<String>) -> Self {
        Self {
            name: name.into(),
            description: description.into(),
            input_schema: serde_json::json!({
                "type": "object",
                "properties": {},
                "required": []
            }),
        }
    }

    /// 添加输入参数
    pub fn with_param(
        mut self,
        name: &str,
        param_type: &str,
        description: &str,
        required: bool,
    ) -> Self {
        if let Some(obj) = self.input_schema.as_object_mut() {
            if let Some(props) = obj.get_mut("properties").and_then(|p| p.as_object_mut()) {
                props.insert(
                    name.to_string(),
                    serde_json::json!({
                        "type": param_type,
                        "description": description
                    }),
                );
            }
            if let Some(required_arr) = obj.get_mut("required").and_then(|r| r.as_array_mut()) {
                if required {
                    required_arr.push(serde_json::Value::String(name.to_string()));
                }
            }
        }
        self
    }
}

/// 工具调用请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCall {
    /// 调用 ID
    pub id: String,
    /// 工具名称
    pub name: String,
    /// 工具参数
    pub arguments: serde_json::Value,
    /// 调用时间
    pub timestamp: chrono::DateTime<chrono::Utc>,
}

impl ToolCall {
    /// 创建新调用
    pub fn new(name: impl Into<String>, arguments: serde_json::Value) -> Self {
        Self {
            id: uuid::Uuid::new_v4().to_string(),
            name: name.into(),
            arguments,
            timestamp: chrono::Utc::now(),
        }
    }
}

/// 工具输入模式（用于 API 文档）
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolInput {
    /// 参数名
    pub name: String,
    /// 参数类型
    pub param_type: String,
    /// 参数描述
    pub description: String,
    /// 是否必填
    pub required: bool,
    /// 默认值
    #[serde(skip_serializing_if = "Option::is_none")]
    pub default: Option<serde_json::Value>,
}

/// 工具调用结果
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCallResult {
    /// 调用 ID
    pub id: String,
    /// 是否成功
    pub success: bool,
    /// 结果内容
    #[serde(skip_serializing_if = "Option::is_none")]
    pub content: Option<String>,
    /// 错误信息
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
    /// 执行时间（毫秒）
    pub duration_ms: u64,
}

impl ToolCallResult {
    /// 创建成功结果
    pub fn success(id: impl Into<String>, content: impl Into<String>, duration_ms: u64) -> Self {
        Self {
            id: id.into(),
            success: true,
            content: Some(content.into()),
            error: None,
            duration_ms,
        }
    }

    /// 创建错误结果
    pub fn error(id: impl Into<String>, error: impl Into<String>, duration_ms: u64) -> Self {
        Self {
            id: id.into(),
            success: false,
            content: None,
            error: Some(error.into()),
            duration_ms,
        }
    }
}
