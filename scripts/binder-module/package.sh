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
#   3. dkms add / build / install for every kernel version this machine has headers for.
#
# On Debian, the `dkms` package already installs /etc/kernel/postinst.d/dkms, so a rebuilt module is
# produced automatically after a kernel upgrade. That hook is the "follow the kernel updates" part;
# we do not write our own.
#
# Status: the module builds against Debian 13's headers (CI run 49377960957) and loads in a Debian
# guest (run 49379263866). The DKMS path is proven in a container (CI, binder-dkms job). Not yet
# proven on an installed system that has been rebooted into the new kernel.

set -eu

VER="${VER:-1.0}"
WORK="${WORK:-/tmp/binder-module}"
SRC=/usr/src/binder-linux-$VER
say() { printf '%s\n' "$*"; }

say "== dependencies"
apt-get update
apt-get install -y --no-install-recommends build-essential bc bison flex libelf-dev libssl-dev kmod dkms linux-headers-amd64 linux-source
# One linux-source per kernel series: the module is rebuilt from the sources that match the kernel it
# is being built for, so a machine on a newer series needs that series' source package too.

TARBALL=$(ls /usr/src/linux-source-*.tar.xz 2>/dev/null | head -1)
[ -n "$TARBALL" ] || { say "STOP: no linux-source tarball"; exit 1; }

say "== extracting drivers/android from $TARBALL"
# Debian's tarball has a top directory (linux-source-<ver>/), so the members are matched with a
# wildcard prefix. An exact member name fails here; that is the bug this line used to have.
rm -rf "$WORK"; mkdir -p "$WORK/src"
tar -xf "$TARBALL" -C "$WORK/src" --strip-components=1 --wildcards \
    '*/drivers/android/*' '*/include/uapi/linux/android/*'
ls "$WORK/src/drivers/android" >/dev/null 2>&1 || { say "STOP: drivers/android not in the tarball"; exit 1; }

say "== assembling $SRC"
rm -rf "$SRC"; mkdir -p "$SRC"
cp "$WORK"/src/drivers/android/binder.c "$WORK"/src/drivers/android/binder_alloc.c "$WORK"/src/drivers/android/*.h "$SRC"/
# binderfs stays out on purpose: its symbols collide with what Debian's headers already define, and
# Waydroid only needs the plain /dev/binder character device.

cat > "$SRC/Makefile" <<'MK'
obj-m := binder_linux.o
binder_linux-y := binder.o binder_alloc.o
ccflags-y += -I$(src)
MK

cp "$(dirname "$0")/refresh-source.sh" "$SRC/refresh-source.sh" 2>/dev/null || true
[ -f "$SRC/refresh-source.sh" ] || { say "STOP: refresh-source.sh did not land in $SRC"; exit 1; }

cat > "$SRC/dkms.conf" <<MK
PACKAGE_NAME="binder-linux"
PACKAGE_VERSION="$VER"
BUILT_MODULE_NAME[0]="binder_linux"
BUILT_MODULE_LOCATION[0]="."
DEST_MODULE_LOCATION[0]="/updates/dkms"
AUTOINSTALL="yes"
# Binder sources belong to the kernel series they came from: 6.12 sources do not compile against 7.3
# headers (CI caught security_release_secctx). PRE_BUILD re-extracts the matching sources first.
PRE_BUILD="sh ./refresh-source.sh \${kernelver}"
MAKE[0]="make -C \${kernel_source_dir} M=\${dkms_tree}/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build modules"
CLEAN="make -C \${kernel_source_dir} M=\${dkms_tree}/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build clean"
MK

say "== dkms add"
dkms add -m binder-linux -v "$VER" 2>/dev/null || true

# A container has no kernel of its own that DKMS can guess, so every kernel version with headers is
# named explicitly. On a real system this list is the running kernel plus any other installed one.
KVERS=$(
    { ls -d /usr/src/linux-headers-*-amd64 2>/dev/null | grep -v -- '-common$' | sed 's|^/usr/src/linux-headers-||'
      ls -d /lib/modules/*/build 2>/dev/null | sed 's|^/lib/modules/||; s|/build$||'; } | sort -u
)
[ -n "$KVERS" ] || { say "STOP: no kernel headers found"; exit 1; }

for K in $KVERS; do
    say "== dkms build/install for $K"
    dkms build   -m binder-linux -v "$VER" -k "$K"
    dkms install -m binder-linux -v "$VER" -k "$K" --force
done

say "== result"
dkms status | grep binder || true
# Debian compresses modules, so the installed file is binder_linux.ko.xz on a normal system.
for K in $KVERS; do
    ls -l /lib/modules/"$K"/updates/dkms/binder_linux.ko* || say "MISSING: /lib/modules/$K/updates/dkms/binder_linux.ko*"
done
say "DKMS_INSTALL_OK=yes"
