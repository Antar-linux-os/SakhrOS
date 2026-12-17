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

## 14. Debian's kernel ships binder, but not binderfs

**Constraint.** Debian 13's amd64 kernel has `CONFIG_ANDROID_BINDER_IPC=m` and ships
`binder_linux.ko`, so `modprobe binder_linux` gives a `/dev/binder`. It has
`# CONFIG_ANDROID_BINDERFS is not set`, so it cannot mount `/dev/binderfs` and cannot provide the
several binder devices Waydroid's multi-instance support wants.

**Correction.** This section used to say Debian's kernel had no binder at all. That came from reading
`debian/config/config` and `debian/config/config.cloud`, which both disable it; the amd64 flavour file
`debian/config/amd64/config` enables it as a module, and that is the one `linux-image-amd64` is built
from. The wrong version stood in this file and in issue #20 for part of a day, and it is left visible
here so the same mistake is not repeated: check the flavour's own config, not the shared one.

**What it means.** Waydroid's kernel prerequisite is met on stock Debian for the single-device case.
The devices Waydroid's multi-instance setup wants need binderfs, so our own module, built with
`WITH_BINDERFS=1`, is the default and Debian's shipped module is the fallback.

**Where it comes from.** `debian/config/amd64/config`, `debian/config/config` and
`debian/config/config.cloud` of linux 6.12.117-1 and 6.12.121-1:
https://sources.debian.org/src/linux/ . The shipped module and its config: CI job `binder-stock`. The
load: CI job `binder-load-stock`. Waydroid's requirement: https://wiki.archlinux.org/title/Waydroid and
https://waydro.id/ .

**Can we work around it?** Yes, and we do: our module with binderfs is the default, Debian's module the
fallback. Step S2 in [roadmap.md](roadmap.md), issue #20.

---

## 15. Waydroid needs a CPU with SSSE3

**Constraint.** Waydroid checks the CPU before it does anything else and refuses to start without SSSE3:
`ERROR: x86/x86_64 CPU must support SSSE3!`. On x86_64 that rules out roughly pre-2007 Core 2 parts and
the Pentium 4 era.

**What it means.** The Android pillar has a hardware floor that the Linux and Windows pillars do not.
An old machine can still run Linux applications, Windows applications through Wine, and the desktop; it
cannot run Android applications, and no amount of packaging changes that. The product has to say this in
plain Arabic at first run rather than letting Waydroid fail with an English error nobody reads.

**Where it comes from.** Measured in CI: the guest's `waydroid init` refused with that message until the
emulated CPU was given SSSE3 (`-cpu max`), run 49382558028. Waydroid's own check is in its `tools.py`.

**Can we work around it?** No, not for Android applications. The floor is real. What we can do is detect
it first: `scripts/preflight.sh` reports `CPU_SSSE3=no` and the Android gate fails with that reason, and
the first-run message is written for a person, in Arabic. Issues #23 and #24.

---

## 16. The installer's log button reads "Toggle log" in English

**Constraint.** The execution page's log button is created with the literal string `"Toggle log"` and no
`tr()` call, so no translation catalogue is consulted and no `.qm` can change it.

**What it means.** One English label in an otherwise Arabic installer, beside the progress bar. It is a
known wart, not a bug we can fix from our side.

**Where it comes from.** Calamares v3.3.14, `src/libcalamaresui/viewpages/ExecutionViewStep.cpp` line 104:
`toolBar->addAction( icon, "Toggle log" )`. Our own Arabic catalogue cannot reach a string that never
entered a catalogue; the overlay that covers the rest of the flow is `scripts/installer/ar-flow.ts`.

**Can we work around it?** We do now. The ISO workflow builds Calamares 3.2.61 in a chroot and applies our
own patches, and `0004-toggle-log-from-the-catalogue` replaces that literal with a `tr()` call, so the label
is ours to fix after all. The image built at 05:29 on 2026-12-17 predates that patch (06:26), which is why
its button still reads English; the claim that it must stay English was measured on an image that could not
have carried the fix. The verification is the walk on a build that contains it.

---

## 17. The install path runs binaries that must be present by name, and rsync was not

**Constraint.** `unpackfs` does not copy the squashfs itself: it runs `unsquashfs` to unpack, then `rsync` to
copy the tree onto the target. A live image without `rsync` therefore gets as far as writing the partition
table and then stops, with `rsync failed with error code 127` (127 is "command not found", not a copy error).

**What it means.** An install can fail for a reason that has nothing to do with disks, and the message names
a tool the user never chose. It also means the home edition has been installing by luck: `rsync` reached that
image through some other package's dependency closure, not because any list asked for it.

**Where it comes from.** Measured on 2026-12-16 in the light edition's live session: `which rsync` printed
nothing while `/usr/bin/unsquashfs` was present; installing `rsync` and repeating the same walk let the copy
proceed. Fixed in `d8536ea` by listing `rsync` in both `iso/packages.list` and `iso/packages-light.list`,
next to the other binaries this path calls (`squashfs-tools`, `grub2-common`, `dosfstools`, `mtools`,
`cracklib-runtime`, `user-setup`), each of which was found the same way: by walking the install and watching
what it could not find.

**Can we work around it?** No, and it should not need one. The rule this leaves behind is that every binary
the install path invokes is listed by name in both editions, checked by invoking it in a live session, never
by assuming a dependency brings it.

---

## 18. Antar's live image stops at a text login

**Constraint.** The published Antar ISO boots to `antar login:` on tty1 and waits for a password. root's
password is empty, so pressing Enter gets in, but nothing on the page and nothing on the screen says so.

**What it means.** A live image that stops at a prompt nobody was told about is one most visitors never get
past: the desktop exists, and they never see it. This is the Antar line, not Sakhr's, and it is written here
because this is where the measurements live.

**Where it comes from.** Measured on 2026-12-17 in QEMU: `antarlinuxos-3.25-x86.iso` (32-bit, the published
build-29 image, 1,940,455,424 bytes) at 768 MB, one core. The kernel and squashfs come up, `antar login:`
appears on tty1, `root` with an empty password logs in, and LXQt reaches its desktop about three minutes
later. The frame is the one on the Antar page.

**Can we work around it?** For the next build of that edition: autologin into the live session, or at the
very least print the credentials beside the download. Not touched for this release.

---

## 19. Antar's desktop needs a plain VGA device under emulation

**Constraint.** With `-device virtio-vga` the guest boots, logs in, and never draws a desktop: the screen
stays at the 720x400 text mode and goes black once X starts. The same ISO with `-vga std` reaches LXQt.

**What it means.** This is a property of the emulated display device and the driver it needs, not of the
image. Anyone who boots it on a virtio-gpu machine and sees black should change the device before concluding
the ISO is broken.

**Where it comes from.** Measured on 2026-12-17 on the same image and the same 768 MB guest, twice, changing
only the display device.

**Can we work around it?** Use `-vga std` for captures, and say which device a frame came from.

---

## 20. An instance in settings.conf must name its config, or the module runs with nothing

**Constraint.** Calamares resolves a module's configuration file from the module name by default
(`<module>.conf`, `Settings.cpp:76`); the instance part of `module@instance` only becomes a file name when the
sequence entry carries a `config:` key (`Settings.cpp:93-96`). A bare string entry such as
`- shellprocess@sakhros-keyboard` therefore loads `shellprocess.conf`, which in our image does not exist, and the
module starts with an empty configuration.

**What it means.** The step runs, does nothing, and reports success. Nothing in the install log, the install
page or the finished system says a word about it. Measured on the light image of 2026-12-17 (build 851a253): the
installed `/etc/default/keyboard` was `XKBLAYOUT="ara"` with no `us` and no switch key, while the script that was
supposed to fix it sat in the target, correct and unused, and its config file `shellprocess@sakhros-keyboard.conf`
was in the image under a name nothing ever asks for. The file's mtime was the keyboard module's own write, minutes
before the end of the exec phase, which is what proved the step never wrote.

**Where it comes from.** The entry was written as a plain list item because it reads like one. A config that is
silently empty is the same defect family as a check that measures nothing: the run says OK and the artefact is
missing.

**Can we work around it?** Not by remembering the syntax. The rule this leaves behind is that a step which must
change the target belongs in the module that already writes that file, so there is no second step to be skipped,
no config name to get wrong and no ordering to be on the wrong side of. Where a shellprocess step is genuinely
needed, it is written as a map with its `config:` key and the build asserts the module's effect on a sample file,
not the presence of the entry.

## 21. Calamares never loads a Qt translation, so every Qt-owned string stays in the source language

**What a person sees.** The keyboard page's two lists are the page where a beginner chooses their layout, and on
the Arabic installer they read Albanian, Amharic, Arabic, Armenian, Azerbaijani, with "A user-defined custom
Layout" at the top of the variant list and one Arabic row, الفرنسية, among them. Measured on the light image of
2026-12-17 (build fd1431d), frame w377kbd8.png.

**Where it comes from.** Those names are not Calamares' strings. They come from Qt's own `kb_layouts` catalogue,
which lives in `qtbase_<lang>.qm`. Calamares 3.2.61 installs exactly three translators, in
`src/libcalamares/utils/Retranslator.cpp`: `calamares_<locale>`, `tz_<locale>` and the branding catalogue, and
`CalamaresApplication::init` calls `CalamaresUtils::installTranslator()` and nothing else. No Qt translator is
installed anywhere in the program, so every string Qt owns is drawn in the source language by construction.

**It is not a missing package.** The image carries `/usr/share/qt5/translations/qtbase_ar.qm` (from
`qttranslations5-l10n`), and `qt_ar.qm` beside it, so the catalogue is present and nothing reads it. Checking the
package list would have said "installed" and closed the question.

**The rule this leaves behind.** When a string on a page is in the wrong language, find which catalogue owns it
before changing anything. Calamares' catalogue covers Calamares' own strings; anything Qt draws, the layout names
and the file dialogs included, needs the Qt catalogue installed at startup, and a fix that adds strings to our
`.ts` for a Qt-owned label cannot work because that label is never looked up in our catalogue.

**What fixes it.** A patch that installs `qtbase_<locale>` (falling back to the two-letter language name) from
`QLibraryInfo::TranslationsPath` at startup, beside the existing `installTranslator()` call. That patch is 0012 in
the light build of 2026-12-17, and it works: the same page now reads الفرنسية where the earlier build read French,
which is the proof that a Qt catalogue is loaded and consulted.

**What it does not fix, and why the page still shows English names.** The layout and variant lists are not Qt's
strings either. They are the `<description>` text in `/usr/share/X11/xkb/rules/evdev.xml`: 984 descriptions, no
Arabic characters in the file. No catalogue owns them, so no translator can reach them, and adding strings to our
own `.ts` would change nothing for the same reason it changed nothing before. Making them Arabic means generating
the whole list with a reviewed glossary for the technical qualifiers (QWERTY, AZERTY, Buckwalter, phonetic,
legacy, extended ...), which is its own piece of work, tracked as
[issue 31](https://github.com/Antar-linux-os/SakhrOS/issues/31). Until then the page says what is true: the
installer is Arabic, and the keyboard page's layout names come from XKB and are English.

## 23. The network notification is still English, and neither the catalogue nor the locale is the reason

**What a person sees.** On first login the tray shows "You are now connected to ..." in English on an otherwise
Arabic desktop. Frames w402kbd9.png and w405nmapplet2.png, light image of 2026-12-17.

**What is ruled out.** The compiled catalogue in the image carries the Arabic for that exact string: reading
`/usr/share/locale/ar/LC_MESSAGES/nm-applet.mo` out of the squashfs returns `تم الاتصال بـ "%s".` for
`You are now connected to "%s".` And the applet's own environment, read from `/proc/<pid>/environ` on the running
guest, carries `LANG=ar_EG.UTF-8` and `LC_ALL=ar_EG.UTF-8`. The locale is right and the catalogue is right, and
the applet still draws English.

**What is left.** The applet asks for a domain or a locale other than the one the session sets, or it resolves the
catalogue before the session locale is in place. Not diagnosed. The next step is `strace -e openat` on the running
applet, on a boot where the notification can be caught, to see which `.mo` path it actually opens.

**Also unexplained.** The notification appears on the first XFCE login although `nm-applet.desktop` carries
`X-GNOME-Autostart-enabled=false` in the image, so something else starts the applet. Worth knowing before anyone
edits the autostart entry and calls the question closed.

**It does not hold the release.** One string in a tray popup, and the page claims nothing about the tray. The page
says the installer is Arabic; it does not say the desktop is.

## 24. A checkpointed install is not a measurement of the installer

**What happened.** Two walks of the light image reported the install stopping at 67% with no process running. Both
were on a virtual machine that had been checkpointed and restored mid-install. On a fresh boot with no checkpoint,
the same image walks the whole summary page, starts the install, and rsync unpacks onto the target disk with the
image file growing for the whole run.

**The rule.** A harness that pauses and resumes a guest can stop the guest's work without saying so. Any install
result taken from a resumed machine is a harness result until a clean, uninterrupted run agrees with it. Frame
w406stuck.png is the "stalled" state that a fresh run does not reproduce.

## 25. A retry loop that retries the same failing item first cannot make progress, even when the service is healthy

**What happened.** Uploading the 736 MiB light ISO to archive.org by multipart failed for an hour and a half, and the
failure looked like an outage: parts timing out at forty seconds, then 503s, then whole windows with nothing
accepted. A single part uploaded by hand in the same minute took 2.6 seconds. The loop was the problem, not the
service. It walked the pending parts in order and stopped to retry the two or three that kept failing, so it spent
every window on the same few and never reached the other sixty. Uploading each pending part once, setting failures
aside, and retrying them at the end moved 25 of 74 parts to 74 in about five minutes.

**The rule.** When a batch fails, a retry-first loop can hide a healthy service behind a stubborn minority. Take one
pass over everything pending, collect the failures, and retry them after, so a single bad item cannot consume the
whole window. And before concluding that a service is down, prove it with one manual request in the same minute the
batch is failing: that one part upload is what separated "archive.org is refusing us" from "our loop is stuck", and
without it the next hour would have gone into waiting for a recovery that was not needed.

**The shape it shares with the catalogues.** This is the same failure as the keyboard page: the work was not
impossible, it was being attempted in an order and a layer that could not succeed, and the first reading of the
evidence ("the service is down", "the strings are untranslated") pointed away from the real cause.

## 22. The installer's progress percentage and package count are in Latin digits

**What a person sees.** During the install, the page reads "67%" and "إزالة 10 حزم" while the clock in the panel
and the disk sizes on the summary page use Arabic-Indic digits. Measured on the light image of 2026-12-17 (build
fd1431d), frame w387idle13min.png.

**Why it is left alone.** Those two numbers are formatted by Python's own `%d` inside the packages module, not by
the locale, so making them Arabic-Indic means formatting them ourselves in the module rather than translating a
catalogue entry. A percentage and a count in Arabic-Indic digits read as stranger to an Arabic reader than Latin
ones do on a progress line, and the numbers that a person carries away from the install, the clock and the disk
sizes, are already Arabic. The page exists for about forty minutes.

**If it ever matters.** The change belongs in `src/modules/packages/main.py`, formatting `%(num)d` with
`str.translate` over the Arabic-Indic block before the string reaches `_n()`, with a frame to prove it. Until
someone says it bothers them, it stays as it is, deliberately rather than by oversight.
