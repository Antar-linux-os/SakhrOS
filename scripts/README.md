# Scripts

All three scripts are read-first and safe by default. Two of them only read. The third changes
nothing unless you pass `--apply`.

| Script | Changes anything? | Status |
|---|---|---|
| `preflight.sh` | reads only; `--run-wine` runs a Windows binary in a temp prefix | **verified in CI on Debian 13** |
| `check-host.sh` | no, reads only | verified on Linux x86_64 |
| `waydroid-preflight.sh` | no, reads only | Alpine-era gate, kept as the record of a closed investigation |
| `waydroid-nested-session.sh` | starts labwc and leaves it running | **verified in CI** on Alpine 3.25, without Waydroid |
| `waydroid-bootstrap.sh` | only with `--apply` | **experimental, never run end to end by this project** |

## check-host.sh

```sh
sh scripts/check-host.sh
```

Reports the machine, the init system, whether the session is Wayland, the kernel options Waydroid
needs, whether a binder driver is present, the GPU, and two verdicts: `WAYDROID_READY` and
`MACOS_LAYER_AVAILABLE`. Where it cannot determine something it prints `unknown` rather than
guessing.

## waydroid-nested-session.sh

```sh
sh scripts/waydroid-nested-session.sh                  # start labwc nested in the X11 session
sh scripts/waydroid-nested-session.sh --client foot --screenshot /tmp/n.png
```

The v0.1 path: the desktop is not replaced. labwc runs as an X11 client of the running LXQt session
with software rendering, Waydroid becomes its client, and Android windows appear inside the existing
desktop. Verified in CI on Alpine 3.25 with a Wayland client and screenshots; not yet with Waydroid
itself, which needs a binder device.

## waydroid-bootstrap.sh

```sh
sh scripts/waydroid-bootstrap.sh           # show what it would do
sudo sh scripts/waydroid-bootstrap.sh --apply
```

Alpine and OpenRC only; it stops if the kernel has no binder driver, because installing packages
over a missing kernel feature wastes an evening. The init script name is discovered from
`/etc/init.d` rather than hardcoded.

If you run it, please open an issue with the machine, the output, and the memory Waydroid used.
That report is worth more to this project than any code.

## preflight.sh

```sh
sh scripts/preflight.sh              # Android and Windows verdicts
sh scripts/preflight.sh --run-wine   # also executes a Windows binary
```

The current gate, for a Debian system: the base and its release, architecture, the kernel options
Waydroid needs, whether a binder device exists, the session, Waydroid and its service unit, the
Android image, Wine and its prefix, memory, disk and GPU. Two verdicts: `ANDROID_READY` and
`WINDOWS_READY`, each with reasons. Exit 0 when both pass, 1 when a gate fails, 2 when the script
itself broke.

`.github/workflows/debian-preflight.yml` runs it on `debian:trixie` in three jobs: the Waydroid
package from backports, Wine executing a Windows binary, and labwc nested in an X server.

## waydroid-preflight.sh

```sh
sh scripts/waydroid-preflight.sh; echo "exit=$?"
```

The gate for the Android layer, run **on the system that will host it**: architecture, the kernel
options Waydroid needs, whether a binder device exists at runtime, whether the session is Wayland,
LXC, the Waydroid init script, the Android images, memory and free disk, the GPU. Exit 0 means ready,
1 means something is missing (the reasons are printed), 2 means the script itself broke.

`.github/workflows/waydroid-preflight.yml` runs it inside an `alpine:3.25` container on every push
to a `v0.1/**` branch, so the packaging facts are checked against the version we actually ship
rather than remembered.
