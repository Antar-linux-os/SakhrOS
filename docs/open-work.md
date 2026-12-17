# Open work, in the order we agreed

The project is paused: no builds, no publishing, no site changes and no repo work until he says he is back.
This file is what to read first when it resumes. The published image stays as it is - light edition
`v0.1.0-pre-light`, built from `88762dd`, ISO `771,751,936` bytes, sha256
`d8e06674acaa7092ab641a8db05124709e59f35dc3e96edbcec4616432bb6315`, on GitHub and on archive.org as
`antarlinuxos-light-0-1-0-pre`.

Everything below lands in one next tag, with its own archive item. Nothing is a hotfix and nothing replaces
the published asset.

1. **A PDF viewer, chosen by measurement, plus xdg-utils.** There is no PDF viewer in the image at all: no
   evince, atril, mupdf, zathura, okular or poppler-utils, and no desktop entry that opens one. `xdg-open` is
   not installed either, so "open with the default application" has nothing to call. Pick the lightest
   credible GUI viewer in Debian 12 by booting it with a real PDF open and reading memory the same way the
   486 MiB figure was read, and take Firefox ESR's own viewer if a dedicated one costs more than it saves.
   Then install xdg-utils and prove the click: double-click a PDF in Thunar and frame the result. The
   absence implies the failure; only the click proves it.

2. **Arabic names for six menu entries.** Read from the image on 88762dd, these read English in an Arabic
   menu because their `Name[ar]` is empty: Install Debian, Advanced Network Configuration, Color Profiles,
   Default Applications, Text Editor Settings, Xarchiver. Vim stays English.

3. **Synaptic's own strings.** `scripts/installer/synaptic-ar-extra.po` exists with 20 entries and is copied
   into the image at `/usr/local/lib/sakhros/synaptic-ar-extra.po`. The build has not yet produced an ISO
   carrying it: `6d8d38c` died because the overlay was not in the chroot, `0ddceda` died because the new
   overlay assertion called the hook's `check()`, and the fix for that (`1515864`) was cancelled at the
   pause. The next build should assert `SYNAPTIC_STRING[...]` lines and then be checked by eye from a frame,
   counting the strings still English rather than reporting "fixed".

4. **fastfetch, with the palm from the old tree.** Not in either edition and nowhere in this repo, so there
   is no art to copy here. Find the mark in the AntarLinuxOS 1.0.0 tree or its git history - that mark is
   his art and a redrawn one is a different logo. Only if it is genuinely gone, draw one from the branding
   asset and show it before it ships. The binary would be a vendored static upstream build, MIT, since
   Debian 12 has no fastfetch package.

5. **The evdev.xml generator.** Issue 31. The keyboard page's layout and variant names are XKB's 984
   descriptions, which contain no Arabic and belong to no catalogue. A generator over evdev.xml, with Qt's
   own Arabic language names for the language half and a reviewed glossary for the qualifiers (QWERTY,
   AZERTY, Buckwalter, phonetic, legacy, extended ...). Half a day, and the glossary is where a rushed job
   shows.

6. **nm-applet.** Issue 32. The tray's "You are now connected to ..." is still English although the compiled
   catalogue in the image returns the Arabic for that exact string and the applet's own environment carries
   `LANG=ar_EG.UTF-8`. This is the one real "correct catalogue, still unread" case; the next step is
   `strace -e openat` on the running applet to see which `.mo` path it opens.

## What is not open, so nobody reopens it

- The light section is published on the site, English and Arabic, with the GitHub and archive.org links, and
  both hashes verified from downloaded copies.
- The installer is Arabic. The keyboard page's layout names are English and the page says so, with the link
  to issue 31.
- A checkpointed install is not a measurement of the installer: see limitation 24. The clean uninterrupted
  install has still not been watched to its last page, and that is deliberate - it needs a run of its own.
- Synaptic is a package manager, not a store, and the page says exactly that.
