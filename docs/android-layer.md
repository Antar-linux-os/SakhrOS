# The Android layer (Waydroid)

Status: **experimental, untested on our base.** No one has run this project's Android layer yet.
Everything below is either upstream documentation or a plan.

## What Waydroid is

Waydroid boots a full Android system in an **LXC container**, sharing the running Linux kernel.
There is no second kernel and no CPU emulation: Android processes are ordinary Linux processes in
their own namespaces, talking to Android services through `binder`.

Sources: https://github.com/waydroid/waydroid , https://docs.waydro.id/

## What it needs from the host

| Requirement | Why | State on our base |
|---|---|---|
| A Wayland session | Waydroid presents Android as Wayland surfaces | Our shell's session is not on Wayland yet - open decision |
| `binder` kernel driver | Android IPC | Not verified on our kernel; checked by `scripts/check-host.sh` |
| Loop devices | Android images are loop-mounted | Usually present; checked |
| PSI (`CONFIG_PSI`) | Memory pressure reporting | Checked |
| Netfilter netlink, IPv6 | Container networking | Checked |
| A supported GPU, or software rendering | Rendering Android windows | Depends on the machine |

Sources for the kernel list: https://wiki.archlinux.org/title/Waydroid

## The init-system question

The original brief says Waydroid requires systemd. That is not what the packaging says. Alpine's
community repository ships, for both v3.25 x86_64 and edge x86:

- `waydroid` 1.6.3
- `waydroid-openrc` (OpenRC init scripts)
- `waydroid-systemd`
- `waydroid-nftrules`, `waydroid-pyc`

Sources:
https://pkgs.alpinelinux.org/packages?name=waydroid*&branch=v3.25&arch=x86_64 and
https://pkgs.alpinelinux.org/packages?name=waydroid*&branch=edge&arch=x86

So the init-system conflict is much smaller than the brief assumed. What remains is real but
different: the **session** must be Wayland, and the **kernel** must provide binder. Those two are
the actual engineering problems.

"Packaged for OpenRC" is not "verified on OpenRC". The issue tracker carries this as an open
question with a test to run, not as a claim.

## Options, honestly compared

| Option | What it gives | What it costs |
|---|---|---|
| **A. Alpine + OpenRC + `waydroid-openrc`** | Our existing base, small, familiar; Waydroid packaged | Wayland session must be added; binder must be verified on the kernel; least-tested path upstream |
| **B. A systemd base (e.g. Debian)** | Waydroid's most common environment; fewer surprises | Heavier, a second base to maintain, and a departure from everything AntarLinuxOS already does |
| **C. X11 session + nested Wayland compositor (cage)** | Keeps an X11 shell working | Android windows live inside one nested box; not a unified desktop; visibly worse |
| **D. Wayland session with our own compositor** | The design in docs/architecture.md actually works | The largest piece of work; depends on the shell being Wayland-native |

**Recommendation:** A, and only if the binder check passes on the kernel we ship; otherwise fix the
kernel first. B stays on the table as a fallback and is the honest answer if Alpine's kernel path
proves unworkable. C is a stopgap for a demo, never a release.

This is a decision to be taken with evidence from a real run, not from this table.

## Multi-window mode

Waydroid can run in full-screen mode (one Android surface) or **multi-window mode**, where each
Android window is its own Wayland toplevel:

```
waydroid prop set persist.waydroid.multi_windows true
waydroid session stop
```

Source: https://docs.waydro.id/usage/install-on-desktops

Multi-window mode is what makes Android applications first-class windows in our compositor. It is
also the mode with the least polish upstream, and we should expect to find bugs.

## Application architecture

Waydroid executes native-architecture code only. On x86_64 that means Android applications with
x86_64 builds work and ARM-only applications do not. This is documented in
[limitations.md](limitations.md) entry 7 and cannot be fixed inside this project.

## Rendering

Intel GPUs work best, AMD works, NVIDIA does not without workarounds, and software rendering is
the universal fallback:

```
ro.hardware.gralloc=default
ro.hardware.egl=swiftshader
```

Source: https://docs.waydro.id/faq/get-waydroid-to-work-through-a-vm

On old hardware - the machines this family of projects cares most about - software rendering will
be the common path, and the desktop must stay usable when it is.

## What "done" looks like for this layer

1. `waydroid init` completes on a SakhrOS system without manual kernel surgery.
2. An Android application opens in multi-window mode as a normal window.
3. It survives a compositor restart and a container restart.
4. Someone other than the person who set it up can repeat it from our instructions.
