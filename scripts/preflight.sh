#!/bin/sh
# preflight.sh - can this Debian system run the SakhrOS layers, right now?
#
# Read-only by default. Reports what is there, what is missing, and refuses to guess: anything it
# cannot determine prints unknown.
#
# Usage:
#   sh scripts/preflight.sh                 # read-only report
#   sh scripts/preflight.sh --run-wine      # also execute a trivial Windows binary under Wine
#   sh scripts/preflight.sh --load-binder   # also try to modprobe the binder module and re-check
#
# Exit codes: 0 = both gates pass, 1 = a gate fails (reasons printed), 2 = the script itself broke.
#
# --run-wine writes a throwaway Wine prefix under $TMPDIR and deletes it; nothing else is changed.
# The Android gate cannot be satisfied without a booted system: a container has no binder device.

set -u

RUN_WINE=0
LOAD_BINDER=0
for arg in "$@"; do
    case "$arg" in
        --run-wine)    RUN_WINE=1 ;;
        --load-binder) LOAD_BINDER=1 ;;
        "")            : ;;
        *) echo "unknown option: $arg (try --run-wine or --load-binder)" >&2; exit 2 ;;
    esac
done

kv()   { printf '%-34s %s\n' "$1" "$2"; }
have() { command -v "$1" >/dev/null 2>&1; }

ANDROID_OK=yes; ANDROID_WHY=""
WINDOWS_OK=yes; WINDOWS_WHY=""
android_fail() { ANDROID_OK=no; ANDROID_WHY="$ANDROID_WHY $1"; }
windows_fail() { WINDOWS_OK=no; WINDOWS_WHY="$WINDOWS_WHY $1"; }

printf '# sakhros preflight\n'
printf '# host: %s\n' "$(uname -n 2>/dev/null || echo unknown)"
printf '# date: %s\n\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo unknown)"

# ---------- the base ----------
if [ -r /etc/os-release ]; then
    . /etc/os-release
    kv "OS=${PRETTY_NAME:-unknown}" ""
    case "${ID:-}" in
        debian) : ;;
        *) kv "OS_WARNING" "this gate targets Debian; found ID=${ID:-unknown}" ;;
    esac
    case "${VERSION_ID:-}" in
        13) kv "OS_RELEASE=trixie (the base we target)" "" ;;
        *)  kv "OS_RELEASE=${VERSION_ID:-unknown}" "v0.1 targets Debian 13" ;;
    esac
fi
ARCH=$(uname -m 2>/dev/null || echo unknown)
kv "ARCH=$ARCH" ""
case "$ARCH" in x86_64|i?86) : ;; *) android_fail "arch-$ARCH"; windows_fail "arch-$ARCH" ;; esac
kv "KERNEL=$(uname -r 2>/dev/null || echo unknown)" ""

# ---------- the CPU floor for the Android layer ----------
# Waydroid refuses to start without SSSE3 ("ERROR: x86/x86_64 CPU must support SSSE3!"), which in
# practice rules out roughly pre-2007 Core 2 parts and the Pentium 4 era. Linux and Windows
# applications are unaffected, which is why this is reported as a reason rather than a crash.
# Measured in CI run 49382558028.
if grep -qw ssse3 /proc/cpuinfo 2>/dev/null; then
    kv "CPU_SSSE3=yes" "Android applications can run here"
else
    kv "CPU_SSSE3=no" "Android applications cannot run on this CPU; Linux and Windows applications still work"
    android_fail "no-ssse3"
fi

# ---------- kernel features the Android layer needs ----------
CFG=""
if [ -r /proc/config.gz ] && have zcat; then CFG=$(zcat /proc/config.gz 2>/dev/null)
elif [ -r "/boot/config-$(uname -r)" ]; then CFG=$(cat "/boot/config-$(uname -r)" 2>/dev/null); fi
cfg_opt() {
    if [ -z "$CFG" ]; then printf 'unknown'; return; fi
    line=$(printf '%s\n' "$CFG" | grep -E "^$1=" | head -1)
    if [ -n "$line" ]; then printf '%s' "${line#*=}"; else printf 'not set'; fi
}
for opt in CONFIG_ANDROID_BINDER_IPC CONFIG_ANDROID_BINDERFS CONFIG_PSI CONFIG_NF_CT_NETLINK CONFIG_BLK_DEV_LOOP; do
    kv "$opt=$(cfg_opt "$opt")" ""
done
[ -z "$CFG" ] && printf '# no readable kernel config: the options above are unknown\n'

BINDER=no
for f in /dev/binder /dev/hwbinder /dev/vndbinder /dev/binderfs /sys/fs/binder; do
    [ -e "$f" ] && BINDER=present
done
if [ "$BINDER" = no ] && have lsmod; then lsmod 2>/dev/null | grep -qE '^(binder_linux|binder|rust_binder)' && BINDER=module-loaded; fi
# The module we build ourselves (scripts/binder-module/build.sh), if it is installed.
if have modinfo && modinfo binder_linux >/dev/null 2>&1; then
    kv "BINDER_MODULE=binder_linux" "$(modinfo -F version binder_linux 2>/dev/null || echo '')"
else
    kv "BINDER_MODULE=absent" ""
fi

# Opt-in: try to load it and re-check. This changes kernel state, so it never happens by default.
if [ "$LOAD_BINDER" -eq 1 ] && [ "$BINDER" = no ]; then
    if have modprobe; then
        modprobe binder_linux 2>/dev/null || modprobe binder 2>/dev/null || true
        for f in /dev/binder /dev/hwbinder /dev/vndbinder /dev/binderfs; do
            [ -e "$f" ] && BINDER=present
        done
        if [ "$BINDER" = present ]; then kv "BINDER_LOAD=ok" "module loaded, device present"; else kv "BINDER_LOAD=failed" "modprobe binder_linux produced no device"; fi
    else
        kv "BINDER_LOAD=skipped" "modprobe not installed"
    fi
fi

kv "BINDER=$BINDER" ""
[ "$BINDER" = no ] && android_fail "no-binder-device"

# ---------- the desktop ----------
kv "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-unknown}" ""
if have gnome-shell; then
    kv "GNOME_SHELL=installed" "$(gnome-shell --version 2>/dev/null || echo 'version unknown')"
else
    kv "GNOME_SHELL=absent" ""
fi
have gnome-software && kv "GNOME_SOFTWARE=installed" "" || kv "GNOME_SOFTWARE=absent" ""
have gsettings && kv "GSETTINGS=installed" "" || kv "GSETTINGS=absent" "the style package needs it"

# ---------- session ----------
kv "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}" ""
if [ -n "${WAYLAND_DISPLAY:-}" ]; then kv "WAYLAND=yes" "$WAYLAND_DISPLAY"; else kv "WAYLAND=no" "WAYLAND_DISPLAY unset"; android_fail "no-wayland-session"; fi
for c in labwc sway cage weston; do have "$c" && kv "COMPOSITOR=$c" "installed"; done
have Xwayland && kv "XWAYLAND=installed" "" || kv "XWAYLAND=absent" ""

# ---------- Android layer ----------
have waydroid && kv "WAYDROID=installed" "$(waydroid --version 2>/dev/null || echo 'version unknown')" || { kv "WAYDROID=absent" ""; android_fail "no-waydroid"; }
have lxc-start && kv "LXC=installed" "$(lxc-start --version 2>/dev/null || echo '')" || { kv "LXC=absent" ""; android_fail "no-lxc"; }
if [ -f /lib/systemd/system/waydroid-container.service ] || [ -f /usr/lib/systemd/system/waydroid-container.service ]; then
    kv "WAYDROID_SERVICE=present" "waydroid-container.service"
elif [ -f /etc/init.d/waydroid-container ]; then
    kv "WAYDROID_SERVICE=present" "/etc/init.d/waydroid-container"
else
    kv "WAYDROID_SERVICE=absent" ""
    android_fail "no-waydroid-service"
fi
IMG_DIR=/var/lib/waydroid/images
if [ -d "$IMG_DIR" ] && [ -e "$IMG_DIR/system.img" ]; then
    kv "ANDROID_IMAGE=present" "$(du -h "$IMG_DIR/system.img" 2>/dev/null | cut -f1)"
else
    kv "ANDROID_IMAGE=absent" "waydroid init has not run"
    android_fail "waydroid-not-initialised"
fi

# ---------- Windows layer ----------
if have wine; then
    kv "WINE=installed" "$(wine --version 2>/dev/null || echo 'version unknown')"
    WINE_PREFIX="${WINEPREFIX:-$HOME/.wine}"
    if [ -d "$WINE_PREFIX" ]; then kv "WINE_PREFIX=present" "$WINE_PREFIX"; else kv "WINE_PREFIX=absent" "$WINE_PREFIX"; fi
else
    kv "WINE=absent" ""
    windows_fail "no-wine"
fi
if [ "$RUN_WINE" -eq 1 ]; then
    if ! have wine; then
        kv "WINE_EXEC=skipped" "wine is not installed"
    else
        TMPPREFIX=$(mktemp -d 2>/dev/null || echo /tmp/sakhros-wine-$$)
        RUNNER=""
        # xvfb-run needs xauth; without it wine runs headless anyway, which is the point.
        have xvfb-run && have xauth && RUNNER="xvfb-run -a"
        OUT=$(WINEPREFIX="$TMPPREFIX" WINEDEBUG=-all $RUNNER wine cmd /c echo SAKHROS_WINE_OK 2>&1)
        case "$OUT" in
            *SAKHROS_WINE_OK*) kv "WINE_EXEC=ok" "a Windows binary (cmd.exe) ran headlessly" ;;
            *) kv "WINE_EXEC=failed" "$(printf '%s' "$OUT" | tail -3 | tr '\n' ' ')"; windows_fail "wine-exec-failed" ;;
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
    [ "${MEM_MB:-0}" -lt 3500 ] && android_fail "memory-below-4GB-planning-floor"
fi
kv "DISK_FREE_MB=$(df -Pm /var 2>/dev/null | awk 'NR==2 {print $4}')" "on /var"
have lspci && kv "GPU=$(lspci -nn 2>/dev/null | grep -Ei 'vga|3d controller|display controller' | head -1)" "" || kv "GPU=unknown" "lspci not installed"

# ---------- verdicts ----------
printf '\n'
kv "ANDROID_READY=$ANDROID_OK" "${ANDROID_WHY:+reasons:$ANDROID_WHY}"
kv "WINDOWS_READY=$WINDOWS_OK" "${WINDOWS_WHY:+reasons:$WINDOWS_WHY}"
printf '# read-only unless --run-wine was passed: nothing was installed, started or changed\n'

[ "$ANDROID_OK" = yes ] && [ "$WINDOWS_OK" = yes ] && exit 0
exit 1
