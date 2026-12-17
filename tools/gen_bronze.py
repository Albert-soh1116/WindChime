"""Draws the cast patterns of the wind chime (own design). Output: red/green = slope, blue = hollows.
Run in the game folder: python tools/gen_bronze.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
W, H, SS = 2048, 512, 2

def band(img, v0, v1, n, fn):
    """Draw one motif n times round the bell between heights v0 and v1."""
    d = ImageDraw.Draw(img)
    w = img.width / n
    y0, y1 = v0 * img.height, v1 * img.height
    for i in range(-1, n + 1):
        fn(d, i * w, y0, w, y1 - y0)

def key(d, x, y, w, h):                       # meander (huiwen)
    s = [(0.06, 0.95), (0.06, 0.08), (0.88, 0.08), (0.88, 0.78), (0.32, 0.78), (0.32, 0.36), (0.62, 0.36), (0.62, 0.55)]
    d.line([(x + a * w, y + b * h) for a, b in s], fill=210, width=int(h * 0.13), joint="curve")

def petal(d, x, y, w, h):                     # lotus petal
    t = np.linspace(0, 1, 24)
    r = np.sin(np.pi * np.clip(t * 0.62 + 0.38, 0, 1)) ** 0.7 * 0.48
    for k, f in ((1.0, 235), (0.72, 120), (0.5, 200)):
        L = [(x + w * (0.5 - r[i] * k), y + h * (t[i] * k)) for i in range(24)]
        R = [(x + w * (0.5 + r[i] * k), y + h * (t[i] * k)) for i in range(24)]
        d.polygon(L + R[::-1], fill=f)

def boss(d, x, y, w, h):                      # rows of round studs, like on old chime bells
    for r in range(3):
        cy = y + h * (r + 0.5) / 3
        for q in range(3):
            cx = x + w * (0.2 + q * 0.3)
            a = min(w * 0.1, h * 0.12)
            for k in range(8):
                b = a * (1 - k / 8)
                d.ellipse((cx - b, cy - b, cx + b, cy + b), fill=120 + k * 18)
    d.rectangle((x + w * 0.02, y, x + w * 0.05, y + h), fill=200)

def cloud(d, x, y, w, h):                     # curling clouds
    for cx, cy, r, s in ((0.3, 0.5, 0.40, 0), (0.75, 0.55, 0.28, 180)):
        a = np.linspace(0, 4.2 * np.pi, 70)
        q = r * h * (1 - a / a[-1] * 0.85)
        p = [(x + cx * w + np.cos(t + np.radians(s)) * e, y + cy * h + np.sin(t + np.radians(s)) * e) for t, e in zip(a, q)]
        d.line(p, fill=215, width=int(h * 0.09), joint="curve")
    d.line([(x + w * 0.45, y + h * 0.86), (x + w * 1.05, y + h * 0.86)], fill=170, width=int(h * 0.08))

def line(img, v, t, f=240):
    ImageDraw.Draw(img).rectangle((0, (v - t) * img.height, img.width, (v + t) * img.height), fill=f)

def finish(img, name, rough=1.0):
    h = np.asarray(img.filter(ImageFilter.GaussianBlur(2.6)).resize((W, H), Image.LANCZOS)).astype(float) / 255
    rnd = np.random.default_rng(4)
    for s, a in ((8, 0.05), (32, 0.045), (128, 0.035)):     # cast metal is never quite flat
        n = rnd.random((max(2, H // (512 // s)), s * 2)); n[:, -1] = n[:, 0]
        h += a * rough * np.asarray(Image.fromarray((n * 255).astype("uint8")).resize((W, H), Image.BICUBIC)) / 255
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 2.6
    dy = np.gradient(h, axis=0) * 5.2
    blur = np.asarray(Image.fromarray(np.clip(h * 200, 0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(9))).astype(float) / 200
    cav = np.clip(0.5 + (blur - h) * 1.6, 0, 1)
    out = np.dstack([np.clip(0.5 - dx, 0, 1), np.clip(0.5 - dy, 0, 1), cav])
    Image.fromarray((out * 255).astype("uint8")).save("tex/%s.png" % name)
    open("tex/%s.png.import" % name, "w", newline="\n").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://tex/%s.png"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n' % name)

b = Image.new("L", (W * SS, H * SS), 60)
band(b, 0.10, 0.27, 16, petal)
for v in (0.30, 0.455): line(b, v, 0.007)
band(b, 0.32, 0.44, 24, key)
band(b, 0.48, 0.70, 8, boss)
for v in (0.72, 0.89): line(b, v, 0.008)
band(b, 0.745, 0.865, 14, cloud)
line(b, 0.965, 0.035, 225)
finish(b, "relief_bell")

c = Image.new("L", (W * SS, H * SS), 60)
band(c, 0.22, 0.62, 12, petal)
band(c, 0.40, 0.70, 24, petal)
for v in (0.19, 0.73, 0.90): line(c, v, 0.008)
band(c, 0.755, 0.875, 36, key)
line(c, 0.97, 0.03, 225)
finish(c, "relief_top")
