# The Windows layer (Wine)

Status: **Wine installs on Debian 13 and executes a Windows binary headlessly, proven in CI.** No
real Windows application has been run in the desktop yet.

## What Wine is

Wine implements the Windows API on Linux: it loads PE binaries and provides its own implementations of
the DLLs they expect, so a Windows program runs as an ordinary Linux process. No emulator, no virtual
machine. It is the oldest and most mature compatibility layer this project uses.

## What our base provides today (measured 2026-12-14)

| Item | State | Evidence |
|---|---|---|
| `wine` in Debian 13 (trixie, stable) | **10.0~repack-6** | api.ftp-master.debian.org/madison |
| `wine` in testing/unstable | 11.0~repack-3 | same |
| Installed size | **measured by the CI job** (`dpkg-query -W -f='${Installed-Size}' wine64`), not estimated here | `debian-preflight.yml`, `wine` job |
| `wine --version` on the base | **proven in CI** | the same job |
| A Windows binary executing headlessly | **proven in CI**: `wine cmd /c echo` returns its output with no display, `WINE_EXEC=ok` | `scripts/preflight.sh --run-wine` |

### Why Debian makes this easier

On the Alpine base, Wine was a community package built against musl, and the whole class of
"prebuilt Windows software expects glibc" problems sat underneath it. On Debian, Wine is a first-class
package on the base we ship. That is the concrete reason the owner moved the base.

### What is still not claimed

- **32-bit Windows applications.** The CI proof is 64-bit execution. Debian's `wine32` needs i386
  multiarch enabled, and that has not been tested here.
- **.NET applications.** Wine's mono is fetched by Wine itself on first use; nothing in this project
  has tested a .NET application.
- **GPU-heavy applications.** They depend on a working Vulkan/OpenGL path; on old hardware they fall
  back to software rendering.

## How it is proved

`scripts/preflight.sh` reports `WINE=installed`, its version and whether a prefix exists. With
`--run-wine` it executes a trivial Windows binary in a throwaway prefix and reports `WINE_EXEC=ok` or
`WINE_EXEC=failed`.

The `wine` job in `.github/workflows/debian-preflight.yml` installs the package on `debian:trixie`,
records the version and the installed size, runs the preflight with `--run-wine`, and fails if
`WINE_EXEC=ok` is absent. Windows code actually executing on our base, not a package-presence check.

## What "done" looks like for this layer

1. A named, freely available Windows application installs and runs in the desktop, with a frame.
2. A `.exe` opened from the file manager runs, and the application appears in the launcher.
3. What does not work is listed: 32-bit, .NET, GPU-heavy.
4. The ISO budget decision is made: what ships, what is fetched.
