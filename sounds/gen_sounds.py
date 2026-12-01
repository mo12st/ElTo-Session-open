#!/usr/bin/env python3
"""Generates the ElTo quiet sound scheme from pure math (stdlib only). Original work, no samples.
Soft sine partials, slow attack, exponential decay, peak about -18 dBFS, 44.1 kHz 16-bit mono, all under 1 s."""
import wave, struct, math, sys, os
SR = 44100
def tone(notes, peak=0.125):
    # notes: (start_s, freq_hz, dur_s, gain)
    total = max(s + d for s, f, d, g in notes) + 0.05
    buf = [0.0] * int(SR * total)
    for s, f, d, g in notes:
        n = int(SR * d); o = int(SR * s)
        for i in range(n):
            t = i / SR
            env = min(1, t / 0.012) * math.exp(-t * 5.0 / d) * min(1, (d - t) / 0.02)
            v = math.sin(2*math.pi*f*t) + 0.18*math.sin(2*math.pi*2*f*t)
            buf[o + i] += g * env * v
    m = max(abs(x) for x in buf) or 1
    return [x / m * peak for x in buf]
def save(name, data, out):
    with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in data))
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
save("notification", tone([(0, 880, 0.35, 1)]), out)                         # one soft A5
save("error", tone([(0, 392, 0.30, 1), (0.16, 330, 0.45, 1)], 0.16), out)    # two falling notes, calm not harsh
save("session-start", tone([(0, 523, 0.5, 1), (0.18, 784, 0.7, 0.9)]), out)  # C5 then G5
save("lock", tone([(0, 440, 0.45, 1)]), out)                                  # low single A4
save("unlock", tone([(0, 440, 0.2, 0.8), (0.12, 587, 0.45, 1)]), out)         # A4 then D5, rising
