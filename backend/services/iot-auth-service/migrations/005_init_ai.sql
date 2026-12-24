-- AI brain schema, previously only created by infra/postgres/init/002_ai_schema.sql.
-- Moves the AI tables into the auth migration chain so a fresh production
-- database can be built by `sqlx migrate run` alone.

CREATE TABLE IF NOT EXISTS device_profiles (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id      UUID        NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    description    TEXT,
    capabilities   JSONB       DEFAULT '[]',
    auto_scene     JSONB       DEFAULT '[]',
    meta           JSONB       DEFAULT '{}',
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    UNIQUE(device_id)
);

CREATE INDEX IF NOT EXISTS idx_device_profiles_device ON device_profiles(device_id);

CREATE TABLE IF NOT EXISTS ai_conversations (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id        UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    session_id     VARCHAR(64) NOT NULL,
    role           VARCHAR(16) NOT NULL,
    content        TEXT        NOT NULL,
    token_used     INT         DEFAULT 0,
    model          VARCHAR(64) DEFAULT 'deepseek-chat',
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_conversations_session ON ai_conversations(session_id, created_at);
CREATE INDEX IF NOT EXISTS idx_ai_conversations_user ON ai_conversations(user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS scenes (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    org_id         UUID        NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    name           VARCHAR(128) NOT NULL,
    description    TEXT,
    trigger_type   VARCHAR(32) NOT NULL DEFAULT 'manual',
    trigger        JSONB       NOT NULL,
    actions        JSONB       NOT NULL,
    is_active      BOOLEAN     NOT NULL DEFAULT true,
    is_ai_generated BOOLEAN    NOT NULL DEFAULT false,
    created_by     UUID        REFERENCES users(id) ON DELETE SET NULL,
    approved_by    UUID        REFERENCES users(id) ON DELETE SET NULL,
    approved_at    TIMESTAMPTZ,
    executed_count INT         DEFAULT 0,
    last_executed  TIMESTAMPTZ,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_scenes_org ON scenes(org_id);
CREATE INDEX IF NOT EXISTS idx_scenes_active ON scenes(org_id, is_active);
CREATE INDEX IF NOT EXISTS idx_scenes_trigger_type ON scenes(trigger_type);

CREATE TABLE IF NOT EXISTS ai_context_cache (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id     VARCHAR(64) NOT NULL,
    context_key    VARCHAR(128) NOT NULL,
    context_value  JSONB       NOT NULL,
    expires_at     TIMESTAMPTZ NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(session_id, context_key)
);

CREATE INDEX IF NOT EXISTS idx_ai_context_session ON ai_context_cache(session_id);
CREATE INDEX IF NOT EXISTS idx_ai_context_expires ON ai_context_cache(expires_at);

CREATE TABLE IF NOT EXISTS ai_tool_calls (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id     VARCHAR(64) NOT NULL,
    user_id        UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    tool_name      VARCHAR(128) NOT NULL,
    arguments      JSONB       NOT NULL,
    result         JSONB,
    success        BOOLEAN     NOT NULL DEFAULT true,
    error_message  TEXT,
    duration_ms    INT,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_tool_calls_session ON ai_tool_calls(session_id, created_at);
CREATE INDEX IF NOT EXISTS idx_ai_tool_calls_user ON ai_tool_calls(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ai_tool_calls_tool ON ai_tool_calls(tool_name, created_at DESC);

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_device_profiles_updated_at ON device_profiles;
DROP TRIGGER IF EXISTS update_scenes_updated_at ON scenes;

CREATE TRIGGER update_device_profiles_updated_at
    BEFORE UPDATE ON device_profiles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_scenes_updated_at
    BEFORE UPDATE ON scenes
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
