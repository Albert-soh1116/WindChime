"""Makes the seamless 3D surface textures in tex/ (wood, stone, bronze, paper, plaster)."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tex")
rng = np.random.default_rng(7)
N = 512

def noise(sy, sx, n=N):
    a = gaussian_filter(rng.standard_normal((n, n)), (sy, sx), mode="wrap")
    a -= a.min(); return a / a.max()

def mix(a, b, t): return np.array(a)[None, None] * (1 - t[..., None]) + np.array(b)[None, None] * t[..., None]

def save(name, rgb): Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name))

def normal(name, h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(name, (n * 0.5 + 0.5) * 255)

# wood: grain runs top to bottom, planks with dark joints
yy, xx = np.mgrid[0:N, 0:N] / N
warp = noise(90, 24) * 0.9
rings = 0.5 + 0.5 * np.sin((xx * 9 + warp * 3.2) * 2 * np.pi)
fib = noise(40, 0.8)
t = np.clip(rings * 0.45 + fib * 0.75 - 0.1, 0, 1)
wood = mix((88, 58, 38), (168, 124, 84), t)
plank = np.minimum((xx * 4) % 1, 1 - (xx * 4) % 1)
joint = np.clip(plank / 0.025, 0, 1)
tone = np.array([0.94, 1.05, 0.9, 1.0])[(xx * 4).astype(int)]
wood = wood * (0.35 + 0.65 * joint)[..., None] * tone[..., None]
save("wood.png", wood); save("wood_h.png", np.rot90(wood))
hw = t * 0.25 + joint
normal("wood_n.png", hw, 1.5); normal("wood_h_n.png", np.rot90(hw), 1.5)

# stone slabs: 2 rows, running bond
row = (yy * 2).astype(int); u = (xx * 2 + row * 0.5) % 1; v = (yy * 2) % 1
e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) + (noise(5, 5) - 0.5) * 0.012
j = np.clip(e / 0.016, 0, 1)
idn = row * 2 + ((xx * 2 + row * 0.5) % 2).astype(int)
slab = np.array([0.92, 1.06, 1.0, 0.88])[idn % 4]
g = noise(1.2, 1.2) * 0.35 + noise(14, 14) * 0.65
st = mix((84, 88, 98), (150, 146, 140), g) * slab[..., None] * (0.3 + 0.7 * j)[..., None]
save("stone.png", st); normal("stone_n.png", j * 1.2 + noise(3, 3) * 0.7, 1.6)

# bronze: warm metal with green-grey patina in the low spots
p = np.clip((noise(16, 16) - 0.52) * 4.5, 0, 1) * (0.5 + 0.5 * noise(2, 2))
br = mix((196, 150, 92), (104, 128, 108), p * 0.75) * (0.85 + 0.3 * noise(1, 1))[..., None]
save("bronze.png", br)
ro = 0.26 + p * 0.5 + (noise(3, 3) - 0.5) * 0.12
save("bronze_r.png", np.dstack([ro * 255] * 3))

# paper and plaster
f = noise(1, 6) * 0.5 + noise(6, 1) * 0.5
save("paper.png", mix((214, 194, 160), (246, 230, 202), f))
save("plaster.png", mix((150, 146, 140), (206, 198, 184), noise(30, 12) * 0.6 + noise(2, 2) * 0.4))
print("ok")
# leaf: thin bamboo leaf with a soft edge
v, u2 = np.mgrid[0:64, 0:64] / 63.0 * 2 - 1
w = 0.26 * np.clip(1 - np.abs(v), 0, 1) ** 0.7 * (1 - 0.35 * v)
a = np.clip((w - np.abs(u2)) / 0.05, 0, 1)
c = mix((74, 82, 50), (132, 124, 74), np.clip(np.abs(u2) * 3, 0, 1))
Image.fromarray(np.dstack([c, a * 255]).clip(0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "leaf.png"))
