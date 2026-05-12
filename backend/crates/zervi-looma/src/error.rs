//! Looma 错误类型

use thiserror::Error;

#[derive(Debug, Error)]
pub enum LoomaError {
    #[error("unknown canonical field: {0}")]
    UnknownField(String),

    #[error("unknown data region: {0}")]
    UnknownRegion(String),

    #[error("invalid embedded schema: {0}")]
    Schema(String),

    #[error(transparent)]
    Json(#[from] serde_json::Error),
}

pub type Result<T> = std::result::Result<T, LoomaError>;
