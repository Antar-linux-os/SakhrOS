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
# --unsafe-mode lets the gate drive the shell over D-Bus (org.gnome.Shell.Eval), which is how the drawer is
# opened deterministically; it changes nothing that is drawn. Without it Eval answers false and the only route
# to the grid is a synthetic click, which under Xvfb toggles the overview instead (run 49501994940).
gnome-shell --x11 --unsafe-mode > /tmp/shell.log 2>&1 &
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

# Open the drawer. Three routes, tried in order, each checked by whether the screen actually changed: the shell's
# own entry point over D-Bus, a click on the apps button at the trailing end of the bar, and Super+A. The click
# used to be aimed at a hard-coded (1576, 877), but the screen here is not the 1600x900 Xvfb was asked for - the
# root window is 1429x804 - so the pointer was clamped into the corner and the overview opened instead of the
# grid (run 49501159136).
# Each attempt captures to its own file and only a frame that really differs from the bar is kept as the drawer,
# so a later attempt that closes the overview cannot overwrite the one that opened it.
drawer_open() {
    import -window root /tmp/dex-drawer-try.png 2>/dev/null || return 1
    changed=$(compare -metric AE /tmp/dex-taskbar.png /tmp/dex-drawer-try.png null: 2>&1 || true)
    changed=$(printf '%s' "$changed" | tr -cd 0-9)
    [ -n "$changed" ] || changed=0
    echo "DRAWER_CHANGED_PIXELS=$changed"
    if [ "$changed" -gt 1000 ]; then
        cp -f /tmp/dex-drawer-try.png /tmp/dex-drawer.png
        return 0
    fi
    return 1
}

method=none
if gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
        --method org.gnome.Shell.Eval 'Main.overview.showApps(); Main.overview.show();' 2>/dev/null | grep -q true; then
    sleep 4
    drawer_open && method=eval-showapps
fi

if [ "$method" = none ]; then
    geom=$(xdotool getdisplaygeometry 2>/dev/null || echo "1600 900")
    sw=${geom% *}; sh=${geom#* }
    xdotool mousemove $((sw - 22)) $((sh - 24)) click 1 || true
    sleep 4
    drawer_open && method=click
fi

if [ "$method" = none ]; then
    xdotool key --clearmodifiers super+a || true
    sleep 4
    drawer_open && method=key
fi
echo "DRAWER_METHOD=$method"
# What the drawer is actually made of. Our theme rules for .window-picker and .workspace-thumbnails changed
# nothing in the frame (runs 49503245735, 49503935073, 49504691518), so rather than keep guessing at class names
# the gate asks the shell for the visible actors and their style classes.
DUMP_JS='let out = []; let walk = (a, d) => { if (d > 9 || out.length > 120) return; try { if (a.visible) { let b = a.get_transformed_extents ? a.get_transformed_extents().get_bounding_box() : null; out.push(d + ":" + (a.name || "-") + "[" + (a.get_style_class_name ? a.get_style_class_name() : "") + "]" + (a.constructor ? a.constructor.name : "") + (b ? "@" + Math.round(b.get_width()) + "x" + Math.round(b.get_height()) : "")); } } catch (e) {} let kids = a.get_children ? a.get_children() : []; kids.forEach(c => walk(c, d + 1)); }; walk(Main.layoutManager.overviewGroup, 0); out.join(" ~ ")'
DUMP=$(gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
    --method org.gnome.Shell.Eval "$DUMP_JS" 2>/dev/null || true)
echo "DRAWER_ACTORS=$DUMP" | tr ',' ';' | cut -c1-3000

echo "DRAWER_BYTES=$(stat -c%s /tmp/dex-drawer.png)"

test "$(stat -c%s /tmp/dex-taskbar.png)" -gt 20000
test "$(stat -c%s /tmp/dex-drawer.png)" -gt 20000
[ "$failed" -eq 0 ] || { echo "FAIL: one or more extensions were not loaded"; exit 1; }

# Which language the shell itself believes it is in: the RTL question needs this as evidence, not a guess from a
# picture.
if [ -r "/proc/$SHELL_PID/environ" ]; then
    tr '\0' '\n' < "/proc/$SHELL_PID/environ" | grep -E '^(LANG|LC_ALL|LANGUAGE)=' | sed 's/^/SHELL_ENV=/' || true
    echo "SHELL_ALIVE=yes"
else
    # The container's shell shuts itself down about 30 s in; a missing /proc entry used to abort this script
    # under set -e and cost us the assertions that follow.
    echo "SHELL_ALIVE=no (exited before the assertions; see /tmp/shell.log)"
fi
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


