//! # 设备数据库操作
//!
//! 设备 CRUD + 控制 + 日志 + 固件 + 分享

use serde_json::Value as JsonValue;
use sqlx::{PgPool, Row};
use uuid::Uuid;
use zervi_common::Result;

use crate::models::device::{DeviceDetailInfo, DeviceInfo, DeviceLogInfo, FirmwareInfo, ShareInfo};

// ==================== 设备查询 ====================

/// 查询组织下的设备列表（用户必须是组织成员才可见）
pub async fn find_devices_by_org(
    pool: &PgPool,
    org_id: Uuid,
    status_filter: Option<&str>,
    type_filter: Option<&str>,
) -> Result<Vec<DeviceInfo>> {
    let mut sql = String::from(
        "SELECT d.id, d.org_id, d.name, d.device_type, d.model, d.status, d.state,
                d.firmware_ver, d.last_seen_at, d.created_at
         FROM devices d
         WHERE d.org_id = $1 AND d.is_active = TRUE",
    );

    let mut param_idx = 2u32;
    if status_filter.is_some() {
        sql.push_str(&format!(" AND d.status = ${}", param_idx));
        param_idx += 1;
    }
    if type_filter.is_some() {
        sql.push_str(&format!(" AND d.device_type = ${}", param_idx));
    }

    sql.push_str(" ORDER BY d.created_at DESC");

    let mut q = sqlx::query(&sql).bind(org_id);

    if let Some(s) = status_filter {
        q = q.bind(s);
    }
    if let Some(t) = type_filter {
        q = q.bind(t);
    }

    let rows = q.fetch_all(pool).await?;

    Ok(rows
        .iter()
        .map(|r| DeviceInfo {
            id: r.get::<Uuid, _>("id").to_string(),
            org_id: r.get::<Uuid, _>("org_id").to_string(),
            name: r.get("name"),
            device_type: r.get("device_type"),
            model: r
                .try_get::<Option<String>, _>("model")
                .unwrap_or_default()
                .unwrap_or_default(),
            status: r.get("status"),
            state: r
                .try_get::<JsonValue, _>("state")
                .unwrap_or_else(|_| JsonValue::Object(Default::default())),
            firmware_ver: r
                .try_get::<Option<String>, _>("firmware_ver")
                .unwrap_or_default()
                .unwrap_or_default(),
            last_seen_at: r
                .try_get::<Option<chrono::DateTime<chrono::Utc>>, _>("last_seen_at")
                .unwrap_or_default()
                .map(|t| t.to_rfc3339())
                .unwrap_or_default(),
            created_at: r
                .get::<chrono::DateTime<chrono::Utc>, _>("created_at")
                .to_rfc3339(),
        })
        .collect())
}

/// 查询设备详情
pub async fn find_device_by_id(pool: &PgPool, device_id: Uuid) -> Result<Option<DeviceDetailInfo>> {
    let row = sqlx::query(
        "SELECT id, org_id, name, device_type, model, mqtt_client_id, firmware_ver,
                metadata, state, status, last_seen_at, is_active, created_at, updated_at
         FROM devices WHERE id = $1 AND is_active = TRUE",
    )
    .bind(device_id)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| DeviceDetailInfo {
        id: r.get::<Uuid, _>("id").to_string(),
        org_id: r.get::<Uuid, _>("org_id").to_string(),
        name: r.get("name"),
        device_type: r.get("device_type"),
        model: r
            .try_get::<Option<String>, _>("model")
            .unwrap_or_default()
            .unwrap_or_default(),
        mqtt_client_id: r
            .try_get::<Option<String>, _>("mqtt_client_id")
            .unwrap_or_default()
            .unwrap_or_default(),
        firmware_ver: r
            .try_get::<Option<String>, _>("firmware_ver")
            .unwrap_or_default()
            .unwrap_or_default(),
        metadata: r
            .try_get::<JsonValue, _>("metadata")
            .unwrap_or_else(|_| JsonValue::Object(Default::default())),
        state: r
            .try_get::<JsonValue, _>("state")
            .unwrap_or_else(|_| JsonValue::Object(Default::default())),
        status: r.get("status"),
        last_seen_at: r
            .try_get::<Option<chrono::DateTime<chrono::Utc>>, _>("last_seen_at")
            .unwrap_or_default()
            .map(|t| t.to_rfc3339())
            .unwrap_or_default(),
        is_active: r.get("is_active"),
        created_at: r
            .get::<chrono::DateTime<chrono::Utc>, _>("created_at")
            .to_rfc3339(),
        updated_at: r
            .get::<chrono::DateTime<chrono::Utc>, _>("updated_at")
            .to_rfc3339(),
    }))
}

/// 查询设备所属的组织 ID
pub async fn find_device_org_id(pool: &PgPool, device_id: Uuid) -> Result<Option<Uuid>> {
    let row = sqlx::query("SELECT org_id FROM devices WHERE id = $1 AND is_active = TRUE")
        .bind(device_id)
        .fetch_optional(pool)
        .await?;

    Ok(row.map(|r| r.get::<Uuid, _>("org_id")))
}

// ==================== 设备 CRUD ====================

/// 添加设备
pub async fn create_device(
    pool: &PgPool,
    org_id: Uuid,
    name: &str,
    device_type: &str,
    model: Option<&str>,
    mqtt_client_id: Option<&str>,
    state: &JsonValue,
) -> Result<DeviceInfo> {
    let row = sqlx::query(
        "INSERT INTO devices (org_id, name, device_type, model, mqtt_client_id, state)
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING id, org_id, name, device_type, model, status, state,
                   firmware_ver, last_seen_at, created_at",
    )
    .bind(org_id)
    .bind(name)
    .bind(device_type)
    .bind(model)
    .bind(mqtt_client_id)
    .bind(state)
    .fetch_one(pool)
    .await?;

    Ok(DeviceInfo {
        id: row.get::<Uuid, _>("id").to_string(),
        org_id: row.get::<Uuid, _>("org_id").to_string(),
        name: row.get("name"),
        device_type: row.get("device_type"),
        model: row
            .try_get::<Option<String>, _>("model")
            .unwrap_or_default()
            .unwrap_or_default(),
        status: row.get("status"),
        state: row
            .try_get::<JsonValue, _>("state")
            .unwrap_or_else(|_| JsonValue::Object(Default::default())),
        firmware_ver: row
            .try_get::<Option<String>, _>("firmware_ver")
            .unwrap_or_default()
            .unwrap_or_default(),
        last_seen_at: row
            .try_get::<Option<chrono::DateTime<chrono::Utc>>, _>("last_seen_at")
            .unwrap_or_default()
            .map(|t| t.to_rfc3339())
            .unwrap_or_default(),
        created_at: row
            .get::<chrono::DateTime<chrono::Utc>, _>("created_at")
            .to_rfc3339(),
    })
}

/// 更新设备信息
pub async fn update_device(
    pool: &PgPool,
    device_id: Uuid,
    name: Option<&str>,
    model: Option<&str>,
) -> Result<()> {
    sqlx::query(
        "UPDATE devices SET name = COALESCE($1, name), model = COALESCE($2, model)
         WHERE id = $3 AND is_active = TRUE",
    )
    .bind(name)
    .bind(model)
    .bind(device_id)
    .execute(pool)
    .await?;

    Ok(())
}

/// 软删除设备
pub async fn delete_device(pool: &PgPool, device_id: Uuid) -> Result<()> {
    sqlx::query("UPDATE devices SET is_active = FALSE WHERE id = $1")
        .bind(device_id)
        .execute(pool)
        .await?;
    Ok(())
}

// ==================== 设备控制 ====================

/// 控制设备（更新 state JSON）
pub async fn control_device(
    pool: &PgPool,
    device_id: Uuid,
    commands: &JsonValue,
) -> Result<JsonValue> {
    // 读取当前 state，合并 commands，写回
    let row = sqlx::query("SELECT state FROM devices WHERE id = $1 AND is_active = TRUE")
        .bind(device_id)
        .fetch_one(pool)
        .await?;

    let mut current_state: JsonValue = row
        .try_get::<JsonValue, _>("state")
        .unwrap_or_else(|_| JsonValue::Object(Default::default()));

    // 合并 commands 到 current_state
    if let (JsonValue::Object(ref mut state_map), JsonValue::Object(ref cmd_map)) =
        (&mut current_state, commands)
    {
        for (k, v) in cmd_map {
            state_map.insert(k.clone(), v.clone());
        }
    }

    // 写回
    sqlx::query("UPDATE devices SET state = $1 WHERE id = $2")
        .bind(&current_state)
        .bind(device_id)
        .execute(pool)
        .await?;

    // 记录控制命令日志
    sqlx::query(
        "INSERT INTO device_messages (device_id, topic, payload, direction)
         VALUES ($1, 'control', $2, 'up')",
    )
    .bind(device_id)
    .bind(commands)
    .execute(pool)
    .await?;

    Ok(current_state)
}

/// 获取设备当前状态（仅 state 字段）
pub async fn get_device_state(pool: &PgPool, device_id: Uuid) -> Result<JsonValue> {
    let row = sqlx::query("SELECT state, status FROM devices WHERE id = $1 AND is_active = TRUE")
        .bind(device_id)
        .fetch_one(pool)
        .await?;

    let state = row
        .try_get::<JsonValue, _>("state")
        .unwrap_or_else(|_| JsonValue::Object(Default::default()));
    let status: String = row.get("status");

    // 返回 state + status
    let mut result = serde_json::Map::new();
    if let JsonValue::Object(m) = state {
        result = m;
    }
    result.insert("status".to_string(), JsonValue::String(status));

    Ok(JsonValue::Object(result))
}

// ==================== 设备配网 ====================

/// 设备配网（更新 WiFi 信息并设置 mqtt_client_id）
pub async fn provision_device(
    pool: &PgPool,
    device_id: Uuid,
    mqtt_client_id: Option<&str>,
) -> Result<()> {
    sqlx::query(
        "UPDATE devices SET mqtt_client_id = COALESCE($1, mqtt_client_id), status = 'offline'
         WHERE id = $2 AND is_active = TRUE",
    )
    .bind(mqtt_client_id)
    .bind(device_id)
    .execute(pool)
    .await?;

    Ok(())
}

// ==================== 设备日志 ====================

/// 查询设备消息日志
pub async fn find_device_logs(
    pool: &PgPool,
    device_id: Uuid,
    limit: i64,
) -> Result<Vec<DeviceLogInfo>> {
    let rows = sqlx::query(
        "SELECT id, topic, payload, direction, created_at
         FROM device_messages
         WHERE device_id = $1
         ORDER BY created_at DESC
         LIMIT $2",
    )
    .bind(device_id)
    .bind(limit)
    .fetch_all(pool)
    .await?;

    Ok(rows
        .iter()
        .map(|r| DeviceLogInfo {
            id: r.get::<Uuid, _>("id").to_string(),
            topic: r.get("topic"),
            payload: r
                .try_get::<JsonValue, _>("payload")
                .unwrap_or_else(|_| JsonValue::Object(Default::default())),
            direction: r.get("direction"),
            created_at: r
                .get::<chrono::DateTime<chrono::Utc>, _>("created_at")
                .to_rfc3339(),
        })
        .collect())
}

// ==================== 固件管理 ====================

/// 获取设备固件信息
pub async fn get_firmware_info(pool: &PgPool, device_id: Uuid) -> Result<FirmwareInfo> {
    let row = sqlx::query(
        "SELECT firmware_ver, device_type FROM devices WHERE id = $1 AND is_active = TRUE",
    )
    .bind(device_id)
    .fetch_one(pool)
    .await?;

    let current_version: String = row
        .try_get::<Option<String>, _>("firmware_ver")
        .unwrap_or_default()
        .unwrap_or_default();

    let _device_type: String = row.get("device_type");

    // TODO: 对接固件版本服务，目前返回模拟数据
    let latest_version = if current_version.is_empty() {
        "1.0.0".to_string()
    } else {
        current_version.clone()
    };

    Ok(FirmwareInfo {
        current_version: current_version.clone(),
        latest_version: latest_version.clone(),
        has_update: current_version != latest_version && !current_version.is_empty(),
    })
}

/// 升级设备固件
pub async fn upgrade_firmware(pool: &PgPool, device_id: Uuid, version: &str) -> Result<()> {
    sqlx::query("UPDATE devices SET firmware_ver = $1 WHERE id = $2 AND is_active = TRUE")
        .bind(version)
        .bind(device_id)
        .execute(pool)
        .await?;

    // 记录升级日志
    sqlx::query(
        "INSERT INTO device_messages (device_id, topic, payload, direction)
         VALUES ($1, 'firmware/upgrade', $2, 'up')",
    )
    .bind(device_id)
    .bind(serde_json::json!({ "version": version }))
    .execute(pool)
    .await?;

    Ok(())
}

// ==================== 设备分享 ====================

/// 生成设备分享码
pub async fn create_share_code(
    pool: &PgPool,
    device_id: Uuid,
    shared_by: Uuid,
    expires_hours: Option<i32>,
) -> Result<ShareInfo> {
    // 生成 8 位随机码
    let share_code = generate_share_code();
    let expires_at = expires_hours.map(|h| chrono::Utc::now() + chrono::Duration::hours(h as i64));

    sqlx::query(
        "INSERT INTO device_shares (device_id, share_code, shared_by, expires_at)
         VALUES ($1, $2, $3, $4)",
    )
    .bind(device_id)
    .bind(&share_code)
    .bind(shared_by)
    .bind(expires_at)
    .execute(pool)
    .await?;

    Ok(ShareInfo {
        share_code,
        expires_at: expires_at.map(|t| t.to_rfc3339()),
    })
}

/// 通过分享码将设备分享给用户
pub async fn share_device_to_user(
    pool: &PgPool,
    device_id: Uuid,
    phone: &str,
    shared_by: Uuid,
) -> Result<String> {
    // 查找目标用户
    let user_row = sqlx::query("SELECT id FROM users WHERE phone = $1 AND is_active = TRUE")
        .bind(phone)
        .fetch_optional(pool)
        .await?
        .ok_or_else(|| sqlx::Error::RowNotFound)?;

    let target_user_id: Uuid = user_row.get("id");

    // 创建设备绑定
    sqlx::query(
        "INSERT INTO device_bindings (device_id, user_id, role)
         VALUES ($1, $2, 'viewer')
         ON CONFLICT (device_id, user_id) DO NOTHING",
    )
    .bind(device_id)
    .bind(target_user_id)
    .execute(pool)
    .await?;

    // 记录分享
    let share_code = generate_share_code();
    sqlx::query(
        "INSERT INTO device_shares (device_id, share_code, shared_by, shared_with)
         VALUES ($1, $2, $3, $4)",
    )
    .bind(device_id)
    .bind(&share_code)
    .bind(shared_by)
    .bind(target_user_id)
    .execute(pool)
    .await?;

    Ok(share_code)
}

/// 查询设备分享信息
pub async fn find_device_share(pool: &PgPool, device_id: Uuid) -> Result<Option<ShareInfo>> {
    let row = sqlx::query(
        "SELECT share_code, expires_at FROM device_shares
         WHERE device_id = $1
         ORDER BY created_at DESC LIMIT 1",
    )
    .bind(device_id)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| ShareInfo {
        share_code: r.get("share_code"),
        expires_at: r
            .try_get::<Option<chrono::DateTime<chrono::Utc>>, _>("expires_at")
            .unwrap_or_default()
            .map(|t| t.to_rfc3339()),
    }))
}

// ==================== 辅助函数 ====================

/// 生成 8 位随机分享码
fn generate_share_code() -> String {
    use std::fmt::Write;
    // 使用时间戳纳秒生成 8 位十六进制码
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos();
    let bytes = (now as u32).to_le_bytes();
    let mut s = String::with_capacity(8);
    for b in bytes {
        write!(s, "{:02X}", b).unwrap();
    }
    s
}

/// 检查用户是否是设备的组织成员（用于权限验证）
pub async fn is_org_member(pool: &PgPool, org_id: Uuid, user_id: Uuid) -> Result<bool> {
    let row =
        sqlx::query("SELECT 1 AS exists_flag FROM org_members WHERE org_id = $1 AND user_id = $2")
            .bind(org_id)
            .bind(user_id)
            .fetch_optional(pool)
            .await?;

    Ok(row.is_some())
}
