# SakhrOS

**A distribution, not a kernel.** SakhrOS is a desktop operating system that composes existing
layers instead of merging them: the Linux kernel owns the hardware, Android applications run
through Waydroid, and a desktop shell of our own sits on top. The macOS application layer is part
of the design and is **not available on this project's target architecture today** - see
[What does not work today](#what-does-not-work-today).

Status: **Phase 1 (foundation), pre-alpha.** There is no ISO, no image and no running desktop in
this repository yet. What exists is the architecture, the constraint record, read-only host
checks, and a documented plan. Nothing in this repository has been run on real hardware by this
project. Anything not marked *verified* below is a plan, not a claim.

Arabic overview: [README.ar.md](README.ar.md)

---

## It is a real Linux, and that is the difference that matters

ChromeOS runs Android applications in a container too. The difference is what surrounds them: a
ChromeOS device is an appliance. You install what the vendor allows, from the vendor's store, on a
filesystem the vendor controls. SakhrOS is a **Linux distribution**: a package manager, a real
filesystem, drivers, build tools, and thirty years of software.

So every Linux application that exists for this distribution can be installed and run, beside the
Android applications, under one shell. That is a larger difference than any single feature, and it
is a fact about what a distribution is rather than a boast: an appliance is curated for you, a
distribution is yours to use.

It also sets the tone of this project. **Linux did not fail and is not being rescued here.** Linux
is the reason any of this works: it owns the hardware, it has the drivers for machines nobody else
still supports, and it is the layer that lends memory, files, network and GPU to everything above
it. The Android layer and the macOS layer, where it exists, sit *inside* Linux rather than beside
it.

## Why a distribution

Combining Linux, Darwin and Android into one kernel is not possible, and this project does not
try. Each of the three is a complete system with its own assumptions about memory, drivers,
scheduling and security. What is possible is to run them side by side, each in the form it already
supports, and give the person in front of the screen one desktop:

| Layer | What it owns | How it is provided |
|---|---|---|
| 1. Hardware | CPU, memory, storage, network, GPU, drivers | The Linux kernel, unmodified distribution kernel |
| 2. Compatibility | Native Linux apps; Android apps; macOS apps | Native ELF; Waydroid (LXC container sharing the Linux kernel); xnulinux (`xnu.ko` loaded inside Linux), or Darling as a translation layer |
| 3. Desktop | Windows, launcher, files, theming, install | Our own Wayland compositor and shell |

The unifying contract is **Wayland**: every application surface the shell manages arrives as a
Wayland surface, so one compositor can manage native apps, X11 apps (through XWayland) and
Android apps (Waydroid's multi-window mode exports each Android window as a Wayland toplevel).
Where an application source cannot produce Wayland surfaces, the shell cannot treat its windows
individually, and this project says so rather than pretending otherwise.

## Target machine

- **x86_64** (AMD64). This is the project owner's decision and it governs every other choice here.
- **i686** (32-bit x86) is a stated secondary goal. What is possible there is smaller, and it
  never includes the macOS layer.
- **ARM64 is not a target.** It is the only architecture xnulinux supports today, which is the
  tension this project documents instead of hiding.
- **SakhrOS is for modern machines.** It runs a second userspace (Android) beside the desktop, so
  a machine that cannot spare the memory for that is not its target. The sister project
  AntarLinuxOS exists for old and weak hardware; SakhrOS is not that project and does not try to
  be both.

## The two conditions this project is judged by

The owner's own words, and the acceptance test for everything here:

1. **Easy for an ordinary user.**
2. **A good-looking interface.**

A third condition - that it must run on weak machines - applied to the earlier brief and was
dropped by the owner for this project. It is recorded here because the decision shapes the whole
design: SakhrOS can spend memory on a second userspace precisely because it is not aiming at
machines that cannot spare it.

## Has this been done before?

Partly, in pieces, by other projects. The combination is what is new, and the docs say which part
is which.

| Piece | Prior art | State of it |
|---|---|---|
| Android applications on Linux, sharing the kernel | **Waydroid** - https://waydro.id/ | Working, packaged widely, multi-window mode gives each Android window its own Wayland surface |
| macOS applications on Linux, by loading the macOS kernel | **xnulinux** - https://github.com/AFK-surf/xnulinux/ | Real and running, but new, arm64-only, and it needs a macOS system disk the user makes on a Mac |
| macOS applications on Linux, by translating the APIs | **Darling** - https://www.darlinghq.org/ | Long-running and incomplete: many command-line tools work, GUI support is in active development |
| Linux + Android + one company's own shell, shipped at scale | **ChromeOS** (ARC/ARC++) - https://lwn.net/Articles/701964/ and https://chromium.googlesource.com/chromiumos/platform2/+/master/arc/container/bundle/README.md | Solved shape: Android applications run in a Linux container while the ChromeOS desktop runs normally, on millions of devices |
| All three behind one shell, in one distribution | **nobody** | This is the project |

On x86_64 the only macOS route today is **Darling, and it is incomplete**. Anyone who tells you
macOS applications work today on x86 Linux is describing something they have not run.

### How close is the prior art, honestly

Closer than the brief implies, and the README should say so before anyone else does.

**ChromeOS is the Linux kernel plus Android applications in a Linux container plus its own shell**,
shipped by Google at scale since 2016. That is the same shape as layers 1 and 2 here, and it means
"Linux + Android + a unified desktop" is not unprecedented: it is a solved shape that one company
ships to millions of devices.

Worth knowing, because it is a real design fork: ChromeOS later moved Android out of the container
and into a virtual machine (ARCVM) for security and updatability
(https://chromeos.dev/en/posts/making-android-runtime-on-chromeos-more-secure-and-easier-to-upgrade-with-arcvm,
https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/arc/README.md). Waydroid is the
container approach, and this project is built on it. That difference is recorded here so nobody is
surprised by it later.

So what is actually uncommon in SakhrOS is not the composition. It is:

- an **Arabic-first desktop**, designed right-to-left rather than translated into it, built for an
  ordinary user rather than for a developer;
- that composition, in a distribution whose owner's test is "can my non-technical friend use it".

That is rare, and it is worth the work. **The part nobody has done is macOS applications on Linux,
and that is the part this project is not doing on x86.** No claim in this repository should be read
as "nobody has built this before": what nobody has built is the Arabic desktop on top of a
composition ChromeOS has already proved.

## What is verified, what is planned, what does not work

### Verified (documentation-level facts, each with a source in [docs/limitations.md](docs/limitations.md))

- xnulinux runs XNU as a kernel module inside an **arm64** Linux kernel, and its documented
  requirements are an arm64 host with PAC, 4K pages, at least 16 GB of RAM, a Mac with Xcode, and
  a macOS 27 system disk the user made themselves.
- xnulinux does not support x86_64. Upstream's maintainer has said an x86_64 port has no
  fundamental blocker but is not a priority; two third-party attempts exist, and neither reaches a
  usable desktop.
- Darling runs macOS software on Linux by translation, supports x86_64, and its own project
  describes GUI support as in active development with rough edges.
- Waydroid is packaged for Alpine (including an OpenRC init script) in the community repository,
  so the "Waydroid needs systemd" claim is not accurate as usually stated.
- Waydroid requires a Wayland session. Under X11 it runs only inside a nested compositor.
- Waydroid executes native-architecture code only. Android applications shipped only as ARM
  binaries do not run on x86_64.
- The Alpine kernel's binder driver availability on our exact kernel is **not** verified. The
  host check reports it instead of assuming it.

### Planned

- A Wayland session on x86_64 with Waydroid in multi-window mode, so Android windows behave like
  any other window.
- A unified launcher that indexes native applications and Android applications in one place.
- A single install experience: one image, not "install a distro, then configure Waydroid".
- On **arm64 only**, and only if xnulinux matures: a macOS application layer. It is designed for,
  not promised.

### What does not work today

- **macOS applications on x86_64 through xnulinux: not possible.** There is no x86_64 xnulinux.
  No amount of work in this repository changes that; it needs the upstream port to exist and to be
  qualified.
- **macOS applications on x86_64 through Darling: partial at best.** Darling is the only route on
  x86 today, and its GUI support is in active development. We will test it and report what it
  actually runs; we will not claim it as a working layer in advance.
- **Per-window management of macOS applications under xnulinux, even on arm64: not possible.**
  xnulinux gives Linux a single framebuffer for the hosted macOS display, not one surface per
  macOS window. See [docs/macos-layer.md](docs/macos-layer.md).
- **Android applications with ARM-only binaries on x86_64: not possible** without an ARM
  translation layer, which Waydroid does not provide.
- **A bootable image: not built yet.**

## Repository layout

```
README.md              this file
README.ar.md           Arabic overview
docs/architecture.md   the three layers, the window model, and the interfaces between them
docs/roadmap.md        phases, milestones and exit criteria
docs/limitations.md    constraints that cannot be engineered around today, each with its source
docs/android-layer.md  Waydroid on our base: requirements, options, the init-system question
docs/macos-layer.md    xnulinux and Darling: what they need, why neither is a working layer here yet
docs/shell.md          Layer 3: what a unified shell can and cannot unify
docs/prior-art.md      ChromiumOS components worth using, with the licence of each, checked
CONTRIBUTING.md        how to help, and the honesty rules that apply to every claim in this repo
NOTICE.md              upstream licences and what this project does not ship
scripts/check-host.sh  read-only report on whether a machine can run each layer
scripts/waydroid-bootstrap.sh   experimental Waydroid setup for Alpine
scripts/xnulinux-check.sh       gate: can this machine run the macOS layer at all
scripts/waydroid-preflight.sh   gate: can this system run the Android layer, right now
LICENSE                GPL-3.0 for this project's own code
```

## Check your machine

```sh
git clone https://github.com/Antar-linux-os/SakhrOS
cd SakhrOS
sh scripts/check-host.sh
```

It reads only: it prints what your machine is, whether it satisfies Waydroid's documented
requirements, and whether it could ever run the macOS layer. It changes nothing.

## Related projects

- [AntarLinuxOS](https://github.com/Antar-linux-os/AntarOS-) - an Arabic Linux distribution for
  old machines, built on Alpine. SakhrOS is a separate project and does not modify it.
- [Sakhr](https://github.com/Antar-linux-os/Sakhr) - the Arabic desktop shell. SakhrOS intends to
  use it for Layer 3 rather than write a second shell.

## Licence

Our own code is GPL-3.0 (see [LICENSE](LICENSE)). Upstream components keep their own licences and
are never vendored here: the Linux kernel is GPL-2.0-only, XNU is APSL-2.0, Waydroid and Darling
are GPL-3.0, and xnulinux mixes GPL-2.0 and APSL-2.0 across its two sides. No Apple binaries are
distributed by this project. Details in [NOTICE.md](NOTICE.md).
