#!/bin/sh
# check-host.sh - read-only report on what this machine can run.
#
# It reads; it never writes, never installs and never needs root.
# Every check prints KEY=value lines so a run can be pasted into an issue.
#
# Status: verified on Linux x86_64 only. Anything it cannot determine prints unknown,
# because "unknown" is a true answer and "yes" would not be.

set -u

say() { printf '%s\n' "$*"; }
kv()  { printf '%-32s %s\n' "$1" "$2"; }
have() { command -v "$1" >/dev/null 2>&1; }

say "# SakhrOS host check"
say "# date: $(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo unknown)"
say ""

say "## Machine"
ARCH=$(uname -m 2>/dev/null || echo unknown)
kv "ARCH=$ARCH" ""
kv "KERNEL=$(uname -r 2>/dev/null || echo unknown)" ""
if [ -r /etc/os-release ]; then
    . /etc/os-release 2>/dev/null || true
    kv "DISTRO=${PRETTY_NAME:-unknown}" ""
fi
if [ -r /proc/meminfo ]; then
    MEMKB=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
    [ -n "${MEMKB:-}" ] && kv "MEM_TOTAL_MB=$((MEMKB / 1024))" ""
fi
kv "PAGE_SIZE=$(getconf PAGESIZE 2>/dev/null || echo unknown)" ""

say ""
say "## Init and session"
if [ -d /run/systemd/system ] || have systemctl; then
    kv "INIT=systemd" ""
elif have rc-service || [ -d /etc/runlevels ]; then
    kv "INIT=openrc" ""
else
    kv "INIT=unknown" ""
fi
kv "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}" ""
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    kv "WAYLAND=yes (WAYLAND_DISPLAY=$WAYLAND_DISPLAY)" ""
else
    kv "WAYLAND=no (WAYLAND_DISPLAY unset)" ""
fi

say ""
say "## CPU features relevant to the layers"
if [ -r /proc/cpuinfo ]; then
    FLAGS=$(awk -F: '/^flags|^Features/ {print $2; exit}' /proc/cpuinfo 2>/dev/null)
    case " $FLAGS " in *" pauth "*) kv "CPU_PAC=yes" "" ;; *) kv "CPU_PAC=no" "" ;; esac
    case "$ARCH" in
        x86_64) kv "CPU_ARCH_TARGET=x86_64 (Waydroid possible, macOS layer never)" "" ;;
        i?86)   kv "CPU_ARCH_TARGET=i686 (Waydroid possible, macOS layer never)" "" ;;
        aarch64|arm64) kv "CPU_ARCH_TARGET=arm64 (not this project's target)" "" ;;
        *)      kv "CPU_ARCH_TARGET=$ARCH (outside this project's target)" "" ;;
    esac
fi

say ""
say "## Kernel options Waydroid needs"
# Preference: /proc/config.gz, then /boot/config-<release>. Nothing else is guessed.
CFG=""
if [ -r /proc/config.gz ] && have zcat; then
    CFG=$(zcat /proc/config.gz 2>/dev/null)
elif [ -r "/boot/config-$(uname -r)" ]; then
    CFG=$(cat "/boot/config-$(uname -r)" 2>/dev/null)
fi
check_opt() {
    if [ -z "$CFG" ]; then
        kv "$1=unknown" "(no kernel config readable)"
        return
    fi
    line=$(printf '%s\n' "$CFG" | grep -E "^$1=" | head -1)
    if [ -n "$line" ]; then kv "$1=${line#*=}" ""; else kv "$1=not set" ""; fi
}
if [ -z "$CFG" ]; then
    say "# no /proc/config.gz and no /boot/config-\$(uname -r): kernel options below are unknown"
    say "# (enable CONFIG_IKCONFIG_PROC, or install the kernel package that ships its config)"
fi
check_opt CONFIG_ANDROID_BINDER_IPC
check_opt CONFIG_ANDROID_BINDERFS
check_opt CONFIG_PSI
check_opt CONFIG_NF_CT_NETLINK
check_opt CONFIG_BLK_DEV_LOOP
check_opt CONFIG_IPV6

say ""
say "## Binder driver"
BINDER="no"
if [ -e /dev/binder ] || [ -e /sys/fs/binder ] || [ -d /dev/binderfs ]; then
    BINDER="present"
elif have modinfo && modinfo binder_linux >/dev/null 2>&1; then
    BINDER="module available (binder_linux)"
elif have modinfo && modinfo rust_binder >/dev/null 2>&1; then
    BINDER="module available (rust_binder)"
fi
kv "BINDER=$BINDER" ""

say ""
say "## GPU"
if have lspci; then
    lspci -nn 2>/dev/null | grep -Ei 'vga|3d controller|display controller' | sed 's/^/GPU=/' || say "GPU=none detected"
else
    say "GPU=unknown (lspci not installed)"
fi

say ""
say "## Verdicts"
# Waydroid: needs Wayland, binder, memory, and an x86-ish arch.
W_REASONS=""
W_OK=yes
[ "$ARCH" = "x86_64" ] || [ "$ARCH" = "i686" ] || { W_OK=no; W_REASONS="$W_REASONS arch:$ARCH"; }
[ -n "${WAYLAND_DISPLAY:-}" ] || { W_OK=no; W_REASONS="$W_REASONS no-wayland-session"; }
[ "$BINDER" = "no" ] && { W_OK=no; W_REASONS="$W_REASONS no-binder-driver"; }
if [ -n "${MEMKB:-}" ] && [ "$((MEMKB / 1024))" -lt 3500 ]; then
    W_OK=no; W_REASONS="$W_REASONS memory-below-4GB-planning-floor"
fi
kv "WAYDROID_READY=$W_OK" "${W_REASONS:+reasons:$W_REASONS}"

# xnulinux: arm64 + PAC + 4K pages + 16 GB. Never true on this project's target.
X_OK=no
X_WHY="x86 target has no xnulinux; upstream supports arm64 only"
case "$ARCH" in
    aarch64|arm64)
        X_WHY=""
        X_OK=yes
        X_WHY="arm64 host; upstream also needs PAC, 4K pages, >=16GB RAM and a macOS 27 disk made on a Mac"
        ;;
esac
kv "MACOS_LAYER_AVAILABLE=$X_OK" "$X_WHY"

say ""
say "# This script read only. It installed nothing and changed nothing."
