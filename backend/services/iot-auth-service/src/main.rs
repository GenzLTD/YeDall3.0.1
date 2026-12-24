//! # IoT Auth Service
//!
//! 对应前端 iot-miniprogram/services/auth.js 所有接口：
//!
//! - POST /api/auth/sms        发送验证码
//! - POST /api/auth/register   注册
//! - POST /api/auth/login      登录（phone / wechat / quick 三种方式）
//! - POST /api/auth/logout     退出
//! - POST /api/auth/refresh    刷新 Token
//! - GET  /api/user/info       获取当前用户信息
//! - PUT  /api/user/update     更新用户信息

use std::net::SocketAddr;
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

use iot_auth_service::config::ServiceConfig;
use iot_auth_service::db::{init_pg, init_redis};
use iot_auth_service::{build_router, AppState};

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    dotenvy::dotenv().ok();
    let cfg = ServiceConfig::load()?;

    tracing_subscriber::registry()
        .with(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new(&cfg.log_level)),
        )
        .with(tracing_subscriber::fmt::layer())
        .init();

    tracing::info!("Starting iot-auth-service on port {}", cfg.server_port);

    let pg = init_pg(&cfg.database_url).await?;
    tracing::info!("PostgreSQL connected");

    sqlx::migrate!("./migrations").run(&pg).await?;
    tracing::info!("PostgreSQL migrations applied");

    let redis = init_redis(&cfg.redis_url).await?;
    tracing::info!("Redis connected");

    let state = AppState {
        pg,
        redis,
        config: cfg.clone(),
    };
    let app = build_router(state);

    let addr = SocketAddr::from(([0, 0, 0, 0], cfg.server_port));
    tracing::info!("Listening on http://{}", addr);
    tracing::info!("Health: http://{}/health", addr);

    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}
