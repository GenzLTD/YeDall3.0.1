//! # Microservice 示例
//!
//! 展示如何使用 `zervi-service-auth` 实现服务间调用认证
//!
//! 场景：Rust 服务调用 Python AI 服务
//!
//! 运行：
//! ```bash
//! cd examples/microservice
//! cargo run
//! # 模拟调用 Python 服务
//! curl http://localhost:8080/api/resume/parse
//! ```

use axum::{
    extract::State,
    routing::{get, post},
    Json, Router,
};
use reqwest::Client;
use std::net::SocketAddr;
use std::sync::Arc;
use zervi_common::{ok, AppError, ApiResponse, Result};
use zervi_service_auth::{generate_service_token, post_with_service_token};
use serde::{Deserialize, Serialize};
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

// ============ 类型定义 ============

/// 简历解析请求
#[derive(Debug, Serialize)]
struct ResumeParseRequest {
    file_url: String,
    file_type: String,
}

/// 简历解析响应
#[derive(Debug, Deserialize)]
struct ResumeParseResponse {
    name: String,
    email: Option<String>,
    phone: Option<String>,
    skills: Vec<String>,
    education: Vec<String>,
    experience: Vec<String>,
}

/// 服务配置
#[derive(Clone)]
struct AppState {
    http_client: Client,
    python_service_url: String,
    service_id: String,
    service_secret: String,
}

impl AppState {
    fn new() -> Self {
        Self {
            http_client: Client::new(),
            python_service_url: std::env::var("PYTHON_SERVICE_URL")
                .unwrap_or_else(|_| "http://localhost:5000".to_string()),
            service_id: std::env::var("SERVICE_ID")
                .unwrap_or_else(|_| "rust-service".to_string()),
            service_secret: std::env::var("SERVICE_SECRET")
                .unwrap_or_else(|_| "shared-secret-key".to_string()),
        }
    }
}

// ============ 处理器 ============

/// 健康检查
async fn health_check() -> &'static str {
    "OK"
}

/// 模拟调用 Python 服务解析简历
async fn parse_resume(
    State(state): State<AppState>,
    Json(req): Json<ResumeParseRequest>,
) -> Result<ApiResponse<ResumeParseResponse>> {
    // 构造目标 URL
    let url = format!("{}/api/parse-resume", state.python_service_url);

    tracing::info!("Calling Python service: {}", url);

    // 生成服务间 Token
    let token = generate_service_token(
        &state.service_id,
        "python-ai-service",
        &state.service_secret,
    )?;

    tracing::debug!("Generated service token: {}", token);

    // 发送请求
    let response = state
        .http_client
        .post(&url)
        .header("X-Service-Token", token)
        .header("Content-Type", "application/json")
        .json(&req)
        .send()
        .await
        .map_err(|e| AppError::bad_request(format!("Failed to call Python service: {}", e)))?;

    // 检查响应状态
    if !response.status().is_success() {
        let status = response.status();
        let body = response.text().await.unwrap_or_default();
        tracing::error!("Python service error: {} - {}", status, body);
        return Err(AppError::bad_request(format!(
            "Python service returned error: {}",
            status
        )));
    }

    // 解析响应
    let result: ResumeParseResponse = response
        .json()
        .await
        .map_err(|e| AppError::bad_request(format!("Failed to parse response: {}", e)))?;

    tracing::info!("Resume parsed successfully: {}", result.name);

    Ok(ok!(result).0)
}

/// 测试 Token 生成
async fn test_token() -> ApiResponse<String> {
    let token = generate_service_token("rust-service", "python-ai-service", "shared-secret-key")
        .unwrap_or_default();
    ok!(token)
}

/// 获取服务信息
async fn get_service_info(State(state): State<AppState>) -> ApiResponse<serde_json::Value> {
    ok!(serde_json::json!({
        "service_id": state.service_id,
        "python_service_url": state.python_service_url,
    }))
}

// ============ 主函数 ============

fn init_tracing() {
    tracing_subscriber::registry()
        .with(tracing_subscriber::EnvFilter::new("info"))
        .with(tracing_subscriber::fmt::layer())
        .init();
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    // 加载环境变量
    dotenvy::dotenv().ok();

    // 初始化日志
    init_tracing();

    tracing::info!("Starting microservice example...");

    // 创建状态
    let state = AppState::new();

    tracing::info!("Service ID: {}", state.service_id);
    tracing::info!("Python Service URL: {}", state.python_service_url);

    // 构建路由
    let app = Router::new()
        .route("/health", get(health_check))
        .route("/api/resume/parse", post(parse_resume))
        .route("/api/test-token", get(test_token))
        .route("/api/info", get(get_service_info))
        .layer(tower_http::cors::CorsLayer::permissive())
        .with_state(state);

    let port: u16 = std::env::var("PORT")
        .unwrap_or_else(|_| "8080".to_string())
        .parse()
        .unwrap_or(8080);

    let addr = SocketAddr::from(([0, 0, 0, 0], port));

    tracing::info!("🚀 Microservice listening on http://{}", addr);
    tracing::info!("📍 Health: http://{}/health", addr);
    tracing::info!("📍 Resume Parse: POST http://{}/api/resume/parse", addr);

    let listener = tokio::net::TcpListener::bind(&addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}
