# Zervi Framework 使用指南

> 如何在 U 盘上携带并在其他项目中使用

---

## 目录

1. [目录结构](#目录结构)
2. [U 盘部署方式](#u盘部署方式)
3. [在新项目中使用](#在新项目中使用)
4. [模块说明](#模块说明)
5. [示例运行](#示例运行)

---

## 目录结构

```
zervi-framework/
├── Cargo.toml                    # Workspace 配置
├── README.md                     # 总览
│
├── crates/                      # 核心库（按需复制）
│   ├── common/                  # 通用类型（必选）
│   ├── config/                  # 配置加载（必选）
│   ├── service-auth/            # 服务间认证
│   ├── middleware/              # 中间件集合
│   └── template/               # 服务启动模板
│
├── examples/                   # 示例项目
│   ├── minimal-service/        # 最小服务（推荐入门）
│   ├── web-api/                # Web API 完整示例
│   └── microservice/           # 微服务调用示例
│
└── docs/
    └── USER_GUIDE.md           # 本文档
```

---

## U 盘部署方式

### 方式一：复制整个框架

```bash
# 将整个 zervi-framework 目录复制到 U 盘
cp -r /path/to/zervi-framework /Volumes/YourUSB/

# 或者打包
tar -czvf zervi-framework.tar.gz zervi-framework/
```

### 方式二：选择性复制

只复制你需要的模块：

```bash
# 基础项目：只需要 common + config
cp -r zervi-framework/crates/common /your/project/vendor/
cp -r zervi-framework/crates/config /your/project/vendor/

# Web 项目：加上 middleware
cp -r zervi-framework/crates/middleware /your/project/vendor/

# 微 服务项目：加上 service-auth
cp -r zervi-framework/crates/service-auth /your/project/vendor/
```

---

## 在新项目中使用

### Step 1: 复制框架到项目

```bash
# 复制整个框架或单个模块
cp -r /Volumes/YourUSB/zervi-framework/crates/common ./vendor/
cp -r /Volumes/YourUSB/zervi-framework/crates/config ./vendor/
```

### Step 2: 添加到 Cargo.toml

```toml
[workspace]
members = [
    "vendor/common",
    "vendor/config",
    "src",
]

[dependencies]
common = { path = "vendor/common" }
config = { path = "vendor/config" }
```

### Step 3: 使用示例

#### 错误处理

```rust
use common::{AppError, Result, ok};

fn get_user(id: &str) -> Result<User> {
    Err(AppError::NotFound(format!("User {} not found", id)))
}
```

#### 统一响应

```rust
use common::ApiResponse;

async fn get_user() -> ApiResponse<User> {
    ok!(user)
}
```

#### 配置加载

```rust
use config::AppConfig;

let config = AppConfig::load()?;
```

#### 服务间认证

```rust
use zervi_service_auth::generate_service_token;

let token = generate_service_token("my-service", "python-service", "shared-secret")?;
```

---

## 模块说明

### common - 通用类型

| 类型 | 说明 |
|------|------|
| `AppError` | 统一错误枚举 |
| `Result<T>` | 统一结果类型别名 |
| `ApiResponse<T>` | API 响应封装 |
| `PaginatedResponse<T>` | 分页响应 |

### config - 配置加载

支持 .env、环境变量、配置文件自动合并。

### service-auth - 服务间认证

用于 Rust 服务调用 Python 服务或其他微服务。

### middleware - 中间件

| 中间件 | 说明 |
|--------|------|
| `cors_layer()` | CORS 跨域支持 |
| `logging_layer()` | 请求日志 |
| `compression_layer()` | 响应压缩 |

### template - 服务模板

提供标准化的服务启动流程。

---

## 示例运行

### minimal-service

```bash
cd examples/minimal-service
cargo run

# 测试
curl http://localhost:8080/health
curl http://localhost:8080/api/hello
```

### web-api

```bash
cd examples/web-api
cargo run

# 测试 CRUD
curl http://localhost:8080/api/users
curl -X POST http://localhost:8080/api/users \
  -H "Content-Type: application/json" \
  -d '{"name": "Alice", "email": "alice@example.com"}'
```

### microservice

```bash
cd examples/microservice
cargo run
```

---

## 常见问题

### Q: 编译报错 "cannot find crate"

确保在 `Cargo.toml` 中正确配置了 `path` 依赖：

```toml
[dependencies]
common = { path = "vendor/common" }
```

### Q: 如何更新框架版本？

替换 `vendor/` 目录下的相应模块即可。

### Q: 是否需要 Internet 连接？

不需要。所有依赖都已本地化在 `Cargo.toml` 中定义，首次编译时会下载，后续可直接离线使用。

---

## 版本要求

- Rust 1.70+
- 推荐的 Rust 版本：1.75+

检查版本：
```bash
rustc --version
cargo --version
```
