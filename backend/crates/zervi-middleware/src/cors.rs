//! # CORS 中间件

use tower_http::cors::{Any, CorsLayer};

/// 创建 CORS 层（允许所有来源，仅用于开发）
///
/// 生产环境请使用 `cors_layer_strict()`
pub fn cors_layer() -> CorsLayer {
    CorsLayer::new()
        .allow_origin(Any)
        .allow_methods(Any)
        .allow_headers(Any)
        .expose_headers(Any)
}

/// 创建严格的 CORS 层（仅允许指定来源）
pub fn cors_layer_strict(allowed_origins: &[&str]) -> CorsLayer {
    let origins: Vec<axum::http::HeaderValue> = allowed_origins
        .iter()
        .filter_map(|origin| origin.parse().ok())
        .collect();

    CorsLayer::new()
        .allow_origin(origins)
        .allow_methods(Any)
        .allow_headers(Any)
        .expose_headers(Any)
}
