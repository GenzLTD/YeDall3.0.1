# 上游 Qiankun 门控索引（本机路径）

**根目录**：`C:\Users\HUAWEI\DataGripProjects\Qiankun`

**易混说明（U 盘等备份介质）**：若存在名为 `Qiankun.zip` 的压缩包且内容为微前端主应用 / `sub-apps` / 大量 `node_modules`，那是 **qiankun 微前端工程**，与上表 DataGrip 里的 **数据库门控 SQL** 不是同一套仓库；门控脚本仍在 Windows 路径下的 DataGrip 工程（或自行挑选 `gate_*.sql` 考入本仓库）。本仓库 YeDall 门控以 `yedall/gate_*.sql` 与 `infra/postgres/init/001_schema.sql` 为准。

| 类别 | 代表文件 | 连接（DataGrip 数据源） | 与 YeDall 关系 |
|------|-----------|-------------------------|----------------|
| 流程说明 | `docs/DATABASE_GATE_WORKFLOW.md` | — | 五步门控顺序，可直接借鉴到 YeDall README/联调规范 |
| 交底 | `docs/DATABASE_OPTIMIZATION_HANDOVER.md` | — | 优化/verify/monitor 总览 |
| PG 认证门控 | `gate_02_auth_flow_verify_pg.sql` | `looma_db@5433` 或 `zervigo_mvp@5432` | 表名为 `zervigo_*`，**不等于** YeDall `users`/`revoked_tokens`；仅作 **多库 PG 门控写法** 参考 |
| MySQL 门控 | `gate_01_frontend_contract.sql`、`gate_02_auth_flow_verify.sql`、`gate_03_*.sql` | `zervi_*@3306` | 接入 Zervi Java 栈或复用其库时再从上游改编 |
| 巡检 | `monitor_05_health_check.sql` | MySQL + PG 分段 | 全栈运维阶段纳入 |

**不要**将 Qiankun 整个 `.idea/` 或含凭据的 `dataSources.local.xml` 提交进 YeDall；仅保留本索引 + 经审查的 SQL 副本。
