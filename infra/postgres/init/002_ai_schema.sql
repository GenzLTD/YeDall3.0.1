-- YeDall 3.0 — AI 相关数据库扩展
-- PostgreSQL 15+
-- 适用场景：docker-compose 首次启动后执行（002_ai_schema.sql）
-- 依赖于：001_schema.sql（基础表结构）
-- =====================================================

-- ==================== AI 设备画像表 ====================
-- 存储 AI 生成的设备语义化描述和能力列表
CREATE TABLE IF NOT EXISTS device_profiles (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id      UUID        NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    description    TEXT,                       -- AI 生成的自然语言描述
    capabilities   JSONB       DEFAULT '[]',   -- AI 推断的设备能力列表
    auto_scene     JSONB       DEFAULT '[]',    -- AI 推荐的自动化场景
    meta           JSONB       DEFAULT '{}',   -- 额外元数据
    updated_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    UNIQUE(device_id)
);

CREATE INDEX IF NOT EXISTS idx_device_profiles_device ON device_profiles(device_id);

COMMENT ON TABLE device_profiles IS 'AI 设备画像 — 存储 AI 生成的设备语义化描述和能力列表';
COMMENT ON COLUMN device_profiles.description IS 'AI 生成的自然语言描述，如"这是一个支持亮度调节的智能灯泡"';
COMMENT ON COLUMN device_profiles.capabilities IS 'AI 推断的设备能力，如["开关控制","亮度调节","色温调节"]';
COMMENT ON COLUMN device_profiles.auto_scene IS 'AI 推荐的自动化场景配置';

-- ==================== AI 对话会话表 ====================
-- 存储用户与 AI 的多轮对话记录
CREATE TABLE IF NOT EXISTS ai_conversations (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id        UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    session_id     VARCHAR(64) NOT NULL,
    role           VARCHAR(16) NOT NULL,        -- user / assistant / system
    content        TEXT        NOT NULL,
    token_used     INT         DEFAULT 0,
    model          VARCHAR(64) DEFAULT 'deepseek-chat',  -- 使用的模型
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_conversations_session ON ai_conversations(session_id, created_at);
CREATE INDEX IF NOT EXISTS idx_ai_conversations_user ON ai_conversations(user_id, created_at DESC);

COMMENT ON TABLE ai_conversations IS 'AI 对话记录 — 存储用户与 AI 的多轮会话';
COMMENT ON COLUMN ai_conversations.session_id IS '会话 ID，同一会话的多轮对话共享相同 session_id';
COMMENT ON COLUMN ai_conversations.role IS '角色: user(用户)/assistant(AI)/system(系统)';

-- ==================== AI 场景方案表 ====================
-- 存储 AI 生成的自动化场景
CREATE TABLE IF NOT EXISTS scenes (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    org_id         UUID        NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    name           VARCHAR(128) NOT NULL,
    description    TEXT,                       -- 场景描述
    trigger_type   VARCHAR(32) NOT NULL DEFAULT 'manual',  -- trigger / location / time / event / manual
    trigger        JSONB       NOT NULL,       -- 触发条件配置
    actions        JSONB       NOT NULL,       -- 设备动作序列
    is_active      BOOLEAN     NOT NULL DEFAULT true,
    is_ai_generated BOOLEAN    NOT NULL DEFAULT false,  -- 是否 AI 生成
    created_by     UUID        REFERENCES users(id) ON DELETE SET NULL,
    approved_by    UUID        REFERENCES users(id) ON DELETE SET NULL,
    approved_at    TIMESTAMPTZ,
    executed_count INT         DEFAULT 0,      -- 执行次数
    last_executed  TIMESTAMPTZ,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_scenes_org ON scenes(org_id);
CREATE INDEX IF NOT EXISTS idx_scenes_active ON scenes(org_id, is_active);
CREATE INDEX IF NOT EXISTS idx_scenes_trigger_type ON scenes(trigger_type);

COMMENT ON TABLE scenes IS 'AI 场景方案 — 存储自动化场景配置';
COMMENT ON COLUMN scenes.trigger IS '触发条件，示例: {"type": "time", "cron": "0 18 * * *"} 或 {"type": "location", "enter": true, "geo_fence": "home"}';
COMMENT ON COLUMN scenes.actions IS '动作序列，示例: [{"device_id": "xxx", "action": "power_on", "params": {}}]';

-- ==================== AI 会话上下文表 ====================
-- 缓存 AI 对话的中间上下文（可选，用于复杂多轮对话）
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

COMMENT ON TABLE ai_context_cache IS 'AI 会话上下文缓存 — 缓存复杂多轮对话的中间状态';

-- ==================== AI 工具调用日志表 ====================
-- 记录 MCP 工具调用（用于计费和审计）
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

COMMENT ON TABLE ai_tool_calls IS 'AI 工具调用日志 — 记录 MCP 工具调用（用于计费和审计）';

-- ==================== 触发器：自动更新 updated_at ====================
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

-- ==================== 清理过期上下文 ====================
-- 定期执行：DELETE FROM ai_context_cache WHERE expires_at < NOW();
