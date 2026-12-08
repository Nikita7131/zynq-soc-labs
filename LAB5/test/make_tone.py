# make_tone.py FILE RATE SECONDS FL FR : stereo 16-bit test tone (left FL Hz, right FR Hz)
import sys, wave, struct, math
f, rate, sec, fl, fr = sys.argv[1], int(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5])
w = wave.open(f, 'w'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate)
n = int(rate * sec)
w.writeframes(b''.join(struct.pack('<hh', int(12000*math.sin(2*math.pi*fl*i/rate)), int(12000*math.sin(2*math.pi*fr*i/rate))) for i in range(n)))
w.close()
