"""Makes all game sounds for 风铃弹珠 (bells, woodblock, coin, whoosh, music, wind).
Run: python tools/gen_audio.py   -> writes audio/*.wav
"""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import fftconvolve, butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

# D major pentatonic (gong mode): D E F# A B
def note(name_semitones_from_a4):
    return 440.0 * 2 ** (name_semitones_from_a4 / 12)

PENTA = [-7, -5, -3, 0, 2]  # D4 E4 F#4 A4 B4 relative to A4

def penta_freq(step):
    octave, idx = divmod(step, 5)
    return note(PENTA[idx] + 12 * octave)


def lowpass(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x)


def highpass(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)


def bandpass(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def make_ir(seconds=2.6, damp=3000):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = np.zeros((n, 2))
    for ch in range(2):
        noise = rng.standard_normal(n)
        noise = lowpass(noise, damp)
        ir[:, ch] = noise * np.exp(-t * 6.9 / seconds)
        for d, g in [(0.011, 0.5), (0.019, 0.35), (0.027 + ch * 0.004, 0.3), (0.041, 0.2)]:
            ir[int(d * SR), ch] += g * 8
    ir /= np.abs(ir).max()
    return ir


IR = make_ir()


def reverb(dry, wet=0.3, ir=IR):
    if dry.ndim == 1:
        dry = np.stack([dry, dry], axis=1)
    out = np.zeros((len(dry) + len(ir) - 1, 2))
    out[: len(dry)] += dry * (1 - wet)
    for ch in range(2):
        w = fftconvolve(dry[:, ch], ir[:, ch])
        w /= max(1e-9, np.abs(w).max()) / max(1e-9, np.abs(dry).max())
        out[:, ch] += w * wet
    return out


def trim_tail(x, thresh=1e-4):
    env = np.abs(x).max(axis=1) if x.ndim == 2 else np.abs(x)
    idx = np.where(env > thresh * env.max())[0]
    return x[: idx[-1] + 1] if len(idx) else x


def save(name, x, peak_db=-1.0):
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    x = x / max(1e-9, np.abs(x).max()) * 10 ** (peak_db / 20)
    fade = min(len(x), int(0.01 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    wavfile.write(os.path.join(OUT, name), SR, (x * 32767).astype(np.int16))
    print("wrote", name, f"{len(x) / SR:.2f}s")


# ---------------- bronze bell ----------------
def bell(f0, dur=4.0, bright=1.0):
    t = np.arange(int(dur * SR)) / SR
    # small bronze bell partials (inharmonic), each as a slightly detuned pair for shimmer
    partials = [(0.5, 0.18, 0.7), (1.0, 1.0, 1.0), (2.32, 0.42 * bright, 1.8), (4.25, 0.20 * bright, 3.0),
                (6.63, 0.09 * bright, 4.5), (9.38, 0.04 * bright, 6.5)]
    x = np.zeros_like(t)
    for ratio, amp, dk in partials:
        f = f0 * ratio
        if f > 16000:
            continue
        for det, ph in [(1.0, 0.0), (1.0 + 0.0018 * ratio, 1.3)]:
            x += amp * 0.5 * np.sin(2 * np.pi * f * det * t + ph) * np.exp(-t * 1.25 * dk)
    strike = highpass(rng.standard_normal(len(t)), 3000) * np.exp(-t * 400) * 0.25
    x = x + strike
    x *= np.minimum(1, t / 0.0015)
    return lowpass(x, 9000)


BELL_STEPS = [10, 11, 12, 13, 14]  # D6 E6 F#6 A6 B6
for i, s in enumerate(BELL_STEPS):
    save(f"bell_{i}.wav", trim_tail(reverb(bell(penta_freq(s)), 0.35)), -3)

# win: rising cascade of six bells
dur = 5.0
win = np.zeros(int(dur * SR))
for k, s in enumerate([10, 11, 12, 13, 14, 15]):
    b = bell(penta_freq(s), 3.5, 0.9) * (0.9 - k * 0.06)
    st = int(k * 0.13 * SR)
    win[st: st + len(b)] += b[: len(win) - st]
save("win.wav", trim_tail(reverb(win, 0.4)), -2)

# ---------------- woodblock (木鱼) for bounces ----------------
t = np.arange(int(0.25 * SR)) / SR
f = 640 * (1 + 0.15 * np.exp(-t * 60))
phase = 2 * np.pi * np.cumsum(f) / SR
wood = np.sin(phase) * np.exp(-t * 38) + 0.35 * np.sin(phase * 2.47) * np.exp(-t * 60)
wood += lowpass(rng.standard_normal(len(t)), 2500) * np.exp(-t * 300) * 0.3
save("tok.wav", trim_tail(reverb(wood * np.minimum(1, t / 0.001), 0.15)), -4)

# ---------------- coin bumper: small bright ting ----------------
save("coin.wav", trim_tail(reverb(bell(penta_freq(17), 1.5, 0.6) * 0.8, 0.3)), -5)

# ---------------- launch whoosh ----------------
n = int(0.45 * SR)
t = np.arange(n) / SR
noise = rng.standard_normal(n)
out = np.zeros(n)
for k in range(0, n, 512):  # moving band-pass
    seg = slice(k, min(n, k + 1024))
    c = 350 + 2200 * (k / n)
    out[seg] += bandpass(noise[seg], c * 0.6, c * 1.4)[: len(out[seg])] * 0.5
env = np.sin(np.pi * np.clip(t / 0.45, 0, 1)) ** 2
save("launch.wav", reverb(lowpass(out * env, 4000), 0.2), -6)


# ---------------- guzheng-like pluck (Karplus-Strong) ----------------
def pluck(f0, dur=3.0, bright=0.5):
    n = int(dur * SR)
    p = int(SR / f0)
    buf = lowpass(rng.uniform(-1, 1, p), 2000 + 6000 * bright, 1)
    out = np.zeros(n)
    decay = 0.9965
    for i in range(n):
        v = buf[i % p]
        out[i] = v
        buf[i % p] = decay * 0.5 * (v + buf[(i + 1) % p])
    t = np.arange(n) / SR
    # slight pitch-bend shimmer feel via second, gentle tone
    out += 0.25 * np.sin(2 * np.pi * f0 * t) * np.exp(-t * 1.2)
    return out * np.exp(-t * 0.6)


fail = np.zeros(int(3.0 * SR))
for k, s in enumerate([8, 7, 5]):
    pl = pluck(penta_freq(s), 2.5) * 0.8
    st = int(k * 0.35 * SR)
    fail[st: st + len(pl)] += pl[: len(fail) - st]
save("fail.wav", trim_tail(reverb(fail, 0.35)), -4)

# ---------------- background music: calm guzheng + drone, seamless loop ----------------
L = 64.0
tail = 4.0
n = int((L + tail) * SR)
music = np.zeros((n, 2))
t = np.arange(n) / SR
# warm drone D3 + A3 with slow breathing (periods divide the loop)
drone = (np.sin(2 * np.pi * note(-19) * t) * 0.5 + np.sin(2 * np.pi * note(-12) * t) * 0.3
         + np.sin(2 * np.pi * note(-7) * t) * 0.12)
drone *= 0.55 + 0.45 * np.sin(2 * np.pi * t / 16.0) ** 2
drone = lowpass(drone, 900)
music[:, 0] += drone * 0.10
music[:, 1] += drone * 0.10
beat = 60 / 66
pos = 1.0
step = 7
rhythm = [1, 1, 2, 1, 1, 2, 0.5, 0.5, 1, 2, 3]
ri = 0
while pos < L - 1.5:
    step = int(np.clip(step + rng.choice([-2, -1, -1, 0, 1, 1, 2]), 3, 12))
    pl = pluck(penta_freq(step), 3.2, 0.35 + 0.3 * rng.random()) * (0.55 + 0.25 * rng.random())
    pan = 0.5 + 0.35 * np.sin(pos * 0.7)
    st = int(pos * SR)
    end = min(n, st + len(pl))
    music[st:end, 0] += pl[: end - st] * (1 - pan)
    music[st:end, 1] += pl[: end - st] * pan
    if rng.random() < 0.18:  # octave below, like a second hand on the zither
        pl2 = pluck(penta_freq(step - 5), 3.2, 0.3) * 0.4
        end2 = min(n, st + len(pl2))
        music[st:end2] += pl2[: end2 - st, None] * 0.5
    if rng.random() < 0.12:  # a distant bell now and then
        b = bell(penta_freq(step + 5), 3.0, 0.6) * 0.12
        end3 = min(n, st + len(b))
        music[st:end3] += b[: end3 - st, None]
    pos += rhythm[ri % len(rhythm)] * beat
    ri += 1
    if ri % 8 == 0:
        pos += 2 * beat  # breathing space between phrases
music = reverb(music, 0.45)
music = music[:n]
k = int(L * SR)
music[: int(tail * SR)] += music[k: k + int(tail * SR)]  # wrap the tail -> seamless loop
save("bgm.wav", music[:k], -6)

# ---------------- wind loop ----------------
L = 24.0
n = int((L + 2) * SR)
t = np.arange(n) / SR
wind = np.zeros((n, 2))
for ch in range(2):
    w = bandpass(rng.standard_normal(n), 180, 1400)
    gust = 0.45 + 0.3 * np.sin(2 * np.pi * t / 8.0 + ch) + 0.25 * np.sin(2 * np.pi * t / 3.0 + 2 * ch)
    whistle = bandpass(rng.standard_normal(n), 700, 760) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 6.0)) * 1.5
    wind[:, ch] = (w + whistle) * np.clip(gust, 0.05, None)
k = int(L * SR)
xf = int(2 * SR)
ramp = np.linspace(0, 1, xf)[:, None]
wind[:xf] = wind[:xf] * ramp + wind[k: k + xf] * (1 - ramp)  # crossfade loop point
save("wind.wav", wind[:k], -6)


# =====================================================================
# Extra effects (added for the harder version)
# =====================================================================
def env_t(dur):
    return np.arange(int(dur * SR)) / SR


def sweep(f_start, f_end, dur, curve=1.0):
    t = env_t(dur)
    f = f_start + (f_end - f_start) * (t / dur) ** curve
    return np.sin(2 * np.pi * np.cumsum(f) / SR), t


# slingshot rubber stretch creak (pitch raised in game as the pull gets longer)
t = env_t(0.13)
creak = bandpass(rng.standard_normal(len(t)), 500, 2600) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 70 * t)))
tone, _ = sweep(380, 520, 0.13)
x = (creak * 0.5 + tone * 0.35) * np.sin(np.pi * t / 0.13) ** 1.5
save("stretch.wav", x, -8)

# ground thud: soft low knock on packed earth
tone, t = sweep(120, 55, 0.35, 0.4)
x = tone * np.exp(-t * 14) + lowpass(rng.standard_normal(len(t)), 600) * np.exp(-t * 60) * 0.6
save("thud.wav", trim_tail(reverb(x * np.minimum(1, t / 0.002), 0.12)), -3)

# hollow book-box clack with a little rattle
t = env_t(0.4)
x = (np.sin(2 * np.pi * 310 * t) * np.exp(-t * 30) + 0.6 * np.sin(2 * np.pi * 745 * t) * np.exp(-t * 45)
     + 0.3 * np.sin(2 * np.pi * 1290 * t) * np.exp(-t * 70))
x += bandpass(rng.standard_normal(len(t)), 800, 5000) * np.exp(-t * 90) * 0.5
for d in (0.045, 0.085):  # rattle
    k = int(d * SR)
    x[k:] += x[: len(x) - k] * 0.25
save("clack.wav", trim_tail(reverb(x * np.minimum(1, t / 0.001), 0.15)), -3)

# paper screen thump
t = env_t(0.3)
x = bandpass(rng.standard_normal(len(t)), 250, 2200) * np.exp(-t * 28) * 0.8
x += np.sin(2 * np.pi * 170 * t) * np.exp(-t * 35)
x += highpass(rng.standard_normal(len(t)), 4000) * np.exp(-t * 18) * 0.12  # papery rustle
save("paper.wav", trim_tail(reverb(x, 0.15)), -4)

# roof tile clink (ceramic)
t = env_t(0.5)
x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in
        [(1720, 1.0, 16), (2870, 0.6, 22), (4110, 0.4, 30), (5630, 0.2, 40)])
x += highpass(rng.standard_normal(len(t)), 3000) * np.exp(-t * 250) * 0.4
save("tile.wav", trim_tail(reverb(x, 0.25)), -5)

# big festival drum (round start)
tone, t = sweep(78, 48, 1.6, 0.3)
x = tone * np.exp(-t * 3.2) + 0.4 * np.sin(2 * np.pi * 118 * t) * np.exp(-t * 6)
x += lowpass(rng.standard_normal(len(t)), 1200) * np.exp(-t * 40) * 0.5
save("drum.wav", trim_tail(reverb(x * np.minimum(1, t / 0.002), 0.3)), -1)

# gong for the grand ending: slow bloom, long shimmer
t = env_t(7.0)
x = np.zeros_like(t)
for ratio, amp, dk in [(1.0, 1.0, 0.5), (1.48, 0.6, 0.7), (2.03, 0.5, 0.8), (2.61, 0.35, 1.0),
                       (3.29, 0.3, 1.2), (4.13, 0.2, 1.6), (5.4, 0.12, 2.0)]:
    f = 105 * ratio
    bloom = 1 - np.exp(-t * (6 if ratio == 1.0 else 2.5))
    x += amp * np.sin(2 * np.pi * f * t * (1 + 0.004 * np.exp(-t * 2))) * np.exp(-t * dk) * bloom
x += lowpass(rng.standard_normal(len(t)), 900) * np.exp(-t * 25) * 0.4
save("gong.wav", trim_tail(reverb(x, 0.35)), -1)

# star pop: short bright bell (pitch raised per star in game)
save("star.wav", trim_tail(reverb(bell(penta_freq(15), 1.4, 0.7), 0.3)), -3)

# UI click: tiny high woodblock
t = env_t(0.08)
x = np.sin(2 * np.pi * 1500 * t) * np.exp(-t * 90) + 0.3 * np.sin(2 * np.pi * 3700 * t) * np.exp(-t * 140)
save("click.wav", x * np.minimum(1, t / 0.0008), -8)

# bead lost: soft falling whistle with breath
tone, t = sweep(880, 260, 0.6, 0.7)
x = tone * np.sin(np.pi * t / 0.6) ** 1.2 * 0.6
x += bandpass(rng.standard_normal(len(t)), 600, 2500) * np.sin(np.pi * t / 0.6) * 0.25
save("lose.wav", trim_tail(reverb(x, 0.3)), -6)

# wind gust whoosh: rises and falls
t = env_t(1.8)
noise = rng.standard_normal(len(t))
x = np.zeros_like(t)
for k in range(0, len(t), 1024):
    seg = slice(k, min(len(t), k + 2048))
    c = 300 + 900 * np.sin(np.pi * k / len(t))
    x[seg] += bandpass(noise[seg], c * 0.6, c * 1.5) * 0.5
x = lowpass(x, 3000) * np.sin(np.pi * t / 1.8) ** 2
save("gust.wav", reverb(x, 0.2), -4)

# last bead: two low heartbeat drum thumps
x = np.zeros(int(1.0 * SR))
for st, g in [(0.0, 1.0), (0.22, 0.75)]:
    tone, tt = sweep(70, 45, 0.4, 0.4)
    hb = tone * np.exp(-tt * 12) * g
    k = int(st * SR)
    x[k:k + len(hb)] += hb
save("heartbeat.wav", trim_tail(reverb(lowpass(x, 400), 0.15)), -2)

# trick-shot sparkle: quick rising high bells
x = np.zeros(int(2.5 * SR))
for k, s in enumerate([15, 16, 17, 18, 19, 20]):
    b = bell(penta_freq(s), 1.8, 0.5) * (0.8 - k * 0.07)
    st = int(k * 0.055 * SR)
    x[st:st + len(b)] += b[: len(x) - st]
save("sparkle.wav", trim_tail(reverb(x, 0.35)), -3)

# distant thunder: a soft crack, then a long uneven rumble
t = env_t(5.5)
rum = lowpass(rng.standard_normal(len(t)), 110, 3)
rum /= np.max(np.abs(rum))
roll = lowpass(np.abs(rng.standard_normal(len(t))), 2.2, 2)
roll = roll / np.max(roll)
x = rum * (0.25 + roll) * np.minimum(1, t / 0.25) * np.exp(-t * 0.75)
x += bandpass(rng.standard_normal(len(t)), 150, 900) * np.exp(-t * 7) * 0.10
save("thunder.wav", trim_tail(reverb(x, 0.35)), -3)
