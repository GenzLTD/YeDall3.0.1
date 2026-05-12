-- ============================================================
-- gate_00_iot_platform_baseline：YeDall IoT 平台 — PostgreSQL 地基门控
-- 方法论：对齐 Qiankun gate_*（显式 PASS/WARN/FAIL）
-- 连接：iot_platform（如 docker iot-postgres）
-- ============================================================

-- Y0-1：pgcrypto（UUID 等）
SELECT
    'Y0-1_pgcrypto' AS check_id,
    CASE
        WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pgcrypto')
        THEN 'PASS' ELSE 'FAIL ← 请执行 CREATE EXTENSION pgcrypto'
    END AS contract_status;

-- Y0-2：认证域核心表是否存在
SELECT
    'Y0-2_auth_tables' AS check_id,
    CASE
        WHEN COUNT(*) = 3 THEN 'PASS'
        ELSE 'FAIL ← 缺少 users / sms_codes / revoked_tokens 之一，请跑 infra/postgres/init/001_schema.sql'
    END AS contract_status
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('users', 'sms_codes', 'revoked_tokens');

-- Y0-3：业务域表是否存在（对齐 infra/postgres/init/001_schema.sql v2）
SELECT
    'Y0-3_business_tables' AS check_id,
    CASE
        WHEN COUNT(*) = 7 THEN 'PASS'
        ELSE 'FAIL ← 缺少 organizations/org_members/devices/device_bindings/device_messages/device_shares/messages 之一，请跑 001_schema.sql'
    END AS contract_status
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN (
      'organizations',
      'org_members',
      'devices',
      'device_bindings',
      'device_messages',
      'device_shares',
      'messages'
  );

-- Y0-4：users 关键列（与 iot-auth-service models::User 一致）
SELECT
    'Y0-4_users_columns' AS check_id,
    CASE
        WHEN COUNT(*) FILTER (WHERE column_name IN (
            'id', 'nickname', 'phone', 'role', 'is_active', 'created_at', 'updated_at'
        )) = 7
        THEN 'PASS' ELSE 'FAIL ← users 列与当前服务期望不一致'
    END AS contract_status
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'users';

-- Y0-5：sms_codes 索引（登录验证码查询路径）
SELECT
    'Y0-5_sms_codes_index' AS check_id,
    CASE
        WHEN EXISTS (
            SELECT 1 FROM pg_indexes
            WHERE schemaname = 'public' AND tablename = 'sms_codes' AND indexname = 'idx_sms_codes_phone'
        ) THEN 'PASS' ELSE 'WARN ← 建议 idx_sms_codes_phone 存在以支撑按手机号查最新验证码'
    END AS contract_status;

-- Y0-6：组织是否已有（v2 schema 不预置固定演示 UUID，由业务/API 创建）
SELECT
    'Y0-6_org_records' AS check_id,
    CASE
        WHEN EXISTS (SELECT 1 FROM organizations LIMIT 1) THEN 'PASS'
        ELSE 'WARN ← 尚无组织；需先完成注册/登录并由 API 创建组织后再做设备联调'
    END AS contract_status;

-- Y0-7：revoked_tokens 用户索引（登出/黑名单查询路径）
SELECT
    'Y0-7_revoked_tokens_index' AS check_id,
    CASE
        WHEN EXISTS (
            SELECT 1 FROM pg_indexes
            WHERE schemaname = 'public' AND tablename = 'revoked_tokens' AND indexname = 'idx_revoked_tokens_user'
        ) THEN 'PASS' ELSE 'WARN ← 建议 idx_revoked_tokens_user 存在以支撑按用户查黑名单'
    END AS contract_status;

-- 摘要
SELECT '======== gate_00 YeDall iot_platform 摘要 ========' AS banner;

SELECT * FROM (
    SELECT 'Y0-1' AS id, (
        SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pgcrypto') THEN 'PASS' ELSE 'FAIL' END
    ) AS st
    UNION ALL SELECT 'Y0-2', (
        SELECT CASE WHEN COUNT(*) = 3 THEN 'PASS' ELSE 'FAIL' END
        FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name IN ('users','sms_codes','revoked_tokens')
    )
    UNION ALL SELECT 'Y0-3', (
        SELECT CASE WHEN COUNT(*) = 7 THEN 'PASS' ELSE 'FAIL' END
        FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name IN (
            'organizations','org_members','devices','device_bindings',
            'device_messages','device_shares','messages'
        )
    )
    UNION ALL SELECT 'Y0-4', (
        SELECT CASE WHEN COUNT(*) FILTER (WHERE column_name IN (
            'id','nickname','phone','role','is_active','created_at','updated_at'
        )) = 7 THEN 'PASS' ELSE 'FAIL' END
        FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'users'
    )
    UNION ALL SELECT 'Y0-5', (
        SELECT CASE WHEN EXISTS (
            SELECT 1 FROM pg_indexes
            WHERE schemaname = 'public' AND tablename = 'sms_codes' AND indexname = 'idx_sms_codes_phone'
        ) THEN 'PASS' ELSE 'WARN' END
    )
    UNION ALL SELECT 'Y0-6', (
        SELECT CASE WHEN EXISTS (SELECT 1 FROM organizations LIMIT 1) THEN 'PASS' ELSE 'WARN' END
    )
    UNION ALL SELECT 'Y0-7', (
        SELECT CASE WHEN EXISTS (
            SELECT 1 FROM pg_indexes
            WHERE schemaname = 'public' AND tablename = 'revoked_tokens' AND indexname = 'idx_revoked_tokens_user'
        ) THEN 'PASS' ELSE 'WARN' END
    )
) s;
