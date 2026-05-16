//! # 服务配置
//!
//! 从环境变量加载，对应 .env.example

use serde::Deserialize;

#[derive(Debug, Clone, Deserialize)]
pub struct ServiceConfig {
    /// 服务端口，默认 3000
    #[serde(default = "default_port")]
    pub server_port: u16,

    /// PostgreSQL URL
    #[serde(default = "default_database_url")]
    pub database_url: String,

    /// Redis URL
    #[serde(default = "default_redis_url")]
    pub redis_url: String,

    /// JWT 签名密钥
    #[serde(default = "default_jwt_secret")]
    pub jwt_secret: String,

    /// Access Token 有效期（秒），默认 2 小时
    #[serde(default = "default_jwt_expiration")]
    pub jwt_expiration: i64,

    /// Refresh Token 有效期（秒），默认 7 天
    #[serde(default = "default_jwt_refresh_expiration")]
    pub jwt_refresh_expiration: i64,

    /// 日志级别
    #[serde(default = "default_log_level")]
    pub log_level: String,

    /// 是否使用 Mock 短信（开发环境 true）
    #[serde(default = "default_sms_mock")]
    pub sms_mock: bool,

    /// Mock 短信验证码
    #[serde(default = "default_sms_mock_code")]
    pub sms_mock_code: String,

    /// 验证码有效期（秒），默认 5 分钟
    #[serde(default = "default_sms_code_ttl")]
    pub sms_code_ttl: u64,
}

impl ServiceConfig {
    pub fn load() -> anyhow::Result<Self> {
        dotenvy::dotenv().ok();

        let cfg = config::Config::builder()
            .set_default("server_port", 3000)?
            .set_default("database_url", default_database_url())?
            .set_default("redis_url", default_redis_url())?
            .set_default("jwt_secret", default_jwt_secret())?
            .set_default("jwt_expiration", 7200i64)?
            .set_default("jwt_refresh_expiration", 604800i64)?
            .set_default("log_level", "debug")?
            .set_default("sms_mock", true)?
            .set_default("sms_mock_code", "123456")?
            .set_default("sms_code_ttl", 300u64)?
            .add_source(config::File::with_name("config").required(false))
            .add_source(config::Environment::default())
            .build()?;

        Ok(cfg.try_deserialize()?)
    }
}

fn default_port() -> u16 {
    3000
}
fn default_database_url() -> String {
    "postgres://iot:iot_dev_secret@localhost:5432/iot_platform".to_string()
}
fn default_redis_url() -> String {
    "redis://localhost:6379".to_string()
}
fn default_jwt_secret() -> String {
    "iot-dev-jwt-secret-change-in-prod".to_string()
}
fn default_jwt_expiration() -> i64 {
    7200
}
fn default_jwt_refresh_expiration() -> i64 {
    604800
}
fn default_log_level() -> String {
    "debug".to_string()
}
fn default_sms_mock() -> bool {
    true
}
fn default_sms_mock_code() -> String {
    "123456".to_string()
}
fn default_sms_code_ttl() -> u64 {
    300
}
