#!/bin/sh
# load-test-qemu.sh - prove the binder module LOADS, without hardware.
#
# A container runs the host's kernel, so `insmod` there proves nothing. This boots Debian's own kernel
# under QEMU with a minimal initramfs containing the module, loads it inside the guest, and asserts
# that /dev/binder exists. GitHub's runners have no /dev/kvm, so this is TCG (pure emulation): slow,
# which is fine - it is a test, not a benchmark.
#
# Usage: sh scripts/binder-module/load-test-qemu.sh
# Output ends with GUEST_BINDER=present|absent and exits non-zero when absent.

set -eu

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

say "== building the module"
KVER=$(basename "$KERNEL" | sed 's/^vmlinuz-//')
WORK=/tmp/binder-module KVER="$KVER" sh scripts/binder-module/build.sh
MOD=/tmp/binder-module/build/binder_linux.ko
[ -f "$MOD" ] || { say "STOP: module not built"; exit 1; }

say "== assembling the initramfs"
rm -rf "$WORK"
for d in bin dev proc sys tmp; do mkdir -p "$WORK/root/$d"; done
cp "$MOD" "$WORK/root/binder_linux.ko"
cp "$(command -v busybox)" "$WORK/root/bin/busybox"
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
