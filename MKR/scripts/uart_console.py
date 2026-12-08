#!/usr/bin/env python3
"""Console for the MKR program (USB-UART of the board, 115200 8N1).
   uart_console.py                 interactive: type $1,12,34; and see $1=408;
   uart_console.py 12 34 255 255   send $1,12,34; and $1,255,255; and print the replies
   --send TEXT                     send TEXT first, then stay interactive
   --dev PATH                      serial device (default: FT2232 channel B by-id)"""
import glob, sys, time, threading
import serial

args = sys.argv[1:]
dev = None
if "--dev" in args:
    i = args.index("--dev"); dev = args[i + 1]; del args[i:i + 2]
first = None
if "--send" in args:
    i = args.index("--send"); first = args[i + 1]; del args[i:i + 2]
if dev is None:
    cand = sorted(glob.glob("/dev/serial/by-id/*if01*")) or sorted(glob.glob("/dev/ttyUSB1"))
    if not cand:
        sys.exit("no USB-UART of the board found (is the board connected?)")
    dev = cand[0]
port = serial.Serial(dev, 115200, timeout=0.1)

if args:                                  # batch: pairs of numbers
    for x, y in zip(args[0::2], args[1::2]):
        cmd = f"$1,{x},{y};"
        port.reset_input_buffer()
        port.write(cmd.encode())
        reply = b""
        t0 = time.time()
        while time.time() - t0 < 1.0 and not reply.endswith(b"\n"):
            reply += port.read(64)
        print(f"-> {cmd}   <- {reply.decode(errors='replace').strip()}")
    sys.exit(0)

def reader():                             # interactive
    while True:
        d = port.read(256)
        if d:
            sys.stdout.write(d.decode(errors="replace")); sys.stdout.flush()
threading.Thread(target=reader, daemon=True).start()
print(f"{dev} 115200 8N1 - type commands like $1,12,34;  (Ctrl+C to quit)")
if first:
    print(first)
    port.write(first.encode())
try:
    for line in sys.stdin:
        port.write(line.strip().encode())
except KeyboardInterrupt:
    pass
