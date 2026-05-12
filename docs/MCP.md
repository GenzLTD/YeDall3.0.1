# AI Brain — MCP 风格 HTTP 接口

YeDall 3.0 在 **ai-brain-service** 上暴露与 MCP 工具调用对齐的 HTTP 端点，便于 DeepSeek-TUI、自建 Agent 等通过统一入口编排设备能力。

## 端点

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `http://localhost:3003/api/mcp/tools/list` | 列出可用工具名称与参数 schema（JSON） |
| POST | `http://localhost:3003/api/mcp/call` | 按工具名调用，body 为 JSON（字段见 handler） |

## 通用约定

- **Content-Type**: `application/json`
- **鉴权**：当前骨架以开发为主；生产应在网关或本服务增加 Token / mTLS
- **下游**：部分工具会 HTTP 调用 **iot-device-service**（Docker 内主机名为 `iot-device-service:3002`）

## 示例

```bash
curl -s http://localhost:3003/api/mcp/tools/list | jq .

curl -s -X POST http://localhost:3003/api/mcp/call \
  -H "Content-Type: application/json" \
  -d '{"tool":"<tool_name>","arguments":{}}' | jq .
```

具体 `tool` 名称与 `arguments` 以运行时 `list_tools` 返回为准；实现代码：`backend/services/ai-brain-service/src/handlers/mcp.rs`。

## Looma 治理工具（`zervi-looma`）

下列工具由框架 crate **`zervi-looma`** 提供 schema 与实现，经同一 MCP 端点暴露：

| 工具名 | 作用 |
|--------|------|
| `looma_canonical_field_describe` | 按嵌入的 Wukong Layer0 共识 schema 描述字段隐私分级与别名 |
| `looma_cross_border_evaluate` | 基于隐私分级与源/目标区域（CN/EU/SG）给出**启发式**跨境流 verdict（非法律意见） |
| `looma_governance_context` | 返回可注入 LLM system 的治理摘要（`format`: `text` \| `json`） |

**请求头**：`ai-brain-service` 全局中间件会解析可选的 `X-Data-Region`，写入 Axum Extension `LoomaRequestContext`，供后续 handler 扩展门控逻辑使用。

**元数据制品**：Layer0 JSON 嵌入在 `backend/crates/zervi-looma/assets/layer0_identity.json`；重离线扫描与元数据库盘点仍由 **Wukong 管线工具** 产出新版 JSON 后替换该文件或通过 `CanonicalRegistry::parse` 加载外部制品。
