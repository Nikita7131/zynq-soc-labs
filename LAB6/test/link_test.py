# link_test.py : frames to the board over /dev/ttyACM*, read-back of the pixel buffer
import sys, time, struct, serial
sys.path.insert(0, '../sim')
W, H, FR = 320, 240, 320 * 240 * 2
def rgb565(r, g, b): return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
def frame(kind):
    px = []
    for y in range(H):
        for x in range(W):
            if kind == 'white': px.append(0xFFFF); continue
            r = (x * 255) // (W - 1); g = (y * 255) // (H - 1)
            b = 255 if (x - 160) ** 2 + (y - 120) ** 2 < 60 ** 2 else 0
            if 40 < x < 100 and 30 < y < 90: r, g, b = 255, 255, 255
            px.append(rgb565(r, g, b))
    return px
s = serial.Serial(sys.argv[1] if len(sys.argv) > 1 else '/dev/ttyACM0', 115200, timeout=2)
def send(px):
    t = time.time(); s.write(b'FRM0' + struct.pack('<%dH' % len(px), *px)); s.flush(); return time.time() - t
def get():
    s.reset_input_buffer(); t = time.time(); s.write(b'GET0')
    buf = b''
    while len(buf) < 8 + FR:
        d = s.read(8 + FR - len(buf))
        if not d: break
        buf += d
    dt = time.time() - t
    assert buf[:4] == b'OUT0', buf[:8]
    st = struct.unpack('<I', buf[4:8])[0]
    return list(struct.unpack('<%dH' % (W * H), buf[8:8 + FR])), st, dt
def key(c): s.write(b'KEY' + c.encode()); time.sleep(0.3)
img = frame('test')
dt = send(img); time.sleep(0.3)
out, st, rt = get()
print('send %.3f s, readback %.3f s, status %08x' % (dt, rt, st))
print('plain mismatches', sum(a != b for a, b in zip(out, img)))
open('../sim/out_plain.hex', 'w').write(''.join('%08x\n' % (out[i] | out[i + 1] << 16) for i in range(0, len(out), 2)))
key('e'); send(img); time.sleep(0.3)
out, st, _ = get(); print('edge status %08x' % st)
open('../sim/out_edge.hex', 'w').write(''.join('%08x\n' % (out[i] | out[i + 1] << 16) for i in range(0, len(out), 2)))
key('k'); send(frame('white')); time.sleep(0.3)
out2, st, _ = get(); print('frozen status %08x, changed pixels %d' % (st, sum(a != b for a, b in zip(out, out2))))
open('../sim/out_frozen.hex', 'w').write(''.join('%08x\n' % (out2[i] | out2[i + 1] << 16) for i in range(0, len(out2), 2)))
key('k'); key('e')
t = time.time(); n = 0
while time.time() - t < 3: send(img); n += 1
print('frames per second (send only): %.1f' % (n / (time.time() - t)))
