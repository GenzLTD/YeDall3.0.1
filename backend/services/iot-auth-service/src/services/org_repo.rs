//! # 组织数据库操作
//!
//! 组织 CRUD + 成员管理

use sqlx::{PgPool, Row};
use uuid::Uuid;
use zervi_common::Result;

use crate::models::org::{Org, OrgMember, OrgMemberInfo, OrgInfo};

// ==================== 组织 CRUD ====================

/// 查询用户所属的所有组织（含成员角色和成员数）
pub async fn find_orgs_by_user(pool: &PgPool, user_id: Uuid) -> Result<Vec<OrgInfo>> {
    let rows = sqlx::query(
        "SELECT o.id, o.name, o.description, o.avatar, o.org_type, o.owner_id,
                om.role AS my_role,
                (SELECT COUNT(*) FROM org_members WHERE org_id = o.id) AS member_count,
                o.created_at
         FROM organizations o
         JOIN org_members om ON om.org_id = o.id AND om.user_id = $1
         WHERE o.is_active = TRUE
         ORDER BY om.joined_at DESC",
    )
    .bind(user_id)
    .fetch_all(pool)
    .await?;

    Ok(rows
        .iter()
        .map(|r| OrgInfo {
            id: r.get::<Uuid, _>("id").to_string(),
            name: r.get("name"),
            description: r.try_get::<Option<String>, _>("description").unwrap_or_default().unwrap_or_default(),
            avatar: r
                .try_get::<Option<String>, _>("avatar")
                .unwrap_or_default()
                .unwrap_or_else(|| "https://picsum.photos/200".to_string()),
            org_type: r.get("org_type"),
            owner_id: r.get::<Uuid, _>("owner_id").to_string(),
            my_role: r.get("my_role"),
            member_count: r.get::<i64, _>("member_count"),
            created_at: r.get::<chrono::DateTime<chrono::Utc>, _>("created_at").to_rfc3339(),
        })
        .collect())
}

/// 查询组织详情（含当前用户角色）
pub async fn find_org_by_id(
    pool: &PgPool,
    org_id: Uuid,
    user_id: Uuid,
) -> Result<Option<OrgInfo>> {
    let row = sqlx::query(
        "SELECT o.id, o.name, o.description, o.avatar, o.org_type, o.owner_id,
                om.role AS my_role,
                (SELECT COUNT(*) FROM org_members WHERE org_id = o.id) AS member_count,
                o.created_at
         FROM organizations o
         JOIN org_members om ON om.org_id = o.id AND om.user_id = $2
         WHERE o.id = $1 AND o.is_active = TRUE",
    )
    .bind(org_id)
    .bind(user_id)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| OrgInfo {
        id: r.get::<Uuid, _>("id").to_string(),
        name: r.get("name"),
        description: r.try_get::<Option<String>, _>("description").unwrap_or_default().unwrap_or_default(),
        avatar: r
            .try_get::<Option<String>, _>("avatar")
            .unwrap_or_default()
            .unwrap_or_else(|| "https://picsum.photos/200".to_string()),
        org_type: r.get("org_type"),
        owner_id: r.get::<Uuid, _>("owner_id").to_string(),
        my_role: r.get("my_role"),
        member_count: r.get::<i64, _>("member_count"),
        created_at: r.get::<chrono::DateTime<chrono::Utc>, _>("created_at").to_rfc3339(),
    }))
}

/// 创建组织（同时将创建者作为 owner 加入成员表）
pub async fn create_org(
    pool: &PgPool,
    name: &str,
    description: Option<&str>,
    avatar: Option<&str>,
    org_type: &str,
    owner_id: Uuid,
) -> Result<Org> {
    let row = sqlx::query(
        "INSERT INTO organizations (name, description, avatar, org_type, owner_id)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id, name, description, avatar, org_type, owner_id, is_active, created_at, updated_at",
    )
    .bind(name)
    .bind(description)
    .bind(avatar)
    .bind(org_type)
    .bind(owner_id)
    .fetch_one(pool)
    .await?;

    let org = Org {
        id: row.get("id"),
        name: row.get("name"),
        description: row.get("description"),
        avatar: row.get("avatar"),
        org_type: row.get("org_type"),
        owner_id: row.get("owner_id"),
        is_active: row.get("is_active"),
        created_at: row.get("created_at"),
        updated_at: row.get("updated_at"),
    };

    // 创建者自动成为 owner 成员
    sqlx::query(
        "INSERT INTO org_members (org_id, user_id, role) VALUES ($1, $2, 'owner')",
    )
    .bind(org.id)
    .bind(owner_id)
    .execute(pool)
    .await?;

    Ok(org)
}

/// 更新组织信息
pub async fn update_org(
    pool: &PgPool,
    org_id: Uuid,
    name: Option<&str>,
    description: Option<&str>,
    avatar: Option<&str>,
    org_type: Option<&str>,
) -> Result<()> {
    sqlx::query(
        "UPDATE organizations
         SET name        = COALESCE($1, name),
             description = COALESCE($2, description),
             avatar      = COALESCE($3, avatar),
             org_type    = COALESCE($4, org_type)
         WHERE id = $5",
    )
    .bind(name)
    .bind(description)
    .bind(avatar)
    .bind(org_type)
    .bind(org_id)
    .execute(pool)
    .await?;

    Ok(())
}

/// 软删除组织（设置 is_active = false）
pub async fn delete_org(pool: &PgPool, org_id: Uuid) -> Result<()> {
    sqlx::query("UPDATE organizations SET is_active = FALSE WHERE id = $1")
        .bind(org_id)
        .execute(pool)
        .await?;
    Ok(())
}

// ==================== 成员管理 ====================

/// 查询组织成员列表（含用户昵称/头像）
pub async fn find_members_by_org(pool: &PgPool, org_id: Uuid) -> Result<Vec<OrgMemberInfo>> {
    let rows = sqlx::query(
        "SELECT om.id, om.org_id, om.user_id, om.role, om.joined_at,
                u.nickname, COALESCE(u.avatar, 'https://picsum.photos/200') AS avatar
         FROM org_members om
         JOIN users u ON u.id = om.user_id AND u.is_active = TRUE
         WHERE om.org_id = $1
         ORDER BY CASE om.role
             WHEN 'owner'  THEN 0
             WHEN 'admin'  THEN 1
             WHEN 'member' THEN 2
             WHEN 'guest'  THEN 3
         END, om.joined_at",
    )
    .bind(org_id)
    .fetch_all(pool)
    .await?;

    Ok(rows
        .iter()
        .map(|r| OrgMemberInfo {
            id: r.get::<Uuid, _>("id").to_string(),
            org_id: r.get::<Uuid, _>("org_id").to_string(),
            user_id: r.get::<Uuid, _>("user_id").to_string(),
            nickname: r.get("nickname"),
            avatar: r.get("avatar"),
            role: r.get("role"),
            joined_at: r.get::<chrono::DateTime<chrono::Utc>, _>("joined_at").to_rfc3339(),
        })
        .collect())
}

/// 查询用户在某组织中的成员记录
pub async fn find_member(pool: &PgPool, org_id: Uuid, user_id: Uuid) -> Result<Option<OrgMember>> {
    let row = sqlx::query(
        "SELECT id, org_id, user_id, role, joined_at
         FROM org_members WHERE org_id = $1 AND user_id = $2",
    )
    .bind(org_id)
    .bind(user_id)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| OrgMember {
        id: r.get("id"),
        org_id: r.get("org_id"),
        user_id: r.get("user_id"),
        role: r.get("role"),
        joined_at: r.get("joined_at"),
    }))
}

/// 通过手机号查找用户并添加为组织成员
pub async fn add_member_by_phone(
    pool: &PgPool,
    org_id: Uuid,
    phone: &str,
    role: &str,
) -> Result<OrgMemberInfo> {
    // 先查找用户
    let user_row = sqlx::query(
        "SELECT id, nickname, avatar FROM users WHERE phone = $1 AND is_active = TRUE",
    )
    .bind(phone)
    .fetch_optional(pool)
    .await?
    .ok_or_else(|| sqlx::Error::RowNotFound)?;

    let user_id: Uuid = user_row.get("id");

    // 插入成员
    let row = sqlx::query(
        "INSERT INTO org_members (org_id, user_id, role)
         VALUES ($1, $2, $3)
         ON CONFLICT (org_id, user_id) DO UPDATE SET role = $3
         RETURNING id, org_id, user_id, role, joined_at",
    )
    .bind(org_id)
    .bind(user_id)
    .bind(role)
    .fetch_one(pool)
    .await?;

    Ok(OrgMemberInfo {
        id: row.get::<Uuid, _>("id").to_string(),
        org_id: row.get::<Uuid, _>("org_id").to_string(),
        user_id: row.get::<Uuid, _>("user_id").to_string(),
        nickname: user_row.get("nickname"),
        avatar: user_row
            .try_get::<Option<String>, _>("avatar")
            .unwrap_or_default()
            .unwrap_or_else(|| "https://picsum.photos/200".to_string()),
        role: row.get("role"),
        joined_at: row.get::<chrono::DateTime<chrono::Utc>, _>("joined_at").to_rfc3339(),
    })
}

/// 移除组织成员
pub async fn remove_member(pool: &PgPool, org_id: Uuid, user_id: Uuid) -> Result<()> {
    sqlx::query("DELETE FROM org_members WHERE org_id = $1 AND user_id = $2")
        .bind(org_id)
        .bind(user_id)
        .execute(pool)
        .await?;
    Ok(())
}

/// 更新成员角色
pub async fn update_member_role(
    pool: &PgPool,
    org_id: Uuid,
    user_id: Uuid,
    role: &str,
) -> Result<()> {
    sqlx::query("UPDATE org_members SET role = $1 WHERE org_id = $2 AND user_id = $3")
        .bind(role)
        .bind(org_id)
        .bind(user_id)
        .execute(pool)
        .await?;
    Ok(())
}

/// 成员离开组织（非 owner 才能离开）
/// 返回 Ok(true) 表示成功离开，Ok(false) 表示是 owner 不允许离开
pub async fn leave_org(pool: &PgPool, org_id: Uuid, user_id: Uuid) -> Result<bool> {
    // 检查是否是 owner
    let member = find_member(pool, org_id, user_id)
        .await?
        .ok_or_else(|| sqlx::Error::RowNotFound)?;

    if member.role == "owner" {
        return Ok(false);
    }

    remove_member(pool, org_id, user_id).await?;
    Ok(true)
}

/// 统计组织成员数量
#[allow(dead_code)]
pub async fn count_members(pool: &PgPool, org_id: Uuid) -> Result<i64> {
    let row = sqlx::query("SELECT COUNT(*) AS cnt FROM org_members WHERE org_id = $1")
        .bind(org_id)
        .fetch_one(pool)
        .await?;

    Ok(row.get::<i64, _>("cnt"))
}
