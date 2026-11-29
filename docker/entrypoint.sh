#!/bin/sh
set -eu

APP=/opt/owrt-remote/owrt-remote-hub.py
STATE_DIR="${OWRT_REMOTE_STATE_DIR:-/var/lib/owrt-remote}"
XRAY_CONFIG="${OWRT_REMOTE_XRAY_CONFIG:-$STATE_DIR/owrt-remote.json}"
DB_PATH="${OWRT_REMOTE_DB:-$STATE_DIR/hub.db}"
DB_DIR="$(dirname "$DB_PATH")"

export OWRT_REMOTE_STATE_DIR="$STATE_DIR"
export OWRT_REMOTE_XRAY_CONFIG="$XRAY_CONFIG"
export OWRT_REMOTE_XRAY_BIN="${OWRT_REMOTE_XRAY_BIN:-/usr/local/bin/xray}"
export OWRT_REMOTE_XRAY_RESTART_COMMAND="${OWRT_REMOTE_XRAY_RESTART_COMMAND:-/usr/local/bin/owrt-xray-control restart}"

mkdir -p "$STATE_DIR"
if [ ! -w "$STATE_DIR" ]; then
	echo "State directory is not writable by uid $(id -u): $STATE_DIR; check Docker volume ownership." >&2
	exit 1
fi
if [ ! -w "$DB_DIR" ] || { [ -e "$DB_PATH" ] && [ ! -w "$DB_PATH" ]; }; then
	echo "SQLite database path is not writable by uid $(id -u): $DB_PATH; check Docker volume ownership." >&2
	exit 1
fi

python "$APP" init
python "$APP" render-xray --out "$XRAY_CONFIG"
/usr/local/bin/owrt-xray-control start

python "$APP" serve &
hub_pid=$!

cleanup() {
	trap - EXIT TERM INT
	kill -TERM "$hub_pid" 2>/dev/null || true
	/usr/local/bin/owrt-xray-control stop || true
	wait "$hub_pid" 2>/dev/null || true
}

trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

if wait "$hub_pid"; then
	status=0
else
	status=$?
fi
exit "$status"
