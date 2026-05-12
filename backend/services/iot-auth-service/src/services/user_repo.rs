//! # 用户数据库操作

use sqlx::{PgPool, Row};
use uuid::Uuid;
use zervi_common::Result;

use crate::models::User;

/// 通过手机号查找用户（sqlx 原生查询，更灵活）
pub async fn find_by_phone(pool: &PgPool, phone: &str) -> Result<Option<User>> {
    let row = sqlx::query(
        "SELECT id, nickname, avatar, phone, email, password, wechat_openid, role, is_active, created_at, updated_at
         FROM users WHERE phone = $1 AND is_active = true LIMIT 1",
    )
    .bind(phone)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| User {
        id: r.get("id"),
        nickname: r.get("nickname"),
        avatar: r.get("avatar"),
        phone: r.get("phone"),
        email: r.get("email"),
        password: r.get("password"),
        wechat_openid: r.get("wechat_openid"),
        role: r.get("role"),
        is_active: r.get("is_active"),
        created_at: r.get("created_at"),
        updated_at: r.get("updated_at"),
    }))
}

/// 通过 ID 查找用户
pub async fn find_by_id(pool: &PgPool, id: Uuid) -> Result<Option<User>> {
    let row = sqlx::query(
        "SELECT id, nickname, avatar, phone, email, password, wechat_openid, role, is_active, created_at, updated_at
         FROM users WHERE id = $1 AND is_active = true LIMIT 1",
    )
    .bind(id)
    .fetch_optional(pool)
    .await?;

    Ok(row.map(|r| User {
        id: r.get("id"),
        nickname: r.get("nickname"),
        avatar: r.get("avatar"),
        phone: r.get("phone"),
        email: r.get("email"),
        password: r.get("password"),
        wechat_openid: r.get("wechat_openid"),
        role: r.get("role"),
        is_active: r.get("is_active"),
        created_at: r.get("created_at"),
        updated_at: r.get("updated_at"),
    }))
}

/// 创建新用户
pub async fn create_user(
    pool: &PgPool,
    phone: Option<&str>,
    nickname: &str,
    role: &str,
) -> Result<User> {
    let row = sqlx::query(
        "INSERT INTO users (nickname, phone, role)
         VALUES ($1, $2, $3)
         RETURNING id, nickname, avatar, phone, email, password, wechat_openid, role, is_active, created_at, updated_at",
    )
    .bind(nickname)
    .bind(phone)
    .bind(role)
    .fetch_one(pool)
    .await?;

    Ok(User {
        id: row.get("id"),
        nickname: row.get("nickname"),
        avatar: row.get("avatar"),
        phone: row.get("phone"),
        email: row.get("email"),
        password: row.get("password"),
        wechat_openid: row.get("wechat_openid"),
        role: row.get("role"),
        is_active: row.get("is_active"),
        created_at: row.get("created_at"),
        updated_at: row.get("updated_at"),
    })
}

/// 更新用户信息
pub async fn update_user(
    pool: &PgPool,
    user_id: Uuid,
    nickname: Option<&str>,
    avatar: Option<&str>,
    email: Option<&str>,
) -> Result<()> {
    sqlx::query(
        "UPDATE users
         SET nickname = COALESCE($1, nickname),
             avatar   = COALESCE($2, avatar),
             email    = COALESCE($3, email),
             updated_at = NOW()
         WHERE id = $4",
    )
    .bind(nickname)
    .bind(avatar)
    .bind(email)
    .bind(user_id)
    .execute(pool)
    .await?;

    Ok(())
}
