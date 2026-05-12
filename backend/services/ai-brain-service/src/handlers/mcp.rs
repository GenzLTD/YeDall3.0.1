// handlers/mcp.rs — MCP (Model Context Protocol) 接口
// 供 DeepSeek-TUI 等 AI 工具通过 MCP 协议编排 YeDall 设备

use crate::error::AppError;
use crate::models::AppState;
use axum::{extract::State, Json};
use chrono::Utc;
use reqwest::Client;
use serde::{Deserialize, Serialize};
use std::sync::Arc;
use std::time::Duration;
use zervi_looma::{call_looma_tool, looma_mcp_tool_specs, CanonicalRegistry};

// ============ MCP 工具清单 ============

#[derive(Serialize)]
struct McpTool {
    name: String,
    description: String,
    input_schema: serde_json::Value,
    #[serde(rename = "type")]
    tool_type: String,
}

#[derive(Serialize)]
pub struct ListToolsResponse {
    tools: Vec<McpTool>,
}

fn looma_tools_as_mcp() -> Vec<McpTool> {
    looma_mcp_tool_specs()
        .into_iter()
        .map(|s| McpTool {
            name: s.name,
            description: s.description,
            input_schema: s.input_schema,
            tool_type: "function".to_string(),
        })
        .collect()
}

pub async fn list_tools(
    State(_state): State<Arc<AppState>>,
) -> Json<ListToolsResponse> {
    let mut tools = vec![
            McpTool {
                name: "yedall_device_list".to_string(),
                description: "获取用户在指定组织下的所有设备列表及实时状态".to_string(),
                input_schema: serde_json::json!({
                    "type": "object",
                    "properties": {
                        "org_id": {
                            "type": "string",
                            "description": "组织 ID"
                        }
                    },
                    "required": ["org_id"]
                }),
                tool_type: "function".to_string(),
            },
            McpTool {
                name: "yedall_device_control".to_string(),
                description: "向指定设备下发控制指令".to_string(),
                input_schema: serde_json::json!({
                    "type": "object",
                    "properties": {
                        "device_id": {
                            "type": "string",
                            "description": "设备 ID"
                        },
                        "command": {
                            "type": "string",
                            "description": "控制命令，如 'power_on', 'set_brightness', 'set_color_temp'"
                        },
                        "params": {
                            "type": "object",
                            "description": "命令参数"
                        }
                    },
                    "required": ["device_id", "command"]
                }),
                tool_type: "function".to_string(),
            },
            McpTool {
                name: "yedall_device_describe".to_string(),
                description: "获取单个设备的 AI 生成描述和可用操作列表".to_string(),
                input_schema: serde_json::json!({
                    "type": "object",
                    "properties": {
                        "device_id": {
                            "type": "string",
                            "description": "设备 ID"
                        }
                    },
                    "required": ["device_id"]
                }),
                tool_type: "function".to_string(),
            },
            McpTool {
                name: "yedall_scene_generate".to_string(),
                description: "根据自然语言描述，AI 自动生成设备自动化场景方案".to_string(),
                input_schema: serde_json::json!({
                    "type": "object",
                    "properties": {
                        "org_id": {
                            "type": "string",
                            "description": "组织 ID"
                        },
                        "natural_description": {
                            "type": "string",
                            "description": "用自然语言描述想要的场景，如 '我回家了' 或 '睡觉了'"
                        }
                    },
                    "required": ["org_id", "natural_description"]
                }),
                tool_type: "function".to_string(),
            },
            McpTool {
                name: "yedall_device_provision".to_string(),
                description: "通过 BluFi 协议为 ESP32 设备配网（含解密）".to_string(),
                input_schema: serde_json::json!({
                    "type": "object",
                    "properties": {
                        "device_id": {
                            "type": "string",
                            "description": "设备 ID"
                        },
                        "blufi_frame": {
                            "type": "string",
                            "description": "Base64 编码的 BluFi 加密帧"
                        }
                    },
                    "required": ["device_id", "blufi_frame"]
                }),
                tool_type: "function".to_string(),
            },
        ];
    tools.extend(looma_tools_as_mcp());
    Json(ListToolsResponse { tools })
}

// ============ MCP 工具调用 ============

#[derive(Deserialize)]
pub struct CallToolRequest {
    pub tool: String,
    pub arguments: serde_json::Value,
}

#[derive(Serialize)]
pub struct CallToolResponse {
    success: bool,
    result: serde_json::Value,
}

pub async fn call_tool(
    State(state): State<Arc<AppState>>,
    Json(req): Json<CallToolRequest>,
) -> Result<Json<CallToolResponse>, AppError> {
    match req.tool.as_str() {
        "yedall_device_list" => {
            let org_id = req.arguments
                .get("org_id")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("org_id required".to_string()))?
                .to_string();
            let devices = state.device_ctx.get_devices_by_org(&org_id).await?;
            Ok(Json(CallToolResponse {
                success: true,
                result: serde_json::to_value(devices).unwrap_or_default(),
            }))
        }
        "yedall_device_describe" => {
            let device_id = req.arguments
                .get("device_id")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("device_id required".to_string()))?
                .to_string();
            let ctx = state
                .device_ctx
                .get_device(&device_id)
                .await?
                .ok_or_else(|| AppError::DeviceNotFound(device_id.clone()))?;
            let description =
                crate::services::device_context::DeviceContextManager::generate_device_description(&ctx);
            Ok(Json(CallToolResponse {
                success: true,
                result: serde_json::json!({
                    "device_id": ctx.device_id,
                    "description": description,
                    "capabilities": ctx.capabilities,
                    "state": ctx.state,
                }),
            }))
        }
        "yedall_device_control" => {
            // 调用 iot-device-service 下发控制指令
            let device_id = req.arguments
                .get("device_id")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("device_id required".to_string()))?
                .to_string();
            let command = req.arguments
                .get("command")
                .and_then(|v| v.as_str())
                .unwrap_or("toggle")
                .to_string();
            let params = req.arguments
                .get("params")
                .cloned()
                .unwrap_or(serde_json::json!({}));

            // 调用 iot-device-service API
            let iot_service_url = format!("http://{}:{}/api/devices/{}/control",
                state.config.iot_device.host,
                state.config.iot_device.port,
                device_id
            );

            let client = Client::builder()
                .timeout(Duration::from_secs(10))
                .build()
                .map_err(|e| AppError::Internal(format!("HTTP client error: {}", e)))?;

            let payload = serde_json::json!({
                "action": command,
                "params": params
            });

            let resp = client
                .post(&iot_service_url)
                .json(&payload)
                .send()
                .await
                .map_err(|e| AppError::Internal(format!("Failed to call device service: {}", e)))?;

            if !resp.status().is_success() {
                let body = resp.text().await.unwrap_or_default();
                return Err(AppError::Internal(format!("Device service error: {}", body)));
            }

            let result: serde_json::Value = resp
                .json()
                .await
                .unwrap_or(serde_json::json!({"status": "ok"}));

            Ok(Json(CallToolResponse {
                success: true,
                result: serde_json::json!({
                    "status": "forwarded",
                    "device_id": device_id,
                    "command": command,
                    "response": result
                }),
            }))
        }
        "yedall_scene_generate" => {
            // 调用 scene_planner 生成场景
            let org_id = req.arguments
                .get("org_id")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("org_id required".to_string()))?
                .to_string();
            let natural_description = req.arguments
                .get("natural_description")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("natural_description required".to_string()))?
                .to_string();

            // 获取设备上下文
            let devices = state.device_ctx.get_devices_by_org(&org_id).await?;

            if devices.is_empty() {
                return Ok(Json(CallToolResponse {
                    success: true,
                    result: serde_json::json!({
                        "status": "no_devices",
                        "message": "组织下没有设备，请先添加设备"
                    }),
                }));
            }

            // 调用 DeepSeek 生成场景
            let devices_json = serde_json::to_string_pretty(&devices)
                .map_err(|e| AppError::Internal(e.to_string()))?;

            let system_prompt = format!(
                r#"你是一个智能家居场景规划专家。根据用户的意图和设备列表，生成一个自动化场景。

设备列表：
{}

请生成一个 JSON 格式的场景方案，包含：
- name: 场景名称
- description: 场景描述
- trigger: 触发条件（包含 trigger_type 和 conditions）
- actions: 设备动作列表（包含 device_id, device_name, action, params）
- confidence: AI 置信度 (0.0-1.0)

用户意图：{}"#,
                devices_json, natural_description
            );

            let messages = vec![
                crate::models::ConversationMessage {
                    role: "system".into(),
                    content: system_prompt,
                    timestamp: chrono::Utc::now(),
                },
                crate::models::ConversationMessage {
                    role: "user".into(),
                    content: format!("请根据「{}」生成场景方案", natural_description),
                    timestamp: chrono::Utc::now(),
                },
            ];

            let (response, usage) = state.deepseek
                .chat(messages, "", false)
                .await?;

            // 尝试解析 JSON
            let scene_result = extract_json_from_response(&response)
                .unwrap_or_else(|| {
                    serde_json::json!({
                        "name": "AI 生成场景",
                        "description": natural_description,
                        "raw_response": response,
                        "note": "场景方案解析失败，请查看 raw_response"
                    })
                });

            Ok(Json(CallToolResponse {
                success: true,
                result: serde_json::json!({
                    "status": "generated",
                    "scene": scene_result,
                    "tokens_used": usage.total_tokens,
                    "org_id": org_id
                }),
            }))
        }
        "yedall_device_provision" => {
            // BluFi 解密后调用 iot-device-service 配网
            let device_id = req.arguments
                .get("device_id")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("device_id required".to_string()))?
                .to_string();
            let blufi_frame = req.arguments
                .get("blufi_frame")
                .and_then(|v| v.as_str())
                .ok_or_else(|| AppError::InvalidRequest("blufi_frame required".to_string()))?
                .to_string();

            // 调用 iot-device-service API 进行 BluFi 解密配网
            let iot_service_url = format!("http://{}:{}/api/devices/{}/provision/decode",
                state.config.iot_device.host,
                state.config.iot_device.port,
                device_id
            );

            let client = Client::builder()
                .timeout(Duration::from_secs(15))
                .build()
                .map_err(|e| AppError::Internal(format!("HTTP client error: {}", e)))?;

            let payload = serde_json::json!({
                "blufi_frame": blufi_frame
            });

            let resp = client
                .post(&iot_service_url)
                .json(&payload)
                .send()
                .await
                .map_err(|e| AppError::Internal(format!("Failed to call device service: {}", e)))?;

            if !resp.status().is_success() {
                let body = resp.text().await.unwrap_or_default();
                return Err(AppError::Internal(format!("Device service error: {}", body)));
            }

            let result: serde_json::Value = resp
                .json()
                .await
                .unwrap_or(serde_json::json!({"status": "ok"}));

            Ok(Json(CallToolResponse {
                success: true,
                result: serde_json::json!({
                    "status": "provisioned",
                    "device_id": device_id,
                    "provision_result": result
                }),
            }))
        }
        s if s.starts_with("looma_") => {
            let reg = CanonicalRegistry::global();
            let result = call_looma_tool(reg, s, &req.arguments).map_err(AppError::McpToolError)?;
            Ok(Json(CallToolResponse {
                success: true,
                result,
            }))
        }
        _ => Err(AppError::McpToolError(format!("Unknown tool: {}", req.tool))),
    }
}

// ============ 辅助函数 ============

/// 从 DeepSeek 响应中提取 JSON
fn extract_json_from_response(text: &str) -> Option<serde_json::Value> {
    // 尝试直接解析
    if let Ok(v) = serde_json::from_str::<serde_json::Value>(text) {
        return Some(v);
    }

    // 尝试提取 ```json ... ``` 块
    if let Some(start) = text.find("```json") {
        let rest = &text[start + 7..];
        if let Some(end) = rest.find("```") {
            let json_str = rest[..end].trim();
            if let Ok(v) = serde_json::from_str(json_str) {
                return Some(v);
            }
        }
    }

    // 尝试提取 ``` ... ``` 块
    if let Some(start) = text.find("```") {
        let rest = &text[start + 3..];
        if let Some(end) = rest.find("```") {
            let json_str = rest[..end].trim();
            if let Ok(v) = serde_json::from_str(json_str) {
                return Some(v);
            }
        }
    }

    None
}
