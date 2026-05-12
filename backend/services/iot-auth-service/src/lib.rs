//! IoT Auth Service — 库入口（供二进制与集成测试复用路由与状态）

pub mod config;
pub mod db;
pub mod handlers;
pub mod middleware;
pub mod models;
pub mod openapi;
pub mod services;

use axum::{
    http::StatusCode,
    middleware::from_fn_with_state,
    response::IntoResponse,
    routing::{delete, get, post, put},
    Json, Router,
};
use tower_http::cors::CorsLayer;
use tower_http::trace::TraceLayer;

use crate::handlers::{auth as auth_handler, device as device_handler, message as message_handler, org as org_handler, user as user_handler};
use crate::middleware::require_auth;

/// 全局应用状态
#[derive(Clone)]
pub struct AppState {
    pub pg: sqlx::PgPool,
    pub redis: redis::aio::ConnectionManager,
    pub config: crate::config::ServiceConfig,
}

/// 构建 Axum 路由树
pub fn build_router(state: AppState) -> Router {
    let auth_routes = Router::new()
        .route("/sms", post(auth_handler::send_sms))
        .route("/register", post(auth_handler::register))
        .route("/login", post(auth_handler::login))
        .route("/logout", post(auth_handler::logout))
        .route("/refresh", post(auth_handler::refresh_token));

    let user_routes = Router::new()
        .route("/info", get(user_handler::get_user_info))
        .route("/update", put(user_handler::update_user_info))
        .route("/avatar", post(user_handler::update_avatar))
        .route_layer(from_fn_with_state(state.clone(), require_auth));

    let org_routes = Router::new()
        .route("/", get(org_handler::get_my_orgs))
        .route("/detail", get(org_handler::get_org_detail))
        .route("/create", post(org_handler::create_org))
        .route("/members", get(org_handler::get_org_members))
        .route("/addMember", post(org_handler::add_org_member))
        .route("/removeMember", post(org_handler::remove_org_member))
        .route("/updateRole", post(org_handler::update_member_role))
        .route("/leave", post(org_handler::leave_org))
        .route(
            "/{orgId}",
            put(org_handler::update_org).delete(org_handler::delete_org),
        )
        .route("/{orgId}/exit", delete(org_handler::exit_org))
        .route_layer(from_fn_with_state(state.clone(), require_auth));

    let device_routes = Router::new()
        .route("/", get(device_handler::get_devices))
        .route("/add", post(device_handler::add_device))
        .route("/provision", post(device_handler::provision_device))
        .route(
            "/{deviceId}",
            put(device_handler::update_device).delete(device_handler::delete_device),
        )
        .route("/{deviceId}/detail", get(device_handler::get_device_detail))
        .route("/{deviceId}/control", post(device_handler::control_device))
        .route("/{deviceId}/status", get(device_handler::get_device_status))
        .route("/{deviceId}/logs", get(device_handler::get_device_logs))
        .route("/{deviceId}/firmware", get(device_handler::get_device_firmware))
        .route(
            "/{deviceId}/firmware/upgrade",
            post(device_handler::upgrade_firmware),
        )
        .route(
            "/{deviceId}/share",
            get(device_handler::share_device).post(device_handler::share_device_to_user),
        )
        .route_layer(from_fn_with_state(state.clone(), require_auth));

    let message_routes = Router::new()
        .route("/", get(message_handler::get_messages))
        .route("/read-all", put(message_handler::mark_all_as_read))
        .route("/unread-count", get(message_handler::get_unread_count))
        .route("/{messageId}", delete(message_handler::delete_message))
        .route("/{messageId}/detail", get(message_handler::get_message_detail))
        .route("/{messageId}/read", put(message_handler::mark_as_read))
        .route("/{messageId}/handle", post(message_handler::handle_apply))
        .route_layer(from_fn_with_state(state.clone(), require_auth));

    let api_router = Router::new()
        .nest("/auth", auth_routes)
        .nest("/user", user_routes)
        .nest("/orgs", org_routes)
        .nest("/devices", device_routes)
        .nest("/messages", message_routes);

    Router::new()
        .route("/health", get(health_check))
        .nest("/api", api_router)
        .fallback(unmatched_path_handler)
        .layer(CorsLayer::permissive())
        .layer(TraceLayer::new_for_http())
        .with_state(state)
        // 合并无状态的 OpenAPI 路由（必须在 with_state 之后）
        .merge(crate::openapi::openapi_routes())
}

/// 健康检查接口
pub async fn health_check() -> &'static str {
    "OK"
}

/// 统一兜底处理：未匹配路径返回 JSON 404
async fn unmatched_path_handler() -> impl IntoResponse {
    (
        StatusCode::NOT_FOUND,
        Json(serde_json::json!({
            "code": 404,
            "message": "请求的路径不存在"
        })),
    )
}
