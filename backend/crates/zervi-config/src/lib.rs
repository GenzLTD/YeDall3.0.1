//! # Zervi Config - 统一配置加载
//!
//! 支持从以下来源加载配置（优先级从低到高）：
//! 1. 配置文件 (config.yaml / config.json)
//! 2. .env 文件
//! 3. 环境变量
//!
//! ## 使用示例
//!
//! ```rust,ignore
//! use zervi_config::{AppConfig, DatabaseConfig};
//!
//! let config = AppConfig::load()?;
//! println!("Server port: {}", config.server.port);
//! ```

pub mod app_config;
pub mod database;
pub mod server;

pub use app_config::AppConfig;
