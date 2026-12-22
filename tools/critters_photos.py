"""Photo cut-outs of the crow and the cat for the game (critters.gd shows them as pictures in the 3D scene).

    python tools/critters_photos.py SRC.png OUT.png [max_side] [x0,y0,x1,y1]

The last one is a fixed cut (in SRC pixels) for frames of one movement, so the body stays in place between them.

Cuts the picture to the animal, makes the edge alpha clean (soft edge, no grey halo)
and makes it smaller, so it loads fast. The animal must look to the left.
"""
import sys
import numpy as np
from PIL import Image


def main(src: str, out: str, max_side: int = 768, box=None) -> None:
    im = Image.open(src).convert("RGBA")
    a = np.asarray(im).astype(np.float32)
    al = a[:, :, 3]
    top = np.percentile(al[al > 0], 95) if (al > 0).any() else 255.0
    al = np.clip((al - 8.0) / max(top - 8.0, 1.0), 0.0, 1.0)      # 253 -> fully solid, faint haze -> gone
    a[:, :, 3] = al * 255.0
    ys, xs = np.nonzero(al > 0.02)
    pad = 6
    y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad + 1, a.shape[0])
    x0, x1 = max(xs.min() - pad, 0), min(xs.max() + pad + 1, a.shape[1])
    if box is not None:
        x0, y0, x1, y1 = box
    a = a[y0:y1, x0:x1]
    # colour under see-through pixels: take it from the solid neighbours, so no dark rim shows when scaled
    rgb = a[:, :, :3]
    w = a[:, :, 3:4] / 255.0
    from scipy.ndimage import uniform_filter
    num = np.stack([uniform_filter(rgb[:, :, k] * w[:, :, 0], 9) for k in range(3)], -1)
    den = uniform_filter(w[:, :, 0], 9)[..., None]
    fill = num / np.maximum(den, 1e-4)
    a[:, :, :3] = np.where(w > 0.6, rgb, fill)
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    s = max_side / max(img.size)
    if s < 1.0:
        img = img.resize((round(img.width * s), round(img.height * s)), Image.LANCZOS)
    img.save(out, optimize=True)
    print(out, img.size)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 768,
         [int(v) for v in sys.argv[4].split(",")] if len(sys.argv) > 4 else None)
