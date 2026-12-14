# Limitations

Constraints this project cannot engineer around today. Each entry states the constraint, what it
means for a user, and where the fact comes from. If a constraint is removed upstream, this page is
the first thing that should change.

Sources are external projects and their documentation; they were read on 2026-12-14.

**A note on numbering.** Entries 1, 2, 3, 9 and 12 were removed on 2026-12-14 when the project owner
cut the macOS application layer from the project. The surviving entries keep their numbers so
references in the issue tracker still resolve, and entry 13 was added the same day for the Darwin
research track.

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

**Historical note:** this entry was written when the base was Alpine. The base moved to Debian on
2026-12-14 ([base-decision.md](base-decision.md)); the Debian packaging is in entry 14 and the
Waydroid package there is Debian's own.

**Can we work around it?** It no longer applies to the base we ship.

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

## 10. 32-bit x86 is a smaller target than 64-bit

**Constraint.** Waydroid images exist for x86 as well as x86_64, and Alpine packages Waydroid for
x86, but a 32-bit desktop has less memory and a narrower application set.

**What it means.** i686 is a secondary goal and nothing more: a 32-bit desktop has less memory and a
narrower application set. It is not the project's main target, which is modern x86_64 machines.

**Where it comes from.** The package listings above.

**Can we work around it?** Not the memory. The rest is a packaging question.

---

## 11. One visual language across three application sources is not achievable

**Constraint.** Android applications theme themselves through Android.

**What it means.** The shell can give every window the same frame, the same focus behaviour and the
same shortcuts. It cannot make an Android application look like a native one. Any claim of a fully
consistent look would be false.

**Where it comes from.** Consequence of entry 6 and of how Waydroid theming works. This entry exists
so nobody promises it later.

---

---

## 13. Darwin's licence does not mix with ours

**Constraint.** XNU and most of Darwin are under the Apple Public Source License 2.0. SakhrOS is
GPL-3.0. The two cannot be combined into one work.

**What it means.** A Darwin component cannot be linked into, or shipped as part of, our GPL-3.0 code.
It could only live at arm's length - a separate program, or a separate kernel module the kernel loads
at runtime - and whether that is acceptable is a legal question rather than an engineering one.

**Where it comes from.** APSL-2.0 as recorded by SPDX: https://spdx.org/licenses/APSL-2.0.html , and
the licence comparison showing FSF approval as a free-software licence alongside no GPL
compatibility: https://en.wikipedia.org/wiki/Apple_Public_Source_License . Apple's source releases:
https://opensource.apple.com/

**Can we work around it?** Partly. Apple's `libdispatch` is Apache-2.0 and GPL-3.0 compatible, so a
permissively licensed component is the only shape a Darwin contribution could take. For the kernel
itself the answer is a licence decision, and it gates the whole [Darwin research track](macos-layer.md).

---

## 14. Debian's kernel does not enable binder

**Constraint.** Debian 13's kernel configuration has `# CONFIG_ANDROID_BINDER_IPC is not set`, in the
main config and the cloud config alike.

**What it means.** Waydroid cannot start on a stock Debian kernel. The Android pillar needs a kernel
plan before it needs anything else: build the module from Debian's kernel source and ship it, or ship
our own kernel image with the option enabled. This is the opposite of the Alpine base, whose kernel
had binder built in, and it is the one place where the base move added work.

**Where it comes from.** `debian/config/config` and `debian/config/config.cloud` of linux 7.3.8-1:
https://sources.debian.org/src/linux/ . Waydroid's requirement:
https://wiki.archlinux.org/title/Waydroid and https://waydro.id/ .

**Can we work around it?** Yes, by shipping a driver. Step S2 in [roadmap.md](roadmap.md), issue #20.
