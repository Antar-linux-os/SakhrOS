#!/bin/bash
# guest-init-waydroid.sh - PID 1 inside the QEMU guest. Loads a binder module, brings the network up,
# runs `waydroid init` and prints the time each stage took.
#
# Everything here runs inside the guest, on the guest's kernel. Under TCG (no KVM on these runners)
# that is slow, and the point of the run is to measure how slow rather than to guess.
echo "GUEST_KERNEL=$(uname -r)"
T0=$(date +%s)
stage() { echo "STAGE $1 $(( $(date +%s) - T0 ))s"; }

export PATH=/usr/sbin:/usr/bin:/sbin:/bin
mount -t proc proc /proc
mount -t sysfs sys /sys
mount -t devtmpfs dev /dev
mkdir -p /dev/pts /dev/shm /run /tmp
mount -t devpts devpts /dev/pts
mount -t tmpfs tmp /dev/shm
mount -t tmpfs tmp /tmp
stage mounted

# The module: Debian's own if the kernel ships one, ours if not.
if modprobe binder_linux 2>/dev/null && [ -e /dev/binder ]; then
    echo "GUEST_BINDER_SOURCE=debian"
elif insmod /root/binder_linux.ko 2>/dev/null && [ -e /dev/binder ]; then
    echo "GUEST_BINDER_SOURCE=ours"
else
    echo "GUEST_BINDER_SOURCE=none"
fi
if [ -e /dev/binder ]; then echo "GUEST_BINDER=present"; else echo "GUEST_BINDER=absent"; fi
ls -l /dev/binder* /dev/vndbinder /dev/hwbinder 2>&1 | head -6
mkdir -p /dev/binderfs
if mount -t binder binder /dev/binderfs 2>/dev/null; then
    echo "GUEST_BINDERFS_MOUNT=ok"; ls -l /dev/binderfs | head -6
else
    echo "GUEST_BINDERFS_MOUNT=fail"
fi
stage binder

modprobe virtio_net 2>/dev/null || true
ip link set eth0 up 2>/dev/null || true
udhcpc -i eth0 -q -n -t 20 > /tmp/dhcp.txt 2>&1
echo "DHCP_EXIT=$?"; cat /tmp/dhcp.txt | tail -5
ip -4 addr show eth0 2>&1 | tail -3
getent hosts deb.debian.org >/dev/null && echo "GUEST_DNS=ok" || echo "GUEST_DNS=fail"
stage network

echo "WAYDROID_VERSION=$(waydroid --version 2>&1 | head -2)"
df -h / | tail -1
free -m | head -2

echo "== waydroid init starts"
timeout "${WAYDROID_INIT_TIMEOUT:-5400}" waydroid init -f
code=$?
stage waydroid-init
echo "WAYDROID_INIT_EXIT=$code"
if [ "$code" = "0" ]; then echo "RESULT=init-ok"
elif [ "$code" = "124" ]; then echo "RESULT=init-timeout"
else echo "RESULT=init-fail"; fi
ls -la /var/lib/waydroid 2>&1 | head -20
du -sh /var/lib/waydroid 2>/dev/null || true
sync
poweroff -f
