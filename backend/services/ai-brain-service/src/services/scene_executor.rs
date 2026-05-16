// AI Brain Service — 场景执行引擎
// 负责执行 AI 生成的设备自动化场景

use crate::error::AppError;
use crate::models::{GeneratedScene, SceneAction};
use reqwest::Client;
use serde::{Deserialize, Serialize};
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::RwLock;
use tokio::time::{sleep, Instant};

/// 场景执行状态
#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum ExecutionStatus {
    Pending,
    Running,
    Completed,
    Failed { reason: String },
    Cancelled,
}

/// 场景执行结果
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ExecutionResult {
    pub scene_id: String,
    pub status: ExecutionStatus,
    pub executed_actions: Vec<ActionResult>,
    pub total_duration_ms: u64,
    pub started_at: chrono::DateTime<chrono::Utc>,
    pub finished_at: Option<chrono::DateTime<chrono::Utc>>,
}

/// 单个动作执行结果
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ActionResult {
    pub action_index: usize,
    pub device_id: String,
    pub command: String,
    pub success: bool,
    pub response: Option<serde_json::Value>,
    pub error: Option<String>,
    pub duration_ms: u64,
}

/// 场景执行器
pub struct SceneExecutor {
    http_client: Client,
    device_service_url: String,
    running_executions: Arc<RwLock<std::collections::HashMap<String, ExecutionResult>>>,
}

impl SceneExecutor {
    /// 创建新的场景执行器
    pub fn new(device_service_host: &str, device_service_port: u16) -> Self {
        let http_client = Client::builder()
            .timeout(Duration::from_secs(30))
            .build()
            .expect("Failed to build HTTP client");

        let device_service_url = format!("http://{}:{}", device_service_host, device_service_port);

        Self {
            http_client,
            device_service_url,
            running_executions: Arc::new(RwLock::new(std::collections::HashMap::new())),
        }
    }

    /// 执行场景
    ///
    /// # Arguments
    /// * `scene_id` - 场景 ID
    /// * `scene` - 场景方案
    ///
    /// # Returns
    /// 执行结果
    pub async fn execute(
        &self,
        scene_id: String,
        scene: &GeneratedScene,
    ) -> Result<ExecutionResult, AppError> {
        let start = Instant::now();
        let started_at = chrono::Utc::now();

        tracing::info!("开始执行场景: {} ({})", scene.name, scene_id);

        let mut executed_actions = Vec::new();
        let mut all_success = true;
        let mut first_error: Option<String> = None;

        // 按顺序执行每个动作
        for (index, action) in scene.actions.iter().enumerate() {
            let action_start = Instant::now();

            match self.execute_action(&action).await {
                Ok(response) => {
                    let duration_ms = action_start.elapsed().as_millis() as u64;
                    tracing::info!(
                        "动作 {} 完成: {} -> {} ({}ms)",
                        index,
                        action.device_id,
                        action.command,
                        duration_ms
                    );

                    executed_actions.push(ActionResult {
                        action_index: index,
                        device_id: action.device_id.clone(),
                        command: action.command.clone(),
                        success: true,
                        response: Some(response),
                        error: None,
                        duration_ms,
                    });

                    // 如果动作指定了延迟，等待后再执行下一个动作
                    if let Some(delay_ms) = action.delay_ms {
                        if delay_ms > 0 {
                            tracing::debug!("等待 {}ms 后执行下一个动作", delay_ms);
                            sleep(Duration::from_millis(delay_ms as u64)).await;
                        }
                    }
                }
                Err(e) => {
                    let duration_ms = action_start.elapsed().as_millis() as u64;
                    tracing::error!(
                        "动作 {} 失败: {} -> {}: {}",
                        index,
                        action.device_id,
                        action.command,
                        e
                    );

                    executed_actions.push(ActionResult {
                        action_index: index,
                        device_id: action.device_id.clone(),
                        command: action.command.clone(),
                        success: false,
                        response: None,
                        error: Some(e.to_string()),
                        duration_ms,
                    });

                    all_success = false;
                    first_error = Some(e.to_string());
                    break; // 遇到错误停止执行
                }
            }
        }

        let total_duration_ms = start.elapsed().as_millis() as u64;
        let finished_at = chrono::Utc::now();

        let status = if all_success {
            ExecutionStatus::Completed
        } else {
            ExecutionStatus::Failed {
                reason: first_error.unwrap_or_else(|| "Unknown error".to_string()),
            }
        };

        let result = ExecutionResult {
            scene_id: scene_id.clone(),
            status,
            executed_actions,
            total_duration_ms,
            started_at,
            finished_at: Some(finished_at),
        };

        tracing::info!(
            "场景执行完成: {} - 耗时 {}ms - {}",
            scene.name,
            total_duration_ms,
            match &result.status {
                ExecutionStatus::Completed => "成功",
                ExecutionStatus::Failed { .. } => "失败",
                _ => "未知",
            }
        );

        // 记录执行结果
        let mut executions = self.running_executions.write().await;
        executions.insert(scene_id, result.clone());

        Ok(result)
    }

    /// 执行单个设备动作
    async fn execute_action(&self, action: &SceneAction) -> Result<serde_json::Value, AppError> {
        let url = format!(
            "{}/api/devices/{}/control",
            self.device_service_url, action.device_id
        );

        let payload = serde_json::json!({
            "action": action.command,
            "params": action.params,
        });

        let resp = self
            .http_client
            .post(&url)
            .json(&payload)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("HTTP request failed: {}", e)))?;

        let status = resp.status();
        if !status.is_success() {
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!(
                "Device control failed: {} - {}",
                status, body
            )));
        }

        resp.json()
            .await
            .map_err(|e| AppError::Internal(format!("Failed to parse response: {}", e)))
    }

    /// 获取执行状态
    pub async fn get_execution(&self, scene_id: &str) -> Option<ExecutionResult> {
        let executions = self.running_executions.read().await;
        executions.get(scene_id).cloned()
    }

    /// 获取最近的执行历史
    pub async fn get_recent_executions(&self, limit: usize) -> Vec<ExecutionResult> {
        let executions = self.running_executions.read().await;
        let mut results: Vec<_> = executions.values().cloned().collect();
        results.sort_by(|a, b| b.started_at.cmp(&a.started_at));
        results.truncate(limit);
        results
    }

    /// 清理旧的执行记录（保留最近的 N 条）
    pub async fn cleanup_old_executions(&self, keep_last: usize) {
        let mut executions = self.running_executions.write().await;
        let mut results: Vec<_> = executions.drain().collect();
        results.sort_by(|a, b| b.1.started_at.cmp(&a.1.started_at));
        results.truncate(keep_last);
        for (id, result) in results {
            executions.insert(id, result);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_execution_status_serialization() {
        let status = ExecutionStatus::Failed {
            reason: "Test error".to_string(),
        };
        let json = serde_json::to_string(&status).unwrap();
        assert!(json.contains("Test error"));
    }
}
