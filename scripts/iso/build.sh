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

# Which edition this is. One build script, two package sets, and a marker inside the image, because a booted system
# has to be able to say which one it is without anyone reading the ISO's filename. `home` is the default so that a
# build with no environment says the same thing it always did.
EDITION=${SAKHR_EDITION:-home}
# The light edition is 32-bit for the machine it is for (a Pentium 4 with 768 MB and a SiS 330). Debian 13 has no
# i386 kernel at all - the trixie i386 Packages index contains zero linux-image-* packages - so 32-bit means Debian
# 12, where linux-image-686 and linux-image-686-pae exist. Everything else in the edition follows from that: the
# Calamares catalogue comes from the version bookworm actually ships (3.2.61, not 3.3.14), and the desktop is XFCE
# rather than Plasma because Plasma 6 wants a machine this one is not.
case "$EDITION" in
    home)
        EDITION_LABEL="Home"; ISO_VOLUME="SAKHROS_V01"
        DISTRO=trixie;  ARCH=amd64; BASE_NUM=13
        CALAMARES_TS_VERSION=v3.3.14
        ;;
    light)
        EDITION_LABEL="Light"; ISO_VOLUME="SAKHROS_LIGHT"
        DISTRO=bookworm; ARCH=i386; BASE_NUM=12
        CALAMARES_TS_VERSION=v3.2.61
        ;;
    *) echo "STOP: SAKHR_EDITION must be home or light, got '$EDITION'" >&2; exit 1 ;;
esac
export CALAMARES_TS_VERSION
say "== base $DISTRO/$ARCH, calamares catalogue $CALAMARES_TS_VERSION"
say "== edition $EDITION ($EDITION_LABEL)"

say "== live-build $(lb --version 2>/dev/null | head -1)"
lb config noauto \
    --mode debian \
    --distribution "$DISTRO" \
    --architectures "$ARCH" \
    --debian-installer false \
    --archive-areas "main contrib non-free-firmware" \
    --binary-images iso-hybrid \
    --bootappend-live "boot=live components locales=ar_EG.UTF-8 keyboard-layouts=us,ara timezone=Africa/Cairo console=ttyS0,115200 consoleblank=0" \
    --apt-recommends false \
    --iso-application "SakhrOS" \
    --iso-publisher "SakhrOS, https://github.com/Antar-linux-os/SakhrOS" \
    --iso-volume "$ISO_VOLUME" \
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

# The boot menu's subtitle is painted into the splash image, not drawn by isolinux, so each edition needs its own.
# The first light frame (2026-12-16 20:46) showed "Debian 13 (trixie) · live · amd64" under the title on a 32-bit
# bookworm image: the same splash.png the home build uses. splash-light.png carries the same mark and title with
# this edition's base, and a build that fails to swap it stops here rather than shipping the wrong claim.
if [ "$EDITION" = light ]; then
    [ -f "$REPO_ROOT/iso/bootloaders/isolinux/splash-light.png" ] \
        || { echo "STOP: splash-light.png is missing; the boot menu would name the wrong base" >&2; exit 1; }
    cp -f "$REPO_ROOT/iso/bootloaders/isolinux/splash-light.png" config/bootloaders/isolinux/splash.png
    cmp -s config/bootloaders/isolinux/splash.png "$REPO_ROOT/iso/bootloaders/isolinux/splash-light.png" \
        || { echo "STOP: the boot splash was not replaced" >&2; exit 1; }
    say "== boot splash: this edition's own subtitle ($(md5sum config/bootloaders/isolinux/splash.png | cut -c1-8))"
fi

# What goes on it.
mkdir -p config/package-lists
if [ "$EDITION" = light ]; then
    cp "$REPO_ROOT/iso/packages-light.list" config/package-lists/sakhros.list.chroot
else
    cp "$REPO_ROOT/iso/packages.list" config/package-lists/sakhros.list.chroot
fi
say "== package list: $(basename "$(ls config/package-lists/*.list.chroot)")"

# The light edition carries its own .deb pool: the SiS 2D driver, which Debian dropped in 2013 and which no archive
# package replaces. live-build installs config/packages.chroot after the package lists, so its dependencies
# (xserver-xorg-core) are already present when dpkg runs.
if [ "$EDITION" = light ]; then
    mkdir -p config/packages.chroot
    cp "$REPO_ROOT"/iso/packages/*.deb config/packages.chroot/
    say "== extra .debs: $(ls config/packages.chroot | tr '\n' ' ')"
fi

# The light edition's installer has to accept the machine it is for: an 8 GB disk and 768 MB of RAM. Debian's own
# welcome.conf refuses far below that, and a refused install is not a smaller install. The numbers here are the
# ones the walk on an 8 GB disk has to prove; the measured installed size lives in docs/light.md.
if [ "$EDITION" = light ]; then
    # This block runs before the Calamares overlay below creates its directories, so make ours first: the first
    # light build stopped here with "cannot create .../modules/welcome.conf: Directory nonexistent" (run
    # 49854387595, job sakhr iso (light)).
    mkdir -p config/includes.chroot/etc/calamares/modules
    # The keys have to sit inside a "requirements" map. At v3.2.61, src/modules/welcome/Config.cpp:422-429 passes
    # only configurationMap.value("requirements") to the checker, and with anything else it logs "no valid
    # requirements map found in welcome" and checks nothing at all. This file used to carry requiredStorage and
    # requiredRam at the top level, so the welcome page checked nothing: a 2 GiB disk went through every page and
    # died inside unpackfs with rsync's error 11 and a 100% full target (frames w185full, w186d2, 2026-12-17).
    # WelcomeViewStep::isNextEnabled() returns the widget's verdict, so a requirement that is really checked does
    # block the Next button rather than only printing a warning.
    #
    # The numbers are the edition's floor and they come from measurement, not from a round number just above the
    # footprint: the unpack writes more than the settled system, so the disk figure has to cover the peak.
    # docs/light.md carries both figures and how they were taken; they are overridable from the environment so the
    # build that follows a measurement does not need a source edit.
    SAKHR_MIN_DISK_GIB=${SAKHR_MIN_DISK_GIB:-5.0}
    SAKHR_MIN_RAM_GIB=${SAKHR_MIN_RAM_GIB:-0.5}
    cat > config/includes.chroot/etc/calamares/modules/welcome.conf <<WELCOME
---
showSupportUrl: false
showKnownIssuesUrl: false
showReleaseNotesUrl: false
requirements:
    requiredStorage: $SAKHR_MIN_DISK_GIB
    requiredRam: $SAKHR_MIN_RAM_GIB
    # No power check (a desktop has no battery, and the check refuses a machine with none) and no screen check
    # (1024x600 netbooks are in scope for this edition).
    check:
        - storage
        - ram
WELCOME
    say "== welcome.conf: requirements map, requiredStorage $SAKHR_MIN_DISK_GIB GiB, requiredRam $SAKHR_MIN_RAM_GIB GiB"
fi

# The light edition's desktop: XFCE wearing the home edition's identity. Same wallpaper, same dark flat theme, same
# icons, same Arabic, panel at the bottom with the menu at the leading edge and one clock at the trailing edge, the
# way the home build's own frames show it. Written as files rather than set by clicking, so a build either lands
# them or fails.
if [ "$EDITION" = light ]; then
    # Colloid, the icon theme he chose ("خلينا ف الأخير colloid", 2026-12-16 20:44) and said the colour of does not
    # matter. Debian packages no Colloid, so upstream's source is vendored at a pinned commit and unpacked by the
    # desktop hook. GPL-3.0: the licence text and the source address travel into the image with it.
    # The hash is GitHub's archive of that commit. If GitHub ever regenerates the archive this build stops instead of
    # shipping a different theme than the one reviewed.
    COLLOID_COMMIT=ceac6608ecd0e40025cbc2ebbd32bf0e0f4ebc6a
    COLLOID_SHA256=3f731f9f13b1c1403893561ff92adec7b3ab07c5495f55c78c111b07a10a296e
    COLLOID_TARBALL=${TMPDIR:-/tmp}/colloid-icon-theme-$COLLOID_COMMIT.tar.gz
    if [ ! -s "$COLLOID_TARBALL" ]; then
        curl -fsSL -o "$COLLOID_TARBALL" \
            "https://github.com/vinceliuice/Colloid-icon-theme/archive/$COLLOID_COMMIT.tar.gz" \
            || { say "STOP: could not download the Colloid icon theme"; exit 1; }
    fi
    echo "$COLLOID_SHA256  $COLLOID_TARBALL" | sha256sum -c - >/dev/null \
        || { say "STOP: the Colloid tarball does not match the pinned hash"; exit 1; }
    mkdir -p config/includes.chroot/usr/local/lib/sakhros
    cp -f "$COLLOID_TARBALL" config/includes.chroot/usr/local/lib/sakhros/colloid-icon-theme.tar.gz
    say "== colloid icon theme $COLLOID_COMMIT vendored, sha256 verified"
fi

if [ "$EDITION" = light ]; then
    mkdir -p config/hooks/live
    cat > config/hooks/live/0130-sakhros-xfce.hook.chroot <<'XFCE'
#!/bin/sh
# Written by scripts/iso/build.sh for SAKHR_EDITION=light.
set -eu
fail=0
check() { if ! eval "$2" >/dev/null 2>&1; then echo "XFCE_ASSERT_FAILED: $1" >&2; fail=1; fi; }
SRC=/usr/local/lib/sakhros

# Our theme, under the name XFCE and GTK look for.
mkdir -p /usr/share/themes
if [ -d "$SRC/theme/sakhr" ]; then
    rm -rf /usr/share/themes/sakhr
    cp -a "$SRC/theme/sakhr" /usr/share/themes/sakhr
fi

# Our wallpaper, in one place both the desktop and the greeter read.
mkdir -p /usr/share/backgrounds
# The same wallpaper file the home edition paints, not the small mark-on-black: on the first light frame the desktop
# showed branding/sakhr/wallpaper.jpg (5,637 bytes, the mark centred on black) while the home frame shows the palm
# over the Arabic calligraphy, which is theme/sakhr/backgrounds/sakhr-wall-1280x800.jpg. The home build's own frame
# (live1.png, 2026-12-16) is the reference; the big sizes come first so a 1280x800 screen gets a full-size image.
for w in "$SRC/theme/sakhr/backgrounds/sakhr-wall-1280x800.jpg" "$SRC/theme/sakhr/backgrounds/sakhr-wall-1920x1080.jpg" \
         "$SRC/theme/sakhr/backgrounds/sakhr.jpg" "$SRC/branding/sakhr/wallpaper.jpg"; do
    if [ -f "$w" ]; then cp -f "$w" /usr/share/backgrounds/sakhros.jpg; break; fi
done

# Arabic, Cairo, and the numbers and dates that follow from it.
cat > /etc/default/locale <<'LOCALE'
LANG=ar_EG.UTF-8
LC_ADDRESS=ar_EG.UTF-8
LC_IDENTIFICATION=ar_EG.UTF-8
LC_MEASUREMENT=ar_EG.UTF-8
LC_MONETARY=ar_EG.UTF-8
LC_NAME=ar_EG.UTF-8
LC_NUMERIC=ar_EG.UTF-8
LC_PAPER=ar_EG.UTF-8
LC_TELEPHONE=ar_EG.UTF-8
LC_TIME=ar_EG.UTF-8
LOCALE
printf '%s\n' 'Africa/Cairo' > /etc/timezone

# GTK: our theme, the home edition's icons, and an Arabic-first font.
mkdir -p /etc/gtk-3.0 /etc/xdg/gtk-3.0
for f in /etc/gtk-3.0/settings.ini /etc/xdg/gtk-3.0/settings.ini; do
    cat > "$f" <<'GTK'
[Settings]
gtk-theme-name=sakhr
gtk-icon-theme-name=Colloid-Dark
gtk-font-name=Noto Sans Arabic 10
gtk-application-prefer-dark-theme=true
gtk-cursor-theme-name=Adwaita
GTK
done

# The GTK theme the session actually uses. settings.ini above is not enough: xfsettingsd owns the XSETTINGS
# properties, and with no xsettings channel shipped it starts on its own default, so the session reported
# Net/ThemeName=Xfce on 2026-12-17 while /etc/gtk-3.0/settings.ini asked for sakhr. Every token in our theme was
# therefore applied nowhere. The channel below names it, and the same file goes into the user's home and the
# skeleton so a first login does not write an empty copy over it.
mkdir -p /etc/xdg/xfce4/xfconf/xfce-perchannel-xml
cat > /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml <<'XSET'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="sakhr"/>
    <property name="IconThemeName" type="string" value="Colloid-Dark"/>
    <property name="FontName" type="string" value="Noto Sans Arabic 10"/>
  </property>
</channel>
XSET
for d in /home/user/.config /etc/skel/.config; do
    mkdir -p "$d/xfce4/xfconf/xfce-perchannel-xml"
    cp -f /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml \
          "$d/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
done
chown -R 1000:1000 /home/user/.config 2>/dev/null || true

# The panel: bottom edge, full width, menu at the leading edge, one clock at the trailing edge.
mkdir -p /etc/xdg/xfce4/xfconf/xfce-perchannel-xml
cat > /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml <<'PANEL'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=8;x=0;y=0"/>
      <property name="length" type="uint" value="100"/>
      <property name="length-adjust" type="bool" value="false"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="size" type="uint" value="36"/>
      <property name="background-alpha" type="uint" value="100"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="8"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
        <value type="int" value="7"/>
      </property>
      <!-- The bar is dark, the way the home panel is, and it is these two keys that do it: background-style 1 for a
           solid fill, background-rgba as a FOUR-element array of doubles. Measured 2026-12-17 in the live session:
           the bar came up (16,16,19) against the wallpaper at (54,54,52). /panels/dark-mode, which is what the Debian
           default file carries, changed nothing. The 2026-12-16 image that painted no bar at all had this colour
           written as a single string, which the panel rejects and then drops the whole panel for. -->
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="array">
        <value type="double" value="0.06"/>
        <value type="double" value="0.06"/>
        <value type="double" value="0.07"/>
        <value type="double" value="0.92"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="firefox-esr.desktop"/>
      </property>
    </property>
    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="thunar.desktop"/>
      </property>
    </property>
    <property name="plugin-4" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="xfce4-terminal.desktop"/>
      </property>
    </property>
    <!-- An expanding separator pushes the tray and the clock to the trailing edge, the way the home panel has them.
         Its settings are nested inside the same string property that names the plugin, which is the form Debian's own
         default.xml uses. Written as a second sibling property with the same name, xfconf keeps only one of the two:
         measured 2026-12-17 on the 8584f4c image, where the running channel held /plugins/plugin-8/expand and
         /plugins/plugin-8/style but no /plugins/plugin-8, so the separator was dropped and the clock sat at the left
         next to the launchers. -->
    <property name="plugin-8" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-5" type="string" value="systray"/>
    <property name="plugin-6" type="string" value="pulseaudio"/>
    <!-- The clock is ours, not XFCE's. XFCE's clock formats with strftime, and strftime in this image returns Latin
         digits even under LC_ALL=ar_EG.UTF-8 (measured 2026-12-17 in the live session: date '+%H:%M' -> 00:21 and
         date '+%OH:%OM' -> 00:21, while %p did come back as the Arabic day period). The home edition shows Arabic-Indic
         digits because it ships its own widget, so this edition runs its own script in a generic monitor, the same way. -->
    <!-- The clock is ours: a generic monitor running /usr/local/bin/sakhros-clock, which prints Arabic-Indic digits
         itself. No settings for it here, deliberately. genmon 4.1.1, the version Debian 12 ships, keeps its settings
         in ~/.config/xfce4/panel/genmon-7.rc (keys Command, UpdatePeriod in MILLISECONDS, UseLabel, Text, Font) and
         reads nothing from this channel: measured 2026-12-17 in the live session, where /plugins/plugin-7/command,
         update-period and use-label were all present in the running channel and the panel still showed genmon's stock
         label, and where writing that rc file while no panel was running put ٢:٢٨ ص on the bar. The rc file is
         therefore shipped into the user's home and the skeleton further down. The panel rewrites that file from its
         own memory when it exits, so it must be in place before the first panel starts, which is what shipping it
         does. -->
    <!-- The keyboard layout indicator, next to the clock: with us,ara written by the installer, a person needs to
         see which layout is active and how to switch. No settings are written for it on purpose - xfce4-xkb-plugin
         keeps its own in its panel rc file, and inventing keys for a plugin we have not yet seen draw is how a
         plugin ends up silently dropped. The install frame decides whether it draws; if it does not, that is a
         frame-verified answer and not a guess. -->
    <property name="plugin-9" type="string" value="xkb"/>
    <property name="plugin-7" type="string" value="genmon"/>
  </property>
</channel>
PANEL

# The same panel file into the user's own config, for the live user and for any account made from the skeleton: the
# panel writes its own copy at first start, and a copy without the clock's settings is what showed genmon's stock
# label on the 2026-12-17 images.
for d in /home/user/.config /etc/skel/.config; do
    mkdir -p "$d/xfce4/xfconf/xfce-perchannel-xml"
    cp -f /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml \
          "$d/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
done
chown -R 1000:1000 /home/user/.config 2>/dev/null || true

# The clock's real settings, in the file genmon actually reads. See the plugin-7 comment above: the panel channel is
# not where this plugin keeps anything. UpdatePeriod is in milliseconds in this version (its own default is 30000).
for d in /home/user/.config /etc/skel/.config; do
    mkdir -p "$d/xfce4/panel"
    cat > "$d/xfce4/panel/genmon-7.rc" <<'GENMON'
Command=/usr/local/bin/sakhros-clock
UpdatePeriod=30000
UseLabel=0
Font=Sans 10
GENMON
done
chown -R 1000:1000 /home/user/.config 2>/dev/null || true

# The desktop: our wallpaper, icons off, so the first screen is the identity and not a home directory listing.
cat > /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml <<'DESK'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitor0" type="empty">
        <property name="image-path" type="string" value="/usr/share/backgrounds/sakhros.jpg"/>
        <property name="image-style" type="int" value="5"/>
        <property name="last-image" type="string" value="/usr/share/backgrounds/sakhros.jpg"/>
      </property>
    </property>
  </property>
  <property name="desktop-icons" type="empty">
    <property name="style" type="int" value="0"/>
  </property>
</channel>
DESK

# The greeter: our wallpaper behind it, and the live account signed in on its own so the installer is reachable
# without a password nobody was told (the same rule the home edition shipped).
mkdir -p /etc/lightdm
cat > /etc/lightdm/lightdm.conf <<'LIGHTDM'
[Seat:*]
autologin-user=user
autologin-user-timeout=0
greeter-session=lightdm-gtk-greeter
user-session=xfce
LIGHTDM
cat > /etc/lightdm/lightdm-gtk-greeter.conf <<'GREETER'
[greeter]
background=/usr/share/backgrounds/sakhros.jpg
theme-name=sakhr
icon-theme-name=Colloid-Dark
font-name=Noto Sans Arabic 11
indicators=~host;~spacer;~clock;~spacer;~session;~power
clock-format=%H:%M
GREETER

# The panel clock: Arabic-Indic digits, the way the home edition's own clock draws them.
cat > /usr/local/bin/sakhros-clock <<'CLOCK'
#!/bin/sh
# SakhrOS panel clock. Arabic-Indic digits, 12-hour, Arabic day period - what the home edition's clock shows.
# The digits are mapped here because strftime cannot supply them in this image: with LC_ALL=ar_EG.UTF-8,
# date '+%H:%M' and date '+%OH:%OM' both return Latin digits (measured 2026-12-17 on the live session), while %p
# does return the Arabic day period. So the day period is asked for, and the digits are replaced one by one.
set -eu
t=$(date '+%I:%M')
p=$(date '+%p')
case "$p" in
    *[Pp]*) ap='م' ;;
    *)      ap='ص' ;;
esac
out=$(printf '%s' "$t" | sed -e 's/0/٠/g' \
      -e 's/1/١/g' \
      -e 's/2/٢/g' \
      -e 's/3/٣/g' \
      -e 's/4/٤/g' \
      -e 's/5/٥/g' \
      -e 's/6/٦/g' \
      -e 's/7/٧/g' \
      -e 's/8/٨/g' \
      -e 's/9/٩/g')
# genmon sets its label as markup when the output carries its tags, so the text is wrapped in <txt> and given a
# light colour: the GTK theme is a light one, which would paint dark text on the dark bar (measured 2026-12-17:
# 107/255 at its brightest). The parser was proven to accept this form in the live session.
printf '<txt><span foreground="#e8e6e3">%s %s</span></txt>\n' "$out" "$ap"
CLOCK
chmod 755 /usr/local/bin/sakhros-clock

# Colloid, the icon theme he chose. Only the dark variant is kept: the other two upstream installs alongside it cost
# 55 MB of image and the desktop never asks for them.
COLLOID_TARBALL=/usr/local/lib/sakhros/colloid-icon-theme.tar.gz
if [ -f "$COLLOID_TARBALL" ]; then
    rm -rf /tmp/colloid && mkdir -p /tmp/colloid
    tar xzf "$COLLOID_TARBALL" -C /tmp/colloid
    ( cd /tmp/colloid/Colloid-icon-theme-*/ && bash ./install.sh -t default -s default -d /usr/share/icons >/dev/null )
    rm -rf /usr/share/icons/Colloid /usr/share/icons/Colloid-Light
    mkdir -p /usr/share/doc/colloid-icon-theme
    cp /tmp/colloid/Colloid-icon-theme-*/LICENSE /usr/share/doc/colloid-icon-theme/copyright
    cat > /usr/share/doc/colloid-icon-theme/SOURCE <<'SRC'
Colloid icon theme, GPL-3.0-or-later.
Upstream: https://github.com/vinceliuice/Colloid-icon-theme
Vendored at commit ceac6608ecd0e40025cbc2ebbd32bf0e0f4ebc6a, unpacked at build time by
scripts/iso/build.sh; only the Colloid-Dark variant is installed. The source of that commit is
the tarball named above, obtainable from the upstream address.
SRC
    rm -rf /tmp/colloid
fi

# Nothing to set at login for the clock: its settings are the rc file shipped above, which the panel reads before it
# draws. The xfconf-query script that used to live here wrote keys no genmon reads, so it was removed on 2026-12-17
# rather than left to report success.

check "our theme is installed"              "test -s /usr/share/themes/sakhr/gtk-3.0/gtk.css"
check "the session is told to use our theme"  "grep -q 'name=\"ThemeName\" type=\"string\" value=\"sakhr\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
check "the session is told to use Colloid"    "grep -q 'name=\"IconThemeName\" type=\"string\" value=\"Colloid-Dark\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
check "the theme name matches its directory"  "grep -q 'GtkTheme=sakhr' /usr/share/themes/sakhr/index.theme"
check "the user's xsettings carries it too"   "grep -q 'value=\"sakhr\"' /home/user/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
# No blanking and no DPMS: on the 2026-12-16 walk the live desktop went to "Display output is not active" after a
# minute of no input, which reads as a dead machine, and on the machine this edition is for it would look worse.
mkdir -p /etc/xdg/autostart
cat > /etc/xdg/autostart/sakhros-no-blank.desktop <<'NOBLANK'
[Desktop Entry]
Type=Application
Name=SakhrOS: keep the screen awake
Exec=sh -c "xset s off -dpms s noblank"
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
NOBLANK
check "the screen is told not to blank"      "test -s /etc/xdg/autostart/sakhros-no-blank.desktop"
# The entry above is one xset at login and it does not hold: xfce4-power-manager starts in the same session and
# re-applies its own DPMS and blanking values after it, so the entry reports success and the screen still goes
# dark. On the 2026-12-17 walk the live screen went to "Display output is not active" during a long install with
# nothing typed, which is a monitor with no signal, i.e. DPMS off. The values below are the power manager's own,
# so no ordering race decides it: no DPMS, no blank, no inactivity action, on AC and on battery. Same layering as
# xsettings: the channel file in /etc/xdg plus the user's home and the skeleton, so a first login does not write an
# empty copy over it.
cat > /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml <<'PWRMGR'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-power-manager" version="1.0">
  <property name="xfce4-power-manager" type="empty">
    <property name="dpms-enabled" type="bool" value="false"/>
    <property name="blank-on-ac" type="int" value="0"/>
    <property name="blank-on-battery" type="int" value="0"/>
    <property name="inactivity-on-ac" type="uint" value="0"/>
    <property name="inactivity-on-battery" type="uint" value="0"/>
    <property name="dpms-on-ac-sleep" type="uint" value="0"/>
    <property name="dpms-on-ac-off" type="uint" value="0"/>
    <property name="dpms-on-battery-sleep" type="uint" value="0"/>
    <property name="dpms-on-battery-off" type="uint" value="0"/>
    <property name="light-locker-enabled" type="bool" value="false"/>
  </property>
</channel>
PWRMGR
for d in /home/user/.config /etc/skel/.config; do
    cp -f /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml \
          "$d/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml"
done
chown -R 1000:1000 /home/user/.config 2>/dev/null || true
check "the power manager is told not to blank"  "grep -q 'name=\"dpms-enabled\" type=\"bool\" value=\"false\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml"
check "no inactivity action is armed"        "grep -q 'name=\"inactivity-on-ac\" type=\"uint\" value=\"0\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml"
check "the user's power manager carries it too" "grep -q 'name=\"dpms-enabled\" type=\"bool\" value=\"false\"' /home/user/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml"
check "the wallpaper is in the image"       "test -s /usr/share/backgrounds/sakhros.jpg"
check "the panel is at the bottom edge"     "grep -q 'p=8;x=0;y=0' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
check "the panel carries the whisker menu"  "grep -q 'whiskermenu' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
check "the panel clock plugin is installed"  "ls /usr/lib/*/xfce4/panel/plugins/libgenmon.so >/dev/null 2>&1"
check "our clock prints Arabic-Indic digits" "sh /usr/local/bin/sakhros-clock | grep -q '[٠-٩]'"
check "our clock prints markup genmon parses" "sh /usr/local/bin/sakhros-clock | grep -q '<txt><span foreground=\"#e8e6e3\">'"
check "the clock rc is in the user's home"   "test -s /home/user/.config/xfce4/panel/genmon-7.rc"
check "the clock rc is in the skeleton"      "test -s /etc/skel/.config/xfce4/panel/genmon-7.rc"
check "the clock rc points at our script"    "grep -qx 'Command=/usr/local/bin/sakhros-clock' /home/user/.config/xfce4/panel/genmon-7.rc"
check "the clock rc shows the command output" "grep -qx 'UseLabel=0' /home/user/.config/xfce4/panel/genmon-7.rc"
check "the clock rc keeps the period in ms"  "grep -qx 'UpdatePeriod=30000' /home/user/.config/xfce4/panel/genmon-7.rc"
check "no clock keys the plugin never reads" "! grep -q 'name=\"use-label\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
check "the panel is dark"                    "grep -q 'name=\"background-style\" type=\"uint\" value=\"1\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml && [ \$(grep -c 'value type=\"double\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml) -ge 4 ]"
check "the panel carries one genmon clock"   "grep -q 'value=\"genmon\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
check "the panel carries one layout indicator" "[ \$(grep -c 'value=\"xkb\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml) -eq 1 ]"
check "the layout indicator plugin is installed" "ls /usr/lib/*/xfce4/panel/plugins/libxkb.so >/dev/null 2>&1"
check "each plugin is declared once"         "[ \$(grep -c 'name=\"plugin-8\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml) -eq 1 ]"
check "the separator expands"                "grep -A3 'name=\"plugin-8\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml | grep -q 'name=\"expand\" type=\"bool\" value=\"true\"'"
check "the panel carries no second clock"    "[ \$(grep -c 'value=\"clock\"' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml) -eq 0 ]"
check "the desktop paints our wallpaper"    "grep -q '/usr/share/backgrounds/sakhros.jpg' /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml"
check "the Colloid theme is in the image"     "test -s /usr/share/icons/Colloid-Dark/index.theme"
check "the Colloid licence travels with it"  "test -s /usr/share/doc/colloid-icon-theme/copyright"
check "only the dark Colloid variant ships"  "[ ! -d /usr/share/icons/Colloid-Light ]"
check "GTK draws with Colloid"               "grep -qx 'gtk-icon-theme-name=Colloid-Dark' /etc/gtk-3.0/settings.ini"
check "the greeter draws with Colloid"       "grep -qx 'icon-theme-name=Colloid-Dark' /etc/lightdm/lightdm-gtk-greeter.conf"
check "GTK uses our theme and Arabic font"  "grep -qx 'gtk-theme-name=sakhr' /etc/gtk-3.0/settings.ini && grep -qx 'gtk-font-name=Noto Sans Arabic 10' /etc/gtk-3.0/settings.ini"
check "the greeter autologins the live user" "grep -qx 'autologin-user=user' /etc/lightdm/lightdm.conf"
check "the greeter paints our wallpaper"    "grep -qx 'background=/usr/share/backgrounds/sakhros.jpg' /etc/lightdm/lightdm-gtk-greeter.conf"
check "the light edition is Arabic"         "grep -qx 'LC_TIME=ar_EG.UTF-8' /etc/default/locale"
check "the light edition is on Cairo time"  "grep -qx 'Africa/Cairo' /etc/timezone"
check "xfce4-session is the live session"   "test -s /usr/share/xsessions/xfce.desktop"
if [ "$fail" -ne 0 ]; then
    echo "STOP: the light edition's desktop did not land in the image" >&2
    exit 1
fi
echo "XFCE_ASSERT=ok"
XFCE
    chmod +x config/hooks/live/0130-sakhros-xfce.hook.chroot
    say "== xfce hook: theme, wallpaper, panel, greeter, locale, assertions"
fi

# Arabic that reaches the applications, not only the desktop. Three things were measured on the installed 012b827
# system and each gets its own answer here:
#   1. The greeter's own Arabic catalogue (lightdm-gtk-greeter.mo, POT from 2019) does not carry "Log In", so the
#      login button stayed English while "Cancel" was already "إلغاء": the catalogue is real but old. Our own
#      translations for the visible strings are merged over the shipped catalogue; a custom greeter is not on the
#      table.
#   2. glibc's ar_EG gives Latin digits in strftime (measured: LC_ALL=ar_EG.UTF-8 date '+%I:%M %p' -> 04:51 م) and
#      ar_SA is not generated in the image at all. The hook measures ar_SA and takes it only if it really yields
#      Arabic-Indic digits, for the greeter's LC_TIME alone; otherwise the login screen keeps Latin digits and the
#      build log says so in as many words.
#   3. The applications themselves: vlc-l10n was simply absent (dpkg: un) while the session was Arabic. The sweep
#      below asks dpkg which of the image's applications ship an Arabic catalogue and refuses to build when one
#      that should have one does not.
if [ "$EDITION" = light ]; then
    mkdir -p config/includes.chroot/usr/local/lib/sakhros
    cat > config/includes.chroot/usr/local/lib/sakhros/greeter-ar-extra.po <<'GREETERPO'
msgid ""
msgstr ""
"Project-Id-Version: sakhros-greeter-extra\n"
"Content-Type: text/plain; charset=UTF-8\n"
"Content-Transfer-Encoding: 8bit\n"
"Language: ar\n"
"Plural-Forms: nplurals=6; plural=(n==0 ? 0 : n==1 ? 1 : n==2 ? 2 : n%100>=3 && n%100<=10 ? 3 : 4);\n"

msgid "Log In"
msgstr "دخول"

msgid "_Log In"
msgstr "دخول"

msgid "Enter your password"
msgstr "أدخل كلمة المرور"

msgid "Password"
msgstr "كلمة المرور"

msgid "Username"
msgstr "اسم المستخدم"

msgid "Cancel"
msgstr "إلغاء"

msgid "Session"
msgstr "الجلسة"

msgid "Language"
msgstr "اللغة"
GREETERPO
    cat > config/includes.chroot/usr/local/lib/sakhros/merge-po.py <<'MERGEPY'
#!/usr/bin/python3
# Merge our extra Arabic strings into an existing .po without overwriting a translation already there.
# Written by scripts/iso/build.sh: the greeter's shipped catalogue predates several of its own strings.
import sys
base, extra, out = sys.argv[1], sys.argv[2], sys.argv[3]

def parse(path):
    entries, cur = {}, None
    for line in open(path, encoding='utf-8'):
        line = line.rstrip('\n')
        if line.startswith('msgid '):
            cur = line[7:-1]
            entries.setdefault(cur, None)
        elif line.startswith('msgstr ') and cur is not None:
            entries[cur] = line[8:-1]
    return entries

base_e = parse(base)
for msgid, msgstr in parse(extra).items():
    if msgid == '':
        continue
    if not base_e.get(msgid):
        base_e[msgid] = msgstr
with open(out, 'w', encoding='utf-8') as f:
    f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n\n')
    for msgid, msgstr in base_e.items():
        if msgid == '' or not msgstr:
            continue
        f.write('msgid "%s"\nmsgstr "%s"\n\n' % (msgid, msgstr))
MERGEPY
    cat > config/includes.chroot/usr/local/lib/sakhros/l10n-allowlist <<'ALLOW'
# Applications with no Arabic catalogue upstream at all, one package per line with the reason.
# A package listed here is reported, not fatal: the first tool without a catalogue must not block every release.
firefox-esr-l10n-ar  langpack, not a gettext catalogue: the .xpi is checked instead
ALLOW
    cat > config/hooks/live/0140-sakhros-l10n.hook.chroot <<'L10NHOOK'
#!/bin/sh
# Written by scripts/iso/build.sh for SAKHR_EDITION=light.
# Every assertion here measures a file in the image or a real gettext lookup. A check that cannot fail is worse
# than no check: this project's defect class is green builds that measured nothing.
set -eu
fail=0
check() { if ! eval "$2" >/dev/null 2>&1; then echo "L10N_ASSERT_FAILED: $1" >&2; fail=1; fi; }
note()  { echo "L10N_NOTE: $*"; }
SRC=/usr/local/lib/sakhros
MO=/usr/share/locale/ar/LC_MESSAGES/lightdm-gtk-greeter.mo

# 1. The greeter's strings: merge our visible ones over the shipped catalogue, then prove the lookup returns Arabic.
if [ -f "$MO" ] && command -v msgunfmt >/dev/null 2>&1 && command -v msgfmt >/dev/null 2>&1; then
    msgunfmt "$MO" > /tmp/greeter-base.po
    python3 "$SRC/merge-po.py" /tmp/greeter-base.po "$SRC/greeter-ar-extra.po" /tmp/greeter-merged.po
    msgfmt -o "$MO" /tmp/greeter-merged.po
    got=$(LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 gettext -d lightdm-gtk-greeter "Log In" || true)
    echo "GREETER_LOGIN_STRING=$got"
    check "the greeter says Log In in Arabic" "[ \"$got\" != 'Log In' ] && printf '%s' \"$got\" | grep -q '[ء-ي]'"
    got2=$(LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 gettext -d lightdm-gtk-greeter "Enter your password" || true)
    echo "GREETER_PROMPT_STRING=$got2"
    check "the greeter asks for the password in Arabic" "[ \"$got2\" != 'Enter your password' ] && printf '%s' \"$got2\" | grep -q '[ء-ي]'"
else
    echo "L10N_ASSERT_FAILED: no greeter catalogue, or no gettext tools to merge into it" >&2
    fail=1
fi

# 1b. The network applet. Its Arabic catalogue ships and translates some of its own settings, but the two lines a
# person actually meets are not in it: a gettext lookup of 'You are now connected to "%s".' returns the English
# msgid unchanged and "Don't show this message again" is absent (measured on the fd1431d image, frame w374kbd8.png,
# on a desktop whose LANG is ar_EG.UTF-8). Same merge, same proof: the lookup must come back Arabic.
NMMO=/usr/share/locale/ar/LC_MESSAGES/nm-applet.mo
if [ -f "$NMMO" ] && command -v msgunfmt >/dev/null 2>&1 && command -v msgfmt >/dev/null 2>&1; then
    msgunfmt "$NMMO" > /tmp/nm-base.po
    python3 "$SRC/merge-po.py" /tmp/nm-base.po "$SRC/nm-applet-ar-extra.po" /tmp/nm-merged.po
    msgfmt -o "$NMMO" /tmp/nm-merged.po
    nmgot=$(LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 gettext -d nm-applet 'You are now connected to "%s".' || true)
    echo "NM_CONNECTED_STRING=$nmgot"
    check "the network applet says connected in Arabic" \
        "[ \"$nmgot\" != 'You are now connected to \"%s\".' ] && printf '%s' \"$nmgot\" | grep -q '[ء-ي]'"
else
    echo "L10N_ASSERT_FAILED: no nm-applet catalogue, or no gettext tools to merge into it" >&2
    fail=1
fi

# 1c. GTK's own dialog buttons. gtk30.mo is in the image but carries only the mnemonic forms from an older
# extraction, so GTK 3.24's bare "Apply", "Cancel", "OK", "Save" and the rest fall through to English while the
# sentence around them is Arabic (measured on synaptic's summary dialog, frame w401synapply3.png). The overlay
# fills the bare forms for every GTK dialog on the image, and the lookup is the assertion.
GTKMO=/usr/share/locale/ar/LC_MESSAGES/gtk30.mo
if [ -f "$GTKMO" ] && command -v msgunfmt >/dev/null 2>&1 && command -v msgfmt >/dev/null 2>&1; then
    msgunfmt "$GTKMO" > /tmp/gtk-base.po
    python3 "$SRC/merge-po.py" /tmp/gtk-base.po "$SRC/gtk30-ar-extra.po" /tmp/gtk-merged.po
    msgfmt -o "$GTKMO" /tmp/gtk-merged.po
    gtkapply=$(LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 gettext -d gtk30 "Apply" || true)
    echo "GTK_APPLY_STRING=$gtkapply"
    check "GTK's Apply button is Arabic" "[ \"$gtkapply\" != 'Apply' ] && printf '%s' \"$gtkapply\" | grep -q '[ء-ي]'"
    gtkcancel=$(LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 gettext -d gtk30 "Cancel" || true)
    echo "GTK_CANCEL_STRING=$gtkcancel"
    check "GTK's Cancel button is Arabic" "[ \"$gtkcancel\" != 'Cancel' ] && printf '%s' \"$gtkcancel\" | grep -q '[ء-ي]'"
else
    echo "L10N_ASSERT_FAILED: no GTK catalogue, or no gettext tools to merge into it" >&2
    fail=1
fi

# Synaptic's own catalogue. Measured on 88762dd in a 768 MB live guest: the quick-introduction dialog's only
# button read "Close" and the sidebar's last item read "Architecture" on an otherwise Arabic window. Neither is
# GTK's: inside that image gtk30 returns أغلق for "Close", so the GTK overlay is read, and synaptic's ar.po has
# no entry for either string. They are synaptic's own msgids ("_Close" and "Architecture"), which is why the
# catalogue in the image was correct and the window still showed English. The overlay below fills those and every
# other on-screen gap in synaptic's ar.po; the assertion is the lookup, not the file.
SYNMO=/usr/share/locale/ar/LC_MESSAGES/synaptic.mo
if [ -f "$SYNMO" ] && command -v msgunfmt >/dev/null 2>&1 && command -v msgfmt >/dev/null 2>&1; then
    msgunfmt "$SYNMO" > /tmp/syn-base.po
    python3 "$SRC/merge-po.py" /tmp/syn-base.po "$SRC/synaptic-ar-extra.po" /tmp/syn-merged.po
    msgfmt -o "$SYNMO" /tmp/syn-merged.po
    syn_ok=1
    while IFS='|' read -r synmsg synwant; do
        [ -n "$synmsg" ] || continue
        syngot=$(LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 gettext -d synaptic "$synmsg" || true)
        echo "SYNAPTIC_STRING[$synmsg]=$syngot"
        if [ "$syngot" = "$synmsg" ] || ! printf '%s' "$syngot" | grep -q '[ء-ي]'; then
            echo "SYNAPTIC_NOT_ARABIC: $synmsg -> $syngot" >&2
            syn_ok=0
        fi
    done <<'SYNCHECK'
Architecture|المعمارية
_Close|_إغلاق
Save script|حفظ السكربت
Visit Homepage|زيارة الصفحة الرئيسية
Finished.|انتهى.
Mono/CLI Infrastructure|بنية Mono/CLI
SYNCHECK
    check "synaptic's own strings are Arabic in the image" "[ \"$syn_ok\" = 1 ]"
else
    echo "L10N_ASSERT_FAILED: no synaptic catalogue, or no gettext tools to merge into it" >&2
    fail=1
fi

# Six desktop entries read English in an Arabic menu because their Name[ar] is empty. Measured on 88762dd: Install
# Debian, Advanced Network Configuration, Color Profiles, Default Applications, Text Editor Settings and Xarchiver.
# Vim is deliberately left alone - it is Vim. The script writes the name next to Name=, and the assertion greps for
# the exact line, because a file that was written and a menu that reads it are two different claims.
if [ -x "$SRC/menu-names.py" ] || [ -f "$SRC/menu-names.py" ]; then
    python3 "$SRC/menu-names.py" || fail=1
    menu_ok=1
    for pair in "install-debian.desktop|تثبيت صخر" \
                "nm-connection-editor.desktop|إعدادات الشبكة المتقدمة" \
                "xfce4-color-settings.desktop|ملفات تعريف الألوان" \
                "xfce4-mime-settings.desktop|التطبيقات الافتراضية" \
                "org.xfce.mousepad-settings.desktop|إعدادات محرر النصوص" \
                "xarchiver.desktop|مدير الأرشيف"; do
        menufile=${pair%%|*}; menuname=${pair#*|}
        if ! grep -qx "Name\[ar\]=$menuname" "/usr/share/applications/$menufile"; then
            echo "MENU_NAME_MISSING: $menufile has no Name[ar]=$menuname" >&2
            menu_ok=0
        fi
    done
    check "the six menu entries carry an Arabic name" "[ \"$menu_ok\" = 1 ]"
else
    echo "L10N_ASSERT_FAILED: menu-names.py is not in the image" >&2
    fail=1
fi

# 2. The digits. Measure ar_SA before trusting it; take it for the greeter's LC_TIME alone if it delivers
# Arabic-Indic digits, and leave the session locale exactly as it is.
if localedef -i ar_SA -f UTF-8 /tmp/as_sa >/dev/null 2>&1; then
    sa_hour=$(LOCPATH=/tmp LC_ALL=ar_SA.UTF-8 date '+%I' 2>/dev/null || true)
    echo "AR_SA_HOUR=$sa_hour"
    if printf '%s' "$sa_hour" | grep -q '[٠-٩]'; then
        localedef -i ar_SA -f UTF-8 ar_SA.UTF-8 >/dev/null 2>&1 || true
        mkdir -p /etc/systemd/system/lightdm.service.d
        printf '[Service]\nEnvironment=LC_TIME=ar_SA.UTF-8\n' > /etc/systemd/system/lightdm.service.d/locale.conf
        echo "GREETER_DIGITS=ar_SA"
        check "the greeter is given the Arabic-Indic LC_TIME" "grep -qx 'Environment=LC_TIME=ar_SA.UTF-8' /etc/systemd/system/lightdm.service.d/locale.conf"
    else
        echo "GREETER_DIGITS=latin (ar_SA gave '$sa_hour'; the login screen keeps Latin digits, documented)"
    fi
else
    echo "GREETER_DIGITS=latin (ar_SA could not be generated; the login screen keeps Latin digits, documented)"
fi

# 3. The applications, split by what a failure means. A package that ships its own Arabic catalogue and carries no
# translations in it is a defect and fails the build. A package whose Arabic lives in a separate l10n package fails
# when that package is missing - that is exactly the vlc-l10n defect, named here rather than inferred. Everything
# else is reported, because a tool with no Arabic catalogue upstream must not block a release: a check nobody can
# satisfy gets commented out within a week.
for pair in "vlc:vlc-l10n" "firefox-esr:firefox-esr-l10n-ar"; do
    app=${pair%%:*}
    l10n=${pair##*:}
    if dpkg -s "$app" >/dev/null 2>&1; then
        if dpkg -s "$l10n" >/dev/null 2>&1; then
            note "$app has its Arabic through $l10n"
        else
            echo "L10N_ASSERT_FAILED: $app is in the image without $l10n, so its menus would be English" >&2
            fail=1
        fi
    fi
done

for pkg in vlc-l10n xfce4-panel xfwm4 xfdesktop4 xfce4-session xfce4-settings thunar thunar-volman \
           xfce4-terminal mousepad ristretto xarchiver xfce4-taskmanager xfce4-whiskermenu-plugin \
           xfce4-power-manager xfce4-notifyd xfce4-screenshooter lightdm-gtk-greeter; do
    if ! dpkg -s "$pkg" >/dev/null 2>&1; then
        note "$pkg is not in the image"
        continue
    fi
    # Ask for the -data sibling as well. Debian splits several XFCE applications: the binary package carries no
    # catalogues at all and thunar-data, xfdesktop4-data and xfce4-power-manager-data carry thunar.mo, xfdesktop.mo
    # and xfce4-power-manager.mo (checked in the bookworm and trixie archives on 2026-12-17). Asking only the
    # binary package reported three fully translated applications as having no Arabic at all on the 4c74d17 build.
    # The lookup is by file path, so the domain's case does not matter here - the package split does.
    files=$( { dpkg -L "$pkg" 2>/dev/null; dpkg -L "${pkg}-data" 2>/dev/null; } \
             | grep -E '^/usr/share/locale/ar/.*\.mo$' || true)
    if [ -z "$files" ]; then
        # Reported, not fatal: on the 4c74d17 build xfdesktop4, thunar and xfce4-power-manager came back this way.
        # Whether their Arabic lives in another package is a question for the install frame, not for a guess here.
        echo "AR_CATALOGUE_ABSENT $pkg (no ar .mo in this package; see the allowlist for known cases)"
        continue
    fi
    translated=0
    for f in $files; do
        n=$(msgunfmt "$f" 2>/dev/null | grep -c '^msgstr ".' || true)
        translated=$((translated + n))
    done
    echo "AR_CATALOGUE $pkg entries=$translated files=$(printf '%s\n' "$files" | wc -l)"
    check "$pkg's Arabic catalogue actually carries translations" "[ $translated -gt 0 ]"
done

# Firefox's Arabic comes as a langpack, not a catalogue.
xf=$(dpkg -L firefox-esr-l10n-ar 2>/dev/null | grep -E '\.xpi$' | head -1 || true)
echo "FIREFOX_LANGPACK=${xf:-none}"
check "Firefox has its Arabic langpack" "[ -n \"$xf\" ] && [ -s \"$xf\" ]"

# 4. Time keeping and the tray: the installed system reported "NTP service: n/a", and VLC's cone in the tray read
# as a warning triangle in the frame.
# systemctl enable can fail in a chroot with no running systemd; the symlink is what actually matters, so it is
# made by hand when the command does not.
systemctl enable systemd-timesyncd >/dev/null 2>&1 || true
if [ ! -e /etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service ]; then
    mkdir -p /etc/systemd/system/sysinit.target.wants
    ln -sf /lib/systemd/system/systemd-timesyncd.service /etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service
fi
check "systemd-timesyncd is enabled" "[ -e /etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service ]"
if [ -f /etc/vlc/vlcrc ]; then
    sed -i 's/^#\?qt-system-tray=.*/qt-system-tray=0/' /etc/vlc/vlcrc
    check "VLC keeps no tray icon" "grep -qx 'qt-system-tray=0' /etc/vlc/vlcrc"
else
    note "/etc/vlc/vlcrc is absent; the tray icon is set per user instead"
fi

if [ "$fail" -ne 0 ]; then
    echo "STOP: the applications or the login screen would ship in English" >&2
    exit 1
fi
echo "L10N_ASSERT=ok"
L10NHOOK
    chmod +x config/hooks/live/0140-sakhros-l10n.hook.chroot
    say "== l10n hook: greeter catalogue, ar_SA digit measurement, application sweep, timesyncd, VLC tray"
fi

# The edition marker, and the assertions that make the light edition's two promises measurable inside the image
# rather than assumed from a package list: the SiS module file itself is present and loadable, and the marker says
# light. A green build that shipped no driver would be the defect class this project keeps hitting.
if [ "$EDITION" = light ]; then
    mkdir -p config/hooks/live
    cat > config/hooks/live/0120-sakhros-edition.hook.chroot <<'EDITIONHOOK'
#!/bin/sh
# Written by scripts/iso/build.sh for SAKHR_EDITION=light.
set -eu
EDITION=@EDITION@
LABEL=@LABEL@
fail=0
check() { if ! eval "$2" >/dev/null 2>&1; then echo "EDITION_ASSERT_FAILED: $1" >&2; fail=1; fi; }

printf '%s\n' "$EDITION" > /etc/sakhros-edition
sed -i '/^VARIANT=/d;/^VARIANT_ID=/d' /etc/os-release
printf 'VARIANT="SakhrOS %s"\nVARIANT_ID=%s\n' "$LABEL" "$EDITION" >> /etc/os-release

# The SiS driver ships as a .deb in the pool; what matters is the module inside the image, not the package name.
# BSD-3-clause (Thomas Winischhofer) requires the notice with the binary, so the copyright text goes in with it.
if [ -f /usr/local/lib/sakhros/iso-packages/xserver-xorg-video-sis.COPYING ]; then
    mkdir -p /usr/share/doc/xserver-xorg-video-sis
    cp /usr/local/lib/sakhros/iso-packages/xserver-xorg-video-sis.COPYING \
       /usr/share/doc/xserver-xorg-video-sis/copyright
fi

check "the SiS module file is in the image"  "test -s /usr/lib/xorg/modules/drivers/sis_drv.so"
check "the SiS module is the built driver"   "[ \$(stat -c%s /usr/lib/xorg/modules/drivers/sis_drv.so) -ge 1048576 ]"
check "the SiS module has no missing libraries" "! ldd /usr/lib/xorg/modules/drivers/sis_drv.so 2>/dev/null | grep -q 'not found'"
check "the SiS driver package is installed"  "dpkg-query -W -f='\${Status}' xserver-xorg-video-sis 2>/dev/null | grep -q 'install ok installed'"
check "the licence travels with the driver"  "test -s /usr/share/doc/xserver-xorg-video-sis/copyright"
check "the edition marker says light"        "grep -qx '$EDITION' /etc/sakhros-edition"
check "os-release carries the variant"       "grep -qx 'VARIANT_ID=$EDITION' /etc/os-release"
# The shape matters as much as the numbers: keys outside the requirements map are ignored by the module, so an
# assertion that only greps the value would pass on a file that checks nothing, which is exactly what happened.
check "the requirement check is a requirements map" "grep -qx 'requirements:' /etc/calamares/modules/welcome.conf"
check "the disk minimum is inside it"        "grep -qx '    requiredStorage: @MIN_DISK@' /etc/calamares/modules/welcome.conf"
check "the memory minimum is inside it"      "grep -qx '    requiredRam: @MIN_RAM@' /etc/calamares/modules/welcome.conf"
check "the disk check is enabled"            "grep -qx '        - storage' /etc/calamares/modules/welcome.conf"
if [ "$fail" -ne 0 ]; then
    echo "STOP: the light edition's markers or driver did not land in the image" >&2
    exit 1
fi
echo "EDITION_ASSERT=ok"
EDITIONHOOK
    sed -i "s|@EDITION@|$EDITION|;s|@LABEL@|$EDITION_LABEL|;s|@MIN_DISK@|$SAKHR_MIN_DISK_GIB|;s|@MIN_RAM@|$SAKHR_MIN_RAM_GIB|" config/hooks/live/0120-sakhros-edition.hook.chroot
    chmod +x config/hooks/live/0120-sakhros-edition.hook.chroot
    say "== edition hook: /etc/sakhros-edition, os-release VARIANT_ID, SiS module assertions"
fi

# Our own files: the theme, the branding, the scripts that apply the look, and the Calamares overlay.
mkdir -p config/includes.chroot/usr/local/lib/sakhros
cp -a "$REPO_ROOT/theme" "$REPO_ROOT/desktop" "$REPO_ROOT/branding" config/includes.chroot/usr/local/lib/sakhros/
cp -a "$REPO_ROOT/scripts" config/includes.chroot/usr/local/lib/sakhros/
# The l10n hook runs inside the chroot, where the repo is not mounted, so every overlay it merges has to be a file
# in the image: the greeter's .po is written above, and this one is copied here rather than referenced through
# scripts/installer/, which the chroot does not have (build 50052253870 died on exactly that path).
cp "$REPO_ROOT/scripts/installer/nm-applet-ar-extra.po" \
   config/includes.chroot/usr/local/lib/sakhros/nm-applet-ar-extra.po
cp "$REPO_ROOT/scripts/installer/gtk30-ar-extra.po" \
   config/includes.chroot/usr/local/lib/sakhros/gtk30-ar-extra.po
cp "$REPO_ROOT/scripts/installer/synaptic-ar-extra.po" \
   config/includes.chroot/usr/local/lib/sakhros/synaptic-ar-extra.po
cp "$REPO_ROOT/scripts/installer/menu-names.py" \
   config/includes.chroot/usr/local/lib/sakhros/menu-names.py

# The graphics report: three lines about the display that he can photograph, so a machine with the SiS 330 says
# which of the three things failed instead of leaving us to guess. The desktop entry is in the image already; this
# asserts the script it launches is executable, because a menu entry that opens a terminal on a missing file is
# worse than no menu entry.
# VLC's video output. The file was placed in config/includes.chroot by hand in 7fb4bad and was not in the built
# image at all - /etc/vlc/vlcrc did not exist on the walk - because the config tree is regenerated during the build
# and a hand-placed include does not survive it. Copy it here, where the .po overlays already proved the pattern,
# and assert the file is in the image with the module named.
mkdir -p config/includes.chroot/etc/vlc
cp "$REPO_ROOT/scripts/installer/vlcrc" config/includes.chroot/etc/vlc/vlcrc
if ! grep -qx "vout=xcb_xv" config/includes.chroot/etc/vlc/vlcrc; then
    echo "VLC_VOUT_MISSING: config/includes.chroot/etc/vlc/vlcrc does not set vout=xcb_xv" >&2
    exit 1
fi
echo "VLC_VOUT=xcb_xv"

mkdir -p config/includes.chroot/usr/local/bin
cp "$REPO_ROOT/scripts/installer/sakhr-graphics-report" \
   config/includes.chroot/usr/local/bin/sakhr-graphics-report
chmod 0755 config/includes.chroot/usr/local/bin/sakhr-graphics-report
if [ ! -x config/includes.chroot/usr/local/bin/sakhr-graphics-report ]; then
    echo "GRAPHICS_REPORT_NOT_EXECUTABLE: /usr/local/bin/sakhr-graphics-report" >&2
    echo "STOP: the graphics report menu entry would open an empty terminal" >&2
    exit 1
fi
mkdir -p config/includes.chroot/usr/share/applications
cp "$REPO_ROOT/scripts/installer/sakhr-graphics-report.desktop" \
   config/includes.chroot/usr/share/applications/sakhr-graphics-report.desktop
if [ ! -f config/includes.chroot/usr/share/applications/sakhr-graphics-report.desktop ]; then
    echo "GRAPHICS_REPORT_NO_DESKTOP_FILE" >&2
    exit 1
fi
echo "GRAPHICS_REPORT=script and desktop entry in the image"

# The overlays are read by the l10n hook from inside the image, so the assertion has to be that each file is there
# at the path the hook reads, not that it exists in the repo. 6d8d38c failed on exactly that difference: the .po was
# in the tree, the hook asked for /usr/local/lib/sakhros/synaptic-ar-extra.po inside the chroot, and the build died
# at the last hook with a FileNotFoundError. greeter-ar-extra.po is written into the image above, the other three
# are copied here.
for overlay in greeter-ar-extra nm-applet-ar-extra gtk30-ar-extra synaptic-ar-extra; do
    if [ ! -s "config/includes.chroot/usr/local/lib/sakhros/$overlay.po" ]; then
        echo "OVERLAY_NOT_IN_IMAGE: $overlay.po is not at /usr/local/lib/sakhros inside the image" >&2
        echo "STOP: an overlay the l10n hook reads is missing; the build would die in the last hook" >&2
        exit 1
    fi
done
echo "OVERLAYS_IN_IMAGE=greeter nm-applet gtk30 synaptic"
# The licence text for the .deb pool, so the hook can install it as the package's copyright file.
if [ -d "$REPO_ROOT/iso/packages" ]; then
    mkdir -p config/includes.chroot/usr/local/lib/sakhros/iso-packages
    cp -a "$REPO_ROOT"/iso/packages/*.COPYING config/includes.chroot/usr/local/lib/sakhros/iso-packages/ 2>/dev/null || true
fi
# Calamares is configured by us: Debian's settings.conf, then our branding component and our Arabic catalogue.
mkdir -p config/includes.chroot/etc/calamares
if [ -f "$REPO_ROOT/branding/sakhr/branding.desc" ]; then
    cp -a "$REPO_ROOT/branding/sakhr" config/includes.chroot/etc/calamares/branding-sakhr
fi

# Where the location page starts. Calamares' own locale.conf defaults region/zone to America/New_York, and
# Config::automaticLocaleConfiguration() derives the numbers-and-dates locale from the language *and the
# location's country* (LocaleConfiguration::fromLanguageAndLocation). With the default location the page said
# العربية (مصر) for the language and "American English (United States)" for numbers and dates in the same breath
# (frame w16.png, dbdc933). At Cairo the same call yields ar_EG for both. useSystemTimezone picks up the live
# session's timezone, which bootappend-live already sets to Africa/Cairo.
mkdir -p config/includes.chroot/etc/calamares/modules
cat > config/includes.chroot/etc/calamares/modules/locale.conf <<'LOCALECONF'
---
region: "Africa"
zone: "Cairo"
useSystemTimezone: true
geoip:
    style: "json"
    url: "https://geoip.kde.org/v1/calamares"
    selector: ""
LOCALECONF

# The keyboard page's default is ours to decide. On the 2026-12-17 walk the page opened with the row labelled
# الفرنسية selected - the model selects by list order and the layout detection lands there - so a person who pressed
# Next without touching anything would have installed a French arrangement under an Arabic label. Patch 0007 reads
# these two keys, so the default is written down here instead of inherited from ordering. Light edition only.
# The file has to go into the image's overlay, not onto the build host: written to /etc/calamares/modules it landed
# in the container and never in the ISO, and the keyboard page kept opening on the list-order row (measured on the
# 3a959dd image, frame w365kbd7.png). The assert reads the overlay path the image is built from.
# The condition is $EDITION, not a placeholder: this block is in build.sh, which is run directly, and only the hook
# files written below get @EDITION@ substituted by sed. Written as a placeholder it compared the literal text to
# "light", was never true, wrote no file and ran neither of its two asserts - so the 3e4efcf image carried no
# keyboard.conf at all and the keyboard page would still open on the list-order row. Found by reading the image's
# squashfs on 2026-12-17, not by reading the log.
if [ "$EDITION" = light ]; then
    mkdir -p config/includes.chroot/etc/calamares/modules
    cat > config/includes.chroot/etc/calamares/modules/keyboard.conf <<'KEYBOARDCONF'
---
layout: ara
variant: qwerty
KEYBOARDCONF
    # Explicit stops, not check(): check() is defined inside the hook files this script writes, and the body of
    # build.sh has no such function, so the two check calls that stood here were the same dead-guard defect one
    # layer down - they would have exited 127 the moment the condition above became true (build 50040612818 died
    # exactly there, "scripts/iso/build.sh: 856: check: not found"). A build that cannot find its assert must stop.
    grep -qx 'layout: ara' config/includes.chroot/etc/calamares/modules/keyboard.conf \
        || { say "STOP: the keyboard page would open on the list-order row, not on Arabic"; exit 1; }
    grep -qx 'variant: qwerty' config/includes.chroot/etc/calamares/modules/keyboard.conf \
        || { say "STOP: the keyboard page would open on a variant we did not choose"; exit 1; }
    say "KEYBOARD_DEFAULT=ara/qwerty"
fi

# Our Arabic catalogue for Calamares has to be in the image, not only compiled somewhere. build-ar.sh merges our
# flow overlay into upstream's file and compiles it into /usr/share/calamares/lang/, the one directory Calamares
# 3.3.14 actually reads (Retranslator.cpp tryLoad with appDataDir). The v0.1.0-pre image shipped no catalogue at
# all - measured on the image: /usr/share/calamares holds only branding, helpers and qml, and
# `find / -name 'calamares_ar*.qm'` returns nothing - so every Arabic pixel in it came from upstream's embedded
# 42.9%, and our 447 strings were compiled by nothing, because the build never called this script. It is called
# here, and a build that cannot produce the .qm fails instead of shipping an image without one.
CALAMARES_TS_VERSION=${CALAMARES_TS_VERSION:-v3.3.14}   # set per edition above
CALAMARES_TS=${TMPDIR:-/tmp}/calamares_ar_${CALAMARES_TS_VERSION}.ts
say "== upstream Arabic catalogue $CALAMARES_TS_VERSION"
# Same staleness guard as the python catalogue below: a file left by an earlier build would satisfy the -s test
# after a failed download, and the image would carry a catalogue nobody re-fetched.
rm -f "$CALAMARES_TS"
if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$CALAMARES_TS" \
        "https://raw.githubusercontent.com/calamares/calamares/$CALAMARES_TS_VERSION/lang/calamares_ar.ts" \
        || say "WARN: could not download upstream's catalogue"
fi
if [ -s "$CALAMARES_TS" ]; then
    mkdir -p config/includes.chroot/usr/share/calamares/lang
    sh "$REPO_ROOT/scripts/installer/build-ar.sh" "$CALAMARES_TS" \
        "$PWD/config/includes.chroot/usr/share/calamares/lang/calamares_ar.qm" \
        || { say "STOP: the Arabic catalogue could not be built"; exit 1; }
    test -s config/includes.chroot/usr/share/calamares/lang/calamares_ar.qm \
        || { say "STOP: build-ar.sh produced no catalogue"; exit 1; }
    say "CATALOGUE_IN_IMAGE=$(ls config/includes.chroot/usr/share/calamares/lang/ | tr '\n' ' ')"
else
    say "STOP: no upstream Arabic catalogue; refusing to build an image without one"
    exit 1
fi

# The Python modules do not read that catalogue at all. unpackfs, the module that unpacks the squashfs onto the
# target, translates through gettext with the domain calamares-python, compiled from upstream's
# lang/python/ar/LC_MESSAGES/python.po. So the failure dialog and the install page's progress line come from a
# second catalogue in a second format, and the .ts work never reaches them. Measured on the light ISO 2026-12-17:
# "Failed to unpack image ..." in English above an Arabic rsync line (frame w185full), and
# "Unpacking image 1/1, file 2547/86667" on the install page (frame w214prog). Upstream's po has every unpackfs
# string empty except the rsync one, which is why that one line was Arabic. merge-po.py places our entries and
# fails if one does not land; the .mo is then read back with msgunfmt, so "we translated it" is not the evidence,
# the compiled file is. gettext is installed in the build container for this step.
PY_PO=${TMPDIR:-/tmp}/calamares_python_ar_${CALAMARES_TS_VERSION}.po
# Remove any catalogue a previous build left behind first: with the file already there, a failed download would
# leave the -s test below passing on stale input and the build would report success over last night's strings.
rm -f "$PY_PO"
if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$PY_PO" \
        "https://raw.githubusercontent.com/calamares/calamares/$CALAMARES_TS_VERSION/lang/python/ar/LC_MESSAGES/python.po" \
        || say "WARN: could not download upstream's python catalogue"
fi
if [ -s "$PY_PO" ]; then
    command -v msgfmt >/dev/null 2>&1 || { say "STOP: no msgfmt (apt install gettext); the Python modules would stay English"; exit 1; }
    mkdir -p config/includes.chroot/usr/share/locale/ar/LC_MESSAGES
    python3 "$REPO_ROOT/scripts/installer/merge-po.py" "$PY_PO" \
        "$REPO_ROOT/scripts/installer/ar-python-overlay.po" \
        "${TMPDIR:-/tmp}/calamares_python_ar_merged.po" \
        || { say "STOP: the python catalogue could not be merged"; exit 1; }
    msgfmt -o config/includes.chroot/usr/share/locale/ar/LC_MESSAGES/calamares-python.mo \
        "${TMPDIR:-/tmp}/calamares_python_ar_merged.po" \
        || { say "STOP: msgfmt could not compile the python catalogue"; exit 1; }
    test -s config/includes.chroot/usr/share/locale/ar/LC_MESSAGES/calamares-python.mo \
        || { say "STOP: no calamares-python.mo in the image"; exit 1; }
    # Read the compiled catalogue back: the failure heading and the progress line, exactly as they are drawn.
    if msgunfmt config/includes.chroot/usr/share/locale/ar/LC_MESSAGES/calamares-python.mo \
        | grep -qF 'فشل فك ضغط الصورة'; then
        say "PYTHON_CATALOGUE=ok"
    else
        say "STOP: the compiled python catalogue does not carry our failure heading"
        exit 1
    fi
    # The package phase's status line, which stays on screen for the whole package step: the 2026-12-17 walk read
    # "Removing 10 packages." in English under an Arabic heading (frame w372install11.png). It is an ngettext plural
    # in packages/main.py, so it lives in this catalogue and nowhere in the .ts, and it is asserted here the same way.
    miss=0
    for want in \
        'إزالة %(num)d حزمة.' \
        'تثبيت %(num)d حزمة.'
    do
        msgunfmt config/includes.chroot/usr/share/locale/ar/LC_MESSAGES/calamares-python.mo \
            | grep -qF "$want" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "PYTHON_PACKAGE_LINES=ok" \
        || { say "STOP: the compiled python catalogue does not carry the package status lines"; exit 1; }
else
    say "STOP: no upstream python catalogue; the install page and the failure dialog would stay English"
    exit 1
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
# Debian's installer wrapper ends in "pkexec calamares", and pkexec throws away the caller's environment: LANG
# exported by whoever started the installer never reaches Calamares, which is why the buttons read Back / Next /
# Cancel in a frame where every word of our own branding was Arabic. pam_env reads /etc/environment for a pkexec
# session, so the default language has to live there as well as in /etc/default/locale.
printf 'LANG=ar_EG.UTF-8\nLC_ALL=ar_EG.UTF-8\n' > /etc/environment
# Plasma keeps its own locale file, and it carried only LANG: the clock then formatted time in Latin digits while
# dates came out in Arabic-Indic, which is how one clock drew the same instant twice in two digit systems. LC_TIME in
# the system-wide file makes the time itself Arabic.
mkdir -p /etc/xdg
cat > /etc/xdg/plasma-localerc <<'PLOCALE'
[Formats]
LANG=ar_EG.UTF-8
LC_TIME=ar_EG.UTF-8
PLOCALE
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

# The installed system has to say it is SakhrOS. Measured on the disk the v0.1.0-pre installer produced,
# /etc/os-release there read "Debian GNU/Linux 13 (trixie)", so anything that reads os-release - neighbourhood
# detection, bug reports, neofetch, our own preflight - saw Debian and not the product. The Debian base stays
# declared the way Debian expects it: ID stays debian (apt, debootstrap and every ID check keep working),
# ID_LIKE stays debian, and VERSION_ID/VERSION/VERSION_CODENAME keep describing the trixie base. Our own fields
# sit beside them, and PRETTY_NAME and NAME are ours because that is the line a person reads.
mkdir -p config/includes.chroot/etc
cat > config/includes.chroot/etc/os-release <<OSREL
PRETTY_NAME="SakhrOS 0.1 (pre)"
NAME="SakhrOS"
LOGO=sakhros
VERSION="0.1 (pre) on Debian $BASE_NUM ($DISTRO)"
VERSION_ID="$BASE_NUM"
VERSION_CODENAME=$DISTRO
ID=debian
ID_LIKE=debian
HOME_URL="https://github.com/Antar-linux-os/SakhrOS"
SUPPORT_URL="https://github.com/Antar-linux-os/SakhrOS/issues"
BUG_REPORT_URL="https://github.com/Antar-linux-os/SakhrOS/issues"
DEBIAN_BASE="Debian GNU/Linux $BASE_NUM ($DISTRO)"
SAKHROS_VERSION="0.1-pre"
OSREL
cat > config/includes.chroot/etc/lsb-release <<LSBREL
DISTRIB_ID=SakhrOS
DISTRIB_RELEASE=0.1-pre
DISTRIB_CODENAME=$DISTRO
DISTRIB_DESCRIPTION="SakhrOS 0.1 (pre) on Debian $BASE_NUM"
LSBREL


# The hook that applies the desktop inside the image, so the live session starts as our desktop rather than as
# stock GNOME with our files sitting unused on disk.
mkdir -p config/hooks/live
cat > config/hooks/live/0100-sakhros-desktop.hook.chroot <<'HOOK'
#!/bin/sh
set -eu
cd /usr/local/lib/sakhros
# apply-dex.sh writes gsettings and dconf, which is how GNOME holds preferences. This edition runs Plasma, which
# keeps its preferences in ~/.config, so that script is left in the tree for a GNOME image and not run here.
: # (Plasma's configuration follows below.)
# Our installer branding, over Debian's settings.conf, so the live image's installer is ours and in Arabic.
if [ -f /usr/local/lib/sakhros/branding/sakhr/branding.desc ]; then
    mkdir -p /etc/calamares/branding
    cp -a /usr/local/lib/sakhros/branding/sakhr /etc/calamares/branding/sakhr
    if [ -f /etc/calamares/settings.conf ]; then
        sed -i 's|^branding:.*|branding: sakhr|' /etc/calamares/settings.conf
    fi
fi
# The keyboard: the rule lives in the module that writes the files, not in a step after it. Patch 0010 makes
# Calamares' own keyboard job write us first, keep the chosen layout with its own variant, append ara and set
# grp:alt_shift_toggle - in /etc/default/keyboard and in 00-keyboard.conf - and patch 0006 applies the same two
# functions (SakhrKeyboard in Config.h) to the running session. There is no shellprocess step and no script to keep
# in step with it: an earlier version wrote both, the step never ran because its settings entry named no config
# file (docs/limitations.md entry 20), and the installed system came out with ara alone and no switch key.
# No dconf database here. This block wrote a GNOME theme and GNOME favourites into /etc/dconf and called
# `dconf update`. Two reasons it is gone: dconf is not installed in the chroot, so the call printed
# "0100-sakhros-desktop.hook.chroot: 27: dconf: not found" in every build log, and nothing in a Plasma session
# reads it - Plasma takes its theming from kdeglobals and the look-and-feel package. A config file nothing reads is
# the same defect as a check that measures nothing.

# The installer has to place its own window. On the 1280x800 walk of 2026-12-15 the Calamares summary page grew
# taller than the screen and its footer buttons (رجوع / ثبّت / إلغاء) sat below the bottom edge: the image shipped no
# window manager, so nothing positioned the window. This launcher starts matchbox-window-manager when the session
# has no window manager of its own (a bare X session does not; GNOME does), then runs the installer.
cat > /usr/local/bin/sakhr-installer <<'LAUNCH'
#!/bin/sh
# Run the installer with a window manager when the session has none, so its window is placed on the screen and
# its footer buttons stay clickable at any resolution the machine reports.
if [ -n "${DISPLAY:-}" ] && command -v matchbox-window-manager >/dev/null 2>&1 && command -v xprop >/dev/null 2>&1; then
    # xprop exits 0 even when the property is absent (it prints "not found"), so the exit status alone said a
    # window manager was there and matchbox never started: measured on the 6a0b6cc image, where Calamares came
    # up unmanaged. Look for the window id in the output instead.
    if ! xprop -root _NET_SUPPORTING_WM_CHECK 2>/dev/null | grep -q 'window id'; then
        matchbox-window-manager >/dev/null 2>&1 &
        sleep 1
    fi
fi
# Debian renamed its Calamares wrapper between releases: trixie has /usr/bin/calamares-install-debian, bookworm's
# calamares-settings-debian has /usr/bin/install-debian. Run whichever exists, and the binary itself last.
# The live account has passwordless sudo; pkexec needs a polkit authentication agent, and the XFCE session has
# none, so launching the installer as the live user ended with "Error executing command as another user: Not
# authorized" and no window at all (measured 2026-12-16 20:56 on the light image). Prefer sudo when it works
# without a prompt, and keep Debian's wrappers for the cases where it does not.
if sudo -n true 2>/dev/null; then
    exec sudo -n /usr/bin/calamares "$@"
fi
if [ -x /usr/bin/calamares-install-debian ]; then
    exec /usr/bin/calamares-install-debian "$@"
fi
if [ -x /usr/bin/install-debian ]; then
    exec /usr/bin/install-debian "$@"
fi
exec /usr/bin/calamares "$@"
LAUNCH
chmod 0755 /usr/local/bin/sakhr-installer
# Whichever entries this Debian ships, by the names it actually uses. Checked in the packages themselves on
# 2026-12-16: trixie's calamares ships calamares-install-debian.desktop; bookworm's calamares ships
# calamares.desktop (Exec: sh -c "pkexec calamares") and calamares-settings-debian ships install-debian.desktop
# (Exec: install-debian). Naming only trixie's file stopped two light builds on a file that never existed there.
set -- /usr/share/applications/calamares*.desktop \
       /usr/share/applications/install-debian.desktop
for entry in "$@"; do
    [ -f "$entry" ] || continue
    sed -i 's|^Exec=.*|Exec=/usr/local/bin/sakhr-installer|' "$entry"
done

# Read back what this hook wrote, the same way the Plasma hook does. A sed that matches nothing reports success and
# changes nothing, and a desktop entry still pointing at Debian's wrapper would start an unplaced window.
fail=0
check() { if ! eval "$2" >/dev/null 2>&1; then echo "INSTALLER_ASSERT_FAILED: $1" >&2; fail=1; fi; }
check "the installer launcher is in place"     "test -x /usr/local/bin/sakhr-installer"
check "the launcher looks for a window manager by reading xprop" "grep -q '_NET_SUPPORTING_WM_CHECK' /usr/local/bin/sakhr-installer && grep -q 'window id' /usr/local/bin/sakhr-installer"
# At least one Calamares entry has to exist (or nothing in the menu starts the installer), and every one that
# exists has to start our launcher, so a stale entry cannot bypass the window manager.
entries_ok() {
    set -- /usr/share/applications/calamares*.desktop \
           /usr/share/applications/install-debian.desktop
    found=0
    for e in "$@"; do
        [ -f "$e" ] || continue
        found=1
        grep -q '^Exec=/usr/local/bin/sakhr-installer' "$e" || return 1
    done
    [ "$found" -eq 1 ]
}
# Say what is actually on disk when this fails, instead of only that it failed: two builds were spent guessing at
# a file name.
if ! entries_ok; then
    echo "INSTALLER_DESKTOP_ENTRIES=$(ls /usr/share/applications/ 2>/dev/null | grep -iE 'calamares|debian' | tr '\n' ' ')" >&2
fi
check "the installer entry runs our launcher"  "entries_ok"
check "our Arabic catalogue is in the image"   "test -s /usr/share/calamares/lang/calamares_ar.qm"
check "our branding is in place"               "test -s /etc/calamares/branding/sakhr/branding.desc"
check "settings.conf points at our branding"   "grep -q '^branding: sakhr' /etc/calamares/settings.conf"
check "the installer starts at Cairo"          "grep -qx 'zone: \"Cairo\"' /etc/calamares/modules/locale.conf"
check "the installer takes the live timezone"   "grep -qx 'useSystemTimezone: true' /etc/calamares/modules/locale.conf"
# The installer has to start by itself on the live desktop. Debian's calamares ships exactly one autostart entry,
# calamares-desktop-icon.desktop, whose Exec is add-calamares-desktop-icon: it adds a desktop icon and exits, and
# nothing runs the installer. Measured on the light image of 2026-12-17 (build 50000051187): the desktop came up
# with no installer on it, for the second image in a row, and the only way in was a terminal and `sudo calamares`.
# This entry runs our launcher, which places the window and takes the passwordless-sudo path. The five-second delay
# lets the XFCE session finish starting, so the installer's window is not drawn before the session's own windows.
# Light edition only: the published home edition stays exactly as it is.
if [ "@EDITION@" = light ]; then
    mkdir -p /etc/xdg/autostart
    cat > /etc/xdg/autostart/sakhros-installer.desktop <<'INSTALLER_AUTOSTART'
[Desktop Entry]
Type=Application
Name=SakhrOS installer
Name[ar]=مثبّت صخر
Comment=Install SakhrOS on this computer
Comment[ar]=تثبيت صخر على هذا الحاسوب
Exec=sh -c "sleep 5; exec /usr/local/bin/sakhr-installer"
Terminal=false
StartupNotify=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
INSTALLER_AUTOSTART
    chmod 0644 /etc/xdg/autostart/sakhros-installer.desktop
    check "the installer autostarts on the live desktop" \
        "test -s /etc/xdg/autostart/sakhros-installer.desktop"
    check "the autostart entry runs our launcher" \
        "grep -q 'exec /usr/local/bin/sakhr-installer' /etc/xdg/autostart/sakhros-installer.desktop"
    check "the autostart entry is not hidden from the session" \
        "grep -qx 'X-GNOME-Autostart-enabled=true' /etc/xdg/autostart/sakhros-installer.desktop"
fi
if [ "$fail" -ne 0 ]; then
    echo "STOP: the installer configuration did not land in the image; see INSTALLER_ASSERT_FAILED above" >&2
    exit 1
fi
echo "INSTALLER_ASSERT=ok"
HOOK
# The 0100 hook needs to know which edition it is applying: the keyboard fix belongs to the light edition only, and
# /etc/sakhros-edition is not written until the 0120 hook, which runs after this one. So the edition is substituted
# into the hook the same way the 0120 hook gets it.
sed -i "s|@EDITION@|$EDITION|" config/hooks/live/0100-sakhros-desktop.hook.chroot
chmod +x config/hooks/live/0100-sakhros-desktop.hook.chroot

# The Plasma edition's own hook: the session, the display manager, and the lightening. Kept separate from the
# desktop hook above so the two editions read side by side and a failure names which one it came from.
cat > config/hooks/live/0110-sakhros-plasma.hook.chroot <<'PLASMA'
#!/bin/sh
set -eu

# The session: Plasma on X11 with Qt's software backend. The backend is set in the session file rather than in a
# wrapper script, because every process Plasma starts inherits the session's environment and a wrapper covers only
# the first one. Without it Plasma asks for GL, the emulator's llvmpipe refuses, and the desktop does not paint,
# which is what happened to the GNOME edition.
mkdir -p /usr/share/xsessions
cat > /usr/share/xsessions/plasma-sakhr.desktop <<'SESSION'
[Desktop Entry]
Type=Application
Name=Plasma (X11)
Name[ar]=بلازما (نظام النوافذ X11)
Comment=SakhrOS desktop
Comment[ar]=سطح مكتب صخر
Exec=env QT_QUICK_BACKEND=software /usr/bin/startplasma-x11
TryExec=/usr/bin/startplasma-x11
DesktopNames=KDE
SESSION

# SDDM: autologin for the live account only. The live account is called user; on an installed machine there is no
# such account, so SDDM shows its greeter rather than logging anyone in.
mkdir -p /etc/sddm.conf.d
cat > /etc/sddm.conf.d/10-sakhros.conf <<'SDDM'
[Autologin]
User=user
Relogin=false
[Theme]
Current=breeze
[General]
Numlock=on
SDDM
# Debian ships /etc/sddm.conf with "Session=plasma.desktop", which is Plasma's Wayland session, and SDDM reads that
# file after the conf.d directory, so it wins over anything written there. Measured on the b391b8e image: with the
# session set only in conf.d, sddm logged "Starting Wayland user session ... startplasma-wayland" and left a black
# screen. Editing /etc/sddm.conf on the running guest made the same image start "X11 session ... startplasma-x11".
# Written whole rather than patched, and then defended: live-config's own sddm component rewrites this file on every
# live boot. It decides the session by resolving /usr/bin/x-session-manager, and when that is startplasma-x11 it sets
# LIVE_SESSION="plasma.desktop", which is the Wayland session's file name - the reason three images in a row started
# Wayland after we had "fixed" the config. Measured on the edecaac image: /etc/sddm.conf carried a boot-time
# timestamp and read Session=plasma.desktop, and /lib/live/config/0085-sddm is where that comes from.
cat > /etc/sddm.conf <<'SDDMCONF'
[Autologin]
User=user
Session=plasma-sakhr
Relogin=false
[Theme]
Current=breeze
[General]
Numlock=on
SDDMCONF
if [ -f /lib/live/config/0085-sddm ]; then
    sed -i 's|LIVE_SESSION="plasma.desktop"|LIVE_SESSION="plasma-sakhr"|' /lib/live/config/0085-sddm
fi
# The account's full name is what the greeter prints above the password box, and on the 6d3c431 greeter frame it read
# "Debian Live user" in English. LIVE_USERFULLNAME in /etc/live/config.conf.d is not read by this live-config at all:
# grep for it under /lib/live and /usr/lib/live finds nothing, so the variable we set was decoration. live-config runs
# its components in numeric order and 0030-user-setup creates the account, so ours runs just after it and renames it.
cat > /lib/live/config/0035-sakhros-fullname <<'FULLNAME'
#!/bin/sh
# Give the live account its Arabic full name, which the greeter shows.
usermod -c "مستخدم صخر" user 2>/dev/null || true
FULLNAME
chmod 0755 /lib/live/config/0035-sakhros-fullname

# The lightening, as defaults for every account: compositing off (there is no GPU to composite on under emulation),
# animation durations at zero, file indexing off, and no KDE PIM anywhere in the package list.
mkdir -p /etc/skel/.config
cat > /etc/skel/.config/kwinrc <<'KWIN'
[Compositing]
Enabled=false
KWIN
cat > /etc/skel/.config/kdeglobals <<'KDEG'
[KDE]
AnimationDurationFactor=0
SingleClick=false
KDEG
cat > /etc/skel/.config/baloofilerc <<'BALOO'
[Basic Settings]
Indexing-Enabled=false
BALOO

# The DeX-style panel: one panel along the bottom edge holding the launcher, the window list, the tray and the
# clock, with the first applications pinned. Plasma reads the layout from the user's config, so writing it here
# means the first login looks like the design instead of like stock Plasma.
# The hand-written appletsrc is gone: it was the only containment on the image and it was malformed. Plasma gets
# its layout from the look-and-feel package below, which Plasma expands into a real containment.

# The live account exists by the time this hook runs, so give it the same defaults.
if [ -d /home/user ]; then
    mkdir -p /home/user/.config
    cp -a /etc/skel/.config/. /home/user/.config/ 2>/dev/null || true
    chown -R user:user /home/user/.config 2>/dev/null || true
fi

# The desktop is not left black while the owner chooses a wallpaper: a flat tone from our palette stands in, and
# nothing else is used until he has seen a wallpaper and picked one. theme/sakhr/backgrounds/sakhr.jpg is in the tree
# but is not referenced here, for that reason.
# The mark the owner made: the palm on rock inside a circle. It is the canonical logo, lifted from his black
# background to a transparent PNG at the sizes we need, plus a version on the palette tone for the places that
# cannot do alpha. Nothing here is redrawn or recoloured beyond what transparency needs.
# Our own panel clock. Plasma's digitalclock drew the time twice on this image and no configuration key moved it, so
# the widget is ours: desktop/plasma-applets/org.sakhros.clock, one row, Arabic-Indic digits in an Arabic session.
if [ -d /usr/local/lib/sakhros/desktop/plasma-applets ]; then
    mkdir -p /usr/share/plasma/plasmoids
    cp -a /usr/local/lib/sakhros/desktop/plasma-applets/. /usr/share/plasma/plasmoids/
fi

for size in 16 24 32 48 64 128 256 512; do
    dir=/usr/share/icons/hicolor/${size}x${size}/apps
    mkdir -p "$dir"
    cp -f /usr/local/lib/sakhros/branding/sakhr/mark/sakhr-mark-${size}.png "$dir/sakhros.png" 2>/dev/null || true
done
mkdir -p /usr/share/pixmaps
cp -f /usr/local/lib/sakhros/branding/sakhr/mark/sakhr-mark-on-tone-256.png /usr/share/pixmaps/sakhros.png 2>/dev/null || true
gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true

mkdir -p /usr/share/wallpapers/sakhr
cp -f /usr/local/lib/sakhros/theme/sakhr/backgrounds/flat.png /usr/share/wallpapers/sakhr-flat.png 2>/dev/null || true
# The owner's own wallpaper: a palm with Arabic calligraphy, cropped here to 16:10 and 16:9 with the palm centred.
# Provenance is his to confirm before anything is published; the flat tone stays as the fallback.
cp -f /usr/local/lib/sakhros/theme/sakhr/backgrounds/sakhr-wall-1280x800.jpg /usr/share/wallpapers/sakhr/ 2>/dev/null || true
cp -f /usr/local/lib/sakhros/theme/sakhr/backgrounds/sakhr-wall-1920x1080.jpg /usr/share/wallpapers/sakhr/ 2>/dev/null || true
# Plasma did not take the wallpaper from layout.js. Measured on the bbe718a image at 1280x800: the live containment
# carried wallpaperplugin=org.kde.image but no [Wallpaper][org.kde.image][General] group at all, so writeConfig never
# persisted and the desktop painted Plasma's default purple while the file and the check were both correct.
# plasma-apply-wallpaperimage is the supported path and it is measured working, so it runs once per session from
# autostart, where plasmashell is already up. This is the belt to layout.js's braces, not a replacement for it.
cat > /usr/local/bin/sakhros-wallpaper <<'WALL'
#!/bin/sh
# Put the owner's wallpaper on the desktop. Runs from autostart, once per session.
W=/usr/share/wallpapers/sakhr/sakhr-wall-1920x1080.jpg
[ -s "$W" ] || exit 0
i=0
while [ "$i" -lt 60 ]; do
    if plasma-apply-wallpaperimage "$W" >/dev/null 2>&1; then exit 0; fi
    i=$((i+1))
    sleep 0.5
done
exit 0
WALL
chmod 0755 /usr/local/bin/sakhros-wallpaper
mkdir -p /etc/xdg/autostart
cat > /etc/xdg/autostart/sakhros-wallpaper.desktop <<'WAUT'
[Desktop Entry]
Type=Application
Name=صخر: خلفية سطح المكتب
Exec=/usr/local/bin/sakhros-wallpaper
OnlyShowIn=KDE;
X-KDE-autostart-after=panel
X-KDE-StartupNotify=false
WAUT
# No hand-written panel layout. Measured on 2026-12-16: with a hand-written appletsrc the desktop drew a panel,
# and once that file was removed plasmashell came up with no panel at all, so the file was not describing a panel
# Plasma would build - it was the only thing holding one together, badly. The right way to ship the DeX panel is a
# Plasma look-and-feel package, which Plasma itself expands into a real containment. Until then the image keeps
# Plasma's own default panel, which is what drew in the first frame that showed a working desktop.

# Our colours, so the panel is not stock Breeze grey: the same tokens the theme uses, as a Plasma colour scheme.
mkdir -p /usr/share/color-schemes
cat > /usr/share/color-schemes/Sakhr.colors <<'COLORS'
[General]
ColorScheme=Sakhr
Name=Sakhr
[Colors:Window]
BackgroundNormal=35,38,42
BackgroundAlternate=43,45,48
ForegroundNormal=247,248,249
ForegroundInactive=168,173,179
DecorationFocus=176,65,62
DecorationHover=176,65,62
[Colors:View]
BackgroundNormal=43,45,48
BackgroundAlternate=51,54,58
ForegroundNormal=247,248,249
ForegroundInactive=168,173,179
[Colors:Button]
BackgroundNormal=51,54,58
BackgroundAlternate=58,61,65
ForegroundNormal=247,248,249
[Colors:Selection]
BackgroundNormal=176,65,62
ForegroundNormal=255,255,255
[Colors:Tooltip]
BackgroundNormal=43,45,48
ForegroundNormal=247,248,249
COLORS
# The look-and-feel package: Plasma expands its layout.js into a real containment, which is what a hand-written
# appletsrc never was. Without a layout the shell runs and the screen stays black (measured on 48ea16b: session up,
# kwin_x11 and plasmashell running, every pixel black).
mkdir -p /usr/share/plasma/look-and-feel
cp -a /usr/local/lib/sakhros/desktop/look-and-feel/org.sakhros.desktop /usr/share/plasma/look-and-feel/ 2>/dev/null || true
# System-wide, because /etc/skel is not enough: measured on the 00eb8ba image, /etc/skel/.config/kdeglobals carried
# LookAndFeelPackage=org.sakhros.desktop and the live account's own kdeglobals did not, so Plasma never applied the
# look-and-feel and the screen stayed black. /etc/xdg is read by every account whatever creates its home.
mkdir -p /etc/xdg
cat > /etc/xdg/kdeglobals <<'XDGKDE'
[KDE]
LookAndFeelPackage=org.sakhros.desktop
ColorScheme=Sakhr
SingleClick=false
AnimationDurationFactor=0
XDGKDE
cat > /etc/skel/.config/kdeglobals <<'KDEG2'
[KDE]
AnimationDurationFactor=0
SingleClick=false
ColorScheme=Sakhr
LookAndFeelPackage=org.sakhros.desktop
[General]
ColorScheme=Sakhr
LookAndFeelPackage=org.sakhros.desktop
KDEG2
if [ -d /home/user ]; then
    cp -a /etc/skel/.config/. /home/user/.config/ 2>/dev/null || true
    chown -R user:user /home/user/.config 2>/dev/null || true
fi

# The greeter is ours, not Debian's: our flat palette tone behind it (the wallpaper rule covers the greeter too, and
# no wallpaper is chosen yet), and the live account named in Arabic rather than "Debian Live user". Measured on the
# 5bec273 greeter frame: Debian's purple wallpaper, the account labelled in English.
mkdir -p /usr/share/sddm/themes/breeze
cat > /usr/share/sddm/themes/breeze/theme.conf.user <<'GREETER'
[General]
background=/usr/share/wallpapers/sakhr/sakhr-wall-1920x1080.jpg
GREETER
# The four buttons under the greeter's password box take their text from KDE's plasma-desktop-sddm-theme translation
# domain, and its Arabic renders "Sleep" as "لم", which is not a word (greeter frame of the 6d3c431 image at
# 1280x800). We do not control that catalogue, so the four labels are written as Arabic literals in the theme we ship:
# تعليق for Sleep, أعد التشغيل for Restart, أطفئ for Shut Down, مستخدمون آخرون for Other….
# Measured on the 4dc997b greeter frame: Sleep still read "لم". The replacement looked for i18nd(...) but the theme
# calls i18ndc("plasma-desktop-sddm-theme", "Suspend to RAM", "Sleep") - a context argument the pattern did not have,
# so it matched nothing and the label fell through to the catalogue. The other three render correctly from the
# catalogue on their own, which is why only this one needed the literal. Asserted after the edit, below.
if [ -f /usr/share/sddm/themes/breeze/Main.qml ]; then
    sed -i \
      -e 's|i18ndc("plasma-desktop-sddm-theme", "Suspend to RAM", "Sleep")|"تعليق"|g' \
      -e 's|i18nd("plasma-desktop-sddm-theme", "Restart")|"أعد التشغيل"|' \
      -e 's|i18nd("plasma-desktop-sddm-theme", "Shut Down")|"أطفئ"|' \
      -e 's|i18ndc("plasma-desktop-sddm-theme", "For switching to a username and password prompt", "Other…")|"مستخدمون آخرون"|' \
      /usr/share/sddm/themes/breeze/Main.qml
    # The virtual keyboard button drew its label on top of the session line at the bottom left (greeter frame,
    # 6d3c431). The button keeps its icon and its function; the label goes, which is the room the session line needs.
    sed -i 's|text: i18ndc("plasma-desktop-sddm-theme", "Button to show/hide virtual keyboard", "Virtual Keyboard")|text: ""|' \
      /usr/share/sddm/themes/breeze/Main.qml
fi

# The lock screen gets the same image, so the three screens a person sees - boot, login, lock - carry one design.
mkdir -p /etc/xdg
# One file, two groups. The lock screen and the live session's auto-lock are the same kscreenlockerrc, and
# writing it twice (once here, once from the locale hook) loses whichever came first. The live session must not
# lock itself while the installer runs: on dbdc933 it auto-locked a few idle minutes into a 30-minute install, the
# live user has no password, and the lock screen would not let anyone past it, so the installer sat behind a lock
# screen nobody could open (frames w27-w31.png). The live user keeps no password on purpose: a password nobody
# was told is worse than no lock.
cat > /etc/xdg/kscreenlockerrc <<'LOCK'
[Daemon]
Autolock=false
Timeout=0
LockOnResume=false
[Greeter]
WallpaperPlugin=org.kde.image
[Greeter][Wallpaper][org.kde.image][General]
Image=file:///usr/share/wallpapers/sakhr/sakhr-wall-1920x1080.jpg
LOCK
mkdir -p /etc/live/config.conf.d
cat > /etc/live/config.conf.d/sakhros.conf <<'LIVECONF'
LIVE_USERFULLNAME="مستخدم صخر"
LIVE_HOSTNAME="sakhr"
LIVECONF

# The kicker's menu file: plasmashell's launcher asks for "applications.menu" and Plasma ships
# plasma-applications.menu, so every entry was reported invalid and the launcher was empty (measured on 5bec273).
if [ -f /etc/xdg/menus/plasma-applications.menu ] && [ ! -e /etc/xdg/menus/applications.menu ]; then
    ln -s plasma-applications.menu /etc/xdg/menus/applications.menu
fi

# Apply the look-and-feel before the shell starts. An /etc/xdg/autostart entry did not run on the 6c81ff4 boot, so the
# panel only appeared when I applied it by hand; plasma-workspace sources these scripts in the session environment
# before plasmashell starts, which is the deterministic hook. The marker is per account, so a later login never undoes
# a person's own changes.
mkdir -p /etc/xdg/plasma-workspace/env
cat > /etc/xdg/plasma-workspace/env/sakhros-lookandfeel.sh <<'PLASMAENV'
#!/bin/sh
# Sourced by startplasma before plasmashell runs, so no `exit` here.
#
# This file must never write the applied marker. It did, and it swallowed the command's failure, so on the 7ab3e83
# image the marker was written before plasmashell even started: the autostart script then saw it and did nothing, and
# the panel stayed Plasma's own default. The marker belongs to /usr/local/bin/sakhros-first-login, which checks the
# result. Here we only clear the way: with no containment yet, the apply can create the panel from layout.js.
if [ ! -e "$HOME/.config/sakhros-lookandfeel-applied" ]; then
    rm -f "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
    # Its words go in the log with its exit code. Discarding them is why three attempts were spent without the one
    # line that would have named the cause: the layout was in the wrong directory inside the package.
    mkdir -p "$HOME/.cache"
    out=$(plasma-apply-lookandfeel -a org.sakhros.desktop 2>&1); rc=$?
    echo "sakhros-lookandfeel(env): rc=$rc: $out" >>"$HOME/.cache/sakhros-lookandfeel.log"
fi
PLASMAENV
chmod 0644 /etc/xdg/plasma-workspace/env/sakhros-lookandfeel.sh
mkdir -p /usr/local/bin /etc/xdg/autostart
cat > /usr/local/bin/sakhros-first-login <<'FIRST'
#!/bin/sh
# Apply our look-and-feel once, and only claim it once it has actually applied.
#
# The previous version swallowed the command's failure with "|| true" and wrote the marker regardless. On the 89b2d31
# image that is exactly what happened: the marker existed, and the panel was still Plasma's own default - a pager and
# a show-desktop widget our layout never adds, and Plasma's digitalclock in the tray corner - which is why the clock
# config, the wallpaper from layout.js and the panel all failed to take. A marker that records an attempt rather than
# a result is the same defect as a check that measures nothing.
MARK="$HOME/.config/sakhros-lookandfeel-applied"
[ -e "$MARK" ] && exit 0
LOG="$HOME/.cache/sakhros-lookandfeel.log"
CONF="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
mkdir -p "$HOME/.cache"
i=0
while [ "$i" -lt 40 ]; do
    # A look-and-feel apply cannot replace a panel that already exists, so Plasma's default panel - recognisable by the
    # pager our layout never adds - is dropped and plasmashell restarted before the next attempt.
    if [ -e "$CONF" ] && grep -q 'plugin=org.kde.plasma.pager' "$CONF" 2>/dev/null; then
        echo "sakhros-first-login: default panel found, dropping it" >>"$LOG"
        rm -f "$CONF"
        systemctl --user restart plasma-plasmashell >>"$LOG" 2>&1 || true
        sleep 10
    fi
    # The command's own words go in the log, exit code first: three attempts were spent with its stderr discarded.
    out=$(plasma-apply-lookandfeel -a org.sakhros.desktop 2>&1); rc=$?
    echo "sakhros-first-login: apply rc=$rc: $out" >>"$LOG"
    # The panel is ours only if the config Plasma wrote holds our clock and no pager. An absent config is not a pass -
    # that is how the previous version wrote "applied" over a stock panel - so the file has to exist and be read.
    j=0
    while [ "$j" -lt 15 ]; do
        if [ -s "$CONF" ] && grep -q 'org.sakhros.clock' "$CONF" && ! grep -q 'plugin=org.kde.plasma.pager' "$CONF"; then
            : > "$MARK"
            echo "sakhros-first-login: applied, panel holds org.sakhros.clock" >>"$LOG"
            exit 0
        fi
        j=$((j+1))
        sleep 2
    done
    echo "sakhros-first-login: config does not hold our clock yet (attempt $i)" >>"$LOG"
    i=$((i+1))
    sleep 2
done
# No marker: the next login tries again, and the log says why.
echo "sakhros-first-login: look-and-feel did not apply after 40 attempts" >>"$LOG"
exit 1
FIRST
chmod 0755 /usr/local/bin/sakhros-first-login
cat > /etc/xdg/autostart/sakhros-first-login.desktop <<'FIRSTD'
[Desktop Entry]
Type=Application
Name=SakhrOS first login
Exec=/usr/local/bin/sakhros-first-login
X-KDE-autostart-phase=2
NoDisplay=true
FIRSTD

# The greeter draws with the same software Qt backend, so it does not need GL either.
mkdir -p /etc/environment.d
printf 'QT_QUICK_BACKEND=software\n' > /etc/environment.d/50-sakhros-qt.conf

# Read every file this hook wrote back out of the image and refuse to build if it does not say what we meant.
# A sed that matches nothing reports success and changes nothing, which cost two builds on 2026-12-16: the image
# shipped Session=plasma.desktop and started the Wayland session, and nothing anywhere said so. The assertion
# belongs here, where the artefact is made, not in the walk, where it is only looked at.
fail=0
check() { if ! eval "$2" >/dev/null 2>&1; then echo "PLASMA_ASSERT_FAILED: $1" >&2; fail=1; fi; }
check "sddm session is ours"              "grep -qx 'Session=plasma-sakhr' /etc/sddm.conf"
check "sddm autologins the live user"     "grep -qx 'User=user' /etc/sddm.conf"
check "our session file exists"           "test -s /usr/share/xsessions/plasma-sakhr.desktop"
check "the session runs software Qt"      "grep -q 'QT_QUICK_BACKEND=software' /usr/share/xsessions/plasma-sakhr.desktop"
check "the session starts plasma on X11"  "grep -q 'startplasma-x11' /usr/share/xsessions/plasma-sakhr.desktop"
check "our colour scheme is in the image" "test -s /usr/share/color-schemes/Sakhr.colors"
check "the stand-in wallpaper is present" "test -s /usr/share/wallpapers/sakhr-flat.png"
check "the greeter uses the owner's wallpaper"   "grep -q 'sakhr-wall-1920x1080.jpg' /usr/share/sddm/themes/breeze/theme.conf.user"
check "the lock screen uses it too"              "grep -q 'sakhr-wall-1920x1080.jpg' /etc/xdg/kscreenlockerrc"
check "the wallpapers are in the image"          "test -s /usr/share/wallpapers/sakhr/sakhr-wall-1920x1080.jpg && test -s /usr/share/wallpapers/sakhr/sakhr-wall-1280x800.jpg"
check "the flat tone is kept as the fallback"    "test -s /usr/share/wallpapers/sakhr-flat.png"
check "the wallpaper is applied on login"       "test -x /usr/local/bin/sakhros-wallpaper && test -s /etc/xdg/autostart/sakhros-wallpaper.desktop"
check "Plasma formats time in Arabic"           "grep -qx 'LC_TIME=ar_EG.UTF-8' /etc/xdg/plasma-localerc"
check "the live session does not auto-lock"     "grep -qx 'Autolock=false' /etc/xdg/kscreenlockerrc && grep -qx 'Timeout=0' /etc/xdg/kscreenlockerrc"
check "auto-lock did not cost the lock wallpaper" "grep -qx 'Autolock=false' /etc/xdg/kscreenlockerrc && grep -q 'sakhr-wall-1920x1080.jpg' /etc/xdg/kscreenlockerrc"
check "our own clock is in the image"           "test -s /usr/share/plasma/plasmoids/org.sakhros.clock/contents/ui/main.qml"
check "the layout is where Plasma reads it"      "test -s /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/layouts/org.kde.plasma.desktop-layout.js && test ! -e /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/layout.js"
check "our clock declares the Plasma 6 API"    "grep -q 'X-Plasma-API-Minimum-Version' /usr/share/plasma/plasmoids/org.sakhros.clock/metadata.json"
check "the layout uses our clock"               "grep -q 'org.sakhros.clock' /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
check "the live account is named in Arabic"      "grep -q 'LIVE_USERFULLNAME' /etc/live/config.conf.d/sakhros.conf"
check "the greeter says تعليق, not لم"        "! grep -q '\"Suspend to RAM\", \"Sleep\"' /usr/share/sddm/themes/breeze/Main.qml && grep -q 'تعليق' /usr/share/sddm/themes/breeze/Main.qml"
check "the greeter gets an Arabic full name"     "test -x /lib/live/config/0035-sakhros-fullname && grep -q 'usermod -c' /lib/live/config/0035-sakhros-fullname"
check "the launcher's menu file exists"          "test -e /etc/xdg/menus/applications.menu"
check "the look-and-feel is applied on first login" "test -x /usr/local/bin/sakhros-first-login"
check "the session applies our look-and-feel before the shell starts" "test -s /etc/xdg/plasma-workspace/env/sakhros-lookandfeel.sh"
check "the layout sets the owner's wallpaper"   "grep -q 'sakhr-wall-1920x1080.jpg' /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
check "the layout keeps the palette tone behind it" "grep -q 'Color.*35,38,42' /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
check "our splash is in the image"               "test -s /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/splash/Splash.qml"
check "the mark is installed as the app icon"    "test -s /usr/share/icons/hicolor/256x256/apps/sakhros.png"
check "os-release names our logo"                "grep -qx 'LOGO=sakhros' /etc/os-release"
check "the installer welcome mark exists"     "grep -q 'palm-on-light.png' /etc/calamares/branding-sakhr/branding.desc && test -s /etc/calamares/branding-sakhr/palm-on-light.png"
# The install page draws the slideshow on its #fbfbfb background. wallpaper.jpg (the emblem on black) drew
# a black rectangle there (frame w23.png, dbdc933). Assert the slide that replaces it is the one in the image.
check "the installer slide is the page-tone one" "grep -q 'slide-install.png' /etc/calamares/branding-sakhr/branding.desc && test -s /etc/calamares/branding-sakhr/slide-install.png"
check "the installer branding carries the mark"  "test -s /etc/calamares/branding/sakhr/palm.png"
check "the splash carries our mark"              "test -s /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/splash/palm.png"
check "our look-and-feel package is in the image" "test -s /usr/share/plasma/look-and-feel/org.sakhros.desktop/metadata.json && test -s /usr/share/plasma/look-and-feel/org.sakhros.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
check "accounts use our look-and-feel"           "grep -q 'LookAndFeelPackage=org.sakhros.desktop' /etc/skel/.config/kdeglobals"
check "the system default selects our look-and-feel" "grep -q 'LookAndFeelPackage=org.sakhros.desktop' /etc/xdg/kdeglobals"
check "no hand-written panel layout ships"       "! test -f /etc/skel/.config/plasma-org.kde.plasmashell-appletsrc"
check "the language survives pkexec"      "grep -qx 'LANG=ar_EG.UTF-8' /etc/environment"
check "the installer launcher is present" "test -x /usr/local/bin/sakhr-installer"
check "no gdm3 on a Plasma image"         "! dpkg -l gdm3 2>/dev/null | grep -q '^ii'"
check "no gnome-session on a Plasma image" "! dpkg -l gnome-session 2>/dev/null | grep -q '^ii'"
check "live-config cannot put the session back to Wayland" "! grep -q 'LIVE_SESSION=.plasma.desktop.' /lib/live/config/0085-sddm"
if [ "$fail" -ne 0 ]; then
    echo "STOP: the Plasma configuration did not land in the image; see PLASMA_ASSERT_FAILED above" >&2
    exit 1
fi
echo "PLASMA_ASSERT=ok"
PLASMA
chmod +x config/hooks/live/0110-sakhros-plasma.hook.chroot
# The Plasma hook is the home edition's desktop. The light edition is XFCE on a machine that cannot run Plasma 6,
# so its own hook (0120-sakhros-xfce) does the equivalent job; leaving the Plasma one in would fail its assertions
# on an image that has no Plasma to assert about.
if [ "$EDITION" != home ]; then
    rm -f config/hooks/live/0110-sakhros-plasma.hook.chroot
    say "== plasma hook removed for the $EDITION edition"
fi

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
# The filename is part of the edition marker: two ISOs from this repo must never be mistakable for each other.
NEW_ISO="$WORK/SakhrOS-$EDITION-$ARCH.hybrid.iso"
if [ "$ISO" != "$NEW_ISO" ]; then
    mv -f "$ISO" "$NEW_ISO"
    ISO=$NEW_ISO
fi
SIZE=$(stat -c%s "$ISO")
say "ISO_EDITION=$EDITION"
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
