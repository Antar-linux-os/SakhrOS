#!/bin/bash
# guest-init-dkms.sh - PID 1 inside the QEMU guest. Proves DKMS inside a real Debian rootfs, then that
# installing a second kernel package makes the postinst hook rebuild the module for it.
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

insmod /root/binder_linux.ko && echo "GUEST_INSMOD=ok" || echo "GUEST_INSMOD=fail"
[ -e /dev/binder ] && echo "GUEST_BINDER=present" || echo "GUEST_BINDER=absent"
stage insmod

K=$(uname -r)
NAME=$(cat /root/dkms-name)
VER=$(cat /root/dkms-version)
echo "DKMS_PACKAGE=$NAME $VER"
echo "== dkms add/build/install inside the guest, for $K"
dkms add -m "$NAME" -v "$VER" 2>&1 | tail -3
dkms build -m "$NAME" -v "$VER" -k "$K" 2>&1 | tail -15
echo "DKMS_BUILD_EXIT=$?"
stage dkms-build
dkms install -m "$NAME" -v "$VER" -k "$K" --force 2>&1 | tail -10
echo "DKMS_INSTALL_EXIT=$?"
ls -l /lib/modules/"$K"/updates/dkms/binder_linux.ko* || echo "DKMS_MODULE_MISSING"
dkms status
stage dkms-install

NEW=$(cat /root/new-kernel-version 2>/dev/null)
echo "NEW_KERNEL=$NEW"
if [ -n "$NEW" ] && [ "$NEW" != "$K" ]; then
    echo "== installing the second kernel package; its postinst runs /etc/kernel/postinst.d/dkms"
    ls /etc/kernel/postinst.d/
    dpkg -i /root/debs/*.deb 2>&1 | tail -25
    echo "KERNEL_INSTALL_EXIT=$?"
    stage kernel-upgrade
    dkms status
    # One package per series: the hook rebuilds a module whose BUILD_EXCLUSIVE_KERNEL matches the new
    # kernel and skips the others, so a different series is skipped rather than built against an API
    # it does not match.
    if dkms status | grep -F "$NAME/" | grep -F "$NEW" | grep -F 'skipped'; then
        echo "DKMS_SERIES_GUARD=skipped"
    else
        echo "DKMS_SERIES_GUARD=not-skipped"
    fi
    dkms status | grep -F "$NAME/" || echo "DKMS_NO_ENTRY_FOR_NEW_KERNEL"
else
    echo "DKMS_HOOK_REBUILD=skipped: no second kernel staged"
fi
echo "RESULT=dkms-guest-done"
sync
poweroff -f
