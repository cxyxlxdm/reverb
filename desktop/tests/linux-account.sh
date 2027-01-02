#!/usr/bin/env bash
# Interactive local Linux test only. Private pipes carry temporary sign-in data to
# the local display. Do not run on CI, redirect to a file, or use shell tracing.
set -eu
[[ ! -t 1 && -z "${CI:-}" && ( "${1:-}" == bilibili || "${1:-}" == netease ) ]] || exit 2
cd "$(dirname "$0")/../.."
umask 077
root=$(mktemp -d /dev/shm/reverb-test.XXXXXXXX)
trap 'rm -rf -- "$root"' EXIT
export HOME="$root" XDG_RUNTIME_DIR="$root/runtime" XDG_DATA_HOME="$root/data" XDG_CACHE_HOME="$root/cache"
mkdir -p "$XDG_RUNTIME_DIR" "$XDG_DATA_HOME/reverb-desktop" "$XDG_CACHE_HOME"
ulimit -c 0
dbus-run-session -- bash -ec '
  python3 -c "import secrets;print(secrets.token_hex(32),end=chr(10))" |
      gnome-keyring-daemon --unlock --components=secrets >/dev/null
  python3 desktop/tests/linux-account.py "$1" "$2"
' -- "$1" "${2:-qr}"
