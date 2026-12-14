#!/bin/sh
# package.sh - install the binder driver as a DKMS module that follows Debian's kernel updates.
#
# Decision (owner, 2026-12-14): a DKMS-style module, not our own kernel image, because the module
# follows Debian's kernel updates instead of us chasing them forever.
#
# One package per kernel series. Binder sources belong to the kernel they came from: the 6.12 sources
# do not compile against 7.3 headers (CI caught `security_release_secctx`, whose signature changed).
# So this builds binder-linux-<series> from linux-source-<series>.tar.xz, and dkms.conf carries
# BUILD_EXCLUSIVE_KERNEL so that DKMS skips the package on a kernel of another series instead of
# building it against an API it does not match. Predictable, and it fails loudly only when it is
# actually wrong.
#
# Usage:
#   sh scripts/binder-module/package.sh                 # series of the running kernel
#   SERIES=7.3 sh scripts/binder-module/package.sh      # a named series (needs its headers installed)
#
# On Debian, the `dkms` package installs /etc/kernel/postinst.d/dkms, so a rebuilt module is produced
# automatically after a kernel upgrade of the same series. That hook is the "follow the kernel
# updates" part; we do not write our own.
#
# Status: proven to build, install through DKMS, and rebuild through the postinst hook for a kernel
# package install (CI, binder-dkms job). Proven to load in a guest (binder-load, binderfs-load).
set -eu

WORK="${WORK:-/tmp/binder-module}"
say() { printf '%s\n' "$*"; }

say "== dependencies"
apt-get update
apt-get install -y --no-install-recommends \
    build-essential bc bison flex libelf-dev libssl-dev kmod dkms

SERIES="${SERIES:-$(uname -r | cut -d. -f1,2)}"
case "$SERIES" in
    [0-9]*.[0-9]*) ;;
    *) say "STOP: cannot read a kernel series from '$SERIES'"; exit 1 ;;
esac
say "== series: $SERIES"

# Install a package, falling back to trixie-backports when that suite is configured. The headers and
# the source package of a series live in whichever suite carries that series: trixie has 6.12,
# trixie-backports has 7.3 and later.
apt_try() {
    apt-get install -y --no-install-recommends "$@" && return 0
    if grep -q . /etc/apt/sources.list.d/backports.list 2>/dev/null; then
        apt-get install -y --no-install-recommends -t trixie-backports "$@" && return 0
    fi
    return 1
}
have_headers() { ls -d /usr/src/linux-headers-"$SERIES".*-amd64 >/dev/null 2>&1; }

if ! have_headers; then
    apt_try "linux-headers-$SERIES-amd64" || true
fi
if ! have_headers; then
    apt-get install -y --no-install-recommends linux-headers-amd64 || true
fi
# A series metapackage like linux-headers-7.3-amd64 does not exist on amd64; the headers come from
# linux-headers-amd64 in whichever suite carries that series, so that one is installed explicitly from
# backports when the plain install was a no-op (it already has the stable kernel's headers).
if ! have_headers; then
    if grep -q . /etc/apt/sources.list.d/backports.list 2>/dev/null; then
        apt-get install -y --no-install-recommends -t trixie-backports linux-headers-amd64 || true
    fi
fi
have_headers || { say "STOP: no headers for a $SERIES kernel (apt install linux-headers-$SERIES-amd64, or linux-headers-amd64 from backports)"; exit 1; }

apt_try "linux-source-$SERIES" \
    || { say "STOP: no linux-source-$SERIES. trixie carries linux-source-6.12; trixie-backports carries linux-source-7.3 and later."; exit 1; }

TARBALL=$(ls /usr/src/linux-source-"$SERIES".tar.xz 2>/dev/null | head -1)
[ -n "$TARBALL" ] || { say "STOP: no /usr/src/linux-source-$SERIES.tar.xz"; exit 1; }
VER=$(dpkg-query -W -f='${Version}' "linux-source-$SERIES" 2>/dev/null | sed 's/[^0-9.].*$//')
[ -n "$VER" ] || VER="1.0"
NAME="binder-linux-$SERIES"
# DKMS looks for the source at /usr/src/<package>-<version>.
SRC="/usr/src/$NAME-$VER"
say "== package: $NAME $VER, sources: $TARBALL"

say "== extracting drivers/android"
rm -rf "$WORK"; mkdir -p "$WORK/src"
tar -xf "$TARBALL" -C "$WORK/src" --strip-components=1 --wildcards \
    '*/drivers/android/*' '*/include/uapi/linux/android/*'
[ -f "$WORK/src/drivers/android/binder.c" ] || { say "STOP: no binder.c in $TARBALL"; exit 1; }

say "== assembling $SRC"
rm -rf "$SRC"; mkdir -p "$SRC"
cp "$WORK"/src/drivers/android/binder.c "$WORK"/src/drivers/android/binder_alloc.c "$WORK"/src/drivers/android/*.h "$SRC"/

# The module's object list comes from the kernel's own drivers/android/Makefile, so a kernel that
# splits binder into more files than 6.12 did still builds. binderfs is added on top: Debian's own
# module has CONFIG_ANDROID_BINDERFS unset and offers one device, while Waydroid wants binder, hwbinder
# and vndbinder.
OBJS=$(sed -n 's/^binder_linux-y[[:space:]]*+=[[:space:]]*//p' "$WORK/src/drivers/android/Makefile" 2>/dev/null | tr '\n' ' ')
[ -n "$OBJS" ] || OBJS="binder.o binder_alloc.o"
say "== objects from the kernel's Makefile: $OBJS"

if [ "${WITH_BINDERFS:-1}" = "1" ]; then
    cp "$WORK"/src/drivers/android/binderfs.c "$SRC"/
    OBJS="$OBJS binderfs.o"
    cat > "$SRC/Makefile" <<MK
obj-m := binder_linux.o
binder_linux-y := $OBJS
ccflags-y += -I\$(src) -DCONFIG_ANDROID_BINDERFS
MK
else
    cat > "$SRC/Makefile" <<MK
obj-m := binder_linux.o
binder_linux-y := $OBJS
ccflags-y += -I\$(src)
MK
fi

cat > "$SRC/dkms.conf" <<MK
PACKAGE_NAME="$NAME"
PACKAGE_VERSION="$VER"
BUILT_MODULE_NAME[0]="binder_linux"
BUILT_MODULE_LOCATION[0]="."
DEST_MODULE_LOCATION[0]="/updates/dkms"
AUTOINSTALL="yes"
# Only kernels of this series. A kernel of another series gets this package skipped, not a build
# against an API it does not match.
BUILD_EXCLUSIVE_KERNEL="^${SERIES}\."
MAKE[0]="make -C \${kernel_source_dir} M=\${dkms_tree}/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build modules"
CLEAN="make -C \${kernel_source_dir} M=\${dkms_tree}/\${PACKAGE_NAME}/\${PACKAGE_VERSION}/build clean"
MK

say "== dkms add"
dkms add -m "$NAME" -v "$VER" 2>/dev/null || true

# Only kernels of this series: a container has no kernel of its own that DKMS can guess, and building
# this package for another series is the mistake BUILD_EXCLUSIVE_KERNEL exists to prevent.
KVERS=$(
    { ls -d /usr/src/linux-headers-"$SERIES".*-amd64 2>/dev/null | grep -v -- '-common$' | sed 's|^/usr/src/linux-headers-||'
      ls -d /lib/modules/"$SERIES".*/build 2>/dev/null | sed 's|^/lib/modules/||; s|/build$||'; } | sort -u
)
[ -n "$KVERS" ] || { say "STOP: no headers for a $SERIES kernel. apt install linux-headers-$SERIES-amd64 (backports for 7.3)."; exit 1; }

for K in $KVERS; do
    say "== dkms build/install for $K"
    dkms build   -m "$NAME" -v "$VER" -k "$K" || {
        say "BUILD_FAILED for $K; the compiler said:"
        tail -40 "/var/lib/dkms/$NAME/$VER/build/make.log" || true
        exit 1
    }
    dkms install -m "$NAME" -v "$VER" -k "$K" --force
done

say "== result"
dkms status | grep binder || true
# Debian compresses modules, so the installed file is binder_linux.ko.xz on a normal system.
for K in $KVERS; do
    ls -l /lib/modules/"$K"/updates/dkms/binder_linux.ko* || say "MISSING: /lib/modules/$K/updates/dkms/binder_linux.ko*"
done
say "DKMS_INSTALL_OK=yes"
