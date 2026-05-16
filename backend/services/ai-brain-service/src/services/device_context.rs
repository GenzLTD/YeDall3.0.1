// AI Brain Service — 设备上下文管理器
// 职责：从 Redis 缓存中读取设备快照，注入 AI 上下文

use crate::error::AppError;
use crate::models::{DeviceCapability, DeviceContext, DeviceInfo};
use redis::aio::ConnectionManager;
use redis::AsyncCommands;
use serde_json;
use std::sync::Arc;
use tokio::sync::RwLock;

/// 设备上下文缓存 Key 格式：
/// device:{device_id}  → DeviceContext JSON
/// device_list:{org_id}  → Vec<DeviceContext> JSON

#[derive(Clone)]
pub struct DeviceContextManager {
    redis: Arc<RwLock<ConnectionManager>>,
    ttl_secs: u64,
}

impl DeviceContextManager {
    pub async fn new(redis_url: &str, ttl_secs: u64) -> Result<Self, AppError> {
        let client = redis::Client::open(redis_url).map_err(|e| AppError::RedisError(e))?;
        let conn = ConnectionManager::new(client)
            .await
            .map_err(|e| AppError::RedisError(e))?;

        Ok(Self {
            redis: Arc::new(RwLock::new(conn)),
            ttl_secs,
        })
    }

    /// 写入设备上下文到 Redis
    pub async fn set_device(&self, ctx: &DeviceContext) -> Result<(), AppError> {
        let mut conn = self.redis.write().await;
        let key = format!("device:{}", ctx.device_id);
        let json =
            serde_json::to_string(ctx).map_err(|e| AppError::InternalError(e.to_string()))?;

        conn.set_ex::<_, _, ()>(&key, &json, self.ttl_secs as usize)
            .await?;
        Ok(())
    }

    /// 读取单个设备上下文
    pub async fn get_device(&self, device_id: &str) -> Result<Option<DeviceContext>, AppError> {
        let mut conn = self.redis.write().await;
        let key = format!("device:{}", device_id);
        let json: Option<String> = conn.get(&key).await?;

        match json {
            Some(j) => {
                let ctx: DeviceContext =
                    serde_json::from_str(&j).map_err(|e| AppError::InternalError(e.to_string()))?;
                Ok(Some(ctx))
            }
            None => Ok(None),
        }
    }

    /// 读取用户在指定组织下的所有设备上下文
    pub async fn get_devices_by_org(&self, org_id: &str) -> Result<Vec<DeviceContext>, AppError> {
        let mut conn = self.redis.write().await;
        let key = format!("device_list:{}", org_id);
        let json: Option<String> = conn.get(&key).await?;

        match json {
            Some(j) => {
                let ctxs: Vec<DeviceContext> =
                    serde_json::from_str(&j).map_err(|e| AppError::InternalError(e.to_string()))?;
                Ok(ctxs)
            }
            None => Ok(vec![]),
        }
    }

    /// 构建 AI 上下文摘要（用于注入 system prompt）
    pub async fn build_ai_context(&self, org_id: &str) -> Result<String, AppError> {
        let devices = self.get_devices_by_org(org_id).await?;

        if devices.is_empty() {
            return Ok("当前无在线设备".to_string());
        }

        let summary = devices
            .iter()
            .map(|d| {
                let capabilities = d
                    .capabilities
                    .iter()
                    .map(|c| format!("  - {}: {}", c.name, c.description))
                    .collect::<Vec<_>>()
                    .join("\n");

                format!(
                    "设备: {} (ID: {}, 类型: {}, 状态: {})\n\
                     当前状态: {}\n\
                     可执行操作:\n{}",
                    d.name,
                    d.device_id,
                    d.device_type,
                    d.status,
                    serde_json::to_string_pretty(&d.state).unwrap_or_default(),
                    capabilities
                )
            })
            .collect::<Vec<_>>()
            .join("\n\n");

        Ok(summary)
    }

    /// 生成设备 AI 描述（AI 理解能力）
    pub fn generate_device_description(device: &DeviceContext) -> String {
        let capability_list = device
            .capabilities
            .iter()
            .map(|c| format!("  • {}: {}", c.name, c.description))
            .collect::<Vec<_>>()
            .join("\n");

        format!(
            "设备「{}」是一台 {} 类型设备，当前状态为 {}。\n\
             可执行的操作：\n{}\n\
             设备标识：{}，所属组织：{}。",
            device.name,
            device.device_type,
            device.status,
            capability_list,
            device.device_id,
            device.org_id
        )
    }

    /// 生成设备能力元数据（从状态 schema 推断）
    pub fn infer_capabilities(
        device_type: &str,
        _state: &serde_json::Value,
    ) -> Vec<DeviceCapability> {
        // 基于设备类型的默认能力映射
        match device_type {
            "esp32" | "smart_light" => vec![
                DeviceCapability {
                    name: "开关灯".to_string(),
                    action_type: "power".to_string(),
                    params: vec![serde_json::json!({"power": "on|off"})],
                    description: "打开或关闭灯光".to_string(),
                },
                DeviceCapability {
                    name: "调节亮度".to_string(),
                    action_type: "brightness".to_string(),
                    params: vec![serde_json::json!({"brightness": "0-100"})],
                    description: "设置灯光亮度 0-100".to_string(),
                },
                DeviceCapability {
                    name: "调节色温".to_string(),
                    action_type: "color_temp".to_string(),
                    params: vec![serde_json::json!({"color_temp": "2700-6500"})],
                    description: "设置灯光色温 2700K-6500K".to_string(),
                },
            ],
            "ring" | "smart_ring" => vec![
                DeviceCapability {
                    name: "获取健康数据".to_string(),
                    action_type: "health_read".to_string(),
                    params: vec![],
                    description: "读取心率、血氧、睡眠等健康数据".to_string(),
                },
                DeviceCapability {
                    name: "手势控制".to_string(),
                    action_type: "gesture".to_string(),
                    params: vec![
                        serde_json::json!({"gesture": "tap|double_tap|long_press|rotate"}),
                    ],
                    description: "执行预设手势操作".to_string(),
                },
            ],
            _ => vec![
                DeviceCapability {
                    name: "获取状态".to_string(),
                    action_type: "read".to_string(),
                    params: vec![],
                    description: "读取设备当前状态".to_string(),
                },
                DeviceCapability {
                    name: "下发指令".to_string(),
                    action_type: "control".to_string(),
                    params: vec![serde_json::json!({"command": "string", "params": {}})],
                    description: "下发自定义控制指令".to_string(),
                },
            ],
        }
    }
}
