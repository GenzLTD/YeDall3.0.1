# YeDall HarmonyOS — Ctrl4U 客户端 + IoT 管理

本目录存放 **YeDall 3.0 鸿蒙客户端**源码，包含 Ctrl4U 安全能力和 YeDall IoT 管理。

---

## Kasaya（跨产品线共享 HAR）

鉴权、Token 持久化、通用 HTTP 与 `/api/auth/*` 登录封装已抽到 **`AppProject/kasaya/`** 静态共享包，职责边界与宿主初始化见：

- [`AppProject/kasaya/README.md`](./AppProject/kasaya/README.md)

宿主必须在 **`EntryAbility.onCreate`** 中调用 `initKasaya()`（本仓库已实现）；未初始化时 Kasaya 会抛出明确错误。

---

## 功能清单

### YeDall IoT（Phase 1）

| 功能 | 实现位置 | 对齐 |
|------|----------|------|
| Token 恢复与自动跳转 | `pages/Index.ets` | Flutter `SplashPage` |
| quick 快速登录 | `views/LoginPage.ets` + `kasaya/AuthApi` | Flutter `LoginPage` |
| Tab 主壳 | `views/HomePage.ets` | Flutter `HomePage` |
| 环境配置 | `common/Config.ets` | Flutter `AppConfig` |
| 网络 / 鉴权基座 | `kasaya/`（`ApiClient`、`AuthManager`、`TokenStorage`、`AuthApi`） | Flutter `ApiClient` + `AuthManager` |

### Ctrl4U 安全（Device Security Kit）

| 功能 | 实现位置 |
|------|----------|
| APP 启动刷脸认证 | `views/Ctrl4UIndex.ets` → `doFaceAuth()` |
| APP 启动后确认安全地理位置 | `views/Ctrl4UIndex.ets` → `doSecureLocation()` |
| 用户手册 · 安全上网 | `views/UserManual.ets` → `checkUrl()` |
| 用户手册 · 防窥保护 | `views/UserManual.ets` → `initAntiPeep()` |

---

## 项目结构

```
yedall-harmonyos/
└── AppProject/
    ├── AppScope/app.json5
    ├── build-profile.json5.example   # 含 entry + kasaya 模块；复制为 build-profile.json5
    ├── kasaya/                       # HAR：鉴权 + Token + ApiClient + AuthApi
    │   ├── README.md
    │   └── src/main/ets/
    └── entry/src/main/
        ├── ets/
        │   ├── entryability/
        │   │   └── EntryAbility.ets      # onCreate → initKasaya
        │   ├── common/
        │   │   └── Config.ets            # 环境矩阵（注入 Kasaya 的 auth 基址与超时）
        │   ├── views/                    # 业务页面
        │   └── pages/
        │       └── Index.ets             # 启动恢复（YeDall）
        ├── module.json5
        └── resources/base/profile/
            └── main_pages.json
```

---

## 在 DevEco 中导入

1. 打开 **DevEco Studio**（需 NEXT Developer Beta1 及以上）
2. `File → Open` → 选择 `frontend/yedall-harmonyos/AppProject/`
3. 等待 Hvigor 同步完成；若依赖未解析，在 `AppProject/entry` 目录执行 **`ohpm install`**（`entry` 已声明 `"kasaya": "file:../kasaya"`）
4. SDK Version ≥ 5.1.0 (API 18)
5. 运行到真机

### 签名配置（仓库不包含本机 `build-profile.json5`）

`AppProject/build-profile.json5` 已加入根目录 `.gitignore`。首次克隆后请：

1. 将 `build-profile.json5.example` 复制为 `build-profile.json5`
2. **若你已有本机 `build-profile.json5`**：从 example 中合并 **`kasaya` 模块**条目到 `modules` 数组，否则无法编译 HAR
3. 在 DevEco 中按向导配置签名，或填入你本机合法的 `material` 字段

---

## 后端联调

与 `frontend/README.md` 一致：Auth :3001 | Device :3002 | AI :3003。

配置 `common/Config.ets` 中 `CURRENT_ENV` 切换环境；**鉴权基址**由 `EntryAbility` 在启动时写入 Kasaya（与 `Config.AUTH_BASE_URL` 一致）。

---

## 参考

- [三端共享约定](../SHARED_CONVENTIONS.md)
- [API 文档](../../docs/API.md)
- [仓库架构总览](../../docs/ARCHITECTURE.md)（含鸿蒙 Kasaya 说明）
