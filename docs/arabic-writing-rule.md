# Arabic we write in SakhrOS

The rule, in the owner's words and in his order: **Modern Standard Arabic, not Egyptian colloquial.**

It applies to every Arabic string we author, on every surface: the Calamares overlay and its branding, the
desktop theme's own strings, the store, and these docs. It is a standing decision, not a style preference for
one file.

## One name per action

The same action gets the same Arabic word everywhere. A person who learns the word for "install" in the
installer must meet the same word in the store and in the settings window.

| Action | Arabic we use | Not |
| --- | --- | --- |
| install | تثبيت | تنزيل (that is download), تركيب |
| cancel | إلغاء | إلغه, كانسل |
| next / back | التالي / رجوع | بعدين, ارجع |
| close | إغلاق | اقفل |
| continue | متابعة | كمل |
| settings | الإعدادات | الضبط (fine in prose, not as a label) |
| file / folder | ملف / مجلد | فايل, فولدر |

Technical names are not translated and are not transliterated: `apk`, `nmcli`, `GNOME`, `Wine`, `RAID`,
`swap` stay as they are. The one exception is a name the owner has himself written in Arabic: the installer
program is **كَلفارِس**, with that spelling and no other, wherever it appears.

## Where the wording comes from

For system actions - the verbs a person meets in a dialog - **Windows Arabic is the reference**. It is the
Arabic most of our users already read every day, so a menu that matches it needs no learning. Where Windows
has no equivalent, take the wording from the GNOME Arabic translation rather than inventing one.

## Colloquial markers to search for before committing

`مش`, `كمان`, `عايز`, `بتاع`, `دوس`, `خالص`, `لسه`, `حاجة`, `كده`, `اللي`, `هيعمل`, `هتكون`, `دي`. None of
these belong in a string we ship. The Calamares overlay was checked against this list on 2026-12-15 and had
none; the check is cheap enough to repeat:

    grep -cE 'مش |كمان|عايز|بتاع|دوس|خالص|لسه|حاجة|كده|اللي|هيعمل|هتكون|دي ' scripts/installer/ar-flow.ts

## Not in scope

The Antar shell's Arabic sweep belongs to that repository's own agent. That shell is not part of SakhrOS, and
its wording does not transfer here.

## Arabic we render outside GNOME and Calamares becomes artwork

A tool that does not shape Arabic will draw isolated letters in the wrong order and call it text. The boot splash
did exactly that on 2026-12-15: ImageMagick's `-annotate` produced ص خ ر standing apart and left to right, which is
wrong twice, and it was the first thing a person would see on the image.

The rule: if the tool cannot shape Arabic, do not give it the string. Render the word once with a shaper that can -
`convert pango:'<span font="Noto Sans Arabic 140">صخر</span>'` uses Pango and shapes correctly - look at the result
at full size, and put the resulting image into the layout. The Latin text around it can stay text.

That applies to anything outside GNOME and Calamares: boot splash, docs images, marketing frames, icons.
