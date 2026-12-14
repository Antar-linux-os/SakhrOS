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

# Our module first: it is the default because it brings binderfs, which Debian's does not.
mkdir -p /dev/binderfs
if insmod /root/binder_linux.ko 2>/dev/null && mount -t binder binder /dev/binderfs 2>/dev/null; then
    echo "GUEST_BINDER_SOURCE=ours-binderfs"
    echo "GUEST_BINDERFS_MOUNT=ok"
    for n in binder hwbinder vndbinder; do
        /root/binderfs-add /dev/binderfs/binder-control "$n" || echo "BINDERFS_ADD_FAIL=$n"
        [ -e "/dev/binderfs/$n" ] && ln -sf "/dev/binderfs/$n" "/dev/$n"
    done
elif modprobe binder_linux 2>/dev/null && [ -e /dev/binder ]; then
    echo "GUEST_BINDER_SOURCE=debian"
    echo "GUEST_BINDERFS_MOUNT=fail"
else
    echo "GUEST_BINDER_SOURCE=none"
fi
if [ -e /dev/binder ]; then echo "GUEST_BINDER=present"; else echo "GUEST_BINDER=absent"; fi
ls -l /dev/binder /dev/hwbinder /dev/vndbinder /dev/binderfs 2>&1 | head -12
stage binder

modprobe virtio_net || echo "GUEST_VIRTIO_NET=fail"
echo "--- interfaces, from sysfs (no iproute2 needed):"
ls -l /sys/class/net/ 2>&1 | head -10
echo "--- kernel view:"; cat /proc/net/dev 2>&1 | head -6
echo "--- driver:"; dmesg 2>/dev/null | grep -iE 'virtio_net|eth0' | tail -5
if ! command -v ip >/dev/null 2>&1; then
    echo "GUEST_IPROUTE2=missing"
fi
# QEMU's user-mode network is a fixed 10.0.2.0/24, so the address is set directly: no DHCP client to
# depend on, and one less thing that can fail under emulation.
IFACE=$(ls /sys/class/net/ | grep -v '^lo$' | head -1)
echo "GUEST_IFACE=${IFACE:-none}"
if [ -n "${IFACE:-}" ]; then
    ip link set "$IFACE" up || echo "GUEST_LINK_UP=fail"
    ip addr add 10.0.2.15/24 dev "$IFACE" || echo "GUEST_ADDR_ADD=fail"
    ip route add default via 10.0.2.2 || echo "GUEST_ROUTE_ADD=fail"
fi
echo 'nameserver 10.0.2.3' > /etc/resolv.conf
ip -4 addr show eth0 2>&1 | tail -3
if getent hosts deb.debian.org >/dev/null 2>&1; then echo "GUEST_DNS=ok"; else echo "GUEST_DNS=fail"; fi
if ping -c1 -W5 deb.debian.org >/dev/null 2>&1; then echo "GUEST_NET=ok"; else echo "GUEST_NET=fail"; fi
stage network

echo "WAYDROID_VERSION=$(waydroid --version 2>&1 | head -2)"
df -h / | tail -1
free -m | head -2

echo "== waydroid init starts"
timeout "${WAYDROID_INIT_TIMEOUT:-5400}" waydroid init -f > /tmp/waydroid-init.txt 2>&1
code=$?
echo "--- waydroid init said (last 40 lines):"
sed 's/^/WAYDROID_INIT: /' /tmp/waydroid-init.txt | tail -40
stage waydroid-init
echo "WAYDROID_INIT_EXIT=$code"
if [ "$code" = "0" ]; then echo "RESULT=init-ok"
    # Android itself, without a compositor: the container is the part that can run headless, and
    # `waydroid session start` is recorded so the place it stops for want of a display is a measurement
    # rather than a guess.
    T1=$(date +%s)
    timeout 1800 waydroid container start > /tmp/wd-container.txt 2>&1
    echo "WAYDROID_CONTAINER_EXIT=$?"
    sed 's/^/WAYDROID_CONTAINER: /' /tmp/wd-container.txt | tail -30
    echo "STAGE container-start $(( $(date +%s) - T1 ))s"
    timeout 120 waydroid status > /tmp/wd-status.txt 2>&1
    echo "WAYDROID_STATUS_EXIT=$?"
    sed 's/^/WAYDROID_STATUS: /' /tmp/wd-status.txt | tail -10
    ls /run/waydroid 2>&1 | head -5
    ls /var/lib/waydroid 2>&1 | head -10
    T2=$(date +%s)
    timeout 180 waydroid session start > /tmp/wd-session.txt 2>&1
    echo "WAYDROID_SESSION_EXIT=$?"
    sed 's/^/WAYDROID_SESSION: /' /tmp/wd-session.txt | tail -15
    echo "STAGE session-start $(( $(date +%s) - T2 ))s"
elif [ "$code" = "124" ]; then echo "RESULT=init-timeout"
else echo "RESULT=init-fail"; fi
ls -la /var/lib/waydroid 2>&1 | head -20
du -sh /var/lib/waydroid 2>/dev/null || true
sync
poweroff -f
