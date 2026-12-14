# The base: Debian, and the Alpine investigation it closed

**Decided by the project owner on 2026-12-14: SakhrOS is built on Debian, not Alpine, not Arch.**
The one-line reason: Debian is glibc, and that removes the whole musl class of problems - prebuilt
binaries, proprietary applications, Wine's expectations, and the small incompatibilities that eat
weeks on a small team.

This page exists so the Alpine work is not lost and nobody repeats it.

## What Debian 13 (trixie) provides, measured 2026-12-14

Checked against Debian's own package index (api.ftp-master.debian.org) and Debian's kernel
configuration (sources.debian.org), not from memory:

| Component | Version in trixie (stable) | Notes |
|---|---|---|
| `wine` | **10.0~repack-6** | 11.0~repack-3 is in testing/unstable |
| `waydroid` | **1.6.3+ds-3~bpo13+1** in trixie-backports | also 1.6.3+ds-3 in testing; backports must be enabled |
| `gnome-core` (the desktop) | **1:48+2** | GNOME 48 |
| `gnome-software` | 48.3-2 | replaced by our own store in v0.1 |
| `labwc` | 0.8.3-1 | kept in the record: the nested-compositor path is closed |
| `foot`, `grim`, `xvfb`, `imagemagick` | all present | the nested-compositor and screenshot tooling |
| **binder in the kernel** | **NOT enabled**: `# CONFIG_ANDROID_BINDER_IPC is not set` | `debian/config/config` and `debian/config/config.cloud`, checked in the 6.12.107-1 that trixie ships and again in 7.3.8-1 |

### The one thing Debian makes harder, and it is the Android pillar

Alpine's kernel was built with `CONFIG_ANDROID_BINDER_IPC=y`; **Debian's is not**, in the main config
or the cloud config. Waydroid cannot run without a binder driver, so the Android pillar on Debian
needs a kernel plan before it needs anything else:

1. **Build the binder module against Debian's kernel** from the Debian kernel source with
   `CONFIG_ANDROID_BINDER_IPC=m`, and ship it as a DKMS-style package. Small, keeps Debian's kernel.
2. **Ship our own kernel image** with the option enabled. Heavier, cleanest for a distribution, and
   the honest option if (1) proves fragile across kernel updates.
3. **Depend on a kernel that already has it.** None of Debian's flavours do today, so this is not
   available.

Recorded as a limitation with its source, and it is step one of the Android pillar in
[roadmap.md](roadmap.md).

## The Alpine investigation, closed

Everything below was measured on 2026-12-14 while the base was Alpine 3.25. It is kept because the
numbers are real, and because two findings transfer as reasoning even though the packages do not.

### What Alpine provided

| Item | State on Alpine 3.25 | Evidence |
|---|---|---|
| binder in the kernel | **yes**: `CONFIG_ANDROID_BINDER_IPC=y`, `CONFIG_ANDROID_BINDERFS=y`, `PSI=y`, `NF_CT_NETLINK=m`, `BLK_DEV_LOOP=m` | `lts.x86_64.config` on aports `3.25-stable`, linux-lts 7.3.8 |
| Waydroid | 1.6.3 in community, with `waydroid-openrc` and every dependency (`lxc` 7.0.0) | v3.25 APKINDEX |
| OpenRC service name | **`waydroid-container`**, verified by installing the package in CI | run 49374256085 |
| Wine | 11.21 in community, **501 MB installed**, `wine_gecko` 2.47.4 | v3.25 APKINDEX |
| `wine-mono`, `winetricks` | **not packaged** in v3.25 or edge | both indexes |
| Android images | system 847.4 MB + vendor 189.8 MB | SourceForge listing |
| Nested labwc in X11 | works: labwc as an X11 client, Wayland client rendered, screenshots captured | run 49374756788 |
| Wine executing a Windows binary headlessly | works: `WINE_EXEC=ok` | run 49375501869 |

### What carries over, and what does not

| Finding | Carries to Debian? |
|---|---|
| The nested-compositor mechanism (labwc as an X11 client) | **Yes** - a Wayland/wlroots property, not an Alpine one. Re-proven on Debian in the `debian preflight` workflow. |
| The preflight gate's shape (verdicts, honest unknowns, `--run-wine`) | **Yes** - rewritten as `scripts/preflight.sh` for Debian. |
| The Android images' size (847 + 190 MB) | **Yes** - the images are Waydroid's, not the base's. |
| Wine is the biggest single package | **Probably** - Debian's figure is measured in CI, not assumed. |
| `waydroid-container` as the service name | **Probably** - Debian ships the same upstream unit; the CI job prints it. |
| Alpine's binder-in-kernel advantage | **No** - Debian's kernel does not enable it. The one finding that inverts. |
| musl-specific reasoning | **No** - gone with the base, which is the point of the move. |

### The artifacts

- `scripts/waydroid-preflight.sh` is the Alpine-era gate. It still works and still reports honestly;
  its header now says it is the record of a closed investigation, superseded by `scripts/preflight.sh`.
- The Alpine CI runs stay in the Actions history: 49374256085 (packages and preflight), 49374756788
  (nested compositor), 49375501869 (Wine). The workflow itself was replaced by
  `debian-preflight.yml`, because a workflow that keeps testing a base we no longer ship is noise.
