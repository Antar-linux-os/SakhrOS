#!/bin/sh
# build-ar.sh - build the Arabic catalogue we ship for Calamares.
#
# Debian's calamares package ships no Arabic catalogue *file*; upstream's Arabic is compiled into the
# binary instead (QRC), and it is 374 of 871 strings finished (42.9%). This merges our flow overlay (ar-flow.ts) into upstream's file, compiles
# it, and prints what is translated where. It fails if any overlay entry could not be placed: a
# translation that silently goes missing is worse than none.
#
# Where the compiled catalogue has to live, measured on Calamares 3.3.14 rather than assumed:
# Retranslator.cpp tryLoad() looks in <appDataDir>/lang/ and then in the QRC embedded in the binary.
# appDataDir() is CMAKE_INSTALL_FULL_DATADIR "/calamares" (CalamaresConfig.h.in), so /usr/share/calamares.
# It never reads /usr/share/calamares/translations/, which is where this script used to write: the
# catalogue was compiled, installed, round-tripped, and then loaded by nothing. All the Arabic in the
# screenshots up to 2026-12-15 was upstream's QRC catalogue, not ours.
#
# Usage:
#   sh scripts/installer/build-ar.sh [UPSTREAM.ts] [OUTPUT.qm]
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
UPSTREAM="${1:-/tmp/calamares_ar.ts}"
OUTPUT="${2:-/usr/share/calamares/lang/calamares_ar.qm}"
MERGED="${TMPDIR:-/tmp}/calamares_ar_merged.ts"

say() { printf '%s\n' "$*"; }

[ -f "$UPSTREAM" ] || { say "STOP: no upstream catalogue at $UPSTREAM"; exit 1; }

say "== merging our flow strings into upstream's Arabic catalogue"
# ar-flow.ts is written against 3.3.14's UI text. Another Calamares version words some pages differently or lacks
# those strings entirely, and for those an overlay entry has no counterpart to place into. Each such version gets an
# explicit list; the merge fails on any entry that is unplaced without being on it, and on any listed entry that
# turns out placeable, so the list cannot silently outlive the version it describes.
ABSENT=""
if [ -n "${CALAMARES_TS_VERSION:-}" ] && [ -f "$REPO_ROOT/scripts/installer/ar-flow-absent-${CALAMARES_TS_VERSION}.txt" ]; then
    ABSENT="$REPO_ROOT/scripts/installer/ar-flow-absent-${CALAMARES_TS_VERSION}.txt"
fi
# Entries the running Calamares asks for while this version's shipped .ts does not contain them at all. The list is
# per version, because the source text differs between them: v3.3.14 says "install %1" where v3.2.61 says
# "install %1." and a shared file would add a dead entry to one edition.
APPEND=""
if [ -n "${CALAMARES_TS_VERSION:-}" ] && [ -f "$REPO_ROOT/scripts/installer/ar-append-${CALAMARES_TS_VERSION}.ts" ]; then
    APPEND="$REPO_ROOT/scripts/installer/ar-append-${CALAMARES_TS_VERSION}.ts"
    say "== append file: $(basename "$APPEND")"
fi
if [ -n "$ABSENT" ] && [ -n "$APPEND" ]; then
    say "== absent-entry list: $(basename "$ABSENT")"
    python3 "$REPO_ROOT/scripts/installer/merge-ar.py" "$UPSTREAM" "$REPO_ROOT/scripts/installer/ar-flow.ts" "$MERGED" "$ABSENT" "$APPEND"
elif [ -n "$ABSENT" ]; then
    say "== absent-entry list: $(basename "$ABSENT")"
    python3 "$REPO_ROOT/scripts/installer/merge-ar.py" "$UPSTREAM" "$REPO_ROOT/scripts/installer/ar-flow.ts" "$MERGED" "$ABSENT"
elif [ -n "$APPEND" ]; then
    python3 "$REPO_ROOT/scripts/installer/merge-ar.py" "$UPSTREAM" "$REPO_ROOT/scripts/installer/ar-flow.ts" "$MERGED" - "$APPEND"
else
    python3 "$REPO_ROOT/scripts/installer/merge-ar.py" "$UPSTREAM" "$REPO_ROOT/scripts/installer/ar-flow.ts" "$MERGED"
fi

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

# Calamares asks for the exact locale name first ("calamares_ar_EG" under LANG=ar_EG.UTF-8) and lets Qt
# shorten it to the language. Ship both names so neither route depends on that shortening.
OUT_DIR=$(dirname "$OUTPUT")
case "$(basename "$OUTPUT")" in
    calamares_ar.qm)
        cp "$OUTPUT" "$OUT_DIR/calamares_ar_EG.qm"
        ls -l "$OUT_DIR/calamares_ar_EG.qm"
        ;;
esac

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
    # The progress line the install page draws, which upstream leaves unfinished.
    # The wording of this line changes between Calamares versions: 3.3.x ends it with an ellipsis
    # ("Creating new %1 partition on %2…"), bookworm's 3.2.61 with a full stop ("...on %2."). Our overlay
    # carries the 3.3.x source text, so on 3.2.61 it is absent by design and this version's own translation
    # is what the installer draws. Accept either, and say which one landed rather than assuming ours did.
    if grep -qF 'جارٍ إنشاء قسم %1 جديد على %2…' "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts"; then
        say "CATALOGUE_STATUS_LINE=ok"
    elif grep -qF 'ينشئ قسم %1 جديد على %2.' "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts"; then
        say "CATALOGUE_STATUS_LINE=ok-upstream-wording"
    else
        say "CATALOGUE_STATUS_LINE=missing-create-partition"
        exit 1
    fi
    # The strings that were English on the live light ISO 2026-12-17 (frames w153summary and w176summary3): the two
    # username validation messages, and the summary's disk line. Each is checked in the compiled catalogue, read
    # back, so a regression shows up as a failed build rather than as an English sentence on an Arabic page.
    miss=0
    for want in \
        'يجب أن يبدأ اسم المستخدم بحرف لاتيني صغير أو بشرطة سفلية.' \
        'لا يُسمح إلا بالحروف اللاتينية الصغيرة والأرقام والشرطة السفلية والشرطة.'
    do
        grep -qF "$want" "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "USERNAME_VALIDATION=ok" || { say "USERNAME_VALIDATION=missing-$miss"; exit 1; }
    miss=0
    for want in \
        'القرص وتثبيت %1' \
        'القرص &lt;strong&gt;%2&lt;/strong&gt; (%3) وتثبيت %1'
    do
        grep -qF "$want" "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "SUMMARY_DISK_LINE=ok" || { say "SUMMARY_DISK_LINE=missing-$miss"; exit 1; }
    # The install page's log button. Upstream passes the literal to addAction() without translating it, so
    # this pair (patches/0004 plus the appended entry) is the only reason it can be Arabic at all.
    miss=0
    for want in \
        'إظهار السجل'
    do
        grep -qF "$want" "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "TOGGLE_LOG=ok" || { say "TOGGLE_LOG=missing-$miss"; exit 1; }
    # The failure dialog's expander, unfinished upstream.
    miss=0
    for want in \
        'التفاصيل:'
    do
        grep -qF "$want" "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "ERROR_DETAILS=ok" || { say "ERROR_DETAILS=missing-$miss"; exit 1; }
    # The welcome page's requirement sentences, which are what a small disk sees instead of an English dialog
    # halfway through unpacking.
    miss=0
    for want in \
        'لا توجد مساحة قرص كافية. المطلوب %1 جيجابايت على الأقل.' \
        'لا توجد ذاكرة عمل كافية في النظام. المطلوب %1 جيجابايت على الأقل.'
    do
        grep -qF "$want" "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "REQUIREMENTS_SENTENCES=ok" || { say "REQUIREMENTS_SENTENCES=missing-$miss"; exit 1; }
    # libpwquality's messages, which the Users page prints under the password field. Upstream has the lookup and an
    # empty translation for every one of them, so the check is on the compiled catalogue, not on our file.
    miss=0
    for want in \
        'كلمة المرور قصيرة جدًا' \
        'كلمة المرور ضعيفة جدًا' \
        'كلمة المرور مطابقة للقديمة' \
        'كلمة المرور تحتوي اسم المستخدم بصورة ما'
    do
        grep -qF "$want" "${TMPDIR:-/tmp}/calamares_ar_roundtrip.ts" || { miss=$((miss+1)); say "MISSING: $want"; }
    done
    [ "$miss" -eq 0 ] && say "PWQ_MESSAGES=ok" || { say "PWQ_MESSAGES=missing-$miss"; exit 1; }
else
    say "CATALOGUE_ROUNDTRIP=skipped (no lconvert)"
fi
say "ARABIC_CATALOGUE_BUILT=yes"
