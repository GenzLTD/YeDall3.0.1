// IoT Device Service — 设备管理处理器

use crate::error::Result;
use axum::{
    extract::{Path, State},
    Json,
};
use serde::Serialize;
use std::sync::Arc;

/// 应用状态
#[derive(Clone)]
pub struct AppState {
    pub shadow_service: Arc<crate::services::ShadowService>,
    pub blufi_service: Arc<crate::services::BluFiService>,
    pub connection_manager: Arc<crate::services::ConnectionManager>,
}

/// 列出设备
/// GET /api/devices?org_id=xxx
pub async fn list_devices(
    State(_state): State<AppState>,
) -> Result<Json<Vec<DeviceResponse>>> {
    // TODO: 从数据库查询设备列表
    // 暂时返回空列表
    Ok(Json(vec![]))
}

/// 获取设备详情
/// GET /api/devices/:id
pub async fn get_device(
    State(state): State<AppState>,
    Path(device_id): Path<String>,
) -> Result<Json<DeviceDetailResponse>> {
    // 获取设备影子
    let shadow = state.shadow_service.get(&device_id).await?;

    Ok(Json(DeviceDetailResponse {
        device_id,
        shadow,
    }))
}

/// 设备响应
#[derive(Debug, Serialize)]
pub struct DeviceResponse {
    pub id: String,
    pub name: String,
    pub device_type: String,
    pub status: String,
}

/// 设备详情响应
#[derive(Debug, Serialize)]
pub struct DeviceDetailResponse {
    pub device_id: String,
    pub shadow: Option<crate::models::DeviceShadow>,
}
