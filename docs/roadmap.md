# Roadmap

> **Four kinds of applications - Windows, Android, Linux, and Darwin - on one Arabic-first desktop,
> open source.** Today the first three are engineering and the fourth is research: Windows and
> Android both have mature compatibility layers to integrate, and Darwin is the track described at the
> bottom of this page.

One target for this release, stated once.

> **v0.1 is the existing proven AntarLinuxOS base (its installer and the Sakhr shell) with the
> Android layer actually running, shipped as one x86_64 ISO.**

Nothing else is in v0.1. No macOS layer - the owner cut it on 2026-12-14 - no ARM64 build, no edition
split, no new compositor, no new installer.

This is an engineering schedule, not a research plan: every component below is already shipped by
someone, and the work is composition, measurement and testing.

Owner's acceptance test: easy for an ordinary user, a good-looking interface.

## What v0.1 is

| | v0.1 |
|---|---|
| Base | the AntarLinuxOS kit as it ships today: Alpine 3.25, its proven installer, lxdm, the LXQt session |
| Shell | Sakhr, the existing Arabic shell, not a new one |
| Android | Waydroid from Alpine's own packages, running, with an Android application opening as a window |
| Delivery | one x86_64 ISO |
| Windows | **not in v0.1.** Wine is proven on the base (see the Windows pillar below), but no Windows application is part of the v0.1 definition of done |
| Not in v0.1 | ARM64, a light edition, a rewritten installer, a new compositor, any macOS layer |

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

Done on 2026-12-14 by reading Alpine's package index and the kernel config of the version we ship,
not by guessing. The result is in
[android-layer.md](android-layer.md#what-our-base-provides-today-measured-2026-12-14).

**This changed the plan.** binder was expected to be the hard blocker (issue #9). It is not: the
kernel we ship is built with `CONFIG_ANDROID_BINDER_IPC=y` and `CONFIG_ANDROID_BINDERFS=y`. Waydroid
and its OpenRC service are packaged for v3.25, and in an Alpine 3.25 container `waydroid` installs and
reports 1.6.3 with the service `waydroid-container`. The real gap is the session.

### S2. A Wayland session on the base (the actual blocker)

The base is X11: `xorg-server`, `lxdm`, `lxqt-session`, `openbox`. Waydroid presents Android as
Wayland surfaces and needs a Wayland session.

- **The decision (owner, 2026-12-14): v0.1 does not replace the desktop.** LXQt stays on X11 and
  Waydroid runs against a **nested wlroots compositor inside the existing session** - `labwc` runs as
  an X11 client, which its own manual documents ("when labwc runs nested in another Wayland compositor
  or an X11 server"). Android windows then appear inside the current desktop, and nothing about the
  desktop changes for the user.
- **Not in v0.1:** migrating the session to Wayland. If the nested path turns out to be genuinely
  impossible, that migration comes back to the owner as a separate decision with its cost, and is not
  started on the way.

**Mechanism proven in CI on 2026-12-14** (run 49374756788): labwc runs as an X11 client of an X
server on Alpine 3.25, renders a Wayland client, and both the nested compositor and the X root were
captured as screenshots. The shipped script is `scripts/waydroid-nested-session.sh`, and the CI job
calls that script rather than a copy of it.

**Still unproven:** Waydroid itself inside that nested compositor, which needs a binder device and a
booted system. Issue #8.

### S3. Waydroid installed and initialised on the base

`apk add waydroid waydroid-openrc`, `rc-update add waydroid-container default`, `waydroid init`, the
Android image downloaded once. All packaged; nobody has run it on our base yet. Issue #10.

**Proof:** `waydroid status` reports the session running, on a booted system, output pasted in the
issue. The exact procedure, its failure modes and the evidence to attach are in
[waydroid-runbook.md](waydroid-runbook.md).

### S4. binder at runtime, not just in the config

The config says binder is built in; the device node existing on a booted system is a different fact.
Check `/dev/binder`, `/dev/hwbinder`, `/dev/vndbinder`, `/dev/binderfs`.

**Proof:** `scripts/waydroid-preflight.sh` reports `BINDER=present` on the installed system. Issue #9.

### S5. Multi-window mode

`waydroid prop set persist.waydroid.multi_windows true`, session restarted, one Android application
opened as a toplevel of our compositor.

**Proof:** a screenshot of an Android window and a native window side by side, both in our shell's
frame. Issue #1, item 1.5.

### S6. Decide where the Android image lives (needs the owner's decision)

The image is ~1.0 GB compressed (847 MB system + 190 MB vendor, measured 2026-12-14).

- **Ship it in the ISO:** works offline, the ISO grows by about a gigabyte, and GitHub rejects release
  files over 2 GB.
- **Fetch it at first run:** small ISO, needs the network on first run, needs a visible progress step.

**Decided (owner, 2026-12-14): fetch at first run, with a visible progress screen** - the ISO has to
stay small enough to raw-write to a stick from a phone app, and archive.org is the only place a very
large file can live.

**Plus an offline path in the same step:** if the two images are already present on the USB stick, or
at a path the user picks, use them and skip the download. That keeps an offline install possible
without growing the ISO, which is the whole point of the decision.

### S7. One window model, one launcher

The Sakhr launcher indexes Android applications beside native ones; focus, shortcuts and decorations
come from one place.

**Proof:** the Super-key search finds an Android application by name and opens it.

### S8. The installer prepares Android, with no terminal

First boot sets up the Waydroid service and image, or the installer does it before first boot. The
user sees a progress screen, not a shell.

**Proof:** a fresh install from the ISO, on a machine that has never seen Linux, reaching the desktop
with the Android layer ready.

### S9. Build one ISO and test it

CI builds the ISO; a VM run walks the definition of done; the release notes carry the limits.

**Proof:** the run log and the release notes.

## What could stop v0.1

- **The session.** If a Wayland session cannot run the Sakhr shell acceptably on the target hardware,
  the choice is a nested compositor (a worse desktop) or moving the shell to Wayland properly. The
  only risk that forces a design change rather than a delay.
- **GPU on old machines.** Waydroid works best on Intel, works on AMD, not on NVIDIA without
  workarounds; software rendering is the fallback and it is slow.
- **Image size.** See S6. A product decision, not an engineering one.

## The Windows pillar, outside v0.1

Wine is already proven on our base: `wine` 11.21 is in Alpine v3.25 community, `wine --version` runs,
and a Windows binary executes headlessly in CI. What is not done is a Windows application in the
desktop.

| # | Step | Proves |
|---|---|---|
| W1 | Wine resolves on v3.25 and executes a Windows binary headlessly (done, 2026-12-14) | the `wine` CI job and `scripts/waydroid-preflight.sh --run-wine` |
| W2 | One named, freely available Windows application installs and runs | a frame of it in the desktop, and its name in the docs |
| W3 | A `.exe` opened from the file manager runs, and the application appears in the launcher | a screenshot and the launcher entry |
| W4 | The limits are written down: 32-bit, .NET, GPU-heavy | one tested example per limit |

Two measured constraints: Wine is **501 MB installed** before any application or prefix, and the
Android images are another **1.0 GB**. What ships on the ISO and what is fetched is the owner's
decision, not an engineering one.

Not claimed: 32-bit Windows applications. The CI proof is 64-bit execution only.

## Research track, outside v0.1: Darwin

One track sits beside the schedule and never inside it: **Darwin** - XNU and the BSD userland Apple
publishes as open source - and what of it could be built for x86_64. Scope, sources, the licensing
gate and the five questions are in [macos-layer.md](macos-layer.md).

It has no dates and no place in the definition of done. It starts with a licence question, not a
build: XNU is APSL-2.0 and SakhrOS is GPL-3.0, and those do not combine, so the first answer needed
is whether a Darwin component can ship beside us at all. If that answer is no, the track ends there
and v0.1 is unaffected.

macOS applications, Aqua and Cocoa stay out of the project entirely - that was cut, and it stays cut.

Going last on this pillar costs us nothing today: the closest commercial product in this space, FlowOS,
ships its Mac support as a preview with **two working applications** (SuperTux, Platypus) and two in
testing, off by default - https://flowos.veloticstudios.com/apps . Its Windows, Android and Linux lists
are long; the Mac column is where the field is thin.

## Relationship to the issues

| Issue | Step |
|---|---|
| #1 Linux + Android on one machine | S1-S5 |
| #3 the unified shell | S2, S7 |
| #4 one image, one install | S8, S9 |
| #8 Waydroid requires a Wayland session | S2 |
| #9 binder must be verified on our kernel | S4 (config verified in S1, runtime open) |
| #10 does Waydroid work on Alpine with OpenRC? | S3 |
| #11 ARM-only Android apps on x86_64 | out of scope, documented |
| #13 GPU support is uneven | risk above |
| #14-#18 ChromiumOS components worth studying | after v0.1; sommelier (#14) informs S2 |
| #19 Darwin research track | beside the schedule, outside v0.1 |
| #2, #5, #6, #7, #12 | closed: macOS applications, Aqua and Cocoa were cut by the owner; Darwin is tracked in #19 |
