#!/usr/bin/env python3
"""merge-po.py - place our Arabic into upstream's gettext catalogue.

Usage: merge-po.py UPSTREAM.po OVERLAY.po OUTPUT.po

Calamares' Python modules translate through gettext (domain calamares-python) rather than through the Qt .ts the
rest of the installer uses, so the same discipline has to exist for a .po: take upstream's file, place our entries
into it, and fail if an entry cannot be placed.

An overlay entry whose msgid upstream carries has its msgstr replaced and any "fuzzy" flag dropped - a fuzzy
entry is compiled but never used, which is the silent-failure shape this whole pass exists to avoid. An entry
upstream does not carry is appended. Either way the merged file must end up with a non-empty msgstr for every
overlay msgid, and the count is printed as MERGED_PO=n so a build log says what happened.
"""

import re
import sys

FIELD = re.compile(r'^(msgid|msgstr|msgid_plural|msgstr\[\d+\])\s+"(.*)"$')
CONT = re.compile(r'^"(.*)"$')


def unescape(s):
    out = []
    i = 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\"}.get(n, n))
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


def parse(text):
    """Split a .po into blocks; each block keeps its raw text plus the logical msgid and msgstr."""
    blocks = []
    raw = re.split(r"\n\s*\n", text.strip("\n"))
    for b in raw:
        if not b.strip():
            continue
        fields = {}
        cur = None
        for line in b.split("\n"):
            if line.startswith("#"):
                cur = None
                continue
            m = FIELD.match(line)
            if m:
                cur = m.group(1)
                fields[cur] = unescape(m.group(2))
                continue
            m = CONT.match(line)
            if m and cur:
                fields[cur] = fields.get(cur, "") + unescape(m.group(1))
                continue
        blocks.append({"raw": b, "msgid": fields.get("msgid"), "msgstr": fields.get("msgstr", ""), "fields": fields})
    return blocks


def is_plural(block):
    return "msgid_plural" in block["fields"]


def plural_forms(block):
    forms = {k: v for k, v in block["fields"].items() if k.startswith("msgstr[")}
    return dict(sorted(forms.items(), key=lambda kv: int(kv[0][7:-1])))


def render(comments, block):
    """One entry as text. A plural entry keeps its msgid_plural and every msgstr[n]; a singular one stays one pair."""
    lines = list(comments)
    lines.append('msgid "%s"' % escape(block["msgid"]))
    if is_plural(block):
        lines.append('msgid_plural "%s"' % escape(block["fields"]["msgid_plural"]))
        for key, value in plural_forms(block).items():
            lines.append('%s "%s"' % (key, escape(value)))
    else:
        lines.append('msgstr "%s"' % escape(block["msgstr"]))
    return "\n".join(lines)


def translated(block):
    """True when the entry carries a translation: a msgstr for a singular entry, every form for a plural one."""
    if is_plural(block):
        forms = plural_forms(block)
        return bool(forms) and all(forms.values())
    return bool(block["msgstr"])


def main(argv):
    if len(argv) != 4:
        print("usage: merge-po.py UPSTREAM.po OVERLAY.po OUTPUT.po", file=sys.stderr)
        return 2
    upstream = parse(open(argv[1], encoding="utf-8").read())
    overlay = parse(open(argv[2], encoding="utf-8").read())

    ours = {}
    for b in overlay:
        if b["msgid"] in (None, ""):  # the overlay's own header
            continue
        ours[b["msgid"]] = b
        if not translated(b):
            print("STOP: overlay entry has no translation: %r" % b["msgid"], file=sys.stderr)
            return 1

    out = []
    placed = 0
    seen = set()
    for b in upstream:
        if b["msgid"] in ours and b["msgid"] not in seen:
            seen.add(b["msgid"])
            placed += 1
            comments = [ln for ln in b["raw"].split("\n") if ln.startswith("#") and "fuzzy" not in ln]
            # Keep upstream's reference and translator comments, drop the fuzzy flag, and write the msgstr as one
            # line: msgfmt treats a fuzzy entry as untranslated, which is the failure we are fixing.
            out.append(render(comments, ours[b["msgid"]]))
        else:
            out.append(b["raw"])

    appended = 0
    for msgid, block in ours.items():
        if msgid in seen:
            continue
        appended += 1
        out.append(render([], block))

    merged = "\n\n".join(out) + "\n"
    with open(argv[3], "w", encoding="utf-8") as f:
        f.write(merged)

    # Read the file back and check every overlay entry landed with its translation: the point of the pass is the
    # compiled .mo, and a merge that says "placed" while the msgstr is empty is the defect this guards against.
    check = {b["msgid"]: b for b in parse(merged)}
    missing = [m for m in ours if not (check.get(m) and translated(check[m]))]
    if missing:
        for m in missing:
            print("MISSING: %r" % m, file=sys.stderr)
        print("STOP: %d overlay entries did not land" % len(missing), file=sys.stderr)
        return 1

    print("MERGED_PO=%d placed=%d appended=%d total=%d" % (len(ours), placed, appended, len(check)))
    return 0


def escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


if __name__ == "__main__":
    sys.exit(main(sys.argv))
