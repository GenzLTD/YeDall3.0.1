//! 可选 Axum 中间件：注入 `LoomaRequestContext`（由请求头解析驻留区）

use crate::region::DataRegion;

/// 从网关 / BFF 传入的粗粒度上下文（便于后续在 handler 中参与策略）
#[derive(Debug, Clone, Default)]
pub struct LoomaRequestContext {
    pub data_region: Option<DataRegion>,
}

impl LoomaRequestContext {
    pub fn from_headers(headers: &axum::http::HeaderMap) -> Self {
        let data_region = headers
            .get("x-data-region")
            .or_else(|| headers.get("X-Data-Region"))
            .and_then(|v| v.to_str().ok())
            .and_then(DataRegion::parse);
        Self { data_region }
    }
}

use axum::body::Body;
use axum::extract::Request;
use axum::middleware::Next;
use axum::response::Response;

/// Axum `from_fn` 用中间件：解析 `X-Data-Region` 并写入 [`LoomaRequestContext`]
pub async fn attach_looma_context(mut req: Request<Body>, next: Next) -> Response {
    let ctx = LoomaRequestContext::from_headers(req.headers());
    req.extensions_mut().insert(ctx);
    next.run(req).await
}
