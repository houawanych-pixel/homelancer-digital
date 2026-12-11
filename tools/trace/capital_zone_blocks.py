#!/usr/bin/env python3
"""Elyza capital ship, 600 m playable interior, real hull (elyza_fleet_capital.glb, read only), filled belly to roof like
a real ship (owner: "that's not how a real ship is ... a 3D transparent block"). The body (y -30 to +130 m) is cut into
40 decks of 4 m; the 11 floor zones are blocks of whole decks, each deck the real hull slice at its height.
Drawn as transparent 3D blocks: assembled inside the X-ray hull, and exploded by zone. -> blender/capital_zone_blocks.png"""
import os, numpy as np, trimesh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP
from matplotlib.collections import PolyCollection
from shapely.geometry import Polygon
from shapely.ops import unary_union
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools/trace/fleet_elyza_capital/blender")
ZONES = [("VENTRAL CARGO HOLD", 16, "#5c6bc0"), ("LOWER ENGINEERING & STORAGE", 16, "#42a5f5"), ("MECH BAY & WORKSHOP", 24, "#e53935"),
         ("FIGHTER HANGAR", 24, "#8d6e63"), ("MAIN DECK", 12, "#43a047"), ("CREW QUARTERS", 16, "#9ccc65"), ("CREW QUARTERS & LOUNGE", 12, "#d4e157"),
         ("RESEARCH LABS", 12, "#26c6da"), ("TACTICAL & OPERATIONS", 12, "#ffa726"), ("OFFICER QUARTERS", 8, "#ab47bc"), ("COMMAND BRIDGE", 8, "#ec407a")]
Y0 = -30.0
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_fleet_capital.glb"), force="scene").to_geometry()
m.apply_scale(600 / m.extents[2]); m.apply_translation(-m.bounds.mean(0))
def section(y):
    s = m.section(plane_origin=[0, y, 0], plane_normal=[0, 1, 0])
    ps = [Polygon(e[:, [2, 0]]).buffer(0) for e in s.discrete if len(e) >= 4] if s is not None else []
    g = unary_union([p for p in ps if p.area > 6])
    return g.simplify(0.6) if not g.is_empty else g
def polys(g): return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if q.geom_type == "Polygon" and not q.is_empty]
# owner: decks evenly through the WHOLE ship; wings, fins and the belly fin are hull, not floor (like an airplane)
FIN_W = 10.0                                                  # anything thinner than 2 x this is fin / wing, not floor
lo, hi = m.bounds[0][1], m.bounds[1][1]
raw = []
for y in np.arange(np.floor(lo / 4) * 4, hi, 4.0):
    g = section(y + 2.0)
    if g.is_empty: continue
    body = g.buffer(-FIN_W).buffer(FIN_W).intersection(g)
    body = unary_union([q for q in polys(body) if q.area > 600]) if not body.is_empty else body
    fin = g.difference(body) if not body.is_empty else g
    raw.append((y, body, fin))
fl = [r for r in raw if not r[1].is_empty and r[1].area > 800]
w = np.array([h for _, h, _ in ZONES], float); cum = np.cumsum(w) / w.sum()
decks = []
for i, (y, body, fin) in enumerate(fl):
    zi = int(np.searchsorted(cum, (i + 0.5) / len(fl)))
    decks.append((zi, y, body))
fins = [(y, fin) for y, body, fin in raw]
print("all decks", len(raw), "floor decks", len(fl), "from", fl[0][0], "to", fl[-1][0])
ZH = {}
for zi, y, g in decks: ZH.setdefault(zi, []).append(y)
C30 = np.cos(np.pi / 6)
def P(x, yy, z): return np.array([(x - yy) * C30, (x + yy) * 0.5 + z])
def block(ax, g, z, h, col, off, a_side=0.10, a_top=0.16, lw=0.35):
    for q in polys(g):
        R = np.array(q.exterior.coords)
        quads = [np.array([P(*a, z), P(*b, z), P(*b, z + h), P(*a, z + h)]) + off for a, b in zip(R[:-1], R[1:])]
        ax.add_collection(PolyCollection(quads, facecolors=col, edgecolors="none", alpha=a_side))
        ax.add_patch(MP(np.array([P(x, yy, z + h) for x, yy in R]) + off, closed=True, fc=col, ec="none", alpha=a_top))
        ax.add_patch(MP(np.array([P(x, yy, z + h) for x, yy in R]) + off, closed=True, fill=False, ec=col, lw=lw, alpha=0.7))
fig = plt.figure(figsize=(30, 24), dpi=90)
fig.suptitle("ELYZA CAPITAL SHIP - 600 m, REAL hull, decks every 4 m through the whole ship. Colour = floor (11 zones). Grey = wings, fins, belly fin: hull, not floor", fontsize=20, y=0.985)
# assembled
ax = fig.add_axes([0.0, 0.0, 0.5, 0.94]); ax.set_aspect("equal"); ax.set_axis_off()
V, F = m.vertices, m.faces
tri = np.stack([P(V[F][..., 2], V[F][..., 0], V[F][..., 1])[0], P(V[F][..., 2], V[F][..., 0], V[F][..., 1])[1]], -1)
ax.add_collection(PolyCollection(tri[::2], facecolors=(0, 0, 0, 0.01), edgecolors=(0.1, 0.1, 0.2, 0.06), linewidths=0.25))
for y, f in fins:
    if not f.is_empty: block(ax, f, y, 4, "#9e9e9e", np.zeros(2), a_side=0.05, a_top=0.06, lw=0.2)
for zi, y, g in decks: block(ax, g, y, 4, ZONES[zi][2], np.zeros(2))
ax.set_xlim(-360, 470); ax.set_ylim(-330, 380)
ax.text(-350, 360, "ASSEMBLED - true heights inside the X-ray hull", fontsize=16, fontweight="bold")
# exploded by zone
bx = fig.add_axes([0.47, 0.0, 0.53, 0.94]); bx.set_aspect("equal"); bx.set_axis_off()
GAP = 105; zbase = {}
for zi, y, g in decks:
    off = np.array([0, zi * GAP]); block(bx, g, y, 4, ZONES[zi][2], off, a_side=0.16, a_top=0.22)
for y, f in fins:
    zs = [zi for zi, yy, _ in decks if yy == y]
    if zs and not f.is_empty: block(bx, f, y, 4, "#9e9e9e", np.array([0, zs[0] * GAP]), a_side=0.06, a_top=0.08, lw=0.2)
for zi, (name, h, col) in enumerate(ZONES):
    y = min(ZH[zi]); h = 4 * len(ZH[zi])
    zg = unary_union([g for zj, yy, g in decks if zj == zi and not g.is_empty])
    xs = np.array([P(x_, y_, y + h / 2) for q in polys(zg) for x_, y_ in np.array(q.exterior.coords)])
    lp = xs[np.argmin(xs[:, 0])] + [0, zi * GAP]
    bx.text(lp[0] - 20, lp[1], "%d. %s\n%d decks, %+d to %+d m" % (zi + 1, name, h // 4, y, y + h), fontsize=12, ha="right", va="center", color="black",
            bbox=dict(fc="white", ec=col, lw=2, pad=3))
for v in range(0, 601, 100):
    a = P(v - 300, 0, decks[0][1]) + [0, -120]; bx.plot([a[0]] * 2, [a[1] - 4, a[1] + 4], color="k"); bx.text(a[0], a[1] - 20, "%d m" % v, ha="center", fontsize=11)
a0, a1 = P(-300, 0, decks[0][1]) + [0, -120], P(300, 0, decks[0][1]) + [0, -120]; bx.plot([a0[0], a1[0]], [a0[1], a1[1]], color="k", lw=1.5)
bx.set_xlim(-640, 420); bx.set_ylim(-330, 1560)
bx.text(-620, 1520, "EXPLODED BY ZONE (pulled apart so each shows)", fontsize=16, fontweight="bold")
fig.savefig(os.path.join(OUT, "capital_zone_blocks.png"), facecolor="white"); print("ok")
