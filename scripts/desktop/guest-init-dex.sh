#!/bin/sh
# guest-init-dex.sh - the desktop gate, inside a real Debian guest with systemd.
#
# Run by sakhros-test.service in the guest that guest-run.sh boots (MODE=dex). The container taught us what it
# could - packages, extension uuids, theme, catalogue, locale - and then the shell shut itself down 30 s in
# (run 1a2a858: "Lost or failed to acquire name org.gnome.Mutter.ServiceChannel", then a mutter X11 barrier
# assertion). That is a session without logind or a session manager. This guest has both.
#
# This is a systemd guest with Xvfb and its own session bus, not a hardware login.
# It writes its pictures to /root, which guest-run.sh pulls out of the image with debugfs.
set -u

echo "GUEST_KERNEL=$(uname -r)"
echo "GUEST_INIT=dex"
echo "GUEST_USER=$(id -un) uid=$(id -u)"
echo "GUEST_XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-unset}"

export LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8
export HOME=/home/sakhr
# The unit runs as the sakhr user with PAMName=login, so logind sees a real session; HOME and the runtime
# directory come from that, and this line is the belt for anything that still reads HOME directly.
cd /home/sakhr/sakhr || { echo "DEX_RESULT=fail"; exit 1; }

# The same session script the container job uses: it starts Xvfb, applies our look, asserts the extensions
# through the shell's own D-Bus, opens the drawer and photographs both states.
dbus-run-session -- sh scripts/desktop/gate-session.sh
rc=$?
echo "GUEST_GATE_EXIT=$rc"

for f in /tmp/dex-taskbar.png /tmp/dex-drawer.png /tmp/shell.log; do
    [ -f "$f" ] && cp -f "$f" "/home/sakhr/$(basename "$f")"
done

if [ "$rc" -eq 0 ]; then
    echo "DEX_RESULT=ok"
else
    echo "DEX_RESULT=fail"
fi
sync
systemctl --no-block poweroff
