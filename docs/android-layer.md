# The Android layer (Waydroid)

Status: **on Debian, blocked at step one: the kernel has no binder.** Everything else is packaged.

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
| A Wayland session | **not yet**: the Sakhr shell runs on X11 today; labwc is packaged (0.8.3) and the nested mechanism is proven in CI | [shell.md](shell.md), CI `nested-compositor` job |
| **binder driver in the kernel** | **MISSING**: `# CONFIG_ANDROID_BINDER_IPC is not set` in `debian/config/config` and `debian/config/config.cloud` (linux 7.3.8-1) | sources.debian.org |
| PSI, netfilter netlink, loop devices | present: `CONFIG_PSI=y`, `CONFIG_NF_CT_NETLINK=m`, `CONFIG_BLK_DEV_LOOP=m` | same config |
| Android images | system 847.4 MB (vanilla) + vendor 189.8 MB, from Waydroid's own builds | SourceForge listing |

### The blocker, and the two ways past it

Waydroid needs a binder driver. **Debian does not ship one.** This is the single most important fact
about the Android pillar on this base, and it is why the pillar's first step is a kernel step, not a
package step.

- **A. Build the module** from Debian's kernel source with `CONFIG_ANDROID_BINDER_IPC=m`, ship it as a
  DKMS-style package. Keeps Debian's kernel; needs care at every kernel update.
- **B. Ship our own kernel image** with the option enabled. Heavier, but it removes the update
  question entirely.

Not available: a Debian flavour that already has it. None does today.

### What is verified, and what is not

| Claim | Status | What proves it |
|---|---|---|
| `waydroid` resolves from trixie-backports with its service unit | **verified in CI** (the `packages` job) | run log |
| The nested compositor runs on Debian and renders a Wayland client | **verified in CI** (the `nested-compositor` job) | screenshots in the run artifacts |
| A binder device exists on a booted Debian system with our kernel plan | **unverified** | `scripts/preflight.sh` on the installed system |
| `waydroid init` completes | **unverified** | [waydroid-runbook.md](waydroid-runbook.md) |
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
