# Roadmap

> **Four kinds of applications - Windows, Android, Linux, and Darwin - on one Arabic-first desktop,
> open source.** Three are engineering (Wine, Waydroid, Linux itself); Darwin is research with no
> promises. The base is **Debian 13 (trixie)** and the desktop is **KDE Plasma on X11, lightened and in our
> style** - GNOME until 2026-12-16, when the owner changed it for the reasons in the next section.

## v0.1, stated once

> **v0.1 is the Debian base + a lightened Plasma in our style + an Android window working + one
> x86_64 ISO.**

Nothing else is in it: no Windows application in the definition of done, no macOS layer, no ARM64,
no edition split.

Owner's acceptance test: easy for an ordinary user, a good-looking interface.

## The desktop changed to Plasma, 2026-12-16

GNOME was the choice until the image was actually run under emulation. It could not paint there: gnome-shell
cannot get GL on llvmpipe (`GL Helper exited with code 512`, "Refusing to try glamor on llvmpipe"), gdm3
logged `no session desktop files installed` when the image shipped no `gnome-session`, and once that was
fixed gdm3 trapped in libglib-2.0 and restarted until systemd gave up. The install gate could not get a
desktop to start the installer from, and gdm kept taking display :0 from it.

The owner's call: **KDE Plasma on X11**, DeX-style. X11 because it is what we can render and gate today -
Plasma's Wayland session is where upstream is going and is the line that changes when the gate can drive it.
SDDM replaces gdm, and `QT_QUICK_BACKEND=software` sits in the session file's Exec line rather than in a
wrapper, because every process Plasma starts inherits the session environment and a wrapper covers only the
first one.

The lightening, all as defaults for every account rather than as removals after the fact: compositing off
(there is no GPU under emulation), `AnimationDurationFactor=0`, baloo indexing off, no KDE PIM anywhere in
the package list, and a bottom panel holding kickoff, the window list, the tray and the clock with the first
applications pinned.

Measured so far on the 64ebacf image: SDDM active, plasmashell and kwin running, **624 MB of RAM in use of
1333 and 118 processes at rest** - but the screen stayed black, with `org.kde.plasma.private.volume` missing
on every start, so those numbers describe a session that starts rather than a desktop a person can use. The
packages that supply it (plasma-pa, plasma-workspace-wallpapers, kscreen, systemsettings) are in as b391b8e
and the frame from the next image is the proof.

### What the Plasma leg cost, in defects worth remembering

Four of these were invisible until something was actually run, and each now has a check that would catch it:

- **A capture that measures nothing.** QEMU's screendump of the live guest comes back uniformly black while the
  guest has a full desktop on it. Every frame taken that way said "no desktop" for an hour. The gate now takes its
  pictures with `xwd` inside the guest.
- **A session name SDDM ignores.** Debian's `/etc/sddm.conf` says `Session=plasma.desktop`, and SDDM reads that file
  after `conf.d`, so our session was silently overruled and Plasma's Wayland session started instead: the same GL
  wall that ended the GNOME edition.
- **A sed that matches nothing.** The hook reported success, the image shipped Debian's line, and the Wayland session
  started again. Both hooks now read every file they wrote back out of the image and fail the build if it is not what
  we meant.
- **A panel that was only ours.** A hand-written `plasma-org.kde.plasmashell-appletsrc` was the only thing holding a
  panel together: remove it and plasmashell runs with no panel at all. The DeX panel has to be a Plasma look-and-feel
  package, which Plasma itself expands into a real containment.

## The desktop decision, and what it changes

The desktop is GNOME, lightened and styled by us - not a shell we build. That removes the hardest
part of the old plan (our own compositor and window management) and hands us the session Waydroid
needs, because GNOME is Wayland.

| What | After the decision |
|---|---|
| **Theme**: colours, typography, the Arabic font stack, wallpaper, the mark | **Ours, and it is the visible product.** A GTK theme plus a set of defaults, not a fork |
| **Defaults**: panel layout, favourites, font sizes, Arabic as the session language, RTL behaviour | **Ours**, as configuration we ship and can prove with a screenshot |
| **The store** | **Ours**, replacing GNOME Software; the UI work from Sakhr carries over, the backend becomes apt |
| **The installer** | **Calamares, configured by us.** Branding, Arabic and right-to-left first; the partition and user steps are Debian's own defaults. We configure an installer, we do not write one |
| **The Sakhr shell itself** - panel, menu, window management, its own compositor path | **Stops being code we maintain.** Kept in its own repository as the reference for the look, and as the answer if we ever want our own shell again |
| **The nested-compositor path** | **Closed.** GNOME is the Wayland session, so Waydroid has what it needs without a compositor inside a compositor |

The honest summary: we stop writing a desktop and start shipping one that looks and behaves like ours.

## Definition of done for v0.1

1. One x86_64 ISO of a Debian 13 base boots to the styled GNOME session on a machine we have.
2. An Android application opens as an ordinary window beside a native window.
3. The installer works, and a user who has never seen Linux reaches the desktop without a terminal.
4. Idle RAM and ISO size are measured **before and after** the lightening, and both numbers are in
   the docs.
5. The memory cost of the Android layer is measured and written down, replacing the planning figure.
6. `scripts/preflight.sh` passes on the installed system.
7. What does not work is listed in the release notes, with the same honesty as the docs.

## Ordered steps

### S1. What Debian provides (done)

Measured on 2026-12-14 from Debian's package index and Debian's kernel configuration. Result in
[base-decision.md](base-decision.md). Headlines: Wine 10.0 and GNOME 48 are in trixie, Waydroid 1.6.3
is in trixie-backports, and the amd64 kernel **ships binder as a module but with binderfs off**.

### S2. The binder the Android layer needs

Measured, not assumed. Debian's amd64 kernel has `CONFIG_ANDROID_BINDER_IPC=m` and ships
`binder_linux.ko`, so `modprobe binder_linux` gives a `/dev/binder` on a stock system. It has
`# CONFIG_ANDROID_BINDERFS is not set`, so it cannot provide the several binder devices Waydroid's
multi-instance setup wants.

- **A. Our module, built with binderfs. The default.** One DKMS package per kernel series, each from
  its own `linux-source` tarball, with `BUILD_EXCLUSIVE_KERNEL` so a kernel of another series is skipped
  rather than built against an API it does not match. **v0.1 ships the series Debian's default kernel
  uses: `binder-linux-6.12` on trixie.** The next series is added when a Debian release makes it the
  default, not before: a backports kernel nobody has to run is not worth a package.
- **B. Debian's own module. The fallback** for anyone who does not need more than one binder device.

**Proof:** `/dev/binder*` exists on a booted system, `scripts/preflight.sh` reports `BINDER=present`,
and `/dev/binderfs` mounts with binder, hwbinder and vndbinder in it. Issue #20.

### S2b. The hardware floor for Android applications

Waydroid refuses to start on a CPU without **SSSE3**: it stops with `ERROR: x86/x86_64 CPU must support
SSSE3!` before it does anything else. In practice that rules out roughly pre-2007 Core 2 parts and the
Pentium 4 era. Linux and Windows applications are unaffected by this floor, which is why the product has
to say so plainly rather than fail silently: the first-run check reports it, and the message is in
Arabic. Issues #23 and #24.

**Proof:** `scripts/preflight.sh` prints `CPU_SSSE3=no` on such a machine, and the Android gate fails
with that reason instead of a Waydroid error.

### S3. Waydroid from Debian's backports

`apt install waydroid` with trixie-backports enabled, the service started, `waydroid init` completed.

**Proof:** the CI `packages` job proves the package and its unit; `waydroid status` on a booted system
proves the rest. Issue #10.

### S4. An Android window, on a booted system

The step CI cannot do: [waydroid-runbook.md](waydroid-runbook.md).

**Where this stands, measured 2026-12-15: no Android window has ever been produced in CI.** What the CI
guest runs do prove is that `waydroid init` completes: run 49383076306 printed `RESULT=init-ok` after
114-157 s, with our binder module loaded and `/dev/binderfs` carrying binder, hwbinder and vndbinder
(issue #17). Everything past that stops at the same two lines - `WAYDROID_UI: WayDroid container is not
listening` from our probe and `Session: STOPPED` from `waydroid status` - because the container daemon does
not come up inside a TCG guest.

Two attempts on the night of 2026-12-14/15 (jobs 152096077305 and 152105379248) were **void, not failed**:
the workflow did not pass `GUEST_SYSTEMD=1`, so no test unit was installed, the guest booted to
`graphical.target` and idled, and `guest-init.sh` never ran - its console log has no `GUEST_` marker at all.
The step now passes it, and `guest-run.sh` exits with `GUEST_RAN=none` instead of `GUEST_RESULT=no-result`
when a guest never ran the test, so a void run cannot be mistaken for a failing one again.

**So the Android window is a hardware task from here.** It needs a real kernel with binder loaded, a Wayland
session and a GPU; a TCG runner has none of the three. It stays unproven until the runbook is walked on a
machine and the frame comes back.

**Proof:** a frame of an Android window in the GNOME session, plus `waydroid status` and `free -h`.

### S5. Lighten GNOME, and measure it

Real work, and it is measured rather than asserted. The baseline comes first: the CI `desktop` job
records the installed size of `gnome-shell` and `gnome-software` on a clean trixie, and the first ISO
records idle RAM after login.

What gets removed, decided by measurement and written down as a list:

- applications we do not ship (GNOME's games, maps, weather, contacts, and the rest of the
  `gnome-core` defaults we do not want);
- extensions we do not load, and the ones we add;
- background services we stop (tracker indexing, the software updater, the telemetry-adjacent bits);
- fonts and locales we do not need, keeping Arabic complete.

**Proof:** idle RAM and ISO size, before and after, as numbers in [shell.md](shell.md). Issue #21.

### S6. The style package

One package that carries the theme, the fonts, the wallpaper, the mark, the panel defaults, Arabic as
the session language, and our store in place of GNOME Software.

**Proof:** a screenshot of a fresh install, and `gsettings` values listed in the docs. Issue #22.

### S7. One launcher, one store

GNOME's application grid shows native, Android and (later) Windows applications; our store installs
native packages.

**Proof:** an Android application appears in the grid and opens from it.

### S8. The installer, and it prepares the layers

The installer is **Calamares, configured by us** (owner's decision, 2026-12-14): our branding, Arabic
and right-to-left first, the partition and user steps left at Debian's own defaults. We do not write an
installer and we do not carry the Antar installer flow forward.

Measured on 2026-12-14, in CI:

- `calamares` 3.3.14-1 is in trixie (uploaded 2025-03-05 by Jonathan Carter), with
  `calamares-settings-debian` 13.0.13-1 alongside it.
- Debian's package ships **no Arabic catalogue and no `/etc/calamares/settings.conf`**: it is the
  framework. Without settings Calamares refuses to start ("Cowardly refusing to continue startup without
  settings"). Our package therefore has to bring both the settings and the catalogue.
- Compiling upstream `lang/calamares_ar.ts` (v3.3.14) with `lrelease` works, and the installer comes up
  in Arabic and right to left: the welcome page, the sidebar and the module labels are Arabic, with the
  language selector showing العربية.
- **Correction, measured 2026-12-15: that Arabic was not ours.** Calamares 3.3.14 loads its catalogue
  from `<appDataDir>/lang/` and then from the copy compiled into the binary
  (`src/libcalamares/utils/Retranslator.cpp`, `tryLoad()`), and `appDataDir()` is `/usr/share/calamares`
  (`src/libcalamares/CalamaresConfig.h.in`). It never reads `/usr/share/calamares/translations/`, which
  is where `build-ar.sh` had been installing ours. The log of run 49416514006 says
  `.. Loaded QRC translation "calamares_" "ar_EG"` and shows no appdata line: every Arabic pixel in the
  screenshots up to this date came from upstream's embedded catalogue, and our 447 strings were compiled,
  round-tripped, and then loaded by nothing. `build-ar.sh` now writes
  `/usr/share/calamares/lang/calamares_ar.qm` (with an `_ar_EG` copy for the exact locale name), and the
  CI step fails unless the log line `Loaded appdata translation` appears (`CATALOGUE_LOADED=yes`).
- **Upstream Arabic is 374 of 871 strings finished (42.9%)**. The rest fall back to English, which is
  why the partition module's "There are no partitions to install on." was English in our first
  screenshot.
- So we supply the flow ourselves. `scripts/installer/ar-flow.ts` carries our Arabic for the contexts a
  person meets (welcome, locale, keyboard, partition and its dialogs, the user step, the summary, the
  finish page). `scripts/installer/build-ar.sh` merges it into upstream's file, compiles it, and **fails
  if any of our strings could not be placed**, so coverage cannot regress quietly.
  Measured: **152 of 152 strings in the flow (100%), 447 of 882 in the whole file (50.7%)**. What is left
  is outside the flow: the QML variants of the same pages, the Plasma look-and-feel, the debug tools.
- **The partition requirement line** ("There are no partitions to install on.") renders English because
  upstream's own Arabic file has it as `<translation type="unfinished"/>`. Our catalogue translates it and
  the compiled `.qm` round-trips with the Arabic intact (`CATALOGUE_ROUNDTRIP=ok`); it will render once
  our catalogue is the one Calamares loads, which the correction above fixes. Issue #26. An earlier note
  here blamed the timing of the translator; that was wrong.
- **Qt's own strings.** Calamares 3.3.14 never installs a Qt translator, so Qt's dialogs (QMessageBox,
  QFileDialog, the buttons QDialogButtonBox builds) stay English. Debian ships `qtbase_ar.qm` only, with
  no region-suffixed copies; Qt resolves the requested `qtbase_ar_EG` down to it. Our patch
  (`scripts/installer/patches/0001-load-qt-translations.patch`, applied by anchor script) loads it, and
  run 49416514006 logs `Loaded Qt translation "qtbase_ar_EG" from "/usr/share/qt6/translations"`. Debian's
  Arabic covers `QPlatformTheme` `OK` ("حسنًا") and `Cancel` ("ألغِ") but not `Next`/`Back`. Prepared only,
  not sent upstream; issue #25.
- **The main window's Back / Next / Cancel are not Qt standard buttons.** `CalamaresWindow.cpp` creates
  them as `QPushButton`s whose text comes from
  `QCoreApplication::translate( CalamaresWindow::staticMetaObject.className(), "&Next", "@button" )`.
  That context is an expression rather than a string literal, so lupdate never extracts those calls: no
  catalogue in any language carries them, and neither ours nor Qt's can translate them. They need a
  change in `CalamaresWindow.cpp`; that patch is prepared locally and not sent anywhere. Issue #27.

First boot or the installer also sets up Waydroid's service and image behind a progress screen.

**Proof:** a fresh install on a machine that has never seen Linux, in Arabic, no terminal.

**A known visual gap, decided rather than overlooked (2026-12-15).** The DeX-style look rounds the shell's own
surfaces - the taskbar, the app drawer, menus and popovers - because a shell theme can do that. App windows stay
square in v0.1: GNOME 48 has no setting for rounded client windows and a theme cannot reach inside them, so it
would take a compositor-side extension (`rounded-window-corners`), which is not in trixie and would mean
vendoring a pinned third-party commit into the main visual surface. The owner's call is not to: a cosmetic
corner is not worth a maintenance debt and a supply-chain question, and every extension we ship staying a
Debian package is worth more. Revisit only if GNOME grows the capability.

**A second known visual gap, same reason (2026-12-15).** DeX's app screen is a full-screen grid of large icons.
GNOME 48's app grid keeps its icon size and cell density in the shell's own JavaScript, not in CSS or GSettings,
so the most a theme can change is its background, icon rounding, hover surface and running dots. Measured in the
container frame of run 49502527923: the drawer reads as the shell's grid with the search field at the top, not as
DeX's screen. Getting the rest would take a shell patch or another extension, and both are out for the same
reasons as the corners. The owner's call is to accept GNOME's grid for v0.1 and record it here. What we do
remove, in our theme only, is the overview's window picker and workspace thumbnails: the taskbar already shows
what is running, so in this design they are duplication, and with them gone the drawer reads as search plus grid.

**The drawer, parked (2026-12-15).** Status as measured, not as hoped: the app drawer is GNOME's own grid with our
background and hover styling on top. Hiding the overview's window picker and workspace thumbnails is **unsolved** -
two theme rules were written for it, one using `visibility` (which St does not implement) and one using `opacity`
on `.window-picker` and `.workspace-thumbnails`, and neither changed the frame; two attempts to dump the drawer's
actor tree from the shell also failed, returning the JS object and then nothing. Grid density and icon size cannot
be changed at all without a shell patch. The owner's call is to park it rather than spend more on a cosmetic
surface: recorded here as a visual gap, next to the square corners, and not carried as a blocker.

**Installing to a disk, walked on 2026-12-15: it completes only after eight packages that are missing from the
image are added by hand.** This is the honest account, in order, because the first version of it was wrong in a way
worth recording.

The walk was done on the published v0.1.0-pre image (sha256 `fcff6c6f…c05f0e`) under QEMU on a machine with no
KVM: one vCPU, 1.2 GB for the guest, a blank 24 GB virtio disk. Calamares runs on Qt's `linuxfb` platform because
the image has no X server at all, and it was driven on the real framebuffer with evdev input, page by page, in
Arabic: welcome, locale (Africa/Cairo), keyboard (Arabic), partition (erase disk: ext4 21.6 GB + swap 2.4 GB,
GRUB to the disk's MBR), users, summary, install.

Four defects stopped it, each measured rather than suspected:

1. **The image has no live account.** `live-config`'s user-setup component exits early when the `user-setup`
   package is absent, and it is absent because the build passes `--apt-recommends false` and user-setup is only a
   Recommends of live-config. `/etc/passwd` in the running live system has no `user`, and the documented live
   password is rejected. The only way in was gdm3's autologin, which does not work under emulation, so the image
   had no fallback at all.
2. **No password is ever accepted.** Every attempt on the users page failed with "The password fails the
   dictionary check - error loading dictionary" (libpwquality -22) and Next stayed disabled, even though
   `users.conf` sets `minlen=0 minclass=0`. The image has no dictionary for libpwquality to load. Installing
   `cracklib-runtime` makes the same password pass, which is the measurement that names the fix.
3. **The install dies at `unpackfs`.** `squashfs-tools` is not on the image, so `unsquashfs` does not exist and
   the job stops with "Failed to find unsquashfs". Checking every binary the jobs call, `grub-install`,
   `grub-probe`, `mkfs.vfat` and `mtools` are missing as well; `os-prober`, `e2fsprogs`, `parted` and
   `initramfs-tools` are present.
4. **Our Arabic catalogue is not in the image.** `/usr/share/calamares` holds only `branding`, `helpers` and
   `qml`, and `find / -name 'calamares_ar*.qm'` returns nothing. Every Arabic pixel on those pages came from
   upstream's embedded catalogue at 42.9%, and the 447 strings `build-ar.sh` compiles were loaded by nothing,
   because the build never called it.

With those four fixed **in the live session only** (the published image is untouched), the walk completes: the
installer's log ends with `completion: succeeded` and the finished page reads "انتهينا. ثُبِّت صخر 0.1 على
حاسوبك." The installed disk, booted cold with no ISO attached, comes up on its own:

```
/dev/vda1: recovering journal
/dev/vda1: clean, 55256/1414448 files, 949643/5651479 blocks
SakhrOS v0.1 <hostname> ttyS0
... login:
```

What it produced, read from the disk afterwards: an MBR partition table (`label-id 0x432104c2`), `/dev/vda1`
from sector 2048 with 45,211,836 sectors (21.6 GB, ext4, bootable) and `/dev/vda2` with 5,117,764 sectors
(2.4 GB, swap). Installed size **3.62 GB in 55,256 files**. `/etc/os-release` on that disk said
`Debian GNU/Linux 13 (trixie)`, not SakhrOS, which is now fixed in the build.

**The graphical session was blocked by a missing package, not by emulation.** Corrected on 2026-12-15. The
image shipped `gdm3` 48.0-2 and `gnome-shell` 48.7 but not the `gnome-session` package, so `/usr/share/xsessions`
and `/usr/share/wayland-sessions` did not exist at all. `gdm3` logged `Gdm: GdmSession: no session desktop files
installed, aborting...` and its main process exited with status 5/TRAP, a glib assertion, restarting until systemd
gave up. That is why no greeter was ever painted, on the ISO and on the installed disk alike. Measured proof that
this was the whole cause: writing one minimal `/usr/share/xsessions/gnome-xorg.desktop` in the live session and
restarting `gdm` made it active at once, and it started Xorg on vt2 with `gdm-x-session` running
`gnome-session --session=gnome-xorg`, autologging in as the live user. The build now ships `gnome-session`.

What still fails after that is the shell, not the display manager: the session lands on GNOME's "لا! ثمة مشكلة."
screen, with `gnome-session-check-accelerated: GL Helper exited with code 512` in the journal and Xorg saying
"Refusing to try glamor on llvmpipe", GLX only through DRISWRAST. Mesa software rendering is present
(`libgl1-mesa-dri`, `libegl-mesa0`, `libglx-mesa0`, `libgbm1`, all 25.0.7), so this is GL acceleration on an
emulated GPU. What a person on real hardware has to check, and what no emulator here can answer: the greeter is
drawn, the session logs in, and the bar and Arabic are on screen.

Two smaller things the walk measured, recorded because they are behaviour and not defects: a disk that already
carries partitions leaves Calamares offering only manual partitioning, so a second attempt needs the partition
table wiped first; and the locale page defaults to the GeoIP location, which on this network meant America/New_York
until it was set to Egypt on the map.

The keyboard and pointer of the automation double every keystroke, so the account the installer created in this
run is `ssaakkhhrr` with a doubled password. That is a defect of the harness, not of the image, and it was left
uncorrected on the installed system rather than quietly tidied afterwards.

**The image boots a system; no desktop has been observed under QEMU (2026-12-15).** Measured, not inferred: the
1,027 MiB image boots Debian live with systemd, D-Bus, systemd-logind, NetworkManager, polkit, accounts-daemon,
udisks2, getty, reaches `graphical.target` and offers a login prompt on ttyS0 (boot tests 49540777089 and
49548946954, serial logs kept as artifacts). It does not paint: `gdm3` aborts in a loop, trapping in libglib-2.0
every two seconds from 54 s onward, and every screendump is a single colour. Giving the guest `virtio-vga` instead
of the plain VGA device did not change it (boot test 49551624771, ten traps, two single-colour frames). The cause
is known now and is recorded above: no session desktop file, because `gnome-session` was missing. The trap is that
assertion, not a graphics problem.

So the desktop is verified where it can be verified - the container gate frames in S6 - and the image is verified
to boot to a graphical target. What is **not** verified is a GNOME session started from the ISO. Until that is
seen, an ISO is a file that boots, not a desktop anyone has watched come up.

**The guest session certification did not happen (2026-12-15).** The QEMU guest gate was written, given a real
logind session (User= plus PAMName=login), made to wait for a drawn frame instead of a fixed sleep, and given the
missing staging files; it still never produced a frame in a run that finished. The last attempt, job 152410044338,
ran past an hour without an artifact and was cancelled rather than left running all day. So the extension-loaded
assertion and the Arabic catalogue check are proven **in the container** (where the shell shuts itself down about
30 seconds in) and **not** in a systemd guest. One honest gap, stated rather than papered over: the desktop is
verified by frame in a container session, not yet by a full session with systemd.

### S9. Build one ISO and test it

CI builds it; a VM run walks the definition of done; the release notes carry the limits.

## The limit this choice accepts

**A stripped GNOME will not run on a 768 MB machine.** GNOME's session, its shell process and its
JavaScript runtime cost more than that before any application opens. That is a known consequence of
choosing GNOME, it is stated here rather than discovered later, and the answer for that hardware is a
separate ultra-light edition - not this one. v0.1 targets modern machines with 4 GB and up.

## The Windows pillar, outside v0.1

| # | Step | Proves |
|---|---|---|
| W1 | Wine installs on Debian 13 and executes a Windows binary headlessly | the `wine` CI job, `WINE_EXEC=ok` |
| W2 | One named, freely available Windows application runs in the desktop | a frame of it, and its name in the docs |
| W3 | A `.exe` from the file manager runs and appears in the launcher | a screenshot and the launcher entry |
| W4 | The limits are written down: 32-bit, .NET, GPU-heavy | one tested example per limit |

## Research track, outside everything: Darwin

Scope, sources and the licence gate (APSL-2.0 does not combine with our GPL-3.0) are in
[macos-layer.md](macos-layer.md). No dates, no place in v0.1. Going last costs nothing today: the
closest commercial product, FlowOS, ships Mac support as a preview with two working applications, off
by default - https://flowos.veloticstudios.com/apps .

## What could stop v0.1

- **binder on Debian.** If neither the module nor our own kernel proves stable, the Android pillar
  slips and v0.1 becomes a Debian desktop with the style package and Wine.
- **Lightening GNOME without breaking it.** Removing a service that something else depends on is how a
  desktop becomes unreliable; every removal needs its own check.
- **ISO budget.** Wine and the Android images together are well over a gigabyte.

## Relationship to the issues

| Issue | Step |
|---|---|
| #1 Linux + Android on one machine | S1-S4 |
| #4 one image, one install | S8, S9 |
| #8 Waydroid requires a Wayland session | **closed by the desktop choice**: GNOME is Wayland |
| #9 binder must be verified | S2 |
| #10 Waydroid on our base | S3 |
| #11 ARM-only Android apps on x86_64 | out of scope, documented |
| #13 GPU support is uneven | risk above |
| #14-#18 ChromiumOS components worth studying | after v0.1 |
| #19 Darwin research track | beside everything, outside v0.1 |
| #20 Debian kernel has no binder | S2 |
| #21 lighten GNOME and measure it | S5 |
| #22 the style package | S6 |
| #2, #5, #6, #7, #12 | closed: macOS applications, Aqua and Cocoa were cut |
| #3 the unified shell | **superseded**: the desktop is GNOME, styled by us |
