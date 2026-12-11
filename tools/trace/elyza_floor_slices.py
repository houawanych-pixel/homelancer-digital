#!/usr/bin/env python3
"""Elyza Cruiser at 300 m from the real GLB: the side silhouette with every 4 m floor marked, and each floor's own
outline (the hull cut at floor height + 1.5 m, so walls at head height), nose left, 10 m grid, all the same scale.
-> fleet_elyza_cruiser/eng/blender/elyza_floor_side.png and elyza_floor_plans.png"""
import os, numpy as np, cv2, trimesh
from shapely.geometry import Polygon
from shapely.ops import unary_union
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools/trace/fleet_elyza_cruiser/eng/blender")
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_cruiser.glb"), force="scene").to_geometry()
m.apply_scale(300 / (m.bounds[1][2] - m.bounds[0][2])); m.apply_translation(-(m.bounds[0] + m.bounds[1]) / 2)
T = m.vertices[m.faces]
side = unary_union([Polygon(t) for t in T[:, :, [2, 1]] if Polygon(t).area > 1e-4])
lo, hi = m.bounds[0][1], m.bounds[1][1]
def section(y):
    s = m.section(plane_origin=[0, y, 0], plane_normal=[0, 1, 0])
    if s is None: return None
    ps = [Polygon(e[:, [2, 0]]).buffer(0) for e in s.discrete if len(e) >= 4]
    g = unary_union([p for p in ps if p.area > 1]) if ps else None
    return g if g is not None and not g.is_empty else None
floors = []
y = np.floor(lo / 4) * 4
while y < hi:
    g = section(y + 1.5)
    if g is not None and g.area > 150: floors.append((y, g))
    y += 4
PX = 6
def grid(W, H, OX, OY, yr):
    im = np.full((H, W, 3), 255, np.uint8)
    for x in range(0, 301, 10):
        c = OX + x * PX; cv2.line(im, (c, OY - yr * PX), (c, OY + yr * PX), (190, 190, 190) if x % 50 == 0 else (230, 230, 230), 1)
    for v in range(-yr, yr + 1, 10):
        r = OY - v * PX; cv2.line(im, (OX, r), (OX + 300 * PX, r), (190, 190, 190) if v % 50 == 0 else (230, 230, 230), 1)
    return im
def draw(im, g, OX, OY, fill=(235, 225, 215), lw=2):
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        rings = [q.exterior] + list(q.interiors)
        for k, ring in enumerate(rings):
            p = np.array(ring.coords); p = np.round(np.c_[p[:, 0] * PX + OX + 150 * PX, OY - p[:, 1] * PX]).astype(np.int32)
            cv2.fillPoly(im, [p], fill if k == 0 else (255, 255, 255)); cv2.polylines(im, [p], True, (50, 50, 50), lw)
# side view with floor lines
W, H = 300 * PX + 260, 100 * PX + 120; OX, OY = 70, H // 2 + 10
im = grid(W, H, OX, OY, 50); draw(im, side, OX, OY, lw=3)
for i, (y, g) in enumerate(floors):
    r = OY - int(round(y * PX)); cv2.line(im, (OX, r), (OX + 300 * PX, r), (40, 40, 200), 1)
    cv2.putText(im, "F%d  %+d m" % (i + 1, y), (OX + 300 * PX + 10, r + 5), 0, 0.45, (40, 40, 200), 1)
for x in range(0, 301, 50): cv2.putText(im, "%d m" % x, (OX + x * PX - 20, H - 15), 0, 0.6, (40, 40, 40), 2)
cv2.putText(im, "SIDE VIEW, real Elyza GLB, 300 m, nose left. Red lines = floors every 4 m (F1 = lowest).", (30, 30), 0, 0.7, (30, 30, 30), 2)
cv2.imwrite(os.path.join(OUT, "elyza_floor_side.png"), im)
# floor plans: 2 columns
tiles = []
for i, (y, g) in enumerate(floors):
    w, h = 300 * PX + 100, 100 * PX + 70; ox, oy = 50, h // 2 + 15
    t = grid(w, h, ox, oy, 50); draw(t, g, ox, oy)
    cv2.line(t, (ox, oy), (ox + 300 * PX, oy), (0, 0, 200), 1)
    cv2.putText(t, "F%d  floor at %+d m   (%d m long, %d m wide)" % (i + 1, y, round(g.bounds[2] - g.bounds[0]), round(g.bounds[3] - g.bounds[1])), (20, 28), 0, 0.75, (30, 30, 30), 2)
    cv2.rectangle(t, (0, 0), (w - 1, h - 1), (160, 160, 160), 2)
    tiles.append(t)
if len(tiles) % 2: tiles.append(np.full_like(tiles[0], 255))
sheet = np.vstack([np.hstack(tiles[k:k + 2]) for k in range(0, len(tiles), 2)])
hdr = np.full((60, sheet.shape[1], 3), 255, np.uint8)
cv2.putText(hdr, "ELYZA CRUISER 300 m - each floor's own outline (hull cut 1.5 m above the floor), top view, nose left, 10 m grid, same scale", (20, 40), 0, 1.0, (30, 30, 30), 2)
cv2.imwrite(os.path.join(OUT, "elyza_floor_plans.png"), np.vstack([hdr, sheet]))
print(len(floors), "floors", [int(y) for y, _ in floors])
