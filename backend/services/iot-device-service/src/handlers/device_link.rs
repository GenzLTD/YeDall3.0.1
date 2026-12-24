//! device-link-v1 result route + short_id binding.
//!
//! `GET /v1/device-link/result` returns the payload consumed by `result_show`.
//! When `DEVICE_LINK_REQUIRE_AUTH` is enabled it also requires a Bearer access
//! token and a `device_link_bindings` row owned by that user.
//!
//! `POST /v1/device-link/bind` records `short_id -> user_id` for the current
//! token holder. A short_id is still a query handle, never a credential.

use axum::{
    extract::{Query, State},
    http::{HeaderMap, StatusCode},
    routing::{get, post},
    Json, Router,
};
use jsonwebtoken::{decode, DecodingKey, Validation};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

use crate::handlers::device::AppState;

const DEFAULT_KIND: &str = "jobfair.checkin";
const TTL_SECONDS: u32 = 120;
const RATE_LIMIT: u32 = 30;
const RATE_WINDOW: Duration = Duration::from_secs(60);

#[derive(Debug, Deserialize)]
pub struct ResultQuery {
    pub kind: Option<String>,
    pub short_id: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct BindRequest {
    pub short_id: String,
}

#[derive(Debug, Serialize, PartialEq)]
pub struct DeviceLinkResult {
    pub kind: String,
    pub status: String,
    pub headline: String,
    pub lines: Vec<String>,
    pub ttl_s: u32,
}

#[derive(Debug, Deserialize)]
struct Claims {
    sub: String,
    exp: i64,
    #[serde(default)]
    token_type: Option<String>,
}

struct RateWindow {
    started: Instant,
    count: u32,
}

static RATE_LIMITER: OnceLock<Mutex<HashMap<String, RateWindow>>> = OnceLock::new();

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

fn auth_required() -> bool {
    std::env::var("DEVICE_LINK_REQUIRE_AUTH")
        .map(|value| value == "1" || value.eq_ignore_ascii_case("true"))
        .unwrap_or(false)
}

fn jwt_secret() -> Option<String> {
    std::env::var("JWT_SECRET")
        .ok()
        .filter(|value| !value.is_empty())
}

fn error(status: StatusCode, message: &str) -> (StatusCode, Json<Value>) {
    (
        status,
        Json(json!({ "code": status.as_u16(), "message": message, "success": false })),
    )
}

fn verify_bearer(headers: &HeaderMap) -> Result<String, (StatusCode, Json<Value>)> {
    let secret = jwt_secret()
        .ok_or_else(|| error(StatusCode::INTERNAL_SERVER_ERROR, "JWT_SECRET missing"))?;
    let token = headers
        .get(axum::http::header::AUTHORIZATION)
        .and_then(|value| value.to_str().ok())
        .and_then(|value| value.strip_prefix("Bearer "))
        .ok_or_else(|| error(StatusCode::UNAUTHORIZED, "missing bearer token"))?;
    let data = decode::<Claims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()),
        &Validation::default(),
    )
    .map_err(|_| error(StatusCode::UNAUTHORIZED, "invalid or expired token"))?;
    if data.claims.exp <= 0 {
        return Err(error(StatusCode::UNAUTHORIZED, "invalid token expiry"));
    }
    if let Some(token_type) = data.claims.token_type.as_deref() {
        if token_type != "access" {
            return Err(error(StatusCode::UNAUTHORIZED, "access token required"));
        }
    }
    Ok(data.claims.sub)
}

fn rate_allow(key: &str) -> bool {
    let limiter = RATE_LIMITER.get_or_init(|| Mutex::new(HashMap::new()));
    let mut map = match limiter.lock() {
        Ok(guard) => guard,
        Err(poisoned) => poisoned.into_inner(),
    };
    let now = Instant::now();
    if map.len() > 10_000 {
        map.retain(|_, window| now.duration_since(window.started) < RATE_WINDOW);
    }
    let window = map.entry(key.to_string()).or_insert(RateWindow {
        started: now,
        count: 0,
    });
    if now.duration_since(window.started) >= RATE_WINDOW {
        window.started = now;
        window.count = 0;
    }
    if window.count >= RATE_LIMIT {
        return false;
    }
    window.count += 1;
    true
}

fn valid_short_id(value: &str) -> bool {
    let len = value.len();
    (4..=32).contains(&len) && value.chars().all(|c| c.is_ascii_alphanumeric())
}

pub async fn get_result(
    State(state): State<AppState>,
    headers: HeaderMap,
    Query(query): Query<ResultQuery>,
) -> Result<Json<DeviceLinkResult>, (StatusCode, Json<Value>)> {
    let kind = query.kind.as_deref().unwrap_or(DEFAULT_KIND);
    let require_auth = auth_required();
    let short_id = query.short_id.as_deref();

    let rate_key = if require_auth {
        let user_id = verify_bearer(&headers)?;
        let short_id =
            short_id.ok_or_else(|| error(StatusCode::BAD_REQUEST, "short_id required"))?;
        if !valid_short_id(short_id) {
            return Err(error(StatusCode::BAD_REQUEST, "invalid short_id"));
        }
        let owner: Option<(String,)> =
            sqlx::query_as("SELECT user_id::text FROM device_link_bindings WHERE short_id = $1")
                .bind(short_id)
                .fetch_optional(&state.pg)
                .await
                .map_err(|err| {
                    tracing::error!(error = %err, "device-link binding lookup failed");
                    error(StatusCode::INTERNAL_SERVER_ERROR, "database error")
                })?;
        match owner {
            Some((owner_id,)) if owner_id == user_id => {}
            Some(_) => {
                return Err(error(
                    StatusCode::FORBIDDEN,
                    "short_id bound to another user",
                ))
            }
            None => {
                return Err(error(
                    StatusCode::FORBIDDEN,
                    "short_id is not bound to the current user",
                ))
            }
        }
        format!("user:{}", user_id)
    } else {
        format!("anon:{}", short_id.unwrap_or("-"))
    };

    if !rate_allow(&rate_key) {
        return Err(error(StatusCode::TOO_MANY_REQUESTS, "rate limit exceeded"));
    }

    if let Some(short_id) = short_id {
        tracing::info!(short_id = %short_id, kind = %kind, "device-link result requested");
    }
    build_result(kind).map(Json).ok_or_else(|| {
        (
            StatusCode::BAD_REQUEST,
            Json(json!({ "error": "unsupported kind", "kind": kind })),
        )
    })
}

pub async fn bind(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(request): Json<BindRequest>,
) -> Result<Json<Value>, (StatusCode, Json<Value>)> {
    let user_id = verify_bearer(&headers)?;
    if !valid_short_id(&request.short_id) {
        return Err(error(StatusCode::BAD_REQUEST, "invalid short_id"));
    }
    if !rate_allow(&format!("bind:{}", user_id)) {
        return Err(error(StatusCode::TOO_MANY_REQUESTS, "rate limit exceeded"));
    }

    let existing: Option<(String,)> =
        sqlx::query_as("SELECT user_id::text FROM device_link_bindings WHERE short_id = $1")
            .bind(&request.short_id)
            .fetch_optional(&state.pg)
            .await
            .map_err(|err| {
                tracing::error!(error = %err, "device-link binding lookup failed");
                error(StatusCode::INTERNAL_SERVER_ERROR, "database error")
            })?;

    match existing {
        Some((owner,)) if owner != user_id => {
            return Err(error(
                StatusCode::CONFLICT,
                "short_id already bound to another user",
            ))
        }
        Some(_) => {
            sqlx::query("UPDATE device_link_bindings SET updated_at = NOW() WHERE short_id = $1")
                .bind(&request.short_id)
                .execute(&state.pg)
                .await
                .map_err(|err| {
                    tracing::error!(error = %err, "device-link binding update failed");
                    error(StatusCode::INTERNAL_SERVER_ERROR, "database error")
                })?;
        }
        None => {
            sqlx::query(
                "INSERT INTO device_link_bindings (short_id, user_id) VALUES ($1, $2::uuid)",
            )
            .bind(&request.short_id)
            .bind(&user_id)
            .execute(&state.pg)
            .await
            .map_err(|err| {
                tracing::error!(error = %err, "device-link binding insert failed");
                error(StatusCode::INTERNAL_SERVER_ERROR, "database error")
            })?;
        }
    }

    Ok(Json(json!({ "bound": true, "short_id": request.short_id })))
}

pub fn device_link_router() -> Router<AppState> {
    Router::new()
        .route("/v1/device-link/result", get(get_result))
        .route("/v1/device-link/bind", post(bind))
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

    #[test]
    fn short_id_rules() {
        assert!(valid_short_id("defc"));
        assert!(!valid_short_id("abc"));
        assert!(!valid_short_id("abc-def"));
        assert!(valid_short_id("A1b2C3d4"));
    }
}
