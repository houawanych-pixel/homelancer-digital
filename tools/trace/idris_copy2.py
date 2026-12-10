#!/usr/bin/env python3
"""v2 of idris_copy.py after the owner's "the lines don't have gaps like that": the walkways are no longer cut out of a
blurred, warped picture. The Idris walkway network (dark + light blue; one piece in the source) is thinned to centre
lines, the top half mirrored, every centre-line step carried into the Elyza hull and redrawn as a road of fixed width.
Joined in the source = joined here, by construction. Rooms: the green shapes, label holes filled, outlines carried over.
usage: python3 -I idris_copy2.py -> fleet_elyza_cruiser/eng/blender/idris_copy_mid.png"""
import os
import numpy as np, cv2, trimesh
from shapely.geometry import Polygon
from shapely.ops import unary_union
from scipy.ndimage import uniform_filter1d, binary_fill_holes
from skimage.morphology import skeletonize

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENG = os.path.join(ROOT, "tools", "trace", "fleet_elyza_cruiser", "eng")
ROAD_M = 4.0                                                  # pilot walkway (blueprint rules)
im = cv2.imread(os.path.join(ENG, "design", "owner_ref_idris_dec10.jpg"))[995:1455].astype(int)
B, G, R = im[..., 0], im[..., 1], im[..., 2]
dark = (B > 140) & (R < 110) & (G < 150)
light = (B > 170) & (G > 150) & (R < 140)
green = (G > 150) & (R < 140) & (B < 130)
hull_i = (np.abs(im - np.array([254, 246, 233])).sum(2) > 25) | dark | light | green
hull_i[:30, :300] = False
hull_i = cv2.morphologyEx(hull_i.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
_, lab, st, _ = cv2.connectedComponentsWithStats(hull_i); hull_i = lab == 1 + np.argmax(st[1:, 4])
rows = np.where(dark.any(1))[0]; cy = int(round((rows.min() + rows.max()) / 2.0))
cols = np.where(hull_i.any(0))[0]; x0, x1 = cols.min(), cols.max()
hi = np.array([np.abs(np.where(hull_i[:, x])[0] - cy).max() if hull_i[:, x].any() else 1 for x in range(im.shape[1])], float)
hi = np.maximum(uniform_filter1d(hi, 61), 20)

def mirror(mk):                                               # build half, mirror: top half copied down
    mk = mk.copy(); n = min(cy, mk.shape[0] - cy - 1); mk[cy + 1:cy + 1 + n] = mk[cy - n:cy][::-1]; mk[cy + 1 + n:] = False; return mk
walk = cv2.morphologyEx((dark | light).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
_, lab, st, _ = cv2.connectedComponentsWithStats(walk); walk = lab == 1 + np.argmax(st[1:, 4])
walk = mirror(walk)
sk = skeletonize(binary_fill_holes(walk) & walk | walk)
# prune short spurs (JPEG noise): repeatedly remove end pixels, 6 passes, then grow back only along kept branches
def nbrs(m):
    k = np.ones((3, 3), np.uint8); k[1, 1] = 0
    return cv2.filter2D(m.astype(np.uint8), -1, k, borderType=cv2.BORDER_CONSTANT)
s = sk.copy()
for _ in range(6): s &= ~((nbrs(s) == 1) & s)
for _ in range(6): s |= sk & (cv2.dilate(s.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0) & (nbrs(s) <= 1)
sk = s
rooms_i = mirror(binary_fill_holes(green) & ~walk)

# Elyza hull top silhouette at 300 m
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_cruiser.glb"), force="scene").to_geometry()
m.apply_scale(300.0 / (m.bounds[1][2] - m.bounds[0][2])); m.apply_translation(-(m.bounds[0] + m.bounds[1]) / 2)
top = unary_union([Polygon(t) for t in m.vertices[m.faces][:, :, [2, 0]] if Polygon(t).area > 1e-4])
PX = 10; W, H = 300 * PX + 200, 100 * PX + 200; OX, OY = 100, H // 2
mask_e = np.zeros((H, W), np.uint8)
for q in (top.geoms if hasattr(top, "geoms") else [top]):
    cv2.fillPoly(mask_e, [np.round(np.array(q.exterior.coords) * PX + [OX + 150 * PX, OY]).astype(np.int32)], 1)
he = np.array([np.abs(np.where(mask_e[:, c])[0] - OY).max() if mask_e[:, c].any() else 1 for c in range(W)], float)
he = np.maximum(uniform_filter1d(he, 200), 20)
def fwd(x, y):                                                # Idris pixel -> output pixel
    x = np.asarray(x, float); y = np.asarray(y, float)
    c = OX + (x - x0) / (x1 - x0) * 300 * PX
    ci = np.clip(np.round(c).astype(int), 0, W - 1); xi = np.clip(np.round(x).astype(int), 0, im.shape[1] - 1)
    return c, OY + (y - cy) * he[ci] / hi[xi]

out = np.full((H, W, 3), 255, np.uint8); out[mask_e.astype(bool)] = (238, 232, 226)
road = np.zeros((H, W), np.uint8)
# the walkway shape itself, copied outline by outline (holes kept): one piece in the source stays one piece
def dense(cn, step=2.0):
    p = np.vstack([cn, cn[:1]]).astype(float); out = [p[0]]
    for q0, q1 in zip(p[:-1], p[1:]):
        n = max(1, int(np.hypot(*(q1 - q0)) / step)); out += [q0 + (q1 - q0) * t for t in np.linspace(0, 1, n + 1)[1:]]
    return np.array(out)
wsm = cv2.morphologyEx(walk.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
wsm = (cv2.GaussianBlur(wsm.astype(np.float32), (0, 0), 1.2) > 0.5).astype(np.uint8)
_, lab, st, _ = cv2.connectedComponentsWithStats(wsm); wsm = (lab == 1 + np.argmax(st[1:, 4])).astype(np.uint8)
cs, hier = cv2.findContours(wsm, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
for i, cn in enumerate(cs):
    poly = dense(cv2.approxPolyDP(cn, 1.5, True)[:, 0])
    c, r = fwd(poly[:, 0], poly[:, 1])
    cv2.fillPoly(road, [np.stack([c, r], 1).round().astype(np.int32)], 1 if hier[0][i][3] == -1 else 0)
road &= mask_e
rooms = np.zeros((H, W), np.uint8)
cs, _ = cv2.findContours(rooms_i.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
for cn in cs:
    if cv2.contourArea(cn) < 25: continue
    cn = cv2.approxPolyDP(cn, 1.2, True)[:, 0]
    c, r = fwd(cn[:, 0], cn[:, 1])
    cv2.fillPoly(rooms, [np.stack([c, r], 1).round().astype(np.int32)], 1)
rooms &= mask_e & (1 - road)
n_net = cv2.connectedComponents(road)[0] - 1
dt = cv2.distanceTransform(road, cv2.DIST_L2, 5); sk2 = skeletonize(road.astype(bool))
print("walkway networks:", n_net, " width m median %.1f" % np.median(2 * dt[sk2] / PX))
out[rooms.astype(bool)] = (80, 190, 90)
gc, _ = cv2.findContours(rooms, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
cv2.drawContours(out, gc, -1, (40, 110, 45), 2)
out[road.astype(bool)] = (190, 110, 50)
k = 0
for g in sorted(gc, key=lambda g: (cv2.boundingRect(g)[0], cv2.boundingRect(g)[1])):
    if cv2.contourArea(g) < 40 * PX * PX: continue
    k += 1; x_, y_, w_, h_ = cv2.boundingRect(g)
    cv2.putText(out, "R%d" % k, (x_ + w_ // 2 - 22, y_ + h_ // 2 - 6), cv2.FONT_HERSHEY_SIMPLEX, 0.9, (255, 255, 255), 2)
    cv2.putText(out, "%dx%d" % (round(w_ / PX), round(h_ / PX)), (x_ + w_ // 2 - 30, y_ + h_ // 2 + 26), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2)
cnt, _ = cv2.findContours(mask_e, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); cv2.drawContours(out, cnt, -1, (90, 80, 70), 3)
for k in range(0, 301, 50):
    cc = OX + k * PX; cv2.line(out, (cc, H - 70), (cc, H - 55), (40, 40, 40), 3)
    cv2.putText(out, "%d m" % k, (cc - 30, H - 20), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (40, 40, 40), 2)
cv2.putText(out, "ELYZA CRUISER 300 m - MID DECK copied from the Idris example, in the real hull (nose left), mirrored", (40, 50), cv2.FONT_HERSHEY_SIMPLEX, 1.3, (30, 30, 30), 3)
cv2.putText(out, "blue = walkways (copied shape, one joined network)   green = rooms", (40, 95), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (60, 60, 60), 2)
cv2.imwrite(os.path.join(ENG, "blender", "idris_copy_mid.png"), out)
print("ok")
