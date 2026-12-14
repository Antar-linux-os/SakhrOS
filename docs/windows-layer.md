# The Windows layer (Wine)

Status: **Wine resolves on our Alpine version and runs a Windows binary headlessly, proven in CI.**
No real Windows application has been run in the desktop yet.

## What Wine is

Wine implements the Windows API on Linux: it loads PE binaries and provides its own implementations of
the DLLs they expect, so a Windows program runs as an ordinary Linux process. It is not an emulator
and not a virtual machine. It is the oldest and most mature compatibility layer this project uses,
which is why the Windows pillar is engineering rather than research.

## What our base provides today (measured 2026-12-14)

| Item | State | Evidence |
|---|---|---|
| Wine in the repositories we ship | **`wine` 11.21-r0 in Alpine v3.25 community** - not edge-only | Alpine v3.25 APKINDEX, community/x86_64 |
| Installed size | **501 MB** - the largest single package in the project | same index |
| Wine's Gecko (embedded HTML) | `wine_gecko` 2.47.4, 54 MB | same index |
| `wine-mono` | **not packaged** for v3.25 or edge | both indexes checked |
| `winetricks` | **not packaged** for v3.25 or edge | both indexes checked; upstream ships a script |
| `mono` (the runtime, not Wine's mono) | `mono` 6.14.1, 250 MB, if a .NET application needs it | v3.25 community |
| `wine --version` and a headless Windows binary | **proven in CI**: the version prints, and `wine cmd /c echo` returns its output with no display | the `wine` job in `.github/workflows/waydroid-preflight.yml` |

### The corrections this table makes

1. **Wine is in v3.25 community, not only edge.** Better than expected: no edge repository has to be
   mixed into a stable base.
2. **`wine-mono` and `winetricks` are not Alpine packages.** Wine fetches its own mono on first use,
   and `winetricks` is an upstream shell script. Neither is a blocker, but neither belongs in a
   package list as if it were.

### The cost, stated plainly

501 MB installed, before any application, before the prefix (a few hundred MB more), and before the
Android layer's 1.0 GB of images. The ISO budget is the real constraint on this pillar, which is why
the roadmap treats it as its own step with its own decision.

## What it needs from the host

- 64-bit x86 Linux (we have it).
- A writable prefix; `WINEPREFIX` puts it anywhere.
- For 32-bit Windows applications, a Wine build with 32-bit support. **Unverified on Alpine's
  package**: the CI proof is 64-bit execution only, and that is the honest limit of the claim.
- For GPU-heavy applications, a working Vulkan/OpenGL path; old hardware falls back to software.

## How it is proved

`scripts/waydroid-preflight.sh` reports `WINE=installed`, its version and whether a prefix exists.
With `--run-wine` it also executes a trivial Windows binary in a throwaway prefix and reports
`WINE_EXEC=ok` or `WINE_EXEC=failed`.

The `wine` job in CI installs the package on Alpine 3.25, records the version and installed size, runs
the preflight with `--run-wine`, and fails if `WINE_EXEC=ok` is absent. That is Windows code actually
executing on our base, not a package-presence check.

## What "done" looks like for this layer

1. A named, freely available Windows application installs and runs in the desktop, with a frame.
2. A `.exe` opened from the file manager runs under Wine, and the application appears in the launcher.
3. What does not work is listed: 32-bit applications, .NET applications, GPU-heavy applications.
4. The ISO budget decision is made: what ships, what is fetched.
