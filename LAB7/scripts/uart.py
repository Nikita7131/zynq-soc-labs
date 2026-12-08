#!/usr/bin/env python3
"""Minimal UART console for the board (no pyserial needed).
Reopens the port automatically when the board re-enumerates on USB.
Usage: uart.py [--log FILE] [--secs N] [--wait STR] [--send "text\\r" ...] [dev]"""
import argparse, os, select, termios, time

DEFAULT = "/dev/serial/by-id/usb-Digilent_Digilent_Adept_USB_Device_210357A7D00E-if01-port0"
ap = argparse.ArgumentParser()
ap.add_argument("dev", nargs="?", default=DEFAULT)
ap.add_argument("--log", default=None)
ap.add_argument("--secs", type=float, default=120)
ap.add_argument("--wait", default=None, help="string to wait for before sending")
ap.add_argument("--send", action="append", default=[])
a = ap.parse_args()


def open_port():
    fd = os.open(a.dev, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    t = termios.tcgetattr(fd)
    t[0] = 0; t[1] = 0; t[3] = 0
    t[2] = termios.CS8 | termios.CREAD | termios.CLOCAL
    t[4] = t[5] = termios.B115200
    termios.tcsetattr(fd, termios.TCSANOW, t)
    return fd


def out(d):
    if log: log.write(d); log.flush()
    else: print(d.decode(errors="replace"), end="", flush=True)


log = open(a.log, "ab") if a.log else None
fd = None
buf = b""
sends = list(a.send)
end = time.time() + a.secs
while time.time() < end:
    if fd is None:
        try:
            fd = open_port()
            out(b"\n[uart.py: port opened]\n")
        except OSError:
            time.sleep(0.3)
            continue
    try:
        r, _, _ = select.select([fd], [], [], 0.5)
        if r:
            d = os.read(fd, 4096)
            buf += d
            out(d)
        if sends and (a.wait is None or a.wait.encode() in buf):
            time.sleep(0.5)
            os.write(fd, sends.pop(0).encode().decode("unicode_escape").encode())
            buf = b""
            a.wait = None
    except OSError:
        out(b"\n[uart.py: port lost, reopening]\n")
        try: os.close(fd)
        except OSError: pass
        fd = None
if fd is not None:
    os.close(fd)
