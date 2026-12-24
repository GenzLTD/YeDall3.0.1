# YeDall 后端：device-link 设备凭证（ECDSA P-256）落地草案

- **Status**: Draft（配合 ADR 0017 D3/D4；契约增量见 `ImartOS/docs/device-link-device-auth.md`）
- **前置**: ADR 0017 D6=(a) 收编 —— 用户态由 edge-auth 验 ADR 0012 token 并注入 `X-User-Id`；本服务**不自行验签用户 token**。
- **迁移**: `backend/services/iot-auth-service/migrations/007_device_link_device_auth.sql`

> 红线：`short_id` 永不作为鉴权依据（ADR 0014 D6 / 0017 D2）。设备身份 = `short_id` 对应的 **P-256 公钥 + 在场签名**。

---

## 1. 数据模型增量（迁移 007）

`device_link_bindings` 新增：`device_pubkey`（TEXT，空=存量演示级，需重新绑定）、`pubkey_algo`（默认 `ecdsa-p256-sha256`）、`status`（`active|revoked`）、`bound_at`、`revoked_at`。
新增 `device_link_nonces`：一次性 challenge 核销（防重放）。

---

## 2. 接口变更

### 2.1 `POST /v1/device-link/bind`（改体）
```jsonc
{
  "short_id": "defc",
  "pubkey": "<130 hex 未压缩 P-256>",
  "pubkey_algo": "ecdsa-p256-sha256",
  "nonce": "<hex>",
  "ctx": "bind",
  "sig": "<DER hex>"
}
```
校验顺序（fail-closed）：
1. 边缘注入的 `X-User-Id` 缺失 → `401`（不信任请求头以外来源）。
2. `pubkey_algo` 必须为 `ecdsa-p256-sha256`；`short_id` 合法；`nonce` 未用过。
3. 计算 `digest = SHA256("dlink-auth-v1\n" + nonce_lower + "\n" + ctx)`。
4. 用请求里的 `pubkey` 验 `sig`（DER）→ 证明**设备在场**（私钥持有）。
5. 核销 nonce（`device_link_nonces.used_at = now()`，事务内、一次性）。
6. 落绑定 `(short_id, X-User-Id, device_pubkey, algo, status='active')`；他人已绑同一 `short_id` → `409`。
7. rate limit 沿用（30/min）。

### 2.2 `GET /v1/device-link/result`
- 需 `DEVICE_LINK_REQUIRE_AUTH=true`（默认改为 `true`）。
- 用户态来自 `X-User-Id`；归属 = `device_link_bindings.user_id` 映射；`status='active'` 才返回；`revoked` → `403`。

### 2.3 撤销（新增）
`POST /v1/device-link/revoke {short_id}`（用户态）→ `status='revoked', revoked_at=now()`；旧公钥立即失效（deny list）。

---

## 3. Rust 验签（放进 iot-device-service）

Cargo（workspace 与 service 各加一项，需联网拉取）：
```toml
# [workspace.dependencies]
p256 = { version = "0.13", features = ["ecdsa"] }
```
验证片段（放入 `device_cred.rs`）：
```rust
use p256::ecdsa::signature::hazmat::PrehashVerifier;
use p256::ecdsa::{Signature, VerifyingKey};
use p256::EncodedPoint;
use sha2::{Digest, Sha256};

fn digest_of(nonce_hex: &str, ctx: &str) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update(b"dlink-auth-v1\n");
    h.update(nonce_hex.to_ascii_lowercase().as_bytes());
    h.update(b"\n");
    h.update(ctx.as_bytes());
    h.finalize().into()
}

fn verify_device_sig(pubkey_hex: &str, nonce_hex: &str, ctx: &str, sig_der_hex: &str) -> bool {
    let Ok(pub_bytes) = hex::decode(pubkey_hex) else { return false; };
    let Ok(point) = EncodedPoint::from_bytes(&pub_bytes) else { return false; };
    let Ok(vk) = VerifyingKey::from_encoded_point(&point) else { return false; };
    let Ok(sig_bytes) = hex::decode(sig_der_hex) else { return false; };
    let Ok(sig) = Signature::from_der(&sig_bytes) else { return false; };
    vk.verify_prehash(&digest_of(nonce_hex, ctx), &sig).is_ok()
}
```
> 逐字节口径必须与设备一致（`dlink-auth-v1\n`＋小写 nonce＋`\n`＋ctx）；一致性由 `ImartOS/docs/device-link-v1.vectors.json#identity_vectors` 保证。

---

## 4. ADR 0017 gate 1（四类攻击测试，须写入 YeDall 与 ImartOS 验收文档）

| # | 攻击 | 期望 |
|---|---|---|
| 1 | **伪造设备**：用错误私钥签名 | bind 验签失败 → `401`，无绑定落库 |
| 2 | **重放**：复用已核销的 `nonce+sig` | `nonce` 已用 → `409`/`401`，拒绝 |
| 3 | **旧钥**：撤销后仍用旧公钥 `get_result` | `status='revoked'` → `403` |
| 4 | **越权绑定**：用户 A 令牌绑他人 `short_id` | 已绑 → `409`，不覆盖 |

每个测试需附：请求/响应记录 + SQL 前后对照 + 复现命令。

---

## 5. 与 ADR 0016 D7-B3 / 0017 D6 的联动

- 验签密钥：用户态 token 走 edge-auth（`JWKS_URL` ES256 + 过渡 HS256，fail-closed）；设备态走请求内的 `pubkey`（P-256），**不用共享 secret**。
- `docker-compose` 明文 `JWT_SECRET` 按 0016 D7-B3 移除，改环境变量注入。

---

## 6. 待确认（与契约 OQ 同步）

1. `device_pubkey` 是否允许同一 `short_id` 轮换（建议：rotate = revoke 旧 + 绑新，保留历史行）。
2. `nonce` 签发方：当前由 central 生成并随 bind 提交；是否需要后端先发 `GET /challenge` 才能 bind（更严，防 central 伪造随机性）。
3. 存量演示级绑定（`device_pubkey IS NULL`）的迁移策略：下次 bind 时补录，或一次性强制重绑。
