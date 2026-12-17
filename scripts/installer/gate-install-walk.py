#!/usr/bin/env python3
"""Unattended install walk for a SakhrOS image - the half of the gate that runs Calamares to the end.

gate-install.py proves the image has what an install needs. This proves an install actually happens:
it logs in on the serial console as the live account, starts X and Calamares, walks the pages the way
a person would (erase disk, name the machine, set a password), presses تثبيت, waits for the installer to
report success, then cold-boots the installed disk with no ISO attached, logs in as the account the
installer created, and reads the identity that disk carries.

It fails on anything short of that. The published v0.1.0-pre image got as far as job 11 of 40 and died
at unpackfs; this walk exists so a dialog, a stopped job or a missing page is a red gate instead of a
photograph nobody looked at.

Usage: python3 gate-install-walk.py IMAGE.iso [WORKDIR]
Needs qemu-system-x86, qemu-img and the vncdotool python package.
"""
import base64
import os
import re
import socket
import subprocess
import sys
import time

from vncdotool import api

SERIAL_PORT = 4445
# On a host where qemu lives in a chroot, the monitor socket has to be named the way the host sees it; the launcher
# that starts qemu translates it back. Everything else in this file is path-agnostic.
MONITOR = os.environ.get("GATE_MONITOR", "/tmp/gate-walk-monitor.sock")
QEMU = os.environ.get("GATE_QEMU", "qemu-system-x86_64")
QEMU_IMG = os.environ.get("GATE_QEMU_IMG", "qemu-img")
SCREEN = "/tmp/gate-walk-screen.png"
SCREEN_W = 1280
SCREEN_H = 800

# Page geometry of Calamares at 1280x800 with matchbox placing the window, measured on 2026-12-15 by walking the
# 6a0b6cc image by hand and reading the frames back. The window fills the screen and carries a title bar, so the
# footer sits at y=776 and the page content starts about 22 px lower than it did on the unmanaged fullscreen run.
NEXT = (1135, 776)
NEXT_WELCOME = (1135, 776)
MAP_EGYPT = (771, 204)          # measured: the click put the marker on Cairo and the locale became Africa/Cairo
ERASE_DISK = (211, 108)         # measured on the partition page of the same run
# The user page, measured on the same layout (frame wm-p5-users.png): every field sits 13-23 px lower than on the
# unmanaged run because the title bar pushes the page down.
FIELD_NAME = (303, 84)
FIELD_LOGIN = (303, 161)
FIELD_HOST = (303, 238)
FIELD_PASS = (403, 313)
FIELD_PASS2 = (506, 313)

LIVE_USER = "user"
LIVE_PASS = "live"
NEW_USER = "sakhr"
NEW_FULL = "Sakhr User"
NEW_HOST = "sakhr-pc"
NEW_PASS = "Sakhr-Gate-2026"


class Guest:
    """One QEMU guest with a serial console on a TCP socket and a monitor on a unix socket."""

    def __init__(self, disk, iso=None, memory=1600, cpus=2):
        self.srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.srv.bind(("127.0.0.1", SERIAL_PORT))
        self.srv.listen(1)
        if os.path.exists(MONITOR):
            os.unlink(MONITOR)
        cmd = [
            QEMU, "-m", str(memory), "-smp", str(cpus), "-cpu", "max", "-machine", "q35",
            "-drive", "file=%s,if=virtio,format=qcow2" % disk,
            "-device", "virtio-vga", "-device", "qemu-xhci", "-device", "usb-tablet",
            "-display", "none", "-vnc", "127.0.0.1:2",
            "-monitor", "unix:%s,server,nowait" % MONITOR,
            # qemu is the client here: this script already listens on SERIAL_PORT. With ",server" qemu tried to
            # bind the same port, failed with "Address in use", and died, so the walk waited for a connection that
            # could never come. This line is why the walk had never reached a single page.
            "-serial", "tcp:127.0.0.1:%d" % SERIAL_PORT,
        ]
        if iso:
            cmd += ["-cdrom", iso, "-boot", "order=d"]
        else:
            cmd += ["-boot", "order=c"]
        self.proc = subprocess.Popen(cmd)
        self.srv.settimeout(15)
        try:
            self.conn, _ = self.srv.accept()
        except OSError:
            code = self.proc.poll()
            raise SystemExit("qemu did not connect to the serial port within 15 s (exit code %s); its own message "
                             "is above this traceback" % code)
        self.conn.setblocking(False)
        self.buf = b""

    def pump(self, seconds):
        end = time.time() + seconds
        while time.time() < end:
            try:
                data = self.conn.recv(65536)
            except BlockingIOError:
                time.sleep(0.2)
                continue
            except OSError:
                break
            if not data:
                break
            self.buf += data
        return self.buf

    def wait_for(self, pattern, timeout):
        end = time.time() + timeout
        while time.time() < end:
            self.pump(2)
            if re.search(pattern, self.buf.decode("utf-8", "replace")):
                return True
        return False

    def send(self, text):
        self.conn.sendall(text.encode())

    def run(self, command, marker="GATE_DONE", timeout=120):
        self.buf = b""
        self.send(command + "; echo %s\r" % marker)
        if not self.wait_for(marker, timeout):
            return None
        return self.buf.decode("utf-8", "replace")

    def monitor(self, command):
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.connect(MONITOR)
        time.sleep(0.2)
        try:
            s.recv(65536)
        except OSError:
            pass
        s.sendall((command + "\n").encode())
        time.sleep(0.3)
        try:
            s.recv(65536)
        except OSError:
            pass
        s.close()

    def stop(self):
        try:
            self.monitor("quit")
        except OSError:
            pass
        try:
            self.proc.wait(timeout=30)
        except subprocess.TimeoutExpired:
            self.proc.kill()
        for sock in (self.conn, self.srv):
            try:
                sock.close()
            except OSError:
                pass



def guest_frame(guest, path):
    """Take the picture from inside the guest, not from QEMU.

    QEMU's screendump of this guest comes back uniformly black while the guest's X server has a full Plasma desktop
    on it: measured on 2026-12-16, where xwd showed the panel, the pinned applications and the clock, and every
    QEMU capture of the same moment was 3057 bytes of black. A gate that read that screendump would call a working
    desktop broken, or a broken one working. xwd runs in the session's own environment and the PNG comes back over
    the serial console.
    """
    out = guest.run("XAUTHORITY=$(ls /tmp/xauth_* 2>/dev/null | head -1) DISPLAY=:0 "
                    "xwd -root -silent 2>/dev/null | xwdtopnm 2>/dev/null | pnmtopng 2>/dev/null | base64 -w0; echo",
                    timeout=180) or ""
    m = re.search(r"([A-Za-z0-9+/=]{500,})", out)
    if not m:
        return False
    try:
        with open(path, "wb") as fh:
            fh.write(base64.b64decode(m.group(1)))
    except (ValueError, OSError):
        return False
    return True


def login(guest, user, password, prompt_timeout, login_timeout=60):
    if not guest.wait_for(r"login:", prompt_timeout):
        return "no login prompt on the serial console within %d s" % prompt_timeout
    guest.send(user + "\r")
    guest.wait_for(r"(?i)password|كلمة السر", 30)
    guest.send(password + "\r")
    if not guest.wait_for(r"[$#] ", login_timeout):
        return "the account %s did not accept its password" % user
    # The console echoes what is typed, so every command's own text arrives back on the wire and contains the
    # marker the caller is waiting for. run() therefore returned the moment the line was echoed, before the
    # command had done anything: checks read empty output, and files the setup steps had just written looked
    # missing. With echo off, a marker on the wire means the command actually finished.
    guest.send("stty -echo\r")
    time.sleep(1)
    guest.pump(2)
    guest.buf = b""
    return None


def footer_on_screen(guest):
    """Assert the Calamares window is wholly inside a 1280x800 screen, so its footer buttons are reachable.

    The walk of 2026-12-15 found the summary page's window taller than a 1280x800 screen: it ran past the bottom
    edge and رجوع / ثبّت / إلغاء sat below it, unclickable. Clicking by coordinate never noticed, because the click
    landed outside the screen and quietly did nothing. This asks X where the window actually is.
    """
    tree = guest.run("DISPLAY=:0 xwininfo -root -tree 2>/dev/null", timeout=60) or ""
    for wid in re.findall(r"^\s+(0x[0-9a-f]+)\s", tree, re.M):
        cls = guest.run("DISPLAY=:0 xprop -id %s WM_CLASS 2>/dev/null" % wid, timeout=30) or ""
        if "calamares" not in cls.lower():
            continue
        geo = guest.run("DISPLAY=:0 xwininfo -id %s 2>/dev/null" % wid, timeout=30) or ""
        try:
            w = int(re.search(r"Width:\s*(\d+)", geo).group(1))
            h = int(re.search(r"Height:\s*(\d+)", geo).group(1))
            x = int(re.search(r"Absolute upper-left X:\s*(-?\d+)", geo).group(1))
            y = int(re.search(r"Absolute upper-left Y:\s*(-?\d+)", geo).group(1))
        except AttributeError:
            return "could not read the Calamares window geometry from xwininfo:\n" + geo[-400:]
        if x < 0 or y < 0 or x + w > SCREEN_W or y + h > SCREEN_H:
            return ("the Calamares window is %dx%d at +%d+%d, which does not fit the %dx%d screen; its footer "
                    "buttons are not all on screen, so the install cannot be started with the mouse"
                    % (w, h, x, y, SCREEN_W, SCREEN_H))
        print("PASS: the Calamares window %dx%d at +%d+%d fits the %dx%d screen" % (w, h, x, y, SCREEN_W, SCREEN_H))
        # The title bar is the first thing a person sees. Calamares builds it as "%1 Installer" from the branding's
        # productName (CalamaresWindow.cpp, v3.3.14 line 404), which drops the version, so assert the version is
        # actually there rather than merely that a window exists.
        title = guest.run("DISPLAY=:0 xprop -id %s WM_NAME 2>/dev/null" % wid, timeout=30) or ""
        if "0.1" not in title:
            return ("the window title carries no version: %s" % title.strip()[-160:])
        print("PASS: the window title carries the version: %s" % title.strip()[-160:])
        return None
    tree = guest.run("DISPLAY=:0 xwininfo -root -tree 2>/dev/null | head -20", timeout=30) or ""
    logs = guest.run("echo CALAMARES; tail -12 /tmp/calamares.log; echo XORG; tail -6 /tmp/xorg.log",
                     timeout=30) or ""
    return ("xwininfo listed no window with WM_CLASS calamares, so the footer-button check could not run. "
            "Window tree:\n" + tree[-700:] + "\nGuest logs:\n" + logs[-900:])


def session_check(guest, label):
    """Assert the machine has a session to offer and that the display manager stays up.

    The image that shipped no session desktop file passed every check that only looked at the display manager being
    enabled: gdm3 started, logged "no session desktop files installed", trapped in libglib-2.0 and was restarted
    until systemd gave up, and no greeter was ever painted. So a session desktop file has to exist, the manager has
    to be active, and on the live image a Plasma session has to actually run: a manager that merely says active is
    not a desktop.
    """
    fails = []
    out = guest.run("ls /usr/share/xsessions/*.desktop /usr/share/wayland-sessions/*.desktop 2>/dev/null",
                    timeout=60) or ""
    if ".desktop" not in out:
        fails.append("%s: no session desktop file under /usr/share/xsessions or /usr/share/wayland-sessions, "
                     "so the display manager has no session to offer" % label)
    out = guest.run("systemctl is-active sddm", timeout=60) or ""
    if "active" not in out:
        fails.append("%s: sddm is not active (%s)" % (label, out.strip()[-160:]))
    guest.run("sleep 20", timeout=90)
    out = guest.run("systemctl is-active sddm; echo -n PLASMA=; pgrep -c plasmashell || echo 0", timeout=60) or ""
    if "active" not in out:
        fails.append("%s: sddm stopped within 20 seconds of starting (%s)" % (label, out.strip()[-160:]))
    print("%s session state: %s" % (label, " | ".join(line for line in out.strip().splitlines() if line)))
    return fails


def walk_installer(guest):
    """Drive Calamares through every page and press install. Returns a failure string or None."""
    # The real flow: the live image boots to its own desktop and a person starts the installer from the menu. So the
    # walk waits for Plasma on :0 instead of starting an X server of its own; a harness that only works with the
    # desktop switched off would not prove the thing we ship.
    up = False
    for _ in range(45):
        out = guest.run("DISPLAY=:0 xdpyinfo >/dev/null 2>&1 && pgrep -c plasmashell || echo 0", timeout=30) or ""
        nums = re.findall(r"\b(\d+)\b", out)
        if nums and int(nums[-1]) > 0:
            up = True
            break
        time.sleep(2)
    if not up:
        tail = guest.run("systemctl is-active sddm; pgrep -a plasmashell | head -3; ls /tmp/.X11-unix",
                         timeout=30) or ""
        return ("no Plasma session appeared on :0 within 90 s, so there was no desktop to start the installer "
                "from:\n" + tail[-500:])
    print("PASS: the live desktop is up on :0 (Plasma running)")
    # The screen the machine reports matters: at 1280x800 with no window manager the summary page's window ran past
    # the bottom edge and its footer buttons could not be clicked. Pin the mode so this check always runs at 1280x800.
    guest.run("DISPLAY=:0 xrandr --output Virtual-1 --mode 1280x800", timeout=30)
    guest.run("DISPLAY=:0 xset -dpms s off", timeout=30)

    # Started the way the menu starts it: the Exec line of the installer's own desktop entry, run in the session's
    # environment. Reading the entry rather than repeating a command means the gate fails if the entry is wrong.
    out = guest.run("grep -h '^Exec=' /usr/share/applications/calamares-install-debian.desktop "
                    "/usr/share/applications/calamares.desktop 2>/dev/null | head -1 | cut -d= -f2-", timeout=30) or ""
    launcher = out.strip().splitlines()[-1].strip() if out.strip() else ""
    if not launcher:
        return "the installer's desktop entry has no Exec line, so the menu cannot start it"
    print("launcher from the menu entry: %s" % launcher)
    guest.run("DISPLAY=:0 %s > /tmp/calamares.log 2>&1 &" % launcher, timeout=30)
    # Wait for the window itself rather than for a fixed sleep: the pages below are clicked by coordinate, and a
    # click into an empty screen does nothing and looks like a page that ignored the mouse.
    seen = False
    for _ in range(45):
        out = guest.run("DISPLAY=:0 xwininfo -root -tree 2>/dev/null | grep -ci calamares", timeout=30) or ""
        nums = re.findall(r"\b(\d+)\b", out)
        if nums and int(nums[-1]) > 0:
            seen = True
            break
        time.sleep(2)
    if not seen:
        tail = guest.run("tail -8 /tmp/calamares.log", timeout=30) or ""
        return "no Calamares window appeared on :0 within 90 s:\n" + tail[-700:]
    print("PASS: the Calamares window is on screen")
    client = api.connect("127.0.0.1::5902")
    client.timeout = 60
    try:
        step = [0]

        def shot(tag):
            step[0] += 1
            path = "/tmp/sakhr/frames/walk-%02d-%s.png" % (step[0], tag)
            if not guest_frame(guest, path):
                client.captureScreen(path)

        def click(point, tag=None):
            client.mouseMove(*point)
            time.sleep(0.4)
            client.mousePress(1)
            time.sleep(1.5)
            if tag:
                shot(tag)

        def type_into(point, text):
            click(point)
            for ch in text:
                client.keyPress(ch)
                time.sleep(0.08)

        click(NEXT_WELCOME, "welcome-next")   # welcome -> locale
        time.sleep(2)
        click(MAP_EGYPT, "locale-egypt")       # Africa/Cairo
        time.sleep(2)
        click(NEXT, "locale-next")             # -> keyboard
        time.sleep(2)
        click(NEXT, "keyboard-next")           # -> partition
        time.sleep(2)
        click(ERASE_DISK, "partition-erase")   # erase the blank disk
        time.sleep(2)
        click(NEXT, "partition-next")          # -> users
        time.sleep(2)
        type_into(FIELD_NAME, NEW_FULL)
        type_into(FIELD_LOGIN, NEW_USER)
        type_into(FIELD_HOST, NEW_HOST)
        type_into(FIELD_PASS, NEW_PASS)
        type_into(FIELD_PASS2, NEW_PASS)
        click(NEXT, "users-next")              # -> summary
        time.sleep(3)
        if not guest_frame(guest, SCREEN):
            client.captureScreen(SCREEN)
        problem = footer_on_screen(guest)
        if problem:
            return problem
        click(NEXT)                          # تثبيت
    finally:
        client.disconnect()

    # 40 jobs. unpackfs alone took about six minutes on a TCG guest; the whole run about nine.
    if not guest.wait_for(r"completion: succeeded", 3600):
        tail = guest.run("tail -8 /tmp/calamares.log", timeout=60) or ""
        return "the install never reported completion: succeeded. Last lines:\n" + tail[-800:]
    return None


def main():
    iso = sys.argv[1]
    work = sys.argv[2] if len(sys.argv) > 2 else "/tmp/gate-walk"
    os.makedirs(work, exist_ok=True)
    disk = os.path.join(work, "walk-disk.qcow2")
    for stale in (disk, disk + ".lock"):
        if os.path.exists(stale):
            os.unlink(stale)
    subprocess.run([QEMU_IMG, "create", "-f", "qcow2", disk, "24G"], check=True, capture_output=True)

    failures = []

    guest = Guest(disk, iso=iso)
    try:
        guest.pump(35)
        guest.monitor("sendkey ret")          # the isolinux menu waits for a keypress
        problem = login(guest, LIVE_USER, LIVE_PASS, prompt_timeout=420)
        if problem:
            failures.append("FAIL: " + problem)
        else:
            print("PASS: live account %s logged in with its documented password" % LIVE_USER)
            for problem in session_check(guest, "live"):
                failures.append("FAIL: " + problem)
            problem = walk_installer(guest)
            if problem:
                failures.append("FAIL: " + problem)
            else:
                print("PASS: Calamares walked every page and the install completed")
    finally:
        guest.stop()

    if not failures:
        # Cold boot the installed disk with no ISO attached: the proof that the install produced a system.
        disk_guest = Guest(disk)
        try:
            problem = login(disk_guest, NEW_USER, NEW_PASS, prompt_timeout=300)
            if problem:
                failures.append("FAIL: the installed disk did not boot to a login: " + problem)
            else:
                print("PASS: the installed disk cold-boots and the created account logs in")
                out = disk_guest.run(
                    "grep -E '^(NAME|PRETTY_NAME|ID)=' /etc/os-release; "
                    "findmnt -no FSTYPE,SOURCE /; lsblk -no NAME,SIZE,FSTYPE /dev/vda | head -4",
                    timeout=60) or ""
                print(out[-600:])
                if "SakhrOS" not in out:
                    failures.append("FAIL: the installed system's os-release does not say SakhrOS")
                elif "ID=debian" not in out:
                    failures.append("FAIL: the installed system's os-release does not keep ID=debian")
                else:
                    print("PASS: the installed system identifies itself as SakhrOS on a Debian base")
                # The locale page's Next button and its timezone controls share the same pixels: on 2026-12-17 a
                # second click at the footer's Next position left the summary on Indian/Kerguelen, with nothing on
                # the page saying the zone had changed. The mechanism is still unconfirmed (the page at v3.2.61 is
                # a map plus combo boxes, no list), so this reads the result rather than the cause: the walk sets
                # Africa/Cairo deliberately, and if a click at the footer position chose something else, the
                # installed system carries the wrong zone and this fails.
                out = disk_guest.run("timedatectl show -p Timezone --value; cat /etc/timezone 2>/dev/null",
                                     timeout=60) or ""
                if "Africa/Cairo" not in out:
                    failures.append("FAIL: the installed timezone is not Africa/Cairo (%r); the locale page's Next "
                                    "click chose a zone instead of only advancing" % out.strip())
                else:
                    print("PASS: the installed timezone is Africa/Cairo, so the locale page's Next click chose "
                          "nothing else")
                for problem in session_check(disk_guest, "installed"):
                    failures.append("FAIL: " + problem)
        finally:
            disk_guest.stop()

    for line in failures:
        print(line)
    print("WALK_RESULT=%s" % ("failed" if failures else "passed"))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
