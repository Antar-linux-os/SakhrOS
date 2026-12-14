# Architecture

This document describes what SakhrOS is made of, what each part owns, and where the seams are.
It describes the **intended** system. Nothing here is running yet; the status of each piece is in
[docs/roadmap.md](roadmap.md), and the constraints are in [docs/limitations.md](limitations.md).

## 0. The target machine, and what it decides

SakhrOS targets **modern x86_64 machines**, with i686 as a secondary goal and ARM64 out of scope.
It is not aimed at old or weak hardware: it runs a second userspace beside the desktop, and that
costs memory. The sister project AntarLinuxOS is the one for weak machines.

This single decision removes a question that would otherwise run through every section below.
There is no light edition without Android, no per-edition split of Layer 2, and no attempt to fit
an Android system into a machine that idles in the hundreds of megabytes.

One number stays honest rather than measured: Android needs a complete Android userspace - zygote,
system_server, SurfaceFlinger and the application runtime - inside its container, so the project
plans on a **4 GB floor** for a usable Home-class system. No upstream minimum RAM figure for
Waydroid is published, so that figure is a planning floor until someone measures it, and it is
labelled as such wherever it appears.

## 1. The three layers

```mermaid
flowchart TB
    subgraph L3["Layer 3 - Desktop (this project)"]
        C["Wayland compositor<br/>window management, focus, workspaces"]
        S["Shell<br/>launcher, panel, file manager, settings, theming"]
    end

    subgraph L2["Layer 2 - Application compatibility"]
        N["Native Linux apps<br/>ELF, Wayland or X11"]
        A["Android apps<br/>Waydroid: LXC container<br/>sharing the Linux kernel"]
        M["macOS apps<br/>xnulinux: xnu.ko inside Linux<br/>arm64 only, not on our target"]
    end

    subgraph L1["Layer 1 - Hardware"]
        K["Linux kernel<br/>CPU, memory, storage, network, GPU, drivers"]
    end

    H["Hardware: x86_64 primary, i686 secondary"]

    H --> K
    K --> N
    K --> A
    K --> M
    N --> C
    A --> C
    M -. "single framebuffer, not per-window surfaces" .-> C
    C --> S
```

Three properties matter more than the boxes:

1. **One kernel.** Only Linux. Android shares it through LXC; XNU, when it exists at all, is a
   module *inside* Linux and borrows its memory, timers, files, network and GPU. There is no
   second kernel, no hypervisor and no kernel merge.
2. **Each layer keeps its own packaging.** Waydroid is used as Waydroid ships it. xnulinux is used
   as xnulinux ships it. This project writes the composition and the desktop, not the
   compatibility engines.
3. **The shell is the only thing that must be ours.** It is the part no upstream project provides:
   one window model, one launcher, one file manager, one theme, one install.

## 2. Runtime view

```mermaid
flowchart LR
    subgraph user["User session"]
        comp["SakhrOS compositor (Wayland)"]
        native["Native app<br/>(Wayland client)"]
        x11["Native app<br/>(X11 via XWayland)"]
        wd["Waydroid session"]
        andw["Android window<br/>(Wayland toplevel, multi-window mode)"]
    end

    subgraph kernel["Linux kernel"]
        drm["DRM/KMS"]
        binder["binder driver"]
        lxc["namespaces + cgroups (LXC)"]
    end

    comp --> drm
    native --> comp
    x11 --> comp
    andw --> comp
    wd --> andw
    wd --> binder
    wd --> lxc
```

Two independent lifetimes: the compositor owns the screen and the session; Waydroid runs a
container and a session of its own that the compositor sees as one more client. If the Android
session dies, the desktop survives, which is the behaviour we want on a machine that must keep
working.

## 3. Layer 1 - the Linux kernel

The distribution kernel owns everything: drivers, the GPU through DRM/KMS, storage, network, and
the kernel facilities the other layers need (namespaces, cgroups, binder for Android, PSI for
memory pressure, loop devices for Waydroid's images).

Consequences that shape the rest of the design:

- **Waydroid needs kernel features that a stock desktop kernel may not enable** (binder, PSI,
  netfilter netlink, loop, IPv6). Whether the distribution kernel has them is a packaging
  decision, and it is checked, not assumed - see `scripts/check-host.sh`.
- **The macOS layer, where it exists, is a kernel module**, so it can only run where its host
  assumptions hold (arm64, PAC, 4K pages). Kernel-level constraints cannot be papered over by
  userspace.

## 4. Layer 2 - the compatibility layers

### 4.1 Native applications

Ordinary distribution packages: Wayland clients where upstream supports it, X11 clients through
XWayland where it does not. Nothing special is required from the shell beyond supporting both.

### 4.2 Android applications (Waydroid)

Waydroid boots a full Android system in an **LXC container**, sharing the running Linux kernel. It
is not a virtual machine: there is no second kernel, no emulation of the CPU, and no separate
memory space for a guest OS. What it needs from the host:

- a **Wayland session** - Waydroid presents Android as Wayland surfaces;
- a **binder** driver in the kernel;
- support facilities: loop devices, PSI, netfilter netlink, IPv6;
- a GPU path it supports, or software rendering.

In **multi-window mode** Waydroid exports each Android window as its own Wayland toplevel, which
is what makes Android applications first-class citizens of our compositor. That is the mechanism
the whole Layer 3 design rests on. Full detail: [android-layer.md](android-layer.md).

### 4.3 macOS applications (xnulinux)

xnulinux builds XNU from Apple's published sources and loads it as `xnu.ko` inside an unmodified
arm64 Linux kernel, with a small GPL interface module (`fki.ko`) lending it CPUs, memory, faults,
files, network and GPU. macOS processes then run natively beside Linux processes.

What it does **not** provide, today, on our target:

- any x86_64 support (upstream: no fundamental blocker, not a priority; two third-party attempts,
  neither at a desktop);
- per-window surfaces - the hosted macOS display is a **single framebuffer** that Linux reads, so
  the compositor sees one picture, not macOS windows;
- anything that works without a macOS 27 system disk the user made on a Mac.

Full detail: [macos-layer.md](macos-layer.md).

## 5. Layer 3 - the desktop

### 5.1 The window model

```mermaid
flowchart TB
    subgraph sources["Surface sources"]
        s1["Wayland clients<br/>native apps, shell components"]
        s2["XWayland<br/>legacy X11 apps"]
        s3["Waydroid multi-window<br/>one toplevel per Android window"]
        s4["macOS framebuffer<br/>(arm64 + xnulinux only)<br/>one surface for the whole macOS session"]
    end
    s1 --> wm["Compositor: surface -> window<br/>focus, stacking, workspaces, decoration"]
    s2 --> wm
    s3 --> wm
    s4 --> wm
    wm --> out["Outputs: DRM/KMS"]
    wm --> launcher["Unified launcher index"]
```

The compositor is the single authority over windows. Each surface source is adapted at the
boundary:

| Source | Adaptation | Result |
|---|---|---|
| Wayland client | none | full window management |
| XWayland | X11 window -> Wayland surface | full window management |
| Waydroid (multi-window) | Android window -> Wayland toplevel | full window management |
| macOS framebuffer | one surface | **one window containing the whole macOS session** |

This table is the honest core of the project. Two of three application sources can be unified
completely. The third cannot, on any architecture, with xnulinux as it is built today.

### 5.2 Launcher, files, theming

- **Launcher**: one index built from freedesktop `.desktop` entries (native) and from Waydroid's
  installed-application list (Android). Both open the same way: ask the compositor for a window.
- **File manager**: a native application. It sees the Linux filesystem. It does not see inside the
  Android container; that is an Android concern, and we will not pretend a single tree exists.
- **Theming**: our own applications and the shell are fully themeable. Waydroid applications follow
  Android theming, which we can influence only through Android-side settings. macOS applications
  (where the layer exists at all) follow macOS. **One visual language across all three is not
  achievable**; a consistent *frame* around each is.
- **Focus and shortcuts**: owned by the compositor, so they are identical regardless of where a
  window came from.

### 5.3 Reference projects

We study rather than fork: Sway (wlroots compositor structure, protocol coverage), Wawona (a
Wayland compositor for macOS - the mirror image of our problem), Waydroid's multi-window mode
(the Android-to-Wayland boundary), and our own Sakhr shell for the panel, menu and settings work
already done for AntarLinuxOS.

## 6. The seam that decides the project: init and session

Waydroid needs a Wayland session; our base is Alpine with OpenRC. Two questions follow, and both
are answered in [android-layer.md](android-layer.md):

1. Does Waydroid work under OpenRC? Alpine packages `waydroid-openrc`, so the answer is probably
   yes - but "packaged" is not "verified by us", and the project will not claim the second until
   someone runs it.
2. Does our shell run on Wayland, or on X11 with a nested compositor for Waydroid? The shell's
   window model in section 5.1 assumes Wayland. If the session stays X11, Android applications
   end up inside a nested Wayland box, which is a visibly worse desktop. This is the central
   engineering decision of the project and it is recorded as such.

## 7. Prior art, and what is actually ours

Almost nothing here is invention, and the docs should not imply otherwise:

| Problem | Solved before by | What we do with it |
|---|---|---|
| Android on Linux, sharing the kernel | **Waydroid** (https://waydro.id/) | integrate, do not fork |
| Android windows as normal desktop windows | **Waydroid multi-window mode** (Android window -> Wayland toplevel) | rely on it; it is the reason the design works |
| Managing foreign surfaces in one compositor | **Sway/wlroots**; **XWayland** for X11 | build the shell on wlroots-family foundations |
| A Wayland compositor on macOS | **Wawona** | study it as the mirror image |
| Running macOS userspace on Linux by loading XNU | **xnulinux** (https://github.com/AFK-surf/xnulinux/) | integrate where it exists; arm64 only |
| Running macOS software on Linux by translating APIs | **Darling** (https://www.darlinghq.org/) | the only macOS route on x86 today, and incomplete |
| Linux + Android in a container + a vendor's own shell, at scale | **ChromeOS** ARC/ARC++ (https://lwn.net/Articles/701964/) | proof that layers 1 and 2 compose; also a design warning: Google later moved Android to a VM (ARCVM) |

The combination of all three application sources behind one shell is uncommon rather than new, and
one part of it is well trodden: ChromeOS has shipped Linux plus Android-in-a-container plus its own
shell for years. What is genuinely rare is the desktop we are putting on top - Arabic-first,
designed right-to-left, for an ordinary user rather than a developer. What is genuinely undone is
macOS on Linux, and on x86_64 this project does not do it at all.

## 8. What is deliberately out of scope

- Writing or merging kernels.
- Forking xnulinux or Waydroid. If upstream needs a fix, we send it upstream.
- ARM translation for Android applications on x86_64.
- Claiming macOS support on any architecture this project does not itself test.
