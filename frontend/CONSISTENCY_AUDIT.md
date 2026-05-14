# YeDall 前端一致性审计报告

> 审计日期：2026-05-10 | 版本：Phase 1 修复后

---

## 三端现状对照（修复后）

| 维度 | Flutter | MiniProgram | HarmonyOS |
|------|---------|-------------|-----------|
| 入口流程 | ✅ Splash → Login → Home | ✅ Splash → Login → Home | ✅ Splash → Login → Home |
| 鉴权模型 | ✅ quick login + Token 生命周期 | ✅ quick login + Token 生命周期 | ✅ quick login + Token 生命周期 |
| Token 存储 | ✅ flutter_secure_storage | ✅ wx.setStorageSync | ✅ @ohos.data.preferences |
| API 客户端 | ✅ 统一 ApiClient（Bearer + 401重试） | ✅ 统一 api.js（Bearer + 401重试） | ✅ `kasaya`：`ApiClient`（HAR） |
| 响应模型 | ✅ ApiResponse\<T\> + 5 DTO | ✅ ApiResponse + 5 DTO | ✅ ApiResponse\<T\> + 5 DTO |
| 用户模型 | ✅ User + UserInfo | ✅ User + UserInfo | ✅ UserInfo |
| 组织模型 | ✅ OrgInfo | ✅ OrgInfo | ✅ OrgInfo |
| 设备模型 | ✅ DeviceInfo | ✅ DeviceInfo | ✅ DeviceInfo |
| 环境切换 | ✅ dev/staging/prod | ✅ dev/staging/prod | ✅ dev/staging/prod |
| 路由守卫 | ✅ GoRouter auth guard | ✅ app.js + 页面跳转守卫 | ✅ EntryAbility + SplashPage 守卫 |
| 页面结构 | ✅ splash/login/home/profile | ✅ index/login/devices/ai/profile | ✅ Index/LoginPage/HomePage/Ctrl4UIndex/UserManual |
| 设备域 | 占位（Phase 2） | 占位（Phase 2） | 占位（Phase 2） |
| AI 域 | 占位（Phase 3） | 占位（Phase 3） | 占位（Phase 3） |
| 定位 | YeDall IoT 管理 | YeDall IoT 管理 | YeDall IoT 管理 + Ctrl4U 安全 |
| Tab 导航 | ✅ 设备/AI/我的 | ✅ 设备/AI/我的（原生 tabBar） | ✅ 设备/AI/我的（自定义 Tab） |
| 401 并发刷新 | ✅ 排队等待 | ✅ 排队等待 | ✅ 排队等待 |
| 5min 提前刷新 | ✅ Timer | ✅ setTimeout | ✅ setTimeout |

---

## 核心缺口 — 修复前后对比

### 缺口 ①：小程序鉴权链路

| | 修复前 | 修复后 |
|------|--------|--------|
| 入口 | `pages/index` 直接展示 health check 按钮 | `pages/index` → `restoreSession()` → Home 或 Login |
| 登录 | ❌ 不存在 | `pages/login/login.js` quick 登录 |
| Token | ❌ 不存在 | `utils/storage.js` + `utils/auth.js` 完整生命周期 |
| 路由 | ❌ 单页面 app.json | `app.json` tabBar（设备/AI/我的）+ splash/login 非 tab 页 |
| 守卫 | ❌ 无 | `app.js` onLaunch 自动恢复，未登录跳 login |

**变更文件**：

```
utils/config.js    [改] envMode dev/staging/prod
utils/storage.js   [新] Token 持久化
utils/auth.js      [新] Token 生命周期（对齐 auth_manager.dart）
utils/api.js       [改] Bearer 注入 + 401 retry（对齐 api_client.dart）
app.js             [改] onLaunch → restoreSession()
app.json           [改] tabBar + 页面注册
pages/index/       [改] 改为 splash
pages/login/       [新] 4 文件（JS/WXML/WXSS/JSON）
pages/devices/     [新] 4 文件（Phase 2 占位）
pages/ai/          [新] 4 文件（Phase 3 占位）
pages/profile/     [新] 4 文件（含登出）
```

### 缺口 ②：小程序 api.js 鉴权注入

**修复前**：
```javascript
function request(url, options = {}) {
  wx.request({ url, header: { 'Content-Type': 'application/json' } })
  // ❌ 无 Bearer，无 401 处理
}
```

**修复后**：
```javascript
function request(url, options = {}) {
  // ✅ 自动注入 Authorization: Bearer <token>
  // ✅ X-Skip-Auth 跳过鉴权
  // ✅ 401 → auth.refreshAccessToken() → 重试 1 次
  // ✅ 刷新失败 → wx.reLaunch('/pages/login/login')
}
```

### 缺口 ③：鸿蒙接入 YeDall 业务线

| | 修复前 | 修复后 |
|------|--------|--------|
| Config.ets | ❌ 不存在（README 提及但未创建） | ✅ `common/Config.ets`（Base URL + envMode） |
| 网络模块 | ❌ 无 | ✅ `kasaya/ApiClient.ets`（`@kit.NetworkKit` + Bearer + 401） |
| Token 管理 | ❌ 无 | ✅ `kasaya`：`AuthManager` + `TokenStorage` |
| 登录流程 | ❌ 无 | ✅ `views/LoginPage.ets` + `kasaya/AuthApi`（quick 登录） |
| 入口页 | ❌ 硬刷脸，无法跳过 | ✅ `pages/Index.ets`（SplashPage Token 恢复） |
| 主壳 | ❌ 无 | ✅ `pages/HomePage.ets`（Tab 设备/AI/我的 + Ctrl4U 入口） |
| Ctrl4U 安全 | ✅ 存在但与 YeDall 混合 | ✅ 隔离到 `pages/Ctrl4UIndex.ets`，从 HomePage 的「我的」Tab 进入 |

**变更文件**：

```
common/Config.ets              [新] 环境配置（仅宿主；鉴权基址注入 Kasaya）
kasaya/*                      [新] HAR：ApiClient / AuthManager / TokenStorage / AuthApi
pages/Index.ets               [改] Ctrl4U → SplashPage
views/LoginPage.ets           [新] 登录页
views/HomePage.ets            [新] Tab 主壳
views/Ctrl4UIndex.ets         [移] 原 Index.ets 保留安全功能
entryability/EntryAbility.ets [改] onCreate → initKasaya + 加载 Splash
main_pages.json               [改] 路由注册
```

---

## 提升总览

```
维度                        修复前达标率      修复后达标率
───────────────────────────────────────────────────
入口流程一致                 1/3 (33%)        3/3 (100%) ✅
鉴权模型一致                 1/3 (33%)        3/3 (100%) ✅
Token 存储                   1/3 (33%)        3/3 (100%) ✅
API 客户端（Bearer + 401）   1/3 (33%)        3/3 (100%) ✅
环境切换                     1/3 (33%)        3/3 (100%) ✅
路由守卫                     1/3 (33%)        3/3 (100%) ✅
Tab 导航                     1/3 (33%)        3/3 (100%) ✅
401 并发刷新                 1/3 (33%)        3/3 (100%) ✅
5min 提前刷新定时器          1/3 (33%)        3/3 (100%) ✅
响应模型统一                 1/3 (33%)        3/3 (100%) ✅ 三端 models/ DTO 已对齐 openapi.rs
───────────────────────────────────────────────────
综合                         10/30 → 30/30（33% → 100%）
```

### 剩余待对齐项

| 项目 | 优先级 | 备注 |
|------|--------|------|
| 小程序 tabBar 图标 | P2 | `images/` 目录需 6 个 PNG |
| 小程序正式域名 | P2 | 生产环境需 HTTPS + 合法域名 |
| 设备域（Phase 2） | P0 | 三端同步开发 |
| AI 域（Phase 3） | P1 | 三端同步开发 |
| CI / 组件库 / 主题 | P3 | 工程化补齐 |
