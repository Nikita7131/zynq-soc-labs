#!/usr/bin/env python3
"""Copy files to the board over the UART console (base64 + md5 check).
Ethernet is not usable at 100 Mb/s yet, so this replaces scp/FileZilla.
Usage: uart_push.py <dest_dir_on_board> <file> [<file> ...]
The board must be at a logged-in root shell prompt ("# ")."""
import base64, hashlib, os, select, sys, termios, time

DEV = "/dev/serial/by-id/usb-Digilent_Digilent_Adept_USB_Device_210357A7D00E-if01-port0"


def main():
    dest, files = sys.argv[1], sys.argv[2:]
    fd = os.open(DEV, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    t = termios.tcgetattr(fd)
    t[0] = 0; t[1] = 0; t[3] = 0
    t[2] = termios.CS8 | termios.CREAD | termios.CLOCAL
    t[4] = t[5] = termios.B115200
    termios.tcsetattr(fd, termios.TCSANOW, t)
    buf = b""

    def rd(sec):
        nonlocal buf
        end = time.time() + sec
        while time.time() < end:
            r, _, _ = select.select([fd], [], [], 0.05)
            if r:
                buf += os.read(fd, 4096)

    def cmd(s, wait="# ", sec=10):
        nonlocal buf
        buf = b""
        os.write(fd, (s + "\r").encode())
        end = time.time() + sec
        while time.time() < end and wait.encode() not in buf:
            rd(0.05)
        return buf.decode(errors="replace")

    cmd("stty -echo; mkdir -p %s" % dest)
    for path in files:
        data = open(path, "rb").read()
        name = os.path.basename(path)
        b64 = base64.b64encode(data).decode()
        cmd("rm -f /tmp/push.b64")
        for i in range(0, len(b64), 400):
            cmd("echo %s >> /tmp/push.b64" % b64[i:i + 400])
        out = cmd("base64 -d /tmp/push.b64 > %s/%s && md5sum %s/%s" % (dest, name, dest, name), sec=15)
        ok = hashlib.md5(data).hexdigest() in out
        mode = os.stat(path).st_mode & 0o777
        cmd("chmod %o %s/%s; rm -f /tmp/push.b64" % (mode, dest, name))
        print("%-28s %6d bytes  %s" % (name, len(data), "OK" if ok else "MD5 MISMATCH"))
    cmd("stty echo")
    os.close(fd)


if __name__ == "__main__":
    main()
