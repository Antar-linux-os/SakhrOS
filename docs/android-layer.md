# The Android layer (Waydroid)

Status: **the kernel side is ours to provide: our module with binderfs is the default**, because
Debian's own kernel has binderfs off and Waydroid wants more than one binder device. `waydroid init`
has not completed in our guest yet.

## Correction, 2026-12-14

This page used to say Debian's kernel has no binder at all, and that the Android pillar was therefore
blocked at a kernel step. That was wrong. The claim came from reading `debian/config/config` and
`debian/config/config.cloud`, which both do say `# CONFIG_ANDROID_BINDER_IPC is not set`. The config
Debian actually builds the amd64 kernel from is `debian/config/amd64/config`, and it sets
`CONFIG_ANDROID_BINDER_IPC=m`. The kernel we ship has binder as a loadable module, and CI now loads it
in a guest and sees `/dev/binder`. The correction stays here rather than being quietly edited away.

## What Waydroid is

Waydroid boots a full Android system in an **LXC container**, sharing the running Linux kernel. No
second kernel, no CPU emulation: Android processes are ordinary Linux processes in their own
namespaces, talking to Android services through `binder`.

Sources: https://github.com/waydroid/waydroid , https://docs.waydro.id/

## What our base provides today (measured 2026-12-14)

| Requirement | State on Debian 13 (trixie) | Evidence |
|---|---|---|
| `waydroid` package | **1.6.3+ds-3~bpo13+1 in trixie-backports** (1.6.3+ds-3 in testing) | api.ftp-master.debian.org/madison |
| LXC | packaged in Debian | Debian index |
| A Wayland session | **satisfied by the desktop choice**: GNOME 48 runs Wayland, so Waydroid has the session it needs without a compositor inside a compositor | [shell.md](shell.md) |
| **binder driver in the kernel** | **present, as a module**: `CONFIG_ANDROID_BINDER_IPC=m` in `debian/config/amd64/config`; the package ships `/lib/modules/<kver>/kernel/drivers/android/binder_linux.ko.xz`; a guest loads it and `/dev/binder` appears | sources.debian.org, CI run 49380845743 |
| **binderfs** (the several binder devices Waydroid wants) | **missing**: `# CONFIG_ANDROID_BINDERFS is not set`, so Debian's module cannot mount `/dev/binderfs`. Our own module built with `WITH_BINDERFS=1` mounts it | CI runs 49381301462 and later |
| PSI, netfilter netlink, loop devices | present: `CONFIG_PSI=y`, `CONFIG_NF_CT_NETLINK=m`, `CONFIG_BLK_DEV_LOOP=m` | same config |
| Android images | system 847.4 MB (vanilla) + vendor 189.8 MB, from Waydroid's own builds | SourceForge listing |

### What Debian gives, and what it does not

Debian's amd64 kernel ships `binder_linux.ko`, so `modprobe binder_linux` gives a `/dev/binder` on a
stock Debian 13 system. What it does not give is **binderfs**: the shipped config has
`# CONFIG_ANDROID_BINDERFS is not set`, and with binderfs off there is one device and nothing to hang
`hwbinder` or `vndbinder` off. Waydroid wants those devices for its multi-instance setup, so our module
provides binderfs and is the default.

With binderfs compiled in, the module creates no `/dev/binder` of its own; a binderfs mount provides
`binder-control` instead, and each device is created on demand (`BINDER_CTL_ADD`), which is what
Android's init does at boot. `scripts/binder-module/binderfs-add.c` does that in our tests because a
test guest has no Android init to do it.

Three options, in the order we now prefer them:

- **A. Our module, built with `WITH_BINDERFS=1`.** The default, and for v0.1 it ships for the series
  Debian's default kernel uses (`binder-linux-6.12` on trixie); other series are added when they become
  the default. Measured in CI: it builds, it loads, and
  `/dev/binderfs` mounts. It is what gives binder, hwbinder and vndbinder. Cost: it has to be rebuilt
  for each kernel, and rebuilding for a different kernel series needs that series' source package
  (`linux-source-<series>`); the DKMS package extracts from the matching one.
- **B. Debian's own module.** The fallback for anyone who does not need more than one binder device.
  `modprobe binder_linux`, assert `/dev/binder`. Nothing to maintain, and it follows Debian's kernel
  updates by itself. Measured in CI: it loads in a guest and `/dev/binder` appears.
- **C. Ship our own kernel image.** Not chosen. It replaces the one part of the system Debian maintains
  best.

### How long the test loop takes

Measured in CI (run 49381269981): a full debootstrap of Debian 13, boot under QEMU with TCG, binder
loaded, and `waydroid` started, in about 100 seconds. The loop is cheap, so measuring a thing is
cheaper than reasoning about it.

### What is verified, and what is not

| Claim | Status | What proves it |
|---|---|---|
| `waydroid` resolves from trixie-backports with its service unit | **verified in CI** (the `packages` job) | run log |
| GNOME 48 installs on Debian 13 | **verified in CI** (the `desktop` job) | run log |
| A binder device exists on a booted Debian guest, from Debian's own module | **verified in CI** (`binder-load-stock` job, run 49380845743) | `GUEST_INSMOD=ok`, `GUEST_BINDER=present` |
| Our module mounts binderfs and can create binder, hwbinder, vndbinder | **verified in CI** once the `binderfs-load` job is green | `GUEST_BINDERFS_MOUNT=ok` |
| `waydroid init` completes | **not yet**: it fails in our guest, currently for want of network in the guest | [waydroid-runbook.md](waydroid-runbook.md) |
| An Android window in the desktop | **unverified** | a frame, attached to issue #10 |
| The memory cost of the layer | **unverified**; 4 GB is a planning floor | `free -h` with an application open |

## Multi-window mode

Waydroid runs full-screen or in multi-window mode, where each Android window is its own Wayland
toplevel:

```
waydroid prop set persist.waydroid.multi_windows true
waydroid session stop
```

Source: https://docs.waydro.id/usage/install-on-desktops . Multi-window mode is what makes Android
applications first-class windows, and it is the least polished mode upstream.

## Application architecture

Waydroid executes native-architecture code only. On x86_64, applications with x86_64 builds work and
ARM-only applications do not. [limitations.md](limitations.md) entry 7; not fixable here.

## Rendering

Intel GPUs work best, AMD works, NVIDIA does not without workarounds, and software rendering is the
universal fallback:

```
ro.hardware.gralloc=default
ro.hardware.egl=swiftshader
```

Source: https://docs.waydro.id/faq/get-waydroid-to-work-through-a-vm

## What "done" looks like for this layer

1. A binder device exists on the installed system, from our own kernel plan.
2. `waydroid init` completes without manual surgery.
3. An Android application opens as a normal window beside a native one.
4. It survives a compositor restart and a container restart.
5. Someone other than the person who set it up can repeat it from our instructions.
