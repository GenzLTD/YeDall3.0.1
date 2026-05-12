//! Zervi AI Client - 错误类型

use thiserror::Error;

/// AI 客户端错误
#[derive(Error, Debug)]
pub enum AiClientError {
    #[error("网络错误: {0}")]
    Network(String),

    #[error("API 错误 [{0}]: {1}")]
    ApiError(u16, String),

    #[error("解析错误: {0}")]
    Parse(String),

    #[error("认证错误: {0}")]
    Auth(String),

    #[error("限流错误: {0}")]
    RateLimit(String),

    #[error("超时错误: {0}")]
    Timeout(String),
}

impl From<reqwest::Error> for AiClientError {
    fn from(e: reqwest::Error) -> Self {
        if e.is_timeout() {
            AiClientError::Timeout(e.to_string())
        } else if e.is_connect() {
            AiClientError::Network(e.to_string())
        } else {
            AiClientError::Network(e.to_string())
        }
    }
}

/// Result 类型别名
pub type Result<T> = std::result::Result<T, AiClientError>;
