//! # Zervi Service Auth - 服务间 JWT 认证
//!
//! 用于 Rust 微服务调用 Python 服务或其他微服务时的认证。
//!
//! ## 使用方式
//!
//! ### Rust 服务调用 Python 服务
//!
//! ```rust,ignore
//! use zervi_service_auth::{generate_service_token, http::post_with_service_token};
//! use reqwest::Client;
//!
//! let client = Client::new();
//! let token = generate_service_token("my-service", "python-service", "shared-secret")?;
//! let resp = client
//!     .post("http://python-service/api/endpoint")
//!     .header("X-Service-Token", token)
//!     .json(&body)
//!     .send()?;
//! ```
//!
//! ### Python 服务验证 Token
//!
//! ```python
//! import jwt
//!
//! def verify_token(token: str, secret: str) -> dict:
//!     return jwt.decode(token, secret, algorithms=["HS256"])
//! ```

pub mod token;
pub mod http;

pub use token::{
    generate_service_token, verify_service_token, verify_service_token_any_target,
    ServiceTokenClaims,
};
pub use http::{post_with_service_token, post_multipart_with_service_token};
