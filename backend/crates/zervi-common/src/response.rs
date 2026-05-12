//! # API 响应封装
//!
//! 提供统一格式的 API 响应

use crate::AppError;
use axum::{http::StatusCode, response::IntoResponse, Json};
use serde::{Deserialize, Serialize};

/// API 响应结构
#[derive(Debug, Serialize, Deserialize)]
pub struct ApiResponse<T> {
    pub code: i32,
    pub message: String,
    pub data: Option<T>,
    pub success: bool,
}

impl<T: Serialize> ApiResponse<T> {
    /// 创建成功响应
    pub fn success(data: T) -> Self {
        Self {
            code: 0,
            message: "Success".to_string(),
            data: Some(data),
            success: true,
        }
    }

    /// 创建带自定义消息的成功响应
    pub fn success_with_message(data: T, message: impl Into<String>) -> Self {
        Self {
            code: 0,
            message: message.into(),
            data: Some(data),
            success: true,
        }
    }

    /// 创建错误响应
    pub fn error(code: i32, message: impl Into<String>) -> ApiResponse<()> {
        ApiResponse {
            code,
            message: message.into(),
            data: None,
            success: false,
        }
    }
}

/// 空数据响应类型别名
pub type ApiResponseEmpty = ApiResponse<()>;

impl ApiResponse<()> {
    /// 创建成功响应（无数据）
    pub fn success_only_message(message: impl Into<String>) -> ApiResponseEmpty {
        ApiResponse {
            code: 0,
            message: message.into(),
            data: None,
            success: true,
        }
    }
}

impl<T: Serialize> IntoResponse for ApiResponse<T> {
    fn into_response(self) -> axum::response::Response {
        let status = if self.success {
            StatusCode::OK
        } else {
            match self.code {
                400..=499 => StatusCode::BAD_REQUEST,
                500..=599 => StatusCode::INTERNAL_SERVER_ERROR,
                _ => StatusCode::OK,
            }
        };

        (status, Json(self)).into_response()
    }
}

// ========== 便利的类型别名 ==========

/// 成功响应类型
pub type ApiResult<T> = Result<ApiResponse<T>, AppError>;

/// 用于返回单元类型的成功响应
pub type EmptyResult = Result<ApiResponseEmpty, AppError>;

// ========== 使用宏简化响应创建 ==========

/// 创建成功响应（简化语法）
///
/// # 示例
/// ```rust,ignore
/// // 返回单个值
/// return ok!(user);
///
/// // 返回带消息
/// return ok_msg!(user, "User created");
///
/// // 返回空成功
/// return ok_only!("Operation completed");
/// ```
#[macro_export]
macro_rules! ok {
    ($data:expr) => {
        Ok(common::ApiResponse::success($data))
    };
}

#[macro_export]
macro_rules! ok_msg {
    ($data:expr, $msg:expr) => {
        Ok(common::ApiResponse::success_with_message($data, $msg))
    };
}

#[macro_export]
macro_rules! ok_only {
    ($msg:expr) => {
        Ok(common::ApiResponse::success_only_message($msg))
    };
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_success_response() {
        let resp = ApiResponse::success("test data");
        assert!(resp.success);
        assert_eq!(resp.code, 0);
        assert_eq!(resp.data, Some("test data"));
    }

    #[test]
    fn test_error_response() {
        let resp = ApiResponse::<()>::error(404, "Not found");
        assert!(!resp.success);
        assert_eq!(resp.code, 404);
    }
}
