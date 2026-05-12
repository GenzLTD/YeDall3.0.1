#!/usr/bin/env bash
# 宿主机对已映射端口的健康检查（compose 启动后）
set -euo pipefail
HOST="${1:-127.0.0.1}"
for port in 3001 3002 3003; do
  url="http://${HOST}:${port}/health"
  code="$(curl -sf -o /dev/null -w "%{http_code}" "$url")"
  echo "GET $url -> HTTP $code"
done
