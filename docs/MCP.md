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
