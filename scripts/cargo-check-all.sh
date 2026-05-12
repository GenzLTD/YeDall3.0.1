#!/usr/bin/env bash
# 检查 backend 工作区所有成员是否可通过 cargo check
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/backend"
exec cargo check --workspace
