#!/usr/bin/env python3
"""Owner, Dec 10: "Do it just like this one, copy it and put it into the ship." Copies the Idris mid-deck layout
(design/owner_ref_idris_dec10.jpg: dark blue walkways, light blue connectors, green rooms) into the real Elyza Cruiser
hull at 300 m, nose left. Length maps nose to tail; across, each column is stretched so the Idris hull's width fits the
Elyza hull's width there (both smoothed), so the layout bends to fit the silhouette instead of being cut off.
usage: python3 -I idris_copy.py -> fleet_elyza_cruiser/eng/blender/idris_copy_mid.png"""
import os
import numpy as np, cv2, trimesh
from shapely.geometry import Polygon
from shapely.ops import unary_union
from scipy.ndimage import uniform_filter1d, map_coordinates

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENG = os.path.join(ROOT, "tools", "trace", "fleet_elyza_cruiser", "eng")
im = cv2.imread(os.path.join(ENG, "design", "owner_ref_idris_dec10.jpg"))[995:1455].astype(int)
B, G, R = im[..., 0], im[..., 1], im[..., 2]
dark = (B > 140) & (R < 110) & (G < 150)
light = (B > 170) & (G > 150) & (R < 140)
green = (G > 150) & (R < 140) & (B < 130)
hull_i = (np.abs(im - np.array([254, 246, 233])).sum(2) > 25) | dark | light | green
hull_i[:30, :300] = False                                    # the title text
hull_i = cv2.morphologyEx(hull_i.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
n, lab, st, _ = cv2.connectedComponentsWithStats(hull_i)
hull_i = lab == 1 + np.argmax(st[1:, cv2.CC_STAT_AREA])
rows = np.where(dark.any(1))[0]; cy = (rows.min() + rows.max()) / 2.0    # Idris centre line (layout is mirrored)
cols = np.where(hull_i.any(0))[0]; x0, x1 = cols.min(), cols.max()
hi = np.array([np.abs(np.where(hull_i[:, x])[0] - cy).max() if hull_i[:, x].any() else 1 for x in range(im.shape[1])], float)
hi = np.maximum(uniform_filter1d(hi, 61), 20)

# Elyza hull top silhouette at 300 m, (z along, x across)
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_cruiser.glb"), force="scene").to_geometry()
m.apply_scale(300.0 / (m.bounds[1][2] - m.bounds[0][2]))
m.apply_translation(-(m.bounds[0] + m.bounds[1]) / 2)
top = unary_union([Polygon(t) for t in m.vertices[m.faces][:, :, [2, 0]] if Polygon(t).area > 1e-4])
PX = 10                                                       # output pixels per metre
W, H = 300 * PX + 200, 100 * PX + 200
OX, OY = 100, H // 2
mask_e = np.zeros((H, W), np.uint8)
for q in (top.geoms if hasattr(top, "geoms") else [top]):
    cv2.fillPoly(mask_e, [np.round(np.array(q.exterior.coords) * PX + [OX + 150 * PX, OY]).astype(np.int32)], 1)
he = np.array([np.abs(np.where(mask_e[:, c])[0] - OY).max() if mask_e[:, c].any() else 1 for c in range(W)], float)
he = np.maximum(uniform_filter1d(he, 61 * PX // 3), 20)

# warp: output (c, r) -> Idris (x, y)
c = np.arange(W)[None, :].repeat(H, 0).astype(float); r = np.arange(H)[:, None].repeat(W, 1).astype(float)
z = (c - OX) / PX                                             # 0..300 m from the nose
x = x0 + z / 300.0 * (x1 - x0)
xi = np.clip(np.round(x).astype(int), 0, im.shape[1] - 1)
y = cy + (r - OY) * hi[xi] / he[np.clip(c.astype(int), 0, W - 1)]
def warp(mk):
    return map_coordinates(mk.astype(float), [y, x], order=1, cval=0) > 0.5
D, L, Gm = warp(dark), warp(light), warp(green)
inside = mask_e.astype(bool)
def clean(mk, k):
    mk = cv2.GaussianBlur((mk & inside).astype(np.float32), (0, 0), k) > 0.5
    return cv2.morphologyEx(mk.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)).astype(bool)
def mirror(mk):                                               # build half, mirror (blueprint rule): top half copied down
    mk = mk.copy(); mk[OY + 1:] = mk[:OY][::-1][:H - OY - 1]; return mk
D, L, Gm = (mirror(warp_) for warp_ in (D, L, Gm))
D, L, Gm = clean(D, 4), clean(L, 4), clean(Gm, 4)
Gm &= ~D; L &= ~D
from scipy.ndimage import binary_fill_holes
def tidy(mk, min_m2, eps_m, fill):
    """straight clean edges: drop scraps, fill label holes (rooms), simplify each outline"""
    mk = mk.astype(np.uint8)
    if fill: mk = binary_fill_holes(mk).astype(np.uint8)
    cs, hier = cv2.findContours(mk, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    o = np.zeros_like(mk)
    if hier is None: return o.astype(bool)
    for i, cn in enumerate(cs):
        if hier[0][i][3] != -1: continue
        if cv2.contourArea(cn) < min_m2 * PX * PX: continue
        cv2.fillPoly(o, [cv2.approxPolyDP(cn, eps_m * PX, True)], 1)
        j = hier[0][i][2]
        while j != -1:
            if cv2.contourArea(cs[j]) > 20 * PX * PX: cv2.fillPoly(o, [cv2.approxPolyDP(cs[j], eps_m * PX, True)], 0)
            j = hier[0][j][0]
    return o.astype(bool)
Gm = tidy(Gm, 15, 1.0, True); L = tidy(L, 6, 0.6, True); D = tidy(D, 10, 0.6, False)
Gm &= ~D; L &= ~D & ~Gm

# corridor width check (metres) on the long walkways
dt = cv2.distanceTransform(D.astype(np.uint8), cv2.DIST_L2, 5)
sk = cv2.ximgproc.thinning(D.astype(np.uint8) * 255) > 0 if hasattr(cv2, "ximgproc") else None
from skimage.morphology import skeletonize
sk = skeletonize(D)
wid = 2 * dt[sk] / PX
print("walkway width m: median %.1f  10%% %.1f  90%% %.1f" % (np.median(wid), np.percentile(wid, 10), np.percentile(wid, 90)))

out = np.full((H, W, 3), 255, np.uint8)
out[inside] = (238, 232, 226)
out[Gm] = (80, 190, 90)
gc, _ = cv2.findContours(Gm.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
out[L] = (230, 190, 70)
out[D] = (190, 110, 50)
cv2.drawContours(out, gc, -1, (40, 110, 45), 2)
for k, g in enumerate(sorted(gc, key=lambda g: cv2.boundingRect(g)[0])):
    a = cv2.contourArea(g) / PX / PX
    if a < 40: continue
    x_, y_, w_, h_ = cv2.boundingRect(g)
    cv2.putText(out, "R%d" % (k + 1), (x_ + w_ // 2 - 22, y_ + h_ // 2 - 6), cv2.FONT_HERSHEY_SIMPLEX, 0.9, (255, 255, 255), 2)
    cv2.putText(out, "%dx%d" % (round(w_ / PX), round(h_ / PX)), (x_ + w_ // 2 - 30, y_ + h_ // 2 + 26), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2)
cnt, _ = cv2.findContours(mask_e, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
cv2.drawContours(out, cnt, -1, (90, 80, 70), 3)
for k in range(0, 301, 50):                                   # metre ticks
    cc = OX + k * PX; cv2.line(out, (cc, H - 70), (cc, H - 55), (40, 40, 40), 3)
    cv2.putText(out, "%d m" % k, (cc - 30, H - 20), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (40, 40, 40), 2)
cv2.putText(out, "ELYZA CRUISER 300 m - MID DECK copied from the Idris example, fitted to the real hull (nose left), mirrored", (40, 50), cv2.FONT_HERSHEY_SIMPLEX, 1.3, (30, 30, 30), 3)
cv2.putText(out, "dark blue = walkways   light blue = connectors   green = rooms", (40, 95), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (60, 60, 60), 2)
# pilot (0.6 m) and mech (3.6 m wide) to scale
cv2.rectangle(out, (OX + 5 * PX, H - 140), (OX + 5 * PX + int(3.6 * PX), H - 140 + int(3.6 * PX)), (40, 40, 160), -1)
cv2.putText(out, "mech 3.6 m", (OX + 5 * PX + 45, H - 110), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (40, 40, 160), 2)
os.makedirs(os.path.join(ENG, "blender"), exist_ok=True)
cv2.imwrite(os.path.join(ENG, "blender", "idris_copy_mid.png"), out)
print("ok")
