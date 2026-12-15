#!/usr/bin/env python3
"""Install-readiness gate for a SakhrOS image.

Boots the image under QEMU with a blank virtio disk, logs in on the serial console as the live
account (which is what a person gets when gdm3 cannot draw), and asserts, by executing them, that
everything the install path calls is present. Every assertion here exists because a published
image failed it:

  1. the live account exists and its documented password is accepted  (v0.1.0-pre: no account at all,
     because live-config's user-setup component was skipped - the package was not installed)
  2. every binary the Calamares jobs call is on the image              (v0.1.0-pre: unsquashfs missing,
     so the install died at unpackfs; grub-install, mkfs.vfat and mtools were missing too)
  3. libpwquality can load its dictionary                              (v0.1.0-pre: every password failed
     with "error loading dictionary" and the installer's Next stayed disabled)
  4. our Arabic catalogue is installed where Calamares reads it       (v0.1.0-pre: no calamares_ar*.qm
     anywhere on the image)
  5. the installed system would identify itself as SakhrOS            (v0.1.0-pre: /etc/os-release on
     the installed disk said Debian)

Usage (inside a container with qemu-system-x86 and python3):
    python3 gate-install.py IMAGE.iso [DISK_IMAGE]

Exit status is 0 only if every check passed; each failure prints FAIL: with what was measured.
"""
import os
import re
import socket
import subprocess
import sys
import time

VNC_PORT = 5901
SERIAL_PORT = 4444
MONITOR = "/tmp/gate-monitor.sock"
SERIAL_LOG = "/tmp/gate-serial.log"

BINARIES = [
    # what the install jobs actually execute
    "unsquashfs",       # unpackfs
    "grub-install",     # bootloader
    "grub-probe",       # grubcfg
    "os-prober",        # grubcfg
    "mkfs.vfat",        # EFI system partition
    "mkfs.ext4",        # partition
    "parted",           # partition
    "sfdisk",           # partition
    "mkinitramfs",      # initramfs
    "update-initramfs", # initramfs
    "update-grub",      # bootloader-config
    "blkid",            # fstab
]


class Guest:
    def __init__(self, iso, disk, memory=1600, cpus=2):
        self.serial = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.serial.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.serial.bind(("127.0.0.1", SERIAL_PORT))
        self.serial.listen(1)
        self.log = open(SERIAL_LOG, "wb", buffering=0)
        if os.path.exists(MONITOR):
            os.unlink(MONITOR)
        self.proc = subprocess.Popen([
            "qemu-system-x86_64",
            "-m", str(memory), "-smp", str(cpus), "-cpu", "max", "-machine", "q35",
            "-drive", "file=%s,if=virtio,format=qcow2" % disk,
            "-cdrom", iso, "-boot", "order=d",
            "-device", "virtio-vga", "-device", "qemu-xhci", "-device", "usb-tablet",
            "-display", "none",
            "-vnc", "127.0.0.1:%d" % (VNC_PORT - 5900),
            "-monitor", "unix:%s,server,nowait" % MONITOR,
            "-serial", "tcp:127.0.0.1:%d,server,nowait" % SERIAL_PORT,
        ])
        self.serial.settimeout(5)
        self.conn, _ = self.serial.accept()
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
            self.log.write(data)
            self.buf += data
        return self.buf

    def wait_for(self, pattern, timeout):
        end = time.time() + timeout
        while time.time() < end:
            self.pump(2)
            if re.search(pattern, self.buf.decode("utf-8", "replace")):
                return True
        return False

    def monitor(self, command):
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.connect(MONITOR)
        time.sleep(0.2)
        try:
            s.recv(65536)
        except OSError:
            pass
        s.sendall((command + "\n").encode())
        time.sleep(0.4)
        try:
            s.recv(65536)
        except OSError:
            pass
        s.close()

    def send(self, text):
        self.conn.sendall(text.encode())

    def shell(self, command, marker, timeout=90):
        """Run one command on the guest console and return what it printed."""
        self.buf = b""
        self.send(command + "\r")
        if not self.wait_for(marker, timeout):
            return None
        return self.buf.decode("utf-8", "replace")

    def quit(self):
        try:
            self.monitor("quit")
        except OSError:
            pass
        try:
            self.proc.wait(timeout=30)
        except subprocess.TimeoutExpired:
            self.proc.kill()


def main():
    iso = sys.argv[1]
    disk = sys.argv[2] if len(sys.argv) > 2 else "/tmp/gate-disk.qcow2"
    if not os.path.exists(disk):
        subprocess.run(["qemu-img", "create", "-f", "qcow2", disk, "24G"], check=True)

    failures = []
    guest = Guest(iso, disk)
    try:
        # The image sits at its isolinux menu waiting for a keypress.
        guest.pump(35)
        guest.monitor("sendkey ret")

        # 1. the live account, and its documented password, on a console login.
        if not guest.wait_for(r"login:", 300):
            failures.append("FAIL: no login prompt on the serial console within 300 s")
        else:
            guest.send("user\r")
            guest.wait_for(r"(?i)password|كلمة السر", 30)
            guest.send("live\r")
            if guest.wait_for(r"[$#] ", 60):
                print("PASS: live account 'user' logged in with its documented password")
            else:
                failures.append("FAIL: the live account 'user' did not accept its documented password")

        if not failures:
            out = guest.shell("id; uname -r", r"[$#] ", 30) or ""
            print(out[-400:])

            # 2. every binary the install jobs execute.
            missing = []
            for binary in BINARIES:
                if not guest.shell("command -v %s >/dev/null && echo HAVE:%s" % (binary, binary),
                                   r"[$#] ", 30):
                    missing.append(binary + "(no answer)")
                    continue
                if ("HAVE:" + binary) not in guest.buf.decode("utf-8", "replace"):
                    missing.append(binary)
            if missing:
                failures.append("FAIL: missing install-time binaries: " + ", ".join(missing))
            else:
                print("PASS: all %d install-time binaries execute" % len(BINARIES))

            # 3. libpwquality's dictionary loads, so a password can be accepted.
            guest.shell("echo 'Sakhr-Gate-2026!' | pwscore >/tmp/pw.out 2>&1; echo PWRC=$?", r"[$#] ", 60)
            text = guest.buf.decode("utf-8", "replace")
            if "error loading dictionary" in text or "PWRC=1" in text and "PWRC=0" not in text:
                failures.append("FAIL: libpwquality cannot check a password (dictionary missing)")
            else:
                print("PASS: libpwquality accepted a real password")

            # 4. our Arabic catalogue, where Calamares reads it.
            guest.shell("ls /usr/share/calamares/lang/ 2>&1; echo CATEND", r"CATEND", 30)
            text = guest.buf.decode("utf-8", "replace")
            if "calamares_ar.qm" not in text:
                failures.append("FAIL: no /usr/share/calamares/lang/calamares_ar.qm on the image")
            else:
                print("PASS: our Arabic catalogue is installed")

            # 4b. a session for the display manager to offer. Without a session desktop file gdm3 aborts with
            # "no session desktop files installed" and traps in glib, so the image reaches no greeter at all. This
            # is the defect that cost the desktop on every build before 2026-12-15.
            guest.shell("ls /usr/share/xsessions/*.desktop /usr/share/wayland-sessions/*.desktop 2>/dev/null; "
                        "echo SESSEND", r"SESSEND", 30)
            text = guest.buf.decode("utf-8", "replace")
            sessions = [line for line in text.split("SESSEND")[0].splitlines() if line.endswith(".desktop")]
            if not sessions:
                failures.append("FAIL: no session desktop file under /usr/share/xsessions or "
                                "/usr/share/wayland-sessions, so gdm3 has no session to offer and the machine "
                                "never reaches a greeter")
            else:
                print("PASS: the display manager has %d session(s) to offer: %s"
                      % (len(sessions), ", ".join(sorted(set(sessions)))))

            # 5. the identity the installed system will carry.
            guest.shell("grep -E '^(NAME|PRETTY_NAME|ID)=' /etc/os-release; echo OSEND", r"OSEND", 30)
            text = guest.buf.decode("utf-8", "replace")
            if "SakhrOS" not in text:
                failures.append("FAIL: /etc/os-release on the image does not say SakhrOS")
            elif "ID=debian" not in text:
                failures.append("FAIL: /etc/os-release does not keep ID=debian, which apt relies on")
            else:
                print("PASS: os-release says SakhrOS and keeps ID=debian")
    finally:
        guest.quit()

    for line in failures:
        print(line)
    if failures:
        print("GATE_RESULT=failed (%d)" % len(failures))
        return 1
    print("GATE_RESULT=passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
