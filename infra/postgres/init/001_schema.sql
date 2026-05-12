-- IoT 平台 — 完整数据库初始化脚本
-- PostgreSQL 15+
-- 适用场景：docker-compose 首次启动（挂载到 /docker-entrypoint-initdb.d）
-- 手动执行：docker exec -i iot-postgres psql -U iot -d iot_platform < 001_schema.sql
-- =====================================================
-- 变更记录：
--   v2: 补充 org_members、devices 补充字段、device_shares、messages 表
-- =====================================================

-- ==================== 基础扩展 ====================
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==================== 认证服务：用户表 ====================
CREATE TABLE IF NOT EXISTS users (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    nickname       VARCHAR(64) NOT NULL DEFAULT '物联网用户',
    avatar         TEXT,
    phone          VARCHAR(20) UNIQUE,
    email          VARCHAR(128) UNIQUE,
    password       VARCHAR(256),               -- bcrypt hash，可选
    wechat_openid  VARCHAR(128) UNIQUE,        -- 微信 openid
    role           VARCHAR(32) NOT NULL DEFAULT 'member',  -- owner / admin / member / guest
    is_active      BOOLEAN     NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- ==================== 认证服务：短信验证码表 ====================
CREATE TABLE IF NOT EXISTS sms_codes (
    id         UUID       PRIMARY KEY DEFAULT gen_random_uuid(),
    phone      VARCHAR(20) NOT NULL,
    code       VARCHAR(8)  NOT NULL,
    code_type  VARCHAR(32) NOT NULL DEFAULT 'login',  -- login / register / reset
    is_used    BOOLEAN     NOT NULL DEFAULT FALSE,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sms_codes_phone ON sms_codes (phone DESC);

-- ==================== 认证服务：Token 黑名单表 ====================
CREATE TABLE IF NOT EXISTS revoked_tokens (
    jti        VARCHAR(64) PRIMARY KEY,  -- JWT ID
    user_id    UUID        NOT NULL,
    revoked_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_revoked_tokens_user ON revoked_tokens (user_id);

-- ==================== 业务表：组织机构 ====================
CREATE TABLE IF NOT EXISTS organizations (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(128) NOT NULL,
    description TEXT,
    avatar      TEXT,
    org_type    VARCHAR(32)  NOT NULL DEFAULT 'home',  -- home / office / industrial / commercial / other
    owner_id    UUID         NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    is_active   BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_organizations_owner ON organizations(owner_id);
CREATE INDEX IF NOT EXISTS idx_organizations_type  ON organizations(org_type);

-- ==================== 业务表：组织成员表 ====================
CREATE TABLE IF NOT EXISTS org_members (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    org_id      UUID         NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    user_id     UUID         NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role        VARCHAR(32)  NOT NULL DEFAULT 'member',  -- owner / admin / member / guest
    joined_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    UNIQUE(org_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_org_members_org  ON org_members(org_id);
CREATE INDEX IF NOT EXISTS idx_org_members_user ON org_members(user_id);

-- ==================== 业务表：设备表 ====================
CREATE TABLE IF NOT EXISTS devices (
    id             UUID       PRIMARY KEY DEFAULT gen_random_uuid(),
    org_id         UUID       NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    name           VARCHAR(255) NOT NULL,
    device_type    VARCHAR(64) NOT NULL,     -- esp32 / starflash / ring / custom
    model          VARCHAR(128),                            -- 设备型号
    mqtt_client_id VARCHAR(128) UNIQUE,
    firmware_ver   VARCHAR(32),
    metadata       JSONB      DEFAULT '{}',
    state          JSONB      NOT NULL DEFAULT '{}',        -- 设备状态（power/brightness 等）
    status         VARCHAR(32) NOT NULL DEFAULT 'offline',  -- offline / online / provisioning
    is_active      BOOLEAN     NOT NULL DEFAULT TRUE,
    last_seen_at   TIMESTAMPTZ,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_devices_org          ON devices (org_id);
CREATE INDEX IF NOT EXISTS idx_devices_mqtt_client  ON devices (mqtt_client_id);
CREATE INDEX IF NOT EXISTS idx_devices_status       ON devices (status);
CREATE INDEX IF NOT EXISTS idx_devices_type         ON devices (device_type);
CREATE INDEX IF NOT EXISTS idx_devices_is_active    ON devices (is_active);

-- ==================== 业务表：设备与用户的关联 ====================
CREATE TABLE IF NOT EXISTS device_bindings (
    id         UUID       PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id  UUID       NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    user_id    UUID       NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role       VARCHAR(32) NOT NULL DEFAULT 'viewer',  -- owner / admin / operator / viewer
    granted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (device_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_device_bindings_user   ON device_bindings (user_id);
CREATE INDEX IF NOT EXISTS idx_device_bindings_device ON device_bindings (device_id);

-- ==================== 业务表：设备消息记录 ====================
CREATE TABLE IF NOT EXISTS device_messages (
    id         UUID       PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id  UUID       NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    topic      VARCHAR(256) NOT NULL,
    payload    JSONB       NOT NULL DEFAULT '{}',
    direction  VARCHAR(8)  NOT NULL,    -- up / down
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_device_messages_device ON device_messages (device_id DESC);
CREATE INDEX IF NOT EXISTS idx_device_messages_topic  ON device_messages (topic);

-- ==================== 业务表：设备分享表 ====================
CREATE TABLE IF NOT EXISTS device_shares (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id   UUID         NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    share_code  VARCHAR(32)  NOT NULL UNIQUE,
    shared_by   UUID         NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    shared_with UUID         REFERENCES users(id) ON DELETE SET NULL,
    expires_at  TIMESTAMPTZ,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_device_shares_device      ON device_shares(device_id);
CREATE INDEX IF NOT EXISTS idx_device_shares_code        ON device_shares(share_code);
CREATE INDEX IF NOT EXISTS idx_device_shares_shared_with ON device_shares(shared_with);

-- ==================== 业务表：站内消息中心 ====================
CREATE TABLE IF NOT EXISTS messages (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      UUID         NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type         VARCHAR(32)  NOT NULL DEFAULT 'system',   -- system / apply / personal / alert
    sub_type     VARCHAR(64),                               -- join_org / invite_org / device_alert / system_notify / member_leave / firmware_update
    title        VARCHAR(256) NOT NULL,
    content      TEXT,
    is_read      BOOLEAN      NOT NULL DEFAULT FALSE,
    ref_id       UUID,                                      -- 关联资源 ID（如组织 ID）
    ref_type     VARCHAR(32),                               -- 关联资源类型（如 org / device）
    handled      BOOLEAN      NOT NULL DEFAULT FALSE,       -- 申请类消息是否已处理
    handle_result VARCHAR(16),                              -- approve / reject
    handle_reason TEXT,
    handled_at   TIMESTAMPTZ,
    handled_by   UUID         REFERENCES users(id) ON DELETE SET NULL,
    created_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_messages_user_id     ON messages(user_id);
CREATE INDEX IF NOT EXISTS idx_messages_user_unread ON messages(user_id, is_read) WHERE is_read = FALSE;
CREATE INDEX IF NOT EXISTS idx_messages_user_type   ON messages(user_id, type);
CREATE INDEX IF NOT EXISTS idx_messages_created_at  ON messages(created_at DESC);

COMMENT ON TABLE  messages IS '站内消息中心（通知/申请/系统消息）';
COMMENT ON COLUMN messages.type     IS '消息类型: system/apply/personal/alert';
COMMENT ON COLUMN messages.sub_type IS '子类型: join_org/invite_org/device_alert/system_notify/member_leave/firmware_update';
COMMENT ON COLUMN messages.ref_id   IS '关联资源 ID（如组织 ID）';
COMMENT ON COLUMN messages.ref_type IS '关联资源类型（如 org/device）';
COMMENT ON COLUMN messages.handled  IS '申请类消息是否已处理';

-- ==================== 触发器：自动更新 updated_at ====================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_users_updated_at        ON users;
DROP TRIGGER IF EXISTS update_organizations_updated_at ON organizations;
DROP TRIGGER IF EXISTS update_devices_updated_at       ON devices;
CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_organizations_updated_at
    BEFORE UPDATE ON organizations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_devices_updated_at
    BEFORE UPDATE ON devices
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- organizations.owner_id 为 NOT NULL，无法在仅有 schema、尚无用户时插入占位组织。
-- 演示组织请通过注册首个用户后由 API 创建。
