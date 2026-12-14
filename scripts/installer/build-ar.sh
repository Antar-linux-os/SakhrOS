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
say "ARABIC_CATALOGUE_BUILT=yes"
