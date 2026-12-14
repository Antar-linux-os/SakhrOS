# Runbook: Waydroid on a booted system

**Status: untested. No machine has run this yet, so there is no frame and no `waydroid status` output
to show.** This is the procedure to run, written so that the first person to do it produces evidence
instead of a story. When it has been run, this page gets the frame, the outputs and a status line that
says what actually happened.

CI proves the parts that do not need hardware (the packages, the OpenRC service, the nested
compositor). It cannot prove this: a container has no binder device, so `waydroid init` cannot run
there.

## What you need

- A booted SakhrOS/AntarLinuxOS base with the LXQt session on X11 running.
- Root, through `doas`.
- Network for the Android images (~1.0 GB: 847 MB system + 190 MB vendor), **or** the two images
  already on the USB stick (see "Offline path").
- About 4 GB of free space under `/var/lib/waydroid`.

## Step 1 - packages

```sh
doas apk add waydroid waydroid-openrc
```

## Step 2 - the service

```sh
doas rc-update add waydroid-container default
doas rc-service waydroid-container start
```

The service name is `waydroid-container`; it is verified in CI on Alpine 3.25, not guessed.

## Step 3 - binder, before anything else

```sh
ls -l /dev/binder /dev/hwbinder /dev/vndbinder 2>&1
ls -l /dev/binderfs 2>&1
sh scripts/waydroid-preflight.sh
```

The kernel we ship has `CONFIG_ANDROID_BINDER_IPC=y` and `CONFIG_ANDROID_BINDERFS=y`, so the driver
is there. **Whether the device node exists at runtime is the unproven part.** If the preflight says
`BINDER=no`, stop here and open an issue with its output: everything after this step fails without it.

## Step 4 - the nested compositor

Waydroid needs a Wayland session; v0.1 does not replace the desktop, so labwc runs inside the existing
X11 session:

```sh
sh scripts/waydroid-nested-session.sh
export WAYLAND_DISPLAY=wayland-0
```

It prints `WAYLAND_DISPLAY=wayland-0` when the socket exists. This mechanism is proven in CI on Alpine
3.25 (labwc nested in an X server, a Wayland client rendered, screenshots of both).

## Step 5 - the Android image

```sh
doas waydroid init
```

Run `waydroid init --help` first and use the flags it prints; the CI log of the `waydroid preflight`
job carries the help text of the exact version we package (1.6.3), so the flags are known rather than
remembered.

### Offline path

If the images are already on the USB stick, put them where Waydroid expects them and skip the
download:

```sh
doas mkdir -p /var/lib/waydroid/images
doas cp /path/to/system.img /var/lib/waydroid/images/system.img
doas cp /path/to/vendor.img /var/lib/waydroid/images/vendor.img
```

Then run `waydroid init` with the local-image option from its help text. **Unverified:** the exact
flag for a local image set has not been confirmed on 1.6.3 by this project yet.

## Step 6 - the session, and an Android window

```sh
export WAYLAND_DISPLAY=wayland-0
doas waydroid session start &
sleep 10
doas waydroid prop set persist.waydroid.multi_windows true
waydroid session stop
waydroid session start &
sleep 10
waydroid app launch com.android.settings
```

Multi-window mode is what makes the Android window a toplevel of labwc rather than a full-screen
Android surface.

## Step 7 - the evidence to attach to issue #10

```sh
waydroid status
free -h
sh scripts/waydroid-preflight.sh
WAYLAND_DISPLAY=wayland-0 grim /tmp/android-window.png     # the Android window
import -display :0 -window root /tmp/desktop.png           # the desktop it sits in
```

Attach both images and the three command outputs. **The frame is the point**: an Android window in our
desktop, with our decorations, next to a native window, is the thing v0.1 has to be able to show.

## Failure modes, and what each one means

| Symptom | Likely cause | What to do |
|---|---|---|
| `Failed to load binder driver` | no binder device at runtime | stop, report step 3 output; this is the unproven item |
| `waydroid init` cannot reach the OTA server | no network, or the images were expected offline | use the offline path, or check DNS |
| `waydroid session start` exits immediately | no Wayland socket in `WAYLAND_DISPLAY` | re-run step 4 and confirm the socket path |
| Android window opens full-screen inside labwc, not as a window | multi-window property not applied | re-run step 6 in the order written; the property needs a session restart |
| Everything works but is slow | software rendering (`ro.hardware.egl=swiftshader`) | record it as the honest result for that machine |
