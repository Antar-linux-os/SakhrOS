#!/bin/sh
# build.sh - build the Android binder driver as a module against the Debian kernel we ship.
#
# Why: Debian's kernel is built with `# CONFIG_ANDROID_BINDER_IPC is not set`, and Waydroid cannot
# start without a binder driver. The decision (owner, 2026-12-14) is a DKMS-style module that follows
# Debian's kernel updates, rather than shipping our own kernel image.
#
# The sources are Debian's own kernel sources, extracted at build time - not vendored in this
# repository, because the kernel is GPL-2.0-only and this project is GPL-3.0: we build a module from
# Debian's source and ship it as its own package, and we do not mix the two in one work.
#
# Usage:
#   sh scripts/binder-module/build.sh            # build for the running kernel
#   KVER=6.12.117-amd64 sh scripts/binder-module/build.sh
#   WITH_BINDERFS=1 sh scripts/binder-module/build.sh    # also provide /dev/binderfs
#
# WITH_BINDERFS matters: Debian's shipped module has CONFIG_ANDROID_BINDERFS unset, so it offers only
# /dev/binder. Waydroid needs binder,hwbinder and vndbinder to exist for its multi-device setup, which
# is what binderfs provides. That is the reason our own module is worth keeping even though Debian now
# ships binder.
#
# Status: proven to BUILD in CI against Debian 13's kernel headers. NOT yet proven to LOAD on a
# booted Debian system - that is the next step and it needs hardware.

set -eu

KVER="${KVER:-$(uname -r)}"
WITH_BINDERFS="${WITH_BINDERFS:-0}"
WORK="${WORK:-/tmp/binder-module}"
say() { printf '%s\n' "$*"; }

# 1. Toolchain, kernel headers and Debian's kernel source for drivers/android.
say "== installing build dependencies"
apt-get update
apt-get install -y --no-install-recommends \
    build-essential bc bison flex libelf-dev libssl-dev kmod \
    linux-headers-amd64 linux-source

# 2. Find the headers tree to build against: the running kernel if it has one (a real system),
#    otherwise the headers package we just installed (a container, which is how CI proves the build).
KBUILD="/lib/modules/$KVER/build"
if [ ! -d "$KBUILD" ]; then
    for d in /usr/src/linux-headers-*; do
        case "$d" in *-common) continue ;; esac
        KBUILD="$d"
    done
fi
[ -d "$KBUILD" ] || { say "STOP: no kernel headers tree found"; exit 1; }
case "$KBUILD" in
    /lib/modules/*/build) KVER=$(printf '%s' "$KBUILD" | sed 's|^/lib/modules/||; s|/build$||') ;;
    *)                    KVER=$(basename "$KBUILD" | sed 's/^linux-headers-//') ;;
esac
say "== kernel: $KVER"
say "== kbuild: $KBUILD"
say "== work:   $WORK"

SRC_TARBALL=$(ls /usr/src/linux-source-*.tar.xz 2>/dev/null | head -1)
[ -n "$SRC_TARBALL" ] || { say "STOP: no /usr/src/linux-source-*.tar.xz (apt install linux-source)"; exit 1; }
say "== source: $SRC_TARBALL"

rm -rf "$WORK"; mkdir -p "$WORK/src"
tar -xf "$SRC_TARBALL" -C "$WORK/src" --strip-components=1 \
    --wildcards '*/drivers/android/*' '*/include/uapi/linux/android/*' 2>/dev/null || \
tar -xf "$SRC_TARBALL" -C "$WORK/src" --strip-components=1 'drivers/android' 'include/uapi/linux/android'

ls "$WORK/src/drivers/android" || { say "STOP: drivers/android not found in the source tarball"; exit 1; }

# 2. A standalone module build. kbuild reads a file named `Makefile` in the module directory, so the
#    sources move into their own directory with one.
mkdir -p "$WORK/build"
cp "$WORK"/src/drivers/android/binder.c "$WORK"/src/drivers/android/binder_alloc.c \
   "$WORK"/src/drivers/android/*.h "$WORK/build"/ 2>/dev/null || true
if [ "$WITH_BINDERFS" = "1" ]; then
    cp "$WORK"/src/drivers/android/binderfs.c "$WORK/build"/ 2>/dev/null || {
        say "STOP: no binderfs.c in the source tarball"; exit 1; }
    cat > "$WORK/build/Makefile" <<'MK'
obj-m := binder_linux.o
binder_linux-y := binder.o binder_alloc.o binderfs.o
ccflags-y += -I$(src) -DCONFIG_ANDROID_BINDERFS
MK
else
    cat > "$WORK/build/Makefile" <<'MK'
obj-m := binder_linux.o
binder_linux-y := binder.o binder_alloc.o
ccflags-y += -I$(src)
MK
fi

say "== sources:"
ls "$WORK/build" | head -20

say "== building"
make -C "$KBUILD" M="$WORK/build" CONFIG_ANDROID_BINDER_IPC=m modules

say "== result"
ls -l "$WORK"/build/*.ko
say "BUILT_OK=$(ls "$WORK"/build/*.ko | head -1)"
