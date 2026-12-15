#!/bin/sh
# guest-run.sh - boot a real Debian rootfs under QEMU (TCG, no KVM on these runners) and run one test
# inside it, on the guest's own kernel.
#
#   MODE=waydroid sh scripts/binder-module/guest-run.sh   # waydroid init, with stage timings
#   MODE=dkms     sh scripts/binder-module/guest-run.sh   # DKMS install, then a kernel-upgrade rebuild
#
# Why a whole guest: a container runs the host's kernel, so neither insmod nor a DKMS rebuild against
# the running kernel means anything there. The guest is a debootstrap of Debian 13 with Debian's own
# kernel, its own module tree and its own init, which is the closest thing to a user's machine that CI
# can give us. Everything is slow under TCG; the point is to measure how slow, not to guess.
#
# Honest limits: no KVM, so these are emulator times and a real machine is far faster. The guest has no
# GPU, so this proves the userspace side of Waydroid starting, not that Android draws a window.
#
# -cpu max is not optional: QEMU's default TCG model (qemu64) has no SSSE3, and Waydroid refuses to
# start without it - "ERROR: x86/x86_64 CPU must support SSSE3!". Measured in CI run 49382558028.
set -eu

MODE="${MODE:-waydroid}"
WORK="${WORK:-/tmp/guest-$MODE}"
ROOT="$WORK/rootfs"
IMG="$WORK/rootfs.img"
LOG="$WORK/qemu.log"
# The guest is a test, not a service: if it is still running after this, it is stuck and the job should
# say so rather than sit in the queue for hours.
GUEST_TIMEOUT="${GUEST_TIMEOUT:-2700}"
say() { printf '%s\n' "$*"; }

case "$MODE" in
    waydroid|dkms|dex) ;;
    *) say "STOP: MODE must be waydroid, dkms or dex"; exit 1 ;;
esac

say "== dependencies"
apt-get update
apt-get install -y --no-install-recommends \
    ca-certificates debootstrap e2fsprogs kmod xz-utils cpio busybox-static \
    qemu-system-x86 \
    build-essential bc bison flex libelf-dev libssl-dev \
    linux-image-amd64 linux-headers-amd64 linux-source dkms

# 1. The guest kernel. Debian's linux-image postinst skips writing /boot/vmlinuz inside a container,
#    so the kernel comes out of the package when /boot has nothing.
KERNEL=$(ls /boot/vmlinuz-* 2>/dev/null | head -1 || true)
KV=$(ls -d /usr/src/linux-headers-*-amd64 2>/dev/null | sed 's|.*linux-headers-||' | grep -v common | head -1)
[ -n "$KV" ] || { say "STOP: no kernel headers"; exit 1; }
if [ -z "${KERNEL:-}" ]; then
    say "== no /boot/vmlinuz (container): extracting from the package"
    ( cd /tmp && apt-get download "linux-image-$KV" >/dev/null 2>&1 ) || true
    DEB=$(ls /tmp/linux-image-*.deb 2>/dev/null | head -1)
    [ -n "$DEB" ] || { say "STOP: could not download linux-image-$KV"; exit 1; }
    rm -rf /tmp/kimg; mkdir -p /tmp/kimg; dpkg-deb -x "$DEB" /tmp/kimg
    KERNEL=$(ls /tmp/kimg/boot/vmlinuz-* 2>/dev/null | head -1)
fi
[ -n "${KERNEL:-}" ] || { say "STOP: no kernel image"; exit 1; }
say "== guest kernel: $KERNEL ($KV)"

INITRD=$(ls /boot/initrd.img-* 2>/dev/null | head -1 || true)
if [ -z "${INITRD:-}" ]; then
    say "== no /boot/initrd (container): generating one, since ext4 and virtio are modules"
    mkdir -p "$WORK"
    INITRD="$WORK/initrd.img"
    mkinitramfs -o "$INITRD" "$KV"
fi
say "== guest initramfs: $INITRD"

# 2. The rootfs: a plain Debian 13, installed by Debian's own installer for Debian's own packages.
say "== debootstrap trixie into $ROOT"
rm -rf "$ROOT"; mkdir -p "$WORK"
debootstrap --variant=minbase --include=ca-certificates,kmod,xz-utils,busybox-static,iproute2 \
    trixie "$ROOT" http://deb.debian.org/debian

cp /etc/resolv.conf "$ROOT/etc/resolv.conf"
cat > "$ROOT/etc/apt/sources.list" <<'SL'
deb http://deb.debian.org/debian trixie main
deb http://deb.debian.org/debian-security trixie-security main
SL
mkdir -p "$ROOT/etc/apt/sources.list.d"
echo 'deb http://deb.debian.org/debian trixie-backports main' > "$ROOT/etc/apt/sources.list.d/backports.list"
chroot "$ROOT" apt-get update

say "== installing the test's packages into the rootfs (on the host, at host speed)"
case "$MODE" in
    waydroid)
        chroot "$ROOT" apt-get install -y --no-install-recommends \
            iputils-ping curl ca-certificates weston dbus
        chroot "$ROOT" apt-get install -y --no-install-recommends -t trixie-backports waydroid
        ;;
    dkms)
        chroot "$ROOT" apt-get install -y --no-install-recommends \
            dkms build-essential bc bison flex libelf-dev libssl-dev "linux-headers-$KV"
        ;;
    dex)
        # The desktop gate needs the session, the pinned extensions and the same tools the container job uses.
        # Installed here on the host, at host speed; only the session itself runs under TCG.
        chroot "$ROOT" apt-get install -y --no-install-recommends \
            gnome-shell=48.7-0+deb13u2 gnome-shell-extensions=48.2-1 \
            gnome-shell-extension-dash-to-panel=68-2 gnome-shell-extension-appindicator=59-4 gnome-session-bin gnome-settings-daemon \
            nautilus gnome-terminal gnome-control-center gnome-software firefox-esr \
            xvfb x11-utils imagemagick xdotool dbus dbus-x11 dconf-cli \
            libgl1-mesa-dri libegl1 libgles2 fonts-noto-core locales gettext gettext-base
        grep -qxF "ar_EG.UTF-8 UTF-8" "$ROOT/etc/locale.gen" || echo "ar_EG.UTF-8 UTF-8" >> "$ROOT/etc/locale.gen"
        chroot "$ROOT" locale-gen
        # A real user, so the gate runs in a logind session instead of as root with no session. Running the
        # shell as root gave "Could not get a proxy for user 0: User ID 0 is not logged in or lingering" and the
        # shell died about 47 s in (guest run 49500396290) - the same failure the container has, for a
        # different reason.
        chroot "$ROOT" useradd -m -s /bin/sh sakhr || true
        ;;
esac

# The guest needs its own module tree: Debian compresses modules and modprobe needs modules.dep.
mkdir -p "$ROOT/lib/modules"
cp -a "/lib/modules/$KV" "$ROOT/lib/modules/" || true

# 3. Our module, built on the host for the guest kernel: the fallback where Debian ships none, and the
#    thing DKMS installs in dkms mode.
say "== building our module for $KV, with binderfs: it is the default now"
KVER="$KV" WITH_BINDERFS=1 sh scripts/binder-module/build.sh >/dev/null
cp /tmp/binder-module/build/binder_linux.ko "$ROOT/root/binder_linux.ko"
# binderfs has no device nodes until something asks for one; the guest has no Android init, so this
# helper asks. Built static here, since the guest has no compiler.
gcc -static -O2 -o "$ROOT/root/binderfs-add" scripts/binder-module/binderfs-add.c

if [ "$MODE" = "dkms" ]; then
    say "== staging our DKMS source tree, as package.sh assembles it"
    GUEST_SERIES=$(printf '%s' "$KV" | cut -d. -f1,2)
    SERIES="$GUEST_SERIES" sh scripts/binder-module/package.sh >/dev/null 2>&1 \
        || say "WARN: package.sh on the host failed; staging what is there"
    STAGED=$(ls -d /usr/src/binder-linux-"$GUEST_SERIES"-* 2>/dev/null | head -1 || true)
    if [ -n "${STAGED:-}" ]; then
        cp -a "$STAGED" "$ROOT/usr/src/"
        printf '%s\n' "binder-linux-$GUEST_SERIES" > "$ROOT/root/dkms-name"
        sed -n 's/^PACKAGE_VERSION="\(.*\)"/\1/p' "$STAGED/dkms.conf" > "$ROOT/root/dkms-version"
    else
        say "STOP: no /usr/src/binder-linux-$GUEST_SERIES-<version> to stage"; exit 1
    fi
    say "== staging a second kernel, for the upgrade rebuild"
    mkdir -p "$ROOT/root/debs"
    chroot "$ROOT" apt-get install -y --download-only -t trixie-backports linux-image-amd64 linux-headers-amd64
    cp "$ROOT"/var/cache/apt/archives/*.deb "$ROOT/root/debs/" 2>/dev/null || true
    NEW=$(ls "$ROOT"/root/debs/ | sed -n 's/^linux-image-\([0-9][^_]*\)_amd64\.deb$/\1/p' | head -1)
    if [ -z "$NEW" ]; then
        # Not a failure: the upgrade-rebuild half needs a second kernel, and v0.1 ships only the
        # default series. The in-guest DKMS build is still worth proving on its own.
        say "NOTE: no second kernel staged (backports download produced nothing); the guest will prove"
        say "      the DKMS build and install for its own kernel, and say the upgrade half was skipped."
    fi
    [ -n "$NEW" ] && say "== second kernel: $NEW"
    [ -n "$NEW" ] && printf '%s\n' "$NEW" > "$ROOT/root/new-kernel-version"
    # The rebuild for the new kernel needs the source package of that kernel's series.
    if [ -n "$NEW" ]; then
        SERIES=$(printf '%s' "$NEW" | sed -n 's/^\([0-9]*\.[0-9]*\).*/\1/p')
        chroot "$ROOT" apt-get install -y --no-install-recommends -t trixie-backports "linux-source-$SERIES" \
            || say "WARN: no linux-source-$SERIES in the guest"
    fi
fi

if [ "$MODE" = "dex" ]; then
    # Our look, and the scripts that apply it, inside the guest at the same relative paths they have here, so
    # apply-dex.sh finds its own REPO_ROOT.
    say "== staging the theme and the desktop scripts into the guest"
    rm -rf "$ROOT/home/sakhr/sakhr"
    mkdir -p "$ROOT/home/sakhr/sakhr/scripts"
    cp -a theme "$ROOT/home/sakhr/sakhr/"
    cp -a desktop "$ROOT/home/sakhr/sakhr/"
    cp -a scripts/desktop "$ROOT/home/sakhr/sakhr/scripts/"
    cp "scripts/desktop/guest-init-dex.sh" "$ROOT/home/sakhr/guest-init.sh"
    chroot "$ROOT" chown -R sakhr:sakhr /home/sakhr
else
    cp "scripts/binder-module/guest-init-$MODE.sh" "$ROOT/root/guest-init.sh"
fi
if [ "$MODE" = "dex" ]; then
    chmod +x "$ROOT/home/sakhr/guest-init.sh"
else
    chmod +x "$ROOT/root/guest-init.sh"
fi

# The waydroid test runs as a systemd unit rather than as init: Waydroid's container is a systemd
# service, and `waydroid container start` talks to it, so a guest without systemd running answers
# "WayDroid container is not listening" no matter what else is right. Measured in CI run 151992746923.
SYSTEMD_BOOT=0
if { [ "$MODE" = "waydroid" ] || [ "$MODE" = "dex" ]; } && [ "${GUEST_SYSTEMD:-0}" = "1" ]; then
    SYSTEMD_BOOT=1
    mkdir -p "$ROOT/etc/systemd/system/multi-user.target.wants"
    if [ "$MODE" = "dex" ]; then
        cat > "$ROOT/etc/systemd/system/sakhros-test.service" <<'DEX_UNIT'
[Unit]
Description=SakhrOS desktop gate
After=dbus.service systemd-logind.service
Wants=dbus.service systemd-logind.service

[Service]
Type=oneshot
# User= plus PAMName=login is what makes logind treat this as a real session: without it the shell runs as
# root, logind answers "User ID 0 is not logged in or lingering", and the shell tears itself down.
User=sakhr
PAMName=login
Environment=HOME=/home/sakhr
Environment=XDG_RUNTIME_DIR=/run/user/1000
ExecStart=/home/sakhr/guest-init.sh
StandardOutput=journal+console
StandardError=journal+console
TTYPath=/dev/ttyS0
DEX_UNIT
    else
    cat > "$ROOT/etc/systemd/system/sakhros-test.service" <<'UNIT'
[Unit]
Description=SakhrOS guest test
After=multi-user.target network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/root/guest-init.sh
StandardOutput=journal+console
StandardError=journal+console
TTYPath=/dev/ttyS0

[Install]
WantedBy=multi-user.target
UNIT
    fi
    ln -sf /etc/systemd/system/sakhros-test.service \
        "$ROOT/etc/systemd/system/multi-user.target.wants/sakhros-test.service"
    if [ "$MODE" = "waydroid" ]; then
        ln -sf /usr/lib/systemd/system/waydroid-container.service \
            "$ROOT/etc/systemd/system/multi-user.target.wants/waydroid-container.service" 2>/dev/null || true
    fi
fi

# 4. One ext4 image, so the guest boots a normal root filesystem rather than an initramfs holding the
#    whole world in RAM. Debian's initramfs assembles it, the same way it would on a real machine.
SIZE=$(( $(du -sm "$ROOT" | cut -f1) + 8192 ))
say "== building the disk image (${SIZE}M)"
rm -f "$IMG"
truncate -s "${SIZE}M" "$IMG"
mkfs.ext4 -F -q -d "$ROOT" "$IMG"

APPEND="root=/dev/vda rw console=ttyS0 panic=-1"
[ "$SYSTEMD_BOOT" = "1" ] && APPEND="$APPEND systemd.unit=multi-user.target systemd.mask=getty@tty1.service"
say "== booting the guest under QEMU (TCG), timeout ${GUEST_TIMEOUT}s; append: $APPEND"
set +e
timeout "$GUEST_TIMEOUT" qemu-system-x86_64 \
    -kernel "$KERNEL" -initrd "$INITRD" \
    -append "$APPEND" \
    -drive file="$IMG",format=raw,if=virtio,cache=unsafe \
    -netdev user,id=n0 -device virtio-net-pci,netdev=n0 \
    -m 6144 -smp 4 -nographic -no-reboot \
    -cpu max \
    > "$LOG" 2>&1
QEMU_EXIT=$?
set -e
say "== qemu exit: $QEMU_EXIT"

say "== guest output"
grep -aE 'GUEST|STAGE|RESULT|WAYDROID|DKMS|DHCP|interface' "$LOG" | tail -70 || tail -40 "$LOG"
say "--- last 30 lines of the guest console:"
tail -30 "$LOG" || true

say "== frames out of the guest image"
mkdir -p "$WORK/frames"
for f in $(debugfs -R 'ls -l /root' "$IMG" 2>/dev/null | sed -n 's/.*\(weston-screenshot-[0-9]*\.png\).*/\1/p') \
         $(debugfs -R 'ls -l /home/sakhr' "$IMG" 2>/dev/null | sed -n 's/.*\(dex-taskbar\.png\).*/\1/p') \
         $(debugfs -R 'ls -l /home/sakhr' "$IMG" 2>/dev/null | sed -n 's/.*\(dex-drawer\.png\).*/\1/p'); do
    debugfs -R "dump /home/sakhr/$f $WORK/frames/$f" "$IMG" >/dev/null 2>&1 && say "frame: $WORK/frames/$f ($(stat -c%s "$WORK/frames/$f") bytes)"
done
for f in shell.log; do
    debugfs -R "dump /home/sakhr/$f $WORK/frames/$f" "$IMG" >/dev/null 2>&1 && say "log: $WORK/frames/$f"
done
ls -l "$WORK/frames" 2>/dev/null || true

if [ "$MODE" = "dex" ]; then
    if grep -aq 'DEX_RESULT=ok' "$LOG" && [ -s "$WORK/frames/dex-taskbar.png" ] &&
        [ -s "$WORK/frames/dex-drawer.png" ] && [ "$QEMU_EXIT" -eq 0 ]; then
        say "GUEST_RESULT=dex-ok"
        exit 0
    fi
    if ! grep -aq 'GUEST_INIT=dex' "$LOG"; then
        say "GUEST_RAN=none"
    fi
    say "GUEST_RESULT=dex-not-proven"
    exit 1
fi

if grep -aq '^RESULT=' "$LOG"; then
    say "GUEST_RESULT=$(grep -a '^RESULT=' "$LOG" | tail -1 | cut -d= -f2)"
    exit 0
fi
# A guest that booted but never ran guest-init.sh looks identical to a failing test unless we say so:
# that is how two attempts on 2026-12-15 were spent watching a systemd guest idle to graphical.target.
if ! grep -aq 'GUEST_' "$LOG"; then
    say "GUEST_RAN=none"
    say "STOP: the guest never executed guest-init.sh - no GUEST_ marker in the console log."
    say "      For MODE=waydroid this means GUEST_SYSTEMD=1 was not passed, so no test unit was installed."
    say "--- last 40 lines of the guest log:"
    tail -40 "$LOG" || true
    exit 1
fi
say "GUEST_RESULT=no-result"
say "--- last 40 lines of the guest log:"
tail -40 "$LOG" || true
exit 1
