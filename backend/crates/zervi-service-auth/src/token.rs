//! # 服务 Token 生成与验证

use anyhow::{anyhow, Result};
use chrono::{Duration, Utc};
use jsonwebtoken::{decode, encode, Algorithm, DecodingKey, EncodingKey, Header, Validation};
use serde::{Deserialize, Serialize};

/// 服务 Token Claims
#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ServiceTokenClaims {
    /// 调用方服务 ID
    pub service_id: String,
    /// 目标服务名
    pub target: String,
    /// 过期时间（Unix 时间戳）
    pub exp: i64,
    /// 签发时间（Unix 时间戳）
    pub iat: i64,
}

/// 生成服务间 Token
///
/// # Arguments
/// * `service_id` - 调用方服务 ID（如："upload-service"）
/// * `target` - 目标服务名（如："pyresparser", "paddleocr"）
/// * `secret` - 密钥（应与目标服务共享）
///
/// # Returns
/// * `Result<String>` - JWT Token 字符串
///
/// # Example
/// ```rust,ignore
/// use zervi_service_auth::generate_service_token;
/// let token = generate_service_token("upload-service", "pyresparser", "secret").unwrap();
/// ```
pub fn generate_service_token(service_id: &str, target: &str, secret: &str) -> Result<String> {
    let now = Utc::now();
    let exp = now + Duration::minutes(5); // 5分钟有效期

    let claims = ServiceTokenClaims {
        service_id: service_id.to_string(),
        target: target.to_string(),
        exp: exp.timestamp(),
        iat: now.timestamp(),
    };

    let token = encode(
        &Header::default(),
        &claims,
        &EncodingKey::from_secret(secret.as_bytes()),
    )?;

    Ok(token)
}

/// 验证服务 Token
///
/// # Arguments
/// * `token` - JWT Token
/// * `secret` - 共享密钥
/// * `expected_target` - 期望的目标服务名
pub fn verify_service_token(
    token: &str,
    secret: &str,
    expected_target: &str,
) -> Result<ServiceTokenClaims> {
    let validation = Validation::new(Algorithm::HS256);

    let token_data = decode::<ServiceTokenClaims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()),
        &validation,
    )?;

    // 验证目标服务
    if token_data.claims.target != expected_target {
        return Err(anyhow!("Target service mismatch: expected {}", expected_target));
    }

    // 验证过期时间
    if token_data.claims.exp < Utc::now().timestamp() {
        return Err(anyhow!("Token expired"));
    }

    Ok(token_data.claims)
}

/// 验证 Token 但不验证目标服务（用于中间件）
pub fn verify_service_token_any_target(token: &str, secret: &str) -> Result<ServiceTokenClaims> {
    let validation = Validation::new(Algorithm::HS256);

    let token_data = decode::<ServiceTokenClaims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()),
        &validation,
    )?;

    // 验证过期时间
    if token_data.claims.exp < Utc::now().timestamp() {
        return Err(anyhow!("Token expired"));
    }

    Ok(token_data.claims)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_generate_and_verify() {
        let secret = "test-secret";
        let token = generate_service_token("upload-service", "pyresparser", secret).unwrap();

        let claims = verify_service_token(&token, secret, "pyresparser").unwrap();
        assert_eq!(claims.service_id, "upload-service");
        assert_eq!(claims.target, "pyresparser");
    }

    #[test]
    fn test_wrong_target() {
        let secret = "test-secret";
        let token = generate_service_token("upload-service", "pyresparser", secret).unwrap();

        let result = verify_service_token(&token, secret, "wrong-service");
        assert!(result.is_err());
    }
}
