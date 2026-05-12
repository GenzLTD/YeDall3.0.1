# YeDall 3.0 规范与约定（简版）

> 根目录 `README.md` 引用的规范文档；细节随实现迭代。

## 1. 服务约定

- HTTP API 使用 `zervi-common` 的 `ApiResponse` / `AppError` 形态（各服务可包装本地 `error` 模块）。  
- 配置：服务级 `config` 模块 + 环境变量，与 `infra/docker/docker-compose.yml` 中名称对齐。  
- 健康检查：各服务提供 `GET /health`，供 Docker `healthcheck` 使用。  

## 2. 与 1.x 框架包对照

- 1.x 便携包路径：`vendor/zervi-framework-package/`。  
- 3.0 实现路径：`backend/crates/zervi-*`。  
- 命名对照示例：`common` → `zervi-common`（概念一致， crate 名带前缀）。  

## 3. 安全与密钥

- 生产环境必须替换 JWT、BluFi 默认 key/iv、数据库口令等；勿将生产密钥提交仓库。  

## 4. 延伸阅读

- 架构总览：[`docs/ARCHITECTURE.md`](./docs/ARCHITECTURE.md)  
- REST API：[`docs/API.md`](./docs/API.md)  
- MCP：[`docs/MCP.md`](./docs/MCP.md)  
- BluFi：[`docs/BLUFI.md`](./docs/BLUFI.md)  
- 环境变量模板：[`.env.example`](./.env.example)  
- 框架 U 盘使用说明：[`vendor/zervi-framework-package/docs/USER_GUIDE.md`](./vendor/zervi-framework-package/docs/USER_GUIDE.md)  
