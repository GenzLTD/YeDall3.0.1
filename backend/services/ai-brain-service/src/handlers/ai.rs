// handlers/ai.rs — AI 对话与设备语义化接口

use crate::error::AppError;
use crate::models::{
    AppState, ChatRequest, ChatStreamEvent, ConversationMessage, DescribeDeviceRequest,
    DeviceContext, GenerateSceneRequest,
};
use crate::services::device_context::DeviceContextManager;
use axum::{
    extract::{Path, Query, State},
    http::HeaderMap,
    response::{
        sse::{Event, Sse},
        IntoResponse,
    },
    Json,
};
use futures::StreamExt;
use serde::Serialize;
use std::sync::Arc;
use uuid::Uuid;

fn resolve_user_and_org(
    headers: &HeaderMap,
    jwt_secret: &str,
) -> Result<(String, String), AppError> {
    let raw = headers
        .get(axum::http::header::AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .ok_or_else(|| AppError::Unauthorized("缺少 Authorization 头".into()))?;
    let token = raw
        .strip_prefix("Bearer ")
        .ok_or_else(|| AppError::Unauthorized("请使用 Bearer Token".into()))?;
    let claims = crate::services::auth::verify_access_token(token, jwt_secret)?;
    let org_id = claims.org_id.ok_or_else(|| {
        AppError::Unauthorized("JWT 未包含组织 ID，请先创建或加入组织并重新登录".into())
    })?;
    Ok((claims.sub, org_id))
}

// ============ POST /api/ai/chat ============

#[derive(Serialize)]
pub struct ChatResponse {
    success: bool,
    message: String,
    session_id: String,
    tokens_used: Option<u32>,
}

pub async fn chat(
    State(state): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(req): Json<ChatRequest>,
) -> Result<Json<ChatResponse>, AppError> {
    let (_user_id, org_id) = resolve_user_and_org(&headers, &state.config.jwt_secret)?;
    let session_id = req
        .session_id
        .clone()
        .unwrap_or_else(|| Uuid::new_v4().to_string());

    let device_context = state.device_ctx.build_ai_context(&org_id).await?;

    // 构建消息历史
    let messages = vec![ConversationMessage {
        role: "user".to_string(),
        content: req.message,
        timestamp: chrono::Utc::now(),
    }];

    let system_prompt =
        crate::services::deepseek::DeepSeekClient::build_system_prompt(&device_context);
    let (response, usage) = state
        .deepseek
        .chat(
            messages,
            &system_prompt,
            req.deep_reasoning.unwrap_or(false),
        )
        .await?;

    let tokens = usage.total_tokens as u32;

    Ok(Json(ChatResponse {
        success: true,
        message: response,
        session_id,
        tokens_used: Some(tokens),
    }))
}

// ============ POST /api/ai/chat/stream (SSE) ============

#[derive(Serialize)]
struct SseContentFrame<'a> {
    #[serde(rename = "type")]
    ty: &'static str,
    text: &'a str,
}

#[derive(Serialize)]
struct SseErrorFrame {
    #[serde(rename = "type")]
    ty: &'static str,
    message: String,
}

pub async fn chat_stream(
    State(state): State<Arc<AppState>>,
    headers: HeaderMap,
    Json(req): Json<ChatRequest>,
) -> Result<Sse<impl futures::Stream<Item = Result<Event, std::convert::Infallible>>>, AppError> {
    let _session_id = req
        .session_id
        .clone()
        .unwrap_or_else(|| Uuid::new_v4().to_string());
    let (_user_id, org_id) = resolve_user_and_org(&headers, &state.config.jwt_secret)?;
    let device_context = state.device_ctx.build_ai_context(&org_id).await?;

    let messages = vec![ConversationMessage {
        role: "user".to_string(),
        content: req.message,
        timestamp: chrono::Utc::now(),
    }];

    let system_prompt =
        crate::services::deepseek::DeepSeekClient::build_system_prompt(&device_context);
    let stream = state
        .deepseek
        .chat_stream(
            messages,
            &system_prompt,
            req.deep_reasoning.unwrap_or(false),
        )
        .await?;

    let event_stream = stream.map(move |chunk_result| match chunk_result {
        Ok(text) => {
            let data = serde_json::to_string(&SseContentFrame {
                ty: "content",
                text: text.as_str(),
            })
            .unwrap_or_else(|_| r#"{"type":"content","text":""}"#.to_string());
            let event = Event::default().event("message").data(data);
            Ok(event)
        }
        Err(e) => {
            let data = serde_json::to_string(&SseErrorFrame {
                ty: "error",
                message: e.to_string(),
            })
            .unwrap_or_else(|_| r#"{"type":"error","message":"unknown"}"#.to_string());
            let event = Event::default().event("error").data(data);
            Ok(event)
        }
    });

    Ok(Sse::new(event_stream).keep_alive(axum::response::sse::KeepAlive::default()))
}

// ============ GET /api/ai/device/:id/describe ============

#[derive(Serialize)]
pub struct DescribeDeviceResponse {
    success: bool,
    device_id: String,
    description: String,
    capabilities: Vec<crate::models::DeviceCapability>,
}

pub async fn describe_device(
    State(state): State<Arc<AppState>>,
    Path(device_id): Path<String>,
) -> Result<Json<DescribeDeviceResponse>, AppError> {
    let ctx = state
        .device_ctx
        .get_device(&device_id)
        .await?
        .ok_or_else(|| AppError::DeviceNotFound(device_id.clone()))?;

    let description = DeviceContextManager::generate_device_description(&ctx);

    Ok(Json(DescribeDeviceResponse {
        success: true,
        device_id: ctx.device_id,
        description,
        capabilities: ctx.capabilities,
    }))
}

// ============ GET /api/ai/devices/snapshot ============

#[derive(Serialize)]
pub struct DevicesSnapshotResponse {
    success: bool,
    devices: Vec<DeviceContext>,
}

pub async fn devices_snapshot(
    State(state): State<Arc<AppState>>,
    Query(org_id): Query<String>,
) -> Result<Json<DevicesSnapshotResponse>, AppError> {
    let devices = state.device_ctx.get_devices_by_org(&org_id).await?;

    Ok(Json(DevicesSnapshotResponse {
        success: true,
        devices,
    }))
}

// ============ POST /api/ai/scene/generate ============

#[derive(Serialize)]
pub struct GenerateSceneResponse {
    success: bool,
    scene: crate::models::GeneratedScene,
}

pub async fn generate_scene(
    State(state): State<Arc<AppState>>,
    Json(req): Json<GenerateSceneRequest>,
) -> Result<Json<GenerateSceneResponse>, AppError> {
    let device_context = req
        .available_devices
        .iter()
        .map(|d| format!("- {} ({})", d.name, d.device_type))
        .collect::<Vec<_>>()
        .join("\n");

    let prompt = format!(
        r#"请为以下设备设计一个自动化场景：

用户需求：{}

可用设备：
{}

请生成：
1. 场景名称
2. 触发条件
3. 设备动作序列（含顺序和延迟）
4. AI 置信度评分
5. 一句话说明

以 JSON 格式返回。"#,
        req.natural_description, device_context
    );

    let messages = vec![ConversationMessage {
        role: "user".to_string(),
        content: prompt,
        timestamp: chrono::Utc::now(),
    }];

    let (response, _) = state
        .deepseek
        .chat(messages, "你是 YeDall 智能家居平台的场景生成专家。", false)
        .await?;

    // TODO: 解析 JSON 生成 GeneratedScene（这里简化处理）
    let scene = crate::models::GeneratedScene {
        name: "AI 生成场景".to_string(),
        trigger: crate::models::SceneTrigger {
            trigger_type: "manual".to_string(),
            condition: serde_json::json!({}),
        },
        actions: vec![],
        ai_confidence: 0.8,
        explanation: response,
    };

    Ok(Json(GenerateSceneResponse {
        success: true,
        scene,
    }))
}

// ============ GET /api/ai/conversation/:session_id ============

#[derive(Serialize)]
pub struct GetConversationResponse {
    success: bool,
    session_id: String,
    messages: Vec<ConversationMessage>,
}

pub async fn get_conversation(
    Path(session_id): Path<String>,
) -> Result<Json<GetConversationResponse>, AppError> {
    // TODO: 从 Redis 读取历史会话
    Ok(Json(GetConversationResponse {
        success: true,
        session_id,
        messages: vec![],
    }))
}
