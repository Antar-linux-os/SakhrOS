#!/bin/sh
# package.sh - install the binder driver as a DKMS module that follows Debian's kernel updates.
#
# Decision (owner, 2026-12-14): a DKMS-style module, not our own kernel image, because the module
# follows Debian's kernel updates instead of us chasing them forever.
#
# What this does:
#   1. extracts drivers/android from Debian's own linux-source tarball (never vendored here: the
#      kernel is GPL-2.0-only, this project is GPL-3.0, so the module is built from Debian's source
#      and shipped as its own package);
#   2. assembles /usr/src/binder-linux-<version> with a Makefile and a dkms.conf;
#   3. dkms add / build / install for the running kernel.
#
# On Debian, the `dkms` package already installs /etc/kernel/postinst.d/dkms, so a rebuilt module is
# produced automatically after a kernel upgrade. That hook is the "follow the kernel updates" part;
# we do not write our own.
#
# Status: the module builds against Debian 13's headers (CI run 49377960957). The DKMS install path
# is written and reviewed but has not been run on a booted system.

set -eu

VER="${VER:-1.0}"
WORK="${WORK:-/tmp/binder-module}"
SRC=/usr/src/binder-linux-$VER
say() { printf '%s\n' "$*"; }

say "== dependencies"
apt-get update
apt-get install -y --no-install-recommends build-essential bc bison flex libelf-dev libssl-dev kmod dkms linux-headers-amd64 linux-source

TARBALL=$(ls /usr/src/linux-source-*.tar.xz 2>/dev/null | head -1)
[ -n "$TARBALL" ] || { say "STOP: no linux-source tarball"; exit 1; }

say "== extracting drivers/android from $TARBALL"
rm -rf "$WORK"; mkdir -p "$WORK/src"
tar -xf "$TARBALL" -C "$WORK/src" --strip-components=1 'drivers/android' 'include/uapi/linux/android'

say "== assembling $SRC"
rm -rf "$SRC"; mkdir -p "$SRC"
cp "$WORK"/src/drivers/android/binder.c "$WORK"/src/drivers/android/binder_alloc.c "$WORK"/src/drivers/android/*.h "$SRC"/

cat > "$SRC/Makefile" <<'MK'
obj-m := binder_linux.o
binder_linux-y := binder.o binder_alloc.o
ccflags-y += -I$(src)
MK

cat > "$SRC/dkms.conf" <<MK
PACKAGE_NAME="binder-linux"
PACKAGE_VERSION="$VER"
BUILT_MODULE_NAME[0]="binder_linux"
BUILT_MODULE_LOCATION[0]="."
DEST_MODULE_LOCATION[0]="/updates/dkms"
AUTOINSTALL="yes"
MAKE[0]="make -C \${kernel_source_dir} M=\$dkms_tree/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build modules"
CLEAN="make -C \${kernel_source_dir} M=\$dkms_tree/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build clean"
MK

say "== dkms add / build / install"
dkms add -m binder-linux -v "$VER" || true
dkms build -m binder-linux -v "$VER"
dkms install -m binder-linux -v "$VER" --force

say "== result"
dkms status | grep binder || true
modinfo binder_linux | head -10 || true
say "NEXT: modprobe binder_linux, then sh scripts/preflight.sh --load-binder"
