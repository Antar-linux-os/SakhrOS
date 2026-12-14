# Prior art we may use, and its licences

The project owner gave leave to take what is useful from ChromiumOS's open repositories. This is
the survey that leave asks for: what exists, what it is, **what licence it actually carries**, and
whether we could use it in a GPL-3.0 project.

**Nothing from their tree has been copied into this repository.** This page is a licence record and
a shortlist. Code goes in only after the licence column has been reviewed and an issue says what we
intend to do with it.

## How the licences here were checked

Not assumed, and not taken from a summary page. For every entry:

1. the repository's own `LICENSE` file was read;
2. a source file inside the directory was opened and its header read, because a repository licence
   does not always cover every subdirectory - vendored third-party code keeps its own terms;
3. the result is recorded below with the URL that was read.

All checks were made on 2026-12-14.

## Compatibility with our GPL-3.0

- **BSD-3-Clause** is a permissive licence and is compatible with GPL-3.0: the code can be
  incorporated into a GPL-3.0 work, provided the copyright notice, the conditions and the
  disclaimer are kept, and the names of the copyright holder and contributors are not used to
  endorse the result. That is what every entry below carries.
- The compatibility runs **one way**. We may take BSD-3-Clause code into SakhrOS. They may not take
  our GPL-3.0 code back without our permission, which is fine: we are not sending patches to them.
- **LGPL-2.1** (LXC, which Waydroid uses) is fine to *use* as a separate component; it is not a
  licence to copy code from. We do not copy from it.

## The shortlist

| # | Component | What it is | Licence, as checked | GPL-3.0 | Our use |
|---|---|---|---|---|---|
| 1 | **`arc`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/arc/ | Host-side tools, daemons and init scripts that prepare and launch the Android container (ARC) | BSD-3-Clause: repo `LICENSE`, and the header of `arc/setup/arc_setup.cc` says "governed by a BSD-style license that can be found in the LICENSE file" | compatible | **study** the launch model. Waydroid is our implementation; we do not fork theirs |
| 2 | **`sommelier`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/vm_tools/sommelier/ | A nested Wayland compositor that delegates compositing to a host compositor, with X11 forwarding through Xwayland and a VirtWL channel for VMs | BSD-3-Clause: repo `LICENSE`, and `vm_tools/sommelier/sommelier.cc` carries the same BSD-style header | compatible | **evaluate** as the bridge that puts container applications (X11 and Wayland) on our compositor. This is the most directly useful thing in the tree |
| 3 | **`vm_tools`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/vm_tools/ | VM and container orchestration: concierge, cicerone, seneschal, maitred | BSD-3-Clause: same repo `LICENSE` | compatible | **study** for Phase 4, where the installer has to start and supervise a container without a user touching a terminal |
| 4 | **`login_manager`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/login_manager/ | "Session manager for handling the life cycle of the main session" | BSD-3-Clause: same repo `LICENSE` | compatible | **study** session startup and lifetime. Heavily bound to ChromeOS's D-Bus services, so reuse is unlikely |
| 5 | **`cros-disks`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/cros-disks/ | Daemon for mounting removable media | BSD-3-Clause: same repo `LICENSE` | compatible | **study** for the file manager's device handling: what it takes to mount a USB stick safely |
| 6 | **`minijail`** - https://chromium.googlesource.com/chromiumos/platform/minijail/ | Sandboxing and containment tool: an executable that launches and sandboxes programs, plus a library to sandbox itself. Used in ChromeOS and Android | BSD-3-Clause: its own `LICENSE` (separate repository, not part of platform2) | compatible | **evaluate** as the sandbox around the Android container and around anything we run on behalf of a user |
| 7 | **`exo`** - https://chromium.googlesource.com/chromium/src/+/main/components/exo/ | The Wayland server inside Chromium: it hosts Wayland clients as ordinary windows in Chrome's own UI | BSD-3-Clause: `components/exo/buffer.cc` header says "governed by a BSD-style license that can be found in the LICENSE file" | compatible | **study** the window-hosting model. This is a working answer to our Phase 3 question: how foreign surfaces become first-class windows |
| 8 | **`ash`** (Chromium's desktop shell) - https://chromium.googlesource.com/chromium/src/+/main/ash/ | ChromeOS's own shell | BSD-3-Clause (Chromium) | compatible | **study only**: large, and inseparable from Chrome. Our shell comes from the sibling Sakhr project |
| 9 | **`frecon` / `bootsplash`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/bootsplash/ | Framebuffer console and an animated boot splash | BSD-3-Clause: same repo `LICENSE` | compatible | **not now**. A nice boot experience, but nothing depends on it |
| 10 | **`shill`** - https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/shill/ | ChromeOS connection manager | BSD-3-Clause: same repo `LICENSE` | compatible | **no**. We use the distribution's own networking; a second network manager is how a desktop breaks Wi-Fi |

Where the repository layout is concerned, the map is
https://www.chromium.org/chromium-os/developer-library/reference/development/source-layout/ :
`src/platform2` is the combined repository for ChromiumOS's own system projects, `src/platform/`
holds the ones that stayed separate (which is where `minijail` lives), `src/aosp/` and
`src/chromium/` are mirrors.

## What is worth taking first, and what it is worth

**`sommelier` is the one that changes our plan for the better.** Our current design assumes the
compositor talks directly to every client. Sommelier is a working example of the other arrangement:
a per-container compositor that speaks Wayland and X11 to the applications inside, and speaks only
Wayland to the host compositor. That is a cleaner boundary than ours, it survives a crash inside
the container, and it solves X11 forwarding without a global XWayland. Whether we adopt it, wrap it,
or copy its structure is a Phase 3 decision, and it needs a run on our base first.

**`exo` is the one that answers a design question.** We wrote in
[architecture.md](architecture.md) that foreign surfaces must become first-class windows. Exo is
that, shipped: Wayland clients presented as windows inside a host UI, with focus, drag and drop,
and client-side decorations handled. Reading it is cheaper than re-deriving it.

**`minijail` is the one that reduces risk.** Our Android container will run code we did not write.
A small, audited containment tool that ChromeOS and Android both ship is a better starting point
than a shell script with `unshare`.

**`arc` is the one that keeps us honest about scope.** It is the ancestor of what Waydroid does, and
reading its structure is how we will know whether a problem we hit is genuinely new or simply
already solved by someone who shipped it to millions of devices.

## What we will not take, and why

- **Any code under a licence that is not GPL-3.0-compatible.** None of the shortlist is in that
  position; if something else turns out to be, it gets described here, not copied.
- **Their build system.** GN, the ChromiumOS build tooling and their board overlays are a world of
  their own. We build with the distribution's own tools.
- **Anything that only makes sense inside Chrome.** Exo and ash are read for structure, not lifted.
- **Apple binaries, in any repository.** Unchanged rule, see [NOTICE.md](../NOTICE.md).

## What happens next

One issue per candidate we might actually use, each asking a single question and naming the
licence. Nothing is merged until the licence column above has been reviewed and the issue says what
we intend to do with the code: study, wrap, or take with attribution.
