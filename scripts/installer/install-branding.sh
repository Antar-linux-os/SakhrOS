#!/bin/sh
# install-branding.sh - install our Calamares branding component and point settings.conf at it.
#
# Calamares reads the component named by `branding:` in settings.conf, from SHARE/calamares/branding or from
# /etc/calamares/branding. Debian's calamares-settings-debian ships settings.conf with `branding: debian`,
# which is why every frame before this showed the Debian swirl; changing that one line and dropping our
# component beside it is the whole job.
#
# Usage:
#   sh scripts/installer/install-branding.sh [SETTINGS.conf] [BRANDING_DIR]
# Defaults: /etc/calamares/settings.conf, /etc/calamares/branding
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SETTINGS="${1:-/etc/calamares/settings.conf}"
BRANDING_DIR="${2:-/etc/calamares/branding}"
SRC="$REPO_ROOT/branding/sakhr"

say() { printf '%s\n' "$*"; }

[ -f "$SETTINGS" ] || { say "STOP: no settings.conf at $SETTINGS"; exit 1; }
for f in branding.desc palm.png wallpaper.jpg stylesheet.qss; do
    [ -f "$SRC/$f" ] || { say "STOP: branding component is missing $f"; exit 1; }
done

DEST="$BRANDING_DIR/sakhr"
mkdir -p "$DEST"
for f in branding.desc palm.png wallpaper.jpg stylesheet.qss; do
    cp "$SRC/$f" "$DEST/$f"
done
say "== branding component installed at $DEST"
ls -l "$DEST"

if grep -q '^branding:' "$SETTINGS"; then
    sed -i 's|^branding:.*|branding: sakhr|' "$SETTINGS"
else
    printf 'branding: sakhr\n' >> "$SETTINGS"
fi
say "== settings.conf now says:"
grep -n '^branding:' "$SETTINGS"
