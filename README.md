# SakhrOS

**Four kinds of applications - Windows, Android, Linux, and Darwin - on one Arabic-first desktop,
open source.** SakhrOS is a Debian-based distribution that composes compatibility layers behind the
Arabic shell already built for AntarLinuxOS, and ships as one ISO.

Windows applications run through **Wine**, Android applications through **Waydroid**, Linux
applications natively. Darwin is a research track with no promises.

Status: **v0.1 in progress.** There is no ISO yet. What exists is the plan, the measured state of the
base, gates that check a machine, and the issues. Nothing here has been run on real hardware by this
project, and anything not marked *measured* or *verified* is a plan.

Arabic overview: [README.ar.md](README.ar.md)

---

## A first image you can boot

`v0.1.0-pre` is published as an engineering preview: one 1,041 MiB ISO, Debian 13 base, GNOME 48 with our theme
and the DeX-style taskbar, Calamares in Arabic with our branding, Wine, Arabic locale and our boot splash.

https://github.com/Antar-linux-os/SakhrOS/releases/tag/v0.1.0-pre

Read the release notes before booting it. They state what is verified (it boots a full live system to
graphical.target under emulation, and the desktop is verified in our session gate with frames) and what is not
(no GNOME session has been observed starting from the ISO: gdm3 crash-loops under QEMU's software rendering, so
the first person to boot it on real hardware is the first to see the desktop). `docs/roadmap.md` carries the
same limits next to the square corners and the app grid.

## The base, and why it changed

**Debian 13 (trixie).** The base was Alpine until 2026-12-14; the owner moved it because Debian is
glibc, which removes the musl class of problems - prebuilt binaries, proprietary applications, Wine's
expectations. The Alpine investigation is closed and kept, with its measurements and CI run ids, in
[docs/base-decision.md](docs/base-decision.md). Nothing was deleted, so nobody repeats it.

## Scope

SakhrOS is **Linux + Windows + Android + the Arabic shell**, on Debian. That is the project.

- **Darwin - XNU and the BSD userland Apple publishes - is a research track**: no dates, no promises,
  outside v0.1. [docs/macos-layer.md](docs/macos-layer.md).
- **macOS applications, Aqua, Cocoa: out**, cut by the owner and staying cut.

## Why a distribution

Combining four systems into one kernel is impossible and pointless. What works is running each in the
form it already supports and giving the person in front of the screen one desktop:

| Layer | What it owns | How it is provided |
|---|---|---|
| 1. Hardware and native apps | CPU, memory, storage, network, GPU, drivers, every Linux application | The Debian kernel and Debian's packages |
| 2a. Windows applications | Windows apps as ordinary windows | Wine: the Windows API implemented on Linux, no emulator |
| 2b. Android applications | Android apps as ordinary windows | Waydroid: a full Android system in an LXC container |
| 3. Desktop | Windows, launcher, files, theming, install | **A lightened GNOME in our style**: our theme, fonts, wallpaper, defaults, store and Arabic-first settings |

The unifying contract is **Wayland**: native applications, X11 applications through XWayland, and
Android applications through Waydroid's multi-window mode all arrive at the compositor as Wayland
surfaces.

## It is a real Linux, and that is the difference that matters

ChromeOS runs Android applications in a container too. The difference is what surrounds them: a
ChromeOS device is an appliance - you install what the vendor allows, from the vendor's store, on a
filesystem the vendor controls. SakhrOS is a **Linux distribution**: a package manager, a real
filesystem, drivers, build tools, thirty years of software. Every Linux application installs and runs
beside the Windows and Android ones, under one shell.

**Linux did not fail and is not being rescued here.** Linux is the reason any of this works.

## Target machine

- **x86_64**, modern hardware. **i686** is a stated secondary goal; **ARM64 is not a target.**

## The two conditions this project is judged by

1. **Easy for an ordinary user.**
2. **A good-looking interface.**

## Has this been done before?

Mostly yes, in pieces, by other projects. The composition with an Arabic-first shell is what is
uncommon.

| Piece | Prior art | State of it |
|---|---|---|
| Windows applications on Linux | **Wine** - https://www.winehq.org/ | Decades old; `wine` 10.0 is in Debian 13 |
| Android applications on Linux | **Waydroid** - https://waydro.id/ | Working, in Debian's backports; multi-window mode gives each Android window its own Wayland surface |
| Linux + Android + a vendor's own shell, at scale | **ChromeOS** (ARC/ARC++) - https://lwn.net/Articles/701964/ | Solved shape, shipped since 2016 |
| All four behind one shell, Arabic-first | **FlowOS** (closed source, commercial) and **nobody open source** | FlowOS ships Windows, Android, Linux and a Mac preview; the open-source version of that composition is the project |

## What is measured, what is planned, what is not possible

### Measured on 2026-12-14, on Debian 13

From Debian's package index and Debian's kernel configuration, not from memory:

- **`wine` 10.0~repack-6 is in trixie itself**, and CI proves it executes a Windows binary headlessly.
- **`waydroid` 1.6.3 is in trixie-backports**, with its service unit.
- **The kernel has no binder**: `# CONFIG_ANDROID_BINDER_IPC is not set` in Debian's config, main and
  cloud. Waydroid cannot run until we provide a driver - the Android pillar's first step.
- `labwc`, `foot`, `grim`, `xvfb` are all packaged; the nested-compositor mechanism is proven in CI.
- The Android images are **847 MB** (system, vanilla) plus **190 MB** (vendor).

Full tables with sources: [docs/base-decision.md](docs/base-decision.md),
[docs/android-layer.md](docs/android-layer.md), [docs/windows-layer.md](docs/windows-layer.md).

### Planned

- A binder driver for the Debian kernel, by module or by shipping our own kernel.
- Waydroid initialised, and an Android application opening as an ordinary window.
- One launcher indexing native, Android and Windows applications.
- One x86_64 ISO, installed without a terminal.

### Not possible

- **Android applications with ARM-only binaries on x86_64.** Waydroid runs native-architecture code
  only; there is no ARM translator and none is planned.
- **32-bit Windows applications on our base, today.** Unverified; Debian needs i386 multiarch enabled.
- **A fully consistent look across sources.** The shell gives every window the same frame and focus
  rules; Android and Windows applications theme themselves.
- **macOS applications: out of scope**, by the owner's decision.
- **A bootable image: not built yet.**

## Repository layout

```
README.md                    this file
README.ar.md                 Arabic overview
docs/roadmap.md              v0.1, stated once, with the ordered steps and what proves each
docs/base-decision.md        the Debian base, and the closed Alpine investigation with its numbers
docs/android-layer.md        what Waydroid needs on Debian, and the binder blocker
docs/windows-layer.md        Wine on Debian: measured, proven in CI, and what it does not claim
docs/architecture.md         the layers, the window model, the interfaces
docs/limitations.md          constraints that cannot be engineered around, each with its source
docs/shell.md                the desktop: a lightened GNOME, what is ours and what stops being ours
docs/waydroid-runbook.md     the manual procedure for waydroid init on a booted system, untested
docs/prior-art.md            ChromiumOS components worth using, with the licence of each, checked
docs/macos-layer.md          the Darwin research track: XNU and the BSD userland, and its licence gate
CONTRIBUTING.md              how to help, and the honesty rules that apply to every claim
NOTICE.md                    upstream licences and what this project does not ship
scripts/preflight.sh         the gate for a Debian system: Android and Windows verdicts
scripts/waydroid-nested-session.sh  labwc nested in the X11 session (proven in CI)
scripts/waydroid-preflight.sh  the Alpine-era gate, kept as the record of a closed investigation
scripts/waydroid-bootstrap.sh  experimental Waydroid setup for Alpine (superseded)
LICENSE                      GPL-3.0 for this project's own code
```

## Check your machine

```sh
git clone https://github.com/Antar-linux-os/SakhrOS
cd SakhrOS
sh scripts/preflight.sh          # reports the Android and Windows gates
sh scripts/preflight.sh --run-wine   # also runs a Windows binary under Wine
```

Read-only unless `--run-wine` is passed.

## Related projects

- [AntarLinuxOS](https://github.com/Antar-linux-os/AntarOS-) - where the Sakhr shell and the Arabic
  desktop work come from. Its base is Alpine; SakhrOS no longer shares it.
- [Sakhr](https://github.com/Antar-linux-os/Sakhr) - the Arabic desktop shell SakhrOS uses for Layer 3.

## Licence

Our own code is GPL-3.0 (see [LICENSE](LICENSE)). Upstream components keep their own licences and are
never vendored here: the Linux kernel is GPL-2.0-only, Wine is LGPL-2.1-or-later, Waydroid is GPL-3.0,
Debian packages carry their own. Details in [NOTICE.md](NOTICE.md).
