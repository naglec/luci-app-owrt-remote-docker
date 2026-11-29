#!/bin/sh
set -eu

XRAY_BIN="${OWRT_REMOTE_XRAY_BIN:-/usr/local/bin/xray}"
XRAY_CONFIG="${OWRT_REMOTE_XRAY_CONFIG:-/var/lib/owrt-remote/owrt-remote.json}"
STATE_DIR="${OWRT_REMOTE_STATE_DIR:-/var/lib/owrt-remote}"
PID_FILE="$STATE_DIR/xray.pid"

process_args() {
	ps -p "$1" -o args= 2>/dev/null || true
}

stop_xray() {
	[ -f "$PID_FILE" ] || return 0
	pid="$(cat "$PID_FILE")"
	case "$pid" in
		''|*[!0-9]*) echo "Invalid Xray PID file: $PID_FILE" >&2; return 1 ;;
	esac

	args="$(process_args "$pid")"
	if [ -z "$args" ]; then
		rm -f "$PID_FILE"
		return 0
	fi
	case "$args" in
		*"$XRAY_BIN run -config $XRAY_CONFIG"*) ;;
		*) echo "Refusing to stop unexpected process $pid: $args" >&2; return 1 ;;
	esac

	kill -TERM "$pid"
	attempt=0
	while [ "$attempt" -lt 50 ]; do
		args="$(process_args "$pid")"
		[ -z "$args" ] && break
		case "$args" in
			*"$XRAY_BIN run -config $XRAY_CONFIG"*) ;;
			*) break ;;
		esac
		sleep 0.2
		attempt=$((attempt + 1))
	done
	args="$(process_args "$pid")"
	case "$args" in
		*"$XRAY_BIN run -config $XRAY_CONFIG"*)
			kill -KILL "$pid"
			;;
	esac
	rm -f "$PID_FILE"
}

start_xray() {
	mkdir -p "$STATE_DIR"
	if [ -f "$PID_FILE" ]; then
		pid="$(cat "$PID_FILE")"
		case "$pid" in
			''|*[!0-9]*) echo "Invalid Xray PID file: $PID_FILE" >&2; return 1 ;;
		esac
		args="$(process_args "$pid")"
		case "$args" in
			*"$XRAY_BIN run -config $XRAY_CONFIG"*) return 0 ;;
		esac
		rm -f "$PID_FILE"
	fi

	[ -x "$XRAY_BIN" ] || { echo "Xray executable not found: $XRAY_BIN" >&2; return 1; }
	[ -f "$XRAY_CONFIG" ] || { echo "Xray config not found: $XRAY_CONFIG" >&2; return 1; }
	nohup "$XRAY_BIN" run -config "$XRAY_CONFIG" >>/dev/stderr 2>&1 </dev/null &
	pid=$!
	printf '%s\n' "$pid" >"$PID_FILE"
	sleep 1
	args="$(process_args "$pid")"
	case "$args" in
		*"$XRAY_BIN run -config $XRAY_CONFIG"*) ;;
		*) rm -f "$PID_FILE"; echo "Xray failed to start (pid $pid)" >&2; return 1 ;;
	esac
}

case "${1:-}" in
	start) start_xray ;;
	stop) stop_xray ;;
	restart) stop_xray; start_xray ;;
	*) echo "Usage: $0 {start|stop|restart}" >&2; exit 2 ;;
esac
