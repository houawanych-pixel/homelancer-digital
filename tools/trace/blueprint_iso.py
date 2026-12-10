#!/usr/bin/env python3
"""X-ray isometric of a ship's deck stack (owner's Blueprint Rules: "an X-ray isometric ... the hull as two 50 %
transparent silhouette planes crossing through the deck stack: a horizontal slice through the centre and a vertical
slice down the centre line"). Each deck in its own colour; the decks that have a v2 plan show rooms, roads and halls.
Heights can be stretched (vscale) so thin decks read in a very wide ship - the factor is printed on the picture.
usage: python3 -I blueprint_iso.py <ship id> [vscale]   -> eng/blender/iso.png"""
import json, os, sys, math
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MPoly
from shapely.geometry import Polygon, LineString
from shapely.ops import unary_union
from shapely import affinity

TR = os.path.dirname(os.path.abspath(__file__)); SID = sys.argv[1]
VS = float(sys.argv[2]) if len(sys.argv) > 2 else 3.0
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json"))); B = CFG["blender"]; FZ = B["floor_z"]; ORDER = B["order"]
COLS = {"lower": "#e6194b", "main": "#3cb44b", "upper": "#4363d8", "upper2": "#f58231", "upper3": "#911eb4", "upper4": "#46a0a0"}

def design_scale(dk):
    p = os.path.join(HERE, "design", dk + ".json")
    return float(json.load(open(p)).get("scale", 1.0)) if os.path.exists(p) else 1.0
SHIP_SC = max(design_scale(dk) for dk in ORDER)      # every deck drawn at the ship's current scale

def load(dk):
    p2 = os.path.join(OUT, "v2_%s.json" % dk)
    if os.path.exists(p2) and design_scale(dk) == SHIP_SC: return json.load(open(p2)), True, 1.0
    return json.load(open(os.path.join(OUT, "trace_%s.json" % dk))), False, SHIP_SC
def polys(lst, k=1.0):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if k != 1.0: g = affinity.scale(g, k, k, origin=(0, 0))
            if not g.is_empty: out += list(g.geoms) if hasattr(g, "geoms") else [g]
        except Exception: pass
    return out
C30, S30 = math.cos(math.radians(30)), math.sin(math.radians(30))
def iso(x, y, z): return ((x - y) * C30, (x + y) * S30 + z * VS)
def draw(ax, g, z, fc, a, ec="none", lw=0, zo=1):
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        if q.geom_type != "Polygon" or q.is_empty: continue
        ax.add_patch(MPoly([iso(x, y, z) for x, y in q.exterior.coords], closed=True, fc=fc, ec=ec, lw=lw, alpha=a, zorder=zo))

fig, ax = plt.subplots(figsize=(22, 16), dpi=100); ax.set_aspect("equal"); ax.axis("off")
outl = {}
for i, dk in enumerate(sorted(ORDER, key=lambda k: FZ[k])):
    d, v2, k = load(dk); z = FZ[dk]; col = COLS.get(dk, "#888")
    ol = unary_union(polys(d["outline"], k)); outl[dk] = ol
    zo = 10 + i * 10
    draw(ax, ol, z, col, 0.12, ec=col, lw=1.2, zo=zo)
    if v2:
        for r in d["rooms"]:
            g = unary_union(polys(r["poly"]))
            draw(ax, g, z, "#1e7a3e" if r["kind"] == "mech" else "#b0de8e", 0.55, ec="#1b2b1b", lw=0.3, zo=zo + 1)
        draw(ax, unary_union(polys(d["ways"].get("pilot", [])) or [Polygon()]), z, "#96c4f0", 0.7, zo=zo + 2)
        draw(ax, unary_union(polys(d["ways"].get("mech", [])) or [Polygon()]), z, "#1a4496", 0.6, zo=zo + 2)
        for h in d.get("halls", []):
            if h.get("aisle"): draw(ax, LineString(h["aisle"]).buffer(12.6, cap_style=2), z, "#1a4496", 0.45, zo=zo + 3)
        for rp in d.get("ramps", []):
            a_, b_ = iso(*rp["from"], z), iso(*rp["to"], z - rp.get("drop_m", 4))
            ax.annotate("", xy=b_, xytext=a_, arrowprops=dict(arrowstyle="-|>", color="#b35a00", lw=2.5), zorder=zo + 5)
    else:   # (old trace decks: their rooms too, lighter)
        for rp in d["rooms"]:
            draw(ax, unary_union(polys(rp["poly"], k)), z, "#1e7a3e" if rp["kind"] == "mech" else "#b0de8e", 0.25, ec=col, lw=0.3, zo=zo + 1)
        draw(ax, unary_union(polys(d["ways"].get("pilot", []), k) or [Polygon()]), z, "#96c4f0", 0.3, zo=zo + 2)
    for l in d["lifts"]:
        cx = (l["min"][0] + l["max"][0]) / 2 * k; cy = (l["min"][1] + l["max"][1]) / 2 * k
        p = iso(cx, cy, z); ax.plot(*p, "s", color="#f5cc3c", ms=4, zorder=zo + 4)
    lx, ly = iso(ol.bounds[2], ol.bounds[1], z)
    ax.text(lx + 4, ly, "%s  z %.0f m%s" % (d.get("name", dk).upper(), z, "" if v2 else "  (old trace, not redone yet)"), color=col, fontsize=9, fontweight="bold", zorder=200)
# hull: horizontal slice at mid height, vertical slice down the centre line (side profile)
allol = unary_union(list(outl.values()))
zmid = (min(FZ.values()) + max(FZ.values()) + 4) / 2
draw(ax, allol, zmid, "#9aa8b8", 0.25, ec="#4d5b6b", lw=1.5, zo=5)
pts = []
for dk, g in outl.items():
    s = g.intersection(LineString([(0, -1e4), (0, 1e4)]))
    for q in (s.geoms if hasattr(s, "geoms") else [s]):
        if q.geom_type == "LineString":
            ys = [c[1] for c in q.coords]; pts += [(min(ys), FZ[dk] - 1), (max(ys), FZ[dk] - 1), (min(ys), FZ[dk] + 4), (max(ys), FZ[dk] + 4)]
if pts:
    from scipy.spatial import ConvexHull
    P = np.array(pts); hu = ConvexHull(P)
    ax.add_patch(MPoly([iso(0, y, z) for y, z in P[hu.vertices]], closed=True, fc="#9aa8b8", ec="#4d5b6b", lw=1.5, alpha=0.3, zorder=6))
ax.autoscale_view()
ax.set_title("%s - X-RAY ISOMETRIC (heights x%.0f so the decks read; hull = two 50%% slices)" % (SID.replace("_", " ").upper(), VS), fontsize=12)
fig.savefig(os.path.join(OUT, "iso.png"), facecolor="white", bbox_inches="tight")
print("ok", SHIP_SC)
