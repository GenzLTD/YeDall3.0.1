# YeDall 3.0 架构总览

## 版本演化

| 代际 | 内容 | 在本仓库中的位置 |
|------|------|-------------------|
| 1.x | Zervi Framework 基础库（common / config / middleware 等） | `vendor/zervi-framework-package/` 快照 + `backend/crates/zervi-*` 实现 |
| 2.0 | Looma 数据门控、业务服务形态 | **未收录**：规划路径原为 `infra/qiankun-gates/`（qiankun 微前端门控等），本仓库尚无该目录；仅有文档与架构叙述 |
| 3.0 | AI 原生：AI Brain、设备上下文、MCP、BluFi 等 | `backend/services/ai-brain-service`、`zervi-blufi-crypto` 等 |

## 3.0 运行时拓扑（Docker）

- **iot-auth-service** `:3001` — 用户与鉴权  
- **iot-device-service** `:3002` — 设备、影子、BluFi 配网解码  
- **ai-brain-service** `:3003` — DeepSeek 对话、MCP、场景相关 API  
- **postgres / redis / mongo / emqx** — 由 `infra/docker/docker-compose.yml` 编排  

## 代码分层

```
backend/
├── crates/zervi-*     # 3.0 框架与领域库（可对比 vendor 中 1.x 包）
└── services/*         # 可部署微服务二进制
```

## 鸿蒙客户端：Kasaya 共享 HAR

YeDall 鸿蒙工程在 `frontend/yedall-harmonyos/AppProject/` 下将 **跨产品线复用** 的客户端能力收敛为 **`kasaya` HAR**（与 `entry` 并列于 `build-profile.json5` 的 `modules`）：

| 组件 | 职责 |
|------|------|
| **KasayaBootstrap** | `initKasaya()` 注入鉴权基址与 HTTP 超时；可选 `onLoggedInChanged` 将登录态同步到宿主（Kasaya 不依赖 `AppStorage`）。 |
| **TokenStorage** / **AuthManager** | Token 持久化与会话生命周期（对齐 Flutter `AuthManager` / secure storage 思路）。 |
| **ApiClient** | 任意 URL：Bearer 注入、401 刷新并重试。 |
| **AuthApi** | `iot-auth-service` 公共登录路径（如 quick login）。 |

**非职责**：设备域 / AI 域业务 API、页面与路由仍留在 `entry`。**Zervi** 命名继续用于 **Rust** `zervi-*` crate；**Kasaya** 仅指鸿蒙侧该 HAR，避免与后端框架包混称。

详细约定与初始化示例见 `frontend/yedall-harmonyos/AppProject/kasaya/README.md`。

## 与 U 盘框架包的关系

便携包中的 `examples/minimal-service` 等使用 **workspace 内 path** 引用 `crates/common`。3.0 仓库中 **不会** 把该 workspace 与主 `backend/Cargo.toml` 混编，避免双份 common；需要跑示例时：

```bash
cd vendor/zervi-framework-package
cargo build
cargo run -p minimal-service
```

更多使用说明见 `vendor/zervi-framework-package/docs/USER_GUIDE.md`。
