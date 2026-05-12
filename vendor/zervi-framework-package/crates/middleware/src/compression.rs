//! # 压缩中间件

use tower_http::compression::CompressionLayer;

/// 创建压缩层
///
/// 自动压缩响应（gzip, deflate, br）
pub fn compression_layer() -> CompressionLayer {
    CompressionLayer::new()
        .gzip(true, 4)
        .deflate(true)
        .br(true)
}
