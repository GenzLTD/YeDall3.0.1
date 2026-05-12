//! Zervi MCP - 错误类型

use thiserror::Error;

/// MCP 错误
#[derive(Error, Debug)]
pub enum McpError {
    #[error("工具不存在: {0}")]
    ToolNotFound(String),

    #[error("工具执行错误: {0}")]
    ToolExecution(String),

    #[error("参数验证错误: {0}")]
    InvalidParams(String),

    #[error("协议错误: {0}")]
    Protocol(String),

    #[error("内部错误: {0}")]
    Internal(String),
}

/// Result 类型别名
pub type Result<T> = std::result::Result<T, McpError>;
