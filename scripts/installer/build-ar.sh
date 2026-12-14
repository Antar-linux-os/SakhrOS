#!/bin/sh
# build-ar.sh - build the Arabic catalogue we ship for Calamares.
#
# Debian's calamares package ships no Arabic catalogue at all, and upstream's own Arabic file is 374 of
# 871 strings finished (42.9%). This merges our flow overlay (ar-flow.ts) into upstream's file, compiles
# it, and prints what is translated where. It fails if any overlay entry could not be placed: a
# translation that silently goes missing is worse than none.
#
# Usage:
#   sh scripts/installer/build-ar.sh [UPSTREAM.ts] [OUTPUT.qm]
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
UPSTREAM="${1:-/tmp/calamares_ar.ts}"
OUTPUT="${2:-/usr/share/calamares/translations/calamares_ar.qm}"
MERGED="${TMPDIR:-/tmp}/calamares_ar_merged.ts"

say() { printf '%s\n' "$*"; }

[ -f "$UPSTREAM" ] || { say "STOP: no upstream catalogue at $UPSTREAM"; exit 1; }

say "== merging our flow strings into upstream's Arabic catalogue"
python3 "$REPO_ROOT/scripts/installer/merge-ar.py" "$UPSTREAM" "$REPO_ROOT/scripts/installer/ar-flow.ts" "$MERGED"

say "== what is translated"
python3 "$REPO_ROOT/scripts/installer/coverage.py" "$MERGED"

LRELEASE=$(command -v lrelease || ls /usr/lib/qt6/bin/lrelease 2>/dev/null | head -1 || true)
if [ -z "${LRELEASE:-}" ]; then
    say "STOP: no lrelease (apt install qt6-l10n-tools); the merged catalogue is at $MERGED"
    exit 1
fi
mkdir -p "$(dirname "$OUTPUT")"
"$LRELEASE" "$MERGED" -qm "$OUTPUT"
ls -l "$OUTPUT"

# Compiling is not the same as keeping: round-trip the binary catalogue back to text and check that a
# string we care about survived, so "the .qm has it" is evidence rather than an assumption.
LCONVERT=$(command -v lconvert || ls /usr/lib/qt6/bin/lconvert 2>/dev/null | head -1 || true)
if [ -n "${LCONVERT:-}" ]; then
    "$LCONVERT" -i "$OUTPUT" -o "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts"
    if grep -qF 'لا توجد أقسام يمكن التثبيت عليها' "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts"; then
        say "CATALOGUE_ROUNDTRIP=ok"
    else
        say "CATALOGUE_ROUNDTRIP=missing-partition-string"
    fi
else
    say "CATALOGUE_ROUNDTRIP=skipped (no lconvert)"
fi
say "ARABIC_CATALOGUE_BUILT=yes"
