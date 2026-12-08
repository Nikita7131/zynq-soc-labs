import serial, time, struct, sys
s = serial.Serial('/dev/ttyACM0', 115200, timeout=2)
s.write(bytes(4 + 320*240*2)); time.sleep(0.2)
FR = 320*240*2
def st():
    s.reset_input_buffer(); s.write(b'GET0'); buf=b''
    t=time.time()
    while len(buf) < 8+FR and time.time()-t < 5:
        d = s.read(8+FR-len(buf))
        if not d: break
        buf += d
    return (struct.unpack('<I', buf[4:8])[0] >> 1) & 1 if buf[:4]==b'OUT0' and len(buf)>=8 else None
img = b'FRM0' + bytes(FR)
for gap in (0.0, 0.1, 0.5):
    miss = 0; prev = st()
    for i in range(12):
        s.write(img); time.sleep(gap); s.write(b'KEYe'); time.sleep(0.3)
        cur = st()
        if cur == prev: miss += 1
        prev = cur
    print('gap %.1f s: %d of 12 lost' % (gap, miss))
