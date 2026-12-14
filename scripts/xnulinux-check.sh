#!/bin/sh
# xnulinux-check.sh - can this machine run the macOS layer at all?
#
# Read-only. It answers one question, and on this project's target architecture the
# answer is no; the point of the script is to make that concrete rather than a sentence
# someone has to take on trust.
#
# Requirements checked, from https://github.com/AFK-surf/xnulinux (README, 2026-12-14):
#   arm64 Linux host, PAC (FEAT_PAuth), 4K pages, >= 16 GB RAM (8 GB reserved for XNU),
#   a Mac with Xcode to build the system disk, and a macOS 27 disk of your own.

set -u
kv() { printf '%-34s %s\n' "$1" "$2"; }

ARCH=$(uname -m 2>/dev/null || echo unknown)
kv "ARCH=$ARCH" ""
kv "KERNEL=$(uname -r 2>/dev/null || echo unknown)" ""

FAIL=0

case "$ARCH" in
    aarch64|arm64) kv "CHECK_ARCH=pass" "arm64" ;;
    *)
        kv "CHECK_ARCH=FAIL" "xnulinux runs XNU only inside an arm64 Linux kernel"
        FAIL=1
        ;;
esac

PAGESIZE=$(getconf PAGESIZE 2>/dev/null || echo unknown)
if [ "$PAGESIZE" = "4096" ]; then kv "CHECK_PAGE_SIZE=pass" "4096"; else kv "CHECK_PAGE_SIZE=FAIL" "$PAGESIZE (upstream requires 4K pages)"; FAIL=1; fi

if [ -r /proc/cpuinfo ]; then
    if grep -qiE '^Features.*\bpauth\b' /proc/cpuinfo 2>/dev/null; then
        kv "CHECK_PAC=pass" "FEAT_PAuth present"
    else
        kv "CHECK_PAC=FAIL" "no FEAT_PAuth in /proc/cpuinfo"
        FAIL=1
    fi
else
    kv "CHECK_PAC=unknown" "no /proc/cpuinfo"
fi

if [ -r /proc/meminfo ]; then
    MEMKB=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
    if [ "$((MEMKB / 1024))" -ge 16384 ]; then
        kv "CHECK_RAM=pass" "$((MEMKB / 1024)) MB"
    else
        kv "CHECK_RAM=FAIL" "$((MEMKB / 1024)) MB (upstream requires 16 GB, 8 GB reserved for XNU)"
        FAIL=1
    fi
fi

if [ -e /lib/firmware/xnu/kc.bin ]; then
    kv "CHECK_KERNEL_COLLECTION=present" "/lib/firmware/xnu/kc.bin"
else
    kv "CHECK_KERNEL_COLLECTION=absent" "linked from a macOS 27.2 kernelcache you must obtain yourself"
fi

kv "CHECK_DISPLAY_MODEL=note" "xnulinux gives Linux ONE framebuffer, not one surface per macOS window"

echo ""
if [ "$FAIL" -ne 0 ]; then
    kv "XNULINUX_USABLE=no" "this machine cannot run the macOS layer; the README says the same"
    exit 1
fi
kv "XNULINUX_USABLE=probably" "requirements pass; a macOS 27 disk made on a Mac is still required"
kv "STATUS=experimental" "no run of xnulinux has been reported on this project's hardware"
exit 0
