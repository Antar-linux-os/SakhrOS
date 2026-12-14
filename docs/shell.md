# The desktop: a lightened GNOME in our style

**The desktop is GNOME 48 on Debian 13, lightened and styled by us.** We do not build a shell. This
page says exactly what is ours, what stops being ours, and what has to be measured.

Decided by the project owner on 2026-12-14: a lightened version of GNOME, in our style.

## What is ours

| Layer | What we ship | How it is proved |
|---|---|---|
| **Theme** | our colours, our typography, the Arabic font stack and its sizes, our wallpaper set, our mark | a screenshot of a fresh install, and the theme package named in the release notes |
| **Defaults** | panel layout, favourites, Arabic as the session language, right-to-left behaviour, font sizes, dark/light choice | the `gsettings` values listed in the docs, applied by one package |
| **The store** | our own store replacing GNOME Software, backed by apt instead of apk | the application opens, installs a package, and shows the result |
| **The installer** | Calamares, configured by us: branding, Arabic and RTL first, Debian's own partition and user steps | a fresh install, in Arabic, no terminal |
| **The session** | GNOME on Wayland, with our defaults applied at login | `XDG_SESSION_TYPE=wayland`, `XDG_CURRENT_DESKTOP=GNOME` |

## What stops being code we maintain

- **The Sakhr shell**: panel, menu, quick settings, window management, its own session path. It stays
  in its own repository as the reference for the look, and as the answer if we ever want our own shell
  again - but it is no longer the desktop.
- **The nested-compositor path**: labwc inside the X11 session. It existed to give Waydroid a Wayland
  session without replacing the desktop; GNOME *is* a Wayland session, so the mechanism is closed. The
  script and its CI proof stay as a record in [base-decision.md](base-decision.md).
- **The window-model design** from the old architecture: GNOME owns window management now.
- **The Antar installer flow**: the sequence, the screens and the wording do not carry forward as code.
  v0.1 ships Calamares configured by us (owner's decision, 2026-12-14), so what transfers is the Arabic
  wording and the look of the screens, not an installer we maintain. Writing our own installer was never
  part of the value; a tested installer that speaks Arabic on the first screen is.

The trade, plainly: we give up control of the window model, and we get a session that works, is
maintained full time by people who do it well, and already satisfies the Android layer.

## Lightening, and how it is measured

Lightening is real work and it is not asserted. The method:

1. **Baseline.** A clean Debian 13 GNOME install: the installed size of `gnome-shell` and
   `gnome-software` from the CI `desktop` job, idle RAM after login (`free -m`, nothing open), and
   ISO size.
2. **Remove**, one category at a time, with a check after each:
   - applications we do not ship (games, maps, weather, contacts, and the rest of what `gnome-core`
     pulls in);
   - extensions we do not load, plus the ones we add;
   - background services we stop: tracker indexing, the software updater, the telemetry-adjacent ones;
   - fonts and locales we do not need, keeping Arabic complete and correct.
3. **Measure again** after each category, and keep the number that changed.
4. **Publish both columns** - before and after - here, with the machine named.

A number in this table without a machine next to it is a claim, not a measurement.

| Metric | Baseline | After lightening | Machine |
|---|---|---|---|
| Idle RAM after login | to be measured on the first ISO | to be measured | to be measured |
| ISO size | to be measured on the first ISO | to be measured | to be measured |
| GNOME Shell version and package size | **GNOME Shell 48.7**, `gnome-shell` package 6,654 KB installed; `gnome-software` 48.3-2 | - | `debian:trixie` container, CI run 49376580058 |

The package size is one package, not the desktop: the applications, libraries and fonts GNOME pulls in
are the rest of the baseline, and the first ISO measures them as installed size and as idle RAM.

## The limit this choice accepts

A stripped GNOME will not run on a 768 MB machine. The shell process, its JavaScript runtime and the
session's services cost more than that before an application opens. That is a consequence of choosing
GNOME, stated here rather than discovered later. The answer for that hardware is a separate ultra-light
edition, and it is not this one.

## What must not break while lightening

- **Arabic**: fonts, shaping, right-to-left layout in the shell, the panel and the store. A lightened
  GNOME that renders Arabic badly is worse than a heavy one that renders it well.
- **The Android layer's session**: Waydroid needs a Wayland session; removing a session component
  carelessly can take that away.
- **Recovery**: a user who removes something we shipped must still be able to log in.

## Reference

- GNOME 48 in Debian 13: `gnome-core 1:48+2`, `gnome-software 48.3-2` (api.ftp-master.debian.org).
- The old shell design, kept for the look and for history: the sibling Sakhr repository.
