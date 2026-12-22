# PT UM logo -> acrylic keychain: outline polygons (outer + key-ring hole) and the front picture.
import json, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
from skimage import measure

S = 4                                    # work 4x bigger than the source picture
src = Image.open("logo_src.png").convert("RGB")
keep = np.load("keep.npy")
W0, H0 = src.size
big = src.resize((W0 * S, H0 * S), Image.LANCZOS)
logo = np.array(Image.fromarray((keep * 255).astype(np.uint8)).resize((W0 * S, H0 * S), Image.BILINEAR)) > 110

# outline: 9 px (source) around the logo, holes filled, edges smoothed
cut = ndimage.binary_dilation(logo, iterations=9 * S)
cut = ndimage.binary_fill_holes(cut)
cut = ndimage.gaussian_filter(cut.astype(float), 3.0 * S) > 0.5
cut = ndimage.binary_fill_holes(cut)
# tab for the key ring on top, in the middle of the outline
ys, xs = np.nonzero(cut)
cx = int(np.mean(xs))
col = np.nonzero(cut[:, cx])[0]
top = col.min()
yy, xx = np.mgrid[0:cut.shape[0], 0:cut.shape[1]]
tab_c = (cx, top - 4 * S)
tab_r = 15 * S
hole_r = 6 * S
pad = tab_r + 4 * S                           # room above for the tab
cut = np.pad(cut, ((pad, 0), (0, 0)))
logo = np.pad(logo, ((pad, 0), (0, 0)))
bigarr = np.pad(np.array(big), ((pad, 0), (0, 0), (0, 0)), constant_values=247)
yy, xx = np.mgrid[0:cut.shape[0], 0:cut.shape[1]]
ty = tab_c[1] + pad
tab = (xx - cx) ** 2 + (yy - ty) ** 2 <= tab_r ** 2
neck = (np.abs(xx - cx) <= tab_r * 0.8) & (yy >= ty) & (yy <= ty + 14 * S)
cut = cut | tab | neck
cut = ndimage.gaussian_filter(cut.astype(float), 1.5 * S) > 0.5
hole = (xx - cx) ** 2 + (yy - ty) ** 2 <= hole_r ** 2

# picture: logo colours, white backing inside the outline, transparent outside
rgb = bigarr.astype(float)
rgb[~logo] = [250, 249, 246]
alpha = (cut & ~hole) * 255
rgba = np.dstack([rgb, alpha]).astype(np.uint8)
ys, xs = np.nonzero(cut)
x0, x1, y0, y1 = xs.min() - 4, xs.max() + 5, ys.min() - 4, ys.max() + 5
rgba = rgba[y0:y1, x0:x1]
Image.fromarray(rgba).save("charm_tex.png")
Hc, Wc = rgba.shape[:2]

def poly(mask):
    c = max(measure.find_contours(np.pad(mask, 1).astype(float), 0.5), key=len)
    c = measure.approximate_polygon(c, tolerance=0.9 * S)
    return [((p[1] - 1 - x0) / Wc, (p[0] - 1 - y0) / Hc) for p in c[:-1]]      # 0..1, y down

out = {"outer": poly(cut), "hole": poly(hole), "aspect": Wc / Hc,
       "ring": ((cx - x0) / Wc, (ty - y0) / Hc), "ring_r": tab_r / Wc}
json.dump(out, open("charm.json", "w"))
print("size", Wc, Hc, "outer pts", len(out["outer"]), "hole pts", len(out["hole"]))
prev = Image.new("RGBA", (Wc, Hc), (40, 70, 40, 255)); prev.alpha_composite(Image.fromarray(rgba))
prev.convert("RGB").resize((Wc // 2, Hc // 2)).save("charm_check.png")
