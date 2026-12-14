# Limitations

Constraints this project cannot engineer around today. Each entry states the constraint, what it
means for a user, and where the fact comes from. If a constraint is removed upstream, this page is
the first thing that should change.

Sources are external projects and their documentation; they were read on 2026-12-14.

---

## 1. No macOS applications on x86_64

**Constraint.** xnulinux runs XNU as a kernel module on an **arm64** Linux host only. There is no
x86_64 support in the upstream project.

**What it means.** On the architecture this project targets, the macOS layer does not exist. A
SakhrOS system on x86_64 is Linux + Android + our shell. No design work here changes that.

**Where it comes from.**
- Upstream requirements list an arm64 Linux host with PAC (`FEAT_PAuth`), 4K pages and at least
  16 GB of RAM: https://github.com/AFK-surf/xnulinux/blob/main/README.md
- Upstream maintainer on x86_64 (2026-11-24): no fundamental reason it could not work, but "not
  our top priority": https://github.com/AFK-surf/xnulinux/issues/10
- Two third-party x86_64 attempts are described in that same thread. One reports no working
  x86_64 kernel yet; the other reports XNU plus Apple's kexts reaching idle in a VM with no
  userland, display, input, GPU or SMP.

**Can we work around it?** No. It needs an upstream (or qualified third-party) x86_64 port. This
project will track that work and will not fork it.

---

## 2. The macOS layer needs a macOS disk the user makes on a Mac

**Constraint.** xnulinux ships no Apple binaries. The hosted system needs a macOS 27 system disk
produced by Apple's own installer, plus a Mac with Xcode for parts of the build.

**What it means.** Even on arm64, the macOS layer is not something a distribution can install for
a user. It is a procedure a user with Apple hardware and an Apple licence performs.

**Where it comes from.** The requirements and build sections of
https://github.com/AFK-surf/xnulinux/blob/main/README.md

**Can we work around it?** No, and we would not if we could: redistributing Apple's system image
is not something this project will do. See [NOTICE.md](../NOTICE.md).

---

## 3. macOS windows cannot be managed individually, on any architecture

**Constraint.** xnulinux gives Linux a **single framebuffer** for the hosted macOS display, with a
character device for input. It does not export one surface per macOS window.

**What it means.** "Unified window management across all three app sources" - the promise in the
original brief - is not achievable with xnulinux as it is built today. The compositor can show the
whole macOS session as one window; it cannot put a macOS window beside a Linux window as a peer,
cannot decorate it, cannot give it a workspace of its own.

**Where it comes from.** The device description in
https://github.com/AFK-surf/xnulinux/blob/main/README.md (display as a framebuffer Linux reads;
input through a character device) and the console/framebuffer tooling described in
https://github.com/AFK-surf/xnulinux/blob/main/docs/production.md

**Can we work around it?** Only upstream: per-window surfaces would need a Wayland-style export
from the hosted macOS. A compositor on our side cannot invent it.

---

## 4. Waydroid needs a Wayland session

**Constraint.** Waydroid presents Android as Wayland surfaces and requires a Wayland session
manager. Under X11 it runs only inside a nested Wayland compositor.

**What it means.** The desktop session must be Wayland for Android applications to be real
windows. A nested compositor is a fallback, not a design.

**Where it comes from.**
- https://wiki.archlinux.org/title/Waydroid ("Waydroid only works in a Wayland session manager";
  nested compositors such as cage are named as the X11 workaround)
- https://docs.waydro.id/usage/install-on-desktops

**Can we work around it?** Yes, by making the session Wayland. That is a decision about our own
shell, not a limit imposed by upstream.

---

## 5. Waydroid needs a binder driver in the kernel

**Constraint.** Android's IPC needs `binder`. Modern kernels provide a Rust-based binder module;
older or minimal kernels need the out-of-tree module.

**What it means.** A kernel without binder cannot run Android applications at all. This is a
distribution-kernel packaging question, and it is the first thing to verify on any base we choose.

**Where it comes from.** https://wiki.archlinux.org/title/Waydroid (binder module, `ibt=off` for
kernels 5.18+ with the out-of-tree module, and the other kernel options Waydroid needs: IPv6,
netfilter netlink, PSI, loop devices).

**Can we work around it?** Yes, by shipping a kernel (or module) that has it. Not yet verified on
our base; `scripts/check-host.sh` reports the state of the machine it runs on.

---

## 6. The init system question is smaller than the brief assumed, but not settled

**Constraint.** The original brief states that Waydroid requires systemd. Alpine does not use
systemd; it uses OpenRC.

**What it means.** As packaged, the conflict is much smaller than stated: Alpine's community
repository carries `waydroid`, `waydroid-openrc`, `waydroid-systemd`, `waydroid-nftrules` and
`waydroid-pyc` (1.6.3) for v3.25 x86_64 and edge x86. An OpenRC init script exists.

**Where it comes from.**
- https://pkgs.alpinelinux.org/packages?name=waydroid*&branch=v3.25&arch=x86_64
- https://pkgs.alpinelinux.org/packages?name=waydroid*&branch=edge&arch=x86

**Can we work around it?** Probably not even necessary. But "packaged for OpenRC" is not "verified
by us on OpenRC", and this project will not claim the second until a person has run it and
reported the result. Tracked as an issue.

---

## 7. Waydroid runs native-architecture code only

**Constraint.** Waydroid does not emulate another CPU architecture.

**What it means.** On x86_64, Android applications distributed only as ARM binaries do not run.
Popular applications with x86_64 builds do. This is a limit of the applications, not of our
distribution, and users will meet it.

**Where it comes from.** https://wiki.archlinux.org/title/Waydroid ("Waydroid doesn't emulate
foreign architectures, only runs native architecture code").

**Can we work around it?** Not within this project's scope. ARM translation layers exist but are
their own engineering and licensing problem; adopting one is not planned.

---

## 8. GPU support for Android applications is uneven

**Constraint.** Waydroid works best on Intel GPUs, works on AMD, and does not work on NVIDIA
without workarounds; software rendering is the universal fallback.

**What it means.** On the old and unusual hardware this project cares about, Android applications
may need software rendering, which is slow. The original brief's target machines are exactly the
ones most likely to need it.

**Where it comes from.**
- https://wiki.archlinux.org/title/Waydroid (GPU section)
- https://docs.waydro.id/faq/get-waydroid-to-work-through-a-vm (forcing software rendering through
  `waydroid.cfg`)

**Can we work around it?** Partly: detect the GPU, choose a rendering path, and tell the user the
truth about performance.

---

## 9. The GPU bridge for the macOS layer, where it exists, is young

**Constraint.** Metal inside the hosted macOS runs on metal2vulkan over Vulkan, reaching the Linux
GPU through a DRM bridge; without a supported bridge backend it falls back to CPU rendering.

**What it means.** Even on arm64, macOS applications may render on the CPU. Upstream reports the
bridge working on its tested hardware and lists remaining copies of buffers and IOSurfaces as open
work.

**Where it comes from.** The GPU sections of
https://github.com/AFK-surf/xnulinux/blob/main/README.md and
https://github.com/AFK-surf/xnulinux/blob/main/docs/production.md

**Can we work around it?** No. It is upstream work on upstream hardware.

---

## 10. 32-bit x86 is a smaller target than 64-bit

**Constraint.** Waydroid images exist for x86 as well as x86_64, and Alpine packages Waydroid for
x86, but a 32-bit desktop has less memory, no xnulinux ever, and a narrower application set.

**What it means.** i686 is a secondary goal for the Linux + Android + shell combination only. It
will not carry the macOS layer under any circumstances, and it is not the project's main target:
SakhrOS is aimed at modern machines.

**Where it comes from.** Package listings above; xnulinux's arm64-only requirement (entry 1).

**Can we work around it?** Not the architecture of xnulinux. The rest is a packaging question.

---

## 11. One visual language across three application sources is not achievable

**Constraint.** Android applications theme themselves through Android; macOS applications theme
themselves through macOS.

**What it means.** The shell can give every window the same frame, the same focus behaviour and
the same shortcuts. It cannot make an Android or macOS application look like a native one. Any
claim of a fully consistent look across all sources would be false.

**Where it comes from.** Consequence of entries 3 and 6, and of how Waydroid and macOS theming
work. No source claims otherwise; this entry exists so nobody promises it later.

---

## 12. On x86_64 the only macOS route today is Darling, and it is incomplete

**Constraint.** Darling translates macOS APIs on Linux and does support x86_64, but its own
project describes GUI application support as in active development: many command-line tools work,
Carbon and AppKit applications "may" run, and rough edges are expected.

**What it means.** On this project's target architecture there is no working macOS application
layer today - not through xnulinux (arm64 only) and not, yet, through Darling. A user who needs a
macOS application on SakhrOS/x86_64 is out of luck, and the README says so instead of implying
otherwise.

**Where it comes from.**
- https://www.darlinghq.org/ - "many Carbon or AppKit-based applications may now run ... The macOS
  API surface is very large, so expect rough edges."
- https://github.com/darlinghq/darling - "many CLI tools already functional. GUI application
  support is in active development."

**Can we work around it?** Not by writing a translation layer ourselves; that is a decade of work
by a dedicated team. The plan is to test Darling honestly, publish what it actually runs, and
describe it as an experimental, incomplete path - never as a macOS layer that works.
