# Scripts

All three scripts are read-first and safe by default. Two of them only read. The third changes
nothing unless you pass `--apply`.

| Script | Changes anything? | Status |
|---|---|---|
| `check-host.sh` | no, reads only | verified on Linux x86_64 |
| `xnulinux-check.sh` | no, reads only | verified on Linux x86_64 (where it correctly fails) |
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
