//! # HTTP 客户端扩展

use anyhow::Result;
use reqwest::{Client, Response};

use super::{generate_service_token, verify_service_token_any_target, ServiceTokenClaims};

/// 带服务 Token 的 HTTP POST 请求
///
/// # Example
/// ```rust,ignore
/// let resp = post_with_service_token(
///     &client,
///     "http://python-service/api/parse",
///     "my-service",
///     "pyresparser",
///     "shared-secret",
///     &serde_json::json!({"file": "data"}),
/// ).await?;
/// ```
pub async fn post_with_service_token(
    client: &Client,
    url: &str,
    service_id: &str,
    target: &str,
    secret: &str,
    json_body: &serde_json::Value,
) -> Result<Response> {
    let token = generate_service_token(service_id, target, secret)?;

    let response = client
        .post(url)
        .header("X-Service-Token", token)
        .header("Content-Type", "application/json")
        .json(json_body)
        .send()
        .await?;

    Ok(response)
}

/// 带服务 Token 的 GET 请求
pub async fn get_with_service_token(
    client: &Client,
    url: &str,
    service_id: &str,
    target: &str,
    secret: &str,
) -> Result<Response> {
    let token = generate_service_token(service_id, target, secret)?;

    let response = client
        .get(url)
        .header("X-Service-Token", token)
        .send()
        .await?;

    Ok(response)
}

/// 带服务 Token 的 multipart 请求（用于文件上传）
pub async fn post_multipart_with_service_token(
    client: &Client,
    url: &str,
    service_id: &str,
    target: &str,
    secret: &str,
    form: reqwest::multipart::Form,
) -> Result<Response> {
    let token = generate_service_token(service_id, target, secret)?;

    let response = client
        .post(url)
        .header("X-Service-Token", token)
        .multipart(form)
        .send()
        .await?;

    Ok(response)
}

/// 从请求头中提取并验证服务 Token
pub fn extract_service_token(
    headers: &::axum::http::HeaderMap,
    secret: &str,
) -> Result<ServiceTokenClaims> {
    let token = headers
        .get("X-Service-Token")
        .ok_or_else(|| anyhow::anyhow!("Missing X-Service-Token header"))?
        .to_str()?;

    verify_service_token_any_target(token, secret)
}

/// Axum 中间件提取器
pub mod axum {
    use super::*;
    use ::axum::{
        extract::{Request, State},
        http::StatusCode,
        middleware::Next,
        response::{IntoResponse, Response},
    };
    use std::sync::Arc;

    /// 服务认证中间件
    pub async fn service_auth_middleware(
        State(secret): State<Arc<String>>,
        request: Request,
        next: Next,
    ) -> Response {
        match extract_service_token(request.headers(), &secret) {
            Ok(_claims) => {
                // Token 验证通过，继续处理请求
                next.run(request).await
            }
            Err(_) => {
                // 返回 401 未授权
                (StatusCode::UNAUTHORIZED, "Invalid service token").into_response()
            }
        }
    }
}
