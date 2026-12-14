#!/bin/sh
# waydroid-nested-session.sh - run labwc as a nested compositor inside the current X11 session.
#
# This is the v0.1 path: the desktop is not replaced. LXQt keeps running on X11, labwc runs as an
# X11 client of that session, and Waydroid (started separately) becomes a client of labwc. Android
# windows then appear inside the existing desktop.
#
# Verified in CI on Alpine 3.25: labwc nested in Xvfb, a Wayland client rendered, screenshots of
# both the nested compositor and the X root. See .github/workflows/waydroid-preflight.yml.
# NOT verified with Waydroid itself - that needs a machine with a binder device. See
# docs/waydroid-runbook.md.
#
# Usage:
#   sh scripts/waydroid-nested-session.sh                      # start labwc, print the socket
#   sh scripts/waydroid-nested-session.sh --client foot        # also start a Wayland client
#   sh scripts/waydroid-nested-session.sh --client foot --screenshot /tmp/n.png
#
# It starts processes and leaves labwc running in the background; it does not install anything.

set -u

CLIENT=""
SHOT=""
WAIT=0

while [ $# -gt 0 ]; do
    case "$1" in
        --client)     CLIENT="${2:-}"; shift 2 ;;
        --screenshot) SHOT="${2:-}"; shift 2 ;;
        --wait)       WAIT="${2:-4}"; shift 2 ;;
        -h|--help)    sed -n '2,20p' "$0"; exit 0 ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done

have() { command -v "$1" >/dev/null 2>&1; }

if [ -z "${DISPLAY:-}" ]; then
    echo "STOP: no DISPLAY. This script nests labwc inside an X11 session; run it from the desktop." >&2
    exit 1
fi
have labwc || { echo "STOP: labwc is not installed (apk add labwc)." >&2; exit 1; }

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/xdg-$(id -u)}"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

printf 'DISPLAY=%s\n' "$DISPLAY"
printf 'XDG_RUNTIME_DIR=%s\n' "$XDG_RUNTIME_DIR"

# Software rendering: the nested compositor must not need a working GPU path to start.
if [ -n "$CLIENT" ]; then
    WLR_BACKENDS=x11 WLR_RENDERER=pixman labwc -S "$CLIENT" > "$XDG_RUNTIME_DIR/labwc.log" 2>&1 &
else
    WLR_BACKENDS=x11 WLR_RENDERER=pixman labwc > "$XDG_RUNTIME_DIR/labwc.log" 2>&1 &
fi
LABWC_PID=$!
printf 'LABWC_PID=%s\n' "$LABWC_PID"

i=0
while [ "$i" -lt 30 ]; do
    [ -S "$XDG_RUNTIME_DIR/wayland-0" ] && break
    sleep 1
    i=$((i + 1))
done
if [ ! -S "$XDG_RUNTIME_DIR/wayland-0" ]; then
    echo "STOP: labwc did not create $XDG_RUNTIME_DIR/wayland-0" >&2
    echo "--- labwc.log:" >&2
    cat "$XDG_RUNTIME_DIR/labwc.log" >&2
    exit 1
fi

printf 'WAYLAND_DISPLAY=wayland-0\n'
printf 'NEXT: export WAYLAND_DISPLAY=wayland-0  (then start Waydroid against this socket)\n'

if [ -n "$SHOT" ]; then
    sleep "${WAIT:-4}"
    if have grim; then
        WAYLAND_DISPLAY=wayland-0 grim "$SHOT" && printf 'SCREENSHOT=%s\n' "$SHOT"
    else
        printf 'SCREENSHOT=skipped (grim not installed)\n'
    fi
fi

exit 0
