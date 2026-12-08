# model.py : test frame (in.hex) and the expected buffer after edge detection
import sys, random
W, H = 320, 240
def rgb565(r, g, b): return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
random.seed(1)
px = []
for y in range(H):
    for x in range(W):
        r = (x * 255) // (W - 1); g = (y * 255) // (H - 1)
        b = 255 if (x - 160) ** 2 + (y - 120) ** 2 < 60 ** 2 else 0
        if 40 < x < 100 and 30 < y < 90: r, g, b = 255, 255, 255
        px.append(rgb565(r, g, b))
if sys.argv[1:] == ['gen']:
    with open('in.hex', 'w') as f:
        for i in range(0, len(px), 2): f.write('%08x\n' % (px[i] | (px[i + 1] << 16)))
    sys.exit()
def lum(p):
    r = ((p >> 11) << 3) | (p >> 13); g = (((p >> 5) & 63) << 2) | ((p >> 9) & 3); b = ((p & 31) << 3) | ((p >> 2) & 7)
    return (r * 77 + g * 150 + b * 29) >> 8
def load(fn):
    out = []
    for line in open(fn):
        v = int(line, 16); out += [v & 0xFFFF, v >> 16]
    return out
Y = [lum(p) for p in px]
exp = [0] * (W * H)
for y in range(H):
    for x in range(W):
        if x in (0, W - 1) or y in (0, H - 1): continue
        L = lambda dx, dy: Y[(y + dy) * W + x + dx]
        gx = (L(1, -1) + 2 * L(1, 0) + L(1, 1)) - (L(-1, -1) + 2 * L(-1, 0) + L(-1, 1))
        gy = (L(-1, 1) + 2 * L(0, 1) + L(1, 1)) - (L(-1, -1) + 2 * L(0, -1) + L(1, -1))
        e = min(255, ((abs(gx) + abs(gy)) * 4) >> 2)
        exp[y * W + x] = ((e >> 3) << 11) | ((e >> 2) << 5) | (e >> 3)
plain, edge, frozen = load('out_plain.hex'), load('out_edge.hex'), load('out_frozen.hex')
print('plain  mismatches', sum(a != b for a, b in zip(plain, px)))
print('edge   mismatches', sum(a != b for a, b in zip(edge, exp)), 'edge pixels', sum(1 for e in exp if e))
print('frozen mismatches', sum(a != b for a, b in zip(frozen, edge)))
