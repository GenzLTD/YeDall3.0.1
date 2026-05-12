//! # 用户信息 Handler
//!
//! 实现前端 `services/user.js` 对应接口；`/api/user/*` 需携带 Access Token。

use axum::{
    extract::{Extension, State},
    Json,
};
use serde::Deserialize;

use zervi_common::{ApiResponse, AppError};

use crate::{
    middleware::AuthUser,
    models::UserInfo,
    services::user_repo,
    AppState,
};

/// PUT /api/user/update — 更新用户信息
#[derive(Debug, Deserialize)]
pub struct UpdateUserReq {
    pub nickname: Option<String>,
    pub avatar: Option<String>,
    pub email: Option<String>,
}

/// POST /api/user/avatar — 更新头像
#[derive(Debug, Deserialize)]
pub struct UpdateAvatarReq {
    pub avatar: String,
}

/// GET /api/user/info — 获取当前用户信息
///
/// 需要 `Authorization: Bearer <token>`，由中间件注入 `AuthUser`。
pub async fn get_user_info(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
) -> Result<Json<ApiResponse<UserInfo>>, AppError> {
    let user_id = uuid::Uuid::parse_str(&auth.user_id)
        .map_err(|_| AppError::bad_request("Token 中的用户 ID 无效"))?;

    let pg = &state.pg;
    let user = user_repo::find_by_id(pg, user_id)
        .await?
        .ok_or_else(|| AppError::not_found("用户"))?;

    Ok(Json(ApiResponse::success(UserInfo::from(user))))
}

/// PUT /api/user/update — 更新用户信息
pub async fn update_user_info(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<UpdateUserReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = uuid::Uuid::parse_str(&auth.user_id)
        .map_err(|_| AppError::bad_request("Token 中的用户 ID 无效"))?;

    let pg = &state.pg;
    user_repo::update_user(
        pg,
        user_id,
        req.nickname.as_deref(),
        req.avatar.as_deref(),
        req.email.as_deref(),
    )
    .await?;

    Ok(Json(ApiResponse::success_only_message("更新成功")))
}

/// POST /api/user/avatar — 更新头像
pub async fn update_avatar(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<UpdateAvatarReq>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id = uuid::Uuid::parse_str(&auth.user_id)
        .map_err(|_| AppError::bad_request("Token 中的用户 ID 无效"))?;

    let pg = &state.pg;
    user_repo::update_user(pg, user_id, None, Some(&req.avatar), None)
        .await?;

    Ok(Json(ApiResponse::success(serde_json::json!({
        "avatar": req.avatar
    }))))
}
