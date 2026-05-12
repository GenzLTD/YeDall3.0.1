#!/usr/bin/env bash
# YeDall 3.0 — 服务健康检查脚本
# 用法：./health-check.sh [--json]
#   --json: 仅向 stdout 打印一行 JSON（passed/failed/ok/checks），便于 CI 解析；退出码 0=全部通过
#
# 说明：不使用关联数组，以便兼容 macOS 自带的 Bash 3.2。

set -uo pipefail

INFRA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../infra/docker" && pwd)"
cd "$INFRA_DIR"

JSON_OUTPUT=false
if [ "${1:-}" = "--json" ]; then
    JSON_OUTPUT=true
fi

# 检查目标（顺序与 README「启动成功后，各服务地址」表一致）
EMQX_URL="http://localhost:18083"
AUTH_HEALTH_URL="http://localhost:3001/health"
DEVICE_HEALTH_URL="http://localhost:3002/health"
BRAIN_HEALTH_URL="http://localhost:3003/health"
PG_ADDR="tcp://localhost:5432"
REDIS_ADDR="tcp://localhost:6379"
MONGO_ADDR="tcp://localhost:27017"

PASSED=0
FAILED=0
RESULTS=()
JSON_CHECKS_PARTS=()

check_http() {
    local url=$1
    local name=$2
    local ok_json=false
    if curl -sfL --max-time 5 "$url" > /dev/null 2>&1; then
        RESULTS+=("✅ $name 健康")
        PASSED=$((PASSED + 1))
        ok_json=true
    else
        RESULTS+=("❌ $name 不可达 ($url)")
        FAILED=$((FAILED + 1))
    fi
    JSON_CHECKS_PARTS+=("{\"name\":\"${name}\",\"ok\":${ok_json},\"type\":\"http\",\"target\":\"${url}\"}")
}

check_tcp() {
    local addr=$1
    local name=$2
    local host port
    local ok_json=false
    host="${addr#tcp://}"
    port="${host##*:}"
    host="${host%:*}"
    if command -v nc &>/dev/null; then
        if nc -z -w3 "$host" "$port" 2>/dev/null; then
            RESULTS+=("✅ $name 端口可达 ($addr)")
            PASSED=$((PASSED + 1))
            ok_json=true
            JSON_CHECKS_PARTS+=("{\"name\":\"${name}\",\"ok\":${ok_json},\"type\":\"tcp\",\"target\":\"${addr}\"}")
            return 0
        fi
    elif command -v bash &>/dev/null; then
        if (echo > /dev/tcp/"$host"/"$port") 2>/dev/null; then
            RESULTS+=("✅ $name 端口可达 ($addr)")
            PASSED=$((PASSED + 1))
            ok_json=true
            JSON_CHECKS_PARTS+=("{\"name\":\"${name}\",\"ok\":${ok_json},\"type\":\"tcp\",\"target\":\"${addr}\"}")
            return 0
        fi
    fi
    RESULTS+=("❌ $name 端口不可达 ($addr)")
    FAILED=$((FAILED + 1))
    JSON_CHECKS_PARTS+=("{\"name\":\"${name}\",\"ok\":${ok_json},\"type\":\"tcp\",\"target\":\"${addr}\"}")
    return 1
}

# ─── 执行检查 ──────────────────────────────────────────
check_http "$EMQX_URL" "emqx"
check_http "$AUTH_HEALTH_URL" "iot-auth-service"
check_http "$DEVICE_HEALTH_URL" "iot-device-service"
check_http "$BRAIN_HEALTH_URL" "ai-brain-service"
check_tcp "$PG_ADDR" "postgres"
check_tcp "$REDIS_ADDR" "redis"
check_tcp "$MONGO_ADDR" "mongo"

TOTAL=$((PASSED + FAILED))
OK_JSON=false
[ "$FAILED" -eq 0 ] && OK_JSON=true

if [ "$JSON_OUTPUT" = true ]; then
    joined=""
    for part in "${JSON_CHECKS_PARTS[@]}"; do
        [ -n "$joined" ] && joined+=","
        joined+="$part"
    done
    printf '{"passed":%s,"failed":%s,"total":%s,"ok":%s,"checks":[%s]}\n' \
        "$PASSED" "$FAILED" "$TOTAL" "$OK_JSON" "$joined"
else
    echo ""
    echo "=============================================="
    echo "  YeDall 3.0 服务健康检查"
    echo "  通过：$PASSED / $TOTAL"
    echo "=============================================="

    for r in "${RESULTS[@]}"; do
        echo "  $r"
    done

    echo ""
    if [ "$FAILED" -eq 0 ]; then
        echo "✅ 所有服务健康，可以开始联调！"
        exit 0
    else
        echo "⚠️  有 $FAILED 个服务未就绪，请等待或检查日志："
        echo "  docker compose -f $INFRA_DIR/docker-compose.yml logs -f"
        exit 1
    fi
fi

if [ "$FAILED" -eq 0 ]; then
    exit 0
fi
exit 1
