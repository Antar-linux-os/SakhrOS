# The light edition

The same product as the home image, built for the machine the owner actually has: a Pentium 4 at 3 GHz, 768 MB of
RAM, a SiS 330 graphics chip, booting from a USB stick on legacy BIOS. Same name, same mark, same wallpaper, same
Arabic, same icons; the desktop is XFCE instead of Plasma 6 because Plasma 6 is not a desktop that machine can use,
and XFCE is dressed to look as close to the home build as it allows.

## Why 32-bit means Debian 12

Debian 13 (trixie) ships no i386 kernel at all: the trixie i386 `Packages` index contains zero `linux-image-*`
packages. Everything else is there - xfce4 4.20, firefox-esr, vlc, calamares 3.3.14, lightdm, xserver-xorg-core
2:21.1.16 - so a 32-bit trixie image would build and then have nothing to boot.

Debian 12 (bookworm) does have the kernel: `linux-image-686` and `linux-image-686-pae` 6.1.176, with xfce4 4.18,
firefox-esr 140, vlc 3.0.23, calamares 3.2.61. So the light edition is bookworm/i386, and it follows that:

- The Arabic installer catalogue is built from the version bookworm ships. `scripts/iso/build.sh` sets
  `CALAMARES_TS_VERSION=v3.2.61` for this edition (777 messages upstream) instead of the home edition's 3.3.14.
- The UEFI boot binary is `grub-efi-ia32-bin`, not the amd64 one, so one image still boots legacy BIOS and 32-bit
  UEFI.

## How the two editions cannot be confused

- ISO filename: `SakhrOS-home-amd64.hybrid.iso`, `SakhrOS-light-i386.hybrid.iso`.
- Volume label: `SAKHROS_V01` for home, `SAKHROS_LIGHT` for light.
- Inside the image: `/etc/sakhros-edition` reads `light`, and `/etc/os-release` carries `VARIANT_ID=light`. Both are
  asserted by a build hook, so an image that lost its marker fails the build instead of shipping.

## The first screen is English

The boot menu is English because text mode cannot shape Arabic: the menu is drawn by isolinux in a plain bitmap
font with no Arabic shaping and no right-to-left layout, so Arabic there comes out as disconnected letters in
reverse order. Everything after that screen is Arabic. The alternative was painting the entries into the splash
image and dropping the text menu, which would have cost the fail-safe entry and keyboard selection on a machine
that may well need them, so the menu stays as it is.

## What it drops, and why

- **Wine and wine64.** 742 MB of libwine. The owner's decision on 2026-12-16: this edition is for people moving off
  Windows who want the desktop, not for running Windows programs, and a 768 MB machine cannot run them usefully
  anyway. A decision, not an omission.
- **Kate, and the Plasma desktop stack.** The light edition is XFCE; there is no Plasma to keep.

What stays: Firefox ESR with the Arabic language pack, VLC, Thunar, a terminal, an editor, an image viewer, an
archive manager, a screenshot tool, the network manager and PulseAudio. Those are the apps a person opens.

## The SiS 330 driver

Debian removed `xserver-xorg-video-sis` in 2013 and nothing in the archive replaces it, so the light edition carries
its own: `iso/packages/xserver-xorg-video-sis_*.deb`, built unpatched from the XLibre fork of xf86-video-sis by the
`sis driver probe` workflow (`.github/workflows/sis-driver.yml`), which is also the recipe to rebuild it. That
workflow now builds the module for i386 against bookworm's X server as well as for amd64 against trixie's, and it
proves the module *loads* - a build that produces a .so nobody loaded is not evidence.

The build does not trust a package list. The hook asserts `/usr/lib/xorg/modules/drivers/sis_drv.so` is present, is
at least 1 MiB, resolves all its libraries, and that the package's own state says installed.

Licence: BSD-3-clause, Copyright (C) 2001-2005 Thomas Winischhofer. Binary redistribution requires the notice, so the
upstream `COPYING` ships as `/usr/share/doc/xserver-xorg-video-sis/copyright`, and the build asserts that file exists.

## Fitting an 8 GB disk

The squashfs that `unpackfs` writes onto the target holds 86667 paths, 81477 of them with content, totalling
2,613,632,981 bytes: **2.43 GiB of file data** before ext4's own metadata and before a swap partition. That is the
figure a disk has to hold, and it is arithmetic, not bad luck, that a 2 GiB disk cannot: the unpack fills the
partition to 100% and rsync stops with error 11 (frames w185full and w186d2, 2026-12-17).

The light edition writes its own `welcome.conf`, and until 2026-12-17 that file was inert. It carried
`requiredStorage` and `requiredRam` at the top level of the file, and at v3.2.61
`src/modules/welcome/Config.cpp:422-429` hands the checker only the map under a `requirements` key; with anything
else it logs "no valid requirements map found in welcome" and checks nothing at all. `WelcomeViewStep::isNextEnabled()`
returns the widget's verdict, so a requirement that is actually read does block the Next button. That is why a
2 GiB disk went through welcome, locale, keyboard, partitions, users and summary and died inside the unpack instead
of being refused on the first page. The keys are nested now, the power check is gone (a desktop has no battery, and
that check refuses a machine without one), the screen check is not used (1024x600 netbooks are in scope), and the
image checks assert the map shape rather than a value a broken file also contained.

The floor in `welcome.conf` is set from the measured installed size plus margin for the peak the unpack needs, not
from a round number just above the content size, and the catalogue's refusal sentence states the figure ("At least
%1 GiB is required") rather than only refusing. Both numbers are environment-overridable
(`SAKHR_MIN_DISK_GIB`, `SAKHR_MIN_RAM_GIB`) so the build that follows a measurement needs no source edit.

## The installer reads two catalogues

Calamares' own UI loads `calamares_<lang>.qm` from `/usr/share/calamares/lang/`. Its Python modules do not: they
translate through gettext with the domain `calamares-python`, compiled from `lang/python/<lang>/LC_MESSAGES/python.po`
in the upstream source, and installed as `/usr/share/locale/ar/LC_MESSAGES/calamares-python.mo`. `unpackfs`, the
module that unpacks the squashfs, is one of them, so the failure dialog's heading and the install page's progress
line come from the second catalogue and the `.ts` work never reaches them. Upstream's po leaves every unpackfs
string empty except the rsync one, which is exactly the pair the 2 GiB failure showed: an English heading over an
Arabic rsync line.

Both catalogues are built the same way: our overlay is merged into upstream's file, a failed placement fails the
build, and the compiled artefact is read back before the build may continue (`lconvert` for the `.qm`, `msgunfmt`
for the `.mo`). The compiled catalogue is the evidence, never the file we wrote.

## Measurements

| what | home | light |
| --- | --- | --- |
| base | trixie amd64, Plasma 6 | bookworm i386, XFCE |
| ISO | 1,295,843,328 bytes | 767,557,632 bytes |
| squashfs content, uncompressed | - | 2,613,632,981 bytes (2.43 GiB, 81477 files) |
| installed size | 3.5 GB on an 18 GB root | filled from the installed walk, `du -sx /` |
| idle RAM, booted install | 1137 MiB in a 1.2 GB VM | 327 MiB of 743 MB, nothing open, one minute after login |
| RAM with Firefox, four tabs | - | 536 MiB used, 207 available, swap 4 MiB |
| RAM with VLC playing behind Firefox | - | 552 MiB used, 191 available, swap 149 MiB |

The light edition is comfortable with a browser open and starts swapping as soon as a second real application
joins it. That is a 768 MB machine behaving like one, not a leak. Two caveats belong to those numbers wherever
they are quoted: the guest was TCG (no GPU), so Firefox's memory is representative of the tabs but not of
accelerated rendering on real hardware, and the third reading was taken with the second application open, not as
a fresh measurement of VLC alone.

## The login screen keeps Latin digits

The greeter's clock shows Latin digits. This is measured, not assumed: glibc gives no Arabic-Indic digits from
`strftime` in this image. `LC_ALL=ar_EG.UTF-8 date '+%I:%M %p'` returns `04:51 م` - Latin digits with an Arabic day
period - and `ar_SA`, generated with `localedef` for the test, returns `04:55`, also Latin. The panel clock gets
Arabic-Indic digits because it is our own script (`/usr/local/bin/sakhros-clock`) that maps them, and the greeter's
clock is a stock widget with no such hook.

The login screen is twenty seconds of a user's life and the session clock is already right, so the digits stay
Latin there and the greeter's clock is not replaced. The greeter's *strings* are fixed: its shipped Arabic
catalogue is from 2019 and has no "Log In", so `scripts/iso/build.sh` merges our translations for the visible
strings over it and the build asserts the gettext lookup returns Arabic.

## Restarting after the install

## Hook order, and the checks that die before they run

The image's chroot hooks run in filename order, and `check()` is defined partway down some of them. Anything a hook
does above that definition cannot call it: under `set -eu` the hook exits with "check: not found" and the build
reports a failure that says nothing about the thing being checked. Twice now an assertion written in that position
would have died before it measured anything. Anything placed above `check()` asserts itself with an explicit
`if ... then echo ... >&2; exit 1; fi` instead. The same rule applies across hooks: `/etc/sakhros-edition` is written
by the 0120 hook, so the 0100 hook is told which edition it is applying at build time rather than reading a file
that does not exist yet.

Under emulation the unpack crawls whatever the disk format: measured on the same guest and ISO, a qcow2 disk
reached 2547 of 86667 files in two minutes and a raw disk 3357 in two minutes and a bit, roughly 1270 against 1525
files a minute. The emulated CPU creating 86667 files is the cost, not the image format, and it is not the
installer's fault.

Calamares' own "restart now" reboots the machine into the live ISO again whenever the boot order still points at
the installation medium - which is exactly what a virtual machine with the ISO attached does. The install is not at
fault and nothing was lost. The reliable route after "انتهينا." is to reach a console (Ctrl-Alt-F2), run
`sudo poweroff`, detach the ISO, and boot the disk.

## A black frame during the unpack is the guest idling

The unpack takes long enough under emulation that the guest's screen blanks. A screendump taken then reads "Display
output is not active" with a black image, which looks exactly like a failed install. It is not: any key wakes the
screen and the page comes back where it was, counter and all. Send a key before every frame taken during a long
unpack, or the reading will say the install died when it did not.
