# Sounds for the little surprises, cut from real recordings (all CC0, public domain, from BigSoundBank by Joseph Sardin):
#   crow.wav  <- #3463 "Carrion Crow #3"     https://bigsoundbank.com/carrion-crow-3-s3463.html  (the first three caws)
#   flap.wav  <- #0840 "Flight of a Pigeon"  https://bigsoundbank.com/flight-of-a-pigeon-s0840.html (the take-off)
#   hiss.wav  <- #1881 "Cat roar #1"         https://bigsoundbank.com/cat-roar-1-s1881.html (a cat hissing)
# The originals are in tools/critters_src/sounds.
# Run (needs numpy, scipy, soundfile): python tools/critters_sounds.py tools/critters_src/sounds audio
import os, sys, wave
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly

SR = 44100
SRC, OUT = sys.argv[1], sys.argv[2]

def load(name):
    x, sr = sf.read(os.path.join(SRC, name))
    if x.ndim > 1:
        x = x.mean(1)
    if sr != SR:
        x = resample_poly(x, SR, sr)
    return x

def cut(x, a, b, fade_in=0.006, fade_out=0.08, highpass=0.0):
    y = x[int(a * SR):int(b * SR)].copy()
    if highpass > 0:
        y = sosfilt(butter(2, highpass, "hp", fs=SR, output="sos"), y)
    i, o = int(fade_in * SR), int(fade_out * SR)
    y[:i] *= np.linspace(0, 1, i)
    y[-o:] *= np.linspace(1, 0, o) ** 2
    return y

def save(name, y, peak_db=-3.0):
    y = y / (np.abs(y).max() + 1e-9) * 10 ** (peak_db / 20)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    print("wrote", name, round(len(y) / SR, 2), "s")

save("crow.wav", cut(load("bigsoundbank_3463_carrion_crow_3.ogg"), 0.0, 1.8, highpass=150))
save("flap.wav", cut(load("bigsoundbank_0840_flight_of_a_pigeon.ogg"), 0.0, 1.9, fade_out=0.5, highpass=90))
save("hiss.wav", cut(load("bigsoundbank_1881_cat_hiss.ogg"), 0.0, 1.05, fade_out=0.15, highpass=120))
