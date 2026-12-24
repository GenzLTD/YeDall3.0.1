//! IoT Device Service - YeDall 3.0
//! 设备生命周期管理 + BluFi 配网 + 设备影子 + MQTT 网关

#![allow(dead_code)]
#![allow(unused_imports)]

mod config;
mod error;
mod handlers;
mod models;
mod openapi;
mod services;

use axum::{
    routing::{get, post, put},
    Router,
};
use rumqttc::QoS;
use std::sync::Arc;
use tower_http::{compression::CompressionLayer, cors::CorsLayer, trace::TraceLayer};
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

use crate::config::AppConfig;
use crate::handlers::{
    control::control_device,
    device::{get_device, list_devices, AppState},
    device_link::{bind as device_link_bind, get_result as device_link_result},
    health::health_check,
    provision::provision_decode,
    shadow::{get_shadow, update_desired, update_reported},
};
use crate::openapi::openapi_routes;
use crate::services::{BluFiService, ConnectionManager, ShadowService};

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    // ---- 初始化 tracing ----
    tracing_subscriber::registry()
        .with(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "yedall_device_service=info,tower_http=info".into()),
        )
        .with(tracing_subscriber::fmt::layer())
        .init();

    tracing::info!("YeDall Device Service v3.0 starting...");

    // ---- 加载配置 ----
    let config = AppConfig::load()?;
    tracing::info!("Configuration loaded: port={}", config.server.port);

    // ---- 初始化服务 ----
    // 1. Shadow 服务
    let shadow_service = ShadowService::new(&config.redis.url, config.redis.device_shadow_ttl_secs)
        .await
        .map_err(|e| anyhow::anyhow!("Failed to init shadow service: {}", e))?;
    tracing::info!("Shadow service initialized");

    // 2. BluFi 服务
    let blufi_service = BluFiService::new(&config.blufi.default_key, &config.blufi.default_iv)
        .map_err(|e| anyhow::anyhow!("Failed to init blufi service: {}", e))?;
    tracing::info!("BluFi service initialized");

    // ---- 初始化 MQTT 客户端 + ConnectionManager ----
    // 解析 tcp://host:port
    let emqx_url_raw = &config.emqx.url;
    let emqx_url_stripped = emqx_url_raw.strip_prefix("tcp://").unwrap_or(emqx_url_raw);
    let (mqtt_host, mqtt_port) = if let Some(pos) = emqx_url_stripped.rfind(':') {
        let (h, p) = emqx_url_stripped.split_at(pos);
        let port = p[1..].parse::<u16>().unwrap_or(1883);
        (h.to_string(), port)
    } else {
        (emqx_url_stripped.to_string(), 1883)
    };

    let mut mqtt_options = rumqttc::MqttOptions::new(&config.emqx.client_id, mqtt_host, mqtt_port);
    mqtt_options.set_keep_alive(std::time::Duration::from_secs(30));
    if let (Some(u), Some(p)) = (config.emqx.username.as_ref(), config.emqx.password.as_ref()) {
        mqtt_options.set_credentials(u, p);
    }

    let (mqtt_client, event_loop) = rumqttc::AsyncClient::new(mqtt_options, 100);
    tracing::info!("MQTT client created for EMQX at {}", emqx_url_raw);

    let shadow_arc = Arc::new(shadow_service);
    // 订阅设备状态上行主题（见 docs/mqtt-shadow-uplink.md）
    for topic in ["yedall/+/+/state", "devices/+/state"] {
        if let Err(e) = mqtt_client.subscribe(topic, QoS::AtLeastOnce).await {
            tracing::error!("MQTT subscribe {} failed: {}", topic, e);
        } else {
            tracing::info!("MQTT subscribed: {}", topic);
        }
    }

    tokio::spawn(run_mqtt_event_loop(event_loop, Arc::clone(&shadow_arc)));

    // 创建 ConnectionManager（注册所有适配器）
    let connection_manager = ConnectionManager::new(mqtt_client.clone());
    tracing::info!(
        "ConnectionManager initialized, supported types: {:?}",
        connection_manager.supported_connection_types()
    );

    // ---- 构建应用状态 ----
    let pg = sqlx::PgPool::connect(&config.database.url).await?;
    tracing::info!("PostgreSQL connected");

    let state = AppState {
        pg,
        shadow_service: Arc::clone(&shadow_arc),
        blufi_service: Arc::new(blufi_service),
        connection_manager: Arc::new(connection_manager),
    };

    // ---- 构建路由 ----
    let mut app = Router::new()
        // 健康检查
        .route("/health", get(health_check))
        // 设备列表
        .route("/api/devices", get(list_devices))
        // 设备详情
        .route("/api/devices/:id", get(get_device))
        // 设备控制
        .route("/api/devices/:id/control", post(control_device))
        // BluFi 配网解码
        .route("/api/devices/:id/provision/decode", post(provision_decode))
        // 设备影子
        .route("/api/devices/:id/shadow", get(get_shadow))
        .route("/api/devices/:id/shadow/desired", put(update_desired))
        .route("/api/devices/:id/shadow/reported", put(update_reported))
        .route("/v1/device-link/result", get(device_link_result))
        .route("/v1/device-link/bind", post(device_link_bind))
        // 全局中间件
        .layer(CompressionLayer::new())
        .layer(TraceLayer::new_for_http())
        .layer(
            CorsLayer::new()
                .allow_origin(tower_http::cors::Any)
                .allow_methods(tower_http::cors::Any)
                .allow_headers(tower_http::cors::Any),
        )
        .with_state(state);

    // 合并无状态的 OpenAPI 路由（必须在 with_state 之后）
    app = app.merge(openapi_routes());

    // ---- 启动服务器 ----
    let addr = format!("0.0.0.0:{}", config.server.port);
    tracing::info!("Listening on {}", addr);

    let listener = tokio::net::TcpListener::bind(&addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}

/// MQTT 上行 → Redis 设备影子 `reported`（浅合并）
async fn run_mqtt_event_loop(mut event_loop: rumqttc::EventLoop, shadow: Arc<ShadowService>) {
    use rumqttc::{Event, Packet};
    loop {
        match event_loop.poll().await {
            Ok(Event::Incoming(Packet::Publish(publish))) => {
                let topic = publish.topic.clone();
                let payload = publish.payload;
                tracing::debug!("MQTT ← {}: {}", topic, String::from_utf8_lossy(&payload));

                if let Some(device_id) = parse_state_topic_device_id(&topic) {
                    if let Some(patch) = mqtt_payload_to_reported_patch(&payload) {
                        apply_uplink_to_shadow(&shadow, device_id, patch).await;
                    }
                }
            }
            Ok(Event::Incoming(Packet::PubAck(ack))) => {
                tracing::trace!("MQTT PubAck: {:?}", ack);
            }
            Ok(_) => {}
            Err(e) => {
                tracing::error!("MQTT event loop error: {}", e);
                tokio::time::sleep(std::time::Duration::from_secs(1)).await;
            }
        }
    }
}

fn parse_state_topic_device_id(topic: &str) -> Option<&str> {
    let parts: Vec<&str> = topic.split('/').collect();
    match parts.as_slice() {
        ["yedall", _, device_id, "state"] => Some(device_id),
        ["devices", device_id, "state"] => Some(device_id),
        _ => None,
    }
}

/// 将载荷解析为写入 shadow.reported 的补丁对象（支持整包上报或 `reported` / `state` 嵌套）
fn mqtt_payload_to_reported_patch(payload: &[u8]) -> Option<serde_json::Value> {
    let v: serde_json::Value = serde_json::from_slice(payload).ok()?;
    Some(if v.get("reported").is_some() {
        v.get("reported")?.clone()
    } else if v.get("state").is_some() {
        v.get("state")?.clone()
    } else {
        v
    })
}

fn merge_shallow_json(base: &serde_json::Value, patch: &serde_json::Value) -> serde_json::Value {
    match (base.as_object(), patch.as_object()) {
        (Some(b), Some(p)) => {
            let mut out = b.clone();
            for (k, v) in p {
                out.insert(k.clone(), v.clone());
            }
            serde_json::Value::Object(out)
        }
        _ => patch.clone(),
    }
}

async fn apply_uplink_to_shadow(shadow: &ShadowService, device_id: &str, patch: serde_json::Value) {
    let merged = match shadow.get(device_id).await {
        Ok(Some(s)) => merge_shallow_json(&s.reported, &patch),
        _ => patch,
    };

    match shadow.update_reported(device_id, merged).await {
        Ok(_) => tracing::info!(
            device_id = %device_id,
            "Shadow reported updated from MQTT uplink"
        ),
        Err(e) => tracing::error!(
            device_id = %device_id,
            "MQTT → shadow update failed: {}",
            e
        ),
    }
}
