# YeDall 3.0 — 嵌入式开发联调套件

本目录为**嵌入式开发工程师**提供一键启动 YeDall 3.0 后端系统所需的一切。

---

## 快速开始（5 分钟跑起来）

### 前置条件

| 工具 | 版本要求 | 说明 |
|---|---|---|
| Docker | ≥ 24.0 | 容器运行时 |
| Docker Compose | ≥ 2.20 | 多服务编排 |
| curl | 任意 | 健康检查用 |

### 启动步骤

```bash
# 1. 进入项目根目录
cd /path/to/yedall3

# 2. 复制环境变量模板（按需修改）
cp embed-dev-kit/.env.example infra/docker/.env

# 3. 一键启动所有服务
cd infra/docker
docker compose up -d

# 4. 等待服务就绪（约 30-60 秒）
../../embed-dev-kit/scripts/health-check.sh

# 5. 看到所有 ✅ 后即可开始联调
```

也可在仓库根目录执行：`embed-dev-kit/scripts/setup.sh`（会在 `infra/docker/.env` 不存在时从模板创建）。

下文命令中的相对路径（如 `infra/docker`、`embed-dev-kit/scripts`）均以**仓库根目录**为当前工作目录。

启动成功后，各服务地址：

| 服务 | 地址 | 说明 |
|---|---|---|
| EMQX Dashboard | http://localhost:18083 | 默认账号见下文「EMQX Dashboard」 |
| Auth Service | http://localhost:3001 | 登录/注册/JWT 签发 |
| Device Service | http://localhost:3002 | 设备 CRUD + 控制 + 影子 |
| AI Brain Service | http://localhost:3003 | AI 推理（需配置 DeepSeek Key）|
| PostgreSQL | localhost:5432 | 主数据库 |
| Redis | localhost:6379 | 缓存 / 会话 |
| MongoDB | localhost:27017 | 日志 / 消息 |

联调就绪自检：`embed-dev-kit/scripts/health-check.sh` 会探测上表中 **EMQX（Dashboard HTTP）、Auth/Device/AI 的 `/health`、Postgres/Redis/Mongo 端口** 共 7 项；全部通过即可认为与本表一致。机器可读输出：`./embed-dev-kit/scripts/health-check.sh --json`。

---

## 物理设备与网关：MQTT Broker 地址（必读）

Docker Compose 把 EMQX 的 **1883** 映射到宿主机 `localhost:1883`。这对 **PC 上跑的客户端**（curl、Postman、本机 MQTT 调试工具）成立；**单片机 / 物理设备 / 另一台电脑上的网关** 不在 Docker 网络内，不能使用 compose 里的服务名 `emqx`，也不能用「运行 Docker 的那台机器」上的 `localhost`（那只会指向设备自己）。

| 场景 | Broker Host | Port | 说明 |
|---|---|---|---|
| 设备与后端**同一台 PC**（开发机） | `127.0.0.1` 或该 PC 的局域网 IP | `1883` | 若仅用 `127.0.0.1`，设备必须与运行 Docker 的主机是同一操作系统实例 |
| 设备通过**局域网**连开发机 | 运行 `docker compose` 的那台机器的 **局域网 IP**（如 `192.168.x.x`） | `1883` | 关闭或放行主机防火墙对 1883/tcp；确保设备与 PC 同网段或可路由 |

**自检建议**：在运行栈的 PC 上用 `nc -zv <本机局域网IP> 1883`（或局域网内另一台电脑对该 IP 探测）确认端口可达；设备侧再发起 MQTT 连接。

`embed-dev-kit/.env.example` 中的 `EMQX_URL=tcp://emqx:1883` 仅适用于 **compose 网络内的容器**（例如 `iot-device-service`），**不要**原样填进嵌入式固件。

---

## EMQX Dashboard（登录说明）

当前 `infra/docker/docker-compose.yml` 中的 **EMQX 服务未挂载** `infra/docker/.env` 里的 `EMQX_USERNAME` / `EMQX_PASSWORD` 去覆盖 Dashboard 口令；镜像默认一般为 **`admin` / `public`**（若团队改过镜像或挂载了 EMQX 配置，以实际为准）。`.env.example` 里这两项主要用于文档对齐或后续扩展，**修改 `infra/docker/.env` 并不会自动改变** 容器内 Dashboard 密码。

---

## 设备对接指南

### WiFi 设备（如 ESP32）

与 **`zervi-connection::WiFiConnectionAdapter`** 一致（后端经 HTTP 控制时下发到 MQTT）：

```
# 后端 → 设备：命令（设备应订阅）
Topic: devices/{device_id}/command
Payload: JSON，含 command_id / action / params / timestamp 等

# 设备 → 云端：状态上报（后端侧可订阅该主题；当前服务仅打日志，见下方说明）
Topic: devices/{device_id}/state
Payload: 自定义 JSON（建议包含必要工况字段）
```

> **注意**：历史上文档若写过 `.../reported`、`.../desired`、`.../response`，与当前 **Rust 实现不一致**，请以 **`command` / `state`** 为准。

**MQTT 连接参数**（默认）：
- **Broker 地址填法**见上文「物理设备与网关：MQTT Broker 地址（必读）」。
- `docker-compose` 里 **`iot-device-service` 未注入 `EMQX_*` 账号时**，设备侧客户端一般以**匿名**连 EMQX（取决于 EMQX 是否允许匿名）；生产请在 compose 或 EMQX 中配置设备认证与 ACL。
- **Dashboard 登录**见上文「EMQX Dashboard」；与设备 MQTT 凭证不是同一套，除非你在 EMQX 中自行对齐。

### BLE 设备（如智能戒指 / 传感器）

BLE 设备不直接连云端时，需经**网关**。后端 **`ConnectionType::BLE`** 仍会走 MQTT 适配层，但 **`gateways/...` 主题约定尚未在仓库内实现为独立路由**；当前可按 **与 WiFi 相同的 `devices/{id}/command` / `devices/{id}/state` 由网关代发代收**，或在网关内自行映射。

嵌入式工程师负责：BLE 设备 ↔ 网关 GATT；网关 ↔ EMQX 建议与 WiFi 小节保持一致并文档化实际 Payload。

### 星闪（StarFlash）设备

> ✅ 后端 `StarFlashConnectionAdapter` 已实现，基于 MQTT 中转模式。星闪设备通过 MQTT 网关接入 EMQX 后可立即联调。

```
# 后端下发命令
Topic: starflash/{device_id}/command (QoS 2, ExactlyOnce)
Payload: {"command_id": "...", "action": "set_relay", "params": {"ch1": true}, "timestamp": "..."}

# 设备上报状态
Topic: starflash/{device_id}/state
Payload: {"temp": 26.5, "relay_status": [true, false], "rssi": -45}

# Ping 检测
Topic: starflash/{device_id}/ping
```

**注意事项**：
- 星闪命令使用 QoS 2（ExactlyOnce），确保低时延场景下的可靠送达
- 星闪原生协议栈（< 20us 时延）尚未集成，当前 MQTT 引入额外网络开销
- MQTT 主题与 WiFi 设备（`devices/`）隔离，互不干扰

---

## 设备控制 API（后端 → 设备）

嵌入式工程师可通过 HTTP 接口测试设备控制流程：

```bash
# 1. 先获取 JWT（开发推荐「快速登录」，无需短信）
#    响应为统一 ApiResponse：token 在 JSON 的 data.token
curl -s -X POST http://localhost:3001/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"type":"quick"}'

# 手机号登录：先 POST /api/auth/sms 拿验证码（SMS_MOCK=true 时用 SMS_MOCK_CODE），再：
# curl ... -d '{"type":"phone","phone":"13800138000","code":"123456"}'

# 2. 控制设备（需替换 {token} 和 {device_id}）
curl -X POST http://localhost:3002/api/devices/{device_id}/control \
  -H "Authorization: Bearer {token}" \
  -H "Content-Type: application/json" \
  -d '{
    "action": "set_led",
    "params": {"on": true},
    "connection_type": "wifi"
  }'
```

---

## 环境变量说明（.env.example）

| 变量 | 默认值 | 说明 |
|---|---|---|
| `DEEPSEEK_API_KEY` | 空（Mock 模式） | 留空时 AI 服务以 Mock 模式运行 |
| `JWT_SECRET` | 见文件 | 生产环境务必更换 |
| `EMQX_USERNAME` / `EMQX_PASSWORD` | 见文件 | 文档/约定用；**当前 compose 未注入 EMQX 容器**，Dashboard 默认多为 `admin`/`public` |
| `EMQX_URL` | `tcp://emqx:1883` | **仅容器内服务可用**；物理设备请使用宿主机局域网 IP + `1883` |
| `POSTGRES_PASSWORD` | 见文件 | 数据库密码 |

---

## 常用脚本

```bash
# 健康检查（人类可读 / 一行 JSON）
./embed-dev-kit/scripts/health-check.sh
./embed-dev-kit/scripts/health-check.sh --json

# 查看所有服务日志
docker compose -f infra/docker/docker-compose.yml logs -f

# 只查看设备服务日志
docker compose -f infra/docker/docker-compose.yml logs -f iot-device-service

# 重启单个服务
docker compose -f infra/docker/docker-compose.yml restart iot-device-service

# 完全清理（⚠️ 会删除所有数据）
docker compose -f infra/docker/docker-compose.yml down -v
```

---

## 当前仓库能力与缺口（嵌入式联调）

| 项目 | 状态 |
|------|------|
| HTTP OpenAPI / Swagger UI | 有：`http://localhost:3002/api-docs`（及 `:3001` Auth） |
| Postman 集合 | 有：`postman/yedall3-api.postman_collection.json`（登录已对齐 `type: quick` + `data.token`） |
| WiFi MQTT 下发主题 | 与实现对齐：`devices/{id}/command`，上报侧约定 `devices/{id}/state` |
| 设备 MQTT **上行 → Redis 影子自动合并** | **未接线**：`iot-device-service` 中 MQTT event loop **仅 debug 日志**，影子更新仍需走 **REST**（如 `PUT .../shadow/reported`）或由后续迭代接入 |
| `docker-compose` → `iot-device-service` 的 EMQX 凭证 | **默认未传** `EMQX_USERNAME`/`PASSWORD`，一般为匿名连 broker；若 EMQX 关闭匿名需补环境变量 |
| BLE `gateways/...` 主题 | **无独立实现**；需网关自行映射或与 WiFi 相同 `devices/...` |
| EMQX 侧设备认证 / ACL 模板 | **未收入仓库**（需在 EMQX Dashboard 或运维模板中自行配置） |
| 静态 `openapi.json` 文件 | **未单独落盘**；运行时从上述 `/api-docs/openapi.json` 导出即可 |

---

## 问题排查

| 现象 | 可能原因 | 解决方案 |
|---|---|---|
| `health-check.sh` 报告服务不可用 | 服务仍在启动中 | 等待 1-2 分钟后再试；需要脚本/CI 解析时用 `./health-check.sh --json` |
| EMQX Dashboard 无法登录 | 非默认口令或配置被改过 | 先试默认 **`admin` / `public`**；若仍失败，查 EMQX 挂载配置或团队文档（改 `infra/docker/.env` 未必影响 Dashboard） |
| 设备 MQTT 连不上 / 超时 | 误用 `localhost`（设备与 PC 非同机）、防火墙、跨网段 | 按「物理设备与网关：MQTT Broker 地址」改用 PC 的局域网 IP；检查 1883/tcp 与路由 |
| 设备 MQTT 连接被拒绝 | 认证/ACL 限制 | 在 EMQX Dashboard 中检查认证与 ACL（匿名是否开启等） |
| `DEEPSEEK_API_KEY` 未设置导致 AI 服务异常 | 正常——开发环境使用 Mock 模式即可 | 无需处理，或填入真实 Key 启用 AI 功能 |

---

## 联系人

| 角色 | 联系人 | 说明 |
|---|---|---|
| 后端负责人 | Jason | 服务 API / 部署问题 |
| 嵌入式（WiFi） | — | ESP32 设备对接 |
| 嵌入式（BLE） | — | 智能戒指 / 传感器对接 |
| 嵌入式（星闪） | — | 星闪设备对接（待启动） |
