# Darwin research track

**Status: research only. It is not in v0.1's definition of done, has no dates and promises nothing.**
The file keeps its old name so links and history resolve; what is inside is now the Darwin track,
not the macOS layer.

## The boundary, stated first

| In scope: Darwin | Out of scope: macOS |
|---|---|
| XNU: the kernel - Mach, BSD, IOKit | Aqua, Cocoa, the macOS desktop |
| The BSD userland and the system services Apple publishes as open source | macOS applications |
| What of that can be built for x86_64 | Running a macOS application window in our desktop |
| What of that could be shipped beside SakhrOS, or borrowed as code | The "unified window model across three systems" idea |

The out column is the closed part, and it stays closed: those pieces are either proprietary or would
require reimplementing an enormous API surface. Nothing in this document promises a macOS
application running on SakhrOS.

The in column is a real question with a real answer somewhere: Darwin is open source, and nobody in
this project has yet checked what of it builds on x86_64 today.

## What Darwin is

Darwin is the open-source core of macOS: the XNU kernel (Mach + BSD + IOKit) plus the userland and
system services Apple publishes. Apple releases the source at https://opensource.apple.com/, and the
kernel is under the Apple Public Source License 2.0.

The community project that takes this furthest is **PureDarwin**, which builds Darwin from Apple's
open source into something closer to a usable system:
https://github.com/PureDarwin/PureDarwin

## Why it is worth a research track at all

Three honest reasons, in order of weight:

1. **It is the only remaining open second kernel.** Everything else in the compatibility world is
   either a translation layer or a virtual machine. If a BSD-derived kernel could be built and run on
   x86_64, that is a capability no other distribution on our target has.
2. **Some of it may be borrowable as code**, where the licence allows and where the piece is better
   than what we have. That is a component question, not a kernel question.
3. **It answers a question the owner asked.** He wants Darwin in the project; the responsible form of
   that wish is a bounded investigation with a written answer, not a promise in a release.

## What is known, and by whom

| Claim | Whose | Confidence |
|---|---|---|
| XNU's source still contains the x86_64 machine layer and a `MASTER.x86_64` configuration | A third-party contributor in the xnulinux issue tracker, describing `xnu-12377.121.6`: https://github.com/AFK-surf/xnulinux/issues/10 | **Reported, not verified by us.** It is the single most useful lead in this track |
| Darwin can be built from Apple's sources into a usable system | The PureDarwin project, which does exactly that | Their claim, visible in their repository; we have not built it |
| XNU is APSL-2.0 | Apple's licence, as recorded by SPDX: https://spdx.org/licenses/APSL-2.0.html | Verified |
| APSL-2.0 is a free-software licence but **not GPL-compatible** | FSF approves it as a free-software licence; the compatibility table is unambiguous: https://en.wikipedia.org/wiki/Apple_Public_Source_License | Verified, and it is the constraint that shapes everything below |

## The licensing constraint, which comes before any engineering

SakhrOS is GPL-3.0. XNU and most of Darwin are APSL-2.0. **Those two cannot be combined into one
work.** A Darwin component therefore cannot be linked into, or shipped as part of, GPL-3.0 SakhrOS
code. It could only live at arm's length - a separate program, or a separate kernel module loaded by
the kernel at runtime - and whether even that is acceptable is a legal question, not an engineering
one, and not ours to settle by assertion.

So the research track has a gate before it has a plan: **if the answer to "can this ship beside us"
is no, the track ends there** and the value reduces to what we can learn or borrow from
permissively-licensed pieces.

Worth noting, because it is the one part that would be unproblematic: Apple's `libdispatch` is
Apache-2.0, which is GPL-3.0 compatible. If the track produces anything usable as code, that is the
shape it will take - a permissively licensed component, not a kernel.

## What the research would answer, in order

1. Does XNU build for x86_64 from Apple's published sources today, with a modern toolchain? What
   breaks?
2. If it builds, does it boot anywhere? On what hardware or virtual machine?
3. What parts of the Darwin userland build without macOS-only dependencies?
4. Which of those parts are permissively licensed enough to use, and which are APSL-2.0 and therefore
   only studyable?
5. Is there anything left worth doing after 1-4 that is not a decade of work?

A research track that stops after question 1 with a clear "no" has done its job.

## What this track will not do

- Promise a macOS application layer, a date, or a release. None of those exist.
- Reimplement Aqua or Cocoa.
- Ship or link to Apple binaries. There are none in this project and there will not be.
- Let the research affect v0.1. The v0.1 ISO ships whether this track answers yes or no.

## Prior art worth reading before starting

- **PureDarwin** - https://github.com/PureDarwin/PureDarwin - the closest thing to what question 1
  asks, already attempted by a community over more than a decade.
- **xnulinux** - https://github.com/AFK-surf/xnulinux - loads XNU as a module inside an arm64 Linux
  kernel. It is not our target architecture and not our plan, but its notes on what XNU needs from a
  host are the most useful public writing on the subject.
- **Apple's source releases** - https://opensource.apple.com/ - the actual material.
