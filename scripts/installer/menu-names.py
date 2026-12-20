#!/usr/bin/env python3
"""Give the six desktop entries a person meets an Arabic name.

Measured on 88762dd, the published light image: these six read English in an Arabic menu because their
Name[ar] is empty. Vim is deliberately left alone - it is Vim.
"""
import sys

NAMES = {
    "install-debian.desktop": "تثبيت صخر",
    "nm-connection-editor.desktop": "إعدادات الشبكة المتقدمة",
    "xfce4-color-settings.desktop": "ملفات تعريف الألوان",
    "xfce4-mime-settings.desktop": "التطبيقات الافتراضية",
    "org.xfce.mousepad-settings.desktop": "إعدادات محرر النصوص",
    "xarchiver.desktop": "مدير الأرشيف",
}
DIR = "/usr/share/applications"

bad = 0
for fname, arabic in NAMES.items():
    path = "%s/%s" % (DIR, fname)
    try:
        with open(path, encoding="utf-8") as fh:
            lines = fh.read().splitlines()
    except FileNotFoundError:
        print("MENU_NAME_NO_FILE: %s" % path, file=sys.stderr)
        bad = 1
        continue
    out, done = [], False
    for line in lines:
        if line.startswith("Name[ar]="):
            out.append("Name[ar]=%s" % arabic)
            done = True
        else:
            out.append(line)
        if line.startswith("Name=") and not done:
            out.append("Name[ar]=%s" % arabic)
            done = True
    if not done:
        print("MENU_NAME_NO_NAME_KEY: %s" % path, file=sys.stderr)
        bad = 1
        continue
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(out) + "\n")
    print("MENU_NAME=%s %s" % (fname, arabic))

sys.exit(bad)
