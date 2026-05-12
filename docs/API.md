# YeDall 3.0 REST API 速查

默认本地端口：**Auth 3001** | **Device 3002** | **AI Brain 3003**。JSON 请求需 `Content-Type: application/json`。生产环境务必 HTTPS + 网关统一鉴权。

---

## iot-auth-service (`http://localhost:3001`)

前缀：`/api`。需登录的路由在 Header 携带 JWT：`Authorization: Bearer <access_token>`。

### 健康

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/health` | 返回 `OK` |

### 认证 `/api/auth`

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/auth/sms` | 发送短信验证码 |
| POST | `/auth/register` | 注册 |
| POST | `/auth/login` | 登录 |
| POST | `/auth/logout` | 退出（可选 body：`token` / `refreshToken` 黑名单） |
| POST | `/auth/refresh` | 刷新 Token |

### 用户 `/api/user`（需 JWT）

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/user/info` | 当前用户信息 |
| PUT | `/user/update` | 更新资料 |
| POST | `/user/avatar` | 上传头像 |

### 组织 `/api/orgs`（需 JWT）

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/orgs/` | 我的组织列表 |
| GET | `/orgs/detail` | 组织详情 |
| POST | `/orgs/create` | 创建组织 |
| GET | `/orgs/members` | 成员列表 |
| POST | `/orgs/addMember` | 添加成员 |
| POST | `/orgs/removeMember` | 移除成员 |
| POST | `/orgs/updateRole` | 更新成员角色 |
| POST | `/orgs/leave` | 离开组织 |
| PUT | `/orgs/{orgId}` | 更新组织 |
| DELETE | `/orgs/{orgId}` | 删除组织 |
| DELETE | `/orgs/{orgId}/exit` | 退出组织 |

### 设备 `/api/devices`（需 JWT）

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/devices/` | 设备列表 |
| POST | `/devices/add` | 添加设备 |
| POST | `/devices/provision` | 配网相关 |
| PUT | `/devices/{deviceId}` | 更新设备 |
| DELETE | `/devices/{deviceId}` | 删除设备 |
| GET | `/devices/{deviceId}/detail` | 详情 |
| POST | `/devices/{deviceId}/control` | 控制 |
| GET | `/devices/{deviceId}/status` | 状态 |
| GET | `/devices/{deviceId}/logs` | 日志 |
| GET | `/devices/{deviceId}/firmware` | 固件信息 |
| POST | `/devices/{deviceId}/firmware/upgrade` | OTA 升级 |
| GET | `/devices/{deviceId}/share` | 分享信息 |
| POST | `/devices/{deviceId}/share` | 分享给用户 |

### 消息 `/api/messages`（需 JWT）

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/messages/` | 消息列表 |
| PUT | `/messages/read-all` | 全部已读 |
| GET | `/messages/unread-count` | 未读数 |
| DELETE | `/messages/{messageId}` | 删除 |
| GET | `/messages/{messageId}/detail` | 详情 |
| PUT | `/messages/{messageId}/read` | 已读 |
| POST | `/messages/{messageId}/handle` | 处理申请类消息 |

---

## iot-device-service (`http://localhost:3002`)

设备影子与 BluFi 解码；与 Auth 侧的「业务设备 API」互补（直连硬件影子时用本服务）。

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/health` | 健康检查 |
| GET | `/api/devices` | 列表（当前实现见 handler） |
| GET | `/api/devices/:id` | 设备详情 |
| POST | `/api/devices/:id/control` | 控制 |
| POST | `/api/devices/:id/provision/decode` | BluFi 帧 Base64 解码 |
| GET | `/api/devices/:id/shadow` | 读影子 |
| PUT | `/api/devices/:id/shadow/desired` | 期望状态 |
| PUT | `/api/devices/:id/shadow/reported` | 上报状态 |

环境变量要点：`REDIS_URL`、`EMQX_URL`；BluFi 默认密钥见 `.env.example` 与 `iot-device-service` 配置。

---

## ai-brain-service (`http://localhost:3003`)

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/health` | 健康检查 |
| POST | `/api/ai/chat` | 非流式对话 |
| POST | `/api/ai/chat/stream` | SSE 流式 |
| GET | `/api/ai/device/:id/describe` | 设备语义描述 |
| GET | `/api/ai/devices/snapshot` | 设备快照（Query：`org_id` 等见实现） |
| POST | `/api/ai/scene/generate` | 生成场景 |
| POST | `/api/ai/scene/execute` | 执行场景 |
| GET | `/api/ai/scene/execution/:scene_id` | 执行状态 |
| GET | `/api/ai/scene/executions` | 最近执行 |
| GET | `/api/mcp/tools/list` | MCP 工具列表 |
| POST | `/api/mcp/call` | MCP 工具调用 |
| GET | `/api/ai/conversation/:session_id` | 会话（占位/实现以代码为准） |

请求/响应体字段以各 handler 内 `models` 为准；AI 对话需配置 `DEEPSEEK_API_KEY`。

---

## 错误格式

各服务可能略有差异；Auth 常见为 JSON：`code`、`message`、`success`。AI Brain 见 `error.rs` 中 `ErrorResponse`。

---

## 相关文档

- [MCP 接口说明](./MCP.md)
- [BluFi 说明](./BLUFI.md)
- [架构总览](./ARCHITECTURE.md)
