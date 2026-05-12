//! # 服务配置

use serde::Deserialize;

/// 服务配置
#[derive(Debug, Deserialize, Clone)]
pub struct ServerConfig {
    /// HTTP 服务端口
    pub port: u16,

    /// 服务主机地址
    pub host: String,

    /// 服务名称（用于日志和注册）
    pub name: String,

    /// 健康检查路径
    pub health_path: String,
}

impl Default for ServerConfig {
    fn default() -> Self {
        Self {
            port: 8080,
            host: "0.0.0.0".to_string(),
            name: "service".to_string(),
            health_path: "/health".to_string(),
        }
    }
}

impl ServerConfig {
    pub fn address(&self) -> String {
        format!("{}:{}", self.host, self.port)
    }
}
