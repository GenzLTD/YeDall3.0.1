# YeDall 3.0.1 — 发展规划与开发路径

> 编制日期：2026-05-11 | 基于当前仓库实际代码状态复核审计（见附录 C）

---

## 一、项目当前进度总览

### 1.1 整体健康度

| 维度 | 完成度 | 状态 |
|------|--------|------|
| 后端核心服务 | **92%** | 三大服务可编排运行；MQTT 上行仍未写入 Redis 影子；AI 对话 JWT/租户仍部分硬编码 |
| 后端框架库（crates） | **98%** | **10** 个 crate 已纳入 workspace（非 9 个）；代码完整，持续迭代中 |
| 前端 Phase 1（鉴权） | **100%** | 三端（Flutter / 小程序 / HarmonyOS）登录与导航骨架对齐 |
| 前端 Phase 2（设备域） | **约 50%** | 三端均已实现设备列表 / 详情主线；**小程序与鸿蒙控制接口路径与后端不一致**（`/command` vs `/control`）；BluFi 配网仍为占位；小程序 **tabBar 引用图标文件缺失** |
| 前端 Phase 3（AI 域） | **约 25%** | 鸿蒙具备 SSE 客户端并对齐 `/api/ai/chat/stream`，但 **SSE JSON 字段与后端当前 `type`/`text` 载荷不一致**；小程序 AI 页调用 `/api/chat` 等与 ai-brain 路由不符；Flutter 主页仍为「AI 对话页开发中」占位 |
| 基础设施（Docker） | **90%** | `infra/docker/docker-compose.yml` 含 EMQX / PG / Redis / 微服务等；设备→影子自动化仍缺一层业务接线 |
| 数据门控（Looma） | **约 15%** | `infra/qiankun-gates/` 含 **SQL 与文档**；仓库另有 `Wukong/Qiankun` 大树非 YeDall 主线；生产级门控纳管仍不完整 |
| CI/CD + 测试 | **约 8%** | 仓库根目录 **无** `.github/workflows`；`tests/smoke-stack.bats` + `iot-auth-service/tests/` + `zervi-blufi-crypto` 单元测试等零散存在 |

### 1.2 代码量统计（复核）

下列为 **2026-05-11** 在仓库内 `wc -l` / `find` 近似统计（不含 `node_modules`、不含鸿蒙 `build/` 缓存）。

| 模块 | 行数（约） | 文件数（约） |
|------|------------|--------------|
| 后端 crates（10 个） | ~4,270 | 39 |
| 后端 services（3 个） | ~7,890 | 54 |
| 前端 Flutter（`lib/`） | ~3,290 | 21 |
| 前端 小程序（js/wxml/wxss/json） | ~3,640 | 44 |
| 前端 HarmonyOS（`entry/src/main/ets`，不含 build） | ~4,890 | 30 |
| **合计（上表五项）** | **~24,000** | **~188** |

> 说明：若计入 `Wukong/`、`vendor/` 等附属目录，总行数会更高；上表聚焦 YeDall 三端 + 后端主线。

---

## 二、当前阶段判定

```
YeDall 3.0.1 当前处于：Phase 2 设备域「部分落地」，后端 P0 接线仍未收口

  [Phase 0] 架构设计      ✅ 已完成（SPEC.md / ARCHITECTURE.md）
  [Phase 1] 核心骨架      ✅ 已完成（后端全服务 + 前端三端鉴权）
  [Phase 2] 设备管理域    🔄 进行中（列表/详情已有；MQTT 影子、配网、接口对齐待完成）
  [Phase 3] AI 智能域     🔄 局部（后端 SSE + MCP 场景规划；前端协议与路由不一致）
  [Phase 4] 工程化        ⬜ 待规划（CI/CD / 测试 / 主题）
  [Phase 5] 生产就绪      ⬜ 待规划（部署 / 监控 / 安全加固）
```

---

## 三、已知缺口与风险（按严重程度排列）

### P0 — 阻塞性缺陷

| # | 问题 | 位置 | 影响 |
|---|------|------|------|
| 1 | **AI Brain 仍使用硬编码租户 / 未从 JWT 解析用户** | `ai-brain-service/src/handlers/ai.rs`（`anonymous`、`default-org`）；`handlers/mcp.rs`（`default-org` 兜底） | 无真实多租户隔离；与 `iot-auth-service` JWT 未闭环 |
| 2 | **设备 MQTT 上行 → Redis 影子仍未接线** | `iot-device-service/src/main.rs` 中 `run_mqtt_event_loop` **仅 debug 日志**；影子更新仍以 REST（`shadow.rs`）为主 | 设备状态无法随上行自动同步 |
| 3 | **小程序 / 鸿蒙设备控制路径与后端不一致** | 小程序 `pages/device-detail/detail.js`、鸿蒙 `ApiService.ets` 使用 `POST .../api/devices/:id/command`；后端路由为 **`/api/devices/:id/control`**（见 `iot-device-service/src/main.rs`） | 控制指令必然 404，端到端演示断裂 |

### P1 — 重要缺口

| # | 问题 | 位置 | 影响 |
|---|------|------|------|
| 4 | AI 对话会话历史未存储 | `ai-brain-service/src/handlers/ai.rs` `get_conversation`（TODO：Redis） | 多轮对话无服务端上下文 |
| 5 | **HTTP「生成场景」仍为占位结构** | `handlers/ai.rs` `generate_scene`：固定 `GeneratedScene` 外壳，`actions` 为空，解释字段塞入原始模型回复 | REST 场景生成不可用；与 **`scene_planner.rs` + MCP `yedall_scene_generate`** 的真推理路径不一致 |
| 6 | **前端 AI 协议不一致** | 小程序 `pages/ai/ai.js`（`/api/chat` 等）；鸿蒙 `SseClient.ets` 解析 `token` 字段而后端 SSE 发 **`text`** | 联调失败或仅能依赖 DeepSeek 直连模式 |
| 7 | BLE 网关 / 配网 | 三端多为「开发中」Toast；`services/mqtt.rs` 具备扩展点但 **未被 `main.rs` 使用** | 戒指等 BLE 场景仍阻塞 |
| 8 | 小程序 tabBar 图标缺失 | `app.json` 引用 `images/tab_*.png`，**`images/` 目录当前为空** | 开发者工具报错 / 图标不显示 |

### P2 — 质量与体验

| # | 问题 | 位置 |
|---|------|------|
| 9 | 无仓库级 CI/CD | 根目录无 GitHub Actions |
| 10 | 无统一组件库 / 主题系统 | 前端 |
| 11 | 集成测试极少 | `tests/` 以 smoke 为主 |
| 12 | EMQX 认证 / ACL 模板未结构化纳入 `infra/` | 运维模板缺口 |
| 13 | Looma 与 qiankun 主线边界不清 | `infra/qiankun-gates` vs `Wukong/Qiankun` |

---

## 四、发展路径规划

### 总体路线图

```
         现在                       Q2 2026                  Q3 2026                    Q4 2026
           |                          |                        |                          |
    ┌──────┴──────┐            ┌──────┴──────┐          ┌──────┴──────┐            ┌──────┴──────┐
    │ Phase 2     │   ────►    │ Phase 3     │  ────►   │ Phase 4     │  ────►    │ Phase 5     │
    │ 设备管理域  │            │ AI 智能域   │          │ 工程化      │           │ 生产就绪    │
    │ (收口 P0)   │            │ (协议对齐)  │          │ (4-6 周)    │           │ (持续)      │
    └─────────────┘            └─────────────┘          └─────────────┘           └─────────────┘
```

---

### Phase 2：设备管理域（进行中 — 优先收口 P0）

**目标**：打通「用户 → 前端 → 后端 → MQTT → 设备」全链路，修复当前 **路径错误** 与 **影子自动同步**。

#### 2.1 后端补齐（优先级最高）

| 子任务 | 描述 | 预计工作量 |
|--------|------|-----------|
| **AI Brain JWT / org 解析** | 摘除 `handlers/ai.rs` 中 `anonymous` / `default-org` 临时代码，验证 `Authorization` 与 `iot-auth-service` | 1–2 天 |
| **MQTT 上行 → 影子** | 在 `iot-device-service` 将 `run_mqtt_event_loop` 订阅主题（可与现有 `yedall/{org}/+/state` 约定对齐）并调用 `ShadowService::update_reported` | 2–3 天 |
| **BLE / 网关主题** | 统一使用 `MqttService` 或合并两套 MQTT 循环，避免重复与死代码 | 1–2 天 |
| **设备服务集成测试** | BluFi 解密 → 影子同步 → MQTT 下发 | 2–3 天 |

#### 2.2 小程序端（并行）

| 子任务 | 描述 | 预计工作量 |
|--------|------|-----------|
| **修正控制 API** | `detail.js`：`/command` → **`/control`**，body 对齐后端 | 0.5 天 |
| tabBar 图标 | 补齐 `images/tab_*.png`（当前引用 6 个文件） | 0.5 天 |
| 设备列表 / 详情 | 已有基础实现；补强错误态与下拉刷新验收 | 1 天 |
| 设备配网流程 | BluFi 引导仍为占位 | 2–3 天 |

#### 2.3 Flutter 端

| 子任务 | 描述 | 预计工作量 |
|--------|------|-----------|
| 列表 / 详情 | 已对接 **`/control`**；继续打磨影子展示与空态 | 1–2 天 |
| 配网页 | BLE 扫描占位 | 2–3 天 |

#### 2.4 HarmonyOS 端

| 子任务 | 描述 | 预计工作量 |
|--------|------|-----------|
| **修正控制 API** | `ApiService.ets`：`/command` → **`/control`** | 0.5 天 |
| 列表 / 详情 | 已有页面；联调后端修复后回归 | 1 天 |
| 配网页 | 占位与 BluFi | 2–3 天 |

---

### Phase 3：AI 智能域（协议对齐后加速）

**目标**：统一 **REST/SSE JSON 形状**，使三端可共用 ai-brain。

#### 3.1 后端补齐

| 子任务 | 描述 | 预计工作量 |
|--------|------|-----------|
| **会话历史 Redis** | 实现 `get_conversation` 与 chat 写入 | 1–2 天 |
| **HTTP 场景生成** | `generate_scene` 复用 `ScenePlanner` 或解析 DeepSeek JSON，消除双路径 | 2–3 天 |
| **设备语义增强** | `device_context.rs`：能力标签、状态推断（已有 `infer_capabilities` 可扩展） | 2–3 天 |
| **SSE 载荷约定** | 与鸿蒙 / 小程序解析字段统一（`token` vs `text`） | 1 天 |

#### 3.2 三端前端 AI 域开发

| 子任务 | 小程序 | Flutter | HarmonyOS | 备注 |
|--------|--------|---------|-----------|------|
| 对齐后端路由 | 改用 `/api/ai/chat`、`/api/ai/chat/stream` | 新增 AI 页 + 路由 | 已调用 `/api/ai/chat/stream`，需对齐 payload | 当前三端不一致 |
| SSE / 流式 | 替换 `wx.request` 假流式 | `http`/`dio` 流式或原生插件 | 解析逻辑与后端对齐 | |

---

### Phase 4：工程化与质量（Phase 3 后启动 | 预计 4–6 周）

| 子任务 | 描述 |
|--------|------|
| **CI/CD** | GitHub Actions：`cargo test`、Flutter、`miniprogram-ci` |
| **组件库 / 主题** | Design Token 三端对齐 |
| **集成测试** | 扩充 `tests/` |
| **EMQX 安全模板** | ACL / TLS |
| **文档** | 部署与运维 |

---

### Phase 5：生产就绪（持续迭代）

| 子任务 | 描述 |
|--------|------|
| **生产部署** | K8s / Compose |
| **监控告警** | Prometheus / Grafana |
| **安全加固** | 限流、mTLS、密钥轮换 |
| **Looma 纳管** | 明确 `qiankun-gates` 与 `Wukong/Qiankun` 边界 |
| **合规隐私** | 审计日志、导出 |

---

## 五、三端协同开发策略

### 推荐开发顺序

```
Week 1: 后端 MQTT→影子 + 修正小程序/鸿蒙 /control + AI JWT
Week 2: 小程序 tabBar 资源 + SSE/REST 协议对照表；鸿蒙 SSE 字段对齐
Week 3–4: Flutter AI 页 + 配网优先级排序（WiFi 优先）
────────────────────────────────────────────────────
后续: Phase 4 CI 与集成测试填充
```

**策略原则**：

1. **后端先行**：MQTT 影子与 AI JWT 不收口，前端联调会反复返工。  
2. **接口契约先行**：已为 Flutter 验证的 `/control` 应作为唯一真理来源。  
3. **小程序先行**：迭代快，但需修正路径与真实 SSE。  
4. **Phase 结束前三端联调 + 契约测试**。

---

## 六、关键技术决策建议

| 议题 | 建议 | 理由 |
|------|------|------|
| Flutter vs RN？ | **继续 Flutter** | Phase 1/2 已有 Riverpod + GoRouter |
| AI Brain 部署 | **独立服务** | 与设备域解耦 |
| 星闪设备 | **MQTT 中转优先** | 连接层 crate 已预留适配器 |
| DeepSeek-TUI vs WorkBuddy | **WorkBuddy 主轴** | MCP 工具已在 ai-brain 落地 |
| 组件库 | **各端原生 + Token** | 与现有代码一致 |

---

## 七、风险评估

| 风险 | 概率 | 影响 | 缓解措施 |
|------|------|------|----------|
| 三端协议长期分裂 | 中 | 高 | 新增 `docs/API.md` 契约单测或 OpenAPI 校验 |
| DeepSeek API 限流 | 中 | 中 | Mock / 直连降级 |
| BLE 联调困难 | 高 | 中 | WiFi 设备先行闭环 |
| 小程序审核 | 低 | 低 | 测试号与域名白名单 |
| BluFi 兼容性 | 中 | 中 | 已有 `zervi-blufi-crypto` 单元测试 |

---

## 八、立即行动清单（本周）

| 优先级 | 行动项 | 预计时间 |
|--------|--------|----------|
| 🔴 P0 | **小程序 + 鸿蒙**：设备控制 URL 改为 `/api/devices/:id/control`，请求体与 Flutter 一致 | 0.5 天 |
| 🔴 P0 | **iot-device-service**：MQTT Publish 解析 → `ShadowService::update_reported`（含 topic 约定文档） | 2 天 |
| 🔴 P0 | **ai-brain-service**：`handlers/ai.rs` 接入 JWT / 真实 `org_id` | 1 天 |
| 🟡 P1 | **SSE 协议对齐**：后端 `chat_stream` 与 `SseClient.ets` / 小程序统一字段 | 1 天 |
| 🟡 P1 | 小程序 **tabBar** `images/tab_*.png` 补齐 | 0.5 天 |
| 🟢 P2 | 根目录增加 **最小 GitHub Action**（`cargo check` 任一服务） | 0.5 天 |

---

## 附录 A：后端 TODO 清单（代码层面）

| 文件 | TODO / 现状 | 优先级 |
|------|-------------|--------|
| `ai-brain-service/src/handlers/ai.rs` | `anonymous`、`default-org`；`get_conversation` 空列表；`generate_scene` 占位 | P0–P1 |
| `ai-brain-service/src/handlers/mcp.rs` | `org_id` 工具参数缺失时默认 `default-org` | P1 |
| `ai-brain-service/src/services/scene_planner.rs` | **已实现 DeepSeek JSON 场景生成**（供 MCP 等调用）；与 HTTP handler 未统一 | — |
| `ai-brain-service/src/services/device_context.rs` | Redis 设备上下文读写已实现；**会话不在此文件** | — |
| `iot-device-service/src/main.rs` | MQTT loop 未写影子 | P0 |
| `iot-device-service/src/services/mqtt.rs` | Handler trait + `subscribe_device_state`；**主入口未接线** | P1 |
| `iot-device-service/src/services/shadow.rs` | Redis 影子 CRUD 完整 | — |

## 附录 B：前端 TODO 清单（Phase 2–4）

| 端 | Phase | TODO | 优先级 |
|----|-------|------|--------|
| Mini | 2 | **修正 `/control`**；配网；tabBar 图标 | P0 / P1 |
| Mini | 3 | 对齐 `/api/ai/chat`、`/api/ai/chat/stream`；真 SSE | P1 |
| Flutter | 2 | 配网；主页 AI Tab 实装 | P1 |
| Flutter | 3 | AI 对话页 + SSE | P1 |
| HarmonyOS | 2 | **修正 `/control`** | P0 |
| HarmonyOS | 3 | SSE JSON 与后端对齐 | P1 |
| 全体 | 4 | CI、组件库 | P2 |

## 附录 C：本次复核说明（2026-05-11）

本轮由开发者在本地克隆的 YeDall 3.0.1 仓库内完成，方法包括：

1. **静态阅读**：`ai-brain-service/src/main.rs`、`handlers/ai.rs`、`services/scene_planner.rs`、`services/device_context.rs`；`iot-device-service/src/main.rs`、`services/mqtt.rs`、`services/shadow.rs`。  
2. **前端目录与关键页**：小程序 `pages/devices/`、`pages/device-detail/`、`pages/ai/`、`app.json`、`images/`；Flutter `lib/router/app_router.dart`、`pages/home/home_page.dart`、`services/device_service.dart`；HarmonyOS `pages/DeviceListPage.ets`、`AiChatContent.ets`、`services/SseClient.ets`、`ApiService.ets`、`common/Config.ets`。  
3. **工程与规模**：`backend/Cargo.toml` workspace 成员；`wc -l` / `find` 统计 crates、三服务、`frontend/` 下三端；`infra/docker/docker-compose.yml`；根目录 **无** `.github`；`tests/` 与 `iot-auth-service/tests/`。  
4. **交叉验证**：对比设备控制路径 `command` vs `control`；对比 SSE payload 与客户端解析字段。

---

*本文档在 WorkBuddy 2026-05-10 版本基础上，经 2026-05-11 代码复核修订。随项目推进持续更新。*
