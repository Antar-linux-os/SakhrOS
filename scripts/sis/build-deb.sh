#!/bin/sh
# build-deb.sh <tag> <arch> - build the SiS module from the XLibre fork and package it, inside a Debian container.
# Run it in the container whose Debian release matches the target: the module is built against that release's
# xserver-xorg-dev, and the .deb is only evidence once it loads into that release's X server.
set -eux
TAG=$1
ARCH=$2
apt-get update
apt-get install -y --no-install-recommends \
    ca-certificates git build-essential autoconf automake libtool pkg-config \
    xutils-dev xorg-dev xserver-xorg-dev libdrm-dev dpkg-dev xserver-xorg-core
git clone --depth 1 --branch "$TAG" https://github.com/X11Libre/xf86-video-sis /src/sis
cd /src/sis
autoreconf -fi >/tmp/autoreconf.log 2>&1 || { echo AUTORECONF_FAILED; tail -40 /tmp/autoreconf.log; exit 1; }
./configure --prefix=/usr --with-xorg-module-dir=/usr/lib/xorg/modules/drivers >/tmp/configure.log 2>&1 \
    || { echo CONFIGURE_FAILED; tail -60 /tmp/configure.log; exit 1; }
make -j"$(nproc)" >/tmp/make.log 2>&1 || { echo MAKE_FAILED; tail -80 /tmp/make.log; exit 1; }
SO=$(find /src/sis -name '*_drv.so' | head -1)
test -n "$SO" || { echo NO_MODULE_PRODUCED; exit 1; }
file "$SO"
install -m0644 "$SO" /usr/lib/xorg/modules/drivers/sis_drv.so
# Does the server actually load it? No SiS hardware here, so the run must end at "no screens found"; what matters
# is what happens before that, and the verdict line is the evidence.
cat > /tmp/sis.conf <<'CONF'
Section "Device"
    Identifier "sis0"
    Driver "sis"
EndSection
Section "Screen"
    Identifier "screen0"
    Device "sis0"
EndSection
CONF
set +e
XORG_BIN=$(command -v X || echo /usr/lib/xorg/Xorg)
timeout 25 "$XORG_BIN" :99 -config /tmp/sis.conf -logfile /tmp/X.log -noreset -novtswitch -sharevts
set -e
grep -nE 'sis|ABI|mismatch|Failed to load' /tmp/X.log | head -40 || true
if grep -qiE 'Failed to load module "sis"|module.*ABI.*(mismatch|does not match)' /tmp/X.log; then
    echo 'VERDICT=ABI_OR_LOAD_FAILURE'
elif grep -qiE 'Loading /usr/lib/xorg/modules/drivers/sis_drv\.so|Module sis:' /tmp/X.log; then
    echo 'VERDICT=MODULE_LOADED'
else
    echo 'VERDICT=NO_EVIDENCE'
fi
VER=$(echo "$TAG" | sed 's/^xlibre-xf86-video-sis-//')
ROOT=/tmp/deb/xserver-xorg-video-sis
install -d "$ROOT/DEBIAN" "$ROOT/usr/lib/xorg/modules/drivers" "$ROOT/usr/share/doc/xserver-xorg-video-sis"
install -m0644 "$SO" "$ROOT/usr/lib/xorg/modules/drivers/sis_drv.so"
cp /src/sis/README "$ROOT/usr/share/doc/xserver-xorg-video-sis/README"
cp /src/sis/COPYING "$ROOT/usr/share/doc/xserver-xorg-video-sis/copyright"
if [ -d /src/sis/man ]; then
    install -d "$ROOT/usr/share/man/man4"
    cp /src/sis/man/*.4 "$ROOT/usr/share/man/man4/" 2>/dev/null || true
fi
printf '%s\n' \
    'Package: xserver-xorg-video-sis' \
    "Version: 1:${VER}+xlibre-1" \
    "Architecture: $ARCH" \
    'Maintainer: SakhrOS build <build@sakhros.invalid>' \
    'Section: x11' \
    'Priority: optional' \
    'Depends: xserver-xorg-core (>= 2:21.1)' \
    'Description: Xorg video driver for the SiS 330 (Xabre) and the 300/315/340 series' \
    ' Built unpatched from the XLibre fork of xf86-video-sis.' \
    ' Debian removed its own xserver-xorg-video-sis in 2013 as unmaintained.' \
    > "$ROOT/DEBIAN/control"
install -d /out
dpkg-deb --build --root-owner-group "$ROOT" "/out/xserver-xorg-video-sis_${VER}+xlibre-1_${ARCH}.deb"
ls -l /out/
