// IoT Device Service — 健康检查

use axum::{routing::get, Json, Router};
use serde_json::json;

/// 健康检查处理器
pub async fn health_check() -> Json<serde_json::Value> {
    Json(json!({
        "status": "ok",
        "service": "iot-device-service",
        "version": "3.0.0"
    }))
}

/// 创建健康检查路由
pub fn health_router() -> Router {
    Router::new().route("/health", get(health_check))
}
