//! # 数据库初始化

use sqlx::postgres::PgPoolOptions;
use sqlx::PgPool;

/// 初始化 PostgreSQL 连接池（sqlx）
pub async fn init_pg(database_url: &str) -> anyhow::Result<PgPool> {
    let pool = PgPoolOptions::new()
        .max_connections(10)
        .connect(database_url)
        .await?;
    Ok(pool)
}

/// 初始化 Redis 连接管理器
pub async fn init_redis(redis_url: &str) -> anyhow::Result<redis::aio::ConnectionManager> {
    let client = redis::Client::open(redis_url)?;
    let mgr = redis::aio::ConnectionManager::new(client).await?;
    Ok(mgr)
}
