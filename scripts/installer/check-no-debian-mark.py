#!/usr/bin/env python3
"""check-no-debian-mark.py - fail if a Debian branding image is visible in an installer frame.

Why a colour check rather than an eyeball: the owner spotted the Debian swirl in a 1280x800 frame that I had
looked at and reported as clean, so "I looked" is not evidence. The Debian branding images carry colours our
palette does not have (the swirl's blues, #25516a and #51a1d0 among them), so counting frame pixels that match
those colours and match nothing of ours catches the mark wherever it is drawn.

It is a real check with a stated limit: it catches a colour rendering of those images, and it would not catch
one recoloured to greyscale. It prints its margin, so a human can see how close the frame came.

Usage:
  check-no-debian-mark.py FRAME.png DEBIAN_BRANDING_DIR [--max N] [--tolerance N]

Exit 0 when clean, 1 when the frame carries Debian's colours, 2 on a usage or input problem.
"""
import os
import sys

from PIL import Image

# Our own palette, from the Sakhr tokens (docs/design-tokens.md) and the installer's branding.
OUR_COLOURS = [
    "#000000", "#1c1e20", "#2c2f32", "#34373b", "#3d4146", "#b4b9bf", "#c6cbd1", "#e3e6e9", "#8f959b",
    "#232528", "#373a3f", "#e7eaed", "#d3d7db", "#767c83", "#eceef0", "#9ea3a9", "#2b2d30", "#d9dbde",
    "#b8bcc1", "#3a3d41", "#a8adb3", "#e3e5e8", "#c2c6cb", "#5c626a", "#f7f8f9", "#33363a", "#7a8189",
    "#e2e4e7", "#6f757d", "#3d4146", "#5f656d", "#cfd3d8", "#23262a", "#ffffff", "#f8f8f8", "#f0f0f0",
    "#949494", "#cdd1d6",
]


def hex_rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def saturated_colours(path, min_sat=60, min_val=40, limit=40):
    """Colours in an image that are clearly not grey, most common first."""
    try:
        image = Image.open(path).convert("RGBA")
    except Exception:
        return []
    image.thumbnail((256, 256))
    counts = {}
    for r, g, b, a in image.getdata():
        if a < 200:
            continue
        hi, lo = max(r, g, b), min(r, g, b)
        if hi < min_val or (hi - lo) < min_sat:
            continue
        key = (r // 8 * 8, g // 8 * 8, b // 8 * 8)
        counts[key] = counts.get(key, 0) + 1
    ordered = sorted(counts.items(), key=lambda kv: kv[1], reverse=True)
    return [colour for colour, _ in ordered[:limit]]


def distance(a, b):
    return max(abs(a[0] - b[0]), abs(a[1] - b[1]), abs(a[2] - b[2]))


def main(argv):
    if len(argv) < 3:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    frame_path, debian_dir = argv[1], argv[2]
    max_hits, tolerance = 120, 20
    args = argv[3:]
    while args:
        flag = args.pop(0)
        if flag == "--max":
            max_hits = int(args.pop(0))
        elif flag == "--tolerance":
            tolerance = int(args.pop(0))
        else:
            print("unknown option %s" % flag, file=sys.stderr)
            return 2

    if not os.path.isdir(debian_dir):
        print("STOP: no Debian branding directory at %s" % debian_dir, file=sys.stderr)
        return 2
    images = [os.path.join(debian_dir, n) for n in sorted(os.listdir(debian_dir))
              if n.lower().endswith((".png", ".jpg", ".jpeg", ".svg"))]
    if not images:
        print("STOP: no images in %s" % debian_dir, file=sys.stderr)
        return 2

    debian_colours = []
    for path in images:
        found = saturated_colours(path)
        if found:
            print("debian image %s carries %d saturated colours, e.g. %s"
                  % (os.path.basename(path), len(found), found[:4]))
            debian_colours.extend(found)
    if not debian_colours:
        print("STOP: the Debian images carry no saturated colour, so this check would measure nothing",
              file=sys.stderr)
        return 2

    ours = [hex_rgb(c) for c in OUR_COLOURS]
    frame = Image.open(frame_path).convert("RGB")
    hits = {}
    for r, g, b in frame.getdata():
        pixel = (r, g, b)
        if all(distance(pixel, c) > tolerance for c in debian_colours):
            continue
        if any(distance(pixel, c) <= tolerance for c in ours):
            continue
        key = (r // 8 * 8, g // 8 * 8, b // 8 * 8)
        hits[key] = hits.get(key, 0) + 1

    total = sum(hits.values())
    worst = sorted(hits.items(), key=lambda kv: kv[1], reverse=True)[:5]
    print("frame %s: %d pixels match a Debian branding colour and none of ours (limit %d)"
          % (os.path.basename(frame_path), total, max_hits))
    if worst:
        print("worst offenders: %s" % (worst,))
    if total > max_hits:
        print("DEBIAN_MARK=present")
        return 1
    print("DEBIAN_MARK=absent")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
