#!/usr/bin/env python3
"""Side view (long section down the centre line) and cross section (through the mech bay) of a ship's decks, in
metres, from the deck plans (v2 where there is one, else the trace) and the design files: every deck's floor and
ceiling, the two-deck mech bay, the tall reactor hall, mech ramps sloping through the floors, mech headroom.
usage: python3 -I blueprint_side.py <ship id> [cut_y]   -> eng/blender/side_views.png"""
import json, os, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon as MPoly, FancyArrowPatch
from shapely.geometry import Polygon, LineString, box
from shapely.ops import unary_union

TR = os.path.dirname(os.path.abspath(__file__)); SID = sys.argv[1]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json"))); B = CFG["blender"]
FZ = B["floor_z"]; ORDER = B["order"]
CUT_Y = float(sys.argv[2]) if len(sys.argv) > 2 else 24.2
SLAB = 0.6                      # floor structure, m
C = {"pilot": "#b0de8e", "mech": "#1e7a3e", "pway": "#96c4f0", "mway": "#1a4496", "ramp": "#ff9d2e", "hull": "#d5dbe3"}

def load(dk):
    for f in ("v2_%s.json", "trace_%s.json"):
        p = os.path.join(OUT, f % dk)
        if os.path.exists(p): return json.load(open(p)), f.startswith("v2")
def polys(lst):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if not g.is_empty: out.append(g)
        except Exception: pass
    return out
def spans(geom, line):
    """the stretches of a plan shape along a cut line -> list of (a, b) in the line's own coordinate"""
    x = geom.intersection(line); out = []
    for s in (x.geoms if hasattr(x, "geoms") else [x]):
        if s.geom_type == "LineString" and s.length > 0.2:
            out.append(tuple(sorted((line.project(s.boundary.geoms[0]), line.project(s.boundary.geoms[1])))))
    return out

decks = {dk: load(dk) for dk in ORDER}
designs = {}
for dk in ORDER:
    p = os.path.join(HERE, "design", dk + ".json")
    if os.path.exists(p): designs[dk] = json.load(open(p))
top = max(FZ.values()) + 4
fig, (a1, a2) = plt.subplots(2, 1, figsize=(18, 14), dpi=110, gridspec_kw={"height_ratios": [1, 1]})

def section(ax, line, along_label, xlim):
    """draw every deck cut by the line: floor slabs, rooms (light / dark green), roads, open voids"""
    hull_pts = []
    for dk in ORDER:
        (d, v2) = decks[dk]; z = FZ[dk]
        ol = unary_union(polys(d["outline"]))
        for a, b in spans(ol, line):
            ax.add_patch(Rectangle((a, z - SLAB), b - a, SLAB, fc="#555", ec="none", zorder=3))
            hull_pts += [(a, z - SLAB - 0.5), (b, z - SLAB - 0.5), (a, z + 4.0), (b, z + 4.0)]
        tall = {h["name"] for h in d.get("halls", [])}
        for r in d["rooms"]:
            g = unary_union(polys(r["poly"]))
            h = 8.0 - SLAB if (r["kind"] == "mech" or r["name"] in tall) else 4.0 - SLAB
            if r["name"] == "Reactor Hall": h = max(FZ.values()) + 4 - z - SLAB
            for a, b in spans(g, line):
                ax.add_patch(Rectangle((a, z), b - a, h, fc=C["mech" if h > 4 else "pilot"], ec="#2a5a2a", lw=0.5, alpha=0.55, zorder=4))
                if b - a > 5: ax.text((a + b) / 2, z + min(h, 3.4) / 2, r["name"], ha="center", va="center", fontsize=5.5, zorder=6,
                                     color="white" if h > 4 else "#123")
        for kind, col in (("pilot", C["pway"]), ("mech", C["mway"])):
            g = unary_union(polys(d["ways"].get(kind, [])))
            hh = 8.0 - SLAB if kind == "mech" else 4.0 - SLAB
            for a, b in spans(g, line):
                ax.add_patch(Rectangle((a, z), b - a, hh, fc=col, ec="none", alpha=0.35, zorder=3.5))
        for g in polys(d.get("void", [])):
            for a, b in spans(g, line):
                ax.add_patch(Rectangle((a, z - SLAB), b - a, SLAB + 0.05, fc="white", ec="#8a6fb0", hatch="///", lw=0.4, zorder=3.6))
        ax.text(xlim[1] + 1, z + 1.6, "%s  z %.0f m" % (d.get("name", dk).upper(), z), fontsize=7, va="center")
        ax.plot([xlim[0], xlim[1]], [z, z], color="#999", lw=0.3, ls=":", zorder=1)
    if hull_pts:
        from scipy.spatial import ConvexHull
        P = np.array(hull_pts); hu = ConvexHull(P)
        ax.add_patch(MPoly(P[hu.vertices], closed=True, fc=C["hull"], ec="#6b7a8c", lw=1.2, alpha=0.5, zorder=0))
    # ramps from the design files
    for dk, sp in designs.items():
        for rp in sp.get("ramps", []):
            a = LineString([rp["from"], rp["to"]])
            if line.distance(a) > 5: continue
            s0, s1 = line.project(a.boundary.geoms[0]), line.project(a.boundary.geoms[1])
            z0 = FZ[dk]; z1 = z0 - rp.get("drop_m", 4)
            if abs(s1 - s0) < 2: s1 = s0 + 1.0
            ax.add_patch(MPoly([(s0, z0), (s1, z1), (s1, z1 - SLAB), (s0, z0 - SLAB)], closed=True, fc=C["ramp"], ec="#b35a00", alpha=0.8, zorder=7))
            ax.add_patch(FancyArrowPatch((s0, z0 + 1), (s1, z1 + 1), arrowstyle="-|>", mutation_scale=14, color="#b35a00", lw=1.6, zorder=8))
            ax.text((s0 + s1) / 2, (z0 + z1) / 2 + 2.2, "MECH RAMP %.0f m, %.0f m drop (1:%.1f)" % (abs(s1 - s0), z0 - z1, abs(s1 - s0) / max(z0 - z1, .1)),
                    ha="center", fontsize=6.5, color="#7a3d00", fontweight="bold", zorder=9)
    # mech + pilot to scale
    mx = xlim[0] + 3; mz = FZ["main"]
    ax.add_patch(Rectangle((mx, mz), 3.6, 6.0, fc="#0d2b6e", alpha=0.85, zorder=9)); ax.text(mx + 1.8, mz + 6.3, "mech 6.0 m", ha="center", fontsize=6)
    ax.add_patch(Rectangle((mx + 5, mz), 0.5, 1.8, fc="#3d8fe0", zorder=9)); ax.text(mx + 5.25, mz + 2.1, "pilot 1.8", ha="center", fontsize=6)
    ax.set_xlim(*xlim); ax.set_ylim(min(FZ.values()) - 4, top + 4); ax.set_aspect("equal")
    ax.set_xlabel(along_label + " (m)", fontsize=8); ax.set_ylabel("height z (m)", fontsize=8)
    ax.grid(True, lw=0.3, alpha=0.5); ax.tick_params(labelsize=7)

allb = unary_union([unary_union(polys(decks[dk][0]["outline"])) for dk in ORDER]).bounds
section(a1, LineString([(0, allb[1] - 2), (0, allb[3] + 2)]), "along the ship, stern (left) to nose (right)", (allb[1] - 4, allb[3] + 4))
a1.set_title("%s - SIDE VIEW (long section on the centre line). Floors 4 m apart; mech rooms 2 decks tall; reactor hall runs up through every deck" %
             SID.replace("_", " ").upper(), fontsize=10)
section(a2, LineString([(allb[0] - 2, CUT_Y), (allb[2] + 2, CUT_Y)]), "across the ship, port (left) to starboard (right)", (allb[0] - 4, allb[2] + 4))
a2.set_title("CROSS SECTION through the mech bay (y = %.1f m): bay two decks tall, wing mech roads, ramp down to the belly" % CUT_Y, fontsize=10)
fig.tight_layout()
fig.savefig(os.path.join(OUT, "side_views.png"), facecolor="white")
print("ok")
