#!/usr/bin/env python3
"""Elyza capital ship (elyza_fleet_capital.glb, read only) scaled to the 600 m playable interior: the 11 floors of the
owner's floor plan, each cut from the real hull 1.5 m above its floor, placed in the fattest band of the body (y 20-80 m).
Outputs, all nose left, same scale, for Gemini to draw rooms into:
  capital_floor_side.png   side view with the 11 floors marked
  capital_floor_plans.png  each floor's real outline, top view, 10 m grid
  capital_floor_stack.png  exploded isometric stack of the real outlines"""
import os, numpy as np, cv2, trimesh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP
from shapely.geometry import Polygon
from shapely.ops import unary_union
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools/trace/fleet_elyza_capital/blender")
L = 600.0
FLOORS = [("1", "VENTRAL CARGO HOLD", 8), ("2", "LOWER ENGINEERING & STORAGE", 4), ("3", "MECH BAY & WORKSHOP", 8),
          ("4", "FIGHTER HANGAR", 12), ("5", "MAIN DECK", 4), ("6", "CREW QUARTERS", 4), ("7", "CREW QUARTERS & LOUNGE", 4),
          ("8", "RESEARCH LABS", 4), ("9", "TACTICAL & OPERATIONS", 4), ("10", "OFFICER QUARTERS", 4), ("11", "COMMAND BRIDGE", 4)]
BASE = 20.0
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_fleet_capital.glb"), force="scene").to_geometry()
m.apply_scale(L / m.extents[2]); m.apply_translation(-m.bounds.mean(0))
def section(y):
    s = m.section(plane_origin=[0, y, 0], plane_normal=[0, 1, 0])
    ps = [Polygon(e[:, [2, 0]]).buffer(0) for e in s.discrete if len(e) >= 4] if s is not None else []
    g = unary_union([p for p in ps if p.area > 4]).simplify(0.3)
    return g
fl = []; y = BASE
for num, name, h in FLOORS:
    g = section(y + 1.5); fl.append((num, name, y, h, g)); y += h
print("floors", [(f[0], f[2]) for f in fl])
def polys(g): return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if q.geom_type == "Polygon"]
# 1. side view
T = m.vertices[m.faces]
side = unary_union([Polygon(t) for t in T[:, :, [2, 1]] if Polygon(t).area > 1e-3])
fig, ax = plt.subplots(figsize=(22, 12), dpi=100)
for q in polys(side): ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc="#e6e9ee", ec="#333", lw=1.5))
cols = plt.cm.tab20(np.linspace(0, 1, 11))
for k, (num, name, y0, h, g) in enumerate(fl):
    ax.axhspan(y0, y0 + h, color=cols[k], alpha=0.45)
    ty = 160 - k * 0 - (10 - k) * 13 + 0
    ty = -20 + k * 15
    ax.annotate("F%s %s  (floor %+d m, %d m tall)" % (num, name, y0, h), xy=(300, y0 + h / 2), xytext=(330, ty), va="center", fontsize=9,
                arrowprops=dict(arrowstyle="-", color=cols[k], lw=1.2))
ax.set_xlim(-310, 560); ax.set_ylim(-155, 160); ax.set_aspect("equal"); ax.grid(alpha=0.25)
ax.set_title("ELYZA CAPITAL SHIP, playable interior 600 m, real hull side view, nose left: the 11 floors (coloured bands)", fontsize=14)
ax.set_xlabel("metres"); fig.savefig(os.path.join(OUT, "capital_floor_side.png"), bbox_inches="tight", facecolor="white"); plt.close(fig)
# 2. plans
fig, axs = plt.subplots(6, 2, figsize=(24, 40), dpi=80)
for k, ax in enumerate(axs.flat):
    if k >= len(fl): ax.set_axis_off(); continue
    num, name, y0, h, g = fl[::-1][k]
    for q in polys(g):
        ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc="#e6e9ee", ec="#222", lw=1.6))
        for hole in q.interiors: ax.add_patch(MP(np.array(hole.coords), closed=True, fc="white", ec="#222", lw=1.2))
    b = g.bounds
    ax.set_xlim(-305, 305); ax.set_ylim(-185, 185); ax.set_aspect("equal")
    ax.set_xticks(range(-300, 301, 50)); ax.set_xticklabels([str(v + 300) for v in range(-300, 301, 50)], fontsize=8)
    ax.set_yticks(range(-180, 181, 30)); ax.tick_params(labelsize=8)
    ax.set_xticks(range(-300, 301, 10), minor=True); ax.set_yticks(range(-180, 181, 10), minor=True)
    ax.grid(which="minor", alpha=0.12); ax.grid(which="major", alpha=0.35); ax.axhline(0, color="#c0392b", lw=0.8, ls="--")
    ax.set_title("FLOOR %s - %s   floor at %+d m, %d m tall   (%d m long, %d m wide)" % (num, name, y0, h, round(b[2] - b[0]), round(b[3] - b[1])), fontsize=13)
fig.suptitle("ELYZA CAPITAL SHIP 600 m - each floor's REAL outline from the model (top view, nose left, 10 m grid, red = centre line)", fontsize=20, y=0.995)
fig.tight_layout(); fig.savefig(os.path.join(OUT, "capital_floor_plans.png"), facecolor="white"); plt.close(fig)
# 3. exploded iso stack
C30 = np.cos(np.pi / 6)
def P(x, yy, z): return np.array([(x - yy) * C30, (x + yy) * 0.5 + z])
fig = plt.figure(figsize=(20, 40), dpi=80); ax = fig.add_axes([0, 0, 1, 0.96]); ax.set_aspect("equal"); ax.set_axis_off()
STEP = 200
for k in range(len(fl) - 1, -1, -1):
    num, name, y0, h, g = fl[k]
    off = np.array([0, k * STEP])
    th = 4 if h < 8 else 7
    for q in polys(g):
        R = np.array(q.exterior.coords)
        segs = sorted([(-(a[0] + b[0] + a[1] + b[1]), np.array([P(*a, 0), P(*b, 0), P(*b, th), P(*a, th)]) + off) for a, b in zip(R[:-1], R[1:])], key=lambda t: t[0])
        for _, quad in segs: ax.add_patch(MP(quad, closed=True, fc="#b9c0ca", ec="none"))
        ax.add_patch(MP(np.array([P(x, yy, th) for x, yy in R]) + off, closed=True, fc="#eef1f5", ec="#333", lw=1.1))
        for hole in q.interiors: ax.add_patch(MP(np.array([P(x, yy, th) for x, yy in np.array(hole.coords)]) + off, closed=True, fc="white", ec="#333", lw=0.8))
    lx = P(-300, 0, 0) + off
    ax.text(-560, lx[1] + 10, "FLOOR %s - %s\n(%d m tall)" % (num, name, h), fontsize=13, fontweight="bold", va="center")
for v in range(0, 601, 100):
    a = P(v - 300, 0, 0) + [0, -330]; ax.plot([a[0], a[0]], [a[1] - 4, a[1] + 4], color="k"); ax.text(a[0], a[1] - 18, "%d m" % v, ha="center", fontsize=11)
a0, a1 = P(-300, 0, 0) + [0, -330], P(300, 0, 0) + [0, -330]; ax.plot([a0[0], a1[0]], [a0[1], a1[1]], color="k", lw=1.5)
ax.set_xlim(-600, 520); ax.set_ylim(-640, (len(fl) - 1) * STEP + 330)
fig.suptitle("ELYZA CAPITAL SHIP - EXPLODED STACK OF THE REAL HULL FLOORS (600 m playable interior, nose forward-left)", fontsize=18, y=0.985)
fig.savefig(os.path.join(OUT, "capital_floor_stack.png"), facecolor="white"); plt.close(fig)
print("ok")
