#!/usr/bin/env python3
"""Convert an X11 xwd dump (ZPixmap, 24/32 bpp TrueColor) to PNG: xwd2png.py in.xwd out.png [x,y,w,h]"""
import struct, sys
from PIL import Image
data = open(sys.argv[1], 'rb').read()
h = struct.unpack('>25I', data[:100])
header_size, ver, fmt, depth, w, ht = h[0], h[1], h[2], h[3], h[4], h[5]
byte_order, bpp, bpl, ncolors = h[7], h[11], h[12], h[19]
off = header_size + ncolors * 12
px = data[off:off + bpl * ht]
if bpp == 32:
    mode = 'BGRX' if byte_order == 0 else 'XRGB'
elif bpp == 24:
    mode = 'BGR' if byte_order == 0 else 'RGB'
else:
    sys.exit(f"bpp {bpp} not supported")
img = Image.frombuffer('RGB', (w, ht), px, 'raw', mode, bpl, 1)
if len(sys.argv) > 3:   # crop x,y,w,h
    x, y, cw, ch = map(int, sys.argv[3].split(','))
    img = img.crop((x, y, x + cw, y + ch))
img.save(sys.argv[2])
print(w, ht)
