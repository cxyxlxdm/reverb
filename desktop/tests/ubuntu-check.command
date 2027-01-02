#!/bin/bash
# Only for the dedicated local Lima instance described in docs/DESKTOP.md.
set -eu
[[ -z "${CI:-}" ]] || exit 2
ulimit -c 0
set -o pipefail
cd "$(dirname "$0")/../.."
root="$HOME/Library/Caches/Reverb-Desktop-QA"
export LIMA_HOME="$root/l"
export PATH="$root/bin:$PATH"
if [[ ! -x "$root/bin/limactl" || ! -f "$LIMA_HOME/rv/lima.yaml" ]]; then
  echo "本机未准备 Ubuntu 验收环境。请查看 docs/DESKTOP.md，或使用 login-check.command 仅验证账号。"
  exit 1
fi
if ! mkdir "$root/check.lock" 2>/dev/null; then
  echo "请先关闭已有的 Ubuntu 验收窗口。"
  exit 1
fi
cleanup() {
  limactl stop rv >/dev/null 2>&1 || true
  rmdir "$root/check.lock"
}
trap cleanup EXIT
python3 desktop/build.py >/dev/null
limactl start --yes rv
COPYFILE_DISABLE=1 tar --no-xattrs --exclude __pycache__ -czf - desktop/linux desktop/build/Reverb/ui \
  desktop/tests/streams.py desktop/tests/clock.js desktop/tests/continuous.js desktop/tests/linux-account.py desktop/tests/linux-account.sh |
  limactl shell --workdir /tmp rv -- tar xzf -
if [[ "${1:-}" == --sms ]]; then
  /usr/bin/swift desktop/tests/ubuntu-sms.swift
else
  /usr/bin/swift desktop/tests/login-check.swift --ubuntu "$@"
fi
