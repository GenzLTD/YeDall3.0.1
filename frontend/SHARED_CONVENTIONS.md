# YeDall 前端三端共享约定

> 所有平台（Flutter / 微信小程序 / HarmonyOS）必须遵守本文档定义的一致性规则。
> 如有变更，需同步更新本文件和三端代码。

---

## 1. Token 策略

| 参数 | 值 | 说明 |
|------|-----|------|
| Access Token 有效期 | 2 小时（7200s） | 由 `iot-auth-service` `jwt_expiration` 控制 |
| Refresh Token 有效期 | 7 天 | 由 `jwt_refresh_expiration` 控制 |
| 提前刷新窗口 | 过期前 5 分钟（300000ms） | 三端 `startRefreshTimer()` 中一致 |
| 401 重试次数 | 1 次 | 401 → refresh → 重试原请求，失败则跳登录 |
| 并发刷新 | 排队等待 | 多个 401 只触发一次 refresh，其余排队 |

### 存储字段

| 字段 | Key | 存储方式 |
|------|-----|---------|
| Access Token | `yedall_access_token` | Flutter: `flutter_secure_storage` / Mini: `wx.setStorageSync` / HarmonyOS: `preferences` |
| Refresh Token | `yedall_refresh_token` | 同上 |
| User ID | `yedall_user_id` | 同上 |
| Token 过期时间 | `yedall_token_expiry` (Unix ms) | 同上 |

---

## 2. 页面路由命名

三端路由必须保持相同语义和跳转逻辑。

| 路由 | Flutter | 小程序 | HarmonyOS | 说明 |
|------|---------|--------|-----------|------|
| 启动恢复 | `/` → `SplashPage` | `pages/index/index` | `pages/Index` | `restoreSession()` → Home 或 Login |
| 登录 | `/login` → `LoginPage` | `pages/login/login` | `pages/LoginPage` | quick 登录 + 手机验证码（Phase 2） |
| 首页 | `/home` → `HomePage` | tabBar → `pages/devices/devices` | `pages/HomePage` | Tab 主壳（设备/AI/我的） |
| 我的 | HomePage 的 Tab 2 | `pages/profile/profile` | HomePage 的 Tab 2 | 用户信息 + 登出 |
| 设备列表 | Phase 2 | `pages/devices/devices` | Phase 2 | `GET /api/devices/` |
| AI 对话 | Phase 3 | `pages/ai/ai` | Phase 3 | `POST /api/ai/chat/stream` |

### 路由守卫

- **未登录** → 除 Login 页外，所有页面必须跳转到 Login
- **已登录访问 Login** → 跳转到 Home
- **登出** → 清除存储 → 跳转到 Login

---

## 3. API 端点映射

| 域 | 方法 | 路径 | 鉴权 | 用途 |
|----|------|------|------|------|
| Auth | POST | `/api/auth/login` | ❌（需 `X-Skip-Auth`） | quick / phone 登录 |
| Auth | POST | `/api/auth/sms` | ❌ | 发送验证码 |
| Auth | POST | `/api/auth/refresh` | ❌ | 刷新 Token（body: `refresh_token`） |
| Auth | POST | `/api/auth/logout` | ✅ | 登出 |
| Auth | GET | `/api/user/info` | ✅ | 用户信息 |
| Device | GET | `/api/devices/` | ✅ | 设备列表 |
| Device | GET | `/api/devices/{id}/detail` | ✅ | 设备详情 |
| Device | POST | `/api/devices/{id}/control` | ✅ | 设备控制 |
| Device Shadow | GET | `/api/devices/{id}/shadow` | ✅ | 读影子（Device Service :3002） |
| Device Shadow | PUT | `/api/devices/{id}/shadow/desired` | ✅ | 写期望状态 |
| AI | POST | `/api/ai/chat/stream` | ✅ | SSE 流式对话 |
| AI | GET | `/api/ai/device/{id}/describe` | ✅ | 设备语义描述 |
| AI | POST | `/api/ai/scene/execute` | ✅ | 执行场景 |

### 鉴权标记

- 需要鉴权的请求：自动注入 `Authorization: Bearer <access_token>`
- 不需要鉴权的请求：在 HTTP 层设置 `X-Skip-Auth: true`（不发送到后端，仅客户端标记）

---

## 4. 错误结构

与 `iot-auth-service` 响应格式对齐：

```json
{
  "code": 200,
  "message": "ok",
  "success": true,
  "data": { ... }
}
```

| 字段 | 类型 | 说明 |
|------|------|------|
| `code` | int | HTTP 状态码或业务码 |
| `message` | string | 错误描述 |
| `success` | bool | 是否成功 |
| `data` | object/null | 业务数据 |

### 登录响应（camelCase）

```json
{
  "code": 200,
  "success": true,
  "data": {
    "token": "eyJ...",
    "refreshToken": "eyJ...",
    "expiresIn": 7200,
    "userId": "uuid",
    "userInfo": { "id": "...", "nickname": "..." }
  }
}
```

---

## 5. 环境切换

| 环境 | 标识 | Auth | Device | AI |
|------|------|------|--------|-----|
| dev | `dev` | `http://127.0.0.1:3001` | `http://127.0.0.1:3002` | `http://127.0.0.1:3003` |
| staging | `staging` | `http://192.168.1.10:3001` | `http://192.168.1.10:3002` | `http://192.168.1.10:3003` |
| prod | `prod` | `https://api.yedall.com` | `https://api.yedall.com` | `https://api.yedall.com` |

- Flutter: `--dart-define=YE_DALL_ENV=staging`
- 小程序: `config.js` 中手动切换 `ENV_MODE` 或构建时注入
- 鸿蒙: `Config.ets` 中手动切换 `CURRENT_ENV`

---

## 6. 跨端文件对照表

| 功能 | Flutter | 小程序 | HarmonyOS |
|------|---------|--------|-----------|
| 环境配置 | `lib/app_config.dart` | `utils/config.js` | `common/Config.ets` |
| Token 存储 | `lib/core/secure_storage.dart` | `utils/storage.js` | `kasaya`：`TokenStorage`（HAR，见 `AppProject/kasaya/README.md`） |
| Token 生命周期 | `lib/core/auth_manager.dart` | `utils/auth.js` | `kasaya`：`AuthManager` |
| HTTP 客户端 | `lib/core/api_client.dart` | `utils/api.js` | `kasaya`：`ApiClient` |
| 响应模型 | `models/api_response.dart` | `utils/models/api-response.js` | `models/ApiResponse.ets` |
| 登录响应 DTO | `models/login_response.dart` | `utils/models/login-response.js` | `models/LoginResponse.ets` |
| 用户模型 | `models/user.dart` | `utils/models/user-info.js` | `models/UserInfo.ets` |
| 组织模型 | `models/org_info.dart` | `utils/models/org-info.js` | `models/OrgInfo.ets` |
| 设备模型 | `models/device.dart` | `utils/models/device.js` | `models/DeviceInfo.ets` |
| 认证服务 | `services/auth_service.dart` | `pages/login/login.js` | `views/LoginPage.ets` + `kasaya`：`AuthApi` |
| 状态管理 | `providers/auth_provider.dart` | `utils/auth.js` (模块级) | `kasaya`：`AuthManager`（模块级） |
| 路由守卫 | `router/app_router.dart` | `app.js` + `app.json` | `EntryAbility.onCreate`（`initKasaya`）→ `pages/Index.ets` |

---

## 7. 更新记录

| 日期 | 变更 | 影响端 |
|------|------|--------|
| 2026-05-10 | 初始版本，三端 Phase 1 鉴权对齐 | Flutter / 小程序 / 鸿蒙 |
| 2026-05-10 | 三端补齐 5 个核心 DTO（ApiResponse / LoginResponse / UserInfo / OrgInfo / Device） | Flutter / 小程序 / 鸿蒙 |
| 2026-05-12 | 鸿蒙鉴权与 HTTP 基座抽至 **`kasaya` HAR**；`EntryAbility` 注入 `initKasaya`；三端对照表路径更新 | HarmonyOS |
