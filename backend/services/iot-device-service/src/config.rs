// IoT Device Service — 配置文件
// 从环境变量和配置文件加载配置

use config::{Config, ConfigError, File};
use serde::Deserialize;

#[derive(Debug, Deserialize, Clone)]
pub struct AppConfig {
    pub server: ServerConfig,
    pub database: DatabaseConfig,
    pub redis: RedisConfig,
    pub emqx: EmqxConfig,
    pub blufi: BluFiConfig,
}

#[derive(Debug, Deserialize, Clone)]
pub struct ServerConfig {
    pub port: u16,
}

#[derive(Debug, Deserialize, Clone)]
pub struct DatabaseConfig {
    pub url: String,
}

#[derive(Debug, Deserialize, Clone)]
pub struct RedisConfig {
    pub url: String,
    pub device_shadow_ttl_secs: u64,
}

#[derive(Debug, Deserialize, Clone)]
pub struct EmqxConfig {
    pub url: String,
    pub username: Option<String>,
    pub password: Option<String>,
    pub client_id: String,
}

#[derive(Debug, Deserialize, Clone)]
pub struct BluFiConfig {
    pub default_key: String,
    pub default_iv: String,
}

impl AppConfig {
    pub fn load() -> Result<Self, ConfigError> {
        let mut b = Config::builder()
            // Server
            .set_default("server.port", 3002)?
            // Database
            .set_default(
                "database.url",
                "postgres://yedall:yedall_dev_secret@localhost:5432/yedall_platform",
            )?
            // Redis
            .set_default("redis.url", "redis://127.0.0.1:6379")?
            .set_default("redis.device_shadow_ttl_secs", 3600)?
            // EMQX
            .set_default("emqx.url", "tcp://localhost:1883")?
            .set_default("emqx.client_id", "yedall-device-service")?
            // BluFi
            .set_default("blufi.default_key", "00112233445566778899aabbccddeeff")?
            .set_default("blufi.default_iv", "0102030405060708090a0b0c0d0e0f10")?
            // 配置文件
            .add_source(File::with_name("config").required(false))
            .add_source(File::with_name(".env.local").required(false))
            // 环境变量（前缀 YEDALL_DEVICE_）
            .add_source(config::Environment::with_prefix("YEDALL_DEVICE").separator("__"));

        // Docker / shell 扁平环境变量（与 docker-compose 对齐）
        if let Ok(s) = std::env::var("SERVER_PORT") {
            if let Ok(port) = s.parse::<u16>() {
                b = b.set_override("server.port", port)?;
            }
        }
        if let Ok(v) = std::env::var("DATABASE_URL") {
            b = b.set_override("database.url", v)?;
        }
        if let Ok(v) = std::env::var("REDIS_URL") {
            b = b.set_override("redis.url", v)?;
        }
        if let Ok(v) = std::env::var("EMQX_URL") {
            b = b.set_override("emqx.url", v)?;
        }

        b.build()?.try_deserialize()
    }
}
