# Zervi Framework

> 🚀 Rust 微服务基础设施 - 适合 U 盘拷贝离线复用

## 特性

- **零外部依赖**: 所有代码本地化，不依赖内部 Git 仓库
- **模块化设计**: 按需引入，保持项目精简
- **生产级质量**: 基于 Zervi 平台实际生产验证

## 核心模块

| Crate | 说明 | 依赖级别 |
|-------|------|----------|
| `zervi-common` | 统一错误处理、API 响应、分页 | ⭐ 必选 |
| `zervi-config` | 统一配置加载 (.env + yaml) | ⭐ 必选 |
| `zervi-service-auth` | 服务间 JWT 认证 | ⭐ 推荐 |
| `zervi-middleware` | 通用中间件 (CORS, Logger, RateLimit) | 可选 |
| `zervi-template` | 服务启动模板 | 推荐 |

## 快速开始

### 1. 拷贝到本地

```bash
# 方式一：直接拷贝整个 zervi-framework 目录
cp -r /path/to/zervi-framework /your/project/

# 方式二：只拷贝需要的 crates
cp -r zervi-framework/crates/common /your/project/
cp -r zervi-framework/crates/config /your/project/
```

### 2. 添加到你的项目

```toml
# Cargo.toml
[workspace]
members = [
    "common",      # 拷贝的 zervi-common
    "config",      # 拷贝的 zervi-config
    "your-service",
]

[dependencies]
common = { path = "common" }
config = { path = "config" }
```

### 3. 使用示例

```rust
use common::{AppError, Result, ApiResponse};
use config::AppConfig;

#[tokio::main]
async fn main() -> Result<()> {
    let config = AppConfig::load()?;
    // 你的服务代码...
    Ok(())
}
```

## 目录结构

```
zervi-framework/
├── Cargo.toml                    # Workspace 配置
├── crates/                       # 核心库
│   ├── common/                   # 通用类型 (错误、响应)
│   ├── config/                   # 配置加载
│   ├── service-auth/             # 服务间认证
│   ├── middleware/               # 中间件
│   └── template/                 # 服务模板
├── examples/                     # 示例项目
│   ├── minimal-service/          # 最小服务示例
│   ├── web-api/                  # Web API 示例
│   └── microservice/             # 微服务示例
└── docs/                         # 文档
```

## 示例项目

### Minimal Service (推荐新手)

```bash
cd examples/minimal-service
cargo run
# 访问 http://localhost:8080/health
```

### Web API

```bash
cd examples/web-api
cp .env.example .env
cargo run
# 访问 http://localhost:8080/api/users
```

### Microservice

展示如何用 `zervi-service-auth` 调用其他 Python 服务

```bash
cd examples/microservice
cargo run
```

## 在新项目中使用

### 方式一：作为 Workspace 成员

```toml
# 新项目的 Cargo.toml
[workspace]
members = ["vendor/zervi-framework/crates/common"]

[dependencies]
common = { path = "vendor/zervi-framework/crates/common" }
```

### 方式二：复制代码

将需要的 crate 目录复制到你的项目中，然后调整 `Cargo.toml` 的 `path`。

### 方式三：发布到私有 Registry (推荐团队)

```bash
# 打包
cargo package --manifest-path crates/common/Cargo.toml

# 拷贝 .crate 文件到目标机器
# 然后
cargo install --path vendor/zervi-framework/crates/common
```

## 版本说明

- `v0.1.x`: 初始版本，基于 Zervi 平台抽取
- 适用于 Rust 1.70+

## License

MIT
