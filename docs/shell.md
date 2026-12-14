# Layer 3: the desktop shell

Status: **design only.** Nothing in this document is implemented in this repository. The shell is
expected to be built on the sibling Sakhr project rather than from zero, because a working Arabic
panel, menu, settings application and file manager already exist there for AntarLinuxOS.

This is the layer that makes SakhrOS a product rather than a pile of containers, and it is also
the layer where the project's promise is easiest to overstate. So it starts with what a unified
shell can and cannot do.

## What "unified" can mean, and cannot

| Property | Native apps | Android apps (Waydroid multi-window) | macOS apps (xnulinux) |
|---|---|---|---|
| One window per application window | yes | yes | **no** - one framebuffer for the whole session |
| Our decorations, focus rules, workspaces | yes | yes | no |
| One launcher entry per app | yes | yes | no - one entry for the macOS session |
| Shared keyboard shortcuts | yes | yes | only what the framebuffer forwards |
| Our theme | yes | Android theme only | macOS theme only |
| Copy and paste between sources | yes | partial, through the container's clipboard bridge | no |

Two of three sources can be unified properly. The third cannot, on any architecture, with
xnulinux as it is built today - see [macos-layer.md](macos-layer.md). A shell that pretends
otherwise would be lying in its taskbar.

## The compositor

A wlroots-family Wayland compositor, in the shape Sway demonstrates: one process owns the DRM/KMS
outputs, the seats, the focus policy and the surfaces. On top of that, our own policy layer:

- **window list**: one list, whatever the surface came from;
- **focus**: last-focused, alt-tab across all sources, per-workspace;
- **decoration**: server-side frames for clients that do not draw their own, so an Android window
  and a native window get the same border;
- **shortcuts**: a single keymap, so Super+E opens the file manager regardless of which application
  is focused.

Why Wayland and not X11: because Waydroid needs a Wayland session to present Android windows as
real windows, and because a nested compositor is a box inside a box. This is the project's central
engineering decision and it is recorded in [android-layer.md](android-layer.md).

## The launcher

One index, three sources merged:

1. freedesktop `.desktop` entries from the native system;
2. Waydroid's installed Android applications, queried from the container;
3. our own applications (settings, store, installer).

One search field, one result list, one behaviour on click: ask the compositor for a window. Each
entry carries a badge saying where it came from, because a user is entitled to know whether an
application is native or inside a container.

## Files

The file manager is a native application over the Linux filesystem. It does not browse inside the
Android container; that is Android's own file manager, launched as an Android application. We will
not pretend a single tree exists, and we will not build a virtual union filesystem in the first
version - it is a large amount of work that fails in confusing ways.

## Look and feel

The owner's condition is that it looks good. "Good-looking" and "cheap to draw" still pull against
each other, and the resolution is the one already established in the sibling project: no
transparency by default, no compositor effect that costs a frame, animation that can be switched
off entirely, and a look that does not resemble the toolkit it is built on. SakhrOS targets
modern machines, but a desktop that feels slow never looks good.

Theming across sources: our own applications and the shell follow our theme completely. Android
applications follow Android theming. macOS applications follow macOS. A consistent frame around
each is achievable; a single visual language is not.

## Single install

One image, one installer, one first-run. Not "install a distribution, then configure a container,
then load a kernel module". The installer prepares the Android container, and the user's first
Android application opens without a terminal. A macOS layer, if it ever ships, follows the same
rule or it does not ship.

This is Phase 4 and it is the hardest part to get right, because it is where every assumption
above meets a real machine.

## Reference projects

- **Sway / wlroots** - compositor structure, protocol coverage, and how to keep policy separate
  from mechanism.
- **Wawona** - a Wayland compositor running on macOS: the mirror image of the surface problem.
- **Waydroid multi-window** - the Android-to-Wayland boundary we depend on.
- **Sakhr** - our own shell work for AntarLinuxOS: panel, menu, quick settings, file manager.

We study and integrate; we do not fork them.
