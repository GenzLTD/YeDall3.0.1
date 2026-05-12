//! # Zervi Common - 通用类型定义
//!
//! 提供微服务开发所需的通用类型：
//! - `AppError` - 统一错误处理
//! - `Result<T>` - 统一结果类型
//! - `ApiResponse<T>` - API 响应封装
//! - `PaginatedResponse<T>` - 分页响应
//!
//! ## 使用示例
//!
//! ```rust
//! use common::{AppError, Result, ApiResponse};
//!
//! fn my_function() -> Result<String> {
//!     Err(AppError::NotFound("User not found".into()))
//! }
//! ```

pub mod error;
pub mod response;
pub mod pagination;

pub use error::{AppError, Result};
pub use response::{ApiResponse, ApiResponseEmpty};
pub use pagination::{PaginatedData, PaginatedResponse, PageParams};
