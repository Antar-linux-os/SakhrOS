#!/bin/sh
# gate-session.sh - run a GNOME session in Arabic, prove the extensions are LOADED, and photograph it.
#
# Run inside a session bus, from the desktop-dex job:
#   dbus-run-session -- sh scripts/desktop/gate-session.sh
#
# This lives in a file rather than inline in the workflow because inline it sat inside sh -c '...', and twice a
# single quote inside that string silently ended the outer quoting (runs 49485858048 and 49490323165). A file
# cannot have that bug.
set -eu

export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=GNOME
export DISPLAY=:99

Xvfb :99 -screen 0 1600x900x24 > /tmp/xvfb.log 2>&1 &
sleep 3

sh scripts/desktop/apply-dex.sh

# No --replace: with it the shell logged "Lost or failed to acquire name org.gnome.Mutter.ServiceChannel" and
# shut itself down about 30 s in (run 1a2a858), before anything was photographed.
gnome-shell --x11 > /tmp/shell.log 2>&1 &
SHELL_PID=$!

# The picture first, and only once the shell has actually drawn. A fixed sleep produced a 313-byte single-colour
# frame in the guest under TCG (run 49500396290, job 152389095466) because the shell there needed 15 s just to
# reach "GNOME Shell started". A picture that is one colour is not a picture of anything, so this waits for a
# frame with real content in it and says how long that took.
waited=0
colours=0
while [ "$waited" -lt 120 ]; do
    sleep 3
    waited=$((waited + 3))
    import -window root /tmp/dex-taskbar.png 2>/dev/null || continue
    colours=$(identify -format '%k' /tmp/dex-taskbar.png 2>/dev/null || echo 0)
    [ "${colours:-0}" -gt 60 ] && break
done
echo "SHELL_DRAWN_AFTER=${waited}s"
echo "TASKBAR_COLOURS=$colours"
echo "TASKBAR_BYTES=$(stat -c%s /tmp/dex-taskbar.png)"

# Open the drawer the way a person does: a click on the apps button at the trailing end of the bar. Super+A never
# reached the shell under Xvfb (no window manager to give the key focus), which is why the first "drawer" frame
# was really the overview.
xdotool mousemove 1576 877 click 1 || true
sleep 4
import -window root /tmp/dex-drawer.png
changed=$(compare -metric AE /tmp/dex-taskbar.png /tmp/dex-drawer.png null: 2>&1 || true)
changed=$(printf '%s' "$changed" | tr -cd 0-9)
[ -n "$changed" ] || changed=0
echo "DRAWER_CLICK_CHANGED_PIXELS=$changed"
if [ "$changed" -lt 1000 ]; then
    echo "CLICK_DID_NOTHING=1 - trying Super+A"
    xdotool key --clearmodifiers super+a || true
    sleep 4
    import -window root /tmp/dex-drawer.png
fi
echo "DRAWER_BYTES=$(stat -c%s /tmp/dex-drawer.png)"

test "$(stat -c%s /tmp/dex-taskbar.png)" -gt 20000
test "$(stat -c%s /tmp/dex-drawer.png)" -gt 20000
[ "$failed" -eq 0 ] || { echo "FAIL: one or more extensions were not loaded"; exit 1; }

# Which language the shell itself believes it is in: the RTL question needs this as evidence, not a guess from a
# picture.
tr '\0' '\n' < "/proc/$SHELL_PID/environ" | grep -E '^(LANG|LC_ALL|LANGUAGE)=' | sed 's/^/SHELL_ENV=/' || true
# And whether the shell's own Arabic catalogue is where gettext looks for it.
ls -l /usr/share/locale/ar/LC_MESSAGES/gnome-shell.mo 2>/dev/null | sed 's/^/SHELL_CATALOGUE=/' || echo "SHELL_CATALOGUE=missing"

# Loaded, not installed: ask the shell itself about each uuid, and take the uuids from the system rather than
# from memory - apply-dex.sh wrote the ones it found.
failed=0
for uuid in $(cat /tmp/sakhr-dex-uuids); do
    info=$(gdbus call --session --dest org.gnome.Shell.Extensions \
        --object-path /org/gnome/Shell/Extensions \
        --method org.gnome.Shell.Extensions.GetExtensionInfo "$uuid" 2>&1 || true)
    echo "EXT_INFO $uuid $info"
    if echo "$info" | grep -q "state.: <1"; then
        echo "EXT_LOADED=$uuid"
    else
        # Recorded and carried to the end: in the container the shell shuts itself down about 30 s in, and an
        # exit here used to cost the drawer frame as well as the assertion.
        echo "FAIL: $uuid is not loaded"
        failed=1
    fi
done
# What dash-to-panel believes, so a layout that falls back to its defaults is visible in the log rather than
# only in the picture.
echo "PANEL_ELEMENT_POSITIONS=$(gsettings get org.gnome.shell.extensions.dash-to-panel panel-element-positions 2>&1)"
echo "PANEL_SIZES=$(gsettings get org.gnome.shell.extensions.dash-to-panel panel-sizes 2>&1)"


