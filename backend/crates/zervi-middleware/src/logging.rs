//! # 请求日志中间件

use axum::Router;
use tower::Layer;
use tower_http::trace::TraceLayer;

/// 创建日志追踪层
///
/// 记录：
/// - 请求方法、路径、状态码
/// - 请求耗时
/// - 响应大小
pub fn logging_layer() -> impl Layer<Router> + Clone {
    TraceLayer::new_for_http()
        .make_span_with(|request: &axum::extract::Request| {
            let method = request.method();
            let uri = request.uri();

            tracing::info_span!(
                "request",
                method = %method,
                uri = %uri,
            )
        })
        .on_request(|request: &axum::extract::Request, _span: &tracing::Span| {
            tracing::info!("--> {} {}", request.method(), request.uri());
        })
        .on_response(
            |response: &axum::response::Response,
             latency: std::time::Duration,
             _span: &tracing::Span| {
                let status = response.status();
                tracing::info!(
                    "<-- {} {} in {:?}",
                    status.as_u16(),
                    if status.is_success() { "OK" } else { "ERROR" },
                    latency
                );
            },
        )
        .on_body_chunk(|chunk: &axum::body::Bytes, _span: &tracing::Span| {
            tracing::debug!("body chunk: {} bytes", chunk.len());
        })
        .on_eos(
            |_trailers: Option<&axum::http::HeaderMap>,
             stream_duration: std::time::Duration,
             _span: &tracing::Span| {
                tracing::debug!("stream ended after {:?}", stream_duration);
            },
        )
        .on_failure(
            |failure: tower_http::classify::ServerErrorsFailureClass,
             latency: std::time::Duration,
             _span: &tracing::Span| {
                tracing::error!("request failed: {} after {:?}", failure, latency);
            },
        )
}
