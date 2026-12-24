# YeDall 3.0 生产部署实施方案（评审稿）

> **版本**：v1.0 · 2026-12-24 · 状态：待团队评审
> **适用范围**：YeDall3.0.1 后端三服务 + ImartOS / PlanetX HarmonyOS 客户端 + device-link-v1 设备链路
> **目标**：把当前 `infra/docker/docker-compose.yml` 的「开发单机编排」升级为可上线、可回滚、可观测的生产单机形态，并为后续扩容留好接口。

---

## 0. 评审摘要（先看结论）

| 结论 | 说明 |
|---|---|
| **不需要上 106 才能上线** | `/v1/device-link/result` 在 YeDall `iot-device-service`；106 跑的是 looma-zervi（`api.szbolent.com`），该端点实测 404。YeDall 与 Looma 职责分离，不互相搬迁整栈 |
| **推荐方案 A（8101/8102/8103 三 TLS 端口）** | 客户端已按 auth 端口 +1/+2 推导，零客户端改动即可上线 |
| **M0 上线前有 3 个代码阻断项必须先修** | ① auth 子路由 axum 0.7 语法导致 404；② init SQL 与 migrations 双源漂移；③ 密钥明文硬编码 |
| **域名必须先拍板** | 统一到 `api.yedall.com`（与 `CLOUD_HOSTS` 一致）；`api.szbolent.com` 继续给 106 的 looma-zervi |

### 需要团队拍板的 5 个决策项

| # | 决策项 | 选项 | 推荐 | 影响面 |
|---|---|---|---|---|
| D1 | 对外端口形态 | A: `8101/8102/8103` 三 TLS 端口 / B: `auth./device./ai.` 三子域走 443 | **A（M0），B 留 M2** | A 零客户端改动；B 要改 ImartOS 覆盖输入为三基址 |
| D2 | 生产域名 | `api.yedall.com` / `api.szbolent.com` / 新域 | **`api.yedall.com`** | 与客户端 `CLOUD_HOSTS` 一致；106 保留 `api.szbolent.com` |
| D3 | 数据库形态（M0） | 容器化 + 持久卷 / 托管 PG+Redis | **M0 容器化，M2 迁托管** | 容器化需配每日备份；托管降低运维但增成本 |
| D4 | 镜像仓库 | `ghcr.io/GenzLTD/...` / 阿里云 ACR | **GHCR**（与代码仓同处） | 106 在腾讯云，拉 GHCR 需测速；慢则切 ACR |
| D5 | 证书方案 | Caddy 自动 ACME / 已有证书导入 | **Caddy 自动 ACME** | 需 80 端口与 DNS 指向生产机可达 |

---

## 1. 现状核实（基于仓库实读）

| 项 | 现状 | 生产风险 | 核实位置 |
|---|---|---|---|
| 编排 | 单机 `infra/docker/docker-compose.yml`，无 prod override | 全部服务 `build:` 现场编译；无资源限制/日志轮转 | `infra/docker/docker-compose.yml` |
| 端口 | PG 5432 / Mongo 27017 / Redis 6379 / EMQX 1883,8083,8883,18083 / 服务 3001-3003 全部 `ports:` 发布到 `0.0.0.0` | 数据库与 Dashboard 直接暴露公网 | 同上 |
| 密钥 | `yedall_dev_secret`、`yedall-dev-jwt-secret-change-in-prod`、`$$sk-placeholder` 明文在 compose | 不可上线 | 同上 L41,L62,L132,L198 |
| TLS/反代 | 无 | 手机端无法 HTTPS；`SMS_MOCK=true` | 同上 L135 |
| 迁移 | `auth/migrations/001-004` 存在但代码无 `sqlx::migrate!`；PG 仅靠 `infra/postgres/init/*.sql` 首次初始化 | 升级无法演进 schema | `backend/services/iot-auth-service/migrations/`；`grep sqlx::migrate` 无命中 |
| CI | `.github/workflows/ci.yml` 仅 fmt/clippy/test/compose config | 不产镜像、不发布 | `.github/workflows/ci.yml` |
| CORS | 三服务均 `allow_origin(Any)`（auth 用 `CorsLayer::permissive()`） | 任意站点可跨域调用 | `iot-auth-service/src/lib.rs:116` 等 |
| 域名 | `CLOUD_HOSTS=https://api.yedall.com`；106 为 `api.szbolent.com` | 口径未统一 | `ImartOS/.../GatewayProfile.ets:48` |

### 1.1 新发现的 3 个上线阻断项（必须纳入 M0-1）

1. **auth 子路由全部 404（阻断前端详情/控制页）**
   `iot-auth-service/src/lib.rs:63-102` 使用 `/{deviceId}/detail`、`/{orgId}/exit`、`/{messageId}/read` 等 axum 0.8 语法，但 `backend/Cargo.toml:33` 是 `axum = 0.7`，0.7 只认 `:deviceId`。结果这些路由被注册成字面量路径，永远匹配不到真实 id。
   **修法**：统一改为 `:xxx`（与 `iot-device-service/src/main.rs:118` 的 `/api/devices/:id` 一致），或整体升 axum 0.8 + axum-extra 0.10（动静大，不建议在上线前做）。

2. **schema 双源漂移（阻断迁移接入）**
   `infra/postgres/init/001-002` 与 `auth/migrations/001-004` 是两套平行维护的表定义，已出现差异（例如 `idx_sms_codes_phone` 一个带 `DESC`、一个不带）。直接启用 `sqlx::migrate!` 会在已初始化的库上补建 `_sqlx_migrations` 并重跑 001-004，造成索引/约束口径分歧。
   **修法**：见 §4.2 的「基线对齐」步骤，二选一收敛为唯一真源。

3. **客户端覆盖输入必须写 `https://` 前缀（否则 TLS 白做）**
   `ImartOS/.../GatewayConfig.ets:128-166` 的 `parseUserInput()` 默认 scheme 是 `http://`，只有显式输入 `https://` 才切 HTTPS；端口按 base+1/+2 推导。
   **因此方案 A 的覆盖值必须填 `https://api.yedall.com:8101`**，绝不能只填 `api.yedall.com:8101`。另注：`USE_LOCAL_HOSTS=true` 时才走覆盖值，`USE_LOCAL_HOSTS=false` 时恒返回 `CLOUD_HOSTS`（`https://api.yedall.com`，443 无端口）——上线出包建议保持 `USE_LOCAL_HOSTS=true` 并通过运行时覆盖写入生产地址，或把 `LOCAL_HOSTS` 直接改为生产地址出专用包。

---

## 2. 目标架构

```
手机 / IoT 设备
   │ HTTPS 8101/8102/8103      │ MQTT 8883 (TLS)
   ▼                           ▼
┌─────────────────────────────────────────────────────┐
│  Caddy 2（仅公网入口 80/443/8101-8103/8883）        │
│  - 80/443: ACME HTTP-01 + 标准入口                  │
│  - 8101 → iot-auth-service:3001                     │
│  - 8102 → iot-device-service:3002                   │
│  - 8103 → ai-brain-service:3003                     │
│  - 8883 → emqx:8883（TCP 透传，SNI/TLS）            │
└──────────────────────┬──────────────────────────────┘
                       │ yedall-net（内网 bridge，无宿主端口映射）
   ┌───────────────────┼───────────────────┐
   ▼                   ▼                   ▼
auth:3001        device:3002           ai-brain:3003
   │                   │                   │
   └─────────┬─────────┴─────────┬─────────┘
             ▼                   ▼
   postgres:5432    redis:6379    mongo:27017    emqx:1883
   （仅内网 + 命名卷，18083 Dashboard 不对公网）
```

### 2.1 端口矩阵（生产）

| 端口 | 协议 | 对外 | 后端 | 说明 |
|---|---|---|---|---|
| 22 | SSH | ✅ 仅运维 IP | — | 防火墙限源 IP |
| 80 | HTTP | ✅ | Caddy | ACME challenge + 跳转 HTTPS |
| 443 | HTTPS | ✅ | Caddy | 标准入口/Uptime 探测 |
| 8101 | HTTPS | ✅ | auth:3001 | 客户端覆盖基准端口 |
| 8102 | HTTPS | ✅ | device:3002 | auth+1 |
| 8103 | HTTPS | ✅ | ai-brain:3003 | auth+2 |
| 8883 | MQTT/TLS | ✅ | emqx:8883 | 设备上报/下发 |
| 1883/8083/18083 | — | ❌ | 内网 | Dashboard 仅 `docker exec` 或 SSH 隧道 |
| 5432/6379/27017 | — | ❌ | 内网 | 绝不发布宿主端口 |

> 防火墙（`ufw`）仅放行 22、80、443、8101:8103、8883；18083 及数据库端口一律不放行。

### 2.2 方案 A vs B（客户端影响）

| 维度 | 方案 A（推荐 M0） | 方案 B（M2 演进） |
|---|---|---|
| 对外 | `https://api.yedall.com:8101/8102/8103` | `https://auth.yedall.com` / `device.` / `ai.` |
| 证书 | Caddy 三站点共用 `api.yedall.com` 一张证书 | 三个子域各一张或通配证书 |
| 客户端改动 | **0 行**：`https://api.yedall.com:8101` 自动推导 +1/+2 | 需把覆盖输入从单 host 改为三基址 |
| 缺点 | 非标准端口容易被企业防火墙拦 | 需改客户端与出包 |
| 建议 | **M0 用 A 快速上线** | M2 要规范域名时再切 B，届时保留 A 端口做过渡 |

---

## 3. 域名与数据口径（上云前定死）

| 域名 | 承载 | 备注 |
|---|---|---|
| `api.yedall.com` | YeDall 三服务（8101/8102/8103） | 与客户端 `CLOUD_HOSTS` 一致 |
| `api.szbolent.com` | 106 的 looma-zervi（FastAPI 5200 → Nginx） | 保持现状，承载 `/v1/jobfair/...`、`jobfair_checkins` |
| `www.genz.ltd` | Vercel 前端 | 不动 |

**device-link 真实结果的数据流**：
```
ImartOS 取数 GET https://api.yedall.com:8102/v1/device-link/result?kind=jobfair.checkin&short_id=defc
   ↓ iot-device-service::build_result() 当前为无状态演示（TTL 120s）
   ↓ M1 改为调用 looma-zervi 的 jobfair 接口（HTTPS 或内网专线）
   ↓ 返回 {kind,status,headline,lines,ttl_s} → 客户端校验 → BLE result_show → AI Passport 显示
```
YeDall 不需要整栈搬到 106，只需 `build_result()` 拿到 Looma 的结果数据；响应结构与 `docs/device-link-v1.md` §3.3 保持不变。

---

## 4. 分阶段实施

### 阶段 M0 · 可上线单机

#### M0-1 代码阻断项修复（开发仓，先于任何部署）

| 任务 | 文件 | 验收 |
|---|---|---|
| auth 路由语法 `{id}` → `:id` | `iot-auth-service/src/lib.rs:63-102` | `GET /api/devices/dev1/detail` 带 JWT 返回 200 而非 404 |
| CORS 收敛 | 三服务 `main.rs` / `lib.rs` | `allow_origin(["https://api.yedall.com","https://www.genz.ltd"])`，不再 `Any` |
| 密钥外置 | 三服务配置读取 | 所有密码/JWT_SECRET 由环境变量注入，代码与 compose 无明文 |
| 迁移真源对齐 | `infra/postgres/init/*` 与 `auth/migrations/*` | 二选一收敛；`cargo test` 通过 |
| `SMS_MOCK` 生产开关 | `iot-auth-service` | 生产 `.env.prod` 显式 `SMS_MOCK=false` 并接真实短信，否则禁止上线 |
| device-link 结果源（可选，M0 可保留演示） | `iot-device-service/src/handlers/device_link.rs` | 接口契约 13 项校验不回退 |

#### M0-2 CI/CD 与镜像产物

在 `.github/workflows/ci.yml` 增加 `build-and-push` job（依赖 `backend` 通过）：

```yaml
  build-and-push:
    needs: [backend]
    if: github.event_name == 'push' && (github.ref == 'refs/heads/main' || github.ref == 'refs/heads/master')
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write
    steps:
      - uses: actions/checkout@v4
      - uses: docker/setup-buildx-action@v3
      - uses: docker/login-action@v3
        with:
          registry: ghcr.io
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}
      - name: Build & push three services
        run: |
          SHA="${GITHUB_SHA}"
          for svc in iot-auth-service iot-device-service ai-brain-service; do
            docker build -f "backend/services/$svc/Dockerfile" \
              -t "ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/yedall-${svc#iot-}:$SHA" \
              -t "ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/yedall-${svc#iot-}:latest" backend
            docker push --all-tags "ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/yedall-${svc#iot-}"
          done
```

> 镜像 tag 用 git SHA，**生产只按 SHA 锁定，不用 `latest`**。生产机不编译 Rust。
> 若 106 拉 GHCR 慢，切阿里云 ACR（namespace `zeri-basic` 已有），仅需替换 `image:` 前缀。

#### M0-3 生产编排与反向代理

新增 `infra/docker/docker-compose.prod.yml` 作为**独立完整编排**（不叠加基础文件，因此不存在 `ports:` 合并残留问题），命令统一用 `docker compose -f infra/docker/docker-compose.prod.yml up -d`：

```yaml
# 关键骨架：所有 DB/Redis/Mongo/EMQX 均无 ports:，仅内网访问
services:
  emqx:
    image: emqx/emqx:5.8.4
    volumes: ["emqx_data:/opt/emqx/data", "emqx_log:/opt/emqx/log"]
    environment:
      EMQX_NAME: emqx
      EMQX_HOST: 127.0.0.1
      EMQX_DASHBOARD__DEFAULT_PASSWORD: ${EMQX_DASHBOARD_PASSWORD:?required}
    networks: [yedall-net]
    restart: unless-stopped
    logging: &log { driver: json-file, options: { max-size: "10m", max-file: "3" } }
    healthcheck:
      test: ["CMD", "/opt/emqx/bin/emqx", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 30s
  postgres:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: yedall
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?required}
      POSTGRES_DB: yedall_platform
    volumes: ["postgres_data:/var/lib/postgresql/data"]
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
    # 注意：生产不再挂 /docker-entrypoint-initdb.d，schema 由 migrate 服务统一管理
  mongo:
    image: mongo:7
    environment:
      MONGO_INITDB_ROOT_USERNAME: yedall
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_PASSWORD:?required}
      MONGO_INITDB_DATABASE: yedall_logs
    volumes: ["mongo_data:/data/db"]
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
  redis:
    image: redis:7-alpine
    command: ["redis-server", "--appendonly", "yes", "--requirepass", "${REDIS_PASSWORD:?required}"]
    volumes: ["redis_data:/data"]
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
  iot-auth-service:
    image: ghcr.io/genzltd/yedall-auth:${IMAGE_TAG:?required}
    expose: ["3001"]
    env_file: .env.prod
    environment:
      SERVER_PORT: 3001
      JWT_SECRET: ${JWT_SECRET:?required}
      DATABASE_URL: postgres://yedall:${POSTGRES_PASSWORD}@postgres:5432/yedall_platform
      REDIS_URL: redis://:${REDIS_PASSWORD}@redis:6379
      SMS_MOCK: "false"
    depends_on:
      postgres: { condition: service_healthy }
      redis: { condition: service_healthy }
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
    deploy: { resources: { limits: { cpus: "1.0", memory: 512M } } }
  iot-device-service:
    image: ghcr.io/genzltd/yedall-device:${IMAGE_TAG:?required}
    expose: ["3002"]
    env_file: .env.prod
    environment:
      SERVER_PORT: 3002
      DATABASE_URL: postgres://yedall:${POSTGRES_PASSWORD}@postgres:5432/yedall_platform
      REDIS_URL: redis://:${REDIS_PASSWORD}@redis:6379
      EMQX_URL: tcp://emqx:1883
    depends_on:
      postgres: { condition: service_healthy }
      redis: { condition: service_healthy }
      emqx: { condition: service_healthy }
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
  ai-brain-service:
    image: ghcr.io/genzltd/yedall-ai:${IMAGE_TAG:?required}
    expose: ["3003"]
    env_file: .env.prod
    environment:
      SERVER_PORT: 3003
      DATABASE_URL: postgres://yedall:${POSTGRES_PASSWORD}@postgres:5432/yedall_platform
      REDIS_URL: redis://:${REDIS_PASSWORD}@redis:6379
      DEEPSEEK_API_KEY: ${DEEPSEEK_API_KEY:?required}
      JWT_SECRET: ${JWT_SECRET:?required}
    depends_on:
      redis: { condition: service_healthy }
      iot-device-service: { condition: service_healthy }
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
  caddy:
    image: caddy:2-alpine
    ports: ["80:80", "443:443", "8101:8101", "8102:8102", "8103:8103"]
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro
      - caddy_data:/data
      - caddy_config:/config
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log
  mqtt-edge-proxy:            # 见下方 8883 说明，Nginx stream 四层透传
    image: nginx:1.27-alpine
    ports: ["8883:8883"]
    volumes: ["./nginx-stream.conf:/etc/nginx/nginx.conf:ro"]
    networks: [yedall-net]
    restart: unless-stopped
    logging: *log

networks:
  yedall-net: { driver: bridge }
volumes:
  emqx_data:
  emqx_log:
  postgres_data:
  mongo_data:
  redis_data:
  caddy_data:
  caddy_config:
```

`Caddyfile`（只管 HTTP 三端口，TLS 由 Caddy 终止）：

```caddyfile
api.yedall.com:8101 {
    tls
    reverse_proxy iot-auth-service:3001
}
api.yedall.com:8102 {
    tls
    reverse_proxy iot-device-service:3002
}
api.yedall.com:8103 {
    tls
    reverse_proxy ai-brain-service:3003
}
api.yedall.com {
    tls
    respond /health 200
    respond "YeDall 3.0" 200
}
```

`nginx-stream.conf`（8883 四层透传，**由 EMQX 自己终止 TLS**，设备证书/ACL 校验留在 EMQX 侧，避免引入第二套 TLS 语义）：

```nginx
events {}
stream {
    server {
        listen 8883;
        proxy_pass emqx:8883;
        proxy_timeout 10m;
        proxy_connect_timeout 5s;
    }
}
```

> 若希望由代理层终止 8883 TLS，则 `proxy_pass emqx:1883` 并把证书挂到 Nginx `ssl_certificate`，二选一需在评审时定；**M0 推荐透传方案**（EMQX 自带 TLS + 设备级 ACL 更贴合 device-link 的设备身份模型）。

`.env.prod`（`chmod 600`，加入 `.gitignore`，绝不入库）：

```env
IMAGE_TAG=<git-sha>
POSTGRES_PASSWORD=<32B 随机>
MONGO_PASSWORD=<32B 随机>
REDIS_PASSWORD=<32B 随机>
JWT_SECRET=<64B 随机>
EMQX_DASHBOARD_PASSWORD=<32B 随机>
DEEPSEEK_API_KEY=<生产 Key>
CORS_ALLOWED_ORIGINS=https://api.yedall.com,https://www.genz.ltd
```

#### M0-4 迁移接入（schema 唯一真源）

二选一，推荐 **方案 1（一次性 migrate 服务）**，与代码解耦、回滚清晰：

**推荐路径（M0-1 在 auth 启动代码接入，零新增镜像依赖）**：核查发现 `iot-auth-service/Dockerfile` 最终镜像已 `COPY services/iot-auth-service/migrations ./migrations`，但**未安装 `sqlx` CLI**，因此不能直接在容器里执行 `sqlx migrate run`。最简做法是在 auth 启动时对已建连接池执行：

```rust
sqlx::migrate!("./migrations").run(&pool).await?;
```

这样每次 auth 容器启动自动幂等执行未应用的 migration，且与镜像内的 `./migrations` 严格同版本（发布回滚时 migration 也随镜像回滚）。

**备选路径（一次性 migrate 服务）**：若坚持与业务启动解耦，需单独构建带 `sqlx-cli` 的 migrate 镜像（`rust:1.95-slim` + `cargo install sqlx-cli --no-default-features --features postgres`），不能用 yedall-auth 镜像：

```yaml
  migrate:
    image: ghcr.io/genzltd/yedall-migrate:${IMAGE_TAG:?required}
    command: ["sqlx", "migrate", "run"]
    environment:
      DATABASE_URL: postgres://yedall:${POSTGRES_PASSWORD}@postgres:5432/yedall_platform
    depends_on: { postgres: { condition: service_healthy } }
    networks: [yedall-net]
    restart: "no"
```

**基线对齐（上线一次性操作）**：对已由 `init/*.sql` 初始化的库，先对齐两份 schema 差异，再用 `sqlx migrate base` 把当前状态登记为基线，之后只跑新增 migration。禁止两套 SQL 继续并行维护；生产 `postgres` 服务不再挂 `/docker-entrypoint-initdb.d`。

#### M0 验收清单

| # | 验收项 | 通过标准 |
|---|---|---|
| 1 | 手机 HTTPS 三基址 | `https://api.yedall.com:8101|8102|8103/health` 全 200，证书有效且非自签 |
| 2 | 客户端覆盖生效 | ImartOS 填 `https://api.yedall.com:8101`，自动推导 8102/8103，登录+设备列表通过 |
| 3 | 数据库端口隔离 | 公网 `nmap -p 5432,6379,27017,18083 <host>` 全 filtered |
| 4 | 密钥零明文 | `grep -E 'secret|password' docker-compose.prod.yml` 无硬编码值 |
| 5 | 持久化 | 写一条设备影子 → `docker compose down && up -d` → 数据仍在 |
| 6 | 迁移可执行 | 新增一条测试 migration，重启 auth 后 `_sqlx_migrations` 记录新增且表结构生效；回滚演练通过 |
| 7 | 契约校验 | `tools/validate.sh` + `cargo test --workspace` 全绿；13 项契约校验不回退 |
| 8 | 设备链路 | ImartOS ↔ AI Passport 真机 `hello_ack → result_show → result_ack → ping/pong` 仍通 |
| 9 | 镜像来源 | `docker inspect` 三服务均为 GHCR SHA tag，非本地 build |

---

### 阶段 M1 · 可观测、备份与演练

| 任务 | 落地方式 | 验收 |
|---|---|---|
| 备份 | 每日 `pg_dump` + `mongodump` + `redis BGSAVE`，落对象存储，保留 7 天 / 月备 30 天 | 从备份恢复到临时库，数据校验一致 |
| 日志 | `json-file` 轮转（M0 已配）或 Loki + Promtail | 可检索近 7 天请求日志 |
| 指标 | Prometheus 抓 `/health` + cAdvisor + node_exporter，Grafana 建板 | 请求量/延迟/5xx/容器 CPU 内存/EMQX 连接数可见 |
| 告警 | 服务 down、DB 连接失败、证书到期（<14 天）、磁盘 >80%、备份失败 | 故障注入后 5 分钟内收到通知 |
| 回滚演练 | 记录 `IMAGE_TAG` 变更流程：改 tag → `docker compose up -d` → 验证 | 10 分钟内回滚到上一 SHA 并恢复服务 |
| 真实结果接入 | `device_link.rs::build_result()` 调 Looma jobfair 接口 | 真机显示真实签到结果而非固定示例 |

---

### 阶段 M2 · 扩容与规范化

| 任务 | 说明 |
|---|---|
| DB / MQTT 托管 | PG → 托管 RDS，Redis → 托管，EMQX → 集群/托管，容器只留无状态三服务 |
| 服务多副本 | 去掉 `container_name`，用 `deploy.replicas` + Caddy `lb_policy round_robin` |
| 方案 B 域名 | 切 `auth./device./ai.` 三子域 443，同步改 ImartOS 覆盖输入为三基址，保留 A 端口过渡 |
| 蓝绿 / 滚动发布 | 按 SHA 分批切流，配合 M1 告警自动回滚 |
| 单节点故障演练 |  kill 任一服务容器，验证自愈与可用性 |

---

## 5. 风险与回滚

| 风险 | 概率 | 影响 | 缓解 / 回滚 |
|---|---|---|---|
| 8101-8103 非标端口被企业网络拦 | 中 | 手机连不上 | 客户端运行时覆盖可临时切 443 标准入口；M2 切方案 B |
| GHCR 在 106 拉取慢/超时 | 中 | 发布失败 | 镜像同步到阿里云 ACR，改 `image:` 前缀 |
| 迁移双源未对齐导致索引差异 | 高 | 查询语义不一致 | M0-1 先收敛唯一真源，`sqlx migrate base` 登记基线后再上线 |
| `SMS_MOCK=true` 误带进生产 | 中 | 任意手机号可登录 | `.env.prod` 显式 `SMS_MOCK=false` + 上线验收第 4 项核查 |
| EMQX TLS 终止层混淆 | 中 | 设备连不上 8883 | M0 明确定用 Nginx `stream{}` 透传，Caddy 只管 HTTP |
| 数据库容器损坏 | 低 | 数据丢失 | M1 每日备份 + 恢复演练；M2 迁托管 |

**通用回滚**：`IMAGE_TAG=<上一 SHA> docker compose -f docker-compose.prod.yml up -d`；schema 回滚需先执行对应的 `sqlx migrate revert`（严禁只回滚镜像不回滚不兼容迁移）。

---

## 6. 责任分工与评审检查表

| 角色 | M0 负责项 |
|---|---|
| 后端 | M0-1 全部代码阻断项、迁移真源收敛、migrate 服务 |
| DevOps / 运维 | M0-2 CI 镜像、M0-3 生产机编排/Caddy/防火墙/`.env.prod`、DNS 与证书 |
| 客户端（ImartOS） | 覆盖值填 `https://api.yedall.com:8101`、出包验证、`CLOUD_HOSTS` 口径确认 |
| 固件 / 设备 | device-link 真机回归（§M0 验收第 8 项） |
| 测试 / 验收 | 执行 M0 验收清单 9 项并留存日志 |

### 评审会上要确认的 5 个问题

1. **D1**：M0 确认走方案 A（8101/8102/8103 三 TLS 端口）？
2. **D2**：生产域名锁定 `api.yedall.com`，`api.szbolent.com` 归 106 looma-zervi？
3. **D3**：M0 数据库容器化 + 每日备份，M2 再迁托管？
4. **D4**：镜像仓库用 GHCR 还是直接 ACR？生产机是哪台（106 还是新机）？
5. **M0-1 三个阻断项**由谁修、何时合入 main？（auth 路由 404 不修则前端详情/控制页不可用）

---

*文档版本 v1.0 · 基于 YeDall3.0.1 / ImartOS / ai-passport-pilot 仓库现状实读编写*
