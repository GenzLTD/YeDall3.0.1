// AI Brain Service — 场景规划器
// 负责根据用户意图和设备上下文生成自动化场景

use serde::{Deserialize, Serialize};
use crate::error::AppError;
use crate::models::ConversationMessage;
use crate::services::deepseek::DeepSeekClient;
use crate::services::device_context::DeviceContextManager;

/// 场景触发条件
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SceneTrigger {
    pub trigger_type: String,      // time / location / event / manual
    pub conditions: serde_json::Value,
}

/// 场景设备动作
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SceneAction {
    pub device_id: String,
    pub device_name: String,
    pub action: String,
    pub params: serde_json::Value,
}

/// 完整场景
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Scene {
    pub id: Option<String>,
    pub name: String,
    pub description: String,
    pub trigger: SceneTrigger,
    pub actions: Vec<SceneAction>,
    pub is_active: bool,
}

/// 场景规划器
pub struct ScenePlanner {
    deepseek: DeepSeekClient,
    device_ctx: DeviceContextManager,
}

impl ScenePlanner {
    /// 创建新的场景规划器
    pub fn new(deepseek: DeepSeekClient, device_ctx: DeviceContextManager) -> Self {
        Self { deepseek, device_ctx }
    }

    /// 根据用户意图生成场景
    ///
    /// # Arguments
    /// * `org_id` - 组织 ID
    /// * `intent` - 用户意图描述（如 "我回家了"）
    ///
    /// # Returns
    /// 生成的场景方案
    pub async fn generate_scene(
        &self,
        org_id: &str,
        intent: &str,
    ) -> Result<Scene, AppError> {
        // 1. 获取组织下所有设备上下文
        let devices = self.device_ctx.get_devices_by_org(org_id).await?;

        if devices.is_empty() {
            return Err(AppError::BadRequest(
                "组织下没有设备，请先添加设备".into(),
            ));
        }

        // 2. 构建提示词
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

用户意图：{}"#,
            devices_json, intent
        );

        // 3. 调用 DeepSeek 生成场景
        let messages = vec![ConversationMessage {
            role: "user".to_string(),
            content: format!("请根据「{}」生成场景方案", intent),
            timestamp: chrono::Utc::now(),
        }];

        let (scene_json, _) = self
            .deepseek
            .chat(messages, &system_prompt, false)
            .await?;

        // 4. 解析响应 — 尝试提取 JSON（处理可能的 markdown 代码块）
        let json_str = extract_json(&scene_json)
            .ok_or_else(|| AppError::BadRequest("无法解析场景方案".into()))?;

        let scene: Scene = serde_json::from_str(json_str)
            .map_err(|e| AppError::BadRequest(format!("场景方案格式错误: {}", e)))?;

        Ok(scene)
    }

    /// 将场景动作转换为设备命令
    pub async fn plan_actions(&self, scene: &Scene) -> Result<Vec<SceneAction>, AppError> {
        // 场景的动作已在 generate_scene 中生成
        // 这里可以添加动作验证、依赖排序等逻辑
        Ok(scene.actions.clone())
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
