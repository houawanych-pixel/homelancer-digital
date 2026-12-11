"""Step 2 of 3 for Haven's ground: more detail + erosion, the way big open-world terrain is made.

In : src/haven_carved.f32 (1024x1024 float32, the game's Haven heights + the canyon), src/haven_color.png, src/haven.json
Out: src/haven_hi.f32 (2048x2048), src/haven_hi_color.png, src/haven_hi.json

1. Upscale 2x (2.4 m between points instead of 4.9 m) with smooth curves.
2. Detail: ridged noise scaled by how rugged the area already is (mountains get crags, the flat plain only small drifts).
3. Hydraulic erosion: water droplets run downhill, cut gullies and drop sediment in fans (as in Sebastian Lague's / World Machine's method).
4. Thermal erosion: anything steeper than loose rock can hold slides down into scree slopes.
5. Colour: the game's tint pulled to snow white, with darker blue-grey where water cut gullies.
"""
import json, sys, numpy as np
from scipy import ndimage
from numba import njit
from PIL import Image

@njit(cache=True)
def erode(h, drops, seed, sp):
    """Water droplets run downhill, pick up ground where they speed up and drop it where they slow (gullies + fans)."""
    np.random.seed(seed)
    n = h.shape[0]
    inertia, cap_k, min_cap, dep, ero, evap, grav = 0.1, 4.0, 0.01, 0.3, 0.3, 0.015, 4.0
    R = 3
    wsum = 0.0
    for oy in range(-R, R + 1):
        for ox in range(-R, R + 1):
            d = np.sqrt(ox * ox + oy * oy)
            if d <= R: wsum += R - d
    for _ in range(drops):
        x = np.random.random() * (n - 2 * R - 2) + R + 1; y = np.random.random() * (n - 2 * R - 2) + R + 1
        dx = 0.0; dy = 0.0; vel = 1.0; water = 1.0; sed = 0.0
        for _step in range(90):
            ix = int(x); iy = int(y); fx = x - ix; fy = y - iy
            h00 = h[iy, ix]; h10 = h[iy, ix + 1]; h01 = h[iy + 1, ix]; h11 = h[iy + 1, ix + 1]
            gx = (h10 - h00) * (1 - fy) + (h11 - h01) * fy
            gy = (h01 - h00) * (1 - fx) + (h11 - h10) * fx
            hh = h00 * (1 - fx) * (1 - fy) + h10 * fx * (1 - fy) + h01 * (1 - fx) * fy + h11 * fx * fy
            dx = dx * inertia - gx * (1 - inertia); dy = dy * inertia - gy * (1 - inertia)
            l = np.sqrt(dx * dx + dy * dy)
            if l < 1e-6: break
            dx /= l; dy /= l
            x += dx; y += dy
            if x < R + 1 or y < R + 1 or x >= n - R - 2 or y >= n - R - 2: break
            nix = int(x); niy = int(y); nfx = x - nix; nfy = y - niy
            nh = h[niy, nix] * (1 - nfx) * (1 - nfy) + h[niy, nix + 1] * nfx * (1 - nfy) + h[niy + 1, nix] * (1 - nfx) * nfy + h[niy + 1, nix + 1] * nfx * nfy
            dh = nh - hh
            cap = max(-dh / sp * 2.0, min_cap) * vel * water * cap_k
            if sed > cap or dh > 0:
                amt = min(dh, sed) if dh > 0 else (sed - cap) * dep
                sed -= amt
                h[iy, ix] += amt * (1 - fx) * (1 - fy); h[iy, ix + 1] += amt * fx * (1 - fy)
                h[iy + 1, ix] += amt * (1 - fx) * fy; h[iy + 1, ix + 1] += amt * fx * fy
            else:
                amt = min((cap - sed) * ero, -dh, 1.5)   # never dig more than 1.5 m in one step (stops runaway pits)
                for oy in range(-R, R + 1):
                    for ox in range(-R, R + 1):
                        d = np.sqrt(ox * ox + oy * oy)
                        if d <= R:
                            h[iy + oy, ix + ox] -= amt * (R - d) / wsum
                sed += amt
            vel = np.sqrt(max(vel * vel + dh * -grav / sp * 2.0, 0.0))
            water *= (1 - evap)
    return h

@njit(cache=True)
def thermal(h, talus, iters):
    """Anything steeper than loose rock can hold slides down into scree."""
    n = h.shape[0]
    for _ in range(iters):
        for y in range(1, n - 1):
            for x in range(1, n - 1):
                c = h[y, x]
                for oy in (-1, 0, 1):
                    for ox in (-1, 0, 1):
                        if ox == 0 and oy == 0: continue
                        d = c - h[y + oy, x + ox]
                        lim = talus * (1.414 if ox != 0 and oy != 0 else 1.0)
                        if d > lim:
                            m = (d - lim) * 0.25
                            h[y, x] -= m; h[y + oy, x + ox] += m; c -= m
    return h

src = sys.argv[1] if len(sys.argv) > 1 else "src"
info = json.load(open(f"{src}/haven.json"))
N0 = int(info["px"]); N = N0 * 2
span = float(info["span_m"]); sp = span / N
h = np.fromfile(f"{src}/haven_carved.f32", dtype=np.float32).reshape(N0, N0)
canyon_floor = 237.0 - 175.0

carved = h.copy()
# smooth the generator's knife-edge creases in the outer mountains (they read as black ruts), keep the canyon as cut
h = np.where(np.abs(h - 237.0) > 0.5, ndimage.gaussian_filter(h, 1.2), h).astype(np.float32)

# 2a. the plain: gentle swells and wind drifts instead of a table top (+/- ~9 m), not inside the canyon
rng = np.random.default_rng(7)
def value_noise(n, cells):
    g = rng.random((cells + 3, cells + 3)).astype(np.float32)
    return ndimage.zoom(g, n / cells, order=3)[:n, :n]
plain = (np.abs(carved - 237.0) < 0.5).astype(np.float32)
plain = ndimage.gaussian_filter(plain, 6)
swell = value_noise(N0, 8) * 12 + value_noise(N0, 24) * 5 + value_noise(N0, 64) * 1.5 - 9.25
h = h + swell * plain

# 2b. crags on the rugged ground, scaled by how rugged it already is
ridged = np.zeros_like(h); amp = 1.0; tot = 0.0
for cells in (16, 32, 64, 128, 256):
    v = 1.0 - np.abs(value_noise(N0, cells) * 2.0 - 1.0)
    ridged += v * v * amp; tot += amp; amp *= 0.5
ridged = ridged / tot - 0.35
m = ndimage.uniform_filter(h, 21); relief = np.sqrt(np.maximum(ndimage.uniform_filter(h * h, 21) - m * m, 0))
h = (h + ridged * np.clip(relief * 0.5, 0.0, 40.0) * (1 - plain)).astype(np.float32)
h0_lo = h.copy()
# 3. erosion at 4.9 m spacing: broad branching gullies instead of hair-thin trails
h = erode(h, N0 * N0 // 3, 3, span / N0)
h = np.clip(h, h0_lo - 60.0, h0_lo + 40.0).astype(np.float32)   # no pit or pile deeper than a real gully / fan
h = ndimage.median_filter(h, 3) * 0.3 + h * 0.7
cut_lo = h0_lo - h
# 1. then upscale to 2.4 m and add fine grit (scaled by slope) so close-up ground isn't smeared
h = ndimage.zoom(h, 2, order=3).astype(np.float32)
cut = ndimage.zoom(cut_lo, 2, order=1)
gy, gx = np.gradient(h, sp); slope = np.clip(np.hypot(gx, gy), 0, 3)
grit = value_noise(N, 512) + value_noise(N, 1024) * 0.5 - 0.75
h = (h + grit * (0.4 + slope * 1.6)).astype(np.float32)
h = thermal(h, 1.4 * sp, 6)        # ~55 deg: loose rock slides into scree, solid cliffs stay
# keep the canyon floor a clean frozen river bed and the plain flat enough to land on
print("eroded: max cut %.1f m, max fill %.1f m" % (cut.max(), -cut.min()))
h.astype(np.float32).tofile(f"{src}/haven_hi.f32")

# 5. colour
col = np.asarray(Image.open(f"{src}/haven_color.png").convert("RGB")).astype(np.float32) / 255
col = ndimage.zoom(col, (2, 2, 1), order=1)
col = col * 0.3 + np.array([0.95, 0.97, 1.0]) * 0.7
gully = np.clip(ndimage.gaussian_filter(cut, 1.5) / 6.0, 0, 1)[..., None]
fan = np.clip(-ndimage.gaussian_filter(cut, 2.0) / 4.0, 0, 1)[..., None]
col = col * (1 - gully * 0.35) + np.array([0.55, 0.62, 0.74]) * gully * 0.35
col = col * (1 - fan * 0.15) + np.array([1.0, 1.0, 1.0]) * fan * 0.15
Image.fromarray((np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{src}/haven_hi_color.png")
json.dump({"px": N, "spacing_m": sp, "min": float(h.min()), "max": float(h.max())}, open(f"{src}/haven_hi.json", "w"))
print("done", N, "px", sp, "m", h.min(), h.max())
