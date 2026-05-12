// IoT Device Service — 设备控制处理器

use crate::error::Result;
use crate::handlers::device::AppState;
use crate::models::DeviceControlRequest;
use axum::{
    extract::{Path, State},
    Json,
};
use zervi_connection::types::{ConnectionType, DeviceCommand};

/// 控制设备
/// POST /api/devices/:id/control
pub async fn control_device(
    State(state): State<AppState>,
    Path(device_id): Path<String>,
    Json(req): Json<DeviceControlRequest>,
) -> Result<Json<ControlResponse>> {
    // 解析连接方式（默认 WiFi）
    let conn_type = match req.connection_type.as_deref() {
        Some("ble") => ConnectionType::BLE,
        Some("starflash") => ConnectionType::StarFlash,
        Some("hybrid") => ConnectionType::Hybrid,
        _ => ConnectionType::WiFi,
    };

    tracing::info!(
        "Device control: device_id={}, action={}, connection_type={:?}",
        device_id,
        req.action,
        conn_type,
    );

    // 构造设备命令
    let command = DeviceCommand::new(&device_id, &req.action, req.params);

    // 通过 ConnectionManager 下发命令
    let response = state
        .connection_manager
        .send_to_device(&device_id, &conn_type, &command)
        .await?;

    tracing::info!("Device response: success={}", response.success);

    Ok(Json(ControlResponse {
        success: response.success,
        device_id: device_id.clone(),
        action: req.action,
        message: response
            .data
            .map(|d| d.to_string())
            .unwrap_or_else(|| "command sent".to_string()),
    }))
}

/// 控制响应
#[derive(Debug, serde::Serialize)]
pub struct ControlResponse {
    pub success: bool,
    pub device_id: String,
    pub action: String,
    pub message: String,
}
