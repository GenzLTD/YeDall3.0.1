-- IoT Platform - 设备模块完整建表
-- devices / device_bindings / device_messages / device_shares
-- 可独立执行（不依赖 001_schema.sql）

-- ==================== 设备表 ====================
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

-- 增量迁移：若 devices 表已存在但缺少字段，则补充
ALTER TABLE devices ADD COLUMN IF NOT EXISTS model VARCHAR(128);
ALTER TABLE devices ADD COLUMN IF NOT EXISTS state JSONB NOT NULL DEFAULT '{}';
ALTER TABLE devices ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- ==================== 设备与用户的关联 ====================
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

-- ==================== 设备消息记录 ====================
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

-- ==================== 设备分享表 ====================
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
