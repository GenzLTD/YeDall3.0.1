// 脚手架模块较多：关闭 dead_code / 未使用 import·变量 噪声，聚焦真实逻辑迭代
#![allow(dead_code)]
#![allow(unused_imports)]
#![allow(unused_variables)]

// ============================================================
// YeDall 3.0 — AI Brain Service 入口
// 定位：平台统一的 AI 推理中枢，封装 DeepSeek V4 API
// 路由：:3003
// ============================================================

mod config;
mod error;
mod handlers;
mod models;
mod services;

use axum::{
    middleware::from_fn,
    routing::{get, post},
    Router,
};
use std::sync::Arc;
use tower_http::{compression::CompressionLayer, cors::CorsLayer, trace::TraceLayer};
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};
use zervi_looma::attach_looma_context;

pub use error::AppError;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    // ---- 初始化 tracing ----
    tracing_subscriber::registry()
        .with(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "yedall_ai_brain=info,tower_http=info".into()),
        )
        .with(tracing_subscriber::fmt::layer())
        .init();

    tracing::info!("YeDall AI Brain v3.0 starting...");

    // ---- 加载配置 ----
    let config = config::AppConfig::load()?;

    // ---- 初始化 DeepSeek 客户端 ----
    let deepseek_client = services::deepseek::DeepSeekClient::new(
        &config.deepseek.api_key,
        &config.deepseek.base_url,
        config.deepseek.model.clone(),
    );

    // ---- 初始化设备上下文管理器 ----
    let device_ctx = Arc::new(
        services::device_context::DeviceContextManager::new(
            &config.redis.url,
            config.redis.device_context_ttl_secs,
        )
        .await?,
    );

    // ---- 初始化场景执行器 ----
    let scene_executor = Arc::new(services::scene_executor::SceneExecutor::new(
        &config.iot_device.host,
        config.iot_device.port,
    ));

    // ---- 构建 App State ----
    let state = Arc::new(models::AppState {
        deepseek: deepseek_client,
        device_ctx,
        scene_executor,
        config: config.clone(),
    });

    // ---- 构建 Router ----
    let app = Router::new()
        // 健康检查
        .route("/health", get(handlers::health::health_check))
        // AI 对话（核心接口）
        .route("/api/ai/chat", post(handlers::ai::chat))
        .route("/api/ai/chat/stream", post(handlers::ai::chat_stream))
        // 设备 AI 能力
        .route(
            "/api/ai/device/:id/describe",
            get(handlers::ai::describe_device),
        )
        .route(
            "/api/ai/devices/snapshot",
            get(handlers::ai::devices_snapshot),
        )
        // 场景生成
        .route("/api/ai/scene/generate", post(handlers::ai::generate_scene))
        // 场景执行
        .route(
            "/api/ai/scene/execute",
            post(handlers::scene::execute_scene),
        )
        .route(
            "/api/ai/scene/execution/:scene_id",
            get(handlers::scene::get_execution_status),
        )
        .route(
            "/api/ai/scene/executions",
            get(handlers::scene::get_recent_executions),
        )
        // MCP 协议接口（DeepSeek-TUI 等工具接入）
        .route("/api/mcp/tools/list", get(handlers::mcp::list_tools))
        .route("/api/mcp/call", post(handlers::mcp::call_tool))
        // 会话管理
        .route(
            "/api/ai/conversation/:session_id",
            get(handlers::ai::get_conversation),
        )
        // 全局中间件
        .layer(from_fn(attach_looma_context))
        .layer(CompressionLayer::new())
        .layer(TraceLayer::new_for_http())
        .layer(
            CorsLayer::new()
                .allow_origin(tower_http::cors::Any)
                .allow_methods(tower_http::cors::Any)
                .allow_headers(tower_http::cors::Any),
        )
        .with_state(state);

    // ---- 启动服务器 ----
    let addr = format!("0.0.0.0:{}", config.server.port);
    tracing::info!("Listening on {}", addr);

    let listener = tokio::net::TcpListener::bind(&addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}
