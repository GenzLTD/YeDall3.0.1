//! # Minimal Service - 最简单的服务示例
//!
//! 展示如何使用 zervi-framework 快速创建一个微服务
//!
//! 运行：
//! ```bash
//! cd examples/minimal-service
//! cargo run
//! # 访问 http://localhost:8080/health
//! # 访问 http://localhost:8080/api/hello
//! ```

use axum::{
    routing::{get, post},
    Json, Router,
};
use zervi_common::{ok, ApiResponse};
use zervi_config::SimpleConfig;
use std::net::SocketAddr;
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

// ============ 路由处理器 ============

/// 健康检查
async fn health_check() -> &'static str {
    "OK"
}

/// 简单返回
async fn hello() -> ApiResponse<&'static str> {
    ok!("Hello from minimal service!")
}

/// 带参数的请求
async fn greet(Json(params): Json<GreetParams>) -> ApiResponse<String> {
    let name = &params.name;
    let greeting = format!("Hello, {}!", name);
    ok!(greeting)
}

#[derive(serde::Deserialize)]
struct GreetParams {
    name: String,
}

// ============ 应用设置 ============

#[derive(Clone)]
struct AppState {
    service_name: String,
    version: String,
}

impl AppState {
    fn new() -> Self {
        Self {
            service_name: "minimal-service".to_string(),
            version: env!("CARGO_PKG_VERSION").to_string(),
        }
    }
}

fn init_tracing() {
    tracing_subscriber::registry()
        .with(tracing_subscriber::EnvFilter::new("info"))
        .with(tracing_subscriber::fmt::layer())
        .init();
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    // 加载配置
    let config = SimpleConfig::load()?;

    // 初始化日志
    init_tracing();

    tracing::info!("Starting minimal service...");

    // 创建应用状态
    let state = AppState::new();

    // 构建路由
    let app = Router::new()
        .route("/health", get(health_check))
        .route("/api/hello", get(hello))
        .route("/api/greet", post(greet))
        .with_state(state);

    // 启动地址
    let addr = SocketAddr::from(([0, 0, 0, 0], config.port));

    tracing::info!("🚀 Server listening on http://{}", addr);
    tracing::info!("📍 Health: http://{}/health", addr);
    tracing::info!("📍 API: http://{}/api/hello", addr);

    // 启动服务器
    let listener = tokio::net::TcpListener::bind(&addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}
