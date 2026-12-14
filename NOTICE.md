# Upstream components and licences

SakhrOS is GPL-3.0 for its own code (see [LICENSE](LICENSE)). It composes upstream projects; none
of them are vendored here, and each keeps its own licence.

| Component | Licence | What we use it for |
|---|---|---|
| Linux kernel | GPL-2.0-only | Layer 1: hardware, drivers, namespaces, cgroups |
| Alpine Linux packages | per package (mostly MIT, GPL-2.0, BSD) | distribution base |
| Waydroid | GPL-3.0 | Layer 2: Android in an LXC container |
| XNU (Apple, open source) | APSL-2.0 | Layer 2: the hosted macOS kernel, via xnulinux |
| xnulinux `fki.ko` and Linux-side code | GPL-2.0-only | the interface module that lends XNU Linux's resources |
| xnulinux `xnu.ko`, XNU patches, kexts | APSL-2.0 | loading and running XNU inside Linux |
| xnulinux GPU parts (`gpu/xnu-cpu-metal`, `gpu/xnu-drm`) | GPL-2.0-or-later, GPL-2.0-only, MIT | Metal -> Vulkan -> DRM bridge |
| Mesa (Venus, lavapipe), metal2vulkan, virglrenderer | MIT / GPL-2.0-or-later, per project | GPU path and CPU fallback |
| wlroots, Sway | MIT | compositor foundations we build on |
| Sakhr shell | MIT | Layer 3 shell work from the sibling project |

Licence details for xnulinux's split (GPL on the Linux side, APSL on the XNU side) are in its own
README: https://github.com/AFK-surf/xnulinux

## What this project does not ship, and never will

- **No Apple binaries.** No macOS system images, no kernel collections, no Apple kexts. The macOS
  layer, where it exists at all, uses a system disk the user makes from their own Apple
  installation. This project will not redistribute one, will not link to a copy, and will not
  accept a contribution that contains one.
- **No forked Waydroid or xnulinux.** If upstream needs a change, the change goes upstream.

## Trademarks

macOS, Metal and XNU are trademarks of Apple Inc. Android is a trademark of Google LLC. This
project is not affiliated with or endorsed by Apple or Google.
