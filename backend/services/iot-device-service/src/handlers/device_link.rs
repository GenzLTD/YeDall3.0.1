//! device-link-v1 result route: 生成手机端 `result_show` 所需的最小结果载荷。
//!
//! 当前为无状态演示实现：字段与 `docs/device-link-v1.md` §3.3 对齐
//! （kind / status / headline / lines / ttl_s），真实 jobfair 结果接入后
//! 只需替换 `build_result` 的数据来源，路由与响应结构保持不变。

use axum::{
    extract::Query,
    http::StatusCode,
    routing::get,
    Json, Router,
};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

const DEFAULT_KIND: &str = "jobfair.checkin";
const TTL_SECONDS: u32 = 120;

#[derive(Debug, Deserialize)]
pub struct ResultQuery {
    pub kind: Option<String>,
    pub short_id: Option<String>,
}

#[derive(Debug, Serialize, PartialEq)]
pub struct DeviceLinkResult {
    pub kind: String,
    pub status: String,
    pub headline: String,
    pub lines: Vec<String>,
    pub ttl_s: u32,
}

pub fn build_result(kind: &str) -> Option<DeviceLinkResult> {
    let (headline, lines, ttl_s) = match kind {
        "jobfair.checkin" => (
            "签到成功",
            vec!["09:42 入场", "今日 3 个匹配岗位"],
            TTL_SECONDS,
        ),
        "jobfair.nearby" => (
            "附近岗位",
            vec!["3 家企业正在招聘", "距离 200m"],
            TTL_SECONDS,
        ),
        "device.status" => ("设备正常", vec!["电量 82%", "已连接"], 60),
        _ => return None,
    };
    Some(DeviceLinkResult {
        kind: kind.to_string(),
        status: "ok".to_string(),
        headline: headline.to_string(),
        lines: lines.into_iter().map(str::to_string).collect(),
        ttl_s,
    })
}

pub async fn get_result(
    Query(query): Query<ResultQuery>,
) -> Result<Json<DeviceLinkResult>, (StatusCode, Json<Value>)> {
    let kind = query.kind.as_deref().unwrap_or(DEFAULT_KIND);
    if let Some(short_id) = query.short_id.as_deref() {
        tracing::info!(short_id = %short_id, kind = %kind, "device-link result requested");
    }
    build_result(kind).map(Json).ok_or_else(|| {
        (
            StatusCode::BAD_REQUEST,
            Json(json!({ "error": "unsupported kind", "kind": kind })),
        )
    })
}

pub fn device_link_router() -> Router {
    Router::new().route("/v1/device-link/result", get(get_result))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn jobfair_checkin_matches_contract() {
        let result = build_result("jobfair.checkin").expect("kind supported");
        assert_eq!(result.kind, "jobfair.checkin");
        assert_eq!(result.status, "ok");
        assert_eq!(result.headline, "签到成功");
        assert_eq!(result.lines.len(), 2);
        assert!(result.ttl_s >= 30 && result.ttl_s <= 600);
        assert!(result.headline.chars().count() <= 24);
        assert!(result.lines.iter().all(|line| line.chars().count() <= 20));
    }

    #[test]
    fn unknown_kind_is_rejected() {
        assert!(build_result("jobfair.unknown").is_none());
    }
}
