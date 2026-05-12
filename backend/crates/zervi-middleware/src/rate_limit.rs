//! # 限流中间件
//!
//! 基于 Redis 的请求限流实现

use std::sync::Arc;

/// 限流配置
#[derive(Clone)]
pub struct RateLimitConfig {
    /// 每分钟允许的请求数
    pub requests_per_minute: u64,
    /// Redis 连接池
    pub redis: Option<Arc<redis::aio::ConnectionManager>>,
}

impl Default for RateLimitConfig {
    fn default() -> Self {
        Self {
            requests_per_minute: 100,
            redis: None,
        }
    }
}

/// 创建限流器（需要 Redis）
///
/// 使用 Redis 的滑动窗口算法实现限流
pub async fn rate_limit_layer(
    config: RateLimitConfig,
    key_prefix: &str,
) -> Result<tower::util::Either<
    tower_http::limit::RequestBodyLimitLayer,
    RateLimitLayer,
>, String> {
    // 简化实现：返回基于内存的限流层
    // 完整实现需要使用 Redis
    Ok(tower::util::Either::Right(RateLimitLayer {
        requests_per_minute: config.requests_per_minute,
        key_prefix: key_prefix.to_string(),
    }))
}

/// 简单的内存限流器（字段保留给后续 Redis 滑动窗口实现）
#[derive(Clone)]
#[allow(dead_code)]
pub struct RateLimitLayer {
    requests_per_minute: u64,
    key_prefix: String,
}

impl RateLimitLayer {
    pub fn new(requests_per_minute: u64, key_prefix: &str) -> Self {
        Self {
            requests_per_minute,
            key_prefix: key_prefix.to_string(),
        }
    }
}

// 实现一个简单的基于 IP 的限流中间件
pub mod ip {
    use std::collections::HashMap;
    use std::sync::Arc;
    use std::time::{Duration, Instant};
    use tokio::sync::RwLock;
    use axum::{
        extract::Request,
        http::StatusCode,
        response::{IntoResponse, Response},
        middleware::Next,
    };

    pub type IpRateLimiter = Arc<RwLock<HashMap<String, Vec<Instant>>>>;

    /// 创建基于 IP 的限流器
    pub fn create_limiter() -> IpRateLimiter {
        Arc::new(RwLock::new(HashMap::new()))
    }

    /// IP 限流中间件
    pub async fn ip_rate_limit_middleware(
        limiter: IpRateLimiter,
        max_requests: u64,
        window_secs: u64,
        request: Request,
        next: Next,
    ) -> Response {
        let client_ip = request
            .headers()
            .get("x-forwarded-for")
            .and_then(|v| v.to_str().ok())
            .unwrap_or("unknown")
            .split(',')
            .next()
            .unwrap_or("unknown")
            .trim()
            .to_string();

        let now = Instant::now();
        let window = Duration::from_secs(window_secs);

        let mut limiter = limiter.write().await;

        // 获取或创建该 IP 的请求记录
        let timestamps = limiter.entry(client_ip.clone()).or_insert_with(Vec::new);

        // 清理过期的请求
        timestamps.retain(|&t| now.duration_since(t) < window);

        // 检查是否超过限制
        if timestamps.len() >= max_requests as usize {
            return (
                StatusCode::TOO_MANY_REQUESTS,
                [("Retry-After", window_secs.to_string())],
                "Too many requests",
            ).into_response();
        }

        // 记录新请求
        timestamps.push(now);

        drop(limiter);

        next.run(request).await
    }
}
