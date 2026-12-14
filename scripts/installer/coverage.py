#!/usr/bin/env python3
"""coverage.py - how much of a Calamares Arabic catalogue is actually translated.

Prints the whole-file figure and the figure for the contexts a person meets in the flow, so "the
installer is in Arabic" is a number rather than an impression.

Usage: coverage.py CATALOGUE.ts
"""
import sys
import xml.etree.ElementTree as ET

FLOW_CONTEXTS = [
    'WelcomePage', 'WelcomeViewStep', 'LocalePage', 'Page_Keyboard',
    'PartitionViewStep', 'PartitionPage', 'PartitionModel', 'ChoicePage',
    'CreatePartitionDialog', 'Page_UserSetup', 'UsersPage',
    'SummaryViewStep', 'SummaryPage', 'FinishedViewStep', 'FinishedPage',
]


def counts(path):
    root = ET.parse(path).getroot()
    per = {}
    for ctx in root.findall('context'):
        name = ctx.findtext('name') or ''
        total = done = 0
        for msg in ctx.findall('message'):
            if msg.findtext('source') is None:
                continue
            total += 1
            tr = msg.find('translation')
            if tr is not None and tr.get('type') not in ('unfinished', 'vanished', 'obsolete'):
                if (tr.text or '').strip():
                    done += 1
        if total:
            per[name] = (done, total)
    return per


def main():
    if len(sys.argv) != 2:
        print('usage: coverage.py CATALOGUE.ts', file=sys.stderr)
        return 2
    per = counts(sys.argv[1])
    total = sum(t for _, t in per.values())
    done = sum(d for d, _ in per.values())
    print('COVERAGE_ALL=%d/%d (%.1f%%)' % (done, total, 100.0 * done / total if total else 0))
    fd = ft = 0
    for name in FLOW_CONTEXTS:
        if name not in per:
            continue
        d, t = per[name]
        fd += d
        ft += t
        flag = '' if d == t else '   <- %d open' % (t - d)
        print('  %-24s %d/%d%s' % (name, d, t, flag))
    print('COVERAGE_FLOW=%d/%d (%.1f%%)' % (fd, ft, 100.0 * fd / ft if ft else 0))
    return 0


if __name__ == '__main__':
    sys.exit(main())
