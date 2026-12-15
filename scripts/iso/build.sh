#!/bin/sh
# build.sh - build one bootable SakhrOS ISO with Debian's live-build, and report what is in it.
#
# Debian base (trixie), our Calamares with our branding and Arabic, the lightened GNOME session with the DeX bar
# from scripts/desktop, Wine present. No Waydroid: the Android layer is a hardware item now.
#
# Needs root (live-build mounts and chroots). Run from the repository root:
#   sh scripts/iso/build.sh
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$REPO_ROOT"
WORK=${WORK:-/tmp/sakhr-iso}
say() { printf '%s\n' "$*"; }

rm -rf "$WORK"
mkdir -p "$WORK/config"
cd "$WORK"

say "== live-build $(lb --version 2>/dev/null | head -1)"
lb config noauto \
    --mode debian \
    --distribution trixie \
    --architectures amd64 \
    --debian-installer false \
    --archive-areas "main contrib non-free-firmware" \
    --binary-images iso-hybrid \
    --bootappend-live "boot=live components locales=ar_EG.UTF-8 keyboard-layouts=us,ara timezone=Africa/Cairo console=ttyS0,115200" \
    --apt-recommends false \
    --iso-application "SakhrOS" \
    --iso-publisher "SakhrOS, https://github.com/Antar-linux-os/SakhrOS" \
    --iso-volume "SAKHROS_V01" \
    --memtest none \
    --firmware-binary false \
    --firmware-chroot false \
    --win32-loader false

# Our boot menu. The splash is 640x480 because that is the VGA mode the menu runs in; the Debian logo and Debian's
# version strings were baked into the stock splash, which is why the first boot test photographed Debian's product
# name on a SakhrOS image (run 49523891890).
if [ -d "$REPO_ROOT/iso/bootloaders" ]; then
    mkdir -p config/bootloaders
    cp -a "$REPO_ROOT/iso/bootloaders/." config/bootloaders/
    say "== boot menu branding: $(ls "$REPO_ROOT"/iso/bootloaders/isolinux | tr '\n' ' ')"
fi

# What goes on it.
mkdir -p config/package-lists
cp "$REPO_ROOT/iso/packages.list" config/package-lists/sakhros.list.chroot

# Our own files: the theme, the branding, the scripts that apply the look, and the Calamares overlay.
mkdir -p config/includes.chroot/usr/local/lib/sakhros
cp -a "$REPO_ROOT/theme" "$REPO_ROOT/desktop" "$REPO_ROOT/branding" config/includes.chroot/usr/local/lib/sakhros/
cp -a "$REPO_ROOT/scripts" config/includes.chroot/usr/local/lib/sakhros/
# Calamares is configured by us: Debian's settings.conf, then our branding component and our Arabic catalogue.
mkdir -p config/includes.chroot/etc/calamares
if [ -f "$REPO_ROOT/branding/sakhr/branding.desc" ]; then
    cp -a "$REPO_ROOT/branding/sakhr" config/includes.chroot/etc/calamares/branding-sakhr
fi

# Arabic has to exist in the image before anything asks for it: the desktop hook verifies that the catalogue
# returns our Arabic text, and gettext answers in English if ar_EG.UTF-8 was never generated (run 49508872033
# stopped exactly there). Hooks run in name order, so this one is 0050 and the desktop hook is 0100.
cat > config/hooks/live/0050-sakhros-locale.hook.chroot <<'LOCALE'
#!/bin/sh
set -eu
for loc in "ar_EG.UTF-8 UTF-8" "en_US.UTF-8 UTF-8"; do
    grep -qxF "$loc" /etc/locale.gen 2>/dev/null || printf '%s\n' "$loc" >> /etc/locale.gen
done
locale-gen
# The live session's default language, and the same one the installer and the desktop are checked in.
printf 'LANG=ar_EG.UTF-8\n' > /etc/default/locale
LOCALE
chmod +x config/hooks/live/0050-sakhros-locale.hook.chroot

# The first screen after the boot menu is the text console, and the first thing on it was "Debian GNU/Linux 13
# debian ttyS0" with a hostname of "debian" (boot test 49540777089). Our name, our hostname.
cat > config/hooks/live/0060-sakhros-identity.hook.chroot <<'IDENTITY'
#!/bin/sh
set -eu
printf 'SakhrOS v0.1 \\n \\l\n\n' > /etc/issue
printf 'SakhrOS v0.1 \\n \\l\n\n' > /etc/issue.net
printf 'sakhr\n' > /etc/hostname
sed -i 's/^127\.0\.1\.1.*/127.0.1.1\tsakhr/' /etc/hosts 2>/dev/null || true
IDENTITY
chmod +x config/hooks/live/0060-sakhros-identity.hook.chroot

# The hook that applies the desktop inside the image, so the live session starts as our desktop rather than as
# stock GNOME with our files sitting unused on disk.
mkdir -p config/hooks/live
cat > config/hooks/live/0100-sakhros-desktop.hook.chroot <<'HOOK'
#!/bin/sh
set -eu
cd /usr/local/lib/sakhros
# The same script the gate runs, applied to the image's own root filesystem. It writes gsettings and dconf, which
# need a session bus; a hook has none, so it gets one for the length of the script - the same way the gate does.
dbus-run-session -- sh scripts/desktop/apply-dex.sh
# Our installer branding, over Debian's settings.conf, so the live image's installer is ours and in Arabic.
if [ -f /usr/local/lib/sakhros/branding/sakhr/branding.desc ]; then
    mkdir -p /etc/calamares/branding
    cp -a /usr/local/lib/sakhros/branding/sakhr /etc/calamares/branding/sakhr
    if [ -f /etc/calamares/settings.conf ]; then
        sed -i 's|^branding:.*|branding: sakhr|' /etc/calamares/settings.conf
    fi
fi
# System-wide defaults, so a live user gets the Arabic session and our look without a first-run dialog.
mkdir -p /etc/dconf/profile /etc/dconf/db/local.d
printf '%s\n' 'user-db:user' 'system-db:local' > /etc/dconf/profile/user
cat > /etc/dconf/db/local.d/00-sakhros <<'DCONF'
[org/gnome/desktop/interface]
gtk-theme='Sakhr'
color-scheme='prefer-dark'
[org/gnome/shell]
favorite-apps=['org.gnome.Nautilus.desktop','org.gnome.Terminal.desktop','org.gnome.Settings.desktop','org.gnome.Software.desktop','firefox-esr.desktop']
[org/gnome/shell/extensions/user-theme]
name='Sakhr'
DCONF
dconf update || true
HOOK
chmod +x config/hooks/live/0100-sakhros-desktop.hook.chroot

say "== lb build (this is the long part: debootstrap, then the chroot, then the squashfs)"
# The exit status has to survive the pipe: a green job with no ISO is the defect class we keep hitting.
lb build > "$WORK/build.log" 2>&1 || rc=$?
rc=${rc:-0}
tail -40 "$WORK/build.log" || true
if [ "$rc" -ne 0 ]; then
    say "LB_BUILD_EXIT=$rc"
fi
ISO=$(ls -1 "$WORK"/*.iso 2>/dev/null | head -1)
if [ -z "$ISO" ]; then
    say "ISO_RESULT=none"
    say "STOP: no ISO was produced; the tail of the log is above and the whole log is $WORK/build.log"
    exit 1
fi
SIZE=$(stat -c%s "$ISO")
say "ISO_PATH=$ISO"
say "ISO_BYTES=$SIZE"
say "ISO_MIB=$((SIZE / 1048576))"
if command -v du >/dev/null 2>&1 && [ -f "$WORK/binary/live/filesystem.squashfs" ]; then
    SQ=$(stat -c%s "$WORK/binary/live/filesystem.squashfs")
    say "SQUASHFS_BYTES=$SQ"
    say "SQUASHFS_MIB=$((SQ / 1048576))"
fi
if [ -d "$WORK/chroot" ] && command -v chroot >/dev/null 2>&1; then
    PKGS=$(chroot "$WORK/chroot" dpkg-query -f '${Package}\n' -W 2>/dev/null | wc -l || echo 0)
    say "PACKAGES=$PKGS"
    say "--- ten largest installed packages"
    chroot "$WORK/chroot" sh -c "dpkg-query -W -f='\${Installed-Size}\t\${Package}\n' 2>/dev/null | sort -rn | head -10" || true
fi
if command -v sha256sum >/dev/null 2>&1; then
    say "ISO_SHA256=$(sha256sum "$ISO" | cut -d" " -f1)"
fi
say "ISO_RESULT=ok"
