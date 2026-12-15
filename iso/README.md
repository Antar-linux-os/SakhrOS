# The image

`scripts/iso/build.sh` builds one bootable ISO with Debian's live-build: Debian trixie, the packages in
`packages.list`, our Calamares branding, and our desktop applied inside the image by a chroot hook so the live
session starts as our desktop rather than as stock GNOME.

No Waydroid inside. The Android layer is a hardware item now: it needs a binder device and a booted system, which
is what S4 in `docs/roadmap.md` says.

The build runs in `.github/workflows/iso.yml`, in a privileged Debian container because live-build mounts loop
devices and bind-mounts `/proc`, `/sys` and `/dev` inside the chroot. It reports `ISO_MIB`, `SQUASHFS_MIB`, the
number of installed packages and the ten largest ones, so the size can be stated with its contents rather than
guessed at.
