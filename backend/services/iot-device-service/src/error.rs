// IoT Device Service — 错误类型

use axum::{
    http::StatusCode,
    response::{IntoResponse, Response},
    Json,
};
use serde_json::json;
use thiserror::Error;

#[derive(Error, Debug)]
pub enum DeviceError {
    #[error("设备不存在: {0}")]
    NotFound(String),

    #[error("设备离线: {0}")]
    DeviceOffline(String),

    #[error("参数错误: {0}")]
    BadRequest(String),

    #[error("BluFi 解密错误: {0}")]
    BluFiError(String),

    #[error("数据库错误: {0}")]
    Database(String),

    #[error("Redis 错误: {0}")]
    Redis(String),

    #[error("MQTT 错误: {0}")]
    Mqtt(String),

    #[error("内部错误: {0}")]
    Internal(String),

    #[error("未授权: {0}")]
    Unauthorized(String),
}

impl IntoResponse for DeviceError {
    fn into_response(self) -> Response {
        let (status, error_message) = match self {
            DeviceError::NotFound(msg) => (StatusCode::NOT_FOUND, msg),
            DeviceError::DeviceOffline(msg) => (StatusCode::SERVICE_UNAVAILABLE, msg),
            DeviceError::BadRequest(msg) => (StatusCode::BAD_REQUEST, msg),
            DeviceError::BluFiError(msg) => (StatusCode::UNPROCESSABLE_ENTITY, msg),
            DeviceError::Unauthorized(msg) => (StatusCode::UNAUTHORIZED, msg),
            DeviceError::Database(msg) => {
                tracing::error!("Database error: {}", msg);
                (StatusCode::INTERNAL_SERVER_ERROR, "数据库错误".to_string())
            }
            DeviceError::Redis(msg) => {
                tracing::error!("Redis error: {}", msg);
                (
                    StatusCode::INTERNAL_SERVER_ERROR,
                    "缓存服务错误".to_string(),
                )
            }
            DeviceError::Mqtt(msg) => {
                tracing::error!("MQTT error: {}", msg);
                (
                    StatusCode::INTERNAL_SERVER_ERROR,
                    "消息服务错误".to_string(),
                )
            }
            DeviceError::Internal(msg) => {
                tracing::error!("Internal error: {}", msg);
                (StatusCode::INTERNAL_SERVER_ERROR, "内部错误".to_string())
            }
        };

        let body = Json(json!({
            "error": error_message,
            "code": status.as_u16()
        }));

        (status, body).into_response()
    }
}

/// 从 zervi-connection 的 ConnectionError 转换
impl From<zervi_connection::error::ConnectionError> for DeviceError {
    fn from(err: zervi_connection::error::ConnectionError) -> Self {
        use zervi_connection::error::ConnectionError as CE;
        match err {
            CE::DeviceNotFound(id) => DeviceError::NotFound(format!("Device not found: {}", id)),
            CE::DeviceOffline(id) => DeviceError::DeviceOffline(id),
            CE::Timeout(msg) => DeviceError::Internal(format!("Timeout: {}", msg)),
            CE::MqttError(e) => DeviceError::Mqtt(format!("MQTT error: {}", e)),
            CE::SerializationError(e) => {
                DeviceError::Internal(format!("Serialization error: {}", e))
            }
            CE::ConnectionFailed(msg) => {
                DeviceError::Internal(format!("Connection failed: {}", msg))
            }
            CE::AdapterNotInitialized(msg) => {
                DeviceError::Internal(format!("Adapter not initialized: {}", msg))
            }
            CE::InvalidMetadata(msg) => {
                DeviceError::BadRequest(format!("Invalid metadata: {}", msg))
            }
            CE::Io(e) => DeviceError::Internal(format!("IO error: {}", e)),
            CE::Other(msg) => DeviceError::Internal(msg),
            _ => DeviceError::Internal(err.to_string()),
        }
    }
}

pub type Result<T> = std::result::Result<T, DeviceError>;
