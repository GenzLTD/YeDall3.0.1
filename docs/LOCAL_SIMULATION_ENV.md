# 本地生产形态仿真环境备忘

> 状态：本机验证记录
>
> 目的：记录仿真环境的构建成果、组件、测试入口和测试凭据，避免重复搭建或误用真实密钥。

## 1. 环境定位

本机仿真目录：

```text
/Users/jason/.copilot/session-state/2761ef87-30cf-43d1-8bd5-2e7d124a728b/files/yedall-prod-sim
```

该目录包含：

```text
docker-compose.prod.yml
Caddyfile
nginx-stream.conf
.env.prod
```

当前仿真容器已清理，镜像仍保留在本机。

## 2. 构建成果

| 镜像 | 用途 |
|---|---|
| `yedall-sim-auth:latest` | Auth 服务，容器端口 3001 |
| `yedall-sim-device:latest` | Device 服务，容器端口 3002 |
| `yedall-sim-ai:latest` | AI Brain 服务，容器端口 3003 |

三个业务镜像均使用 `rust:1.95-slim` 构建，Debian slim 运行。

基础镜像：

```text
postgres:16-alpine
redis:7-alpine
mongo:7
emqx/emqx:5.8.4
caddy:2-alpine
nginx:1.27-alpine
```

## 3. 组件与基础设施

```text
客户端
  ├─ HTTPS 8101 → Auth
  ├─ HTTPS 8102 → Device
  ├─ HTTPS 8103 → AI Brain
  └─ MQTT/TLS 8883

Caddy / Nginx stream
  └─ yedall-net 内网

Auth / Device / AI
  └─ PostgreSQL / Redis / Mongo / EMQX
```

组件职责：

- Auth：数据库和 Redis；由 Caddy 8101 暴露。
- Device：数据库、Redis、EMQX；提供 `/v1/device-link/result`；由 Caddy 8102 暴露。
- AI：Redis、PostgreSQL；依赖 Device 健康；由 Caddy 8103 暴露。
- PostgreSQL：主业务数据库。
- Redis：缓存、会话和设备影子。
- Mongo：日志/消息存储。
- EMQX：MQTT Broker。
- Caddy：HTTP/HTTPS 反向代理和测试 TLS。
- Nginx stream：8883 四层 TCP 透传到 EMQX。

网络：

```text
yedall-net（Docker bridge）
```

命名卷：

```text
postgres_data
mongo_data
redis_data
emqx_data
emqx_log
caddy_data
caddy_config
```

## 4. 测试账号与密码

### 4.1 业务账号

仿真环境没有预置用户名、手机号或密码账号。

Auth 测试使用“快速登录”，不需要账号和密码：

```http
POST /api/auth/login
Content-Type: application/json

{"type":"quick"}
```

注意：当前无 migration 的仿真中，该请求返回 500，不能作为成功登录验收。

### 4.2 基础设施测试密码

以下均是本机虚拟值，仅用于仿真，不能用于生产：

| 变量 | 本机测试值 |
|---|---|
| `POSTGRES_PASSWORD` | `sim-postgres-password-32bytes` |
| `MONGO_PASSWORD` | `sim-mongo-password-32bytes` |
| `REDIS_PASSWORD` | `sim-redis-password-32bytes` |
| `JWT_SECRET` | `sim-jwt-secret-64bytes-abcdefghijklmnopqrstuvwxyz` |
| `DEEPSEEK_API_KEY` | `sim-deepseek-key` |

`DEEPSEEK_API_KEY` 是占位值，不会调用真实 DeepSeek。

### 4.3 证书与 TLS

- Caddy 使用 `tls internal`，是本机测试证书，不是生产证书。
- EMQX 使用默认自签名证书。
- 8883 握手成功，但不能作为生产证书验收。

## 5. 测试入口

仿真启动：

```bash
cd /Users/jason/.copilot/session-state/2761ef87-30cf-43d1-8bd5-2e7d124a728b/files/yedall-prod-sim
docker compose --env-file .env.prod -f docker-compose.prod.yml up -d
```

健康检查：

```bash
curl -k --resolve api.yedall.com:8101:127.0.0.1 \
  https://api.yedall.com:8101/health

curl -k --resolve api.yedall.com:8102:127.0.0.1 \
  https://api.yedall.com:8102/health

curl -k --resolve api.yedall.com:8103:127.0.0.1 \
  https://api.yedall.com:8103/health
```

设备链路结果：

```bash
curl -k --resolve api.yedall.com:8102:127.0.0.1 \
  'https://api.yedall.com:8102/v1/device-link/result?kind=jobfair.checkin&short_id=defc'
```

清理：

```bash
docker compose --env-file .env.prod -f docker-compose.prod.yml down -v
```

## 6. 已验证结果

- Compose 配置解析通过。
- Caddy 和 Nginx stream 配置验证通过。
- 三个业务镜像构建成功。
- `cargo test --workspace` 退出码为 0。
- 8101、8102、8103 `/health` 均返回 200。
- 8102 `/v1/device-link/result` 返回 200。
- 8883 TCP 可连接，TLS 握手成功。
- PostgreSQL、Redis、Mongo 无宿主机端口映射。
- 仿真容器已停止并清理。

## 7. 已复现的问题

> 以下问题的裁决归属：CORS / 8883 / 密钥 / schema 双源 / 路由 404 → `GenzLTD/docs` **ADR 0016** D7–D8；整条 device-link 线的隔离等级与取证 → `GenzLTD/docs` 的 `docs/adrs/isolation-boundary-notes.md` §五（2026-12-24 快照；`GenzLTD/docs` PR #84）。

- Auth 动态路由 `/api/devices/dev1/detail` 返回 404。
- 无 migration 的数据库中，快速登录返回 500。
- CORS 仍允许任意来源：

```text
Access-Control-Allow-Origin: *
```

- 8883 使用 EMQX 默认自签名证书。
- 尚未验证真实 ACME、生产 DNS、正式证书、备份恢复、监控和真机链路。

## 8. 使用边界

该环境只用于本地构建、Compose、反向代理、TLS 转发、端口隔离和服务启动验证。

它不能替代：

- 真实域名和 ACME 验证
- 生产证书和设备 ACL 验证
- 数据库迁移和恢复演练
- 真实 HarmonyOS、BLE、手机和设备真机验收
