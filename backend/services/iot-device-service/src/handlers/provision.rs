// IoT Device Service — BluFi 配网处理器

use crate::error::Result;
use crate::handlers::device::AppState;
use crate::models::BluFiProvisionRequest;
use axum::{
    extract::{Path, State},
    Json,
};

/// BluFi 配网数据解码
/// POST /api/devices/:id/provision/decode
pub async fn provision_decode(
    State(state): State<AppState>,
    Path(device_id): Path<String>,
    Json(req): Json<BluFiProvisionRequest>,
) -> Result<Json<ProvisionDecodeResponse>> {
    tracing::info!(
        "BluFi provision decode: device_id={}, frame_len={}",
        device_id,
        req.blufi_frame.len()
    );

    let blufi_service = state.blufi_service.as_ref();

    // 解码 BluFi 帧
    let provision_data = match blufi_service.extract_provision_data(&req.blufi_frame) {
        Ok(data) => data,
        Err(e) => {
            return Ok(Json(ProvisionDecodeResponse {
                success: false,
                ssid: None,
                password: None,
                error: Some(e.to_string()),
            }));
        }
    };

    tracing::info!(
        "BluFi decoded: ssid={:?}, password_provided={}",
        provision_data.ssid,
        provision_data.password.is_some()
    );

    Ok(Json(ProvisionDecodeResponse {
        success: true,
        ssid: provision_data.ssid,
        password: provision_data.password,
        error: None,
    }))
}

/// 配网解码响应
#[derive(Debug, serde::Serialize)]
pub struct ProvisionDecodeResponse {
    pub success: bool,
    pub ssid: Option<String>,
    pub password: Option<String>,
    pub error: Option<String>,
}
