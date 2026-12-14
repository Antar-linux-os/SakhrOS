# Roadmap

One target, stated once.

> **v0.1 is the existing proven AntarLinuxOS base (its installer and the Sakhr shell) with the
> Android layer actually running, shipped as one x86_64 ISO.**

Everything below is ordered steps towards that sentence and nothing else. The macOS layer is a
documented research spike in this release, not a build target. There is no ARM64 build, and no
edition split.

Owner's acceptance test, unchanged: easy for an ordinary user, a good-looking interface.

## What v0.1 is, and is not

| | v0.1 |
|---|---|
| Base | the AntarLinuxOS kit as it ships today: Alpine 3.25, its installer, lxdm, the LXQt session |
| Shell | Sakhr (the existing Arabic shell), not a new one |
| Android | Waydroid from Alpine's own packages, running, with an Android application opening as a window |
| macOS | **documented research spike only** - [macos-layer.md](macos-layer.md), issue #2 |
| Delivery | one x86_64 ISO |
| Not in v0.1 | ARM64, a light edition, a rewritten installer, a new compositor, macOS applications |

### Definition of done

1. One x86_64 ISO boots to the Sakhr shell on a machine we have.
2. An Android application opens as an ordinary window beside a native window, in multi-window mode.
3. The installer works, and a user who has never seen Linux reaches the desktop without a terminal.
4. The memory cost of the Android layer is measured and written down, replacing the planning figure.
5. `scripts/waydroid-preflight.sh` passes on the installed system.
6. What does not work is listed in the release notes, with the same honesty as the docs.

## Ordered steps

Each step names what proves it. A step is done when the proof exists, not when the code is written.

### S1. Establish what the base actually provides (done)

Done on 2026-12-14 by reading Alpine's own package index and kernel config, not by guessing. The
result is in [android-layer.md](android-layer.md#what-our-base-provides-today-measured-2026-12-14):
the kernel already has binder and binderfs built in, Waydroid and its OpenRC script are packaged
for v3.25, and the Android images are 847 MB (system, vanilla) plus 190 MB (vendor).

**This changed the plan.** The binder question - issue #9 - was expected to be the hard blocker. It
is not: it is already solved by the distribution kernel. The real gap is the session.

### S2. A Wayland session on the base (the actual blocker)

The base is X11: `xorg-server`, `lxdm`, `lxqt-session`, `openbox`. Waydroid presents Android as
Wayland surfaces and needs a Wayland session; under X11 it only runs inside a nested compositor.

Two routes, and the choice is a Phase 3 decision that v0.1 has to make early:

- **A. Session on Wayland.** `labwc` (wlroots, already packaged) or `sway` as the session, with the
  Sakhr shell's Qt6 windows as Wayland clients through `qt6-qtwayland`, and `xwayland` for anything
  that is still X11. This is the design in [architecture.md](architecture.md) and the one that gives
  a real unified desktop.
- **B. X11 session with a nested Wayland compositor.** `cage` inside the X11 session, Waydroid inside
  that. Smallest change, worst desktop: Android windows live in one box, not beside native windows.
  Acceptable for a smoke test, never for the release.

**Proof:** a Wayland session starts on the base, a native window and an Android window appear as two
windows in the same desktop. Issue #8.

### S3. Waydroid installed and initialised on the base

`apk add waydroid waydroid-openrc`, the OpenRC service started, `waydroid init` completed, and the
Android image downloaded once. Alpine packages all of it for v3.25; nobody in this project has run
it yet, which is why it is a step and not a claim. Issue #10.

**Proof:** `waydroid status` reports the session running, on a booted system, with the output pasted
into the issue.

### S4. binder at runtime, not just in the config

The kernel config says `CONFIG_ANDROID_BINDER_IPC=y` and `CONFIG_ANDROID_BINDERFS=y`. That is the
kernel built with it, not the device node existing on a booted system. Check `/dev/binder`,
`/dev/hwbinder`, `/dev/vndbinder` and `/dev/binderfs` on the installed system.

**Proof:** `scripts/waydroid-preflight.sh` reports `BINDER=present` on the installed system. Issue #9.

### S5. Multi-window mode

`waydroid prop set persist.waydroid.multi_windows true`, session restarted, one Android application
opened as a toplevel of our compositor rather than full-screen inside a box.

**Proof:** a screenshot of an Android window and a native window side by side, with the window
decorations of our shell on both. Issue #1, item 1.5.

### S6. Decide where the Android image lives (needs a decision)

The image is ~1.0 GB compressed (847 MB system + 190 MB vendor, measured 2026-12-14). Two honest
options:

- **Ship it in the ISO.** Works offline, matches the Home edition's "all apps offline" rule, but the
  ISO grows by about a gigabyte and GitHub rejects release files over 2 GB, which is already why the
  Home ISO is split in two.
- **Fetch it at first run.** ISO stays small; first run needs the network and the user waits for a
  download with no progress bar unless we build one.

v0.1 recommendation: **fetch at first run, with a visible progress step in the first-run flow**, and
revisit when the installer can show the download properly. This is the one decision in the list that
is the owner's to make, because it trades offline reliability against ISO size.

### S7. One window model, one launcher

The Sakhr launcher indexes Android applications beside native ones; focus, shortcuts and decorations
come from one place. This is Phase 3 in the old roadmap, cut down to what v0.1 needs.

**Proof:** Super-key search finds an Android application by name and opens it.

### S8. The installer prepares Android, with no terminal

First boot on the installed system sets up Waydroid's service and image, or the installer does it
before first boot. The user sees a progress screen, not a shell.

**Proof:** a fresh install from the ISO, on a machine that has never seen Linux, reaching the desktop
with the Android layer ready.

### S9. Build one ISO and test it

CI builds the ISO; a VM run walks the acceptance list in "Definition of done"; the release notes carry
the honest limits.

**Proof:** the run log and the release notes.

## The macOS layer in v0.1

A research spike, not a build target: [macos-layer.md](macos-layer.md) already documents both routes
(xnulinux, arm64 only; Darling, incomplete) and what qualification would mean. In v0.1 the deliverable
is a test of Darling on the base with a list of what runs - issue #2, item 2.5 - and nothing shipped.

## What could stop v0.1

- **The session.** If a Wayland session cannot run the Sakhr shell acceptably on the target hardware,
  the choice is route B (a nested compositor, a worse desktop) or moving the shell to Wayland properly.
  This is the only risk that could force a design change rather than a delay.
- **GPU on old machines.** Waydroid works best on Intel, works on AMD, and does not work on NVIDIA
  without workarounds; software rendering is the fallback and it is slow. On a weak GPU the Android
  layer may be usable but unpleasant.
- **Image size.** See S6. It is a product decision, not an engineering one.

## Relationship to the issues

| Issue | Step |
|---|---|
| #1 Phase 1 - Linux + Android on one machine | S1-S5 |
| #2 Phase 2 - the macOS layer | research spike |
| #3 Phase 3 - the unified shell | S2, S7 |
| #4 Phase 4 - one image, one install | S8, S9 |
| #5, #6, #7 macOS constraints | unchanged, research spike |
| #8 Waydroid requires a Wayland session | S2 |
| #9 binder must be verified on our kernel | S4 (config verified in S1, runtime open) |
| #10 does Waydroid work on Alpine with OpenRC? | S3 |
| #11 ARM-only Android apps on x86_64 | out of scope for v0.1, documented |
| #12 Darling is the only macOS route on x86_64 | research spike |
| #13 GPU support is uneven | risk above |
| #14-#18 ChromiumOS components worth studying | after v0.1, except sommelier (#14) which informs S2 |
