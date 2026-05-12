//! # 设备 Handler
//!
//! 实现前端 `services/device.js` 的所有后端接口

use axum::{
    extract::{Extension, Path, Query, State},
    Json,
};
use serde::Deserialize;
use serde_json::Value as JsonValue;
use uuid::Uuid;

use zervi_common::{ApiResponse, AppError};

use crate::{
    middleware::AuthUser,
    models::device::{DeviceDetailInfo, DeviceInfo, DeviceLogInfo, FirmwareInfo, ShareInfo},
    services::{device_repo, org_repo},
    AppState,
};

// ==================== 请求体结构 ====================

/// GET /api/devices?orgId=&status=&type=
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GetDevicesReq {
    pub org_id: Option<String>,
    pub status: Option<String>,
    #[serde(rename = "type")]
    pub device_type: Option<String>,
}

/// POST /api/devices/add
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AddDeviceReq {
    pub org_id: Option<String>,
    pub name: String,
    #[serde(rename = "type")]
    pub device_type: Option<String>,
    pub model: Option<String>,
    pub device_id: Option<String>,   // 扫码添加时的设备标识
    pub state: Option<JsonValue>,
}

/// PUT /api/devices/:deviceId
#[derive(Debug, Deserialize)]
pub struct UpdateDeviceReq {
    pub name: Option<String>,
    pub model: Option<String>,
}

/// POST /api/devices/:deviceId/control
#[derive(Debug, Deserialize)]
pub struct ControlDeviceReq {
    #[serde(flatten)]
    pub commands: JsonValue,
}

/// POST /api/devices/provision
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
#[allow(dead_code)]
pub struct ProvisionDeviceReq {
    pub device_id: String,
    pub wifi_ssid: Option<String>,
    pub wifi_password: Option<String>,
    pub mqtt_client_id: Option<String>,
}

/// GET /api/devices/:deviceId/logs?limit=50
#[derive(Debug, Deserialize)]
pub struct GetDeviceLogsReq {
    #[serde(default = "default_limit")]
    pub limit: i64,
}
fn default_limit() -> i64 { 50 }

/// POST /api/devices/:deviceId/firmware/upgrade
#[derive(Debug, Deserialize)]
pub struct UpgradeFirmwareReq {
    pub version: String,
}

/// POST /api/devices/:deviceId/share (分享给用户)
#[derive(Debug, Deserialize)]
pub struct ShareToUserReq {
    pub phone: String,
}

// ==================== Handler 函数 ====================

/// GET /api/devices — 获取设备列表
pub async fn get_devices(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Query(req): Query<GetDevicesReq>,
) -> Result<Json<ApiResponse<Vec<DeviceInfo>>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;

    // orgId 是必填参数，但前端可能不传，此时返回空列表
    let org_id = match req.org_id {
        Some(ref oid) if !oid.is_empty() => {
            let oid = parse_uuid(oid, "orgId")?;
            // 验证用户是该组织成员
            org_repo::find_member(&state.pg, oid, user_id)
                .await?
                .ok_or_else(|| AppError::forbidden("非组织成员"))?;
            oid
        }
        _ => return Ok(Json(ApiResponse::success(vec![]))),
    };

    let devices = device_repo::find_devices_by_org(
        &state.pg,
        org_id,
        req.status.as_deref(),
        req.device_type.as_deref(),
    )
    .await?;

    Ok(Json(ApiResponse::success(devices)))
}

/// GET /api/devices/:deviceId/detail — 获取设备详情
pub async fn get_device_detail(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
) -> Result<Json<ApiResponse<DeviceDetailInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    let device = device_repo::find_device_by_id(&state.pg, device_id)
        .await?
        .ok_or_else(|| AppError::not_found("设备"))?;

    Ok(Json(ApiResponse::success(device)))
}

/// POST /api/devices/add — 添加设备
pub async fn add_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<AddDeviceReq>,
) -> Result<Json<ApiResponse<DeviceInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;

    // 确定 org_id
    let org_id = match req.org_id {
        Some(ref oid) if !oid.is_empty() => parse_uuid(oid, "orgId")?,
        None => {
            // 未指定组织，取用户第一个组织
            let orgs = org_repo::find_orgs_by_user(&state.pg, user_id).await?;
            if orgs.is_empty() {
                return Err(AppError::bad_request("请先创建或加入组织"));
            }
            parse_uuid(&orgs[0].id, "orgId")?
        }
        _ => return Err(AppError::bad_request("orgId 无效")),
    };

    // 验证权限：admin/owner 才能添加设备
    require_org_role(&state.pg, org_id, user_id, &["owner", "admin"]).await?;

    let device_type = req.device_type.as_deref().unwrap_or("default");
    let state_val = req.state.clone().unwrap_or_else(|| serde_json::json!({}));

    let device = device_repo::create_device(
        &state.pg,
        org_id,
        &req.name,
        device_type,
        req.model.as_deref(),
        req.device_id.as_deref(),  // 扫码时的 deviceId 作为 mqtt_client_id
        &state_val,
    )
    .await?;

    tracing::info!(device_id = %device.id, org_id = %org_id, "Device added");

    Ok(Json(ApiResponse::success_with_message(device, "添加成功")))
}

/// PUT /api/devices/:deviceId — 更新设备信息
pub async fn update_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
    Json(req): Json<UpdateDeviceReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    device_repo::update_device(
        &state.pg,
        device_id,
        req.name.as_deref(),
        req.model.as_deref(),
    )
    .await?;

    Ok(Json(ApiResponse::success_only_message("更新成功")))
}

/// DELETE /api/devices/:deviceId — 删除设备
pub async fn delete_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限：只有组织的 owner/admin 才能删除设备
    let org_id = device_repo::find_device_org_id(&state.pg, device_id)
        .await?
        .ok_or_else(|| AppError::not_found("设备"))?;

    require_org_role(&state.pg, org_id, user_id, &["owner", "admin"]).await?;

    device_repo::delete_device(&state.pg, device_id).await?;
    tracing::info!(device_id = %device_id, "Device deleted");

    Ok(Json(ApiResponse::success_only_message("删除成功")))
}

/// POST /api/devices/:deviceId/control — 控制设备
pub async fn control_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
    Json(req): Json<ControlDeviceReq>,
) -> Result<Json<ApiResponse<JsonValue>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    let new_state = device_repo::control_device(&state.pg, device_id, &req.commands).await?;

    Ok(Json(ApiResponse::success(new_state)))
}

/// GET /api/devices/:deviceId/status — 获取设备状态
pub async fn get_device_status(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
) -> Result<Json<ApiResponse<JsonValue>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    let status = device_repo::get_device_state(&state.pg, device_id).await?;

    Ok(Json(ApiResponse::success(status)))
}

/// POST /api/devices/provision — 设备配网
pub async fn provision_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<ProvisionDeviceReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let _user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&req.device_id, "deviceId")?;

    // TODO: 实际 BluFi 配网流程需要与 ESP32 设备交互
    // 当前仅记录配网信息
    device_repo::provision_device(
        &state.pg,
        device_id,
        req.mqtt_client_id.as_deref(),
    )
    .await?;

    tracing::info!(device_id = %device_id, "Device provisioned");

    Ok(Json(ApiResponse::success_only_message("配网成功")))
}

/// GET /api/devices/:deviceId/logs — 获取设备日志
pub async fn get_device_logs(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
    Query(req): Query<GetDeviceLogsReq>,
) -> Result<Json<ApiResponse<Vec<DeviceLogInfo>>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    let logs = device_repo::find_device_logs(&state.pg, device_id, req.limit).await?;

    Ok(Json(ApiResponse::success(logs)))
}

/// GET /api/devices/:deviceId/firmware — 获取固件信息
pub async fn get_device_firmware(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
) -> Result<Json<ApiResponse<FirmwareInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    let info = device_repo::get_firmware_info(&state.pg, device_id).await?;

    Ok(Json(ApiResponse::success(info)))
}

/// POST /api/devices/:deviceId/firmware/upgrade — 升级固件
pub async fn upgrade_firmware(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
    Json(req): Json<UpgradeFirmwareReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限：owner/admin 才能升级
    let org_id = device_repo::find_device_org_id(&state.pg, device_id)
        .await?
        .ok_or_else(|| AppError::not_found("设备"))?;

    require_org_role(&state.pg, org_id, user_id, &["owner", "admin"]).await?;

    // TODO: 实际 OTA 流程需要与 MQTT broker 交互
    device_repo::upgrade_firmware(&state.pg, device_id, &req.version).await?;

    tracing::info!(device_id = %device_id, version = %req.version, "Firmware upgrade initiated");

    Ok(Json(ApiResponse::success_only_message("升级成功")))
}

/// GET /api/devices/:deviceId/share — 获取设备分享链接
pub async fn share_device(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
) -> Result<Json<ApiResponse<ShareInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    // 查找已有分享码，没有则创建
    let share = match device_repo::find_device_share(&state.pg, device_id).await? {
        Some(s) => s,
        None => device_repo::create_share_code(&state.pg, device_id, user_id, Some(24)).await?,
    };

    Ok(Json(ApiResponse::success(share)))
}

/// POST /api/devices/:deviceId/share — 分享设备给其他用户
pub async fn share_device_to_user(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(device_id_str): Path<String>,
    Json(req): Json<ShareToUserReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let device_id = parse_uuid(&device_id_str, "deviceId")?;

    // 验证权限
    require_device_access(&state.pg, device_id, user_id).await?;

    device_repo::share_device_to_user(&state.pg, device_id, &req.phone, user_id)
        .await
        .map_err(|e| {
            let msg = e.to_string();
            if msg.contains("no rows") || msg.contains("RowNotFound") {
                AppError::not_found("该手机号用户")
            } else {
                AppError::internal(msg)
            }
        })?;

    tracing::info!(device_id = %device_id, phone = %req.phone, "Device shared to user");

    Ok(Json(ApiResponse::success_only_message("分享成功")))
}

// ==================== 辅助函数 ====================

/// 解析用户 ID
fn parse_user_id(id_str: &str) -> Result<Uuid, AppError> {
    Uuid::parse_str(id_str).map_err(|_| AppError::bad_request("Token 中的用户 ID 无效"))
}

/// 解析 UUID 参数
fn parse_uuid(id_str: &str, field: &str) -> Result<Uuid, AppError> {
    Uuid::parse_str(id_str).map_err(|_| AppError::bad_request(&format!("无效的 {}", field)))
}

/// 验证用户是否可以访问设备（必须是设备所属组织的成员）
async fn require_device_access(
    pool: &sqlx::PgPool,
    device_id: Uuid,
    user_id: Uuid,
) -> Result<(), AppError> {
    let org_id = device_repo::find_device_org_id(pool, device_id)
        .await?
        .ok_or_else(|| AppError::not_found("设备"))?;

    let is_member = device_repo::is_org_member(pool, org_id, user_id).await?;
    if !is_member {
        return Err(AppError::forbidden("无权访问该设备"));
    }

    Ok(())
}

/// 检查当前用户是否拥有指定组织角色
async fn require_org_role(
    pool: &sqlx::PgPool,
    org_id: Uuid,
    user_id: Uuid,
    allowed_roles: &[&str],
) -> Result<(), AppError> {
    let member = org_repo::find_member(pool, org_id, user_id)
        .await?
        .ok_or_else(|| AppError::forbidden("非组织成员"))?;

    if !allowed_roles.contains(&member.role.as_str()) {
        return Err(AppError::forbidden("权限不足"));
    }

    Ok(())
}
