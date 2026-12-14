# Roadmap

Phases with exit criteria. A phase is done when its exit criteria are met **and** someone other
than its author has repeated the result. Status is one of: done, in progress, planned, blocked.

The acceptance test for the whole project, in the owner's words: easy for an ordinary user, and a
good-looking interface. Every milestone below is judged against those two, not against how
interesting the engineering was. Weak machines were dropped from the brief by the owner: this
project targets modern x86_64 machines, and the sister project AntarLinuxOS is the one for old
hardware.

---

## Phase 0 - Foundation (done, except hardware verification)

| # | Deliverable | Status |
|---|---|---|
| 0.1 | Repository, licence, contributing guide | done |
| 0.2 | Architecture document with diagrams | done |
| 0.3 | Limitations register, each entry with its source | done |
| 0.4 | Read-only host check script | done |
| 0.5 | Target decided: modern x86_64, one edition, no weak-hardware compromise | done |
| 0.6 | Issues opened for every phase and every constraint | done |

**Exit criteria:** a reader can tell what this project is, what it is not, and why, without
asking anyone.

## Phase 1 - Linux + Android on one machine

| # | Deliverable | Status |
|---|---|---|
| 1.1 | A base image that boots on real x86_64 hardware | planned |
| 1.2 | Verify the kernel provides binder (or build a module that does) | planned - **first thing to test** |
| 1.3 | A Wayland session on the base, with our shell as the session | planned |
| 1.4 | `waydroid init` completes on the base, from our instructions | planned |
| 1.5 | One Android application opens in multi-window mode as a normal window | planned |
| 1.6 | Measure the real memory cost of the Android layer, and replace the 4 GB planning floor with the number | planned |
| 1.7 | Test Darling on the base and publish exactly which macOS applications run and which do not | planned |

**Exit criteria:** a person who has never seen the project installs it, opens an Android
application as a window, and reports how much memory it used.

**Blocked by:** hardware. This project has no test machine of its own yet. Until it does, 1.2 and
1.4 stay unverified, and the docs say so.

## Phase 2 - The macOS layer

| # | Deliverable | Status |
|---|---|---|
| 2.1 | Document the xnulinux procedure honestly, including the Mac and the macOS disk it needs | done (docs) |
| 2.2 | Qualify xnulinux on arm64 hardware we own | **blocked** - needs arm64 hardware with PAC and 16 GB RAM, plus a Mac |
| 2.3 | Track the x86_64 port upstream; qualify it if it lands | blocked on upstream |
| 2.4 | Decide what a macOS application means in a desktop where it is one framebuffer, not a window | planned - design question, not a coding question |

**Exit criteria:** we can state, with evidence from our own machine, exactly what a macOS
application can and cannot do on SakhrOS - or we state that the layer is unavailable on our target
and stop.

**Note:** on x86_64 this phase has no working path today - xnulinux is arm64-only and Darling's
GUI support is in development. It is kept in the roadmap because the project was asked for it and
because upstream may change. It is not a promise.

## Phase 3 - The unified shell

| # | Deliverable | Status |
|---|---|---|
| 3.1 | Compositor on wlroots foundations, managing native and XWayland surfaces | planned |
| 3.2 | Waydroid multi-window surfaces treated as first-class windows | planned |
| 3.3 | Unified launcher: native and Android applications in one index | planned |
| 3.4 | One shortcut map, one focus policy, one decoration policy | planned |
| 3.5 | Arabic-first look, switchable animation, no effect that costs a frame | planned |
| 3.6 | Measure idle memory and hold it to a published budget, so "runs well" is a number | planned |

**Exit criteria:** the owner's conditions, met on a modern machine: an ordinary user completes a
first task without a terminal, the interface looks finished, and idle memory stays inside the
published budget.

## Phase 4 - Packaging and one install

| # | Deliverable | Status |
|---|---|---|
| 4.1 | One image per edition, built reproducibly | planned |
| 4.2 | Installer that prepares the Android container with no manual step | planned |
| 4.3 | First-run that needs no terminal | planned |
| 4.4 | Test checklist on real hardware, including an old machine and a machine with no GPU acceleration | planned |

**Exit criteria:** install from one image, on a machine that has never seen Linux, with no
terminal, and the desktop is usable in under fifteen minutes.

---

## What would make us stop

Honesty includes a stopping condition. If binder on our base cannot be made to work without
forking the kernel, or if a Wayland session cannot be made fast enough to be worth using, then the
Android layer is not deliverable and the honest outcome is a Linux desktop with our shell and no
Android. That is a decision for the owner, not a failure to hide.
