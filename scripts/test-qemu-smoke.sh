#!/bin/sh
# Bounded headless QEMU boot smoke test for an Eclipse Linux live ISO.
#
# Boots the ISO with serial console, logs in as root, runs `dynamodctl tree`,
# and checks that expected services appear and nothing is blocked. Fails on
# timeout or missing markers. Uses QEMU only; never touches host disks.
#
# Usage:
#   scripts/test-qemu-smoke.sh path/to/eclipse-linux-<version>.iso
#
# Environment:
#   QEMU_SMOKE_TIMEOUT - total timeout in seconds (default: 420)
#   QEMU_SMOKE_LOG     - transcript path (default: <iso-dir>/qemu-smoke.log)
#   QEMU_BIN           - QEMU binary (default: qemu-system-x86_64)
#
# Requires: qemu-system-x86_64, grep, sed, tr, mkfifo, date.

set -eu

ISO="${1:-}"
if [ -z "$ISO" ]; then
    echo "Usage: $0 path/to/eclipse-linux-<version>.iso" >&2
    exit 2
fi
if [ ! -f "$ISO" ]; then
    echo "ERROR: ISO not found: $ISO" >&2
    exit 1
fi

TIMEOUT="${QEMU_SMOKE_TIMEOUT:-420}"
case "$TIMEOUT" in
    ''|*[!0-9]*)
        echo "ERROR: QEMU_SMOKE_TIMEOUT must be a positive integer." >&2
        exit 2
        ;;
esac
if [ "$TIMEOUT" -lt 30 ]; then
    echo "ERROR: QEMU_SMOKE_TIMEOUT must be at least 30 seconds." >&2
    exit 2
fi

QEMU_BIN="${QEMU_BIN:-qemu-system-x86_64}"
for cmd in "$QEMU_BIN" grep sed tr mkfifo date; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: required command not found: $cmd" >&2
        exit 1
    fi
done

ISO_DIR="$(dirname "$ISO")"
LOG="${QEMU_SMOKE_LOG:-$ISO_DIR/qemu-smoke.log}"
WORK="$(mktemp -d)"
FIFO="$WORK/serial.in"
mkfifo "$FIFO"
QEMU_PID=""

# Invoked through trap; ShellCheck treats the function as unreachable here.
# shellcheck disable=SC2317
cleanup() {
    set +e
    if [ -n "$QEMU_PID" ] && kill -0 "$QEMU_PID" 2>/dev/null; then
        kill "$QEMU_PID" 2>/dev/null
        sleep 1
        kill -9 "$QEMU_PID" 2>/dev/null
    fi
    exec 3>&- 2>/dev/null
    rm -rf "$WORK"
}
trap cleanup EXIT INT TERM

# Keep a read-write handle so QEMU's stdin open does not block on the FIFO.
exec 3<> "$FIFO"

QEMU_EXTRA=""
if [ -w /dev/kvm ]; then
    QEMU_EXTRA="-enable-kvm -cpu host"
    echo "QEMU smoke: KVM enabled"
else
    echo "QEMU smoke: KVM not available (using software emulation)"
fi

# shellcheck disable=SC2086
"$QEMU_BIN" $QEMU_EXTRA \
    -cdrom "$ISO" \
    -boot d \
    -m 2048M \
    -smp 2 \
    -display none \
    -serial stdio \
    -monitor none \
    -no-reboot \
    < "$FIFO" > "$LOG" 2>&1 &
QEMU_PID=$!

START="$(date +%s)"
DEADLINE=$(( START + TIMEOUT ))
LOGIN_SENT=0
PASSWORD_SENT=0
COMMANDS_SENT=0
POWEROFF_SENT=0

echo "QEMU smoke: booting $ISO (timeout ${TIMEOUT}s, log $LOG)"

while [ "$(date +%s)" -lt "$DEADLINE" ]; do
    if ! kill -0 "$QEMU_PID" 2>/dev/null; then
        break
    fi

    if [ "$LOGIN_SENT" -eq 0 ] && grep -q 'login:' "$LOG" 2>/dev/null; then
        printf 'root\n' >&3
        LOGIN_SENT=1
        sleep 1
    fi

    if [ "$LOGIN_SENT" -eq 1 ] && [ "$PASSWORD_SENT" -eq 0 ]; then
        # An extra newline handles a login prompt for the empty live root password.
        printf '\n' >&3
        PASSWORD_SENT=1
        # Let desktop-bus and networking services finish starting before polling the tree.
        sleep 10
    fi

    if [ "$PASSWORD_SENT" -eq 1 ] && [ "$COMMANDS_SENT" -eq 0 ]; then
        # Single quotes are intentional: the remote shell expands $rc and builds markers.
        # shellcheck disable=SC2016
        printf '%s\n' 'id; printf "SMOKE_%s\n" TREE_START; dynamodctl tree; rc=$?; printf "SMOKE_TREE_RC=%s\n" "$rc"; printf "SMOKE_%s\n" TREE_END; printf "SMOKE_%s\n" DONE' >&3
        COMMANDS_SENT=1
    fi

    if [ "$COMMANDS_SENT" -eq 1 ] && grep -q 'SMOKE_DONE' "$LOG" 2>/dev/null; then
        printf 'dynamodctl shutdown poweroff\n' >&3
        POWEROFF_SENT=1
        sleep 3
        break
    fi

    sleep 2
done

if [ "$POWEROFF_SENT" -eq 0 ]; then
    echo "ERROR: QEMU smoke test timed out or exited before commands completed." >&2
    if [ -f "$LOG" ]; then
        tail -n 40 "$LOG" >&2 || true
    fi
    exit 1
fi

wait "$QEMU_PID" 2>/dev/null || true
QEMU_PID=""

CREATED="$(date +%s)"
ELAPSED=$(( CREATED - START ))

# Strip CR from the serial transcript before checking markers.
tr -d '\r' < "$LOG" > "$WORK/clean.log"

if ! grep -q '^SMOKE_DONE$' "$WORK/clean.log"; then
    echo "ERROR: SMOKE_DONE marker missing from serial output." >&2
    tail -n 40 "$WORK/clean.log" >&2
    exit 1
fi

if ! grep -q '^SMOKE_TREE_RC=0$' "$WORK/clean.log"; then
    echo "ERROR: dynamodctl tree did not exit 0." >&2
    grep '^SMOKE_TREE_RC=' "$WORK/clean.log" >&2 || true
    exit 1
fi

sed -n '/^SMOKE_TREE_START$/,/^SMOKE_TREE_END$/p' "$WORK/clean.log" > "$WORK/tree.log"
if [ ! -s "$WORK/tree.log" ]; then
    echo "ERROR: dynamodctl tree output was not captured." >&2
    tail -n 40 "$WORK/clean.log" >&2
    exit 1
fi

MISSING=""
for svc in dbus seatd NetworkManager dynamod-logd udev agetty-ttyS0; do
    if ! grep -qw "$svc" "$WORK/tree.log"; then
        MISSING="$MISSING $svc"
    fi
done

if [ -n "$MISSING" ]; then
    echo "ERROR: expected services missing from dynamodctl tree:$MISSING" >&2
    cat "$WORK/tree.log" >&2
    exit 1
fi

if grep -qi 'blocked' "$WORK/tree.log"; then
    echo "ERROR: dynamodctl tree reports a blocked service." >&2
    cat "$WORK/tree.log" >&2
    exit 1
fi

echo "QEMU smoke: PASS (${ELAPSED}s, log $LOG)"
exit 0
