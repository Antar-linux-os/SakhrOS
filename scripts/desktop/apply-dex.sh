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

# The applications on the taskbar, in the order a person meets them. The store is GNOME Software until ours
# exists; the browser is firefox-esr, which is what trixie ships. Android applications join this list later.
set_key org.gnome.shell favorite-apps \
    "['org.gnome.Nautilus.desktop', 'org.gnome.Terminal.desktop', 'org.gnome.Settings.desktop', 'org.gnome.Software.desktop', 'firefox-esr.desktop']"

# The shell theme needs the user-theme extension to be selectable at all.
set_key org.gnome.shell.extensions.user-theme name "'Sakhr'"

# Extensions: ours are the Debian packages in desktop/extensions.txt. Nothing else is enabled.
#
# The uuids are ASKED FOR, not assumed: the first version of this script hardcoded
# 'dash-to-panel@jderose9.github.io' and the shell answered GetExtensionInfo with an empty dict, because that is
# not the uuid Debian's package installs (run 49481030140). gnome-extensions list is the authority.
UUIDS_OUT="${UUIDS_OUT:-/tmp/sakhr-dex-uuids}"
: > "$UUIDS_OUT"
if command -v gnome-extensions >/dev/null 2>&1; then
    # gnome-extensions list came back empty in a container as root (run 49483799677), so the extension
    # directories are read directly as well. A directory name IS the uuid.
    INSTALLED=$(gnome-extensions list 2>/dev/null || true)
    for dir in /usr/share/gnome-shell/extensions/*/ \
               /usr/local/share/gnome-shell/extensions/*/ \
               "${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"/*/; do
        [ -d "$dir" ] && INSTALLED="$INSTALLED
$(basename "$dir")"
    done
    INSTALLED=$(printf '%s\n' "$INSTALLED" | sed '/^$/d' | sort -u)
    say "== extension directories on this system:"
    ls -1 /usr/share/gnome-shell/extensions/ 2>/dev/null || say "(no system extension directory)"
    printf '%s\n' "$INSTALLED" | sed 's/^/EXT_INSTALLED=/'
    ENABLED_LIST=""
    for want in dash-to-panel user-theme appindicator; do
        uuid=$(printf '%s\n' "$INSTALLED" | grep -m1 -- "$want" || true)
        if [ -z "$uuid" ]; then
            say "STOP: no installed extension matching '$want' - check desktop/extensions.txt against the packages"
            exit 1
        fi
        printf '%s\n' "$uuid" >> "$UUIDS_OUT"
        ENABLED_LIST="$ENABLED_LIST '$uuid',"
    done
    ENABLED_LIST="[${ENABLED_LIST%,}]"
    say "== enabling: $ENABLED_LIST"
    set_key org.gnome.shell enabled-extensions "$ENABLED_LIST"
    set_key org.gnome.shell disable-user-extensions "false"
    say "== uuids written to $UUIDS_OUT:"
    cat "$UUIDS_OUT"
else
    say "STOP: no gnome-extensions command, so the extension uuids cannot be discovered"
    exit 1
fi

# ---- the taskbar -------------------------------------------------------------------------------------------
# Dash to Panel: bottom of the screen, full width, launcher centred, running applications shown with their
# indicator dots, and the status area on the trailing edge. In an RTL session the trailing edge is the left, and
# the shell mirrors the panel itself; the frame is what checks that, not this script.
D2P=org.gnome.shell.extensions.dash-to-panel
set_key "$D2P" panel-position "'BOTTOM'"
set_key "$D2P" panel-lengths "[100]"
set_key "$D2P" panel-sizes "[46]"
# The position vocabulary is the extension's own (src/panelPositions.js in 68-2): stackedTL, stackedBR,
# centered, centerMonitor. The first attempt used "centered-monitor" and "stackedTR", which are not in that list,
# so dash-to-panel ignored the whole value and laid the bar out its own way (frame from run 66050fd).
# In Arabic the start is the right and the trailing edge is the left. GNOME did NOT mirror the panel by itself
# with LANG=ar_EG.UTF-8 (frame from run 49488786138: clock and power on the right), so the sides are set here
# rather than hoped for: status area stacked on the left, apps button on the right, running applications centred.
set_key "$D2P" panel-element-positions \
    "'{\"leftButton\":[{\"element\":\"dateMenu\",\"visible\":true,\"position\":\"stackedTL\"},{\"element\":\"systemMenu\",\"visible\":true,\"position\":\"stackedTL\"},{\"element\":\"desktopButton\",\"visible\":true,\"position\":\"stackedTL\"}],\"centerButton\":[{\"element\":\"taskbar\",\"visible\":true,\"position\":\"centerMonitor\"}],\"rightButton\":[{\"element\":\"showAppsButton\",\"visible\":true,\"position\":\"stackedBR\"}]}'"
    "'{\"leftButton\":[{\"element\":\"dateMenu\",\"visible\":true,\"position\":\"stackedTL\"},{\"element\":\"systemMenu\",\"visible\":true,\"position\":\"stackedTL\"},{\"element\":\"desktopButton\",\"visible\":true,\"position\":\"stackedTL\"}],\"centerButton\":[{\"element\":\"taskbar\",\"visible\":true,\"position\":\"centered-monitor\"}],\"rightButton\":[{\"element\":\"showAppsButton\",\"visible\":true,\"position\":\"stackedTR\"}]}'"
set_key "$D2P" group-apps "true"
set_key "$D2P" show-running-apps "true"
set_key "$D2P" show-apps-icon "true"
set_key "$D2P" show-apps-icon-sidebar "false"
set_key "$D2P" animate-app-switch "true"
set_key "$D2P" animate-window-launch "true"
set_key "$D2P" show-favorites "true"
set_key "$D2P" show-favorites-all-monitors "false"
set_key "$D2P" dot-position "'BOTTOM'"
# Measurements from the tokens: a 46 px bar, 32 px launchers with a 5 px gap, 16 px icons, and a running dot in
# the theme's own grey rather than GNOME's default.
set_key "$D2P" appicon-margin "6"
set_key "$D2P" appicon-padding "6"
set_key "$D2P" dot-size "4"
set_key "$D2P" dot-color-override "true"
set_key "$D2P" dot-color-1 "'#c6cbd1'"
set_key "$D2P" dot-color-2 "'#c6cbd1'"
set_key "$D2P" dot-color-3 "'#c6cbd1'"
set_key "$D2P" dot-color-4 "'#c6cbd1'"
set_key "$D2P" dot-color-dominant "true"
set_key "$D2P" tray-size "22"
set_key "$D2P" tray-padding "8"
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
