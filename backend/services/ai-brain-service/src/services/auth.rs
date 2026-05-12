//! JWT 校验 —— 与 `iot-auth-service` 签发格式对齐（HS256 + claims）

use jsonwebtoken::{decode, DecodingKey, Validation};
use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize)]
pub struct JwtClaims {
    pub sub: String,
    pub role: String,
    pub token_type: String,
    pub jti: String,
    pub iat: i64,
    pub exp: i64,
    #[serde(default)]
    pub org_id: Option<String>,
}

pub fn verify_access_token(token: &str, secret: &str) -> Result<JwtClaims, crate::error::AppError> {
    let data = decode::<JwtClaims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()),
        &Validation::default(),
    )
    .map_err(|e| crate::error::AppError::Unauthorized(format!("Token 无效: {}", e)))?;

    if data.claims.token_type != "access" {
        return Err(crate::error::AppError::Unauthorized(
            "请使用 Access Token".into(),
        ));
    }

    Ok(data.claims)
}
