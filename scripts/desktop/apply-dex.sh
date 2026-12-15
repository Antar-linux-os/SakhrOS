#!/bin/sh
# apply-dex.sh - apply the SakhrOS desktop look: the DeX-style taskbar, our theme, our wallpaper.
#
# Extensions and theme only: no shell fork, no vendored third-party code. Every extension named here is a Debian
# package (see desktop/extensions.txt for the pinned versions), and every colour comes from the desktop's own
# tokens in Antar-linux-os/Sakhr (docs/design-tokens.md).
#
# Needs a session bus, because it writes gsettings and dconf:
#   dbus-run-session -- sh scripts/desktop/apply-dex.sh
#
# Usage:
#   sh scripts/desktop/apply-dex.sh [THEME_DIR] [SHARE_DIR]
# Defaults: /usr/share/themes/Sakhr under SHARE_DIR=/usr/share
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SHARE="${2:-/usr/share}"
THEME="$SHARE/themes/Sakhr"
SRC="$REPO_ROOT/theme/sakhr"
WALLPAPER="$SHARE/backgrounds/sakhr/sakhr.jpg"

say() { printf '%s\n' "$*"; }

for f in index.theme gtk-3.0/gtk.css gtk-4.0/gtk.css gnome-shell/overrides.css backgrounds/sakhr.jpg; do
    [ -f "$SRC/$f" ] || { say "STOP: theme file missing: $SRC/$f"; exit 1; }
done

# ---- the theme ---------------------------------------------------------------------------------------------
mkdir -p "$THEME/gtk-3.0" "$THEME/gtk-4.0" "$THEME/gnome-shell" "$SHARE/backgrounds/sakhr"
cp "$SRC/index.theme" "$THEME/index.theme"
cp "$SRC/gtk-3.0/gtk.css" "$THEME/gtk-3.0/gtk.css"
cp "$SRC/gtk-4.0/gtk.css" "$THEME/gtk-4.0/gtk.css"
cp "$SRC/backgrounds/sakhr.jpg" "$WALLPAPER"

# The shell theme is the stock stylesheet with our overrides appended, so it keeps every rule the installed
# gnome-shell needs and cannot fall out of step with the version Debian ships. Concatenating rather than
# copying-and-editing is deliberate: a new gnome-shell release brings its own stylesheet and we inherit it.
STOCK=""
for candidate in /usr/share/gnome-shell/theme/gnome-shell.css \
                 /usr/share/gnome-shell/gnome-shell.css \
                 /usr/share/gnome-shell/theme/Yaru/gnome-shell.css; do
    [ -f "$candidate" ] && STOCK="$candidate" && break
done
# GNOME 45 and later ship the stylesheet inside a GResource rather than as a file - measured in run 49479624374,
# where none of the three paths above existed on trixie and this script stopped. Extract it instead.
if [ -z "$STOCK" ] && command -v gresource >/dev/null 2>&1; then
    for res in /usr/share/gnome-shell/gnome-shell-theme.gresource \
               /usr/lib/gnome-shell/gnome-shell-theme.gresource \
               /usr/share/gnome-shell/gnome-shell-theme.gresource; do
        [ -f "$res" ] || continue
        if gresource extract "$res" /org/gnome/shell/theme/gnome-shell.css > /tmp/stock-gnome-shell.css 2>/dev/null; then
            STOCK=/tmp/stock-gnome-shell.css
            say "== extracted the stock stylesheet from $res"
            break
        fi
        say "== $res did not carry /org/gnome/shell/theme/gnome-shell.css; it carries:"
        gresource list "$res" 2>/dev/null | grep -i 'css$' | head -5 || true
    done
fi
[ -n "$STOCK" ] || { say "STOP: no stock gnome-shell stylesheet found, as a file or in a GResource"; exit 1; }
say "== shell theme: $STOCK + our overrides"
cat "$STOCK" "$SRC/gnome-shell/overrides.css" > "$THEME/gnome-shell/gnome-shell.css"
say "== theme installed at $THEME ($(wc -c < "$THEME/gnome-shell/gnome-shell.css") bytes of shell css)"

# ---- settings ----------------------------------------------------------------------------------------------
set_key() {
    schema="$1"; key="$2"; value="$3"
    if gsettings list-keys "$schema" 2>/dev/null | grep -qx "$key"; then
        gsettings set "$schema" "$key" "$value" && say "set $schema $key = $value"
    else
        say "skip $schema $key (this version has no such key)"
    fi
}

set_key org.gnome.desktop.interface gtk-theme "'Sakhr'"
set_key org.gnome.desktop.interface color-scheme "'prefer-light'"
set_key org.gnome.desktop.background picture-uri "'file://$WALLPAPER'"
set_key org.gnome.desktop.background picture-uri-dark "'file://$WALLPAPER'"
set_key org.gnome.desktop.background picture-options "'zoom'"
set_key org.gnome.desktop.screensaver picture-uri "'file://$WALLPAPER'"

# The shell theme needs the user-theme extension to be selectable at all.
set_key org.gnome.shell.extensions.user-theme name "'Sakhr'"

# Extensions: ours are the Debian packages in desktop/extensions.txt. Nothing else is enabled.
set_key org.gnome.shell enabled-extensions \
    "['dash-to-panel@jderose9.github.io', 'user-theme@gnome-shell-extensions.gcampax.github.com', 'ubuntu-appindicators@ubuntu.com']"
set_key org.gnome.shell disable-user-extensions "false"

# ---- the taskbar -------------------------------------------------------------------------------------------
# Dash to Panel: bottom of the screen, full width, launcher centred, running applications shown with their
# indicator dots, and the status area on the trailing edge. In an RTL session the trailing edge is the left, and
# the shell mirrors the panel itself; the frame is what checks that, not this script.
D2P=org.gnome.shell.extensions.dash-to-panel
set_key "$D2P" panel-position "'BOTTOM'"
set_key "$D2P" panel-lengths "[100]"
set_key "$D2P" panel-sizes "[46]"
set_key "$D2P" panel-element-positions \
    "'{\"leftButton\":[{\"element\":\"showAppsButton\",\"visible\":true,\"position\":\"centered-monitor\"},{\"element\":\"activitiesButton\",\"visible\":false,\"position\":\"stackedTL\"},{\"element\":\"taskbar\",\"visible\":true,\"position\":\"centered-monitor\"}],\"centerButton\":[],\"rightButton\":[{\"element\":\"dateMenu\",\"visible\":true,\"position\":\"stackedTR\"},{\"element\":\"systemMenu\",\"visible\":true,\"position\":\"stackedTR\"},{\"element\":\"desktopButton\",\"visible\":true,\"position\":\"stackedTR\"}]}'"
set_key "$D2P" group-apps "true"
set_key "$D2P" show-running-apps "true"
set_key "$D2P" show-apps-icon "true"
set_key "$D2P" show-apps-icon-sidebar "false"
set_key "$D2P" animate-app-switch "true"
set_key "$D2P" animate-window-launch "true"
set_key "$D2P" dot-position "'BOTTOM'"
set_key "$D2P" dot-style-focused "'DOTS'"
set_key "$D2P" dot-style-unfocused "'DOTS'"
set_key "$D2P" trans-use-custom-opacity "true"
set_key "$D2P" trans-panel-opacity "1.0"
set_key "$D2P" trans-use-custom-gradient "false"

# The drawer opens with the apps button; Super+A is the keyboard route to the same full-screen grid, and the
# gate uses it so the picture does not depend on where the button landed.
say "== dash-to-panel keys this version has:"
gsettings list-keys "$D2P" 2>/dev/null | tr '\n' ' ' || say "(schema missing)"
say ""
say "== enabled extensions:"
gsettings get org.gnome.shell enabled-extensions || true
