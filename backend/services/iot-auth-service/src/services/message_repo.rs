//! # 消息中心数据库操作
//!
//! 站内通知/组织申请/系统消息的 CRUD + 已读 + 未读计数 + 申请处理

use sqlx::{PgPool, Row};
use uuid::Uuid;
use zervi_common::Result;

use crate::models::message::{MessageDetailInfo, MessageInfo, UnreadCount};

// ==================== 消息查询 ====================

/// 查询用户的消息列表（支持类型过滤和分页）
pub async fn find_messages(
    pool: &PgPool,
    user_id: Uuid,
    type_filter: Option<&str>,
    page: i64,
    page_size: i64,
) -> Result<(Vec<MessageInfo>, i64)> {
    let offset = (page - 1) * page_size;

    // 计算总数
    let count_sql = if type_filter.is_some() {
        "SELECT COUNT(*) AS total FROM messages WHERE user_id = $1 AND type = $2"
    } else {
        "SELECT COUNT(*) AS total FROM messages WHERE user_id = $1"
    };

    let total: i64 = if type_filter.is_some() {
        sqlx::query(count_sql)
            .bind(user_id)
            .bind(type_filter.unwrap())
            .fetch_one(pool)
            .await?
            .get("total")
    } else {
        sqlx::query(count_sql)
            .bind(user_id)
            .fetch_one(pool)
            .await?
            .get("total")
    };

    // 查询列表
    let list_sql = if type_filter.is_some() {
        "SELECT id, type, sub_type, title, content, is_read, handled, handle_result,
                ref_id, ref_type, created_at
         FROM messages
         WHERE user_id = $1 AND type = $2
         ORDER BY created_at DESC
         LIMIT $3 OFFSET $4"
    } else {
        "SELECT id, type, sub_type, title, content, is_read, handled, handle_result,
                ref_id, ref_type, created_at
         FROM messages
         WHERE user_id = $1
         ORDER BY created_at DESC
         LIMIT $2 OFFSET $3"
    };

    let rows = if type_filter.is_some() {
        sqlx::query(list_sql)
            .bind(user_id)
            .bind(type_filter.unwrap())
            .bind(page_size)
            .bind(offset)
            .fetch_all(pool)
            .await?
    } else {
        sqlx::query(list_sql)
            .bind(user_id)
            .bind(page_size)
            .bind(offset)
            .fetch_all(pool)
            .await?
    };

    let list = rows
        .iter()
        .map(|r| MessageInfo {
            id: r.get::<Uuid, _>("id").to_string(),
            msg_type: r.get("type"),
            sub_type: r
                .try_get::<Option<String>, _>("sub_type")
                .unwrap_or_default()
                .unwrap_or_default(),
            title: r.get("title"),
            content: r
                .try_get::<Option<String>, _>("content")
                .unwrap_or_default()
                .unwrap_or_default(),
            is_read: r.get("is_read"),
            handled: r.get("handled"),
            handle_result: r
                .try_get::<Option<String>, _>("handle_result")
                .unwrap_or_default()
                .unwrap_or_default(),
            ref_id: r
                .try_get::<Option<Uuid>, _>("ref_id")
                .unwrap_or_default()
                .map(|u| u.to_string())
                .unwrap_or_default(),
            ref_type: r
                .try_get::<Option<String>, _>("ref_type")
                .unwrap_or_default()
                .unwrap_or_default(),
            created_at: r
                .get::<chrono::DateTime<chrono::Utc>, _>("created_at")
                .to_rfc3339(),
        })
        .collect();

    Ok((list, total))
}

/// 查询消息详情
pub async fn find_message_by_id(
    pool: &PgPool,
    message_id: Uuid,
    user_id: Uuid,
) -> Result<Option<MessageDetailInfo>> {
    let row = sqlx::query(
        "SELECT id, type, sub_type, title, content, is_read, handled, handle_result,
                handle_reason, handled_at, handled_by, ref_id, ref_type, created_at
         FROM messages
         WHERE id = $1 AND user_id = $2",
    )
    .bind(message_id)
    .bind(user_id)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| MessageDetailInfo {
        id: r.get::<Uuid, _>("id").to_string(),
        msg_type: r.get("type"),
        sub_type: r
            .try_get::<Option<String>, _>("sub_type")
            .unwrap_or_default()
            .unwrap_or_default(),
        title: r.get("title"),
        content: r
            .try_get::<Option<String>, _>("content")
            .unwrap_or_default()
            .unwrap_or_default(),
        is_read: r.get("is_read"),
        handled: r.get("handled"),
        handle_result: r
            .try_get::<Option<String>, _>("handle_result")
            .unwrap_or_default()
            .unwrap_or_default(),
        handle_reason: r
            .try_get::<Option<String>, _>("handle_reason")
            .unwrap_or_default()
            .unwrap_or_default(),
        handled_at: r
            .try_get::<Option<chrono::DateTime<chrono::Utc>>, _>("handled_at")
            .unwrap_or_default()
            .map(|t| t.to_rfc3339())
            .unwrap_or_default(),
        handled_by: r
            .try_get::<Option<Uuid>, _>("handled_by")
            .unwrap_or_default()
            .map(|u| u.to_string())
            .unwrap_or_default(),
        ref_id: r
            .try_get::<Option<Uuid>, _>("ref_id")
            .unwrap_or_default()
            .map(|u| u.to_string())
            .unwrap_or_default(),
        ref_type: r
            .try_get::<Option<String>, _>("ref_type")
            .unwrap_or_default()
            .unwrap_or_default(),
        created_at: r
            .get::<chrono::DateTime<chrono::Utc>, _>("created_at")
            .to_rfc3339(),
    }))
}

// ==================== 已读操作 ====================

/// 标记单条消息为已读
pub async fn mark_as_read(pool: &PgPool, message_id: Uuid, user_id: Uuid) -> Result<bool> {
    let result = sqlx::query(
        "UPDATE messages SET is_read = TRUE WHERE id = $1 AND user_id = $2 AND is_read = FALSE",
    )
    .bind(message_id)
    .bind(user_id)
    .execute(pool)
    .await?;

    Ok(result.rows_affected() > 0)
}

/// 标记所有消息为已读
pub async fn mark_all_as_read(pool: &PgPool, user_id: Uuid) -> Result<u64> {
    let result =
        sqlx::query("UPDATE messages SET is_read = TRUE WHERE user_id = $1 AND is_read = FALSE")
            .bind(user_id)
            .execute(pool)
            .await?;

    Ok(result.rows_affected())
}

/// 获取未读消息计数（按类型分组）
pub async fn get_unread_count(pool: &PgPool, user_id: Uuid) -> Result<UnreadCount> {
    let row = sqlx::query(
        "SELECT
            COUNT(*)                                          AS total,
            COUNT(*) FILTER (WHERE type = 'system')           AS system,
            COUNT(*) FILTER (WHERE type = 'apply')            AS apply,
            COUNT(*) FILTER (WHERE type = 'personal')         AS personal,
            COUNT(*) FILTER (WHERE type = 'alert')            AS alert
         FROM messages
         WHERE user_id = $1 AND is_read = FALSE",
    )
    .bind(user_id)
    .fetch_one(pool)
    .await?;

    Ok(UnreadCount {
        total: row.get("total"),
        system: row.get("system"),
        apply: row.get("apply"),
        personal: row.get("personal"),
        alert: row.get("alert"),
    })
}

// ==================== 消息删除 ====================

/// 删除消息
pub async fn delete_message(pool: &PgPool, message_id: Uuid, user_id: Uuid) -> Result<bool> {
    let result = sqlx::query("DELETE FROM messages WHERE id = $1 AND user_id = $2")
        .bind(message_id)
        .bind(user_id)
        .execute(pool)
        .await?;

    Ok(result.rows_affected() > 0)
}

// ==================== 申请处理 ====================

/// 处理申请类消息（同意/拒绝）
pub async fn handle_apply(
    pool: &PgPool,
    message_id: Uuid,
    user_id: Uuid,
    action: &str,
    reason: Option<&str>,
) -> Result<bool> {
    let valid_actions = ["approve", "reject"];
    if !valid_actions.contains(&action) {
        return Ok(false);
    }

    let handle_result_str = action;
    let now = chrono::Utc::now();

    let result = sqlx::query(
        "UPDATE messages
         SET handled = TRUE, handle_result = $1, handle_reason = $2,
             handled_at = $3, handled_by = $4, is_read = TRUE
         WHERE id = $5 AND user_id = $6 AND type = 'apply' AND handled = FALSE",
    )
    .bind(handle_result_str)
    .bind(reason)
    .bind(now)
    .bind(user_id)
    .bind(message_id)
    .bind(user_id)
    .execute(pool)
    .await?;

    if result.rows_affected() == 0 {
        return Ok(false);
    }

    // 如果是同意操作，需要执行实际的业务逻辑（如加入组织）
    if action == "approve" {
        // 查询消息的关联资源
        let row = sqlx::query("SELECT ref_id, ref_type, sub_type FROM messages WHERE id = $1")
            .bind(message_id)
            .fetch_optional(pool)
            .await?;

        if let Some(r) = row {
            let ref_type: Option<String> = r.try_get("ref_type").unwrap_or_default();
            let ref_id: Option<Uuid> = r.try_get("ref_id").unwrap_or_default();

            if ref_type.as_deref() == Some("org") {
                if let Some(org_id) = ref_id {
                    // 将用户加入组织
                    sqlx::query(
                        "INSERT INTO org_members (org_id, user_id, role)
                         VALUES ($1, $2, 'member')
                         ON CONFLICT (org_id, user_id) DO NOTHING",
                    )
                    .bind(org_id)
                    .bind(user_id)
                    .execute(pool)
                    .await?;
                }
            }
        }
    }

    Ok(true)
}

// ==================== 消息创建（内部使用）====================

/// 创建系统消息
pub async fn create_message(
    pool: &PgPool,
    user_id: Uuid,
    msg_type: &str,
    sub_type: Option<&str>,
    title: &str,
    content: Option<&str>,
    ref_id: Option<Uuid>,
    ref_type: Option<&str>,
) -> Result<Uuid> {
    let row = sqlx::query(
        "INSERT INTO messages (user_id, type, sub_type, title, content, ref_id, ref_type)
         VALUES ($1, $2, $3, $4, $5, $6, $7)
         RETURNING id",
    )
    .bind(user_id)
    .bind(msg_type)
    .bind(sub_type)
    .bind(title)
    .bind(content)
    .bind(ref_id)
    .bind(ref_type)
    .fetch_one(pool)
    .await?;

    Ok(row.get::<Uuid, _>("id"))
}
