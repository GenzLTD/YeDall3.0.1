//! # 数据模型
//!
//! 对应 PostgreSQL users / organizations / org_members / devices 等表和前端结构

pub mod device;
pub mod message;
pub mod org;

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// 数据库用户记录
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct User {
    pub id: Uuid,
    pub nickname: String,
    pub avatar: Option<String>,
    pub phone: Option<String>,
    pub email: Option<String>,
    pub password: Option<String>,
    pub wechat_openid: Option<String>,
    pub role: String,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// 前端所需的 UserInfo（不含敏感字段）
///
/// 对应 request.js `generateUserInfo()` 返回格式
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct UserInfo {
    pub id: String,
    pub nickname: String,
    pub avatar: String,
    pub phone: String, // 脱敏后的手机号
    pub email: Option<String>,
    pub role: String,
    pub created_at: String,
}

impl From<User> for UserInfo {
    fn from(u: User) -> Self {
        // 手机号脱敏：138****8888
        let phone = u
            .phone
            .as_deref()
            .map(|p| {
                if p.len() >= 11 {
                    format!("{}****{}", &p[..3], &p[p.len() - 4..])
                } else {
                    p.to_string()
                }
            })
            .unwrap_or_default();

        Self {
            id: u.id.to_string(),
            nickname: u.nickname,
            avatar: u
                .avatar
                .unwrap_or_else(|| "https://picsum.photos/200".to_string()),
            phone,
            email: u.email,
            role: u.role,
            created_at: u.created_at.to_rfc3339(),
        }
    }
}
