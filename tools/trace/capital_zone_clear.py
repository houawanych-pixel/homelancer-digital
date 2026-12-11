#!/usr/bin/env python3
"""Readable version of capital_zone_blocks.py (owner: "this is hard to read"): same decks and zones, drawn as
(1) a SIDE CUTAWAY down the centre line: every 4 m deck a coloured strip, wings/fins grey, and
(2) an exploded isometric of SOLID zone blocks (each zone = its widest deck outline extruded to the zone height).
-> blender/capital_zone_clear.png"""
import os, runpy, numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP, Rectangle
from shapely.geometry import LineString, Polygon
from shapely.ops import unary_union
import matplotlib.colors as mc
HERE = os.path.dirname(os.path.abspath(__file__))
plt_savefig = plt.Figure.savefig; plt.Figure.savefig = lambda *a, **k: None   # reuse the deck maths without redrawing the old sheet
G = runpy.run_path(os.path.join(HERE, "capital_zone_blocks.py")); plt.Figure.savefig = plt_savefig
ZONES, decks, raw, polys, m, OUT = G["ZONES"], G["decks"], G["raw"], G["polys"], G["m"], G["OUT"]
def dark(c, k=0.55): r, g, b = mc.to_rgb(c); return (r * k, g * k, b * k)
fig = plt.figure(figsize=(26, 32), dpi=85)
fig.suptitle("ELYZA CAPITAL SHIP - 600 m, real hull. Coloured = walkable floors (11 zones). Grey = wings and fins (hull, not floor)", fontsize=22, y=0.99)
# 1. side cutaway on the centre line
ax = fig.add_axes([0.05, 0.64, 0.9, 0.32])
side = unary_union([Polygon(t) for t in m.vertices[m.faces][:, :, [2, 1]] if Polygon(t).area > 1e-3])
for q in polys(side): ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc="#f2f2f2", ec="#555", lw=1.2))
line = LineString([(-400, 0), (400, 0)])
zmap = {y: zi for zi, y, _ in decks}
for y, body, fin in raw:
    for geom, col in ((fin, "#bdbdbd"), (body, ZONES[zmap[y]][2] if y in zmap else "#bdbdbd")):
        if geom.is_empty: continue
        cut = geom.intersection(line)
        for seg in (cut.geoms if hasattr(cut, "geoms") else [cut]):
            if seg.is_empty or seg.length < 0.5: continue
            x0, x1 = sorted([seg.coords[0][0], seg.coords[-1][0]])
            ax.add_patch(Rectangle((x0, y), x1 - x0, 4, fc=col, ec="white", lw=0.4))
ax.set_xlim(-310, 310); ax.set_ylim(-155, 155); ax.set_aspect("equal")
ax.set_xticks(range(-300, 301, 50)); ax.set_xticklabels([str(v + 300) + " m" for v in range(-300, 301, 50)], fontsize=11)
ax.set_yticks(range(-150, 151, 25)); ax.tick_params(labelsize=10); ax.grid(alpha=0.2)
ax.set_title("SIDE CUTAWAY down the centre line, nose left. Each strip = one 4 m deck", fontsize=16)
# 2. exploded solid zone blocks
C30 = np.cos(np.pi / 6)
def P(x, yy, z): return np.array([(x - yy) * C30, (x + yy) * 0.5 + z])
# owner: "every part needs to be separate": one tile per zone, 3 across, no overlap
for zi in range(len(ZONES)):
    name, _, col = ZONES[zi]
    r, c = divmod(zi, 3)
    bx = fig.add_axes([0.01 + c * 0.33, 0.445 - r * 0.148, 0.31, 0.145]); bx.set_aspect("equal"); bx.set_axis_off()
    zd = [(y, g) for zj, y, g in decks if zj == zi]
    y0 = min(y for y, _ in zd); h = 4 * len(zd)
    for k, (y, g) in enumerate(zd):                          # each deck its own slab, stacked at true spacing
        for q in polys(g):
            R = np.array(q.exterior.coords)
            quads = sorted([(-(a_[0] + b_[0] + a_[1] + b_[1]), np.array([P(*a_, y - y0), P(*b_, y - y0), P(*b_, y - y0 + 3), P(*a_, y - y0 + 3)])) for a_, b_ in zip(R[:-1], R[1:])], key=lambda t: t[0])
            for _, qd in quads: bx.add_patch(MP(qd, closed=True, fc=dark(col, 0.7), ec="none"))
            bx.add_patch(MP(np.array([P(x, yy, y - y0 + 3) for x, yy in R]), closed=True, fc=col, ec=dark(col), lw=0.8))
    bx.set_xlim(-420, 420); bx.set_ylim(-280, 330)
    bx.set_title("%d. %s  -  %d decks, %d m tall" % (zi + 1, name, len(zd), h), fontsize=15, fontweight="bold", color=dark(col, 0.8))
fig.savefig(os.path.join(OUT, "capital_zone_clear.png"), facecolor="white"); print("ok")
