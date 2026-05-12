//! # 组织 Handler
//!
//! 实现前端 `services/org.js` 的所有接口

use axum::{
    extract::{Extension, Path, Query, State},
    Json,
};
use serde::Deserialize;
use uuid::Uuid;

use zervi_common::{ApiResponse, AppError};

use crate::{
    middleware::AuthUser,
    models::org::{OrgInfo, OrgMemberInfo},
    services::{message_repo, org_repo},
    AppState,
};

// ==================== 请求体结构 ====================

/// GET /api/orgs/detail?orgId=xxx
#[derive(Debug, Deserialize)]
pub struct GetOrgDetailReq {
    pub org_id: String,
}

/// GET /api/orgs/members?orgId=xxx
#[derive(Debug, Deserialize)]
pub struct GetOrgMembersReq {
    pub org_id: String,
}

/// POST /api/orgs/create
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CreateOrgReq {
    pub name: String,
    pub description: Option<String>,
    pub avatar: Option<String>,
    #[serde(default = "default_home")]
    pub org_type: String,
}
fn default_home() -> String { "home".to_string() }

/// PUT /api/orgs/:orgId
#[derive(Debug, Deserialize)]
pub struct UpdateOrgReq {
    pub name: Option<String>,
    pub description: Option<String>,
    pub avatar: Option<String>,
    pub org_type: Option<String>,
}

/// POST /api/orgs/addMember
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AddMemberReq {
    pub org_id: String,
    pub phone: String,
    #[serde(default = "default_member")]
    pub role: String,
}
fn default_member() -> String { "member".to_string() }

/// POST /api/orgs/removeMember
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RemoveMemberReq {
    pub org_id: String,
    pub user_id: String,
}

/// POST /api/orgs/updateRole
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct UpdateRoleReq {
    pub org_id: String,
    pub user_id: String,
    pub role: String,
}

/// POST /api/orgs/leave
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct LeaveOrgReq {
    pub org_id: String,
}

// ==================== Handler 函数 ====================

/// GET /api/orgs — 获取我的组织列表
pub async fn get_my_orgs(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
) -> Result<Json<ApiResponse<Vec<OrgInfo>>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let orgs = org_repo::find_orgs_by_user(&state.pg, user_id).await?;
    Ok(Json(ApiResponse::success(orgs)))
}

/// GET /api/orgs/detail?orgId=xxx — 获取组织详情
pub async fn get_org_detail(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Query(req): Query<GetOrgDetailReq>,
) -> Result<Json<ApiResponse<OrgInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&req.org_id, "orgId")?;
    let org = org_repo::find_org_by_id(&state.pg, org_id, user_id)
        .await?
        .ok_or_else(|| AppError::not_found("组织"))?;
    Ok(Json(ApiResponse::success(org)))
}

/// POST /api/orgs/create — 创建组织
pub async fn create_org(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<CreateOrgReq>,
) -> Result<Json<ApiResponse<OrgInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;

    // 验证组织类型
    let valid_types = ["home", "office", "industrial", "commercial", "other"];
    if !valid_types.contains(&req.org_type.as_str()) {
        return Err(AppError::bad_request("无效的组织类型"));
    }

    let org = org_repo::create_org(
        &state.pg,
        &req.name,
        req.description.as_deref(),
        req.avatar.as_deref(),
        &req.org_type,
        user_id,
    )
    .await?;

    tracing::info!(org_id = %org.id, owner = %user_id, "Organization created");

    // 返回带角色信息的 OrgInfo
    let org_info = org_repo::find_org_by_id(&state.pg, org.id, user_id)
        .await?
        .ok_or_else(|| AppError::internal("创建组织后查询失败"))?;

    Ok(Json(ApiResponse::success_with_message(org_info, "创建成功")))
}

/// PUT /api/orgs/:orgId — 更新组织信息
pub async fn update_org(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(org_id_str): Path<String>,
    Json(req): Json<UpdateOrgReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&org_id_str, "orgId")?;

    // 权限检查：owner 或 admin 才能修改
    require_org_role(&state.pg, org_id, user_id, &["owner", "admin"]).await?;

    // 验证组织类型
    if let Some(ref org_type) = req.org_type {
        let valid_types = ["home", "office", "industrial", "commercial", "other"];
        if !valid_types.contains(&org_type.as_str()) {
            return Err(AppError::bad_request("无效的组织类型"));
        }
    }

    org_repo::update_org(
        &state.pg,
        org_id,
        req.name.as_deref(),
        req.description.as_deref(),
        req.avatar.as_deref(),
        req.org_type.as_deref(),
    )
    .await?;

    Ok(Json(ApiResponse::success_only_message("更新成功")))
}

/// DELETE /api/orgs/:orgId — 删除组织
pub async fn delete_org(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(org_id_str): Path<String>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&org_id_str, "orgId")?;

    // 只有 owner 才能删除组织
    let member = org_repo::find_member(&state.pg, org_id, user_id)
        .await?
        .ok_or_else(|| AppError::forbidden("非组织成员"))?;

    if member.role != "owner" {
        return Err(AppError::forbidden("只有组织所有者才能删除组织"));
    }

    org_repo::delete_org(&state.pg, org_id).await?;
    tracing::info!(org_id = %org_id, "Organization deleted");

    Ok(Json(ApiResponse::success_only_message("删除成功")))
}

/// GET /api/orgs/members?orgId=xxx — 获取组织成员列表
pub async fn get_org_members(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Query(req): Query<GetOrgMembersReq>,
) -> Result<Json<ApiResponse<Vec<OrgMemberInfo>>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&req.org_id, "orgId")?;

    // 必须是组织成员才能查看成员列表
    org_repo::find_member(&state.pg, org_id, user_id)
        .await?
        .ok_or_else(|| AppError::forbidden("非组织成员"))?;

    let members = org_repo::find_members_by_org(&state.pg, org_id).await?;
    Ok(Json(ApiResponse::success(members)))
}

/// POST /api/orgs/addMember — 添加组织成员
pub async fn add_org_member(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<AddMemberReq>,
) -> Result<Json<ApiResponse<OrgMemberInfo>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&req.org_id, "orgId")?;

    // 权限检查：owner 或 admin 才能添加成员
    require_org_role(&state.pg, org_id, user_id, &["owner", "admin"]).await?;

    // 验证角色
    let valid_roles = ["admin", "member", "guest"];
    if !valid_roles.contains(&req.role.as_str()) {
        return Err(AppError::bad_request("无效的成员角色"));
    }

    let member_info = org_repo::add_member_by_phone(&state.pg, org_id, &req.phone, &req.role)
        .await
        .map_err(|e| {
            // sqlx::RowNotFound 表示手机号用户不存在
            let msg = e.to_string();
            if msg.contains("no rows") || msg.contains("RowNotFound") {
                AppError::not_found("该手机号用户")
            } else {
                AppError::internal(msg)
            }
        })?;

    tracing::info!(org_id = %org_id, new_user = %member_info.user_id, role = %req.role, "Member added");

    // 向新成员发送通知
    let new_member_id = Uuid::parse_str(&member_info.user_id).ok();
    if let Some(target_id) = new_member_id {
        let org_name = org_repo::find_org_by_id(&state.pg, org_id, user_id)
            .await
            .ok()
            .flatten()
            .map(|o| o.name.clone())
            .unwrap_or_else(|| "组织".to_string());

        let _ = message_repo::create_message(
            &state.pg,
            target_id,
            "personal",
            Some("invite_org"),
            &format!("你已被添加到组织「{}」", org_name),
            Some(&format!("你已被 {} 添加为组织「{}」的{}", auth.user_id, org_name, req.role)),
            Some(org_id),
            Some("org"),
        ).await;
    }

    Ok(Json(ApiResponse::success_with_message(member_info, "添加成功")))
}

/// POST /api/orgs/removeMember — 移除组织成员
pub async fn remove_org_member(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<RemoveMemberReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&req.org_id, "orgId")?;
    let target_user_id = parse_uuid(&req.user_id, "userId")?;

    // 权限检查：owner 或 admin 才能移除成员
    require_org_role(&state.pg, org_id, user_id, &["owner", "admin"]).await?;

    // 不能移除 owner
    let target = org_repo::find_member(&state.pg, org_id, target_user_id)
        .await?
        .ok_or_else(|| AppError::not_found("该成员"))?;

    if target.role == "owner" {
        return Err(AppError::forbidden("不能移除组织所有者"));
    }

    // admin 不能移除 admin，只有 owner 能移除 admin
    if target.role == "admin" {
        let operator = org_repo::find_member(&state.pg, org_id, user_id)
            .await?
            .ok_or_else(|| AppError::forbidden("非组织成员"))?;
        if operator.role != "owner" {
            return Err(AppError::forbidden("只有所有者才能移除管理员"));
        }
    }

    org_repo::remove_member(&state.pg, org_id, target_user_id).await?;

    // 通知被移除的成员
    let org_name = org_repo::find_org_by_id(&state.pg, org_id, user_id)
        .await
        .ok()
        .flatten()
        .map(|o| o.name.clone())
        .unwrap_or_else(|| "组织".to_string());

    let _ = message_repo::create_message(
        &state.pg,
        target_user_id,
        "system",
        Some("member_leave"),
        &format!("你已被移出组织「{}」", org_name),
        Some(&format!("你已被移出组织「{}」", org_name)),
        Some(org_id),
        Some("org"),
    ).await;

    Ok(Json(ApiResponse::success_only_message("移除成功")))
}

/// POST /api/orgs/updateRole — 更新成员角色
pub async fn update_member_role(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<UpdateRoleReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&req.org_id, "orgId")?;
    let target_user_id = parse_uuid(&req.user_id, "userId")?;

    // 只有 owner 才能修改角色
    let operator = org_repo::find_member(&state.pg, org_id, user_id)
        .await?
        .ok_or_else(|| AppError::forbidden("非组织成员"))?;

    if operator.role != "owner" {
        return Err(AppError::forbidden("只有所有者才能修改成员角色"));
    }

    // 不能修改 owner 角色
    let target = org_repo::find_member(&state.pg, org_id, target_user_id)
        .await?
        .ok_or_else(|| AppError::not_found("该成员"))?;

    if target.role == "owner" {
        return Err(AppError::forbidden("不能修改所有者角色"));
    }

    // 验证新角色
    let valid_roles = ["admin", "member", "guest"];
    if !valid_roles.contains(&req.role.as_str()) {
        return Err(AppError::bad_request("无效的角色"));
    }

    org_repo::update_member_role(&state.pg, org_id, target_user_id, &req.role).await?;
    Ok(Json(ApiResponse::success_only_message("角色更新成功")))
}

/// POST /api/orgs/leave — 离开组织
pub async fn leave_org(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Json(req): Json<LeaveOrgReq>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&req.org_id, "orgId")?;

    let left = org_repo::leave_org(&state.pg, org_id, user_id)
        .await
        .map_err(|e| {
            let msg = e.to_string();
            if msg.contains("no rows") || msg.contains("RowNotFound") {
                AppError::not_found("成员关系")
            } else {
                AppError::internal(msg)
            }
        })?;

    if !left {
        return Err(AppError::forbidden("组织所有者不能直接离开，请先转让组织"));
    }

    Ok(Json(ApiResponse::success_only_message("已离开组织")))
}

/// DELETE /api/orgs/:orgId/exit — 退出组织（owner 转让后退出）
pub async fn exit_org(
    State(state): State<AppState>,
    Extension(auth): Extension<AuthUser>,
    Path(org_id_str): Path<String>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let user_id = parse_user_id(&auth.user_id)?;
    let org_id = parse_uuid(&org_id_str, "orgId")?;

    // 直接移除成员关系（适用于已转让所有权的场景）
    org_repo::remove_member(&state.pg, org_id, user_id).await?;
    Ok(Json(ApiResponse::success_only_message("已退出组织")))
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

/// 检查当前用户是否拥有指定角色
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
