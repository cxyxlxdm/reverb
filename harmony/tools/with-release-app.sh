#!/bin/bash
# H363：把原始签名包路径作为最后一个参数交给发布命令。命令退出后清掉临时包。
set -euo pipefail
[ "$#" -gt 0 ] || { echo "用法: $0 <命令> [参数...]" >&2; exit 2; }
dist="$(cd "$(dirname "$0")/.." && pwd)/dist"
if [ -s "$dist/reverb.app" ]; then
  exec "$@" "$dist/reverb.app"
fi
[ -s "$dist/reverb.app.zip" ] || { echo "缺少发布包，请先运行 build-release.sh" >&2; exit 1; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
unzip -p "$dist/reverb.app.zip" reverb.app > "$tmp/reverb.app"
[ -s "$tmp/reverb.app" ] || { echo "签名包为空" >&2; exit 1; }
"$@" "$tmp/reverb.app"
