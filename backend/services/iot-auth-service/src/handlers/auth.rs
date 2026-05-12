//! # 认证 Handler
//!
//! 实现前端 auth.js 的所有接口

use axum::{extract::State, Json};
use redis::AsyncCommands;
use serde::{Deserialize, Serialize};

use zervi_common::{ApiResponse, AppError};

use crate::{
    models::{User, UserInfo},
    services::{jwt, org_repo, sms, user_repo},
    AppState,
};

// ==================== 请求体结构 ====================

/// POST /api/auth/sms
#[derive(Debug, Deserialize)]
pub struct SendSmsReq {
    pub phone: String,
    #[serde(default = "default_login")]
    pub r#type: String,    // login / register / reset
}
fn default_login() -> String { "login".to_string() }

/// POST /api/auth/register
#[derive(Debug, Deserialize)]
pub struct RegisterReq {
    pub phone: String,
    pub code: String,
    pub nickname: Option<String>,
}

/// POST /api/auth/login
#[derive(Debug, Deserialize)]
pub struct LoginReq {
    pub phone: Option<String>,
    pub code: Option<String>,       // 手机号登录时的验证码
    #[allow(dead_code)]
    pub wechat_code: Option<String>,// 微信登录时的 code
    pub r#type: String,             // phone / wechat / quick
}

/// POST /api/auth/refresh
#[derive(Debug, Deserialize)]
pub struct RefreshReq {
    pub refresh_token: String,
}

// ==================== 响应体结构 ====================

/// 登录成功响应（对应前端 generateAuthData()）
#[derive(Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct AuthData {
    pub token: String,
    pub refresh_token: String,
    pub expires_in: i64,
    pub user_id: String,
    pub user_info: UserInfo,
}

#[derive(Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SmsData {
    pub expires_in: u64,
}

// ==================== Handler 函数 ====================

/// POST /api/auth/sms — 发送验证码
pub async fn send_sms(
    State(state): State<AppState>,
    Json(req): Json<SendSmsReq>,
) -> Result<Json<ApiResponse<SmsData>>, AppError> {
    // 简单手机号格式验证
    if req.phone.len() != 11 {
        return Err(AppError::bad_request("手机号格式错误"));
    }

    let code = if state.config.sms_mock {
        // 开发环境使用固定验证码
        state.config.sms_mock_code.clone()
    } else {
        // 生产环境调用真实短信服务
        sms::generate_code()
    };

    let mut redis = state.redis.clone();
    sms::store_code(
        &mut redis,
        &req.phone,
        &code,
        &req.r#type,
        state.config.sms_code_ttl,
    )
    .await
    .map_err(|e| AppError::internal(e.to_string()))?;

    tracing::info!(
        phone = %req.phone,
        mock = state.config.sms_mock,
        "SMS code sent (mock={})",
        state.config.sms_mock
    );

    Ok(Json(ApiResponse::success(SmsData {
        expires_in: state.config.sms_code_ttl,
    })))
}

/// POST /api/auth/register — 注册
pub async fn register(
    State(state): State<AppState>,
    Json(req): Json<RegisterReq>,
) -> Result<Json<ApiResponse<serde_json::Value>>, AppError> {
    // 验证短信验证码
    let mut redis = state.redis.clone();
    let valid = sms::verify_code(&mut redis, &req.phone, &req.code, "register")
        .await
        .map_err(|e| AppError::internal(e.to_string()))?;

    if !valid {
        return Err(AppError::InvalidVerificationCode);
    }

    // 检查手机号是否已注册
    let pg = &state.pg;
    if user_repo::find_by_phone(pg, &req.phone).await?.is_some() {
        return Err(AppError::DuplicateEntry("该手机号已注册".to_string()));
    }

    // 创建用户
    let nickname = req.nickname.unwrap_or_else(|| "物联网用户".to_string());
    let user = user_repo::create_user(pg, Some(&req.phone), &nickname, "member").await?;

    tracing::info!(user_id = %user.id, "User registered via phone");

    Ok(Json(ApiResponse::success_with_message(
        serde_json::json!({ "userId": user.id.to_string() }),
        "注册成功",
    )))
}

/// POST /api/auth/login — 登录（支持 phone / wechat / quick 三种方式）
pub async fn login(
    State(state): State<AppState>,
    Json(req): Json<LoginReq>,
) -> Result<Json<ApiResponse<AuthData>>, AppError> {
    let pg = &state.pg;

    let user: User = match req.r#type.as_str() {
        "phone" => {
            let phone = req.phone.as_deref().ok_or_else(|| AppError::bad_request("缺少手机号"))?;
            let code  = req.code.as_deref().ok_or_else(|| AppError::bad_request("缺少验证码"))?;

            // 验证短信验证码
            let mut redis = state.redis.clone();
            let valid = sms::verify_code(&mut redis, phone, code, "login")
                .await
                .map_err(|e| AppError::internal(e.to_string()))?;
            if !valid {
                return Err(AppError::InvalidVerificationCode);
            }

            // 查找或自动注册用户
            match user_repo::find_by_phone(pg, phone).await? {
                Some(u) => u,
                None => user_repo::create_user(pg, Some(phone), "物联网用户", "member").await?,
            }
        }

        "wechat" => {
            // TODO: 调用微信 code2session 换取 openid
            // 目前返回占位错误，等待微信小程序 AppID 配置
            return Err(AppError::internal("微信登录待接入，请先使用手机号或快速登录"));
        }

        "quick" => {
            // 快速登录：新建访客用户，并自动创建默认家庭组织，使 access/refresh JWT 均携带 org_id（供 AI Brain 等跨服务使用）
            let user = user_repo::create_user(pg, None, "访客用户", "member").await?;
            org_repo::create_org(
                pg,
                "我的家庭",
                Some("快速登录自动创建"),
                None,
                "home",
                user.id,
            )
            .await?;
            user
        }

        _ => return Err(AppError::bad_request("不支持的登录方式")),
    };

    let mut orgs = org_repo::find_orgs_by_user(pg, user.id).await?;
    // 自动创建默认家庭组织（兼容旧用户/旧 token）
    if orgs.is_empty() {
        let _ = org_repo::create_org(
            pg,
            "我的家庭",
            Some("自动创建"),
            None,
            "home",
            user.id,
        ).await;
        // 重新查询（并发场景下可能已被其他请求创建）
        orgs = org_repo::find_orgs_by_user(pg, user.id).await?;
    }
    let primary_org_id = orgs.into_iter().next().map(|o| o.id);

    // 生成 Token 对
    let tokens = jwt::generate_token_pair(
        &user.id,
        &user.role,
        primary_org_id.as_deref(),
        &state.config.jwt_secret,
        state.config.jwt_expiration,
        state.config.jwt_refresh_expiration,
    )
    .map_err(|e| AppError::JwtError(e.to_string()))?;

    tracing::info!(user_id = %user.id, login_type = %req.r#type, "User logged in");

    Ok(Json(ApiResponse::success(AuthData {
        user_id: user.id.to_string(),
        user_info: UserInfo::from(user),
        token: tokens.token,
        refresh_token: tokens.refresh_token,
        expires_in: tokens.expires_in,
    })))
}

/// POST /api/auth/logout — 退出登录
///
/// 将 access_token 和 refresh_token 的 jti 都写入 Redis 黑名单
pub async fn logout(
    State(state): State<AppState>,
    Json(body): Json<serde_json::Value>,
) -> Result<Json<ApiResponse<()>>, AppError> {
    let mut redis = state.redis.clone();

    // 将 access_token 加入黑名单（可选字段，前端可传当前 token）
    if let Some(at) = body.get("token").and_then(|v| v.as_str()) {
        if let Ok(claims) = jwt::verify_token(at, &state.config.jwt_secret) {
            let key = format!("token:revoked:{}", claims.jti);
            // TTL = token 剩余有效期（exp - now），最小 1 秒
            let ttl = ((claims.exp - chrono::Utc::now().timestamp()).max(1)) as usize;
            let _: () = redis.set_ex(key, "1", ttl).await.unwrap_or(());
        }
    }

    // 将 refresh_token 加入黑名单（可选字段）
    if let Some(rt) = body.get("refreshToken").and_then(|v| v.as_str()) {
        if let Ok(claims) = jwt::verify_token(rt, &state.config.jwt_secret) {
            let key = format!("token:revoked:{}", claims.jti);
            let ttl = ((claims.exp - chrono::Utc::now().timestamp()).max(1)) as usize;
            let _: () = redis.set_ex(key, "1", ttl).await.unwrap_or(());
        }
    }

    Ok(Json(ApiResponse::success_only_message("退出成功")))
}

/// POST /api/auth/refresh — 刷新 Token
///
/// 对应前端 storage.js Token 刷新逻辑（过期前 5 分钟触发）
pub async fn refresh_token(
    State(state): State<AppState>,
    Json(req): Json<RefreshReq>,
) -> Result<Json<ApiResponse<AuthData>>, AppError> {
    // 验证 refresh token
    let claims = jwt::verify_token(&req.refresh_token, &state.config.jwt_secret)
        .map_err(|_| AppError::TokenInvalid)?;

    if claims.token_type != "refresh" {
        return Err(AppError::TokenInvalid);
    }

    // 检查是否已被撤销
    let revoke_key = format!("token:revoked:{}", claims.jti);
    let mut redis = state.redis.clone();
    let revoked: Option<String> = redis.get(&revoke_key).await.unwrap_or(None);
    if revoked.is_some() {
        return Err(AppError::TokenExpired);
    }

    // 查询用户
    let pg = &state.pg;
    let user_id = uuid::Uuid::parse_str(&claims.sub)
        .map_err(|_| AppError::TokenInvalid)?;
    let user = user_repo::find_by_id(pg, user_id)
        .await?
        .ok_or_else(|| AppError::unauthorized("用户不存在"))?;

    // 撤销旧 refresh token
    let _: () = redis
        .set_ex(
            &revoke_key,
            "1",
            state.config.jwt_refresh_expiration.max(0) as usize,
        )
        .await
        .unwrap_or(());

    let mut orgs = org_repo::find_orgs_by_user(pg, user.id).await?;
    // 自动创建默认家庭组织（兼容旧用户/旧 token）
    if orgs.is_empty() {
        let _ = org_repo::create_org(
            pg,
            "我的家庭",
            Some("自动创建"),
            None,
            "home",
            user.id,
        ).await;
        // 重新查询（并发场景下可能已被其他请求创建）
        orgs = org_repo::find_orgs_by_user(pg, user.id).await?;
    }
    let primary_org_id = orgs.into_iter().next().map(|o| o.id);

    // 签发新 Token 对
    let tokens = jwt::generate_token_pair(
        &user.id,
        &user.role,
        primary_org_id.as_deref(),
        &state.config.jwt_secret,
        state.config.jwt_expiration,
        state.config.jwt_refresh_expiration,
    )
    .map_err(|e| AppError::JwtError(e.to_string()))?;

    Ok(Json(ApiResponse::success(AuthData {
        user_id: user.id.to_string(),
        user_info: UserInfo::from(user),
        token: tokens.token,
        refresh_token: tokens.refresh_token,
        expires_in: tokens.expires_in,
    })))
}

