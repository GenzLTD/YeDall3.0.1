//! # Zervi Template - 服务启动模板
//!
//! 提供微服务启动的标准流程模板
//!
//! ## 特性
//!
//! - 标准化日志初始化
//! - 统一配置加载
//! - 数据库连接管理
//! - Redis 连接管理
//! - 优雅关闭处理
//!
//! ## 使用示例
//!
//! ```rust,ignore
//! use zervi_template::{AppBuilder, AppState};
//! use zervi_config::AppConfig;
//! use sea_orm::Database;
//! use redis::aio::ConnectionManager;
//!
//! #[derive(Clone)]
//! pub struct MyState {
//!     pub db: sea_orm::DatabaseConnection,
//!     pub redis: ConnectionManager,
//! }
//!
//! #[tokio::main]
//! async fn main() -> anyhow::Result<()> {
//!     let config = AppConfig::load()?;
//!
//!     let state = MyState {
//!         db: Database::connect(&config.database.url).await?,
//!         redis: ConnectionManager::new(redis::Client::open(&config.redis.url)?).await?,
//!     };
//!
//!     AppBuilder::new(config)
//!         .with_state(state)
//!         .build_router(|router| router.route("/health", axum::routing::get(health_check)))
//!         .run()
//!         .await
//! }
//!
//! async fn health_check() -> &'static str {
//!     "OK"
//! }
//! ```

pub mod app_builder;
pub mod graceful_shutdown;

pub use app_builder::AppBuilder;
