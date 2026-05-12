//! # 连接层错误类型

use thiserror::Error;

/// 连接层统一错误
#[derive(Debug, Error)]
pub enum ConnectionError {
    #[error("Unsupported connection type: {0:?}")]
    UnsupportedConnectionType(super::types::ConnectionType),

    #[error("Device not found: {0}")]
    DeviceNotFound(String),

    #[error("Device offline: {0}")]
    DeviceOffline(String),

    #[error("Connection timeout: {0}")]
    Timeout(String),

    #[error("MQTT error: {0}")]
    MqttError(#[from] rumqttc::ClientError),

    #[error("Serialization error: {0}")]
    SerializationError(#[from] serde_json::Error),

    #[error("Connection failed: {0}")]
    ConnectionFailed(String),

    #[error("Adapter not initialized: {0}")]
    AdapterNotInitialized(String),

    #[error("Invalid device metadata: {0}")]
    InvalidMetadata(String),

    #[error("IO error: {0}")]
    Io(#[from] std::io::Error),

    #[error("Other error: {0}")]
    Other(String),
}

/// 将 ConnectionError 转换为 zervi-common 的 AppError
impl From<ConnectionError> for zervi_common::AppError {
    fn from(err: ConnectionError) -> Self {
        match &err {
            ConnectionError::DeviceNotFound(id) => {
                zervi_common::AppError::NotFound(format!("Device not found: {}", id))
            }
            ConnectionError::DeviceOffline(id) => {
                zervi_common::AppError::BadRequest(format!("Device offline: {}", id))
            }
            ConnectionError::Timeout(msg) => {
                zervi_common::AppError::InternalServerError(format!("Timeout: {}", msg))
            }
            _ => zervi_common::AppError::InternalServerError(err.to_string()),
        }
    }
}
