//! # 组织数据模型
//!
//! 对应 PostgreSQL organizations / org_members 表和前端 org.js 结构

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// 数据库组织记录
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Org {
    pub id: Uuid,
    pub name: String,
    pub description: Option<String>,
    pub avatar: Option<String>,
    pub org_type: String,
    pub owner_id: Uuid,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

/// 数据库组织成员记录
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OrgMember {
    pub id: Uuid,
    pub org_id: Uuid,
    pub user_id: Uuid,
    pub role: String,
    pub joined_at: DateTime<Utc>,
}

/// 前端所需的组织信息（含当前用户角色）
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct OrgInfo {
    pub id: String,
    pub name: String,
    pub description: String,
    pub avatar: String,
    pub org_type: String,
    pub owner_id: String,
    pub my_role: String,          // 当前用户在此组织中的角色
    pub member_count: i64,
    pub created_at: String,
}

/// 前端所需的成员信息（含用户昵称/头像）
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct OrgMemberInfo {
    pub id: String,
    pub org_id: String,
    pub user_id: String,
    pub nickname: String,
    pub avatar: String,
    pub role: String,
    pub joined_at: String,
}
