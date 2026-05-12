//! # JWT 认证中间件
//!
//! 解析 Authorization: Bearer <token>，验证签名、检查黑名单，注入 user claims 到 Extension

use axum::{
    extract::Request,
    extract::State,
    http::{header, StatusCode},
    middleware::Next,
    response::Response,
    Json,
};
use redis::AsyncCommands;
use serde_json::json;

use crate::{services::jwt, AppState};

/// JWT Claims 扩展类型（注入到 Request Extensions）
#[derive(Debug, Clone)]
pub struct AuthUser {
    pub user_id: String,
    #[allow(dead_code)]
    pub role: String,
    pub org_id: Option<String>,
}

/// JWT 认证中间件
pub async fn require_auth(
    State(state): State<AppState>,
    mut req: Request,
    next: Next,
) -> Result<Response, (StatusCode, Json<serde_json::Value>)> {
    let token = req
        .headers()
        .get(header::AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.strip_prefix("Bearer "));

    let token = match token {
        Some(t) => t,
        None => {
            return Err((
                StatusCode::UNAUTHORIZED,
                Json(json!({ "code": 401, "message": "未授权", "success": false })),
            ))
        }
    };

    let claims = jwt::verify_token(token, &state.config.jwt_secret).map_err(|_| {
        (
            StatusCode::UNAUTHORIZED,
            Json(json!({ "code": 401, "message": "Token 无效或已过期", "success": false })),
        )
    })?;

    if claims.token_type != "access" {
        return Err((
            StatusCode::UNAUTHORIZED,
            Json(json!({ "code": 401, "message": "请使用 Access Token", "success": false })),
        ));
    }

    // 检查 token 是否已被撤销（Redis 黑名单）
    let revoke_key = format!("token:revoked:{}", claims.jti);
    let mut redis = state.redis.clone();
    let revoked: Option<String> = redis.get(&revoke_key).await.unwrap_or(None);
    if revoked.is_some() {
        return Err((
            StatusCode::UNAUTHORIZED,
            Json(json!({ "code": 401, "message": "Token 已失效，请重新登录", "success": false })),
        ));
    }

    req.extensions_mut().insert(AuthUser {
        user_id: claims.sub,
        role: claims.role,
        org_id: claims.org_id,
    });

    Ok(next.run(req).await)
}
