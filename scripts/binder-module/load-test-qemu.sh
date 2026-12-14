#!/bin/sh
# load-test-qemu.sh - prove the binder module LOADS, without hardware.
#
# A container runs the host's kernel, so `insmod` there proves nothing. This boots Debian's own kernel
# under QEMU with a minimal initramfs containing the module, loads it inside the guest, and asserts
# that /dev/binder exists. GitHub's runners have no /dev/kvm, so this is TCG (pure emulation): slow,
# which is fine - it is a test, not a benchmark.
#
# Usage:
#   sh scripts/binder-module/load-test-qemu.sh              # our DKMS module, built here
#   MODE=stock sh scripts/binder-module/load-test-qemu.sh   # Debian's own shipped binder module
#   MODE=binderfs sh scripts/binder-module/load-test-qemu.sh  # our module, built with binderfs
# Output ends with GUEST_BINDER=present|absent and exits non-zero when absent.
#
# MODE=stock exists because Debian 13's amd64 kernel turns out to ship binder_linux as a module
# (debian/config/amd64/config: CONFIG_ANDROID_BINDER_IPC=m). If Debian's own module loads, we do not
# need ours for the stock kernel at all, and the roadmap says so.

set -eu

MODE="${MODE:-ours}"
WORK="${WORK:-/tmp/binder-load}"
say() { printf '%s\n' "$*"; }

say "== dependencies"
apt-get update
apt-get install -y --no-install-recommends \
    build-essential bc bison flex libelf-dev libssl-dev kmod \
    linux-image-amd64 linux-headers-amd64 linux-source \
    qemu-system-x86 busybox-static cpio

# Debian's linux-image postinst skips writing /boot/vmlinuz inside a container, so the kernel is taken
# from the package itself when /boot has nothing.
KERNEL=$(ls /boot/vmlinuz-* 2>/dev/null | head -1 || true)
if [ -z "${KERNEL:-}" ]; then
    say "== no /boot/vmlinuz (container): extracting the kernel from the package"
    KV=$(ls -d /usr/src/linux-headers-*-amd64 2>/dev/null | sed 's|.*linux-headers-||' | grep -v common | head -1)
    say "== kernel package: linux-image-$KV"
    ( cd /tmp && apt-get download "linux-image-$KV" >/dev/null 2>&1 )
    DEB=$(ls /tmp/linux-image-*.deb 2>/dev/null | head -1)
    [ -n "$DEB" ] || { say "STOP: could not download linux-image-$KV"; exit 1; }
    rm -rf /tmp/kimg; mkdir -p /tmp/kimg
    dpkg-deb -x "$DEB" /tmp/kimg
    KERNEL=$(ls /tmp/kimg/boot/vmlinuz-* 2>/dev/null | head -1 || true)
fi
[ -n "${KERNEL:-}" ] || { say "STOP: no kernel image found"; exit 1; }
say "== guest kernel: $KERNEL"

KVER=$(basename "$KERNEL" | sed 's/^vmlinuz-//')
if [ "$MODE" = "stock" ]; then
    # Debian's own module, straight out of the kernel package. kmod compresses modules, and busybox
    # insmod cannot read .xz, so it is decompressed here.
    SHIPPED=$(ls /lib/modules/"$KVER"/kernel/drivers/android/binder_linux.ko* 2>/dev/null | head -1 || true)
    [ -n "${SHIPPED:-}" ] || { say "STOP: Debian's kernel ships no binder module"; exit 1; }
    say "== using Debian's shipped module: $SHIPPED"
    mkdir -p "$WORK"
    case "$SHIPPED" in
        *.xz) xz -dkc "$SHIPPED" > "$WORK/binder_linux.ko" ;;
        *)    cp "$SHIPPED" "$WORK/binder_linux.ko" ;;
    esac
    MOD="$WORK/binder_linux.ko"
    modinfo "$SHIPPED" | head -12 || true
else
    say "== building the module"
    if [ "$MODE" = "binderfs" ]; then
        WORK=/tmp/binder-module KVER="$KVER" WITH_BINDERFS=1 sh scripts/binder-module/build.sh
    else
        WORK=/tmp/binder-module KVER="$KVER" sh scripts/binder-module/build.sh
    fi
    MOD=/tmp/binder-module/build/binder_linux.ko
fi
[ -f "$MOD" ] || { say "STOP: module not available"; exit 1; }
say "== module: $MOD ($(stat -c%s "$MOD") bytes)"

say "== assembling the initramfs"
rm -rf "$WORK/root"
for d in bin dev proc sys tmp; do mkdir -p "$WORK/root/$d"; done
cp "$MOD" "$WORK/root/binder_linux.ko"
cp "$(command -v busybox)" "$WORK/root/bin/busybox"
# binderfs has no device nodes until something asks for one, and the guest has no Android init to do
# it, so a tiny static helper does it instead.
if command -v gcc >/dev/null 2>&1; then
    gcc -static -O2 -o "$WORK/root/binderfs-add" scripts/binder-module/binderfs-add.c \
        && say "== built the binderfs helper" || say "WARN: could not build the binderfs helper"
fi
cat > "$WORK/root/init" <<'INIT'
#!/bin/busybox sh
/bin/busybox mount -t proc none /proc
/bin/busybox mount -t sysfs none /sys
/bin/busybox mount -t devtmpfs none /dev
echo "GUEST: kernel $(uname -r)"
echo "GUEST: insmod"
if /bin/busybox insmod /binder_linux.ko; then echo "GUEST_INSMOD=ok"; else echo "GUEST_INSMOD=fail"; fi
/bin/busybox ls -l /dev/binder /dev/hwbinder /dev/vndbinder 2>&1 | /bin/busybox head -5
if [ -e /dev/binder ]; then echo "GUEST_BINDER=present"; else echo "GUEST_BINDER=absent"; fi
if /bin/busybox grep -q binder /proc/filesystems; then echo "GUEST_BINDERFS=available"; else echo "GUEST_BINDERFS=absent"; fi
/bin/busybox mkdir -p /dev/binderfs
if /bin/busybox mount -t binder binder /dev/binderfs 2>/dev/null; then
    echo "GUEST_BINDERFS_MOUNT=ok"
    /bin/busybox ls -l /dev/binderfs | /bin/busybox head -6
    if [ -x /binderfs-add ]; then
        made=""
        for n in binder hwbinder vndbinder; do
            if /binderfs-add /dev/binderfs/binder-control "$n"; then made="$made $n"; fi
        done
        echo "GUEST_BINDERFS_DEVICES=$made"
        /bin/busybox ls -l /dev/binderfs | /bin/busybox head -10
        # Waydroid and Android look for these names under /dev.
        for n in binder hwbinder vndbinder; do
            [ -e "/dev/binderfs/$n" ] && /bin/busybox ln -sf "/dev/binderfs/$n" "/dev/$n"
        done
        if [ -e /dev/binder ]; then echo "GUEST_BINDER=present"; else echo "GUEST_BINDER=absent"; fi
    fi
else
    echo "GUEST_BINDERFS_MOUNT=fail"
fi
/bin/busybox dmesg | /bin/busybox tail -5
/bin/busybox poweroff -f
INIT
chmod +x "$WORK/root/init"
( cd "$WORK/root" && find . | cpio -o -H newc 2>/dev/null | gzip -9 ) > "$WORK/initramfs.cpio.gz"
ls -l "$WORK/initramfs.cpio.gz"

say "== booting under QEMU (TCG)"
set +e
timeout 600 qemu-system-x86_64 \
    -kernel "$KERNEL" -initrd "$WORK/initramfs.cpio.gz" \
    -append "console=ttyS0 panic=-1 quiet" \
    -nographic -no-reboot -m 1024 -smp 2 \
    > "$WORK/qemu.log" 2>&1
set -e

say "== guest output"
grep -aE 'GUEST' "$WORK/qemu.log" || tail -40 "$WORK/qemu.log"

if grep -q 'GUEST_BINDER=present' "$WORK/qemu.log"; then
    say "LOAD_PROVEN=yes"
    exit 0
fi
say "LOAD_PROVEN=no"
exit 1
