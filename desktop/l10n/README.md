# Arabic catalogue corrections

Two strings on the Arabic desktop come from Debian's packages and are wrong there. This directory corrects them
as **data only**: gettext entries and one format string. No code, no patch to gnome-shell, no fork.

| File | What it corrects | Why |
| --- | --- | --- |
| `ar/gnome-shell.po` | the overview search entry, which reads "Type to search" in English | Debian's Arabic catalogue still has the 2019 msgid `Type to search…`; the shell now asks `Type to search`, finds nothing, and falls back to English |
| `ar/gnome-desktop-3.0.po` | the panel clock, which draws minutes before the hour | Debian's Arabic format puts a ratio sign (U+2236) and a left-to-right mark between hour and minute; in an RTL paragraph the two number runs reorder, so 08:24 is drawn as 24:08 |

Evidence, measurements and the correction of an earlier wrong attribution are in
[issue 29](https://github.com/Antar-linux-os/SakhrOS/issues/29). The clock symptom is also tracked by Debian as
[#1122892](https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1122892).

## The conditions these files live under

The owner set them on 2026-12-15, and `scripts/desktop/install-l10n-supplement.sh` enforces all four:

1. **Data only.** The installer writes `.mo` files. It does not touch, patch or replace any program.
2. **Pinned.** `pins.txt` names the exact package versions the entries were checked against. If the installed
   version differs, the installer stops instead of applying an override that may no longer match.
3. **Removable in one commit.** Every entry carries its Debian bug and a "remove when Debian fixes it" line.
   When Debian fixes it: delete the `.po`, delete its pin, and the installer stops applying it.
4. **Loud, never silent.** Before installing, the script checks that the shipped binary still asks the msgid we
   override. After installing, it asks the catalogue for the msgid and fails unless our text comes back. A shell
   upgrade that changes the key or the format breaks the gate rather than quietly reverting to English.

## Moving a pin

    # after a gnome-shell or gnome-desktop update
    sh scripts/desktop/install-l10n-supplement.sh        # will stop and say the version changed
    # re-check the msgids against the new version, update ar/*.po if they moved, look at a frame,
    # then change the version in pins.txt in the same commit.

## What this is not

It is not a translation project. It corrects two defects we hit in a frame; the rest of the Arabic interface
comes from Debian's own catalogues and stays that way.
