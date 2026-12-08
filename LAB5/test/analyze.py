# analyze.py FILE [F1 F2 ...] : level of each channel (RMS) and of the given tones (Goertzel) per second
import sys, wave, struct, math
w = wave.open(sys.argv[1]); rate = w.getframerate(); ch = w.getnchannels(); n = w.getnframes()
d = struct.unpack('<%dh' % (n * ch), w.readframes(n))
freqs = [float(x) for x in sys.argv[2:]]
def goertzel(x, f):
    k = 2 * math.cos(2 * math.pi * f / rate); s1 = s2 = 0.0
    for v in x: s1, s2 = v + k * s1 - s2, s1
    return math.sqrt(max(0.0, s1 * s1 + s2 * s2 - k * s1 * s2)) * 2 / len(x)
print('rate', rate, 'frames', n)
for sec in range(int(n / rate)):
    row = '%2d s' % sec
    for c in range(ch):
        x = d[c + sec * rate * ch:(sec + 1) * rate * ch:ch]
        rms = math.sqrt(sum(v * v for v in x) / len(x))
        row += '  ch%d rms %6.0f' % (c, rms) + ''.join('  %gHz %6.0f' % (f, goertzel(x, f)) for f in freqs)
    print(row)
