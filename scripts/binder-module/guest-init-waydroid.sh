#!/bin/bash
# guest-init-waydroid.sh - PID 1 inside the QEMU guest. Loads a binder module, brings the network up,
# runs `waydroid init` and prints the time each stage took.
#
# Everything here runs inside the guest, on the guest's kernel. Under TCG (no KVM on these runners)
# that is slow, and the point of the run is to measure how slow rather than to guess.
echo "GUEST_KERNEL=$(uname -r)"
# A watchdog, so a hang costs minutes rather than the whole job timeout.
( sleep "${GUEST_WATCHDOG:-2400}"; echo "GUEST_WATCHDOG=fired"; sync; poweroff -f ) &
T0=$(date +%s)
stage() { echo "STAGE $1 $(( $(date +%s) - T0 ))s"; }

export PATH=/usr/sbin:/usr/bin:/sbin:/bin
# Under systemd these are already mounted; mounting them again is harmless and keeps the script usable
# both ways.
mountpoint -q /proc || mount -t proc proc /proc
mountpoint -q /sys  || mount -t sysfs sys /sys
mountpoint -q /dev  || mount -t devtmpfs dev /dev
mkdir -p /dev/pts /dev/shm /run /tmp
mountpoint -q /dev/pts || mount -t devpts devpts /dev/pts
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
# SourceForge sometimes hands back a truncated image, and waydroid then stops with "Downloaded system
# image hash doesn't match". That is a transport failure, not a configuration one, so it is retried
# rather than reported as a verdict. The attempt count is printed either way.
code=1
attempt=1
while [ "$attempt" -le 3 ]; do
    echo "WAYDROID_INIT_ATTEMPT=$attempt"
    timeout "${WAYDROID_INIT_TIMEOUT:-5400}" waydroid init -f > /tmp/waydroid-init.txt 2>&1
    code=$?
    echo "--- waydroid init said (last 40 lines):"
    sed 's/^/WAYDROID_INIT: /' /tmp/waydroid-init.txt | tail -40
    [ "$code" = "0" ] && break
    attempt=$((attempt+1))
    sleep 10
done
stage waydroid-init
echo "WAYDROID_INIT_EXIT=$code"
if [ "$code" = "0" ]; then echo "RESULT=init-ok"
    # Android itself needs a Wayland compositor, not a GPU. Weston's headless backend plus pixman is
    # software rendering, which is exactly what a guest with no GPU can do. Under TCG this is slow; a
    # slow frame is still a frame.
    export XDG_RUNTIME_DIR=/run/user/0
    mkdir -p "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"
    mkdir -p /root/.config/weston
    cat > /root/.config/weston/weston.ini <<'WINI'
[core]
idle-time=0
[output]
name=headless-1
mode=1280x800
WINI
    # Waydroid's container talks to the system bus, its session to the session bus; without the first
    # it stops at "Failed to connect to socket /run/dbus/system_bus_socket".
    mkdir -p /run/dbus
    dbus-daemon --system --fork 2>/dev/null && echo "GUEST_SYSTEM_DBUS=up" || echo "GUEST_SYSTEM_DBUS=fail"
    DBUS_INFO=$(dbus-daemon --session --fork --print-address=1 --print-pid=1 2>/dev/null)
    export DBUS_SESSION_BUS_ADDRESS=$(printf '%s\n' "$DBUS_INFO" | head -1)
    echo "DBUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-none}"

    T1=$(date +%s)
    # The headless output has no size unless it is given one, and weston-screenshooter then asserts
    # `width > 0` instead of taking a picture. The size goes on the command line for that reason.
    weston --backend=headless-backend.so --socket=wayland-0 --width=1280 --height=800 \
        --log=/tmp/weston.log > /tmp/weston.out 2>&1 &
    WESTON_PID=$!
    i=0
    while [ $i -lt 60 ] && [ ! -S "$XDG_RUNTIME_DIR/wayland-0" ]; do i=$((i+1)); sleep 1; done
    if [ -S "$XDG_RUNTIME_DIR/wayland-0" ]; then
        echo "GUEST_WESTON=up after ${i}s"
    else
        echo "GUEST_WESTON=fail"; tail -20 /tmp/weston.log 2>/dev/null
    fi
    export WAYLAND_DISPLAY=wayland-0
    echo "STAGE weston $(( $(date +%s) - T1 ))s"

    # Android in the container, then the UI inside the compositor.
    T2=$(date +%s)
    # Under systemd the container is a service. Without systemd running, the service's own command is
    # started here in the background, which is the same daemon the unit would run.
    UNIT_CMD=$(sed -n 's/^ExecStart=//p' /usr/lib/systemd/system/waydroid-container.service 2>/dev/null | head -1)
    echo "WAYDROID_CONTAINER_UNIT=${UNIT_CMD:-none}"
    if [ -n "${UNIT_CMD:-}" ] && ! systemctl is-active --quiet waydroid-container 2>/dev/null; then
        sh -c "$UNIT_CMD" > /tmp/wd-container-daemon.log 2>&1 &
        sleep 5
    fi
    timeout 300 waydroid container start > /tmp/wd-container.txt 2>&1
    echo "WAYDROID_CONTAINER_EXIT=$?"
    sed 's/^/WAYDROID_CONTAINER: /' /tmp/wd-container.txt | tail -10
    # Wait for the container itself before asking for a session: without it the session answers
    # "WayDroid container is not listening".
    j=0; CST=""
    while [ $j -lt "${CONTAINER_WAIT:-300}" ]; do
        CST=$(waydroid status 2>&1)
        case "$CST" in *"Container:"*"RUNNING"*) break ;; esac
        j=$((j+10)); sleep 10
    done
    echo "GUEST_CONTAINER_WAIT=${j}s"
    # If the container is not up, say why now rather than after another half hour of waiting.
    case "$CST" in
        *"Container:"*"RUNNING"*) : ;;
        *)
            echo "--- container service:"
            systemctl --no-pager status waydroid-container 2>&1 | tail -15
            echo "--- container journal:"
            journalctl -u waydroid-container --no-pager 2>&1 | tail -30
            echo "--- lxc:"
            lxc-ls -f 2>&1 | tail -10
            ;;
    esac
    printf '%s\n' "$CST" | sed 's/^/WAYDROID_STATUS: /' 
    waydroid session start > /tmp/wd-session.txt 2>&1 &
    SESSION_PID=$!
    i=0; STATUS=""
    while [ $i -lt "${SESSION_WAIT:-900}" ]; do
        STATUS=$(waydroid status 2>&1)
        case "$STATUS" in *"Session:	RUNNING"*|*"Session: RUNNING"*) break ;; esac
        # A line every minute, so a slow boot is visible in the log rather than a silent wait.
        case $((i % 60)) in 0) echo "WAYDROID_WAIT=${i}s $(printf '%s' "$STATUS" | tr '\n' ' ')" ;; esac
        i=$((i+10)); sleep 10
    done
    echo "GUEST_WAYDROID_SESSION_WAIT=${i}s"
    echo "WAYDROID_STATUS:"; printf '%s\n' "$STATUS" | sed 's/^/WAYDROID_STATUS: /'
    echo "STAGE session-start $(( $(date +%s) - T2 ))s"

    T3=$(date +%s)
    timeout 300 waydroid show-full-ui > /tmp/wd-ui.txt 2>&1 &
    UI_PID=$!
    # Give Android time to draw its first frames under emulation.
    sleep "${ANDROID_FRAME_WAIT:-240}"
    echo "WAYDROID_UI_LOG:"; sed 's/^/WAYDROID_UI: /' /tmp/wd-ui.txt 2>/dev/null | tail -10
    cd /root
    for n in 1 2 3; do
        timeout 120 weston-screenshooter > /tmp/shot-$n.txt 2>&1
        echo "SHOOT_$n=$?"
        ls -l /root/weston-screenshot-*.png 2>/dev/null | tail -3
        sleep 20
    done
    sed 's/^/SHOOT: /' /tmp/shot-1.txt 2>/dev/null | tail -5
    echo "STAGE frames $(( $(date +%s) - T3 ))s"
    ls -l /root/*.png 2>/dev/null || echo "GUEST_FRAMES=none"
    for f in /root/weston-screenshot-*.png; do [ -f "$f" ] && echo "GUEST_FRAME_FILE=$f $(stat -c%s "$f")"; done
    kill $SESSION_PID 2>/dev/null || true
    kill $WESTON_PID 2>/dev/null || true
else echo "RESULT=init-fail"; fi
ls -la /var/lib/waydroid 2>&1 | head -20
du -sh /var/lib/waydroid 2>/dev/null || true
sync
poweroff -f
