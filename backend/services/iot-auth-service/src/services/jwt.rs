//! # JWT 服务
//!
//! 负责 Access Token 和 Refresh Token 的签发与验证

use chrono::{Duration, Utc};
use jsonwebtoken::{decode, encode, DecodingKey, EncodingKey, Header, Validation};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// JWT Claims 结构
#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct Claims {
    /// 用户 ID
    pub sub: String,
    /// 用户角色
    pub role: String,
    /// Token 类型：access / refresh
    pub token_type: String,
    /// JWT ID（用于 refresh token 撤销）
    pub jti: String,
    /// 发行时间
    pub iat: i64,
    /// 过期时间
    pub exp: i64,
    /// 当前上下文组织 ID（登录时写入用户所属首个组织，供 AI / 设备等跨服务使用）
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub org_id: Option<String>,
}

/// Token 对
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TokenPair {
    pub token: String,
    pub refresh_token: String,
    pub expires_in: i64,    // Access Token 有效期（秒），对应前端 storage.js
}

/// 生成 Token 对（access + refresh）
pub fn generate_token_pair(
    user_id: &Uuid,
    role: &str,
    org_id: Option<&str>,
    jwt_secret: &str,
    access_exp_secs: i64,
    refresh_exp_secs: i64,
) -> anyhow::Result<TokenPair> {
    let now = Utc::now();
    let org = org_id.map(|s| s.to_string());

    // Access Token
    let access_claims = Claims {
        sub: user_id.to_string(),
        role: role.to_string(),
        token_type: "access".to_string(),
        jti: Uuid::new_v4().to_string(),
        iat: now.timestamp(),
        exp: (now + Duration::seconds(access_exp_secs)).timestamp(),
        org_id: org.clone(),
    };
    let access_token = encode(
        &Header::default(),
        &access_claims,
        &EncodingKey::from_secret(jwt_secret.as_bytes()),
    )?;

    // Refresh Token
    let refresh_claims = Claims {
        sub: user_id.to_string(),
        role: role.to_string(),
        token_type: "refresh".to_string(),
        jti: Uuid::new_v4().to_string(),
        iat: now.timestamp(),
        exp: (now + Duration::seconds(refresh_exp_secs)).timestamp(),
        org_id: org,
    };
    let refresh_token = encode(
        &Header::default(),
        &refresh_claims,
        &EncodingKey::from_secret(jwt_secret.as_bytes()),
    )?;

    Ok(TokenPair {
        token: access_token,
        refresh_token,
        expires_in: access_exp_secs,
    })
}

/// 验证并解析 Token
pub fn verify_token(token: &str, jwt_secret: &str) -> anyhow::Result<Claims> {
    let token_data = decode::<Claims>(
        token,
        &DecodingKey::from_secret(jwt_secret.as_bytes()),
        &Validation::default(),
    )
    .map_err(|e| anyhow::anyhow!("Token verification failed: {}", e))?;

    Ok(token_data.claims)
}
