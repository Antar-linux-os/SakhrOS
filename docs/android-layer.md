# The Android layer (Waydroid)

Status: **not yet run on our base.** Everything below is either upstream documentation, or a fact
measured on 2026-12-14 from Alpine's own package index and kernel configuration. The one thing still
missing is a run on a booted system, and the docs say so wherever it matters.

## What Waydroid is

Waydroid boots a full Android system in an **LXC container**, sharing the running Linux kernel.
There is no second kernel and no CPU emulation: Android processes are ordinary Linux processes in
their own namespaces, talking to Android services through `binder`.

Sources: https://github.com/waydroid/waydroid , https://docs.waydro.id/

## What it needs from the host

| Requirement | Why | Source |
|---|---|---|
| A Wayland session | Waydroid presents Android as Wayland surfaces | https://wiki.archlinux.org/title/Waydroid , https://waydro.id/ |
| `binder` driver in the kernel | Android IPC | https://wiki.archlinux.org/title/Waydroid |
| Loop devices | Android images are loop-mounted | same |
| PSI (`CONFIG_PSI`) | Memory pressure reporting | same |
| Netfilter netlink, IPv6 | Container networking | same |
| A supported GPU, or software rendering | Rendering Android windows | https://docs.waydro.id/faq/get-waydroid-to-work-through-a-vm |

## What our base provides today (measured 2026-12-14)

Our base is the AntarLinuxOS kit: Alpine 3.25, `linux-lts`, `xorg-server`, `lxdm`, `lxqt-session`,
`openbox`.

| Requirement | State on our base | Evidence |
|---|---|---|
| binder in the kernel | **present in the config**: `CONFIG_ANDROID_BINDER_IPC=y`, `CONFIG_ANDROID_BINDERFS=y` | `lts.x86_64.config` on the `3.25-stable` branch of aports: https://raw.githubusercontent.com/alpinelinux/aports/3.25-stable/main/linux-lts/lts.x86_64.config (linux-lts 7.3.8) |
| PSI | **yes**: `CONFIG_PSI=y` | same file |
| netfilter netlink | **yes, as a module**: `CONFIG_NF_CT_NETLINK=m` | same file |
| loop devices | **yes, as a module**: `CONFIG_BLK_DEV_LOOP=m` | same file |
| Waydroid packages | **packaged for v3.25 x86_64**: `waydroid` 1.6.3-r0 (381 KB installed), `waydroid-pyc` (296 KB), `waydroid-openrc` (1.1 KB), `waydroid-nftrules`, `waydroid-systemd` | Alpine v3.25 APKINDEX, community/x86_64 |
| Waydroid's dependencies | **all packaged**: `dnsmasq`, `gbinder-python` 1.3.1, `iptables`, `kmod`, `lxc` 7.0.0, `lxc-openrc`, `py3-dbus`, `py3-gobject3`, `py3-pyclip`, `python3` | same index, `waydroid`'s dependency field |
| **A Wayland session** | **missing.** The session is X11 only: `xorg-server`, `lxdm`, `lxqt-session`, `openbox`, and no compositor is installed | `antarlinux-kit/packages/milestone1.list`, `overlay/usr/share/xsessions/lxqt.desktop`, `overlay/etc/xprofile` |
| Compositors to choose from | **all packaged for v3.25**: `labwc` 0.20.3, `sway` 1.12, `cage` 0.3.1, `weston` 16.0.0, `xwayland` 24.1.15, `qt6-qtwayland` 6.12.1, `seatd` 0.9.3 | Alpine v3.25 APKINDEX |
| Android images | **published, and their size is measured**: system (vanilla, LineageOS 20) **847.4 MB**, system (GApps) 1.2 GB, vendor **189.8 MB** | SourceForge file listing, builds 2026-09-27 (system) and 2026-10-22 (vendor) |

### What this changes

**binder is not our blocker.** The distribution kernel is already built with binder and binderfs. The
question in issue #9 was whether we would have to build a kernel module; the answer, from the config
file of the kernel we ship, is no. What remains unproven is the runtime side: that the device node
exists on a booted system and that Waydroid's init finds it. That is a five-minute check on a real
machine, not a kernel project.

**The session is our blocker.** The base has no Wayland session at all, and Waydroid needs one.

### What is still unverified, and how it gets verified

| Claim | Status | What proves it |
|---|---|---|
| The packages install on our Alpine version, and the OpenRC service is `waydroid-container` | **verified in CI** (run 49374256085) | done; recorded above |
| A nested wlroots compositor runs inside the X11 session and renders a Wayland client | **verified in CI** (run 49374756788) | done; `scripts/waydroid-nested-session.sh` |
| `waydroid init` completes on our base | **unverified** | one run on a booted system, per [waydroid-runbook.md](waydroid-runbook.md), output pasted into issue #10 |
| `/dev/binder` (or binderfs) exists at runtime | **unverified** | `scripts/waydroid-preflight.sh` on the installed system, issue #9 |
| An Android window appears as a normal window in multi-window mode | **unverified** | a screenshot, issue #1 item 1.5 |
| Memory cost of the Android layer | **unverified**; the 4 GB figure in the docs is a planning floor, not a measurement | `free -h` and `waydroid status` after an application is open |
| Whether the Android image is shipped in the ISO or fetched at first run | **undecided** | a decision, [roadmap.md](roadmap.md) step S6 |

## The init-system question

The original brief said Waydroid requires systemd. Alpine's packaging says otherwise: `waydroid-openrc`
exists alongside `waydroid-systemd`, and `lxc-openrc` is in `main`. So an OpenRC service path is
provided by the distribution.

That is packaging, not proof. Issue #10 stays open until someone starts the service on a booted
system and reports what happened.

## Options for the session, honestly compared

| Option | What it gives | What it costs |
|---|---|---|
| **A. Wayland session (`labwc` or `sway`)** | The design in [architecture.md](architecture.md) works: Android windows are ordinary windows beside native ones | The Sakhr shell must run as a Wayland client (`qt6-qtwayland`), and anything X11 needs XWayland |
| **B. X11 session + nested `cage`** | Smallest change; proves Waydroid works on the base in an afternoon | Android windows live inside one nested box. A smoke test, never the release |
| **C. A systemd base** | Waydroid's most common environment | A second base to maintain, a departure from the kit that is already proven, and the OpenRC path looks unnecessary |
| **D. Their own compositor from the start** | Cleanest long-term | The largest piece of work, and v0.1 does not need it |

**For v0.1:** B first, as a smoke test to prove the Android layer runs at all, then A for the release.
That order gets a fact cheaply and does not commit the product to a nested box.

## Multi-window mode

Waydroid can run full-screen (one Android surface) or in **multi-window mode**, where each Android
window is its own Wayland toplevel:

```
waydroid prop set persist.waydroid.multi_windows true
waydroid session stop
```

Source: https://docs.waydro.id/usage/install-on-desktops

Multi-window mode is what makes Android applications first-class windows. It is also the least
polished mode upstream, and we should expect bugs.

## Application architecture

Waydroid executes native-architecture code only. On x86_64, Android applications with x86_64 builds
work and ARM-only applications do not. Documented in [limitations.md](limitations.md) entry 7;
not fixable inside this project.

## Rendering

Intel GPUs work best, AMD works, NVIDIA does not without workarounds, and software rendering is the
universal fallback:

```
ro.hardware.gralloc=default
ro.hardware.egl=swiftshader
```

Source: https://docs.waydro.id/faq/get-waydroid-to-work-through-a-vm

## What "done" looks like for this layer

1. `waydroid init` completes on a SakhrOS system without manual kernel surgery.
2. An Android application opens in multi-window mode as a normal window.
3. It survives a compositor restart and a container restart.
4. Someone other than the person who set it up can repeat it from our instructions.
5. `scripts/waydroid-preflight.sh` passes on the installed system.
