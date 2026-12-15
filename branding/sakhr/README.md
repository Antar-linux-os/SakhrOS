# Calamares branding: `sakhr`

The installer's look, as a Calamares branding component. Calamares reads `branding.desc` plus the images it
names; `settings.conf` selects the component with `branding: sakhr`.

Everything here is taken from the Sakhr desktop's own files, not redrawn. Sources below were read from
`Antar-linux-os/Sakhr` at commit `c5d6d235f42516836ca9404ee1819cb0ea11fad9` (2026-12-12).

## Files

| File | Source | How it is used |
| --- | --- | --- |
| `palm.png` | `data/logo.png` (blob `27db5553`), 151x151 PNG, white on transparent | `productLogo` and `productIcon`; Calamares draws it in an 80x80 label at the top of the sidebar |
| `wallpaper.jpg` | `data/wallpaper.jpg` (blob `620c6f50`), 312x312 JPEG, grey emblem on its own black field | `productWelcome`, the picture on the welcome page |
| `branding.desc` | written here | product name, version, URLs, sidebar colours |
| `stylesheet.qss` | written here | one rule: the font family |

Both images are byte-for-byte the repository files. `sha256`:

    palm.png       1dea12cb36094f1387e231a21b27abd089cb0aadc0e3c587772f503adfaf98fa
    wallpaper.jpg  f71387cc25ee787b32c4f809612979c7060f25d7874ec77fd0c2da7cab66071c

## Palette

The four sidebar colours are the desktop's tokens, not new values:

| `branding.desc` key | Value | Token in `docs/design-tokens.md` |
| --- | --- | --- |
| `SidebarBackground` | `#1c1e20` | `panel-bg` |
| `SidebarBackgroundCurrent` | `#2c2f32` | `start-btn-bg` |
| `SidebarText` | `#c6cbd1` | `task-label` |
| `SidebarTextCurrent` | `#e3e6e9` | `clock-time` |

The older AntarLinuxOS palette (`#000000`, `#FFFFFF`, `#B08D3F`, in
`AntarOS-/antarlinux-kit/overlay/usr/share/antarlinux/branding/README.txt`) is **not** used: it belongs to the
previous distribution's branding, and its `logo.svg` in that repository is a placeholder shield, not the palm.

## Font

`src/core/theme.cpp`, `arabicFont()`: `"Noto Sans Arabic UI"`, then `"Noto Sans Arabic"`. `stylesheet.qss`
repeats that list because Calamares has no branding key for a font. The families come from the Debian package
`fonts-noto-core`; no font file is copied into this directory.

Measured, and it matters for honesty: Debian's `fonts-noto-core` ships `NotoSansArabic-Regular.ttf` and
`NotoSansArabic-Bold.ttf` only - family **"Noto Sans Arabic"**. The `UI` variant the theme asks for first is
not in the package, so on a stock trixie the second family is what renders. `fc-match` prints
`NotoSans-Regular.ttf: "Noto Sans"` for the `UI` name, which is fontconfig falling back to the Latin family,
not an Arabic one. The installer job prints both matches and every Arabic family the system offers
(`FONT_MATCH_UI=`, `FONT_MATCH_AR=`, `AR_FAMILY=`) so this is recorded rather than assumed.

## Slideshow

Calamares requires a `slideshow` key and refuses to start without one: run 49473561107 died with
`ERROR: FATAL ... key not found: slideshow` and both frames came back blank. The key takes a list of pictures
as well as a QML file, so the desktop artwork is the slide - no QML, nothing drawn here.

## What is missing, and is therefore not faked

- **No vector mark.** The palm exists as a 151x151 PNG. That is enough for the 80x80 sidebar label and the
  window icon, and nothing here scales it up. A crisp mark at 256px or larger, or an SVG, has to come from the
  owner.
- **No full-size wallpaper.** The artwork is 312x312. It is used at its own size on the welcome page and is not
  stretched to fill a screen; the installer has no full-bleed background image for that reason.
- **No dedicated welcome picture.** Calamares' welcome page wants a wide image (Debian's is 457x300). The
  desktop's square artwork is used as it is, so the page shows a black square with the emblem rather than a
  composed layout. A wide version would be a new asset, not a redraw of this one.

## Licence

The Sakhr repository is MIT (`Antar-linux-os/Sakhr`, `LICENSE`). The artwork is the owner's own.
