// IoT Device Service — 设备影子处理器

use crate::error::{DeviceError, Result};
use crate::handlers::device::AppState;
use crate::models::DeviceShadow;
use axum::{
    extract::{Path, State},
    Json,
};
use serde::Deserialize;

/// 获取设备影子
/// GET /api/devices/:id/shadow
pub async fn get_shadow(
    State(state): State<AppState>,
    Path(device_id): Path<String>,
) -> Result<Json<DeviceShadow>> {
    let shadow = state.shadow_service.get(&device_id).await?.ok_or_else(|| {
        DeviceError::NotFound(format!("Shadow not found for device: {}", device_id))
    })?;

    Ok(Json(shadow))
}

/// 更新设备影子期望状态
/// PUT /api/devices/:id/shadow/desired
pub async fn update_desired(
    State(state): State<AppState>,
    Path(device_id): Path<String>,
    Json(req): Json<UpdateShadowRequest>,
) -> Result<Json<DeviceShadow>> {
    let desired = req
        .desired
        .ok_or_else(|| DeviceError::BadRequest("missing field `desired`".to_string()))?;
    let shadow = state
        .shadow_service
        .update_desired(&device_id, desired)
        .await?;
    Ok(Json(shadow))
}

/// 更新设备影子报告状态（由设备调用）
/// PUT /api/devices/:id/shadow/reported
pub async fn update_reported(
    State(state): State<AppState>,
    Path(device_id): Path<String>,
    Json(req): Json<UpdateShadowRequest>,
) -> Result<Json<DeviceShadow>> {
    let reported = req
        .reported
        .ok_or_else(|| DeviceError::BadRequest("missing field `reported`".to_string()))?;
    let shadow = state
        .shadow_service
        .update_reported(&device_id, reported)
        .await?;
    Ok(Json(shadow))
}

/// 更新影子请求
#[derive(Debug, Deserialize)]
pub struct UpdateShadowRequest {
    pub desired: Option<serde_json::Value>,
    pub reported: Option<serde_json::Value>,
}
