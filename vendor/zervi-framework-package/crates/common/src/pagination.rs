//! # 分页支持
//!
//! 提供分页相关的类型定义

use serde::{Deserialize, Serialize};
use validator::Validate;

/// 分页查询参数
#[derive(Debug, Deserialize, Validate)]
pub struct PageParams {
    #[validate(range(min = 1))]
    pub page: Option<u64>,

    #[validate(range(min = 1, max = 100))]
    pub size: Option<u64>,
}

impl PageParams {
    pub fn page(&self) -> u64 {
        self.page.unwrap_or(1)
    }

    pub fn size(&self) -> u64 {
        self.size.unwrap_or(20)
    }

    pub fn offset(&self) -> u64 {
        (self.page() - 1) * self.size()
    }

    pub fn limit(&self) -> u64 {
        self.size()
    }
}

impl Default for PageParams {
    fn default() -> Self {
        Self {
            page: Some(1),
            size: Some(20),
        }
    }
}

/// 分页数据
#[derive(Debug, Serialize)]
pub struct PaginatedData<T: Serialize> {
    pub list: Vec<T>,
    pub total: u64,
    pub page: u64,
    pub size: u64,
    pub pages: u64,
}

impl<T: Serialize> PaginatedData<T> {
    pub fn new(list: Vec<T>, total: u64, page: u64, size: u64) -> Self {
        let pages = if size > 0 {
            ((total as f64) / (size as f64)).ceil() as u64
        } else {
            0
        };

        Self {
            list,
            total,
            page,
            size,
            pages,
        }
    }

    pub fn empty(page: u64, size: u64) -> Self {
        Self {
            list: Vec::new(),
            total: 0,
            page,
            size,
            pages: 0,
        }
    }

    pub fn has_next(&self) -> bool {
        self.page < self.pages
    }

    pub fn has_prev(&self) -> bool {
        self.page > 1
    }
}

/// 分页响应
#[derive(Debug, Serialize)]
pub struct PaginatedResponse<T: Serialize> {
    pub code: i32,
    pub message: String,
    pub data: PaginatedData<T>,
    pub success: bool,
}

impl<T: Serialize> PaginatedResponse<T> {
    pub fn new(list: Vec<T>, total: u64, page: u64, size: u64) -> Self {
        Self {
            code: 0,
            message: "Success".to_string(),
            data: PaginatedData::new(list, total, page, size),
            success: true,
        }
    }
}

impl<T: Serialize> IntoResponse for PaginatedResponse<T> {
    fn into_response(self) -> axum::response::Response {
        (axum::http::StatusCode::OK, axum::Json(self)).into_response()
    }
}

// ========== 便捷宏 ==========

/// 创建分页响应
#[macro_export]
macro_rules! paginate {
    ($list:expr, $total:expr, $page:expr, $size:expr) => {
        common::PaginatedResponse::new($list, $total, $page, $size)
    };
}

use axum::response::IntoResponse;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_page_params_defaults() {
        let params = PageParams::default();
        assert_eq!(params.page(), 1);
        assert_eq!(params.size(), 20);
        assert_eq!(params.offset(), 0);
    }

    #[test]
    fn test_page_params_custom() {
        let params = PageParams {
            page: Some(3),
            size: Some(10),
        };
        assert_eq!(params.page(), 3);
        assert_eq!(params.size(), 10);
        assert_eq!(params.offset(), 20);
    }

    #[test]
    fn test_paginated_data() {
        let data = PaginatedData::new(vec![1, 2, 3], 100, 1, 10);
        assert_eq!(data.pages, 10);
        assert!(data.has_next());
        assert!(!data.has_prev());
    }
}
