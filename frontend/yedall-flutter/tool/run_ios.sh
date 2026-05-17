#!/usr/bin/env bash
# 一键跑 iOS：强制国内镜像 + 启动模拟器 + flutter run
set -euo pipefail

export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export PATH="$HOME/development/flutter/bin:${PATH:-}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

open -a Simulator 2>/dev/null || true
xcrun simctl boot 6296ECF3-7E12-475B-BDFE-CC1B6B1458F9 2>/dev/null || true

echo "PUB_HOSTED_URL=$PUB_HOSTED_URL"
flutter pub get
flutter devices
exec flutter run -d 6296ECF3-7E12-475B-BDFE-CC1B6B1458F9 "$@"
