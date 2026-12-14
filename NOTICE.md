# Upstream components and licences

SakhrOS is GPL-3.0 for its own code (see [LICENSE](LICENSE)). It composes upstream projects; none of
them are vendored here, and each keeps its own licence.

| Component | Licence | What we use it for |
|---|---|---|
| Linux kernel | GPL-2.0-only | Layer 1: hardware, drivers, namespaces, cgroups, binder |
| Alpine Linux packages | per package (mostly MIT, GPL-2.0, BSD) | distribution base, kernel, Waydroid packaging |
| Waydroid | GPL-3.0 | Layer 2: a full Android system in an LXC container |
| LXC | LGPL-2.1 | the container Waydroid runs in |
| wlroots, Sway | MIT | compositor foundations we build on |
| Sakhr shell | MIT | Layer 3 shell work from the sibling project |

## What this project does not ship

- **No forked Waydroid.** If upstream needs a change, the change goes upstream.
- **Nothing under a licence incompatible with GPL-3.0.** Anything we borrow is recorded with its
  licence in [docs/prior-art.md](docs/prior-art.md) before any code is taken.

## Trademarks

Android is a trademark of Google LLC. This project is not affiliated with or endorsed by Google.
