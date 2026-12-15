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
import os
import re
import socket
import subprocess
import sys
import time

from vncdotool import api

SERIAL_PORT = 4445
MONITOR = "/tmp/gate-walk-monitor.sock"
SCREEN = "/tmp/gate-walk-screen.png"

# Page geometry of Calamares at 1280x800 on this image, measured on 2026-12-15 by walking it by hand.
NEXT = (1145, 771)
NEXT_WELCOME = (1153, 771)
MAP_EGYPT = (771, 184)
ERASE_DISK = (203, 84)
FIELD_NAME = (300, 72)
FIELD_LOGIN = (300, 166)
FIELD_HOST = (300, 259)
FIELD_PASS = (300, 351)
FIELD_PASS2 = (505, 351)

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
            "qemu-system-x86_64", "-m", str(memory), "-smp", str(cpus), "-cpu", "max", "-machine", "q35",
            "-drive", "file=%s,if=virtio,format=qcow2" % disk,
            "-device", "virtio-vga", "-device", "qemu-xhci", "-device", "usb-tablet",
            "-display", "none", "-vnc", "127.0.0.1:2",
            "-monitor", "unix:%s,server,nowait" % MONITOR,
            "-serial", "tcp:127.0.0.1:%d,server,nowait" % SERIAL_PORT,
        ]
        if iso:
            cmd += ["-cdrom", iso, "-boot", "order=d"]
        else:
            cmd += ["-boot", "order=c"]
        self.proc = subprocess.Popen(cmd)
        self.srv.settimeout(15)
        self.conn, _ = self.srv.accept()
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


def login(guest, user, password, prompt_timeout, login_timeout=60):
    if not guest.wait_for(r"login:", prompt_timeout):
        return "no login prompt on the serial console within %d s" % prompt_timeout
    guest.send(user + "\r")
    guest.wait_for(r"(?i)password|كلمة السر", 30)
    guest.send(password + "\r")
    if not guest.wait_for(r"[$#] ", login_timeout):
        return "the account %s did not accept its password" % user
    return None


def walk_installer(guest):
    """Drive Calamares through every page and press install. Returns a failure string or None."""
    guest.run("sudo -n Xorg :0 -nolisten tcp > /tmp/xorg.log 2>&1 &", timeout=30)
    guest.run("DISPLAY=:0 sudo -n calamares -d > /tmp/calamares.log 2>&1 &", timeout=30)
    time.sleep(45)
    client = api.connect("127.0.0.1::5902")
    client.timeout = 60
    try:
        def click(point):
            client.mouseMove(*point)
            time.sleep(0.4)
            client.mousePress(1)
            time.sleep(1.5)

        def type_into(point, text):
            click(point)
            for ch in text:
                client.keyPress(ch)
                time.sleep(0.08)

        click(NEXT_WELCOME)                  # welcome -> locale
        time.sleep(2)
        click(MAP_EGYPT)                     # Africa/Cairo
        time.sleep(2)
        click(NEXT)                          # -> keyboard
        time.sleep(2)
        click(NEXT)                          # -> partition
        time.sleep(2)
        click(ERASE_DISK)                    # erase the blank disk
        time.sleep(2)
        click(NEXT)                          # -> users
        time.sleep(2)
        type_into(FIELD_NAME, NEW_FULL)
        type_into(FIELD_LOGIN, NEW_USER)
        type_into(FIELD_HOST, NEW_HOST)
        type_into(FIELD_PASS, NEW_PASS)
        type_into(FIELD_PASS2, NEW_PASS)
        click(NEXT)                          # -> summary
        time.sleep(3)
        client.captureScreen(SCREEN)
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
    subprocess.run(["qemu-img", "create", "-f", "qcow2", disk, "24G"], check=True, capture_output=True)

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
        finally:
            disk_guest.stop()

    for line in failures:
        print(line)
    print("WALK_RESULT=%s" % ("failed" if failures else "passed"))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
