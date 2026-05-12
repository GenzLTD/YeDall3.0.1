//! Zervi MCP - 协议定义

use serde::{Deserialize, Serialize};
use super::tools::Tool;

/// MCP 协议版本
pub const MCP_VERSION: &str = "2024-11-05";

/// MCP 请求类型
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "method")]
pub enum McpRequest {
    /// 列出可用工具
    #[serde(rename = "tools/list")]
    ListTools {
        #[serde(skip_serializing_if = "Option::is_none")]
        params: Option<ListToolsParams>,
    },
    /// 调用工具
    #[serde(rename = "tools/call")]
    CallTool {
        params: CallToolParams,
    },
    /// 初始化
    #[serde(rename = "initialize")]
    Initialize {
        params: InitializeParams,
    },
    /// 发送通知
    #[serde(rename = "notifications/initialized")]
    NotificationsInitialized,
}

/// MCP 响应类型
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "method")]
pub enum McpResponse {
    /// 工具列表响应
    #[serde(rename = "tools/list")]
    ListToolsResult {
        result: ListToolsResult,
    },
    /// 工具调用响应
    #[serde(rename = "tools/call")]
    CallToolResult {
        result: CallToolResult,
    },
    /// 初始化响应
    #[serde(rename = "initialize")]
    InitializeResult {
        result: InitializeResult,
    },
}

/// ============ 工具列表 ============

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ListToolsParams {}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ListToolsResult {
    pub tools: Vec<Tool>,
}

/// ============ 工具调用 ============

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CallToolParams {
    pub name: String,
    pub arguments: serde_json::Value,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CallToolResult {
    pub content: Vec<ToolContent>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub is_error: Option<bool>,
}

/// 工具返回内容
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolContent {
    #[serde(rename = "type")]
    pub content_type: String,
    pub text: Option<String>,
}

impl ToolContent {
    /// 创建文本内容
    pub fn text(content: impl Into<String>) -> Self {
        Self {
            content_type: "text".into(),
            text: Some(content.into()),
        }
    }

    /// 创建错误内容
    pub fn error(content: impl Into<String>) -> Self {
        Self {
            content_type: "text".into(),
            text: Some(content.into()),
        }
    }
}

/// ============ 初始化 ============

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct InitializeParams {
    pub protocol_version: String,
    pub capabilities: ClientCapabilities,
    pub client_info: ClientInfo,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ClientCapabilities {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub sampling: Option<serde_json::Value>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ClientInfo {
    pub name: String,
    pub version: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct InitializeResult {
    pub protocol_version: String,
    pub capabilities: ServerCapabilities,
    pub server_info: ServerInfo,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServerCapabilities {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tools: Option<ToolsCapability>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ToolsCapability {}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServerInfo {
    pub name: String,
    pub version: String,
}

impl InitializeResult {
    /// 创建 YeDall AI Brain 服务初始化结果
    pub fn yedall() -> Self {
        Self {
            protocol_version: MCP_VERSION.to_string(),
            capabilities: ServerCapabilities {
                tools: Some(ToolsCapability {}),
            },
            server_info: ServerInfo {
                name: "yedall-ai-brain".to_string(),
                version: "3.0.0".to_string(),
            },
        }
    }
}

/// ============ JSON-RPC 封装 ============

/// JSON-RPC 请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JsonRpcRequest {
    pub jsonrpc: String,
    pub id: serde_json::Value,
    #[serde(flatten)]
    pub method: McpRequest,
}

impl JsonRpcRequest {
    pub fn new(method: McpRequest) -> Self {
        Self {
            jsonrpc: "2.0".into(),
            id: serde_json::Value::Null,
            method,
        }
    }
}

/// JSON-RPC 响应
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(untagged)]
pub enum JsonRpcResponse {
    Success {
        jsonrpc: String,
        id: serde_json::Value,
        result: serde_json::Value,
    },
    Error {
        jsonrpc: String,
        id: serde_json::Value,
        error: JsonRpcError,
    },
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JsonRpcError {
    pub code: i32,
    pub message: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub data: Option<serde_json::Value>,
}
