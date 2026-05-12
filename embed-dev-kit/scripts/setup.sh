#!/usr/bin/env bash
# YeDall 3.0 — 一键启动脚本（供嵌入式开发工程师使用）
# 用法：./setup.sh [--with-timeseries]
#   --with-timeseries: 同时启动 InfluxDB 时序数据库

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# scripts → embed-dev-kit → 仓库根（勿多一级 ../）
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
INFRA_DIR="$PROJECT_ROOT/infra/docker"

echo "=============================================="
echo "  YeDall 3.0 — 嵌入式开发环境启动"
echo "=============================================="
echo ""

# ─── 检查 Docker ────────────────────────────────────────
if ! command -v docker &>/dev/null; then
    echo "❌ 未检测到 Docker，请先安装 Docker Desktop 或 Docker Engine"
    exit 1
fi

if ! command -v docker compose &>/dev/null; then
    echo "❌ 未检测到 docker compose，请升级 Docker 至 ≥ 24.0"
    exit 1
fi

echo "✅ Docker 环境检查通过"
echo ""

# ─── 准备 .env 文件 ────────────────────────────────────
if [ ! -f "$INFRA_DIR/.env" ]; then
    echo "⚠️  未找到 $INFRA_DIR/.env，正在从模板创建..."
    cp "$PROJECT_ROOT/embed-dev-kit/.env.example" "$INFRA_DIR/.env"
    echo "✅ 已创建 $INFRA_DIR/.env（使用默认开发配置）"
    echo "   如需修改，请编辑该文件后重新运行本脚本"
    echo ""
fi

# ─── 启动服务 ────────────────────────────────────────────
cd "$INFRA_DIR"

if [ "${1:-}" = "--with-timeseries" ]; then
    echo "📦 启动所有服务（含 InfluxDB 时序数据库）..."
    docker compose --profile timeseries up -d
else
    echo "📦 启动核心服务（不含时序数据库）..."
    docker compose up -d
fi

echo ""
echo "⏳ 等待服务启动（约 30-60 秒）..."
echo "   可运行以下命令查看启动进度："
echo "   $PROJECT_ROOT/embed-dev-kit/scripts/health-check.sh"
echo ""

# ─── 等待并检测健康状态 ─────────────────────────────────
MAX_WAIT=120
ELAPSED=0
INTERVAL=5

while [ $ELAPSED -lt $MAX_WAIT ]; do
    READY_COUNT=$(docker compose ps --format json 2>/dev/null | grep -c '"healthy"' || true)
    TOTAL_COUNT=$(docker compose ps --format json 2>/dev/null | grep -c 'name' || true)

    echo "   健康检查中...（$ELAPSED s）健康服务：$READY_COUNT/$TOTAL_COUNT"

    if [ "$READY_COUNT" -ge 3 ] 2>/dev/null; then
        echo ""
        echo "✅ 核心服务已就绪！"
        break
    fi

    sleep $INTERVAL
    ELAPSED=$((ELAPSED + INTERVAL))
done

if [ $ELAPSED -ge $MAX_WAIT ]; then
    echo ""
    echo "⚠️  启动超时，部分服务可能未就绪，请手动检查："
    echo "   $PROJECT_ROOT/embed-dev-kit/scripts/health-check.sh"
fi

echo ""
echo "=============================================="
echo "  服务地址"
echo "=============================================="
echo "  EMQX Dashboard  : http://localhost:18083"
echo "  Auth Service     : http://localhost:3001"
echo "  Device Service   : http://localhost:3002"
echo "  AI Brain Service : http://localhost:3003"
echo ""
echo "  查看日志："
echo "  docker compose -f $INFRA_DIR/docker-compose.yml logs -f"
echo ""
echo "  停止服务："
echo "  docker compose -f $INFRA_DIR/docker-compose.yml down"
echo "=============================================="
