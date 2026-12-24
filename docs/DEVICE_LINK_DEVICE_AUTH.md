# YeDall 后端：device-link 设备凭证（P-256）落地草案

- **Status**: Draft · **Date**: 2026-12-25 —— ADR 0017 OQ2/D3 已裁定 P-256（docs#84）；契约增量 v1.2 已发布（ImartOS `3e9b3b6` / ai-passport `9f12e15`）
- **契约真源**: `ImartOS/docs/device-link-device-auth.md`（增量）；本文件只讲后端落地
- **迁移**: `backend/services/iot-auth-service/migrations/007_device_link_device_auth.sql`

> 红线：`short_id` 永不作为鉴权依据（ADR 0014 D6 / 0017 D2）。
> **算法已定**：ADR 0017 OQ2/D3 于 2026-12-25 裁定 **ECDSA P-256（secp256r1）+ SHA-256（RFC 6979）**，不选 Ed25519 / SM2；本文件与迁移按 P-256 定稿。真实 Rust 验签代码与 `p256` 依赖随后续实现 PR 落地（本 PR 仅迁移 + 落地设计）。

---

## 0. 评审响应（对应 PR #2 阻塞项）

| 阻塞 | 处理 |
|---|---|
| 1 算法口径 | 已裁定 P-256（ADR 0017 OQ2/D3，2026-12-25）；本文件/迁移定稿为 `ecdsa-p256-sha256`；真实验签代码随后继实现 PR。 |
| 2 X-User-Id→UUID 映射 | 迁移新增 `owner_hash VARCHAR(64)` 承载 0012 身份（`sha256(supabase_uid)`）；`user_id` 改为可空（有 users 映射再回填）；绑定写入与查询统一用 `owner_hash`。见 §2。 |
| 3 存量 NULL 公钥 fail-closed | 迁移把 `device_pubkey IS NULL` 的存量行置 `status='needs_rebind'`；`get_result` 显式要求 `status='active' AND device_pubkey IS NOT NULL`，否则 `409 needs_rebind`。见 §3。 |
| 4 迁移可执行性 | `ADD CONSTRAINT ... NOT VALID` → 回填 → `VALIDATE CONSTRAINT`；nonce 单次原子核销 + TTL 清理；forward-only 回滚策略 + 生产副本演练清单。见 §4。 |

---

## 1. 数据模型（迁移 007）

`device_link_bindings` 新增：
- `device_pubkey TEXT`（空=存量演示级，需重绑）、`pubkey_algo TEXT DEFAULT 'ecdsa-p256-sha256'`
- `owner_hash VARCHAR(64)` —— **ADR 0012 用户身份**（`X-User-Id = sha256(supabase_uid)`，64 hex）
- `status TEXT`（`active|revoked|needs_rebind`）、`bound_at`、`revoked_at`
- `user_id` 改为**可空**（原 `UUID REFERENCES users(id)`，有 YeDall users 映射时回填，不作为 0012 主键）

`device_link_nonces`（新）：`nonce PK / short_id / ctx / issued_at / used_at`，一次性防重放。

---

## 2. 接口

### 2.1 `POST /v1/device-link/bind`
请求体：
```jsonc
{ "short_id":"defc","pubkey":"<hex>","pubkey_algo":"ecdsa-p256-sha256",
  "nonce":"<hex>","ctx":"bind","sig":"<DER hex>" }
```
校验（fail-closed）：
1. 边缘注入 `X-User-Id`（= `owner_hash`）缺失 → `401`。
2. `pubkey_algo` 识别；`short_id` 合法；`nonce` 存在且未用。
3. `digest = SHA-256("dlink-auth-v1\n"+nonce_lower+"\n"+ctx)`；用请求 `pubkey` 验 `sig`（**不再二次哈希，接受任意有效 DER 含 high-s**）。
4. 原子核销 nonce（§4.2）。
5. 写绑定 `(short_id, owner_hash, device_pubkey, pubkey_algo, status='active', bound_at=now())`；`user_id` 若有映射则回填。
6. 同一 `short_id` 已被**他人** `owner_hash` 绑 → `409`。

### 2.2 `GET /v1/device-link/result`（SQL 口径）
```sql
SELECT user_id::text, owner_hash, device_pubkey, pubkey_algo, status
  FROM device_link_bindings
 WHERE short_id = $1;
-- 判定：row 存在 且 status='active' 且 device_pubkey IS NOT NULL 且 owner_hash = $X-User-Id
--   否则：status='needs_rebind' 或 device_pubkey IS NULL → 409 needs_rebind
--         status='revoked' → 403 revoked
--         无行 / 归属不符 → 404 / 403
```
（`DEVICE_LINK_REQUIRE_AUTH` 默认改为 `true`。）

### 2.3 `POST /v1/device-link/revoke {short_id}`
用户态（`owner_hash` 匹配）→ `status='revoked', revoked_at=now()`；旧公钥立即失效。

### 2.4 `pubkey_algo` 扩展策略
`pubkey_algo` 为可扩展枚举串；v1.2 后端只识别 `ecdsa-p256-sha256`，未知值 → `400 unsupported_algo`（不静默降级）。

---

## 3. 存量 NULL 公钥的 fail-closed

- 迁移将 `device_pubkey IS NULL`（且未 revoked）的存量行置 `status='needs_rebind'`。
- 结果接口要求 `status='active' AND device_pubkey IS NOT NULL`。
- 存量行首次 200 → **不存在**：先 `409 needs_rebind`，须走一次带公钥+签名的重绑。
- 验收测试必须覆盖"存量 NULL 公钥行"，断言 `409`（不返回内容）。

---

## 4. 迁移可执行性与回滚

### 4.1 约束与校验
- `CHECK (status IN (...)) NOT VALID` → 回填 `needs_rebind` → `VALIDATE CONSTRAINT`（此时全部合法）。**不要**在回填前 VALIDATE。

### 4.2 nonce 生命周期 / 清理 / 并发
- 单次核销（原子）：`UPDATE ... SET used_at=now() WHERE nonce=$1 AND used_at IS NULL RETURNING short_id,ctx;` 未 RETURNING 到行 = 已用/不存在 → 拒。
- TTL 清理：运维 cron `DELETE ... WHERE issued_at < now() - interval '1 hour'`（索引 `idx_..._issued`）。
- 并发：两请求同 nonce 只有一者 RETURNING 成功，其余被拒（防重放）。

### 4.3 回滚策略（forward-only）
- 采用 forward-only：**不写破坏性 down**；出错以"前向修复"迁移处理。
- 回滚 = 从备份恢复（部署前置：迁移前 pg_dump 快照）。
- 部署前校验：`docker compose --env-file .env.prod -f docker-compose.prod.yml config`（对齐 ADR 0016 D10）。

### 4.4 生产副本演练（合入前必做）
- [ ] 在 006 数据副本上执行 007，验证：`ADD COLUMN`/`DROP NOT NULL`/`NOT VALID`/`UPDATE`/`VALIDATE` 全绿。
- [ ] 存量为 NULL 公钥的行确实变 `needs_rebind`。
- [ ] `EXPLAIN` 走 `idx_..._status`/`idx_..._owner`。
- [ ] 记录演练命令与输出（写入验收文档）。

---

## 5. Rust 验签（待实现 PR 落真代码 + `p256` 依赖）

```rust
// digest 与设备逐字节一致：SHA-256("dlink-auth-v1\n"+nonce_lower+"\n"+ctx)
// 直接对 32B digest 做 ECDSA（禁止二次哈希）；接受任意有效 DER（含 high-s）。
fn verify_device_sig(pubkey_hex: &str, nonce: &str, ctx: &str, sig_der_hex: &str) -> bool {
    // p256::ecdsa::{VerifyingKey, Signature}; signature::hazmat::PrehashVerifier
    // let vk = VerifyingKey::from_encoded_point(&EncodedPoint::from_bytes(hex::decode(pubkey_hex)?)?)?;
    // let sig = Signature::from_der(&hex::decode(sig_der_hex)?)?;
    // vk.verify_prehash(&digest_of(nonce, ctx), &sig).is_ok()
    unimplemented!("implemented in follow-up PR with the p256 crate")
}
```

---

## 6. 错误码（对应阻塞/轻项）

| 场景 | HTTP | 备注 |
|---|---|---|
| 缺 `X-User-Id`（未过 edge-auth） | 401 | fail-closed |
| 伪造签名（错钥/篡改） | 401 | 验签失败 |
| nonce 已用 / 不存在 | 409 | 防重放 |
| 越权绑定（short_id 已属他人） | 409 | 不覆盖 |
| `status='revoked'` | 403 | deny list |
| `device_pubkey IS NULL` / `needs_rebind` | 409 | 要求重绑 |
| `pubkey_algo` 不支持 | 400 | 不降级 |

---

## 7. ADR 0017 gate 1（四类攻击测试，须写入 YeDall 与 ImartOS 验收文档）

| # | 攻击 | 期望 | 取证（request/response + SQL 前后 + 复现命令） |
|---|---|---|---|
| 1 | 伪造设备（错私钥签名） | bind 401，无落库 | curl + `SELECT` |
| 2 | 重放（旧 nonce+sig） | 409（nonce 已用） | 连续两次同体 bind |
| 3 | 旧钥（撤销后 get_result） | 403 | revoke 后 get_result |
| 4 | 越权绑定（A 令牌绑 B 的 short_id） | 409 | 两用户令牌对照 |

---

## 8. 与 ADR 0016 D7-B3 / 0017 D6 联动

- 用户态 token 走 edge-auth（JWKS ES256 + 过渡 HS256，fail-closed）；设备态走请求内 `pubkey`（P-256），**不用共享 secret**。
- compose 明文 `JWT_SECRET`（`132,168,209`）按 0016 D7-B3 移除，改环境变量注入。

## 9. 待定（与契约 OQ 同步）

1. `pubkey` 轮换（rotate）= revoke 旧 + 绑新，是否保留历史行。
2. nonce 签发方：central 生成并随 bind 提交，还是后端先 `GET /challenge`（更严）。
3. 存量 `needs_rebind` 行的重绑触发入口。
