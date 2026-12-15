# Contributing

Thank you for looking. This project is early, and the most useful contributions right now are
evidence rather than code.

## The rule that matters most

**Every claim in this repository must be true, and must say how it was verified.**

- If you have not run it, write "planned" or "experimental".
- If it worked on your machine and nowhere else, say which machine.
- If something in the design is impossible, say so in an issue. That is a contribution, not an
  objection.
- Do not describe integration work as invention. The prior art is named in
  [docs/architecture.md](docs/architecture.md#7-prior-art-and-what-is-actually-ours).

The owner of this project has caught overclaims before, and he values an honest "this does not
work" more than an optimistic "this should work".

## The most useful things you can send

1. **A run report.** Your machine (CPU, GPU, RAM), the edition, the steps, what happened, and the
   output of `sh scripts/check-host.sh`. If you ran Waydroid on Alpine with OpenRC, that single
   report answers the project's biggest open question.
2. **A correction with a source.** If a statement in `docs/limitations.md` is out of date because
   upstream changed, open an issue with the link.
3. **A fix to a script** that makes it check more and assume less.

## What we will not accept

- Code or text that claims a compatibility layer works on a machine nobody has tested.
- Apple system images, kernel collections or kexts, in any form.
- A forked copy of Waydroid. Send the fix upstream and tell us about it.
- Removing a limitation entry because it is inconvenient. Removing it because it is fixed, with
  evidence, is exactly what we want.

## Arabic

Anything we ship in Arabic is written in Modern Standard Arabic, not Egyptian colloquial, with one name for
each action on every surface, and Windows Arabic as the reference wording for system actions. Technical names
stay untranslated. The whole rule, with the word list and the grep that catches colloquial markers, is in
[docs/arabic-writing-rule.md](docs/arabic-writing-rule.md).

## Practicalities

- Our own code is GPL-3.0. By contributing you agree it can be distributed under that licence.
- Shell scripts: `#!/bin/sh`, POSIX where possible, `set -eu`, no network calls that change state
  without saying so, and a `--dry-run` for anything that writes.
- Documentation: Markdown, one sentence per line is not required, but keep lines readable in a
  diff. Cite a URL for every external fact.
- Commit messages: say what changed and why it is true. "Fix Waydroid check" is fine; "improve
  things" is not.

## Reporting a problem with this project's claims

If you find a statement here that is wrong, that is a bug of the highest severity. Open an issue
titled `claim: <what is wrong>` with the source that contradicts it. It will be fixed before new
features are added.
