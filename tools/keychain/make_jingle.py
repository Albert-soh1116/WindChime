# Small keychain jingle: a metal key ring clinking a few times plus a soft acrylic tap. Makes audio/keychain.wav.
import numpy as np, wave, sys
SR = 44100
rng = np.random.default_rng(7)
t = np.arange(int(SR * 0.9)) / SR
out = np.zeros_like(t)

def clink(at, amp, base):
    tt = t - at
    on = tt >= 0
    s = np.zeros_like(t)
    for ratio, a, dec in ((1.0, 1.0, 0.16), (1.52, 0.6, 0.11), (2.23, 0.45, 0.08), (2.91, 0.3, 0.06), (3.67, 0.2, 0.045)):
        f = base * ratio * rng.uniform(0.99, 1.01)
        s += a * np.sin(2 * np.pi * f * tt + rng.uniform(0, 6.28)) * np.exp(-tt / dec)
    s *= np.clip(tt / 0.0015, 0, 1)                   # soft start, no click
    return np.where(on, s, 0.0) * amp

def tap(at, amp):
    tt = t - at
    n = rng.standard_normal(len(t))
    n = np.convolve(n, np.ones(6) / 6, mode="same") - np.convolve(n, np.ones(40) / 40, mode="same")   # band around 2-6 kHz
    return np.where(tt >= 0, n * np.exp(-np.maximum(tt, 0) / 0.012), 0.0) * amp

for at, amp, base in ((0.0, 1.0, 2650), (0.055, 0.65, 3120), (0.13, 0.45, 2790), (0.235, 0.28, 3300), (0.36, 0.15, 2900)):
    out += clink(at, amp, base)
out += tap(0.0, 0.5) + tap(0.06, 0.3) + tap(0.14, 0.2)
out *= np.minimum(1.0, (0.9 - t) / 0.15)             # fade out at the end
out = out / np.abs(out).max() * 0.6
path = sys.argv[1] if len(sys.argv) > 1 else "keychain.wav"
with wave.open(path, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((out * 32767).astype(np.int16).tobytes())
print("wrote", path, round(len(out) / SR, 2), "s")
