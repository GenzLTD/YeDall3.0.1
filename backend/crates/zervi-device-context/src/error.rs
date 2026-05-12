//! Zervi Device Context - 错误类型

use thiserror::Error;

/// 设备上下文错误
#[derive(Error, Debug)]
pub enum DeviceContextError {
    #[error("Redis 连接错误: {0}")]
    Connection(String),

    #[error("Redis 操作错误: {0}")]
    Redis(String),

    #[error("序列化错误: {0}")]
    Serialize(String),

    #[error("设备不存在: {0}")]
    NotFound(String),
}

/// Result 类型别名
pub type Result<T> = std::result::Result<T, DeviceContextError>;
