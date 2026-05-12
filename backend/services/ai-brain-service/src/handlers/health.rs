// handlers/health.rs

use axum::Json;
use serde::Serialize;

#[derive(Serialize)]
pub struct HealthResponse {
    pub service: String,
    pub version: String,
    pub status: String,
}

pub async fn health_check() -> Json<HealthResponse> {
    Json(HealthResponse {
        service: "yedall-ai-brain".to_string(),
        version: "3.0.0".to_string(),
        status: "ok".to_string(),
    })
}
