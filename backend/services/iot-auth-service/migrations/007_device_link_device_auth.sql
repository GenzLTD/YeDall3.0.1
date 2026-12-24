-- 007_device_link_device_auth.sql
-- ADR 0017 D3/D4：device-link 设备凭证（ECDSA P-256）+ 绑定状态/撤销 + 一次性 nonce。
-- forward-only；不改 006 的 (short_id PK)。

BEGIN;

-- 1) 设备凭证与状态列
ALTER TABLE device_link_bindings
    ADD COLUMN IF NOT EXISTS device_pubkey TEXT,
    ADD COLUMN IF NOT EXISTS pubkey_algo   TEXT NOT NULL DEFAULT 'ecdsa-p256-sha256',
    ADD COLUMN IF NOT EXISTS owner_hash    VARCHAR(64),
    ADD COLUMN IF NOT EXISTS status        TEXT NOT NULL DEFAULT 'active',
    ADD COLUMN IF NOT EXISTS bound_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS revoked_at    TIMESTAMPTZ;

-- 2) 0012 用户身份映射：
--    006 的 user_id 是 UUID REFERENCES users(id)；而 ADR 0012 的 X-User-Id = sha256(supabase_uid)
--    是 64 位 hex，不能写入 UUID 列。改由 owner_hash 承载 0012 身份；user_id 允许为空
--    （有 YeDall users 映射时再回填）。绑定写入与查询统一用 owner_hash。
ALTER TABLE device_link_bindings ALTER COLUMN user_id DROP NOT NULL;

-- 3) 状态三态：active / revoked / needs_rebind
ALTER TABLE device_link_bindings
    ADD CONSTRAINT device_link_bindings_status_chk
    CHECK (status IN ('active', 'revoked', 'needs_rebind')) NOT VALID;

-- 4) 存量行（device_pubkey IS NULL）一律 needs_rebind —— fail-closed，不得按 active 放行
UPDATE device_link_bindings
   SET status = 'needs_rebind'
 WHERE device_pubkey IS NULL AND status <> 'revoked';

-- 5) 存量清理后校验约束（此刻所有 status 合法）
ALTER TABLE device_link_bindings VALIDATE CONSTRAINT device_link_bindings_status_chk;

-- 6) 索引
CREATE INDEX IF NOT EXISTS idx_device_link_bindings_status ON device_link_bindings (status);
CREATE INDEX IF NOT EXISTS idx_device_link_bindings_owner  ON device_link_bindings (owner_hash);

-- 7) 一次性 challenge nonce（防重放）
--    核销语义（原子、单次）：UPDATE device_link_nonces SET used_at=now()
--      WHERE nonce=$1 AND used_at IS NULL RETURNING short_id, ctx;
--    并发下仅一个调用能 RETURNING 到行，其余视为已用 → 拒绝。
CREATE TABLE IF NOT EXISTS device_link_nonces (
    nonce     VARCHAR(64) PRIMARY KEY,
    short_id  VARCHAR(32) NOT NULL,
    ctx       VARCHAR(16) NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    used_at   TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_device_link_nonces_short  ON device_link_nonces (short_id);
CREATE INDEX IF NOT EXISTS idx_device_link_nonces_issued ON device_link_nonces (issued_at);

-- 8) 清理（运维 cron，示例）：DELETE FROM device_link_nonces
--      WHERE issued_at < now() - interval '1 hour';

COMMIT;
