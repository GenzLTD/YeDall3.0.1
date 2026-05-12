#!/usr/bin/env bash
# YeDall backend — 官方构建入口（bash：避免 zsh 对参数/glob 的拆词问题）
# 用法见末尾 usage；本地 toolchain：网络稳定后可 rustup toolchain install <version> 再在本目录 cargo。

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT}/../infra/docker/docker-compose.yml"

SERVICE_PACKAGES=(
  "iot-auth-service"
  "iot-device-service"
  "ai-brain-service"
)

usage() {
  cat <<'EOF'
Usage: scripts/build.sh <command> [args]

Commands:
  release                 cargo build --release（整个 workspace）
  check                   cargo check --release（整个 workspace）
  release-package <pkg>    cargo build --release -p <pkg>（单 crate/服务，参数勿经 zsh 再拆）
  release-services       依次 release-package 上述三个 HTTP 服务
  docker-build [svc...]  docker compose build；默认构建三个后端镜像；可传 compose 服务名

Compose file: ../infra/docker/docker-compose.yml（相对于 backend/）

Examples:
  ./scripts/build.sh release
  ./scripts/build.sh release-package iot-auth-service
  ./scripts/build.sh docker-build
  ./scripts/build.sh docker-build iot-auth-service
EOF
}

run_cargo() {
  cd "$ROOT"
  cargo "$@"
}

cmd="${1:-}"
shift || true

case "$cmd" in
  release)
    run_cargo build --release
    ;;
  check)
    run_cargo check --release
    ;;
  release-package)
    pkg="${1:?missing package name for release-package}"
    shift || true
    run_cargo build --release -p "$pkg" "$@"
    ;;
  release-services)
    for pkg in "${SERVICE_PACKAGES[@]}"; do
      run_cargo build --release -p "$pkg"
    done
    ;;
  docker-build)
    if [[ ! -f "$COMPOSE_FILE" ]]; then
      echo "compose file not found: $COMPOSE_FILE" >&2
      exit 1
    fi
    if [[ $# -gt 0 ]]; then
      docker compose -f "$COMPOSE_FILE" build "$@"
    else
      docker compose -f "$COMPOSE_FILE" build "${SERVICE_PACKAGES[@]}"
    fi
    ;;
  ""|-h|--help|help)
    usage
    ;;
  *)
    echo "unknown command: $cmd" >&2
    usage >&2
    exit 1
    ;;
esac
