//! # Web API 示例
//!
//! 展示完整的 CRUD API 实现，包含：
//! - 统一响应格式
//! - 分页查询
//! - 数据验证
//! - CORS 支持
//!
//! 运行：
//! ```bash
//! cd examples/web-api
//! cargo run
//! # POST http://localhost:8080/api/users
//! # GET http://localhost:8080/api/users?page=1&size=10
//! ```

use axum::{
    extract::{Query, State},
    routing::{delete, get, post, put},
    Json, Router,
};
use sea_orm::Database;
use serde::{Deserialize, Serialize};
use validator::Validate;
use zervi_common::{ok, AppError, PaginatedData, PaginatedResponse, PageParams, Result};
use std::net::SocketAddr;
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};
use uuid::Uuid;

mod in_memory_db; // 使用内存数据库演示

use in_memory_db::UserStore;

// ============ 数据模型 ============

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct User {
    pub id: String,
    pub name: String,
    pub email: String,
    pub created_at: String,
}

#[derive(Debug, Deserialize, Validate)]
pub struct CreateUserRequest {
    #[validate(length(min = 1, message = "Name cannot be empty"))]
    pub name: String,

    #[validate(email(message = "Invalid email"))]
    pub email: String,
}

#[derive(Debug, Deserialize, Validate)]
pub struct UpdateUserRequest {
    #[validate(length(min = 1, message = "Name cannot be empty"))]
    pub name: Option<String>,

    #[validate(email(message = "Invalid email"))]
    pub email: Option<String>,
}

// ============ API 处理器 ============

async fn create_user(
    State(store): State<UserStore>,
    Json(req): Json<CreateUserRequest>,
) -> Result<ApiResponse<User>> {
    // 验证输入
    req.validate().map_err(AppError::from)?;

    // 创建用户
    let user = User {
        id: Uuid::new_v4().to_string(),
        name: req.name,
        email: req.email,
        created_at: chrono::Utc::now().to_rfc3339(),
    };

    store.insert(user.clone());

    Ok(ok!(user).0)
}

async fn list_users(
    State(store): State<UserStore>,
    Query(params): Query<PageParams>,
) -> PaginatedResponse<User> {
    let page = params.page();
    let size = params.size();

    let (users, total) = store.list(page, size);

    PaginatedResponse::new(users, total, page, size)
}

async fn get_user(
    State(store): State<UserStore>,
    axum::extract::Path(id): axum::extract::Path<String>,
) -> Result<ApiResponse<User>> {
    match store.get(&id) {
        Some(user) => Ok(ok!(user).0),
        None => Err(AppError::not_found("User")),
    }
}

async fn update_user(
    State(store): State<UserStore>,
    axum::extract::Path(id): axum::extract::Path<String>,
    Json(req): Json<UpdateUserRequest>,
) -> Result<ApiResponse<User>> {
    req.validate().map_err(AppError::from)?;

    match store.update(&id, req) {
        Some(user) => Ok(ok!(user).0),
        None => Err(AppError::not_found("User")),
    }
}

async fn delete_user(
    State(store): State<UserStore>,
    axum::extract::Path(id): axum::extract::Path<String>,
) -> Result<ApiResponse<&'static str>> {
    if store.delete(&id) {
        Ok(ok!("User deleted").0)
    } else {
        Err(AppError::not_found("User"))
    }
}

async fn health_check() -> &'static str {
    "OK"
}

// ============ 应用设置 ============

#[derive(Clone)]
struct AppState {
    db: sea_orm::DatabaseConnection,
    redis: redis::aio::ConnectionManager,
    user_store: UserStore,
}

fn init_tracing() {
    tracing_subscriber::registry()
        .with(tracing_subscriber::EnvFilter::new("info"))
        .with(tracing_subscriber::fmt::layer())
        .init();
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    // 加载配置
    dotenvy::dotenv().ok();
    let port: u16 = std::env::var("PORT")
        .unwrap_or_else(|_| "8080".to_string())
        .parse()
        .unwrap_or(8080);

    // 初始化日志
    init_tracing();

    tracing::info!("Starting web API service...");

    // 初始化存储（演示用，生产请使用真实数据库）
    let user_store = UserStore::new();

    // 预添加一些数据
    for i in 1..=5 {
        user_store.insert(User {
            id: Uuid::new_v4().to_string(),
            name: format!("User {}", i),
            email: format!("user{}@example.com", i),
            created_at: chrono::Utc::now().to_rfc3339(),
        });
    }

    // 构建路由
    let app = Router::new()
        .route("/health", get(health_check))
        .route("/api/users", post(create_user))
        .route("/api/users", get(list_users))
        .route("/api/users/:id", get(get_user))
        .route("/api/users/:id", put(update_user))
        .route("/api/users/:id", delete(delete_user))
        .layer(tower_http::cors::CorsLayer::permissive())
        .with_state(user_store);

    let addr = SocketAddr::from(([0, 0, 0, 0], port));

    tracing::info!("🚀 API Server listening on http://{}", addr);
    tracing::info!("📍 Health: http://{}/health", addr);
    tracing::info!("📍 Users API: http://{}/api/users", addr);

    let listener = tokio::net::TcpListener::bind(&addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}
