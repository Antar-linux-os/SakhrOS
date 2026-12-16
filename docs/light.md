# The light edition

The same desktop as the home image, chosen for the machine the owner actually has: a laptop-class box with a SiS
330 graphics chip, 768 MB to 1 GB of RAM, and an 8 GB disk. One build script produces both editions; the edition is
an environment variable, not a fork.

    sh scripts/iso/build.sh                       # home, the default
    SAKHR_EDITION=light sh scripts/iso/build.sh   # light

The workflow builds both on every push that touches `iso/**` or `scripts/iso/**`, as two jobs, and each uploads its
own artifact (`sakhr-iso-home`, `sakhr-iso-light`).

## How the two can never be confused

- The ISO's filename carries the edition: `SakhrOS-home-amd64.hybrid.iso`, `SakhrOS-light-amd64.hybrid.iso`.
- The ISO's volume label carries it too: `SAKHROS_V01` for home, `SAKHROS_LIGHT` for light.
- Inside the image, `/etc/sakhros-edition` reads `light`, and `/etc/os-release` carries `VARIANT_ID=light`. Both are
  asserted by the build hook, so an image that lost its marker fails the build instead of shipping.

## What the light edition drops, and why

- **Wine and wine64.** 742 MB of libwine. The owner's decision on 2026-12-16: this edition is for people moving off
  Windows who want the desktop, not for running Windows programs, and a 768 MB machine cannot run them usefully
  anyway. This is a decision, not an omission. If you want Wine, use the home image.
- **Kate.** The editor pulls in the KParts stack for something konsole and dolphin already cover.

Firefox stays (a browser is not optional) and so does `plasma-workspace-wallpapers`: on the 64ebacf image,
plasmashell ran with a full process list and painted nothing without it, so those 129 MB buy a desktop that draws.

## The SiS 330 driver

Debian removed `xserver-xorg-video-sis` in 2013 as unmaintained, and no archive package replaces it, so the light
edition carries its own: `iso/packages/xserver-xorg-video-sis_0.12.0.3+xlibre-1_amd64.deb`, built unpatched from the
XLibre fork of xf86-video-sis against Debian 13's Xorg 21.1 by the `sis driver probe` workflow
(`.github/workflows/sis-driver.yml`), which is also the recipe to rebuild it.

The build does not trust a package list. The hook asserts that `/usr/lib/xorg/modules/drivers/sis_drv.so` exists in
the image, is at least 1 MiB, resolves all its libraries, and that the package's own state says installed.

Licence: BSD-3-clause, Copyright (C) 2001-2005 Thomas Winischhofer. Binary redistribution requires the notice, so the
upstream `COPYING` ships as `/usr/share/doc/xserver-xorg-video-sis/copyright` inside the image, and the build asserts
that file is there.

## Fitting an 8 GB disk

Calamares refuses to start below its own storage requirement, and Debian's default is far above 8 GB. The light
edition writes its own `welcome.conf` with `requiredStorage: 5.0` and `requiredRam: 0.5`, and the build asserts both
values are in the image. Whether 5.0 is honest is not a matter of opinion: the light walk installs to an 8 GB disk
and the measured installed size goes here, next to the number that has to cover it.

## Measurements

| what | home | light |
| --- | --- | --- |
| ISO | 1,295,843,328 bytes | filled after the light walk |
| installed size | 3.5 GB on an 18 GB root | filled after the light walk |
| idle RAM, booted install | 1137 MiB in a 1.2 GB VM | filled after the light walk |
