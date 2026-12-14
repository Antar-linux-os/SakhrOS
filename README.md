# SakhrOS

**Four kinds of applications - Windows, Android, Linux, and Darwin - on one Arabic-first desktop,
open source.** SakhrOS is a Linux distribution that composes compatibility layers behind the Arabic
shell already built for AntarLinuxOS, and ships as one ISO.

Windows applications run through **Wine**, Android applications through **Waydroid**, Linux
applications natively, and Darwin is a research track with no promises. The first three are
engineering; the fourth is research.

Status: **v0.1 in progress.** There is no ISO yet. What exists is the plan, the measured state of
the base, the gates that check a machine, and the issues. Nothing in this repository has been run on
real hardware by this project, and anything not marked *measured* or *verified* below is a plan.

Arabic overview: [README.ar.md](README.ar.md)

---

## Scope, stated once

SakhrOS is **Linux + Android + the Arabic shell**. That is the whole project, and it is what v0.1
ships.

Two things sit outside it, and the boundary matters:

- **macOS applications, Aqua, Cocoa: out.** Cut by the project owner on 2026-12-14 and staying cut.
  Those pieces are proprietary or would need an enormous API reimplementation.
- **Darwin itself - XNU and the BSD userland Apple publishes as open source: a research track**, with
  no dates and no promises, outside v0.1's definition of done. Scope, sources and the licensing gate
  are in [docs/macos-layer.md](docs/macos-layer.md). The gate comes first: XNU is APSL-2.0 and this
  project is GPL-3.0, and those two do not combine.

## Why a distribution

Combining Linux and Android into one kernel is impossible and pointless. What works is running each
in the form it already supports and giving the person in front of the screen one desktop:

| Layer | What it owns | How it is provided |
|---|---|---|
| 1. Hardware and native apps | CPU, memory, storage, network, GPU, drivers, every Linux application | The Linux kernel and the distribution's packages |
| 2a. Windows applications | Windows apps as ordinary windows | Wine: the Windows API implemented on Linux, no emulator |
| 2b. Android applications | Android apps as ordinary windows | Waydroid: a full Android system in an LXC container, sharing the Linux kernel |
| 3. Desktop | Windows, launcher, files, theming, install | The Sakhr shell on a Wayland session |

The unifying contract is **Wayland**: native applications, X11 applications through XWayland, and
Android applications through Waydroid's multi-window mode all arrive at the compositor as Wayland
surfaces, so one compositor can manage them as windows.

## It is a real Linux, and that is the difference that matters

ChromeOS runs Android applications in a container too. The difference is what surrounds them: a
ChromeOS device is an appliance. You install what the vendor allows, from the vendor's store, on a
filesystem the vendor controls. SakhrOS is a **Linux distribution**: a package manager, a real
filesystem, drivers, build tools, and thirty years of software.

So every Linux application that exists for this distribution can be installed and run, beside the
Android applications, under one shell. That is a fact about what a distribution is rather than a
boast: an appliance is curated for you, a distribution is yours to use.

**Linux did not fail and is not being rescued here.** Linux is the reason any of this works: it owns
the hardware, it has the drivers for machines nobody else still supports, and it is the layer that
lends memory, files, network and GPU to the Android system above it.

## Target machine

- **x86_64** (AMD64), modern hardware. This is the project owner's decision and it governs the rest.
- **i686** (32-bit x86) is a stated secondary goal; it never affects v0.1.
- **ARM64 is not a target.**

## The two conditions this project is judged by

The owner's own words, and the acceptance test for everything here:

1. **Easy for an ordinary user.**
2. **A good-looking interface.**

## Has this been done before?

Mostly yes, in pieces, by other projects. The composition with an Arabic-first shell is what is
uncommon.

| Piece | Prior art | State of it |
|---|---|---|
| Android applications on Linux, sharing the kernel | **Waydroid** - https://waydro.id/ | Working, packaged widely; multi-window mode gives each Android window its own Wayland surface |
| Windows applications on Linux | **Wine** - https://www.winehq.org/ | Decades old, packaged for our Alpine version at 11.21, proven executing a Windows binary on our base |
| Linux + Android in a container + a vendor's own shell, at scale | **ChromeOS** (ARC/ARC++) - https://lwn.net/Articles/701964/ | Solved shape, shipped since 2016 on millions of devices |

Nobody has put an Arabic-first desktop on that composition. That is the part that is ours, and it is
engineering rather than research: every piece above is shipped by someone.

## What is measured, what is planned, what is not possible

### Measured on 2026-12-14

From Alpine's own package index and the kernel config of the version we ship, not from memory:

- Our kernel **already has binder built in**: `CONFIG_ANDROID_BINDER_IPC=y`,
  `CONFIG_ANDROID_BINDERFS=y`, with `CONFIG_PSI=y`, `CONFIG_NF_CT_NETLINK=m`,
  `CONFIG_BLK_DEV_LOOP=m` (linux-lts 7.3.8, `3.25-stable`).
- **Waydroid is packaged for our Alpine version**: `waydroid` 1.6.3, `waydroid-openrc`,
  `waydroid-pyc`, `waydroid-nftrules`, and every dependency, including `lxc` 7.0.0.
- In an Alpine 3.25 container, `waydroid` installs and reports **1.6.3**, and the OpenRC service is
  **`waydroid-container`**.
- The Android images are **847 MB** (system, vanilla) plus **190 MB** (vendor).
- **Wine 11.21 is in v3.25 community** (501 MB installed), and a Windows binary executes headlessly
  in CI: see [docs/windows-layer.md](docs/windows-layer.md).
- The base has **no Wayland session**: `xorg-server`, `lxdm`, `lxqt-session`, `openbox`.

Full table with sources: [docs/android-layer.md](docs/android-layer.md).

### Planned

- A Wayland session on the base, running the Sakhr shell.
- Waydroid initialised and an Android application opening as an ordinary window.
- One launcher indexing native and Android applications.
- One x86_64 ISO, installed without a terminal.

### Not possible

- **Android applications with ARM-only binaries on x86_64.** Waydroid runs native-architecture code
  only; there is no ARM translator and none is planned.
- **A fully consistent look across Android and native applications.** The shell can give every window
  the same frame, focus and shortcuts; Android applications theme themselves.
- **macOS applications: out of scope**, by the owner's decision, and not coming back through the
  Darwin track.
- **A bootable image: not built yet.**

## Repository layout

```
README.md                    this file
README.ar.md                 Arabic overview
docs/roadmap.md              v0.1, stated once, with the ordered steps and what proves each
docs/android-layer.md        what Waydroid needs, what our base provides, what is still missing
docs/windows-layer.md        Wine on our base: measured, proven in CI, and what it costs
docs/architecture.md         the layers, the window model, the interfaces
docs/limitations.md          constraints that cannot be engineered around, each with its source
docs/shell.md                the desktop: what can and cannot be unified
docs/prior-art.md            ChromiumOS components worth using, with the licence of each, checked
docs/macos-layer.md          the Darwin research track: XNU and the BSD userland, and its licence gate
docs/waydroid-runbook.md     the manual procedure for waydroid init on a booted system, untested
CONTRIBUTING.md              how to help, and the honesty rules that apply to every claim
NOTICE.md                    upstream licences and what this project does not ship
scripts/check-host.sh        read-only report on a machine
scripts/waydroid-preflight.sh  the gate: can this system run the Android layer right now
scripts/waydroid-nested-session.sh  labwc nested in the X11 session (proven in CI)
scripts/waydroid-bootstrap.sh  experimental Waydroid setup for Alpine
LICENSE                      GPL-3.0 for this project's own code
```

## Check your machine

```sh
git clone https://github.com/Antar-linux-os/SakhrOS
cd SakhrOS
sh scripts/check-host.sh
sh scripts/waydroid-preflight.sh   # on the system that will host Android
```

Both read only. Neither installs nor starts anything.

## Related projects

- [AntarLinuxOS](https://github.com/Antar-linux-os/AntarOS-) - the base: an Arabic Linux
  distribution on Alpine, with a proven installer. Paused by its owner while SakhrOS is built.
- [Sakhr](https://github.com/Antar-linux-os/Sakhr) - the Arabic desktop shell SakhrOS uses for
  Layer 3.

## Licence

Our own code is GPL-3.0 (see [LICENSE](LICENSE)). Upstream components keep their own licences and are
never vendored here: the Linux kernel is GPL-2.0-only, Waydroid is GPL-3.0, Alpine packages carry
their own. Details in [NOTICE.md](NOTICE.md).
