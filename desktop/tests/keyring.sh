#!/usr/bin/env bash
# Only use a fresh private D-Bus session and a temporary keyring.
set -eu
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME="$root" XDG_RUNTIME_DIR="$root/runtime" XDG_DATA_HOME="$root/data"
mkdir -m 700 "$XDG_RUNTIME_DIR" "$XDG_DATA_HOME"
dbus-run-session -- bash -ec '
  printf "isolated-fixture" | gnome-keyring-daemon --unlock --components=secrets
  python3 desktop/tests/session.py save
  python3 desktop/tests/session.py restore
'
