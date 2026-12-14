#!/bin/sh
# refresh-source.sh - put the binder sources for a given kernel version into the DKMS build directory.
#
# Why this exists: the Android binder code changes with the kernel it lives in. Sources from 6.12 do
# not compile against 7.3 headers - CI proved it with `security_release_secctx`, whose signature
# changed. So the module is built from the linux-source tarball that matches the kernel being built
# for, and this script runs as DKMS's PRE_BUILD inside the build directory.
#
# Usage (DKMS calls it with the kernel version it is building for):
#   sh refresh-source.sh 7.3.4+deb13-amd64
#
# It needs /usr/src/linux-source-<series>.tar.xz, series being the kernel's major.minor. Debian
# ships those packages (linux-source-6.12, linux-source-7.3, ...). If the matching one is missing the
# script says so and exits non-zero, rather than building sources for a kernel they do not match.
set -eu

KVER="${1:-}"
[ -n "$KVER" ] || { echo "refresh-source: no kernel version given"; exit 1; }

SERIES=$(printf '%s' "$KVER" | sed -n 's/^\([0-9]*\.[0-9]*\).*/\1/p')
[ -n "$SERIES" ] || { echo "refresh-source: cannot read a series from '$KVER'"; exit 1; }

TARBALL="/usr/src/linux-source-$SERIES.tar.xz"
if [ ! -f "$TARBALL" ]; then
    echo "refresh-source: $TARBALL is missing."
    echo "refresh-source: install the kernel source that matches $KVER: apt install linux-source-$SERIES"
    echo "refresh-source: (trixie-backports carries linux-source-7.3; trixie carries linux-source-6.12)"
    exit 1
fi

echo "refresh-source: using $TARBALL for kernel $KVER"
rm -f binder.c binder_alloc.c binderfs.c *.h
tar -xf "$TARBALL" --strip-components=1 --wildcards \
    '*/drivers/android/*' '*/include/uapi/linux/android/*' 2>/dev/null || {
    echo "refresh-source: extraction from $TARBALL failed"; exit 1; }

# The tarball's paths keep their directory prefix, so the files land under ./drivers/android.
if [ -f drivers/android/binder.c ]; then
    mv drivers/android/* . 2>/dev/null || true
    rm -rf drivers include
fi
[ -f binder.c ] || { echo "refresh-source: no binder.c after extraction"; exit 1; }
echo "refresh-source: binder.c $(wc -l < binder.c) lines from $SERIES"
