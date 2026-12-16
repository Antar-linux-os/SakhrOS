#!/usr/bin/env python3
"""merge-ar.py - merge our Arabic overlay into upstream's Calamares catalogue.

Upstream (lang/calamares_ar.ts at the release we ship) is 374 of 871 strings finished; the rest fall
back to English. Our overlay covers the strings a person meets in the installer flow.

This script fills those in, and refuses to be quiet about anything it could not place: an overlay entry
whose <source> does not match upstream byte for byte is a bug in the overlay, and is reported as one
rather than silently skipped. After merging it re-reads the result and fails if any overlay entry is
still unfinished, so a silent regression cannot pass.

Usage: merge-ar.py UPSTREAM.ts OVERLAY.ts OUTPUT.ts
Exit:  0 when every overlay entry is translated in the output, 1 otherwise.
"""
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape


def read_entries(path):
    """[(context, source, translation_or_None)] from a .ts file."""
    root = ET.parse(path).getroot()
    entries = []
    for ctx in root.findall('context'):
        name = ctx.findtext('name') or ''
        for msg in ctx.findall('message'):
            src = msg.findtext('source')
            if src is None:
                continue
            tr = msg.find('translation')
            text = None
            if tr is not None and tr.get('type') not in ('unfinished', 'vanished', 'obsolete'):
                text = (tr.text or '').strip() or None
            entries.append((name, src, text))
    return entries


def main():
    if len(sys.argv) not in (4, 5):
        print('usage: merge-ar.py UPSTREAM.ts OVERLAY.ts OUTPUT.ts [ABSENT.tsv]', file=sys.stderr)
        return 2
    upstream_path, overlay_path, out_path = sys.argv[1:4]
    absent_path = sys.argv[4] if len(sys.argv) == 5 else None
    # Entries that this Calamares version's UI text does not contain at all, one "context<TAB>source" per line.
    # They are not a loss: there is no such string in that version to translate. Everything not listed here must
    # still be placed, and a listed entry that *is* placeable means the list is stale and has to be fixed.
    absent = set()
    if absent_path:
        for line in open(absent_path, encoding='utf-8'):
            line = line.rstrip('\n')
            if not line or line.startswith('#') or '\t' not in line:
                continue
            c, src = line.split('\t', 1)
            absent.add((c, src))

    upstream = open(upstream_path, encoding='utf-8').read()
    overlay = read_entries(overlay_path)
    if not overlay:
        print('overlay %s has no messages' % overlay_path, file=sys.stderr)
        return 1

    unplaced = []
    for context, source, translation in overlay:
        if not translation:
            unplaced.append((context, source, 'overlay entry has no translation'))
            continue
        marker = '<source>%s</source>' % escape(source)
        start = upstream.find('<name>%s</name>' % context)
        if start < 0:
            unplaced.append((context, source, 'no such context upstream'))
            continue
        ctx_end = upstream.find('</context>', start)
        if ctx_end < 0:
            unplaced.append((context, source, 'context is not closed upstream'))
            continue
        # Upstream repeats some strings inside one context: the sidebar's "About" appears twice, and placing
        # the translation at only the first occurrence left the second one English at runtime. So work on the
        # context's own text and place the translation at every occurrence of the source inside it.
        block = upstream[start:ctx_end]
        new_tr = '<translation>%s</translation>' % escape(translation)
        placed = 0
        scan = 0
        while True:
            pos = block.find(marker, scan)
            if pos < 0:
                break
            tail = block[pos + len(marker):]
            tr_start = tail.find('<translation')
            if tr_start < 0 or tr_start > 400:
                unplaced.append((context, source, 'no translation element after the source'))
                break
            end_marker = tail.find('/>', tr_start)
            close_marker = tail.find('</translation>', tr_start)
            if close_marker >= 0 and (end_marker < 0 or close_marker < end_marker):
                tr_end = close_marker + len('</translation>')
            elif end_marker >= 0:
                tr_end = end_marker + 2
            else:
                unplaced.append((context, source, 'malformed translation element'))
                break
            block = block[:pos + len(marker)] + tail[:tr_start] + new_tr + tail[tr_end:]
            placed += 1
            scan = pos + len(marker) + len(new_tr)
        if placed == 0:
            unplaced.append((context, source, 'source not found in that context'))
            continue
        upstream = upstream[:start] + block + upstream[ctx_end:]

    open(out_path, 'w', encoding='utf-8').write(upstream)

    # Verify against the file we just wrote, not against our own bookkeeping.
    written = {(c, s): t for (c, s, t) in read_entries(out_path)}
    # An entry that this version does not contain is not "unfinished": there is nothing to finish.
    still_open = [(c, s) for (c, s, t) in overlay if not written.get((c, s)) and (c, s) not in absent]
    absent_used = absent & set((c, s) for (c, s, t) in overlay)
    print('overlay entries: %d, placed: %d, absent in this version: %d'
          % (len(overlay), len(overlay) - len(still_open) - len(absent_used), len(absent_used)))
    unexpected = [u for u in unplaced if (u[0], u[1]) not in absent]
    expected = [u for u in unplaced if (u[0], u[1]) in absent]
    if expected:
        print('ABSENT_AS_EXPECTED=%d' % len(expected))
    if unexpected:
        print('UNPLACED (%d):' % len(unexpected), file=sys.stderr)
        for context, source, why in unexpected:
            print('  [%s] %r: %s' % (context, source[:70], why), file=sys.stderr)
    stale = sorted(absent & set((c, s) for (c, s, t) in overlay if written.get((c, s))))
    if stale:
        print('STALE_ABSENT_LIST (%d): listed as absent but placed' % len(stale), file=sys.stderr)
        for c, src in stale:
            print('  [%s] %r' % (c, src[:70]), file=sys.stderr)
    if still_open:
        print('STILL UNFINISHED AFTER MERGE (%d):' % len(still_open), file=sys.stderr)
        for context, source in still_open:
            print('  [%s] %r' % (context, source[:70]), file=sys.stderr)
    return 0 if not (unexpected or still_open or stale) else 1


if __name__ == '__main__':
    sys.exit(main())
