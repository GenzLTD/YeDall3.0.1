# YeDall HarmonyOS — Ctrl4U 客户端 + IoT 管理

本目录存放 **YeDall 3.0 鸿蒙客户端**源码，包含 Ctrl4U 安全能力和 YeDall IoT 管理。

---

## 功能清单

### YeDall IoT（Phase 1）

| 功能 | 实现位置 | 对齐 |
|------|----------|------|
| Token 恢复与自动跳转 | `pages/Index.ets` | Flutter `SplashPage` |
| quick 快速登录 | `pages/LoginPage.ets` | Flutter `LoginPage` |
| Tab 主壳 | `pages/HomePage.ets` | Flutter `HomePage` |
| 环境配置 | `common/Config.ets` | Flutter `AppConfig` |
| 网络客户端 | `common/ApiClient.ets` | Flutter `ApiClient` |
| Token 生命周期 | `common/AuthManager.ets` | Flutter `AuthManager` |

### Ctrl4U 安全（Device Security Kit）

| 功能 | 实现位置 |
|------|----------|
| APP 启动刷脸认证 | `pages/Ctrl4UIndex.ets` → `doFaceAuth()` |
| APP 启动后确认安全地理位置 | `pages/Ctrl4UIndex.ets` → `doSecureLocation()` |
| 用户手册 · 安全上网 | `pages/UserManual.ets` → `checkUrl()` |
| 用户手册 · 防窥保护 | `pages/UserManual.ets` → `initAntiPeep()` |

---

## 项目结构

```
yedall-harmonyos/
└── AppProject/
    ├── AppScope/app.json5
    └── entry/src/main/
        ├── ets/
        │   ├── entryability/
        │   │   └── EntryAbility.ets      # 入口
        │   ├── common/
        │   │   ├── Config.ets            # 环境配置
        │   │   ├── ApiClient.ets         # HTTP 客户端
        │   │   ├── AuthManager.ets       # Token 生命周期
        │   │   └── TokenStorage.ets       # 持久化存储
        │   └── pages/
        │       ├── Index.ets             # 启动恢复（YeDall）
        │       ├── LoginPage.ets          # 登录页
        │       ├── HomePage.ets           # Tab 主壳
        │       ├── Ctrl4UIndex.ets        # Ctrl4U 安全控制台
        │       └── UserManual.ets         # 用户手册
        ├── module.json5
        └── resources/base/profile/
            └── main_pages.json            # 路由注册
```

---

## 在 DevEco 中导入

1. 打开 **DevEco Studio**（需 NEXT Developer Beta1 及以上）
2. `File → Open` → 选择 `frontend/yedall-harmonyos/AppProject/`
3. 等待 Hvigor 同步完成
4. SDK Version ≥ 5.1.0 (API 18)
5. 运行到真机

### 签名配置（仓库不包含本机 `build-profile.json5`）

`AppProject/build-profile.json5` 已加入根目录 `.gitignore`（避免提交本机 `~/.ohos` 路径与加密口令）。首次克隆后请：

1. 将 `build-profile.json5.example` 复制为 `build-profile.json5`
2. 在 DevEco 中按向导配置签名，或填入你本机合法的 `material` 字段

---

## 后端联调

与 `frontend/README.md` 一致：Auth :3001 | Device :3002 | AI :3003。

配置 `common/Config.ets` 中 `CURRENT_ENV` 切换环境。

---

## 参考

- [三端共享约定](../SHARED_CONVENTIONS.md)
- [API 文档](../../docs/API.md)
