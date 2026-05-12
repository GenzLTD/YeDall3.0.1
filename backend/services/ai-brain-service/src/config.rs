// AI Brain Service — 配置文件
// 源自 Zervi config crate

use ::config::{Config, ConfigError, Environment, File};
use serde::Deserialize;

#[derive(Debug, Deserialize, Clone)]
pub struct AppConfig {
    pub server: ServerConfig,
    pub deepseek: DeepSeekConfig,
    pub redis: RedisConfig,
    pub database: DatabaseConfig,
    pub iot_device: IotDeviceConfig,
    /// 与 iot-auth-service `JWT_SECRET` 一致，用于校验前端 Bearer Token
    #[serde(default = "default_jwt_secret")]
    pub jwt_secret: String,
}

fn default_jwt_secret() -> String {
    "yedall-dev-jwt-secret-change-in-prod".into()
}

#[derive(Debug, Deserialize, Clone)]
pub struct IotDeviceConfig {
    pub host: String,
    pub port: u16,
}

#[derive(Debug, Deserialize, Clone)]
pub struct ServerConfig {
    pub port: u16,
}

#[derive(Debug, Deserialize, Clone)]
pub struct DeepSeekConfig {
    pub api_key: String,
    pub base_url: String,
    pub model: String,
    pub model_pro: String,
    pub model_flash: String,
    pub timeout_secs: u64,
    pub max_tokens: usize,
}

#[derive(Debug, Deserialize, Clone)]
pub struct RedisConfig {
    pub url: String,
    pub device_context_ttl_secs: u64,
}

#[derive(Debug, Deserialize, Clone)]
pub struct DatabaseConfig {
    pub url: String,
}

impl AppConfig {
    pub fn load() -> Result<Self, ConfigError> {
        let mut b = Config::builder()
            .set_default("server.port", 3003)?
            .set_default("deepseek.api_key", "")?
            .set_default("deepseek.base_url", "https://api.deepseek.com")?
            .set_default("deepseek.model", "deepseek-chat")?
            .set_default("deepseek.model_pro", "deepseek-v4-pro")?
            .set_default("deepseek.model_flash", "deepseek-v4-flash")?
            .set_default("deepseek.timeout_secs", 120)?
            .set_default("deepseek.max_tokens", 4096)?
            .set_default("redis.url", "redis://127.0.0.1:6379")?
            .set_default("redis.device_context_ttl_secs", 3600)?
            .set_default("database.url", "")?
            .set_default("iot_device.host", "127.0.0.1")?
            .set_default("iot_device.port", 3002)?
            .set_default("jwt_secret", default_jwt_secret())?
            .add_source(File::with_name("config").required(false))
            .add_source(File::with_name(".env.local").required(false))
            .add_source(Environment::with_prefix("YEDALL_AI").separator("__"));

        // Docker / shell 扁平环境变量（与 infra/docker/docker-compose 对齐）
        if let Ok(s) = std::env::var("SERVER_PORT") {
            if let Ok(port) = s.parse::<u16>() {
                b = b.set_override("server.port", port)?;
            }
        }
        if let Ok(v) = std::env::var("DEEPSEEK_API_KEY") {
            b = b.set_override("deepseek.api_key", v)?;
        }
        if let Ok(v) = std::env::var("DEEPSEEK_BASE_URL") {
            b = b.set_override("deepseek.base_url", v)?;
        }
        if let Ok(v) = std::env::var("DEEPSEEK_MODEL") {
            b = b.set_override("deepseek.model", v)?;
        }
        if let Ok(v) = std::env::var("DEEPSEEK_MODEL_PRO") {
            b = b.set_override("deepseek.model_pro", v)?;
        }
        if let Ok(v) = std::env::var("DEEPSEEK_MODEL_FLASH") {
            b = b.set_override("deepseek.model_flash", v)?;
        }
        if let Ok(v) = std::env::var("REDIS_URL") {
            b = b.set_override("redis.url", v)?;
        }
        if let Ok(v) = std::env::var("DATABASE_URL") {
            b = b.set_override("database.url", v)?;
        }
        if let Ok(s) = std::env::var("DEVICE_CONTEXT_CACHE_TTL") {
            if let Ok(secs) = s.parse::<u64>() {
                b = b.set_override("redis.device_context_ttl_secs", secs)?;
            }
        }
        if let Ok(v) = std::env::var("IOT_DEVICE_HOST") {
            b = b.set_override("iot_device.host", v)?;
        }
        if let Ok(s) = std::env::var("IOT_DEVICE_PORT") {
            if let Ok(port) = s.parse::<u16>() {
                b = b.set_override("iot_device.port", port)?;
            }
        }
        if let Ok(v) = std::env::var("JWT_SECRET") {
            b = b.set_override("jwt_secret", v)?;
        }

        b.build()?.try_deserialize()
    }
}
