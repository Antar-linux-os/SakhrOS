# Scripts

All three scripts are read-first and safe by default. Two of them only read. The third changes
nothing unless you pass `--apply`.

| Script | Changes anything? | Status |
|---|---|---|
| `check-host.sh` | no, reads only | verified on Linux x86_64 |
| `xnulinux-check.sh` | no, reads only | verified on Linux x86_64 (where it correctly fails) |
| `waydroid-preflight.sh` | no, reads only | verified on Linux x86_64 (correctly reports not ready) and in the Alpine CI job |
| `waydroid-bootstrap.sh` | only with `--apply` | **experimental, never run end to end by this project** |

## check-host.sh

```sh
sh scripts/check-host.sh
```

Reports the machine, the init system, whether the session is Wayland, the kernel options Waydroid
needs, whether a binder driver is present, the GPU, and two verdicts: `WAYDROID_READY` and
`MACOS_LAYER_AVAILABLE`. Where it cannot determine something it prints `unknown` rather than
guessing.

## xnulinux-check.sh

```sh
sh scripts/xnulinux-check.sh; echo "exit=$?"
```

The gate for the macOS layer: arm64, 4K pages, PAC, 16 GB of RAM, and whether a kernel collection
is present. On x86_64 it fails on the first check, which is the honest answer for this project's
target.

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
