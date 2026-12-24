-- 007_device_link_device_auth.sql
-- ADR 0017 D3/D4：device-link 设备凭证（ECDSA P-256）+ 绑定状态/撤销 + 一次性 nonce。
-- 兼容存量：006 的 (short_id PK, user_id FK) 不变；新增列可空/带默认。

ALTER TABLE device_link_bindings
    ADD COLUMN IF NOT EXISTS device_pubkey TEXT,
    ADD COLUMN IF NOT EXISTS pubkey_algo   TEXT NOT NULL DEFAULT 'ecdsa-p256-sha256',
    ADD COLUMN IF NOT EXISTS status        TEXT NOT NULL DEFAULT 'active',
    ADD COLUMN IF NOT EXISTS bound_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS revoked_at    TIMESTAMPTZ;

-- status 仅取 active / revoked（撤销即 deny list）
ALTER TABLE device_link_bindings
    ADD CONSTRAINT device_link_bindings_status_chk
    CHECK (status IN ('active', 'revoked')) NOT VALID;

CREATE INDEX IF NOT EXISTS idx_device_link_bindings_status
    ON device_link_bindings (status);

-- 一次性 challenge nonce：服务端保存并在 bind 时核销，防重放（ADR 0017 D4）。
CREATE TABLE IF NOT EXISTS device_link_nonces (
    nonce     VARCHAR(64) PRIMARY KEY,
    short_id  VARCHAR(32) NOT NULL,
    ctx       VARCHAR(16) NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    used_at   TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_device_link_nonces_short
    ON device_link_nonces (short_id);
