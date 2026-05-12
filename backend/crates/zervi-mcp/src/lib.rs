//! Zervi MCP - Model Context Protocol 实现
//!
//! MCP 是一个用于 AI 模型与外部工具/数据源交互的协议。
//!
//! 本 crate 提供：
//! - MCP 服务器实现
//! - 工具注册与调用
//! - 协议消息序列化
//!
//! # Example
//!
//! ```rust,no_run
//! use zervi_mcp::{McpServer, Tool, ToolInput};
//!
//! #[tokio::main]
//! async fn main() -> anyhow::Result<()> {
//!     let mut server = McpServer::new();
//!
//!     server.register_tool(Tool {
//!         name: "get_weather".into(),
//!         description: "获取天气信息".into(),
//!         input_schema: serde_json::json!({
//!             "type": "object",
//!             "properties": {
//!                 "city": {"type": "string"}
//!             },
//!             "required": ["city"]
//!         }),
//!     });
//!
//!     let tools = server.list_tools();
//!     println!("Available tools: {:?}", tools);
//!
//!     Ok(())
//! }
//! ```

pub mod error;
pub mod protocol;
pub mod server;
pub mod tools;

pub use error::{McpError, Result};
pub use protocol::*;
pub use server::McpServer;
pub use tools::{Tool, ToolCall, ToolCallResult, ToolInput};
