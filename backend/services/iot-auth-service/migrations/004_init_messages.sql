-- 004: 站内消息中心表
-- 区别于 device_messages（设备上下行记录），本表用于用户通知/组织申请/系统消息

CREATE TABLE IF NOT EXISTS messages (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID         NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type        VARCHAR(32)  NOT NULL DEFAULT 'system',
    sub_type    VARCHAR(64),
    title       VARCHAR(256) NOT NULL,
    content     TEXT,
    is_read     BOOLEAN      NOT NULL DEFAULT FALSE,
    -- 关联资源（如 org_id, device_id 等）
    ref_id      UUID,
    ref_type    VARCHAR(32),
    -- 申请处理相关
    handled     BOOLEAN      NOT NULL DEFAULT FALSE,
    handle_result VARCHAR(16),
    handle_reason TEXT,
    handled_at  TIMESTAMPTZ,
    handled_by  UUID         REFERENCES users(id) ON DELETE SET NULL,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- 索引
CREATE INDEX IF NOT EXISTS idx_messages_user_id       ON messages(user_id);
CREATE INDEX IF NOT EXISTS idx_messages_user_unread   ON messages(user_id, is_read) WHERE is_read = FALSE;
CREATE INDEX IF NOT EXISTS idx_messages_user_type     ON messages(user_id, type);
CREATE INDEX IF NOT EXISTS idx_messages_created_at    ON messages(created_at DESC);

COMMENT ON TABLE  messages IS '站内消息中心（通知/申请/系统消息）';
COMMENT ON COLUMN messages.type     IS '消息类型: system/apply/personal/alert';
COMMENT ON COLUMN messages.sub_type IS '子类型: join_org/invite_org/device_alert/system_notify/member_leave/firmware_update';
COMMENT ON COLUMN messages.ref_id   IS '关联资源 ID（如组织 ID）';
COMMENT ON COLUMN messages.ref_type IS '关联资源类型（如 org/device）';
COMMENT ON COLUMN messages.handled  IS '申请类消息是否已处理';
