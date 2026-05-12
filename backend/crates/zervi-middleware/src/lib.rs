//! # Zervi Middleware - 通用中间件
//!
//! 提供生产级 Web 服务常用的中间件：
//! - CORS 跨域支持
//! - 请求日志
//! - 响应压缩
//! - 请求限流
//! - 链路追踪
//!
//! ## 使用示例
//!
//! ```rust,ignore
//! use zervi_middleware::{cors, logging, trace};
//! use tower_http::cors::CorsLayer;
//!
//! let app = Router::new()
//!     .route("/api/*path", my_handler)
//!     .layer(cors::cors_layer())
//!     .layer(logging::logging_layer())
//!     .layer(trace::trace_layer());

pub mod cors;
pub mod logging;
pub mod compression;
pub mod rate_limit;

pub use cors::cors_layer;
pub use logging::logging_layer;
pub use compression::compression_layer;
