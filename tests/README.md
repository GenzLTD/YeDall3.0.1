# Tests

## 快速冒烟（推荐）

Docker 栈启动且端口映射到本机后：

```bash
./scripts/smoke-stack.sh
# 或指定主机（真机的同局域网网关）
./scripts/smoke-stack.sh 192.168.1.10
```

期望三个服务均返回 **HTTP 200**（Auth 为纯文本 `OK`，Device/AI 为 JSON）。

## Bats（可选）

安装 [bats-core](https://github.com/bats-core/bats-core) 后：

```bash
bats tests/smoke-stack.bats
```

注意：`smoke-stack.bats` 内 Auth 断言为 `OK`；若 AI/Device 返回 JSON，可改为仅检查 `curl -sf` 退出码。

## 单元测试

- Rust：`cd backend && cargo test --workspace`
- Flutter：`cd frontend/yedall-flutter && flutter test`

## 后续

- 增加 API 契约测试（wiremock / httptest）  
- CI 中 `docker compose up` + `smoke-stack.sh`
