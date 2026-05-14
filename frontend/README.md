# YeDall 3.0 前端

| 子项目 | 路径 | Phase 1 状态 |
|--------|------|-------------|
| Flutter | `yedall-flutter/` | ✅ 鉴权完成（quick login / Token 生命周期 / 路由守卫） |
| 微信小程序 | `yedall-miniprogram/` | ✅ 鉴权完成（与 Flutter 完全对齐） |
| HarmonyOS | `yedall-harmonyos/` | ✅ 鉴权完成 + Ctrl4U 安全模块保留 |
| HarmonyOS 备份 | `yedall-harmonyos-ctrl4u/` | 冻结快照，仅供对照 |

> **三端统一规范见 [SHARED_CONVENTIONS.md](./SHARED_CONVENTIONS.md)**（Token 策略 / API 映射 / 环境切换 / 页面路由 / 错误结构）。

---

## 后端地址（本地默认）

- Auth：`http://127.0.0.1:3001`
- Device：`http://127.0.0.1:3002`
- AI Brain：`http://127.0.0.1:3003`

环境切换：`dev`（127.0.0.1）→ `staging`（局域网 IP）→ `prod`（HTTPS 域名）。
各端配置文件位置见 [SHARED_CONVENTIONS.md](./SHARED_CONVENTIONS.md) §跨端文件对照表。

---

## 环境变量（仓库级）

参见项目根目录 `.env.example`。Flutter 可使用：

```bash
flutter run --dart-define=YE_DALL_ENV=staging \
  --dart-define=AUTH_BASE_URL=http://192.168.1.10:3001 \
  --dart-define=DEVICE_BASE_URL=http://192.168.1.10:3002 \
  --dart-define=AI_BASE_URL=http://192.168.1.10:3003
```

REST 约定见 `docs/API.md`；联调与 Postman 见 `embed-dev-kit/`。

---

## 当前缺口（vs 后端 3.0）

### ✅ 已对齐（Phase 1）
- 三端鉴权模型：quick login / Token 持久化 / 过期前 5min 自动刷新 / 401 → refresh → 重试
- 三端路由结构：Splash → Login → Home（Tab 主壳），完全一致
- 三端 HTTP 客户端：统一 Bearer 注入 + 401 拦截
- HarmonyOS **`kasaya` HAR**（`AppProject/kasaya/`）：`TokenStorage` / `AuthManager` / `ApiClient` / `AuthApi`；环境矩阵仍在 `entry/common/Config.ets`（见 [`yedall-harmonyos/AppProject/kasaya/README.md`](./yedall-harmonyos/AppProject/kasaya/README.md)）
- Android 网络安全策略已配置
- 小程序 `api.js` 升级为统一客户端

### ❌ 待补齐（Phase 2-4）
- **设备域**：列表、详情、控制、影子（三端均无）
- **AI 对话**：SSE 流式、设备语义、场景（三端均无）
- **工程化**：CI、组件库、主题系统（三端均无）
- **小程序正式环境**：HTTPS + 合法域名
- **小程序 tabBar 图标**：`images/` 目录下需添加 6 个图标文件
