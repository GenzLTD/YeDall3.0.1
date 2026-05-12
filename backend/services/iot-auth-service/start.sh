#!/bin/bash
# 启动 IoT Auth Service（含前置检查）

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "===================================="
echo "  IoT Auth Service 启动脚本"
echo "===================================="

# ---- 1. 检查 Docker 基础设施是否已启动 ----
echo ""
echo "[1/4] 检查基础设施..."
if ! docker ps --format '{{.Names}}' | grep -q "iot-postgres"; then
    echo "    ⚠ PostgreSQL 未启动，正在启动 docker-compose..."
    docker compose -f "$PROJECT_ROOT/docker-compose.yml" up -d
    echo "    等待 PostgreSQL 就绪..."
    sleep 5
else
    echo "    ✓ PostgreSQL 已运行"
fi

if ! docker ps --format '{{.Names}}' | grep -q "iot-redis"; then
    echo "    ⚠ Redis 未启动"
else
    echo "    ✓ Redis 已运行"
fi

# ---- 2. 初始化数据库表 ----
echo ""
echo "[2/4] 初始化数据库表..."
if docker exec iot-postgres psql -U iot -d iot_platform -c "\dt users" 2>/dev/null | grep -q "users"; then
    echo "    ✓ 表已存在，跳过"
else
    echo "    正在执行 migrations/001_init_auth.sql..."
    docker exec -i iot-postgres psql -U iot -d iot_platform \
        < "$SCRIPT_DIR/migrations/001_init_auth.sql"
    echo "    ✓ 初始化完成"
fi

# ---- 3. 确认 .env 存在 ----
echo ""
echo "[3/4] 检查配置文件..."
if [ ! -f "$SCRIPT_DIR/.env" ]; then
    echo "    复制 .env.example → .env"
    cp "$SCRIPT_DIR/.env.example" "$SCRIPT_DIR/.env"
fi
echo "    ✓ .env 已就绪"

# ---- 4. 编译并启动服务 ----
echo ""
echo "[4/4] 启动 iot-auth-service..."
echo "    端口: 3000  |  日志: DEBUG"
echo ""
cd "$SCRIPT_DIR"
RUST_LOG=debug cargo run
