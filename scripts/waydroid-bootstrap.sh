#!/bin/sh
# waydroid-bootstrap.sh - set up Waydroid on an Alpine base.
#
# EXPERIMENTAL AND UNTESTED BY THIS PROJECT. No one has run this script end to end.
# It is written to be read before it is run, and it does nothing without --apply.
#
# Usage:
#   sh waydroid-bootstrap.sh              # print what it would do (default)
#   sh waydroid-bootstrap.sh --apply      # do it (needs root)
#
# What it assumes, and refuses to guess:
#   - Alpine Linux with OpenRC (checked)
#   - a Wayland session available to the user who will run Waydroid (checked, not created)
#   - a kernel with a binder driver (checked; if missing, it stops and says so)

set -eu
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1

say() { printf '%s\n' "$*"; }
kv()  { printf '%-32s %s\n' "$1" "$2"; }
run() { if [ "$APPLY" -eq 1 ]; then say "+ $*"; "$@"; else say "would run: $*"; fi; }
die() { say "STOP: $*"; exit 1; }

say "SakhrOS Waydroid bootstrap (experimental)"
say ""

[ -r /etc/os-release ] || die "cannot read /etc/os-release; unknown system"
. /etc/os-release
[ "${ID:-}" = "alpine" ] || die "this script targets Alpine; found ID=${ID:-unknown}"

kv "INIT_CHECK" "$( [ -d /etc/runlevels ] && echo openrc || echo 'not openrc' )"
[ -d /etc/runlevels ] || die "no /etc/runlevels: not an OpenRC system"

kv "WAYLAND_CHECK" "${WAYLAND_DISPLAY:-not-set}"
[ -n "${WAYLAND_DISPLAY:-}" ] || say "WARNING: no Wayland session in this shell. Waydroid needs one; run this from the desktop session, not over ssh."

# binder
BINDER=no
if [ -e /dev/binder ] || [ -d /dev/binderfs ] || [ -e /sys/fs/binder ]; then
    BINDER=present
elif command -v modinfo >/dev/null 2>&1; then
    modinfo binder_linux >/dev/null 2>&1 && BINDER=binder_linux
    [ "$BINDER" = no ] && modinfo rust_binder >/dev/null 2>&1 && BINDER=rust_binder
fi
kv "BINDER_CHECK" "$BINDER"
[ "$BINDER" = no ] && die "no binder driver on this kernel. Waydroid cannot run without it. Build or install a kernel module first; do not continue."

say ""
say "## Packages"
run apk add --no-cache waydroid waydroid-openrc

say ""
say "## Service"
# The init script name is discovered, not assumed.
SVC=""
if [ -d /etc/init.d ]; then
    for f in /etc/init.d/*waydroid*; do
        [ -e "$f" ] || continue
        SVC=$(basename "$f")
        break
    done
fi
if [ -z "$SVC" ]; then
    say "no waydroid init script found in /etc/init.d after install; check the package contents before adding a service"
else
    kv "SERVICE" "$SVC"
    run rc-update add "$SVC" default
    run rc-service "$SVC" start
fi

say ""
say "## Android image"
say "This downloads the Android system image from Waydroid's servers."
run waydroid init

say ""
say "## Multi-window mode (required for our shell to manage Android windows)"
say "run: waydroid prop set persist.waydroid.multi_windows true"
say "then: waydroid session stop  (and start it again)"

say ""
if [ "$APPLY" -eq 0 ]; then
    say "Dry run finished. Nothing was changed. Re-run with --apply to execute."
else
    say "Done. Report what happened, including memory use, in an issue - this path is untested."
fi
