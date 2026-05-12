# MongoDB 初始化脚本

`mongo` 容器启动时会执行本目录下的 `.js` 脚本（按挂载顺序）。

| 文件 | 说明 |
|------|------|
| `001_init_yedall_logs.js` | 日志库等初始化 |

连接串示例见仓库根目录 `.env.example` 中的 `MONGO_URI`。
