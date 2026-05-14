# Kasaya（鸿蒙 HAR）

**Kasaya** 是 YeDall 系鸿蒙客户端中的 **薄共享层**：把与产品线无关的 **鉴权会话 + Token 持久化 + 通用 HTTP 传输 + 鉴权 REST 封装** 从各 App 的 `entry` 中抽离，便于家居端、戒指端等多工程复用同一实现。

## 职责（应放入 Kasaya）

| 组件 | 职责 |
|------|------|
| **KasayaBootstrap** | `initKasaya()` 注入鉴权基地址与超时；可选 `onLoggedInChanged` 桥接到宿主 UI 状态（Kasaya **不**依赖 `AppStorage` / `@kit.ArkUI` 页面）。 |
| **TokenStorage** | Access / Refresh / userId / 过期时间（preferences）；键名与历史版本保持一致，避免升级丢会话。 |
| **AuthManager** | 冷启动恢复、登录写入、刷新队列、定时预刷新、登出；与 `iot-auth-service` 的 refresh/logout 路径对话。 |
| **ApiClient** | 任意 URL 请求：默认 Bearer、401 触发刷新并重试一次。 |
| **AuthApi** | 面向 `/api/auth/*` 的未登录或显式无 Token 调用（如 quick login）。 |

## 非职责（不要塞进 Kasaya）

- 业务领域 API（设备列表、AI 对话等）→ 留在各 App 的 `ApiService` / 领域模块。
- 页面、路由、`NavPathStack`、Toast → 留在 `entry` 的 `views/` / `pages/`。
- 环境矩阵（`DEVICE_BASE_URL` / `AI_BASE_URL` / AI 直连密钥等）→ 留在各 App 的 `Config.ets`；**仅**将其中与鉴权、超时相关的字段在启动时传入 `initKasaya()`。

## 宿主初始化（必须）

在 **`EntryAbility.onCreate`** 中、任何页面或 `restoreSession()` 之前调用：

```typescript
import { AbilityConstant, Want } from '@kit.AbilityKit';
import { AppStorage } from '@kit.ArkUI';
import { initKasaya } from 'kasaya';
import { Config } from '../common/Config';

// onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
initKasaya(
  { authBaseUrl: Config.AUTH_BASE_URL, requestTimeoutMs: Config.REQUEST_TIMEOUT },
  { onLoggedInChanged: (v) => { AppStorage.setOrCreate('isLoggedIn', v); } }
);
// }
```

未调用 `initKasaya` 时访问鉴权或 `ApiClient` 会抛出明确错误，避免静默连错环境。

## 依赖与工程

- 本 HAR 为 **Stage 模型** `har`，与 `entry` 并列于 `AppProject/build-profile.json5` 的 `modules` 中。
- `entry/oh-package.json5` 通过 `"kasaya": "file:../kasaya"` 引用。

## 命名说明

**Kasaya**（袈裟）取「多产品线共披一层」的隐喻；与 Rust 侧 **Zervi** 框架包无包含关系，避免把服务端 crate 与鸿蒙客户端混为一谈。
