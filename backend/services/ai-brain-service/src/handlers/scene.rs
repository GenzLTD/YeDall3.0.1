// handlers/scene.rs — 场景执行接口

use crate::error::AppError;
use crate::models::AppState;
use crate::services::scene_executor::{ExecutionResult, SceneExecutor};
use axum::{
    extract::{Path, State},
    Json,
};
use serde::{Deserialize, Serialize};
use std::sync::Arc;

/// 场景执行请求
#[derive(Debug, Deserialize)]
pub struct ExecuteSceneRequest {
    pub scene_id: String,
    pub scene: crate::models::GeneratedScene,
}

/// 场景执行响应
#[derive(Serialize)]
pub struct ExecuteSceneResponse {
    pub success: bool,
    pub execution: ExecutionResult,
}

/// POST /api/ai/scene/execute — 执行场景
pub async fn execute_scene(
    State(state): State<Arc<AppState>>,
    Json(req): Json<ExecuteSceneRequest>,
) -> Result<Json<ExecuteSceneResponse>, AppError> {
    let result = state
        .scene_executor
        .execute(req.scene_id, &req.scene)
        .await?;

    Ok(Json(ExecuteSceneResponse {
        success: matches!(
            result.status,
            crate::services::scene_executor::ExecutionStatus::Completed
        ),
        execution: result,
    }))
}

/// GET /api/ai/scene/execution/:scene_id — 获取执行状态
pub async fn get_execution_status(
    State(state): State<Arc<AppState>>,
    Path(scene_id): Path<String>,
) -> Result<Json<ExecutionResult>, AppError> {
    state
        .scene_executor
        .get_execution(&scene_id)
        .await
        .ok_or_else(|| AppError::NotFound(format!("Execution not found: {}", scene_id)))
        .map(Json)
}

/// GET /api/ai/scene/executions — 获取最近的执行历史
#[derive(Deserialize)]
pub struct RecentExecutionsQuery {
    pub limit: Option<usize>,
}

pub async fn get_recent_executions(
    State(state): State<Arc<AppState>>,
    axum::extract::Query(query): axum::extract::Query<RecentExecutionsQuery>,
) -> Json<Vec<ExecutionResult>> {
    let limit = query.limit.unwrap_or(10);
    let executions = state.scene_executor.get_recent_executions(limit).await;
    Json(executions)
}
