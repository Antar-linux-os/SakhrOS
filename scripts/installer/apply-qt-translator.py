#!/usr/bin/env python3
"""apply-qt-translator.py - add Qt's own translations to Calamares' startup.

Calamares installs a translator for its own catalogue only, so Qt's own strings - QMessageBox and
QFileDialog buttons, and the buttons QDialogButtonBox builds for a widget - stay English whatever
Calamares catalogue is installed. This inserts a small block into src/calamares/CalamaresApplication.cpp
that loads qtbase_<locale> from Qt's translations directory.

What this does NOT fix, measured on Calamares 3.3.14: the Back / Next / Cancel buttons of the main window
are QPushButtons created in CalamaresWindow.cpp, with their text taken from
QCoreApplication::translate( CalamaresWindow::staticMetaObject.className(), "&Next", "@button" ). That
context is an expression, not a string literal, so lupdate never extracts those calls and no catalogue in
any language contains them. Fixing them is a separate change in CalamaresWindow.cpp (issue #27).

Why a script and not only a patch file: a context patch against Debian's source failed one of its two
hunks silently the first time (the build still succeeded, so the only symptom was a missing log line and
buttons still in English). Inserting between known anchors fails loudly instead, and the same script
writes a patch file we can send upstream later if the owner says so.

Usage: apply-qt-translator.py PATH/TO/src/calamares/CalamaresApplication.cpp [PATCH_OUT]
Exit: 0 when the change is in place, 1 when the file does not look like what we expect.
"""
import sys

INCLUDES = """#include <QLibraryInfo>
#include <QLocale>
#include <QTranslator>
"""

BLOCK = """
    // SakhrOS: also load Qt's own translations, so Qt's standard strings - the buttons of
    // QDialogButtonBox (Back / Next / Cancel) among them - follow the chosen language. Calamares
    // upstream installs a translator for its own catalogue only.
    {
        static QTranslator s_qtTranslator;
        const QString localeName = QLocale().name();
        const QString translationsDir = QLibraryInfo::path( QLibraryInfo::TranslationsPath );
        const QStringList candidates { QStringLiteral( "qtbase_" ) + localeName,
                                       QStringLiteral( "qtbase_" ) + localeName.left( 2 ) };
        bool loaded = false;
        for ( const QString& candidate : candidates )
        {
            if ( s_qtTranslator.load( candidate, translationsDir ) )
            {
                QCoreApplication::installTranslator( &s_qtTranslator );
                cDebug() << "Loaded Qt translation" << candidate << "from" << translationsDir;
                loaded = true;
                break;
            }
        }
        if ( !loaded )
        {
            cDebug() << "No Qt translation found for" << localeName << "in" << translationsDir;
        }
    }
"""

ANCHOR = "    Calamares::installTranslator();\n"
MARK = "Loaded Qt translation"


def main():
    if len(sys.argv) < 2:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    path = sys.argv[1]
    patch_out = sys.argv[2] if len(sys.argv) > 2 else None

    original = open(path, encoding='utf-8').read()
    if MARK in original:
        print('already patched: %s' % path)
        return 0
    if ANCHOR not in original:
        print('STOP: no "Calamares::installTranslator();" line in %s' % path, file=sys.stderr)
        return 1

    text = original.replace(ANCHOR, ANCHOR + BLOCK, 1)
    # Includes go after the last Qt include at the top, which is where the file already groups them.
    if '#include <QTranslator>' not in text:
        marker = '#include <QTimer>\n'
        if marker in text:
            text = text.replace(marker, marker + INCLUDES, 1)
        else:
            text = text.replace('#include <QDir>\n', '#include <QDir>\n' + INCLUDES, 1)

    open(path, 'w', encoding='utf-8').write(text)
    print('patched %s' % path)

    if patch_out:
        import difflib
        diff = difflib.unified_diff(
            original.splitlines(keepends=True), text.splitlines(keepends=True),
            fromfile='a/src/calamares/CalamaresApplication.cpp',
            tofile='b/src/calamares/CalamaresApplication.cpp')
        with open(patch_out, 'w', encoding='utf-8') as fh:
            fh.writelines(diff)
        print('patch written to %s' % patch_out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
