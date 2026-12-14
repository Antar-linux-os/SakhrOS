#!/bin/sh
# waydroid-preflight.sh - the Alpine-era gate for the Android layer.
#
# The base moved to Debian on 2026-12-14, so this script is the record of a closed investigation
# rather than the gate we run. It still works and still reports honestly. The current gate is
# scripts/preflight.sh, which targets Debian. See docs/base-decision.md.
#
# Read-only: it inspects, prints and exits. It installs nothing, starts nothing, changes nothing.
#
# Exit codes:
#   0  everything the Android layer needs is present
#   1  something is missing; the reasons are printed
#   2  the script itself could not run a check (a bug, not a verdict)
#
# Every line is KEY=value so a run can be pasted into an issue. Where a check cannot be made it
# prints unknown - an honest unknown, never a guess.
#
# Usage:
#   sh scripts/waydroid-preflight.sh              # read-only, reports what is there
#   sh scripts/waydroid-preflight.sh --run-wine   # also run a trivial Windows binary under Wine
#
# --run-wine writes a throwaway Wine prefix under $TMPDIR and deletes it again; nothing else is
# changed either way.

set -u

RUN_WINE=0
case "${1:-}" in
    --run-wine) RUN_WINE=1 ;;
    "")         RUN_WINE=0 ;;
    *) echo "unknown option: $1 (try --run-wine)" >&2; exit 2 ;;
esac

kv()   { printf '%-34s %s\n' "$1" "$2"; }
have() { command -v "$1" >/dev/null 2>&1; }
fail() { REASONS="$REASONS $1"; OK=no; }

OK=yes
REASONS=""

printf '# waydroid-preflight\n'
printf '# host: %s\n' "$(uname -n 2>/dev/null || echo unknown)"
printf '# date: %s\n\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo unknown)"

# ---------- architecture ----------
ARCH=$(uname -m 2>/dev/null || echo unknown)
kv "ARCH=$ARCH" ""
case "$ARCH" in
    x86_64|i?86) : ;;
    *) fail "arch-$ARCH" ;;
esac

# ---------- kernel ----------
kv "KERNEL=$(uname -r 2>/dev/null || echo unknown)" ""

CFG=""
if [ -r /proc/config.gz ] && have zcat; then
    CFG=$(zcat /proc/config.gz 2>/dev/null)
elif [ -r "/boot/config-$(uname -r)" ]; then
    CFG=$(cat "/boot/config-$(uname -r)" 2>/dev/null)
fi

cfg_opt() {
    # $1 = option name. Prints its value, or "unknown".
    if [ -z "$CFG" ]; then printf 'unknown'; return; fi
    line=$(printf '%s\n' "$CFG" | grep -E "^$1=" | head -1)
    if [ -n "$line" ]; then printf '%s' "${line#*=}"; else printf 'not set'; fi
}

for opt in CONFIG_ANDROID_BINDER_IPC CONFIG_ANDROID_BINDERFS CONFIG_PSI CONFIG_NF_CT_NETLINK CONFIG_BLK_DEV_LOOP; do
    val=$(cfg_opt "$opt")
    kv "$opt=$val" ""
    case "$val" in
        y|m) : ;;
        unknown) : ;;                     # cannot tell; binder check below still applies
        *) fail "kernel-option-$opt" ;;
    esac
done
[ -z "$CFG" ] && printf '# no /proc/config.gz and no /boot/config-%s: kernel options are unknown\n' "$(uname -r 2>/dev/null)"

# ---------- binder at runtime ----------
BINDER=no
[ -e /dev/binder ]    && BINDER=present
[ -e /dev/hwbinder ]  && BINDER=present
[ -e /dev/vndbinder ] && BINDER=present
[ -d /dev/binderfs ]  && BINDER=present
[ -e /sys/fs/binder ] && BINDER=present
if [ "$BINDER" = no ] && have lsmod; then
    lsmod 2>/dev/null | grep -qE '^(binder_linux|binder|rust_binder)' && BINDER=module-loaded
fi
if [ "$BINDER" = no ] && have modinfo; then
    modinfo binder_linux >/dev/null 2>&1 && BINDER=module-available
    [ "$BINDER" = no ] && modinfo rust_binder >/dev/null 2>&1 && BINDER=module-available
fi
kv "BINDER=$BINDER" ""
[ "$BINDER" = no ] && fail "no-binder-device"

# ---------- session ----------
kv "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}" ""
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    kv "WAYLAND=yes" "$WAYLAND_DISPLAY"
else
    kv "WAYLAND=no" "WAYLAND_DISPLAY unset"
    fail "no-wayland-session"
fi
for c in labwc sway cage weston; do
    have "$c" && kv "COMPOSITOR=$c" "installed"
done
have Xwayland && kv "XWAYLAND=installed" "" || kv "XWAYLAND=absent" ""

# ---------- container stack ----------
have lxc-start && kv "LXC=installed" "$(lxc-start --version 2>/dev/null || echo '')" || { kv "LXC=absent" ""; fail "no-lxc"; }
if [ -d /etc/init.d ]; then
    svc=$(ls /etc/init.d 2>/dev/null | grep -i waydroid | head -1)
    kv "INIT_SCRIPT=${svc:-none}" ""
    [ -z "$svc" ] && fail "no-waydroid-init-script"
fi

# ---------- waydroid itself ----------
if have waydroid; then
    kv "WAYDROID=installed" "$(waydroid --version 2>/dev/null || apk info -v waydroid 2>/dev/null | head -1 || echo '')"
else
    kv "WAYDROID=absent" ""
    fail "no-waydroid"
fi

# ---------- Android images ----------
IMG_DIR=/var/lib/waydroid/images
if [ -d "$IMG_DIR" ]; then
    for f in system.img vendor.img; do
        if [ -e "$IMG_DIR/$f" ]; then
            kv "IMAGE_$f=present" "$(du -h "$IMG_DIR/$f" 2>/dev/null | cut -f1)"
        else
            kv "IMAGE_$f=absent" ""
            fail "missing-image-$f"
        fi
    done
else
    kv "IMAGES=absent" "$IMG_DIR does not exist (waydroid init has not run)"
    fail "waydroid-not-initialised"
fi

# ---------- Windows layer (Wine) ----------
if have wine; then
    kv "WINE=installed" "$(wine --version 2>/dev/null || echo 'version unknown')"
    WINE_PREFIX="${WINEPREFIX:-$HOME/.wine}"
    if [ -d "$WINE_PREFIX" ]; then kv "WINE_PREFIX=present" "$WINE_PREFIX"; else kv "WINE_PREFIX=absent" "$WINE_PREFIX"; fi
else
    kv "WINE=absent" ""
    fail "no-wine"
fi

if [ "$RUN_WINE" -eq 1 ]; then
    if ! have wine; then
        kv "WINE_EXEC=skipped" "wine is not installed"
    else
        TMPPREFIX=$(mktemp -d 2>/dev/null || echo /tmp/sakhros-wine-$$)
        RUNNER=""
        have xvfb-run && RUNNER="xvfb-run -a"
        OUT=$(WINEPREFIX="$TMPPREFIX" WINEDEBUG=-all $RUNNER wine cmd /c echo SAKHROS_WINE_OK 2>&1)
        case "$OUT" in
            *SAKHROS_WINE_OK*) kv "WINE_EXEC=ok" "a Windows binary (cmd.exe) ran headlessly" ;;
            *) kv "WINE_EXEC=failed" "$(printf '%s' "$OUT" | tail -3 | tr '\n' ' ')"; fail "wine-exec-failed" ;;
        esac
        rm -rf "$TMPPREFIX"
    fi
fi

# ---------- resources ----------
if [ -r /proc/meminfo ]; then
    MEM_MB=$(awk '/^MemTotal:/ {print int($2/1024)}' /proc/meminfo)
    AVAIL_MB=$(awk '/^MemAvailable:/ {print int($2/1024)}' /proc/meminfo)
    kv "MEM_TOTAL_MB=$MEM_MB" ""
    kv "MEM_AVAILABLE_MB=${AVAIL_MB:-unknown}" ""
    [ "${MEM_MB:-0}" -lt 3500 ] && fail "memory-below-4GB-planning-floor"
fi
if [ -d /var/lib/waydroid ]; then
    kv "DISK_FREE_MB=$(df -Pm /var/lib/waydroid 2>/dev/null | awk 'NR==2 {print $4}')" ""
else
    kv "DISK_FREE_MB=$(df -Pm / 2>/dev/null | awk 'NR==2 {print $4}')" "on /"
fi

# ---------- GPU ----------
if have lspci; then
    GPU=$(lspci -nn 2>/dev/null | grep -Ei 'vga|3d controller|display controller' | head -1)
    kv "GPU=${GPU:-none detected}" ""
else
    kv "GPU=unknown" "lspci not installed"
fi

# ---------- verdict ----------
printf '\n'
kv "WAYDROID_READY=$OK" ""
[ -n "$REASONS" ] && kv "REASONS" "$REASONS"
printf '# read-only: nothing was installed, started or changed\n'

[ "$OK" = yes ] && exit 0
exit 1
