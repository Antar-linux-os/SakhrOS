#!/bin/sh
# build-calamares-patched.sh - build our own Calamares package, with Qt's translations loaded.
#
# Why: Calamares installs a translator for its own catalogue only, so Qt's standard strings - Back /
# Next / Cancel - stay English whatever we ship (measured: even with qt6-translations-l10n installed and
# qtbase_ar_EG.qm provided, our own screenshot shows them in English). The fix is a few lines in
# src/calamares/CalamaresApplication.cpp, and it is our package and our build, so it ships here.
#
# The same change is kept as a patch file for upstream (patches/0001-load-qt-translations.patch). It has
# not been sent to the Calamares project: that needs the owner's explicit word.
#
# Usage: sh scripts/installer/build-calamares-patched.sh [WORKDIR]
# Result: the built .deb(s) are installed, and `calamares -d` logs "Loaded Qt translation".
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WORK="${1:-/tmp/calamares-build}"
say() { printf '%s\n' "$*"; }

say "== build dependencies"
apt-get update
apt-get install -y --no-install-recommends build-essential devscripts equivs ca-certificates curl python3
grep -q '^deb-src' /etc/apt/sources.list || \
    echo "deb-src http://deb.debian.org/debian trixie main" >> /etc/apt/sources.list
apt-get update

mkdir -p "$WORK"
cd "$WORK"
say "== source"
apt-get source calamares

SRCDIR=$(ls -d calamares-* 2>/dev/null | head -1)
[ -n "$SRCDIR" ] || { say "STOP: no calamares source tree"; exit 1; }
cd "$SRCDIR"
say "== applying our change to $SRCDIR"
# A script rather than only a context patch: the first patch-based attempt lost one of its two hunks
# without failing the build, and the only symptom was buttons still in English. This inserts between
# known anchors and stops if it cannot find them.
python3 "$REPO_ROOT/scripts/installer/apply-qt-translator.py" \
    src/calamares/CalamaresApplication.cpp \
    "$REPO_ROOT/scripts/installer/patches/0001-load-qt-translations.patch"

say "== build dependencies of the package itself"
mk-build-deps -i -r -t 'apt-get -y --no-install-recommends' debian/control >/dev/null 2>&1 || true

say "== building (this is the slow part)"
dch --local sakhr "Load Qt's own translations so standard buttons follow the language" || true
dpkg-buildpackage -b -uc -us -j"$(nproc)"

say "== installing what we built"
cd "$WORK"
ls -l ./*.deb
dpkg -i ./*.deb || apt-get -y -f install

say "== result"
calamares --version || true
say "BUILT_PATCHED_CALAMARES=yes"
