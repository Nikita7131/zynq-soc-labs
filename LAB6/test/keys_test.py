import serial, time, struct
s = serial.Serial('/dev/ttyACM0', 115200, timeout=2)
FR = 320*240*2
def st():
    s.reset_input_buffer(); s.write(b'GET0'); buf=b''
    t=time.time()
    while len(buf) < 8+FR and time.time()-t < 5:
        d = s.read(8+FR-len(buf))
        if not d: break
        buf += d
    return (struct.unpack('<I', buf[4:8])[0] & 3) if buf[:4]==b'OUT0' and len(buf)>=8 else ('none', len(buf))
print('start', st())
for c in 'eekkeek':
    s.write(b'KEY'+c.encode()); time.sleep(0.3); print(c, st())
