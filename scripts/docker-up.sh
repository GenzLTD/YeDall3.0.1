#!/usr/bin/env bash
# 启动 YeDall 3.0 基础设施 + 微服务（需在仓库根目录或任意目录执行）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/infra/docker"
if [[ -n "${DEEPSEEK_API_KEY:-}" ]]; then
  export DEEPSEEK_API_KEY
fi
exec docker compose up -d --build "$@"
