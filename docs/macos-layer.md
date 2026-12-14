# The macOS layer

Two routes exist for running macOS software on Linux, and this document covers both, because the
honest answer to "can I run a macOS application on SakhrOS?" depends on which one you mean:

| Route | How it works | x86_64 today |
|---|---|---|
| **xnulinux** | loads XNU, the macOS kernel, as a module inside Linux | **no** - arm64 only |
| **Darling** | translates macOS APIs and loads Mach-O binaries on Linux | **partial** - runs, GUI support in development |

Status: **neither is a working layer on this project's target.** Nothing in this document has been
run by this project.

## Route 1: xnulinux

## What xnulinux is

xnulinux builds XNU - the open-source kernel of macOS - from Apple's published sources and loads
it as a kernel module (`xnu.ko`) inside an unmodified arm64 Linux kernel. A small GPL interface
module (`fki.ko`) lends the hosted XNU CPUs, memory, page faults, files, network and GPU. macOS
processes then run natively beside Linux processes, with no hypervisor in between.

It is not a virtual machine, not an emulator and not Darling: the macOS kernel really runs, on the
same CPUs, as a guest inside Linux.

Source: https://github.com/AFK-surf/xnulinux

## What it requires

From the upstream requirements and build sections:

- an **arm64** Linux host with PAC (`FEAT_PAuth`) and 4K pages;
- at least 16 GB of RAM, with about 8 GB reserved for the hosted kernel;
- a **Mac with Xcode** to produce parts of the build and the system disk;
- a **macOS 27 system disk** from an installation the user owns - no Apple binaries are in or
  distributed by the project;
- a kernel build with the carve-out configured for the machine's memory layout.

Tested upstream on an Apple Silicon Mac running an arm64 Linux VM, and on bare-metal NVIDIA DGX
Spark.

## Why it is unavailable on x86_64

Upstream supports arm64 only. On the question of x86_64, the maintainer's answer (2026-11-24) is
that there is no fundamental reason it could not work but it is not a priority; the tracking issue
is https://github.com/AFK-surf/xnulinux/issues/10.

Two third-party attempts are described in that thread. One has a fork and an `x86_64-port` branch
and reports "no working x86_64 kernel yet". The other reports, in a VM, XNU plus Apple's kexts
booting to idle with no userland, no display, input or GPU path, and no SMP. Neither is a desktop.

So: **no macOS application support on x86_64, and no plan in this repository that produces it.**
What this project will do is watch that issue and qualify the port if it ever lands.

## The display problem, which is the bigger one

xnulinux gives the Linux side a **framebuffer** for the hosted macOS display and a character
device for input. It does not give Linux one surface per macOS window.

For a unified desktop this is decisive. Our compositor can:

- show the whole macOS session inside one window;
- forward input to it;
- size and place that window.

It cannot:

- put a macOS window next to a Linux window as a peer;
- apply our window decorations, focus rules or workspaces per macOS window;
- mix macOS and Linux windows in one taskbar entry per application.

This limit exists on arm64 too. It is not caused by our choice of architecture, and no compositor
work on our side removes it. Fixing it means upstream exporting per-window surfaces, which is a
different and much larger project than "run XNU inside Linux".

## If the port ever lands, what qualification would mean

A checklist we would hold ourselves to before writing a single sentence of support into the
README:

1. It boots to a macOS desktop on hardware we own and can photograph.
2. It survives a session of ordinary use without a panic.
3. Input and display work without host-side tooling running by hand.
4. GPU: either the DRM bridge works, or we document CPU rendering and its cost.
5. The disk is made by the user, from their own Apple installation, following our instructions.
6. We can say what breaks, not just what works.

Until then, the honest sentence is the one in the README: not available.

## Route 2: Darling

Darling is a translation layer, closer in spirit to Wine than to xnulinux: a Mach-O binary loader
and a userspace server that implements Mach IPC, POSIX and Darwin syscalls on top of Linux, plus
reimplementations of Apple's frameworks. It runs macOS software directly when the CPU matches and
emulates older architectures otherwise.

Why it matters here: **it supports x86_64**, which xnulinux does not, so it is the only macOS
route on this project's target architecture today.

Why it is not a layer yet:

- its own project says many command-line tools work, Carbon and AppKit applications "may" run, and
  the macOS API surface is large enough that rough edges are expected
  (https://www.darlinghq.org/);
- the repository describes GUI application support as in active development, with an AppKit
  implementation and an initial Metal backend over Vulkan translation
  (https://github.com/darlinghq/darling).

What this project will do: install Darling on the base, run a documented set of macOS applications
against it, and publish which ones work and which do not, with the machine named. That report is
worth more than any claim in a README. Until it exists, Darling is described here as experimental
and incomplete, never as working macOS support.

## What we will not do

- Ship or link to Apple system images, kexts or kernel collections.
- Fork xnulinux to chase x86_64 ourselves. Two attempts already show what that costs; upstream
  owns that decision.
- Fork Darling or write our own API translation layer.
- Claim macOS support on a machine we have not run it on.
