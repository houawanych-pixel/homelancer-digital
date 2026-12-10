#!/usr/bin/env python3
"""Elyza Cruiser at 300 m: TOP view of the mech skeleton in the real GLB hull, nose left, at the same scale as the
side view and lined up under it (owner, Dec 10: "let's do the top"). Each hall is drawn at its own height: its box
cut by the hull's slice at that floor, so it never pokes outside the ship. Spines are 25.2 m wide on the centre line.
usage: python3 -I spine_top.py  -> tools/trace/fleet_elyza_cruiser/eng/blender/spine_top_side.png (side over top)"""
import os, json
import numpy as np, trimesh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MPoly
from shapely.geometry import Polygon, box, LineString
from shapely.ops import unary_union
from scipy.interpolate import splprep, splev

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools", "trace", "fleet_elyza_cruiser", "eng", "blender")
SPEC = json.load(open(os.path.join(OUT, "..", "design", "spine_300.json")))
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_cruiser.glb"), force="scene").to_geometry()
m.apply_scale(300.0 / (m.bounds[1][2] - m.bounds[0][2]))
top = unary_union([Polygon(t) for t in m.vertices[m.faces][:, :, [2, 0]] if Polygon(t).area > 1e-4])   # (z, x)
def slice_at(y):
    """the hull's floor plan at height y, as (z, x) polygons"""
    sec = m.section(plane_origin=[0, y, 0], plane_normal=[0, 1, 0])
    if sec is None: return Polygon()
    ps = []
    for e in sec.discrete:
        if len(e) >= 4: ps.append(Polygon(e[:, [2, 0]]).buffer(0))
    g = unary_union(ps) if ps else Polygon()
    return g.buffer(0)
import sys
W = float(os.environ.get("SPINE_W", "25.2"))
WB = float(sys.argv[1]) if len(sys.argv) > 1 else 25.2   # rib/cage width (spine stays 25.2)
TAG = sys.argv[2] if len(sys.argv) > 2 else ""
C = {"mech": "#1e7a3e", "eng": "#c0392b", "cargo": "#8e6b3a", "spine": "#1a4496", "curve": "#c0392b"}
fig, ax = plt.subplots(figsize=(22, 8), dpi=100)
def fill(g, col, a, z, ec="none", lw=0):
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        if q.geom_type == "Polygon" and not q.is_empty:
            ax.add_patch(MPoly(np.array(q.exterior.coords), closed=True, fc=col, ec=ec, lw=lw, alpha=a, zorder=z))
fill(top, "#c9d2dc", 0.55, 0, ec="#45525f", lw=1.2)
for b in sorted(SPEC["blocks"], key=lambda b: b["y"]):
    hull_here = slice_at(b["y"] + 1.0)
    g = box(b["z"][0], -60, b["z"][1], 60).intersection(hull_here.buffer(-1.5))
    fill(g, C[b["kind"]], 0.25, 3, ec="#111", lw=0.6)
    if not g.is_empty:
        c = g.representative_point(); bx = g.bounds
        w = bx[3] - bx[1]
        cy = {"cargo": bx[1] + 4, "mech": bx[3] - 6}.get(b["kind"], c.y) if b["kind"] in ("cargo", "mech") and b["z"][0] < 30 else c.y
        cx = (b["z"][0] + b["z"][1]) / 2 if b["kind"] in ("cargo", "mech") else c.x
        ax.text(cx, cy, "%s\n%.0f x %.0f m" % (b["name"].split("\n")[0], b["z"][1] - b["z"][0], w), ha="center", va="center", fontsize=8,
                color="white", fontweight="bold", zorder=6)
T = SPEC["top"]; HULL = slice_at(T["y_level"] + 1.0).buffer(-1.5)
def smooth(pts, n=120):
    P = np.array(pts, float)
    if len(P) < 3: return P
    tck, _ = splprep([P[:, 0], P[:, 1]], s=0, k=min(3, len(P) - 1))
    return np.array(splev(np.linspace(0, 1, n), tck)).T
def band(pts):
    a = smooth(pts); L = LineString(a).buffer(WB / 2, cap_style=2, join_style=1)
    b = a.copy(); b[:, 1] *= -1; R = LineString(b).buffer(WB / 2, cap_style=2, join_style=1)
    return unary_union([L, R])
spine = LineString(T["spine"]).buffer(W / 2, cap_style=2)
cage = band(T["cage"]); ribs = unary_union([band(r) for r in T["ribs"]])
bones = unary_union([spine, cage, ribs]).intersection(HULL)
fill(bones, "#c0392b", 0.55, 5, ec="#5a120b", lw=1.0)
for pts, lab in [(T["spine"], "SPINE"), (T["cage"], "RIB CAGE")] + [(r, "RIB %d" % (i + 1)) for i, r in enumerate(T["ribs"])]:
    a = smooth(pts)
    for sgn in ((1,) if lab == "SPINE" else (1, -1)):
        ax.plot(a[:, 0], a[:, 1] * sgn, color="white", lw=0.8, ls="--", zorder=6)
    m = a[len(a) // 2]
    ax.text(m[0], m[1] + (0 if lab == "SPINE" else 0), lab, ha="center", va="center", fontsize=8, color="white", fontweight="bold", zorder=7,
            bbox=dict(fc="#5a120b", ec="none", pad=1.5))
ax.text(-155, -52, "Spine %.1f m (%d mechs abreast)." % (W, round(W / 4.2)) + " Rib cage and ribs %.1f m (%d mechs abreast), cut" % (WB, round(WB / 4.2)) + " to the hull at the mech bay floor. Ribs and cage mirrored both sides.", fontsize=8, color="#333")
ax.annotate("NOSE", xy=(-152, 52), xytext=(-125, 52), arrowprops=dict(arrowstyle="-|>", lw=1.5), fontsize=9, va="center", fontweight="bold")
ax.set_xlim(-158, 158); ax.set_ylim(-58, 58); ax.set_aspect("equal")
ax.set_xlabel("along the ship (m), nose left", fontsize=9); ax.set_ylabel("across (m)", fontsize=9)
ax.set_title("TOP VIEW: the skeleton - spine, rib cage and ribs (red), halls faint underneath", fontsize=11)
fig.savefig(os.path.join(OUT, "spine_top%s.png" % TAG), bbox_inches="tight", facecolor="white")
import cv2
a = cv2.imread(os.path.join(OUT, "spine_side.png")); b = cv2.imread(os.path.join(OUT, "spine_top%s.png" % TAG))
w = max(a.shape[1], b.shape[1])
pad = lambda im: cv2.copyMakeBorder(im, 0, 0, 0, w - im.shape[1], cv2.BORDER_CONSTANT, value=(255, 255, 255))
cv2.imwrite(os.path.join(OUT, "spine_top_side%s.png" % TAG), np.vstack([pad(a), pad(b)]))
print("ok")
