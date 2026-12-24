-- device-link short_id ownership for production.
-- A short_id is still a query handle, never a credential; this table only
-- records which authenticated user is allowed to request its result payload.

CREATE TABLE IF NOT EXISTS device_link_bindings (
    short_id   VARCHAR(32) PRIMARY KEY,
    user_id    UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_device_link_bindings_user ON device_link_bindings(user_id);
