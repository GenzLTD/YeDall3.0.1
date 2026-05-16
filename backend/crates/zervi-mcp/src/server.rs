//! Zervi MCP - MCP 服务器实现

use crate::error::{McpError, Result};
use crate::protocol::*;
use crate::tools::{Tool, ToolCallResult};
use std::collections::HashMap;
use std::sync::Arc;
use tokio::sync::RwLock;

/// MCP 服务器
pub struct McpServer {
    tools: Arc<RwLock<HashMap<String, Tool>>>,
    handlers: Arc<RwLock<HashMap<String, ToolHandler>>>,
}

/// 工具处理器函数类型
pub type ToolHandler = Box<dyn Fn(serde_json::Value) -> Result<serde_json::Value> + Send + Sync>;

impl McpServer {
    /// 创建新的 MCP 服务器
    pub fn new() -> Self {
        Self {
            tools: Arc::new(RwLock::new(HashMap::new())),
            handlers: Arc::new(RwLock::new(HashMap::new())),
        }
    }

    /// 注册工具
    pub fn register_tool(&mut self, tool: Tool) -> &mut Self {
        let name = tool.name.clone();
        let tools = Arc::clone(&self.tools);
        tokio::task::block_in_place(|| {
            let rt = tokio::runtime::Handle::current();
            rt.block_on(async {
                let mut t = tools.write().await;
                t.insert(name.clone(), tool);
            });
        });
        self
    }

    /// 注册带处理器的工具
    pub fn register_tool_with_handler(
        &mut self,
        tool: Tool,
        handler: impl Fn(serde_json::Value) -> Result<serde_json::Value> + Send + Sync + 'static,
    ) -> &mut Self {
        let name = tool.name.clone();
        let tools = Arc::clone(&self.tools);
        let handlers = Arc::clone(&self.handlers);

        tokio::task::block_in_place(|| {
            let rt = tokio::runtime::Handle::current();
            rt.block_on(async {
                let mut t = tools.write().await;
                t.insert(name.clone(), tool);
                let mut h = handlers.write().await;
                h.insert(name, Box::new(handler));
            });
        });
        self
    }

    /// 异步注册工具
    pub async fn register_tool_async(&self, tool: Tool) -> &Self {
        let name = tool.name.clone();
        let mut tools = self.tools.write().await;
        tools.insert(name, tool);
        self
    }

    /// 异步注册带处理器的工具
    pub async fn register_tool_with_handler_async(
        &self,
        tool: Tool,
        handler: impl Fn(serde_json::Value) -> Result<serde_json::Value> + Send + Sync + 'static,
    ) -> &Self {
        let name = tool.name.clone();
        let mut tools = self.tools.write().await;
        tools.insert(name.clone(), tool);
        drop(tools);

        let mut handlers = self.handlers.write().await;
        handlers.insert(name, Box::new(handler));
        self
    }

    /// 列出所有工具
    pub async fn list_tools(&self) -> Vec<Tool> {
        let tools = self.tools.read().await;
        tools.values().cloned().collect()
    }

    /// 调用工具
    pub async fn call_tool(
        &self,
        name: &str,
        arguments: serde_json::Value,
    ) -> Result<ToolCallResult> {
        let start = std::time::Instant::now();

        // 检查工具是否存在
        {
            let tools = self.tools.read().await;
            if !tools.contains_key(name) {
                return Err(McpError::ToolNotFound(name.to_string()));
            }
        }

        // 调用处理器
        let handlers = self.handlers.read().await;
        if let Some(handler) = handlers.get(name) {
            match handler(arguments) {
                Ok(result) => {
                    let duration = start.elapsed().as_millis() as u64;
                    Ok(ToolCallResult::success(name, result.to_string(), duration))
                }
                Err(e) => {
                    let duration = start.elapsed().as_millis() as u64;
                    Ok(ToolCallResult::error(name, e.to_string(), duration))
                }
            }
        } else {
            Err(McpError::ToolExecution(format!(
                "No handler registered for tool: {}",
                name
            )))
        }
    }

    /// 处理 MCP 请求
    pub async fn handle_request(&self, request: JsonRpcRequest) -> Result<serde_json::Value> {
        match request.method {
            McpRequest::ListTools { .. } => {
                let tools = self.list_tools().await;
                let result = ListToolsResult { tools };
                Ok(serde_json::to_value(result).unwrap())
            }
            McpRequest::CallTool { params } => {
                let call_result = self.call_tool(&params.name, params.arguments).await?;
                let content = if call_result.success {
                    vec![ToolContent::text(call_result.content.unwrap_or_default())]
                } else {
                    vec![ToolContent::error(call_result.error.unwrap_or_default())]
                };
                let result = CallToolResult {
                    content,
                    is_error: Some(!call_result.success),
                };
                Ok(serde_json::to_value(result).unwrap())
            }
            McpRequest::Initialize { .. } => {
                let result = InitializeResult::yedall();
                Ok(serde_json::to_value(result).unwrap())
            }
            McpRequest::NotificationsInitialized => Ok(serde_json::Value::Null),
        }
    }

    /// 获取 YeDall 预定义工具集
    pub fn yedall_tools() -> Vec<Tool> {
        vec![
            Tool::new("yedall_device_list", "获取设备列表").with_param(
                "org_id",
                "string",
                "组织 ID",
                true,
            ),
            Tool::new("yedall_device_describe", "获取设备描述").with_param(
                "device_id",
                "string",
                "设备 ID",
                true,
            ),
            Tool::new("yedall_device_control", "控制设备")
                .with_param("device_id", "string", "设备 ID", true)
                .with_param(
                    "action",
                    "string",
                    "控制动作（如 power_on, power_off）",
                    true,
                )
                .with_param("params", "object", "额外参数", false),
            Tool::new("yedall_scene_generate", "生成场景方案")
                .with_param("org_id", "string", "组织 ID", true)
                .with_param("intent", "string", "场景意图描述", true),
            Tool::new("yedall_device_provision", "设备配网")
                .with_param("device_type", "string", "设备类型", true)
                .with_param("blufi_data", "string", "BluFi 配网数据（Base64）", true),
        ]
    }
}

impl Default for McpServer {
    fn default() -> Self {
        Self::new()
    }
}
