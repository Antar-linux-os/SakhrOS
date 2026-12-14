# Roadmap

> **Four kinds of applications - Windows, Android, Linux, and Darwin - on one Arabic-first desktop,
> open source.** Three are engineering (Wine, Waydroid, and Linux itself); Darwin is research with no
> promises. The base is **Debian 13 (trixie)**.

## v0.1, stated once

> **v0.1 is the Debian base + the Sakhr shell as the desktop + an Android window working + one
> x86_64 ISO.**

Nothing else is in it. No Windows application in the definition of done, no macOS application layer
at all, no ARM64, no edition split, no new compositor.

Owner's acceptance test: easy for an ordinary user, a good-looking interface.

## What the base change means, honestly

The base moved from Alpine to Debian on the owner's instruction (2026-12-14). The reason is one line:
Debian is glibc, and that removes the musl class of problems. What that costs and buys:

| Thing | Status after the move |
|---|---|
| **The Sakhr shell** - panel, menu, settings, file manager, the look | **Transfers as-is.** It is Qt6 and our own code; it does not know what distribution it is on. |
| **The installer flow** - the sequence a user goes through | **Transfers as a design.** The code has to be repackaged for Debian's installer tooling; the flow, the screens and the Arabic wording stay. |
| **The store** | **Rebuilt.** It was a GUI over `apk`; on Debian it becomes a GUI over `apt`. Same idea, different plumbing. |
| **Wine** | **Easier.** `wine` 10.0 is in trixie itself; on Alpine it was a community package built against musl. |
| **Waydroid** | **Harder in one specific way:** Debian's kernel does **not** enable binder (`# CONFIG_ANDROID_BINDER_IPC is not set`), while Alpine's did. A kernel plan is now step one. |
| **The nested-compositor mechanism** | **Transfers as-is** - it is a wlroots property, and it is re-proven on Debian in CI. |
| **Everything musl** | **Gone.** Prebuilt binaries, proprietary applications and Wine's assumptions stop being a category of bug. |

The full investigation of the Alpine base, with its measurements and its CI run ids, is kept in
[base-decision.md](base-decision.md).

## Definition of done for v0.1

1. One x86_64 ISO of a Debian 13 base boots to the Sakhr shell on a machine we have.
2. An Android application opens as an ordinary window beside a native window.
3. The installer works, and a user who has never seen Linux reaches the desktop without a terminal.
4. The memory cost of the Android layer is measured and written down, replacing the planning figure.
5. `scripts/preflight.sh` passes on the installed system.
6. What does not work is listed in the release notes, with the same honesty as the docs.

## Ordered steps

Each step names what proves it. A step is done when the proof exists, not when the code is written.

### S1. What Debian provides (done)

Measured on 2026-12-14 from Debian's package index and Debian's kernel configuration. Result in
[base-decision.md](base-decision.md). The two headlines: everything the pillars need is packaged for
trixie or trixie-backports, **and the kernel has no binder**, which inverts the situation the Alpine
base had.

### S2. A kernel with binder (the new first blocker)

Waydroid cannot start without a binder driver. Debian does not enable it. Two honest options, in
order of preference:

- **A. Build the module** from the Debian kernel source with `CONFIG_ANDROID_BINDER_IPC=m` and ship it
  as a DKMS-style package. Keeps Debian's kernel, small to ship, needs care at every kernel update.
- **B. Ship our own kernel image** with the option on. Heavier and slower to iterate, but it removes
  the "did the module survive the update" question entirely.

**Proof:** `ls /dev/binder*` on a booted Debian system built from our ISO, and
`scripts/preflight.sh` reporting `BINDER=present`. Issue #20.

### S3. Waydroid from Debian's own backports

`apt install waydroid` with trixie-backports enabled, its service started, `waydroid init` completed.
The package is Debian's, not ours.

**Proof:** the CI `packages` job proves the package resolves and its unit exists; the runtime proof is
`waydroid status` on a booted system. Issue #10.

### S4. The nested compositor on Debian

The desktop is not replaced: labwc runs as an X11 client of the running session and Waydroid becomes
its client. The mechanism is proven on Alpine and re-proven on Debian in CI
(`scripts/waydroid-nested-session.sh`).

**Proof:** a native window and an Android window as two windows in the same desktop. Issue #8.

### S5. An Android window, on a booted system

The step CI cannot do. Procedure and evidence list: [waydroid-runbook.md](waydroid-runbook.md).

**Proof:** a frame of an Android window in our desktop, plus `waydroid status` and `free -h`.

### S6. Where the images live (decided)

Fetch at first run with a visible progress screen; if the images are already on the USB or at a path
the user picks, use them and skip the download. The ISO stays small enough to raw-write from a phone,
and an offline install stays possible.

### S7. One launcher, one window model

The Sakhr launcher indexes native, Android and (later) Windows applications; focus, shortcuts and
decorations come from one place.

**Proof:** the Super-key search finds an application from each source by name and opens it.

### S8. The installer prepares the layers, with no terminal

First boot or the installer sets up Waydroid's service and image. The user sees a progress screen,
not a shell.

**Proof:** a fresh install from the ISO on a machine that has never seen Linux.

### S9. Build one ISO and test it

CI builds it; a VM run walks the definition of done; the release notes carry the limits.

## The Windows pillar, outside v0.1

Wine is easier on Debian than it was on Alpine, and it is already proven executing Windows code in CI.

| # | Step | Proves |
|---|---|---|
| W1 | Wine installs on Debian 13 and executes a Windows binary headlessly | the `wine` job in `debian-preflight.yml`, `WINE_EXEC=ok` |
| W2 | One named, freely available Windows application runs in the desktop | a frame of it, and its name in the docs |
| W3 | A `.exe` from the file manager runs and appears in the launcher | a screenshot and the launcher entry |
| W4 | The limits are written down: 32-bit, .NET, GPU-heavy | one tested example per limit |

## Research track, outside everything: Darwin

XNU and the BSD userland Apple publishes as open source, and what of it could be built for x86_64.
Scope, sources and the licence gate (APSL-2.0 does not combine with our GPL-3.0) are in
[macos-layer.md](macos-layer.md). No dates, no place in v0.1.

Going last costs nothing today: the closest commercial product, FlowOS, ships Mac support as a
preview with two working applications, off by default - https://flowos.veloticstudios.com/apps .

## What could stop v0.1

- **binder on Debian.** If neither the module nor our own kernel proves stable, the Android pillar
  slips and v0.1 becomes a Debian desktop with the Sakhr shell and Wine.
- **The session.** If labwc nested in the desktop cannot host an Android window acceptably, the
  fallback is a native Wayland session - a separate decision for the owner, not started on the way.
- **ISO budget.** Wine and the Android images together are well over a gigabyte; what ships and what
  is fetched is a product decision.

## Relationship to the issues

| Issue | Step |
|---|---|
| #1 Linux + Android on one machine | S1-S5 |
| #3 the unified shell | S4, S7 |
| #4 one image, one install | S8, S9 |
| #8 Waydroid requires a Wayland session | S4 |
| #9 binder must be verified | S2 (now against Debian, where it is missing) |
| #10 Waydroid on our base | S3 |
| #11 ARM-only Android apps on x86_64 | out of scope, documented |
| #13 GPU support is uneven | risk above |
| #14-#18 ChromiumOS components worth studying | after v0.1; sommelier (#14) informs S4 |
| #19 Darwin research track | beside everything, outside v0.1 |
| #20 Debian kernel has no binder | S2 |
| #2, #5, #6, #7, #12 | closed: macOS applications, Aqua and Cocoa were cut |
