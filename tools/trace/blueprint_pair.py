#!/usr/bin/env python3
"""Top view and side view SIDE BY SIDE at one scale (owner, Dec 10 2026: "can you do them both side by side?").
Left: one deck's top view, nose up. Right: the long section on the centre line turned the same way (nose up), so
every room / road lines up across both views; heights run left to right. Mech ramps, the two-deck mech bay and the
tall reactor hall show in the side view.
usage: python3 -I blueprint_pair.py <ship id> <deck>   -> eng/blender/pair_<deck>.png"""
import json, os, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon as MPoly, FancyArrowPatch
from shapely.geometry import Polygon, LineString, box
from shapely.ops import unary_union

TR = os.path.dirname(os.path.abspath(__file__)); SID, DK = sys.argv[1], sys.argv[2]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json"))); B = CFG["blender"]; FZ = B["floor_z"]; ORDER = B["order"]
SLAB = 0.6
C = {"pilot": "#b0de8e", "mech": "#1e7a3e", "pway": "#96c4f0", "mway": "#1a4496", "ramp": "#ff9d2e", "lift": "#f5cc3c", "void": "#d9c8ee"}

def design_scale(dk):
    p = os.path.join(HERE, "design", dk + ".json")
    return float(json.load(open(p)).get("scale", 1.0)) if os.path.exists(p) else 1.0
SHIP_SC = max(design_scale(k) for k in ORDER)
def load(dk):
    """the deck at the ship's current scale (old traces / 1x plans scaled up)"""
    p2 = os.path.join(OUT, "v2_%s.json" % dk)
    if os.path.exists(p2) and design_scale(dk) == SHIP_SC: return json.load(open(p2))
    d = json.load(open(os.path.join(OUT, "trace_%s.json" % dk))); k = SHIP_SC
    if k != 1.0:
        sc = lambda P: {"outer": [[x * k, y * k] for x, y in P["outer"]], "holes": [[[x * k, y * k] for x, y in h] for h in P["holes"]]}
        d["outline"] = [sc(P) for P in d["outline"]]; d["void"] = [sc(P) for P in d.get("void", [])]
        for r in d["rooms"]: r["poly"] = [sc(P) for P in r["poly"]]
        d["ways"] = {kk: [sc(P) for P in v] for kk, v in d["ways"].items()}
        for l in d["lifts"]:
            cx, cy = (l["min"][0] + l["max"][0]) / 2, (l["min"][1] + l["max"][1]) / 2; hx, hy = (l["max"][0] - l["min"][0]) / 2, (l["max"][1] - l["min"][1]) / 2
            l["min"] = [cx * k - hx, cy * k - hy]; l["max"] = [cx * k + hx, cy * k + hy]
    return d
def polys(lst):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if not g.is_empty: out += list(g.geoms) if hasattr(g, "geoms") else [g]
        except Exception: pass
    return out
def fill(ax, g, col, a, z, ec="none", lw=0):
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        if q.geom_type == "Polygon" and not q.is_empty:
            ax.add_patch(MPoly(np.array(q.exterior.coords), closed=True, fc=col, ec=ec, lw=lw, alpha=a, zorder=z))
def spans_y(g, x=0.0):
    """stretches of a plan shape along the centre line x = const -> (y0, y1)"""
    ln = LineString([(x, -1e3), (x, 1e3)]); s = g.intersection(ln); out = []
    for q in (s.geoms if hasattr(s, "geoms") else [s]):
        if q.geom_type == "LineString" and q.length > 0.2:
            ys = [c[1] for c in q.coords]; out.append((min(ys), max(ys)))
    return out

decks = {dk: load(dk) for dk in ORDER}
d = decks[DK]
allg = unary_union([unary_union(polys(decks[k]["outline"])) for k in ORDER])
x0, y0, x1, y1 = allg.bounds
zmin, zmax = min(FZ.values()) - 2, max(FZ.values()) + 6
wT, wS = (x1 - x0 + 8), (zmax + 4 - zmin)
fig, (aT, aS) = plt.subplots(1, 2, figsize=(0.2 * (wT + wS) + 2, 0.2 * (y1 - y0 + 8) + 2), dpi=110,
                             gridspec_kw={"width_ratios": [wT, wS], "wspace": 0.06})
# ---- top view
fill(aT, unary_union(polys(d["outline"])), "#eef1f5", 1, 0, ec="#333", lw=1.5)
fill(aT, unary_union(polys(d.get("void", [])) or [Polygon()]), C["void"], 0.6, 1)
fill(aT, unary_union(polys(d["ways"].get("pilot", [])) or [Polygon()]), C["pway"], 0.8, 2)
fill(aT, unary_union(polys(d["ways"].get("mech", [])) or [Polygon()]), C["mway"], 0.6, 2)
for r in d["rooms"]:
    g = unary_union(polys(r["poly"]))
    fill(aT, g, C["mech"] if r["kind"] == "mech" else C["pilot"], 0.5, 3, ec="#1b2b1b", lw=1.0)
    p = g.representative_point()
    aT.text(p.x, p.y, r["name"], ha="center", va="center", fontsize=5.5, color="white" if r["kind"] == "mech" else "#123", zorder=6)
for l in d["lifts"]:
    aT.add_patch(Rectangle(l["min"], l["max"][0] - l["min"][0], l["max"][1] - l["min"][1], fc=C["lift"], ec="#333", lw=0.5, zorder=5))
for h in d.get("halls", []):
    if h.get("aisle"): fill(aT, LineString(h["aisle"]).buffer(4.2, cap_style=2), C["mway"], 0.35, 3.5)
for rp in d.get("ramps", []):
    fill(aT, LineString([rp["from"], rp["to"]]).buffer(rp.get("width", 8.4) / 2, cap_style=2), C["ramp"], 0.5, 4)
    aT.add_patch(FancyArrowPatch(rp["from"], rp["to"], arrowstyle="-|>", mutation_scale=14, color="#b35a00", lw=1.6, zorder=7))
aT.axvline(0, color="#c00", lw=0.8, ls="--", zorder=8); aT.text(0.5, y1 + 1, "side view cut", color="#c00", fontsize=7)
aT.set_xlim(x0 - 4, x1 + 4); aT.set_ylim(y0 - 4, y1 + 4); aT.set_aspect("equal")
aT.set_title("TOP VIEW - %s deck (z %.0f m), nose up" % (d.get("name", DK).upper(), FZ[DK]), fontsize=10)
aT.set_xlabel("across (m)", fontsize=8); aT.set_ylabel("along the ship, stern to nose (m)", fontsize=8)
aT.grid(True, lw=0.3, alpha=0.4); aT.tick_params(labelsize=7)
# ---- side view, turned nose up: x = height, y = along
hull_pts = []
for dk in ORDER:
    dd = decks[dk]; z = FZ[dk]
    tall = {h["name"] for h in dd.get("halls", [])}
    for a, b in spans_y(unary_union(polys(dd["outline"]))):
        aS.add_patch(Rectangle((z - SLAB, a), SLAB, b - a, fc="#444" if dk != DK else "#c00", ec="none", zorder=3))
        hull_pts += [(z - SLAB - 0.5, a), (z - SLAB - 0.5, b), (z + 4, a), (z + 4, b)]
    for r in dd["rooms"]:
        g = unary_union(polys(r["poly"]))
        hgt = 8.0 - SLAB if (r["kind"] == "mech" or r["name"] in tall) else 4.0 - SLAB
        if r["name"] == "Reactor Hall": hgt = max(FZ.values()) + 4 - z - SLAB
        for a, b in spans_y(g):
            aS.add_patch(Rectangle((z, a), hgt, b - a, fc=C["mech" if hgt > 4 else "pilot"], ec="#2a5a2a", lw=0.5, alpha=0.6, zorder=4))
            if b - a > 4: aS.text(z + min(hgt, 3.4) / 2, (a + b) / 2, r["name"], rotation=90, ha="center", va="center", fontsize=5, zorder=6,
                                  color="white" if hgt > 4 else "#123")
    for kind in ("pilot", "mech"):
        g = unary_union(polys(dd["ways"].get(kind, [])) or [Polygon()])
        for a, b in spans_y(g):
            aS.add_patch(Rectangle((z, a), 4.0 - SLAB, b - a, fc=C["pway" if kind == "pilot" else "mway"], alpha=0.35, zorder=3.5))
    for g in polys(dd.get("void", [])):
        for a, b in spans_y(g):
            aS.add_patch(Rectangle((z - SLAB, a), SLAB + 0.05, b - a, fc="white", ec="#8a6fb0", hatch="///", lw=0.4, zorder=3.6))
    aS.text(z + 2, y1 + 2.5, "%s\nz %.0f" % (dd.get("name", dk), z), ha="center", fontsize=6, rotation=90, va="bottom")
if hull_pts:
    from scipy.spatial import ConvexHull
    P = np.array(hull_pts); hu = ConvexHull(P)
    aS.add_patch(MPoly(P[hu.vertices], closed=True, fc="#d5dbe3", ec="#6b7a8c", lw=1.2, alpha=0.5, zorder=0))
aS.add_patch(Rectangle((FZ["main"], y0 + 1), 6.0, 3.6, fc="#0d2b6e", alpha=0.85, zorder=9)); aS.text(FZ["main"] + 3, y0 + 5.4, "mech 6 m", ha="center", fontsize=6)
aS.set_xlim(zmin, zmax + 4); aS.set_ylim(y0 - 4, y1 + 4); aS.set_aspect("equal")
for yy in np.arange(np.ceil((y0 - 4) / 10) * 10, y1 + 4, 10):       # (guide lines: the same spot along the ship in both views)
    aT.axhline(yy, color="#999", lw=0.3, ls=":"); aS.axhline(yy, color="#999", lw=0.3, ls=":")
aS.set_title("SIDE VIEW on the centre line, turned nose up\n(height runs left to right; deck %s in red)" % d.get("name", DK), fontsize=10)
aS.set_xlabel("height z (m)", fontsize=8); aS.grid(True, lw=0.3, alpha=0.4); aS.tick_params(labelsize=7)
fig.savefig(os.path.join(OUT, "pair_%s.png" % DK), facecolor="white", bbox_inches="tight")
print("ok")
