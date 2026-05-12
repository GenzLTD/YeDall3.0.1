//! # 数据库配置

use serde::Deserialize;

/// 数据库类型
#[derive(Debug, Deserialize, Clone, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum DatabaseType {
    Mysql,
    Postgres,
    Sqlite,
}

/// 数据库配置
#[derive(Debug, Deserialize, Clone)]
pub struct DatabaseConfig {
    /// 数据库类型
    #[serde(rename = "type")]
    pub db_type: Option<DatabaseType>,

    /// 数据库 URL
    pub url: String,

    /// 最大连接数
    pub max_connections: Option<u32>,

    /// 最小连接数
    pub min_connections: Option<u32>,

    /// 连接超时（秒）
    pub connect_timeout: Option<u64>,

    /// 连接池空闲超时（秒）
    pub idle_timeout: Option<u64>,
}

impl Default for DatabaseConfig {
    fn default() -> Self {
        Self {
            db_type: Some(DatabaseType::Mysql),
            url: "mysql://root:password@localhost:3306/app".to_string(),
            max_connections: Some(10),
            min_connections: Some(1),
            connect_timeout: Some(30),
            idle_timeout: Some(600),
        }
    }
}

impl DatabaseConfig {
    pub fn max_connections(&self) -> u32 {
        self.max_connections.unwrap_or(10)
    }

    pub fn min_connections(&self) -> u32 {
        self.min_connections.unwrap_or(1)
    }
}
