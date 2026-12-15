#!/bin/sh
# install-l10n-supplement.sh - apply our Arabic catalogue corrections to the installed packages.
#
# Data only: gettext entries and a format string. No code, no patches to gnome-shell, nothing vendored.
# The owner's conditions (2026-12-15), all enforced here:
#   1. data only - this script writes .mo files and nothing else;
#   2. pinned - it refuses to run when the installed package version differs from desktop/l10n/pins.txt;
#   3. removable in one commit - every entry carries its Debian bug and a "remove when Debian fixes it" note;
#   4. loud, never silent - if the shipped code no longer asks a msgid we override, or the catalogue does not
#      return our text afterwards, this fails instead of falling back to English or to a reversed clock.
#
# Run as root, before the shell starts:
#   sh scripts/desktop/install-l10n-supplement.sh
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
L10N="$REPO_ROOT/desktop/l10n"
PINS="$L10N/pins.txt"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

say() { printf '%s\n' "$*"; }
die() { say "STOP: $*"; exit 1; }

[ -f "$PINS" ] || die "no pins file at $PINS"
for tool in msgunfmt msgcat msgfmt gettext dpkg-divert dpkg-query; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool is not installed (gettext / gettext-base / dpkg)"
done

# ---- the pin check -----------------------------------------------------------------------------------------
pin_of() { awk -v p="$1" '$1 == p { print $2 }' "$PINS"; }

check_pin() {
    pkg="$1"
    want=$(pin_of "$pkg")
    [ -n "$want" ] || die "no pin for $pkg in desktop/l10n/pins.txt"
    have=$(dpkg-query -W -f='${Version}' "$pkg" 2>/dev/null || true)
    [ -n "$have" ] || die "$pkg is not installed, so its catalogue cannot be corrected"
    if [ "$have" != "$want" ]; then
        say "STOP: $pkg is $have but our Arabic corrections were checked against $want."
        say "      A different version can ask a different msgid or format string; applying a stale override"
        say "      would either do nothing or do the wrong thing, silently. Re-check desktop/l10n/ar against"
        say "      the new version, look at a frame, then move the pin in the same commit."
        exit 1
    fi
    say "== $pkg $have matches the pin"
}

# ---- one domain --------------------------------------------------------------------------------------------
# apply_domain DOMAIN PO_FILE BINARY PROBE_MSGID EXPECTED_TEXT
apply_domain() {
    domain="$1"; po="$2"; binary="$3"; probe="$4"; expected="$5"
    mo="/usr/share/locale/ar/LC_MESSAGES/$domain.mo"

    [ -f "$po" ] || die "supplement missing: $po"
    [ -f "$mo" ] || die "Debian's Arabic catalogue is not installed at $mo"
    # The code we are correcting must still ask the string we override. If a future release renames the msgid,
    # our entry would sit in the catalogue doing nothing and the surface would quietly go back to English.
    [ -e "$binary" ] || die "cannot find $binary to check that the msgid is still asked"
    grep -qaF -- "$probe" "$binary" ||
        die "$binary no longer contains the msgid '$probe'; our entry for $domain is stale - re-check it"

    msgunfmt "$mo" > "$WORK/$domain.base.po" || die "cannot read $mo"
    # Our entries first: with --use-first a duplicate msgid keeps our translation, and everything else comes
    # from Debian's catalogue, so the rest of the interface stays translated.
    msgcat --use-first "$po" "$WORK/$domain.base.po" > "$WORK/$domain.merged.po" ||
        die "cannot merge the $domain catalogue"
    msgfmt -o "$WORK/$domain.mo" "$WORK/$domain.merged.po" || die "cannot compile the $domain catalogue"

    if ! dpkg-divert --list "$mo" 2>/dev/null | grep -q .; then
        dpkg-divert --package sakhros-branding --divert "$mo.distrib" --rename "$mo" >/dev/null ||
            die "cannot divert $mo"
        say "== diverted $mo (Debian's copy kept as $mo.distrib)"
    fi
    install -m 0644 "$WORK/$domain.mo" "$mo" || die "cannot install $mo"

    got=$(LANG=ar_EG.UTF-8 LANGUAGE=ar gettext -d "$domain" -e "$probe" 2>/dev/null || true)
    if [ "$got" != "$expected" ]; then
        say "STOP: $domain did not return our text for '$probe'."
        say "      expected: $expected"
        say "      got:      ${got:-(nothing)}"
        say "      The catalogue is installed but not taking effect, so the interface would fall back to English"
        say "      or to the reversed clock without anything else noticing."
        exit 1
    fi
    say "== $domain: '$probe' -> '$got'"
}

# ---- what we correct ---------------------------------------------------------------------------------------
# gnome-shell: the overview search entry asks _('Type to search') and Debian's Arabic catalogue still has the
# 2019 msgid with an ellipsis, so the entry reads English in an otherwise Arabic session.
check_pin gnome-shell
apply_domain gnome-shell "$L10N/ar/gnome-shell.po" \
    "$(ls /usr/lib/gnome-shell/libshell-*.so 2>/dev/null | head -1)" \
    "Type to search" "اكتب نصا للبحث عنه"

# gnome-desktop: the panel clock's Arabic format puts a ratio sign and a left-to-right mark between hour and
# minute, which reorders to minutes-first in an RTL paragraph.
check_pin gnome-desktop3-data
apply_domain gnome-desktop-3.0 "$L10N/ar/gnome-desktop-3.0.po" \
    "$(ls /usr/lib/x86_64-linux-gnu/libgnome-desktop-3.so.* 2>/dev/null | head -1)" \
    "%b %-e_%R" "%-Oe %B_%OH:%OM"

say "== Arabic catalogue corrections applied (2 domains, data only)"
