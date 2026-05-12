# PostgreSQL 初始化脚本

Docker 首次创建数据卷时，`postgres` 容器会按文件名顺序执行本目录下脚本：

| 文件 | 说明 |
|------|------|
| `001_schema.sql` | 核心业务表结构 |
| `002_ai_schema.sql` | AI / 扩展相关表（若有） |

修改 schema 后：开发环境通常需 `docker compose down -v` 重建卷（**会清空数据**），或在迁移流程中使用专用 migration 工具。
