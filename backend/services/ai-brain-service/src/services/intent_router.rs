// AI Brain Service — 意图路由器
// 负责将自然语言解析为设备操作指令

use crate::error::AppError;
use crate::models::{ConversationMessage, Device};
use crate::services::deepseek::DeepSeekClient;
use crate::services::device_context::DeviceContextManager;
use serde::{Deserialize, Serialize};

/// 设备命令
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceCommand {
    pub device_id: String,
    pub device_name: String,
    pub action: String,
    pub params: serde_json::Value,
}

/// 解析后的用户意图
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Intent {
    pub original_text: String,
    pub intent_type: String, // control / query / scene / unknown
    pub target_device: Option<String>,
    pub target_action: Option<String>,
    pub confidence: f32,
}

/// 意图路由器
pub struct IntentRouter {
    deepseek: DeepSeekClient,
    device_ctx: DeviceContextManager,
}

impl IntentRouter {
    /// 创建新的意图路由器
    pub fn new(deepseek: DeepSeekClient, device_ctx: DeviceContextManager) -> Self {
        Self {
            deepseek,
            device_ctx,
        }
    }

    /// 将自然语言路由到设备命令
    ///
    /// # Arguments
    /// * `user_id` - 用户 ID
    /// * `org_id` - 组织 ID
    /// * `text` - 用户输入的自然语言
    ///
    /// # Returns
    /// 解析后的设备命令列表
    pub async fn route(
        &self,
        user_id: &str,
        org_id: &str,
        text: &str,
    ) -> Result<Vec<DeviceCommand>, AppError> {
        // 1. 解析意图
        let intent = self.parse_intent_with_ai(text).await?;

        // 2. 根据意图类型处理
        match intent.intent_type.as_str() {
            "control" => {
                // 设备控制
                if let Some(device_name) = &intent.target_device {
                    let device = self.resolve_device(device_name, org_id).await?;
                    if let Some(device) = device {
                        let command = DeviceCommand {
                            device_id: device.id,
                            device_name: device.name.clone(),
                            action: intent.target_action.unwrap_or_else(|| "toggle".into()),
                            params: serde_json::json!({}),
                        };
                        return Ok(vec![command]);
                    }
                }
                Err(AppError::BadRequest("无法找到目标设备".into()))
            }
            "scene" => {
                // 场景执行
                Err(AppError::BadRequest(
                    "请使用 /api/ai/scene/generate 接口".into(),
                ))
            }
            "query" => {
                // 查询类请求不生成命令
                Ok(vec![])
            }
            _ => Err(AppError::BadRequest(format!(
                "无法理解的意图类型: {}",
                intent.intent_type
            ))),
        }
    }

    /// 解析用户意图
    ///
    /// # Arguments
    /// * `text` - 用户输入的自然语言
    ///
    /// # Returns
    /// 解析后的意图
    pub async fn parse_intent(&self, text: &str) -> Result<Intent, AppError> {
        self.parse_intent_with_ai(text).await
    }

    /// 使用 AI 解析意图
    async fn parse_intent_with_ai(&self, text: &str) -> Result<Intent, AppError> {
        let system_prompt = r#"你是一个智能家居意图解析专家。根据用户的自然语言输入，解析出意图类型和目标。

意图类型：
- control: 设备控制（如"开灯"、"关空调"）
- query: 查询类请求（如"灯开着吗"、"温度多少"）
- scene: 场景触发（如"我回家了"、"睡觉了"）
- unknown: 无法识别

请解析以下输入并返回 JSON：
{
    "intent_type": "control/query/scene/unknown",
    "target_device": "设备名称或null",
    "target_action": "操作名称或null",
    "confidence": 0.0-1.0
}

只返回 JSON，不要其他内容。"#;

        let messages = vec![ConversationMessage {
            role: "user".to_string(),
            content: text.to_string(),
            timestamp: chrono::Utc::now(),
        }];

        let (content, _) = self.deepseek.chat(messages, system_prompt, false).await?;

        // 提取 JSON
        let json_str =
            extract_json(&content).ok_or_else(|| AppError::BadRequest("无法解析意图".into()))?;

        #[derive(Deserialize)]
        struct ParsedIntent {
            intent_type: String,
            target_device: Option<String>,
            target_action: Option<String>,
            confidence: f32,
        }

        let parsed: ParsedIntent = serde_json::from_str(json_str)
            .map_err(|e| AppError::BadRequest(format!("意图解析错误: {}", e)))?;

        Ok(Intent {
            original_text: text.into(),
            intent_type: parsed.intent_type,
            target_device: parsed.target_device,
            target_action: parsed.target_action,
            confidence: parsed.confidence,
        })
    }

    /// 根据设备名称解析设备
    ///
    /// # Arguments
    /// * `device_name` - 设备名称（模糊匹配）
    /// * `org_id` - 组织 ID
    ///
    /// # Returns
    /// 匹配的设备（如果有）
    pub async fn resolve_device(
        &self,
        device_name: &str,
        org_id: &str,
    ) -> Result<Option<Device>, AppError> {
        let devices = self.device_ctx.get_devices_by_org(org_id).await?;

        // 简单的模糊匹配
        let name_lower = device_name.to_lowercase();
        let matched = devices.into_iter().find(|d| {
            d.name.to_lowercase().contains(&name_lower)
                || name_lower.contains(&d.name.to_lowercase())
        });

        Ok(matched.map(|d| Device {
            id: d.device_id,
            name: d.name,
        }))
    }
}

/// 从文本中提取 JSON
fn extract_json(text: &str) -> Option<&str> {
    // 尝试直接解析
    if serde_json::from_str::<serde_json::Value>(text).is_ok() {
        return Some(text);
    }

    // 尝试提取 ```json ... ``` 块
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with("```json") {
            let rest = &text[text.find("```json").unwrap() + 7..];
            if let Some(end) = rest.find("```") {
                let json_str = rest[..end].trim();
                if serde_json::from_str::<serde_json::Value>(json_str).is_ok() {
                    return Some(Box::leak(json_str.to_string().into_boxed_str()) as &str);
                }
            }
        }
    }

    // 尝试提取 ``` ... ``` 块
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with("```") {
            let rest = &text[text.find("```").unwrap() + 3..];
            if let Some(end) = rest.find("```") {
                let json_str = rest[..end].trim();
                if serde_json::from_str::<serde_json::Value>(json_str).is_ok() {
                    return Some(Box::leak(json_str.to_string().into_boxed_str()) as &str);
                }
            }
        }
    }

    None
}
