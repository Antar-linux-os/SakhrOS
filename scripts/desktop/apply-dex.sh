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
    # GNOME 48 on trixie does not ship a single gnome-shell.css: the theme GResource carries gnome-shell-dark.css,
    # gnome-shell-light.css and gnome-shell-high-contrast.css. Extracting only the old name produced a stock file
    # of a few hundred bytes, so the theme we installed was our overrides and nothing else - which is why the
    # drawer kept GNOME's own background and why a rule for a GNOME 48 actor had no visible effect (run
    # 49503935073: "theme installed at /usr/share/themes/Sakhr (5568 bytes of shell css)").
    for res in /usr/share/gnome-shell/gnome-shell-theme.gresource \
               /usr/lib/gnome-shell/gnome-shell-theme.gresource; do
        [ -f "$res" ] || continue
        for member in /org/gnome/shell/theme/gnome-shell-dark.css \
                      /org/gnome/shell/theme/gnome-shell.css \
                      /org/gnome/shell/theme/gnome-shell-light.css; do
            if gresource extract "$res" "$member" > /tmp/stock-gnome-shell.css 2>/dev/null &&
               [ "$(wc -c < /tmp/stock-gnome-shell.css)" -gt 20000 ]; then
                STOCK=/tmp/stock-gnome-shell.css
                say "== extracted the stock stylesheet $member from $res ($(wc -c < "$STOCK") bytes)"
                break 2
            fi
        done
        say "== $res carries no usable stylesheet; it carries:"
        gresource list "$res" 2>/dev/null | grep -i 'css$' | head -5 || true
    done
fi
[ -n "$STOCK" ] || { say "STOP: no stock gnome-shell stylesheet found, as a file or in a GResource"; exit 1; }
say "== shell theme: $STOCK + our overrides"
cat "$STOCK" "$SRC/gnome-shell/overrides.css" > "$THEME/gnome-shell/gnome-shell.css"
say "== theme installed at $THEME ($(wc -c < "$THEME/gnome-shell/gnome-shell.css") bytes of shell css)"

# ---- Arabic catalogue corrections --------------------------------------------------------------------------
# Data only: two gettext entries and the clock's format string, for defects that are in Debian's packages rather
# than in our configuration. The script pins the package versions, checks the shipped code still asks the msgid,
# and fails if the correction does not take effect. See desktop/l10n/README.md.
if [ "$(id -u)" -eq 0 ]; then
    sh "$REPO_ROOT/scripts/desktop/install-l10n-supplement.sh"
else
    say "== not root: the Arabic catalogue corrections belong to the package, skipping here"
fi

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
# systemd starts this script with no HOME, and `set -u` turned that into an abort inside the extension loop
# (guest run 49498594243: "apply-dex.sh: 101: HOME: parameter not set", 19 s in, before the session).
HOMEDIR="${HOME:-/root}"
: > "$UUIDS_OUT"
if command -v gnome-extensions >/dev/null 2>&1; then
    # gnome-extensions list came back empty in a container as root (run 49483799677), so the extension
    # directories are read directly as well. A directory name IS the uuid.
    INSTALLED=$(gnome-extensions list 2>/dev/null || true)
    for dir in /usr/share/gnome-shell/extensions/*/ \
               /usr/local/share/gnome-shell/extensions/*/ \
               "${XDG_DATA_HOME:-$HOMEDIR/.local/share}/gnome-shell/extensions"/*/; do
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
D2P=org.gnome.shell.extensions.dash-to-panel
# Dash to Panel 68-2's panelSettings.js reads a JSON object of per-monitor values and permits an index
# fallback. Target monitor 0 for the single-display v0.1 check. The value is an ordered array, as in
# panelPositions.js: stackedTL is physical left, centerMonitor is centred, and stackedBR is physical right.
# In Arabic, the clock and status area are on the trailing (left) edge; the apps button is on the right.
# Dash to Panel pops its own "has been updated" notification the first time it sees a version it has not
# recorded, which lands in the middle of the first frame a person sees (run 49501625869). Mark the installed
# version as already seen, so nothing of ours shows a notification we did not write.
D2P_UUID=$(grep -m1 dash-to-panel "$UUIDS_OUT" || true)
D2P_META="/usr/share/gnome-shell/extensions/${D2P_UUID}/metadata.json"
if [ -n "$D2P_UUID" ] && [ -f "$D2P_META" ]; then
    D2P_VERSION=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$D2P_META" | head -1)
    if [ -n "$D2P_VERSION" ]; then
        set_key "$D2P" extension-version "$D2P_VERSION"
    fi
fi
set_key "$D2P" panel-positions "'{\"0\":\"BOTTOM\"}'"
set_key "$D2P" panel-lengths "'{\"0\":100}'"
# Element order, left to right in physical pixels. dash-to-panel 68-2 takes an ordered array per monitor, and the
# names are its own (panelPositions.js): stackedTL, centerMonitor, stackedBR. Arabic puts the status area on the
# trailing (left) edge and the apps button on the leading (right) edge.
layout='{"0":[{"element":"desktopButton","visible":true,"position":"stackedTL"},{"element":"dateMenu","visible":true,"position":"stackedTL"},{"element":"systemMenu","visible":true,"position":"stackedTL"},{"element":"rightBox","visible":true,"position":"stackedTL"},{"element":"activitiesButton","visible":false,"position":"stackedTL"},{"element":"leftBox","visible":false,"position":"stackedTL"},{"element":"centerBox","visible":false,"position":"stackedTL"},{"element":"taskbar","visible":true,"position":"centerMonitor"},{"element":"showAppsButton","visible":true,"position":"stackedBR"}]}'
set_key "$D2P" panel-element-positions "'$layout'"
# Geometry follows the DeX brief the owner gave on 2026-12-15: a substantial bar, not a status strip. That is
# taller and chunkier than the mockup's own tokens (docs/design-tokens.md: panel-height 46, pinned-btn 32x34,
# task-icon 16); the colours below still come from those tokens. Recorded as a deliberate departure, not a
# substitution: the brief won on weight, the tokens own the palette.
set_key "$D2P" panel-sizes "'{\"0\":60}'"
set_key "$D2P" panel-side-padding "12"
set_key "$D2P" panel-top-bottom-margins "0"
set_key "$D2P" panel-top-bottom-padding "0"
# icon ~38 px inside the 60 px bar: padding and margin come out of the panel size
set_key "$D2P" appicon-padding "6"
set_key "$D2P" appicon-margin "4"
set_key "$D2P" appicon-style "'NORMAL'"
# hover and press get the theme's own surface and rounding, so the bar reads as a designed surface
set_key "$D2P" highlight-appicon-hover "true"
set_key "$D2P" highlight-appicon-hover-background-color "'#2c2f32'"
set_key "$D2P" highlight-appicon-pressed-background-color "'#34373b'"
set_key "$D2P" highlight-appicon-hover-border-radius "10"
set_key "$D2P" trans-use-custom-bg "true"
set_key "$D2P" trans-bg-color "'#1c1e20'"
# the running indicator has to be visible at a glance, in the tokens' task-label grey
set_key "$D2P" dot-size "6"
set_key "$D2P" dot-position "'BOTTOM'"
set_key "$D2P" dot-color-override "true"
set_key "$D2P" dot-color-1 "'#c6cbd1'"
set_key "$D2P" dot-color-2 "'#c6cbd1'"
set_key "$D2P" dot-color-3 "'#c6cbd1'"
set_key "$D2P" dot-color-4 "'#c6cbd1'"
set_key "$D2P" dot-color-dominant "true"
set_key "$D2P" dot-style-focused "'DOTS'"
set_key "$D2P" dot-style-unfocused "'DOTS'"
set_key "$D2P" tray-size "22"
set_key "$D2P" tray-padding "10"
# a desktop, not an overview: the session should land on the wallpaper with the bar on it
set_key "$D2P" hide-overview-on-startup "true"
set_key "$D2P" show-window-previews "false"
set_key "$D2P" trans-use-custom-opacity "true"
set_key "$D2P" trans-panel-opacity "1.0"
set_key "$D2P" trans-use-custom-gradient "false"
set_key "$D2P" group-apps "true"
set_key "$D2P" show-running-apps "true"
set_key "$D2P" animate-app-switch "true"
set_key "$D2P" animate-window-launch "true"
set_key "$D2P" show-favorites "true"
set_key "$D2P" show-favorites-all-monitors "false"
say "== dash-to-panel keys this version has:"
gsettings list-keys "$D2P" 2>/dev/null | tr '\n' ' ' || say "(schema missing)"
say ""
say "== enabled extensions:"
gsettings get org.gnome.shell enabled-extensions || true
