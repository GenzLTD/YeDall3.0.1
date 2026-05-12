//! # 应用配置
//!
//! 统一的配置结构，整合所有配置来源

use config::{Config, ConfigError, Environment};
use serde::Deserialize;

use super::database::DatabaseConfig;
use super::server::ServerConfig;

/// Redis 配置
#[derive(Debug, Deserialize, Clone)]
pub struct RedisConfig {
    pub url: String,
    pub pool_size: Option<u32>,
}

impl Default for RedisConfig {
    fn default() -> Self {
        Self {
            url: "redis://localhost:6379".to_string(),
            pool_size: Some(10),
        }
    }
}

/// JWT 配置
#[derive(Debug, Deserialize, Clone)]
pub struct JwtConfig {
    pub secret: String,
    pub expiration: i64, // 秒
}

impl Default for JwtConfig {
    fn default() -> Self {
        Self {
            secret: "change-me-in-production".to_string(),
            expiration: 86400, // 24小时
        }
    }
}

/// 日志配置
#[derive(Debug, Deserialize, Clone)]
pub struct LogConfig {
    pub level: String,
    pub format: String,
}

impl Default for LogConfig {
    fn default() -> Self {
        Self {
            level: "info".to_string(),
            format: "json".to_string(),
        }
    }
}

/// CORS 配置
#[derive(Debug, Deserialize, Clone)]
pub struct CorsConfig {
    pub allowed_origins: Vec<String>,
    pub allowed_methods: Vec<String>,
}

impl Default for CorsConfig {
    fn default() -> Self {
        Self {
            allowed_origins: vec!["*".to_string()],
            allowed_methods: vec!["GET".to_string(), "POST".to_string(), "PUT".to_string(), "DELETE".to_string()],
        }
    }
}

/// 应用配置
#[derive(Debug, Deserialize, Clone)]
pub struct AppConfig {
    pub server: ServerConfig,
    pub database: DatabaseConfig,
    pub redis: RedisConfig,
    pub jwt: JwtConfig,
    pub log: LogConfig,
    pub cors: CorsConfig,
}

impl Default for AppConfig {
    fn default() -> Self {
        Self {
            server: ServerConfig::default(),
            database: DatabaseConfig::default(),
            redis: RedisConfig::default(),
            jwt: JwtConfig::default(),
            log: LogConfig::default(),
            cors: CorsConfig::default(),
        }
    }
}

impl AppConfig {
    /// 从多个来源加载配置
    ///
    /// 优先级（从低到高）：
    /// 1. 默认值
    /// 2. 配置文件 (config.yaml, config.json)
    /// 3. .env 文件
    /// 4. 环境变量
    pub fn load() -> Result<Self, ConfigError> {
        // 加载 .env 文件
        dotenvy::dotenv().ok();

        let config = Config::builder()
            // 1. 加载默认配置
            .set_default("server.port", 8080)?
            .set_default("server.host", "0.0.0.0")?
            .set_default("server.name", "service")?
            .set_default("server.health_path", "/health")?
            .set_default("database.url", "mysql://root:password@localhost:3306/app")?
            .set_default("database.max_connections", 10)?
            .set_default("redis.url", "redis://localhost:6379")?
            .set_default("redis.pool_size", 10)?
            .set_default("jwt.secret", "change-me-in-production")?
            .set_default("jwt.expiration", 86400)?
            .set_default("log.level", "info")?
            .set_default("log.format", "json")?
            // 2. 尝试加载配置文件
            .add_source(config::File::with_name("config").required(false))
            .add_source(config::File::with_name("config.yaml").required(false))
            .add_source(config::File::with_name("config.json").required(false))
            // 3. 从环境变量加载（覆盖前面）
            .add_source(Environment::default())
            .build()?;

        config.try_deserialize()
    }

    /// 仅加载部分配置（适用于不需要全部配置的服务）
    pub fn load_partial<T: for<'de> Deserialize<'de>>() -> Result<T, ConfigError> {
        dotenvy::dotenv().ok();

        let config = Config::builder()
            .add_source(config::File::with_name("config").required(false))
            .add_source(Environment::default())
            .build()?;

        config.try_deserialize()
    }
}

/// 简化版配置（用于小型服务）
#[derive(Debug, Deserialize, Clone)]
pub struct SimpleConfig {
    pub port: u16,
    pub database_url: String,
    pub redis_url: Option<String>,
}

impl SimpleConfig {
    pub fn load() -> Result<Self, ConfigError> {
        dotenvy::dotenv().ok();

        let config = Config::builder()
            .set_default("port", 8080)?
            .set_default("database_url", "mysql://root:password@localhost:3306/app")?
            .set_default("redis_url", "redis://localhost:6379")?
            .add_source(Environment::default())
            .build()?;

        config.try_deserialize()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_config() {
        let config = AppConfig::default();
        assert_eq!(config.server.port, 8080);
        assert_eq!(config.jwt.expiration, 86400);
    }
}
