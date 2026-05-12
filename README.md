# YeDall 3.0

> AI-Native IoT Platform — 智能物联网平台的 AI 原生升级

**版本**：3.0-draft | **状态**：架构设计阶段

---

## 愿景

YeDall 3.0 = Zervi Framework (1.0) + Looma 数据门控 (2.0) + **AI 原生能力 (3.0)**

让设备不再只是被动的被控对象，而是可以被 AI 理解、被 AI 编排的智能节点。

---

## 技术栈

| 层级 | 技术 |
|------|------|
| AI 推理 | DeepSeek V4 Flash/Pro，1M Token 上下文 |
| 后端语言 | Rust（Axum 0.7） |
| 微服务框架 | Zervi Framework 3.0 |
| 数据库 | PostgreSQL 16 / MongoDB 7 / Redis 7 |
| 消息总线 | EMQX 5.8 |
| 小程序 | 微信小程序（重构） |
| 移动端 | HarmonyOS ArkTS + Flutter（iOS/Android） |

---

## 核心新增服务

### AI Brain Service（端口 3003）
- DeepSeek V4 API 封装（chat / streaming / reasoning）
- 设备上下文管理器（Redis-backed，1M token 注入）
- 场景自动生成（ScenePlanner Agent）
- MCP 协议接口（供 DeepSeek-TUI 等工具编排设备）

### iot-device-service（端口 3002）
- BluFi 加密帧解密（`zervi-blufi-crypto` crate，已实现 AES-128-OFB）
- 设备影子状态同步
- OTA 固件升级管理

---

## 快速开始

```bash
# 环境变量模板（复制后按需填写）
cp .env.example .env
cp infra/docker/.env.example infra/docker/.env   # 若 compose 需要 DEEPSEEK_API_KEY

# 启动基础设施（需要 DeepSeek API Key；也可用 scripts/docker-up.sh）
export DEEPSEEK_API_KEY="your-key"
./scripts/docker-up.sh

# 健康冒烟（需映射端口可用）
./scripts/smoke-stack.sh

# 仅本地跑单个服务（可选）
cd backend && cargo run -p ai-brain-service

# 访问
curl http://localhost:3003/health
curl http://localhost:3003/api/mcp/tools/list
```

开发工具链：VS Code 见 `.vscode/`；Rust 格式化见仓库根 `rustfmt.toml`、`backend/clippy.toml`。API 说明见 [`docs/API.md`](./docs/API.md)。

---

## 项目结构

```
yedall3/
├── SPEC.md                        ← 架构设计规范（本文档的详细版）
├── README.md                      ← 本文件
├── backend/
│   ├── Cargo.toml                ← Workspace 配置
│   ├── crates/
│   │   ├── zervi-common/         ← 通用类型（ApiResponse/Error）
│   │   ├── zervi-config/         ← 配置加载
│   │   ├── zervi-middleware/     ← 中间件（CORS/Logger/JWT）
│   │   ├── zervi-service-auth/   ← 服务间认证
│   │   ├── zervi-template/       ← 服务启动模板
│   │   ├── zervi-ai-client/      ← DeepSeek API 封装（Rust SDK）
│   │   ├── zervi-mcp/            ← MCP 协议实现
│   │   ├── zervi-looma/          ← Looma 数据门控语义（隐私分级、跨境策略、Layer0 注册表、MCP 钩子）
│   │   ├── zervi-device-context/ ← 设备上下文缓存
│   │   └── zervi-blufi-crypto/   ← BluFi AES-128-OFB 加解密 ✅ 已实现
│   └── services/
│       ├── iot-auth-service/     ← 认证服务（继承 2.0）
│       ├── iot-device-service/   ← 设备服务（重构）
│       └── ai-brain-service/      ← AI 推理中枢 ✅ 已实现骨架
├── frontend/
│   ├── yedall-miniprogram/       ← 微信小程序（重构 + AI 面板）
│   ├── yedall-harmonyos-ctrl4u/   ← HarmonyOS App（继承 Ctrl4U）
│   └── yedall-flutter/            ← Flutter 跨平台 App（待启动）
├── infra/
│   ├── docker/docker-compose.yml  ← 基础设施编排
│   ├── postgres/init/             ← 数据库初始化
│   └── （暂无）qiankun-gates/      ← Looma 数据门控规划路径，**源码尚未纳入本仓库**
├── vendor/
│   ├── README.md                  ← 说明 U 盘/离线框架快照用途
│   └── zervi-framework-package/   ← Zervi 1.x 便携包（examples + 旧 crate 布局）
├── scripts/
│   ├── docker-up.sh               ← 启动 docker compose（含 --build 参数透传）
│   └── cargo-check-all.sh         ← workspace cargo check
├── tests/
│   └── README.md                  ← 集成测试规划占位
└── docs/
    ├── ARCHITECTURE.md            ← 系统架构与版本演化
    ├── API.md                     ← REST 接口速查
    ├── MCP.md                     ← AI Brain MCP HTTP 说明
    └── BLUFI.md                   ← BluFi 配置与解密说明
```

**数据门控（Looma / qiankun-gates）**：根 `README` 与 `docs/ARCHITECTURE.md` 中的「2.0 数据门控」指 YeDall 2.x 产品线能力；对应的 **`infra/qiankun-gates/` 目录与前端微前端门控源码当前未放入本仓库**。你在树上只会看到 `infra/docker`、`infra/postgres`、`infra/mongo` 等；若需要门控实现，需在独立仓库迁入或由后续迭代补录。

**1.x 框架包与 3.0 关系**：U 盘中的 `zervi-framework-package` 已同步到 `vendor/zervi-framework-package/`；使用说明见其中 `docs/USER_GUIDE.md`。主业务仍以 `backend/crates/zervi-*` 为准。便携包与当前 Axum 等版本可能不完全一致，以阅读、对照为主；可运行示例以该包内 `Cargo.lock` 与说明为准。

---

## 设计决策

### 为什么选 DeepSeek V4 而不是 GPT-4 / Claude？
- 成本：DeepSeek V4 价格仅为 GPT-4 的 1/10
- 上下文：1M token 窗口，一次性载入整个设备库
- 中文：中文编程场景 DeepSeek 表现优异
- 生态：DeepSeek-TUI 可与平台 MCP 接口无缝集成

### 为什么继续用 Rust 而不是 Go / Python？
- 继承 Zervi Framework 的 Rust 技术栈
- AES-128-OFB 加密解密性能关键路径需要高性能
- Tokio async runtime 与 Axum 生态成熟

---

## Open Questions

- [ ] Flutter vs React Native（iOS/Android 统一框架）
- [ ] AI Brain 部署形式（独立服务 vs 内嵌模块）
- [ ] 星闪设备支持周期
- [ ] DeepSeek-TUI 与 WorkBuddy 的分工边界

---

*查看详细架构规范： [`SPEC.md`](./SPEC.md)*
