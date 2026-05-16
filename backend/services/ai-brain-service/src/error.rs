// AI Brain Service — 统一错误类型

use axum::{
    http::StatusCode,
    response::{IntoResponse, Response},
    Json,
};
use serde::Serialize;

#[derive(Debug, thiserror::Error)]
pub enum AppError {
    #[error("DeepSeek API 调用失败: {0}")]
    DeepSeekError(String),

    #[error("Redis 错误: {0}")]
    RedisError(#[from] redis::RedisError),

    #[error("数据库错误: {0}")]
    DatabaseError(String),

    #[error("设备未找到: {0}")]
    DeviceNotFound(String),

    #[error("无效的请求: {0}")]
    InvalidRequest(String),

    #[error("认证失败: {0}")]
    Unauthorized(String),

    #[error("MCP 工具调用失败: {0}")]
    McpToolError(String),

    #[error("内部错误: {0}")]
    InternalError(String),

    #[error("{0}")]
    Internal(String),

    #[error("{0}")]
    BadRequest(String),

    #[error("{0}")]
    NotFound(String),
}

#[derive(Serialize)]
struct ErrorResponse {
    success: bool,
    code: u16,
    message: String,
    error: Option<String>,
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let (status, code): (StatusCode, u16) = match &self {
            AppError::DeepSeekError(_) => (StatusCode::BAD_GATEWAY, 502),
            AppError::RedisError(_) => (StatusCode::SERVICE_UNAVAILABLE, 503),
            AppError::DatabaseError(_) => (StatusCode::INTERNAL_SERVER_ERROR, 500),
            AppError::DeviceNotFound(_) => (StatusCode::NOT_FOUND, 404),
            AppError::InvalidRequest(_) => (StatusCode::BAD_REQUEST, 400),
            AppError::Unauthorized(_) => (StatusCode::UNAUTHORIZED, 401),
            AppError::McpToolError(_) => (StatusCode::BAD_GATEWAY, 502),
            AppError::InternalError(_) => (StatusCode::INTERNAL_SERVER_ERROR, 500),
            AppError::Internal(_) => (StatusCode::INTERNAL_SERVER_ERROR, 500),
            AppError::BadRequest(_) => (StatusCode::BAD_REQUEST, 400),
            AppError::NotFound(_) => (StatusCode::NOT_FOUND, 404),
        };

        let body = ErrorResponse {
            success: false,
            code,
            message: self.to_string(),
            error: None,
        };

        (status, Json(body)).into_response()
    }
}
