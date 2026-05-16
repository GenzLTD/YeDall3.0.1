//! # 消息中心 Handler
//!
//! 匹配前端 message.js 的 7 个后端 API 端点：
//! - GET    /messages                列表
//! - GET    /messages/{id}/detail    详情
//! - PUT    /messages/{id}/read      标记已读
//! - PUT    /messages/read-all       全部已读
//! - DELETE /messages/{id}           删除
//! - GET    /messages/unread-count   未读计数
//! - POST   /messages/{id}/handle    处理申请

use axum::{
    extract::{Extension, Path, Query, State},
    Json,
};
use serde::Deserialize;
use uuid::Uuid;

use zervi_common::{ApiResponse, AppError};

use crate::{middleware::AuthUser, services::message_repo, AppState};

// ==================== 请求结构体 ====================

/// 消息列表查询参数
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ListMessagesQuery {
    pub r#type: Option<String>,
    pub page: Option<i64>,
    pub page_size: Option<i64>,
}

/// 处理申请请求体
/// 兼容前端两种传法：
/// - { agree: true/false, reason: "..." }
/// - { action: "approve"/"reject", reason: "..." }
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HandleApplyReq {
    pub agree: Option<bool>,
    pub action: Option<String>,
    pub reason: Option<String>,
}

impl HandleApplyReq {
    fn resolve_action(&self) -> Option<String> {
        if let Some(ref action) = self.action {
            Some(action.clone())
        } else if let Some(agree) = self.agree {
            Some(if agree {
                "approve".to_string()
            } else {
                "reject".to_string()
            })
        } else {
            None
        }
    }
}

// ==================== Handler ====================

/// GET /messages — 消息列表
pub async fn get_messages(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
    Query(params): Query<ListMessagesQuery>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;
    let page = params.page.unwrap_or(1).max(1);
    let page_size = params.page_size.unwrap_or(20).clamp(1, 100);
    let type_filter = params.r#type.as_deref();

    let (list, total) =
        message_repo::find_messages(&state.pg, user_id, type_filter, page, page_size).await?;

    Ok(Json(ApiResponse::success(serde_json::json!({
        "list": list,
        "total": total,
        "page": page,
        "pageSize": page_size,
    }))))
}

/// GET /messages/{id}/detail — 消息详情
pub async fn get_message_detail(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
    Path(message_id): Path<String>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;
    let message_id: Uuid = message_id
        .parse()
        .map_err(|_| AppError::NotFound("消息不存在".into()))?;

    let detail = message_repo::find_message_by_id(&state.pg, message_id, user_id)
        .await?
        .ok_or_else(|| AppError::NotFound("消息不存在".into()))?;

    Ok(Json(ApiResponse::success(
        serde_json::to_value(detail).unwrap_or_default(),
    )))
}

/// PUT /messages/{id}/read — 标记单条已读
pub async fn mark_as_read(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
    Path(message_id): Path<String>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;
    let message_id: Uuid = message_id
        .parse()
        .map_err(|_| AppError::NotFound("消息不存在".into()))?;

    let updated = message_repo::mark_as_read(&state.pg, message_id, user_id).await?;

    Ok(Json(ApiResponse::success(
        serde_json::json!({ "updated": updated }),
    )))
}

/// PUT /messages/read-all — 标记全部已读
pub async fn mark_all_as_read(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;

    let count = message_repo::mark_all_as_read(&state.pg, user_id).await?;

    Ok(Json(ApiResponse::success(
        serde_json::json!({ "updatedCount": count }),
    )))
}

/// DELETE /messages/{id} — 删除消息
pub async fn delete_message(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
    Path(message_id): Path<String>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;
    let message_id: Uuid = message_id
        .parse()
        .map_err(|_| AppError::NotFound("消息不存在".into()))?;

    let deleted = message_repo::delete_message(&state.pg, message_id, user_id).await?;

    if deleted {
        Ok(Json(ApiResponse::success(
            serde_json::json!({ "deleted": true }),
        )))
    } else {
        Err(AppError::NotFound("消息不存在".into()))
    }
}

/// GET /messages/unread-count — 未读计数
pub async fn get_unread_count(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;

    let count = message_repo::get_unread_count(&state.pg, user_id).await?;

    Ok(Json(ApiResponse::success(
        serde_json::to_value(count).unwrap_or_default(),
    )))
}

/// POST /messages/{id}/handle — 处理申请
pub async fn handle_apply(
    State(state): State<AppState>,
    Extension(auth_user): Extension<AuthUser>,
    Path(message_id): Path<String>,
    Json(body): Json<HandleApplyReq>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    let user_id: Uuid = auth_user
        .user_id
        .parse()
        .map_err(|_| AppError::internal("invalid user id"))?;
    let message_id: Uuid = message_id
        .parse()
        .map_err(|_| AppError::NotFound("消息不存在".into()))?;

    let action = body
        .resolve_action()
        .ok_or_else(|| AppError::BadRequest("请提供 agree 或 action 参数".into()))?;

    let handled = message_repo::handle_apply(
        &state.pg,
        message_id,
        user_id,
        &action,
        body.reason.as_deref(),
    )
    .await?;

    if handled {
        Ok(Json(ApiResponse::success(
            serde_json::json!({ "handled": true }),
        )))
    } else {
        Err(AppError::BadRequest(
            "无法处理该申请（不存在/非申请类型/已处理/操作无效）".into(),
        ))
    }
}
