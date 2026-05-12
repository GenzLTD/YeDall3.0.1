-- IoT Platform - 组织与成员表
-- 对应 PostgreSQL 15+
-- 执行：docker exec -i iot-postgres psql -U iot -d iot_platform < migrations/002_init_org.sql

-- ==================== 组织表 ====================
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

-- ==================== 组织成员表 ====================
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

-- ==================== 触发器：自动更新 updated_at ====================
DROP TRIGGER IF EXISTS update_organizations_updated_at ON organizations;
CREATE TRIGGER update_organizations_updated_at
    BEFORE UPDATE ON organizations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
