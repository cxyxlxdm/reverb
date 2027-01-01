#!/bin/bash
# 兼容旧命令，不再维护单独的 Play 构建类型。
set -euo pipefail
exec "$(dirname "$0")/build-release.sh" "$@"
