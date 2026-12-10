#!/usr/bin/env python3
"""Elyza Cruiser at 300 m: side view of the mech skeleton inside the real GLB hull (owner, Dec 10 2026: "show me the
spine now ... do a side view ... draw where the engine room is"). The hull silhouette is the model's own side
outline (assets/ships/fleet/elyza_cruiser.glb, read only), nose to the left (-Z, the game's forward).
Mech levels are two 4 m decks (8 m); the spine is a 25.2 m wide mech road that slopes between levels (1 in 7).
usage: python3 -I spine_side.py  -> tools/trace/fleet_elyza_cruiser/eng/blender/spine_side.png"""
import os, json
import numpy as np, trimesh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MPoly, Rectangle, FancyArrowPatch
from shapely.geometry import Polygon
from shapely.ops import unary_union

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools", "trace", "fleet_elyza_cruiser", "eng", "blender")
L = 300.0
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_cruiser.glb"), force="scene").to_geometry()
m.apply_scale(L / (m.bounds[1][2] - m.bounds[0][2]))
side = unary_union([Polygon(t) for t in m.vertices[m.faces][:, :, [2, 1]] if Polygon(t).area > 1e-4])
SPEC = json.load(open(os.path.join(OUT, "..", "design", "spine_300.json")))
fig, ax = plt.subplots(figsize=(22, 9), dpi=100)
for g in getattr(side, "geoms", [side]):
    ax.add_patch(MPoly(np.array(g.exterior.coords), closed=True, fc="#c9d2dc", ec="#45525f", lw=1.2, alpha=0.55, zorder=0))
y0, y1 = m.bounds[0][1], m.bounds[1][1]
for y in np.arange(np.ceil(y0 / 4) * 4, y1, 4):
    ax.axhline(y, color="#8fa3b8", lw=0.3, zorder=1)
C = {"mech": "#1e7a3e", "spine": "#1a4496", "ramp": "#ff8a1e", "pilot": "#b0de8e", "eng": "#c0392b", "cargo": "#8e6b3a"}
for b in SPEC["blocks"]:          # halls drawn as their side section: z from..to, floor y, height
    col = C[b["kind"]]
    ax.add_patch(Rectangle((b["z"][0], b["y"]), b["z"][1] - b["z"][0], b["h"], fc=col, ec="#111", lw=0.8, alpha=0.6, zorder=3))
    ax.text((b["z"][0] + b["z"][1]) / 2, b["y"] + b["h"] / 2, b["name"], ha="center", va="center", fontsize=8.5,
            color="white", fontweight="bold", zorder=6)
for s in SPEC["spine"]:          # sloped mech road: a band 8 m tall along a polyline of (z, floor y)
    P = s["pts"]
    for (za, ya), (zb, yb) in zip(P[:-1], P[1:]):
        col = C["ramp"] if abs(yb - ya) > 0.1 else C["spine"]
        ax.add_patch(MPoly([(za, ya), (zb, yb), (zb, yb + 8), (za, ya + 8)], closed=True, fc=col, ec="#0d1f45", lw=0.8, alpha=0.75, zorder=4))
        if abs(yb - ya) > 0.1:
            ax.add_patch(FancyArrowPatch((za, ya + 4), (zb, yb + 4), arrowstyle="-|>", mutation_scale=12, color="white", lw=1.4, zorder=7))
            ax.text((za + zb) / 2, (ya + yb) / 2 + 9.5, "ramp 1:%.0f" % (abs(zb - za) / abs(yb - ya)), ha="center", fontsize=7.5, color="#7a3d00", zorder=7)
    mz = (P[0][0] + P[-1][0]) / 2; my = min(p_[1] for p_ in P)
    up = s.get("label", "above") == "above"
    ax.text(mz, (max(p_[1] for p_ in P) + 11) if up else (my - 4), s["name"], ha="center", fontsize=8, color="#0d1f45", fontweight="bold", zorder=7)
# the owner's curved spines: a smooth 8 m tall band along a spline of (z, floor y); steepest part reported
from scipy.interpolate import splprep, splev
for cv in SPEC.get("curves", []):
    P = np.array(cv["pts"], float)
    tck, _ = splprep([P[:, 0], P[:, 1]], s=len(P) * 0.8, k=3)
    zz, yy = splev(np.linspace(0, 1, 300), tck)
    ax.add_patch(MPoly(np.c_[np.r_[zz, zz[::-1]], np.r_[yy, yy[::-1] + 8]], closed=True, fc="#c0392b", ec="#6b1a12", lw=0.8, alpha=0.55, zorder=5))
    dz = np.diff(zz); dy = np.diff(yy); sl = np.abs(dy) / np.maximum(np.abs(dz), 1e-6)
    k = int(np.argmax(sl)); cv["steepest"] = round(1 / max(sl[k], 1e-6), 1); cv["steep_at"] = round(float(zz[k]), 0)
    up = cv.get("label", "above") == "above"
    ax.text(float(np.mean(zz)), (yy.max() + 10.5) if up else (yy.min() - 4.5), "%s - steepest 1:%.1f at %d m" % (cv["name"], cv["steepest"], cv["steep_at"]),
            ha="center", fontsize=8, color="#6b1a12", fontweight="bold", zorder=7)
    print(cv["name"], "steepest 1:%.1f at z %d" % (cv["steepest"], cv["steep_at"]))
# scale figures
ax.add_patch(Rectangle((-142, -12), 3.6, 6, fc="#0d2b6e", zorder=8)); ax.text(-140, -4.5, "mech 6 m", ha="center", fontsize=7)
ax.add_patch(Rectangle((-134, -12), 0.6, 1.8, fc="#3d8fe0", zorder=8)); ax.text(-133.7, -9.5, "pilot", ha="center", fontsize=7)
ax.annotate("NOSE", xy=(-152, y1 + 4), xytext=(-125, y1 + 4), arrowprops=dict(arrowstyle="-|>", lw=1.5), fontsize=9, va="center", fontweight="bold")
ax.set_xlim(-158, 158); ax.set_ylim(y0 - 6, y1 + 9); ax.set_aspect("equal")
ax.set_xlabel("along the ship (m), nose left", fontsize=9); ax.set_ylabel("height (m)", fontsize=9)
ax.set_title("ELYZA CRUISER, 300 m - SIDE VIEW OF THE MECH SKELETON in the real hull. Thin lines = 4 m decks; mech levels = 2 decks (8 m); spine = 25.2 m wide mech road", fontsize=11)
ax.grid(False)
fig.savefig(os.path.join(OUT, "spine_side.png"), bbox_inches="tight", facecolor="white")
print("ok")
