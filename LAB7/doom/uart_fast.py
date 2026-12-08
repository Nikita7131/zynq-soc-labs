#!/usr/bin/env python3
"""Fast file copy to the board over the UART console: base64 parts of 1 MB sent at a
high baud rate in raw mode, md5 of every part checked on the board.
Usage: uart_fast.py <dest_dir> <file> [...]   (board at a root shell prompt, 115200)"""
import base64, hashlib, os, select, sys, termios, time

DEV = "/dev/serial/by-id/usb-Digilent_Digilent_Adept_USB_Device_210357A7D00E-if01-port0"
FAST, FAST_STTY = termios.B230400, 230400
PART = 1 << 15
CHUNK, GAP = 256, 0.004      # the board drops bytes on a continuous stream

fd = os.open(DEV, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)


def speed(b):
    t = termios.tcgetattr(fd)
    t[0] = 0; t[1] = 0; t[3] = 0
    t[2] = termios.CS8 | termios.CREAD | termios.CLOCAL
    t[4] = t[5] = b
    termios.tcsetattr(fd, termios.TCSADRAIN, t)


def rd(sec, until=None):
    buf = b""
    end = time.time() + sec
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.05)
        if r:
            buf += os.read(fd, 65536)
            if until and until.encode() in buf:
                break
    return buf.decode(errors="replace")


def cmd(s, until="# ", sec=10):
    rd(0.1)
    os.write(fd, (s + "\r").encode())
    return rd(sec, until)


def write_all(data):
    for i in range(0, len(data), CHUNK):
        view = memoryview(data)[i:i + CHUNK]
        while view:
            try:
                n = os.write(fd, view)
                view = view[n:]
            except BlockingIOError:
                select.select([], [fd], [], 0.1)
        time.sleep(GAP)
    termios.tcdrain(fd)


speed(termios.B115200)
cmd("stty -echo")
for path in sys.argv[2:]:
    name = os.path.basename(path)
    b64 = base64.b64encode(open(path, "rb").read())
    cmd("rm -f /tmp/push.b64")
    t0 = time.time()
    for i in range(0, len(b64), PART):
        part = b64[i:i + PART]
        want = hashlib.md5(part).hexdigest()
        for attempt in range(4):
            cmd("rm -f /tmp/part.b64", sec=3)
            os.write(fd, ("stty %d raw -echo; timeout 12 head -c %d > /tmp/part.b64; stty 115200 sane -echo; sleep 1; "
                          "echo PART_$(md5sum < /tmp/part.b64 | cut -c1-32)\r" % (FAST_STTY, len(part))).encode())
            termios.tcdrain(fd)
            time.sleep(0.4)
            speed(FAST)
            time.sleep(0.1)
            write_all(part)
            time.sleep(0.2)
            speed(termios.B115200)
            out = rd(15, "# ")
            if "PART_" + want in out:
                cmd("cat /tmp/part.b64 >> /tmp/push.b64")
                if (i // PART) % 32 == 0:
                    print("  %d / %d KB  %.0f s" % (i >> 10, len(b64) >> 10, time.time() - t0), flush=True)
                break
            print("  part %d retry (%r)" % (i // PART, out[-80:]), flush=True)
            rd(14)                    # let the board's timeout end the part
        else:
            sys.exit("FAILED " + name)
    out = cmd("base64 -d /tmp/push.b64 > %s/%s && md5sum %s/%s; rm -f /tmp/push.b64 /tmp/part.b64"
              % (sys.argv[1], name, sys.argv[1], name), sec=60)
    ok = hashlib.md5(open(path, "rb").read()).hexdigest() in out
    print("%-60s %9d bytes %5.0f s  %s" % (name, os.path.getsize(path), time.time() - t0,
                                          "OK" if ok else "MD5 MISMATCH"), flush=True)
cmd("stty echo")
