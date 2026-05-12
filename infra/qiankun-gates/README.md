# YeDall 数据库门控（Qiankun 方法论落地）

面向「五花八门 IoT 设备 + 多微服务」演进，在联调/发版前用 **显式 SQL 门控** 卡住地基问题，避免带病进入前后端与设备联调。

## 与 Qiankun 的关系

- **思想与流程来源**：`C:\Users\HUAWEI\DataGripProjects\Qiankun`（DataGrip 门控：gate / verify / optimize / monitor）。
- **本目录职责**：YeDall **当前栈**（PostgreSQL `iot_platform`、后续 Redis/Mongo/MySQL 扩展）的 **准入脚本 + 执行顺序**；Zervi 全栈（多 MySQL + `zervigo_*` PG）的 **完整脚本仍保留在上游 Qiankun**，按需对照执行，见 `UPSTREAM_QIANKUN.md`。

## 推荐执行顺序（YeDall 现阶段）

```
1. Docker 起 PostgreSQL（及 Redis）→ 确认 001_schema 已执行
2. 本目录 yedall/gate_00_iot_platform_baseline.sql（FAIL 则不得进入认证/小程序真联调）
3. iot-auth-service 健康检查 + 注册/登录接口烟测
4. 设备/多库微服务落地后 → 增补 gate_01… 与 Qiankun 中对应脚本的对照表
```

## 放行规则（与 Qiankun 一致的精神）

| 结果 | 含义 |
|------|------|
| **PASS** | 可继续联调 |
| **WARN** | 不阻塞本地联调，上线前应评估或清零 |
| **FAIL** | **阻塞**；先修库表/迁移/初始化再联调 |

## 如何执行

```bash
# 示例：YeDall docker-compose 中的 postgres
docker exec -i iot-postgres psql -U iot -d iot_platform < infra/qiankun-gates/yedall/gate_00_iot_platform_baseline.sql
```

连接串与 `docker-compose.yml`、`iot-auth-service/.env.example` 保持一致即可。

## 后续扩展（多库适配时）

| 引擎 | 计划 |
|------|------|
| PostgreSQL | 本目录按服务拆 `yedall/`、`device/` 等子目录，每套 gate 单文件、避免混跑语法 |
| Redis | 门控以 `redis-cli` 脚本或 CI 步骤单独列出（Qiankun 中 Redis 为独立数据源） |
| Mongo / MySQL | 接入设备云或 Zervi 历史库后，从 Qiankun 挑选对应 `gate_*` / `verify_*` 做 **改编副本** 放入本仓库，并在 `UPSTREAM_QIANKUN.md` 登记映射 |
