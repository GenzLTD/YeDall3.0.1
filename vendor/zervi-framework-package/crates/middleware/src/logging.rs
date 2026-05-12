//! # 请求日志中间件

use tower_http::trace::TraceLayer;
use tracing::Level;

/// 创建日志追踪层
///
/// 记录：
/// - 请求方法、路径、状态码
/// - 请求耗时
/// - 响应大小
pub fn logging_layer() -> TraceLayer<crate::MyMakeClassifier> {
    TraceLayer::new_for_http()
        .make_span_with(|request: &axum::extract::Request| {
            let method = request.method();
            let uri = request.uri();

            tracing::info_span!("request",
                method = %method,
                uri = %uri,
            )
        })
        .on_request(|_request: &axum::extract::Request, _span: &tracing::Span| {
            tracing::info!("--> {} {}", _request.method(), _request.uri());
        })
        .on_response(|response: &axum::response::Response, latency: std::time::Duration, _span: &tracing::Span| {
            let status = response.status();
            tracing::info!(
                "<-- {} {} in {:?}",
                status.as_u16(),
                if status.is_success() { "OK" } else { "ERROR" },
                latency
            );
        })
        .on_body_chunk(|chunk: &bytes::Bytes, _span: &tracing::Span| {
            tracing::debug!("body chunk: {} bytes", chunk.len());
        })
        .on_eos|_trailers: Option<&axum::http::HeaderMap>, stream_duration: std::time::Duration, _span: &tracing::Span| {
            tracing::debug!("stream ended after {:?}", stream_duration);
        }
        .on_failure(|error: &tower_http::classify::SharedClassifier<tower_http::trace::MakeClassifier>, _span: &tracing::Span| {
            tracing::error!("request failed: {:?}", error);
        })
}

// 需要定义一个简单的分类器
pub struct MyMakeClassifier;

impl tower_http::classify::MakeClassifier for MyMakeClassifier {
    type Classifier = MyClassifier;

    fn make_classifier(&self, _request: &axum::extract::Request) -> Self::Classifier {
        MyClassifier
    }
}

#[derive(Clone)]
pub struct MyClassifier;

impl tower_http::classify::Classifier for MyClassifier {
    type FailureClass = ();

    fn status_to_class(&self, status: u16) -> Self::FailureClass {
        if status >= 400 {
            ()
        } else {
            ()
        }
    }

    fn failure_reason(&self, _error: Option<&tower_http::classify::SharedClassifier<Self>>) -> Option<String> {
        None
    }
}
