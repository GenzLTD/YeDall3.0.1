-- IoT Platform - 用户认证表初始化 SQL
-- 对应 PostgreSQL 16
-- 执行：docker exec -i iot-postgres psql -U iot -d iot_platform < migrations/001_init_auth.sql

-- ==================== 用户表 ====================
CREATE TABLE IF NOT EXISTS users (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nickname    VARCHAR(64)  NOT NULL DEFAULT '物联网用户',
    avatar      TEXT,
    phone       VARCHAR(20)  UNIQUE,
    email       VARCHAR(128) UNIQUE,
    password    VARCHAR(256),               -- bcrypt hash，可选
    wechat_openid VARCHAR(128) UNIQUE,      -- 微信 openid
    role        VARCHAR(32)  NOT NULL DEFAULT 'member',   -- owner / admin / member / guest
    is_active   BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- ==================== 验证码表 ====================
-- 用于手机号登录的短信验证码（TTL 由 Redis 管理，此表可选用于审计）
CREATE TABLE IF NOT EXISTS sms_codes (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    phone       VARCHAR(20)  NOT NULL,
    code        VARCHAR(8)   NOT NULL,
    code_type   VARCHAR(32)  NOT NULL DEFAULT 'login',   -- login / register / reset
    is_used     BOOLEAN      NOT NULL DEFAULT FALSE,
    expires_at  TIMESTAMPTZ  NOT NULL,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sms_codes_phone ON sms_codes(phone);

-- ==================== 刷新 Token 黑名单 ====================
-- 已撤销的 refresh_token，防止重放攻击
CREATE TABLE IF NOT EXISTS revoked_tokens (
    jti         VARCHAR(64)  PRIMARY KEY,   -- JWT ID
    user_id     UUID         NOT NULL,
    revoked_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_revoked_tokens_user ON revoked_tokens(user_id);

-- ==================== 触发器：自动更新 updated_at ====================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS update_users_updated_at ON users;
CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
