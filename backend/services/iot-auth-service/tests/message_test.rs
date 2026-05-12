//! # 消息中心集成测试
//!
//! 测试 handle_apply → org_members 联动、消息删除、已读标记等核心流程

use sqlx::{PgPool, Row};
use uuid::Uuid;

/// 辅助：创建测试用的 PgPool（需设置 DATABASE_URL 环境变量）
async fn test_pool() -> PgPool {
    let db_url = std::env::var("DATABASE_URL")
        .unwrap_or_else(|_| "postgres://iot:iot_dev_secret@localhost:5432/iot_platform".to_string());
    PgPool::connect(&db_url).await.expect("Failed to connect to test DB")
}

/// 辅助：创建测试用户，返回 user_id
async fn create_test_user(pool: &PgPool, phone: &str) -> Uuid {
    let row = sqlx::query(
        "INSERT INTO users (phone, nickname, password) VALUES ($1, $2, $3)
         ON CONFLICT (phone) DO UPDATE SET nickname = EXCLUDED.nickname
         RETURNING id",
    )
    .bind(phone)
    .bind(format!("测试用户-{}", phone))
    .bind("$2b$12$fake_hash_for_test_only")
    .fetch_one(pool)
    .await
    .expect("Failed to create test user");
    row.get::<Uuid, _>("id")
}

/// 辅助：创建测试组织，返回 org_id
async fn create_test_org(pool: &PgPool, owner_id: Uuid) -> Uuid {
    let row = sqlx::query(
        "INSERT INTO organizations (name, owner_id) VALUES ($1, $2) RETURNING id",
    )
    .bind("测试组织-消息集成测试")
    .bind(owner_id)
    .fetch_one(pool)
    .await
    .expect("Failed to create test org");
    let org_id: Uuid = row.get("id");

    // 把 owner 加入 org_members
    sqlx::query(
        "INSERT INTO org_members (org_id, user_id, role) VALUES ($1, $2, 'owner')
         ON CONFLICT (org_id, user_id) DO NOTHING",
    )
    .bind(org_id)
    .bind(owner_id)
    .execute(pool)
    .await
    .expect("Failed to add owner to org_members");

    org_id
}

/// 辅助：创建测试消息，返回 message_id
async fn create_test_message(
    pool: &PgPool,
    user_id: Uuid,
    msg_type: &str,
    sub_type: Option<&str>,
    ref_id: Option<Uuid>,
    ref_type: Option<&str>,
) -> Uuid {
    let row = sqlx::query(
        "INSERT INTO messages (user_id, type, sub_type, title, content, ref_id, ref_type)
         VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id",
    )
    .bind(user_id)
    .bind(msg_type)
    .bind(sub_type)
    .bind("测试消息标题")
    .bind("测试消息内容")
    .bind(ref_id)
    .bind(ref_type)
    .fetch_one(pool)
    .await
    .expect("Failed to create test message");
    row.get::<Uuid, _>("id")
}

// ==================== 测试用例 ====================

#[tokio::test]
#[ignore] // 需要数据库连接，CI 中用 cargo test -- --ignored 运行
async fn test_mark_as_read() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000001").await;
    let msg_id = create_test_message(&pool, user_id, "system", None, None, None).await;

    // 初始状态：未读
    let is_read: bool = sqlx::query_scalar(
        "SELECT is_read FROM messages WHERE id = $1",
    )
    .bind(msg_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert!(!is_read, "消息初始应为未读");

    // 标记已读
    let updated = iot_auth_service::services::message_repo::mark_as_read(&pool, msg_id, user_id)
        .await
        .unwrap();
    assert!(updated, "mark_as_read 应返回 true");

    // 验证已读
    let is_read: bool = sqlx::query_scalar(
        "SELECT is_read FROM messages WHERE id = $1",
    )
    .bind(msg_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert!(is_read, "消息应变为已读");

    // 重复标记应返回 false
    let updated2 = iot_auth_service::services::message_repo::mark_as_read(&pool, msg_id, user_id)
        .await
        .unwrap();
    assert!(!updated2, "重复标记应返回 false");
}

#[tokio::test]
#[ignore]
async fn test_mark_all_as_read() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000002").await;

    // 创建 3 条未读消息
    for _ in 0..3 {
        create_test_message(&pool, user_id, "system", None, None, None).await;
    }

    let count = iot_auth_service::services::message_repo::mark_all_as_read(&pool, user_id)
        .await
        .unwrap();
    assert!(count >= 3, "至少标记了 3 条消息为已读");

    // 验证全部已读
    let unread: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM messages WHERE user_id = $1 AND is_read = FALSE",
    )
    .bind(user_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(unread, 0, "不应有未读消息");
}

#[tokio::test]
#[ignore]
async fn test_get_unread_count() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000003").await;

    // 创建不同类型消息
    create_test_message(&pool, user_id, "system", None, None, None).await;
    create_test_message(&pool, user_id, "system", None, None, None).await;
    create_test_message(&pool, user_id, "apply", Some("join_org"), None, None).await;
    create_test_message(&pool, user_id, "alert", Some("device_alert"), None, None).await;

    let count = iot_auth_service::services::message_repo::get_unread_count(&pool, user_id)
        .await
        .unwrap();

    assert!(count.total >= 4, "total 应 >= 4");
    assert!(count.system >= 2, "system 应 >= 2");
    assert!(count.apply >= 1, "apply 应 >= 1");
    assert!(count.alert >= 1, "alert 应 >= 1");
}

#[tokio::test]
#[ignore]
async fn test_delete_message() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000004").await;
    let msg_id = create_test_message(&pool, user_id, "system", None, None, None).await;

    let deleted = iot_auth_service::services::message_repo::delete_message(&pool, msg_id, user_id)
        .await
        .unwrap();
    assert!(deleted, "删除应返回 true");

    // 确认已删除
    let exists: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM messages WHERE id = $1)",
    )
    .bind(msg_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert!(!exists, "消息应已不存在");
}

#[tokio::test]
#[ignore]
async fn test_handle_apply_approve_joins_org() {
    let pool = test_pool().await;

    // 创建组织拥有者
    let owner_id = create_test_user(&pool, "13900000010").await;
    let org_id = create_test_org(&pool, owner_id).await;

    // 创建申请者
    let applicant_id = create_test_user(&pool, "13900000011").await;

    // 创建加入组织申请消息
    let msg_id = create_test_message(
        &pool,
        applicant_id,
        "apply",
        Some("join_org"),
        Some(org_id),
        Some("org"),
    ).await;

    // 批准申请
    let handled = iot_auth_service::services::message_repo::handle_apply(
        &pool,
        msg_id,
        applicant_id,
        "approve",
        None,
    )
    .await
    .unwrap();
    assert!(handled, "handle_apply 应返回 true");

    // 验证消息状态已更新
    let (handled_flag, handle_result): (bool, Option<String>) = sqlx::query_as(
        "SELECT handled, handle_result FROM messages WHERE id = $1",
    )
    .bind(msg_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert!(handled_flag, "消息应标记为已处理");
    assert_eq!(handle_result.as_deref(), Some("approve"), "处理结果应为 approve");

    // 验证用户已加入组织
    let is_member: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM org_members WHERE org_id = $1 AND user_id = $2)",
    )
    .bind(org_id)
    .bind(applicant_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert!(is_member, "批准后申请者应已加入组织");
}

#[tokio::test]
#[ignore]
async fn test_handle_apply_reject_no_join() {
    let pool = test_pool().await;

    let owner_id = create_test_user(&pool, "13900000020").await;
    let org_id = create_test_org(&pool, owner_id).await;
    let applicant_id = create_test_user(&pool, "13900000021").await;

    let msg_id = create_test_message(
        &pool,
        applicant_id,
        "apply",
        Some("join_org"),
        Some(org_id),
        Some("org"),
    ).await;

    // 拒绝申请
    let handled = iot_auth_service::services::message_repo::handle_apply(
        &pool,
        msg_id,
        applicant_id,
        "reject",
        Some("不符合要求"),
    )
    .await
    .unwrap();
    assert!(handled, "handle_apply reject 应返回 true");

    // 验证消息状态
    let handle_result: Option<String> = sqlx::query_scalar(
        "SELECT handle_result FROM messages WHERE id = $1",
    )
    .bind(msg_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(handle_result.as_deref(), Some("reject"));

    // 验证用户未加入组织
    let is_member: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM org_members WHERE org_id = $1 AND user_id = $2)",
    )
    .bind(org_id)
    .bind(applicant_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert!(!is_member, "拒绝后申请者不应加入组织");
}

#[tokio::test]
#[ignore]
async fn test_handle_apply_invalid_action() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000030").await;
    let msg_id = create_test_message(&pool, user_id, "apply", Some("join_org"), None, None).await;

    let handled = iot_auth_service::services::message_repo::handle_apply(
        &pool,
        msg_id,
        user_id,
        "invalid_action",
        None,
    )
    .await
    .unwrap();
    assert!(!handled, "无效 action 应返回 false");
}

#[tokio::test]
#[ignore]
async fn test_handle_apply_non_apply_type_message() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000040").await;

    // 创建 system 类型消息（非 apply）
    let msg_id = create_test_message(&pool, user_id, "system", None, None, None).await;

    let handled = iot_auth_service::services::message_repo::handle_apply(
        &pool,
        msg_id,
        user_id,
        "approve",
        None,
    )
    .await
    .unwrap();
    assert!(!handled, "非 apply 类型消息不应被处理");
}

#[tokio::test]
#[ignore]
async fn test_find_messages_with_type_filter() {
    let pool = test_pool().await;
    let user_id = create_test_user(&pool, "13900000050").await;

    create_test_message(&pool, user_id, "system", None, None, None).await;
    create_test_message(&pool, user_id, "apply", Some("join_org"), None, None).await;
    create_test_message(&pool, user_id, "system", None, None, None).await;

    // 过滤 system 类型
    let (list, total) = iot_auth_service::services::message_repo::find_messages(
        &pool, user_id, Some("system"), 1, 10,
    )
    .await
    .unwrap();

    assert!(total >= 2, "system 类型消息应 >= 2");
    assert!(list.iter().all(|m| m.msg_type == "system"), "所有消息应为 system 类型");
}
