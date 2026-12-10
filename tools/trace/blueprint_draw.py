#!/usr/bin/env python3
"""Dimensioned engineering drawing of each traced deck (owner's "Homelancer Blueprint Rules", Dec 10 2026):
the sheet underneath, rooms / walkways / lifts in Grok's key colours at 50 % so the sheet reads through, solid walls
with the doors CUT out of them at the locked sizes (pilot 1.0 x 2.1 m, mech 4.8 x 7.2 m, colour coded), room numbers
from Grok's key, sizes in metres, walkway widths, overall length and beam, scale bar, nose arrow, and a scale figure
(6 x 3.6 m mech and 1.8 m pilot in their door openings). Anything that crosses into something else is marked RED.
usage: python3 -I blueprint_draw.py <ship id>  -> eng/blender/plan_<deck>.png"""
import json, os, sys, glob, math
import numpy as np, cv2
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MPoly, Rectangle, FancyArrowPatch
from shapely.geometry import Polygon, Point, LineString, box, MultiPolygon
from shapely.ops import unary_union, nearest_points
from shapely import affinity

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]
V2 = "--v2" in sys.argv                                  # draw the roads version (blender_roads.py)
ONLY = [a for a in sys.argv[2:] if not a.startswith("--")]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
B = CFG.get("blender", {})
WALL_T = 0.3
DOOR = {"pilot": (1.0, 2.1), "mech": (4.8, 7.2)}      # LOCKED (owner OK, 10 Dec 2026)
C = {"proom": "#b0de8e", "mroom": "#1e7a3e", "pway": "#96c4f0", "mway": "#1a4496", "lift": "#f5cc3c", "stair": "#fce896",
     "pdoor": "#3d8fe0", "mdoor": "#0d2b6e", "wall": "#1b1f24", "red": "#e01010", "fix": "#d000d0"}
ALPHA = 0.5
sheet = cv2.cvtColor(cv2.imread(os.path.join(HERE, CFG["sheet"])), cv2.COLOR_BGR2RGB)

def polys(lst):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if not g.is_empty: out.append(g)
        except Exception: pass
    return out
def parts(g): return list(g.geoms) if hasattr(g, "geoms") else ([g] if not g.is_empty else [])
def draw_poly(ax, g, fc, ec="none", alpha=ALPHA, lw=0, z=2, hatch=None):
    for p in parts(g):
        if p.geom_type != "Polygon": continue
        ax.add_patch(MPoly(np.array(p.exterior.coords), closed=True, fc=fc, ec=ec, alpha=alpha, lw=lw, zorder=z, hatch=hatch))
        for h in p.interiors:
            ax.add_patch(MPoly(np.array(h.coords), closed=True, fc="white", ec="none", alpha=0.0, zorder=z))
def fill_poly(ax, g, color, alpha, z):
    """solid fill honouring holes (via a path)"""
    from matplotlib.path import Path
    from matplotlib.patches import PathPatch
    for p in parts(g):
        if p.geom_type != "Polygon" or p.area < 1e-4: continue
        verts, codes = [], []
        for ring in [p.exterior] + list(p.interiors):
            cs = list(ring.coords)
            verts += cs; codes += [Path.MOVETO] + [Path.LINETO] * (len(cs) - 2) + [Path.CLOSEPOLY]
        ax.add_patch(PathPatch(Path(verts, codes), fc=color, ec="none", alpha=alpha, zorder=z))
def dim(ax, a, b, txt, off, z=9, col="#111"):
    """dimension line a-b offset sideways by off (m), arrows both ends, number in the middle"""
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d)
    if L < 1e-6: return
    n = np.array([-d[1], d[0]]) / L
    pa, pb = a + n * off, b + n * off
    for p, q in ((a, pa), (b, pb)): ax.plot([p[0], q[0] + n[0] * 0.4 * np.sign(off)], [p[1], q[1] + n[1] * 0.4 * np.sign(off)], color=col, lw=0.5, zorder=z)
    ax.add_patch(FancyArrowPatch(pa, pb, arrowstyle="<|-|>", mutation_scale=7, color=col, lw=0.7, zorder=z))
    ang = math.degrees(math.atan2(d[1], d[0]))
    if ang > 90: ang -= 180
    if ang < -90: ang += 180
    m = (pa + pb) / 2
    ax.text(m[0], m[1], txt, rotation=ang, ha="center", va="center", fontsize=6.5, color=col, zorder=z + 1,
            bbox=dict(fc="white", ec="none", pad=0.6, alpha=0.9))
def tangent_at(ring, pt):
    s = ring.project(pt); L = ring.length
    a = ring.interpolate((s - 0.6) % L); b = ring.interpolate((s + 0.6) % L)
    v = np.array([b.x - a.x, b.y - a.y]); n = np.linalg.norm(v)
    return v / n if n > 1e-6 else np.array([1.0, 0.0])
def door_rect(pt, t, w, thick):
    n = np.array([-t[1], t[0]])
    c = np.array([pt.x, pt.y])
    pts = [c + t * w / 2 + n * thick, c - t * w / 2 + n * thick, c - t * w / 2 - n * thick, c + t * w / 2 - n * thick]
    return Polygon(pts)
def _mirror(half):
    """a right-half outline (x >= 0, from top centre round to bottom centre) mirrored into a whole closed outline"""
    return [(x, y) for x, y in half] + [(-x, y) for x, y in reversed(half)]
# an original mech, front view: 6.0 m tall, 3.6 m wide at the shoulders (Titanfall scale, our own design)
MECH_HALF = [(0.00, 6.00), (0.22, 5.98), (0.34, 5.80), (0.36, 5.52), (0.30, 5.40),                    # head + visor hood
             (0.62, 5.36), (1.05, 5.30), (1.42, 5.42), (1.74, 5.30), (1.80, 5.02), (1.72, 4.62),     # shoulder pauldron
             (1.56, 4.50), (1.62, 4.10), (1.70, 3.30), (1.78, 3.05), (1.72, 2.62), (1.50, 2.55),     # arm + forearm guard
             (1.40, 2.92), (1.30, 3.62), (1.18, 4.12), (1.02, 4.22),                                 # inner arm
             (0.98, 3.70), (0.80, 3.32), (0.70, 3.18),                                               # waist taper
             (0.86, 3.05), (0.92, 2.70),                                                             # hip armour
             (0.98, 2.30), (1.06, 1.86), (1.00, 1.62), (0.92, 1.20), (0.98, 0.42),                   # thigh, knee, shin
             (1.14, 0.20), (1.16, 0.00), (0.40, 0.00), (0.42, 0.22), (0.50, 0.42),                   # foot
             (0.46, 1.20), (0.40, 1.62), (0.34, 1.86), (0.28, 2.30), (0.18, 2.52), (0.00, 2.56)]     # inner leg, crotch
PILOT_HALF = [(0.00, 1.80), (0.07, 1.79), (0.11, 1.72), (0.11, 1.62), (0.07, 1.54), (0.06, 1.50),    # head
              (0.19, 1.46), (0.23, 1.40), (0.25, 1.10), (0.24, 0.86), (0.20, 0.84),                    # shoulder, arm
              (0.19, 1.10), (0.17, 1.24), (0.16, 1.00), (0.17, 0.86),                                  # side, hip
              (0.15, 0.48), (0.14, 0.06), (0.17, 0.00), (0.03, 0.00), (0.04, 0.48), (0.02, 0.84), (0.00, 0.86)]
def mech_figure(ax, x, y, col="#0d2b6e"):
    pts = [(x + px, y + py) for px, py in _mirror(MECH_HALF)]
    ax.add_patch(MPoly(np.array(pts), closed=True, fc=col, ec="#000", lw=0.4, alpha=0.9, zorder=12, joinstyle="round"))
    ax.add_patch(Rectangle((x - 0.24, y + 5.56), 0.48, 0.1, fc="#7fd0ff", ec="none", zorder=13))        # visor
    ax.add_patch(Rectangle((x - 0.5, y + 4.2), 1.0, 0.55, fc="#24447e", ec="none", zorder=13))          # chest plate
def pilot_figure(ax, x, y, col="#3d8fe0"):
    pts = [(x + px, y + py) for px, py in _mirror(PILOT_HALF)]
    ax.add_patch(MPoly(np.array(pts), closed=True, fc=col, ec="#000", lw=0.3, zorder=12, joinstyle="round"))

def way_width(g):
    """typical clear width of a walkway piece (m): 2 x the median inner distance along its middle"""
    if g.area < 1: return 0
    xs = []
    minx, miny, maxx, maxy = g.bounds
    for _ in range(400):
        p = Point(np.random.uniform(minx, maxx), np.random.uniform(miny, maxy))
        if g.contains(p): xs.append(g.exterior.distance(p) if g.geom_type == "Polygon" else g.boundary.distance(p))
    if not xs: return 0
    xs = np.array(xs); return 2 * float(np.percentile(xs, 90))

def draw(dk, d, issues):
    c = d["crop"]; ppm = d["px_per_m"]
    pan = sheet[c["y0"]:c["y0"] + c["h"]]
    rot = cv2.rotate(pan, cv2.ROTATE_90_COUNTERCLOCKWISE)
    H, W = pan.shape[:2]
    ext = [(-c["cy_px"]) / ppm, (H - c["cy_px"]) / ppm, (W - 1 - c["x0_px"]) / ppm - W / ppm + 1 / ppm, (W - 1 - c["x0_px"]) / ppm]
    ext = [(0 - c["cy_px"]) / ppm, (H - c["cy_px"]) / ppm, (-c["x0_px"]) / ppm, (W - c["x0_px"]) / ppm]
    rooms = [(r, unary_union(polys(r["poly"]))) for r in d["rooms"]]
    def solid(lst): return [q for g in polys(lst) for q in parts(g) if q.area >= 3.0 and not q.buffer(-0.4).is_empty]   # (slivers dropped)
    pw = unary_union(solid(d["ways"]["pilot"]) + polys(d.get("added_ways", [])))
    mw = unary_union(solid(d["ways"]["mech"]))
    outline = unary_union(polys(d["outline"]))
    # (a hatch or landing poking a little past the drawn hull band: the outer wall steps out round it)
    allf0 = unary_union([g for g in [unary_union(polys(r["poly"])) for r in d["rooms"]]] + polys(d["ways"]["pilot"]) + polys(d["ways"]["mech"]) + polys(d.get("added_ways", [])))
    poke = allf0.difference(outline.buffer(0.4))
    if 0 < poke.area <= 9.0: outline = unary_union([outline, poke.buffer(0.5, join_style=2)])
    lifts = [(l, box(*l["min"], *l["max"])) for l in d["lifts"]]
    stairs = [box(*s["min"], *s["max"]) for s in d["stairs"]]
    allfloor = unary_union([g for _, g in rooms] + [pw, mw] + [g for _, g in lifts] + stairs)
    bx = allfloor.bounds
    _k = max(5.0, (bx[2] - bx[0] + 34) / 26.0)     # (big ships: the drawing stays about 26 in wide)
    fig_w = (bx[2] - bx[0] + 34) / _k; fig_h = (bx[3] - bx[1] + 30) / _k
    fig, ax = plt.subplots(figsize=(fig_w, fig_h), dpi=110)
    ax.set_xlim(bx[0] - 16, bx[2] + 18); ax.set_ylim(bx[1] - 22, bx[3] + 8); ax.set_aspect("equal"); ax.axis("off")
    ax.imshow(rot, extent=ext, zorder=0, alpha=0.16)
    # fills (50 %)
    fill_poly(ax, pw, C["pway"], ALPHA, 2); fill_poly(ax, mw, C["mway"], ALPHA, 2)
    for r, g in rooms: fill_poly(ax, g, C["mroom"] if r["kind"] == "mech" else C["proom"], ALPHA, 3)
    for l, g in lifts: fill_poly(ax, g, C["lift"], 0.7, 4)
    for g in stairs: fill_poly(ax, g, C["stair"], 0.7, 4)
    if d.get("added_ways"): fill_poly(ax, unary_union(polys(d["added_ways"])), C["fix"], 0.35, 1.5)
    if d.get("void"):
        vg = unary_union(polys(d["void"])); fill_poly(ax, vg, "#b9a3d6", 0.35, 1.6)
        for q in parts(vg):
            if q.area > 20: ax.text(q.representative_point().x, q.representative_point().y, "OPEN TO DECK BELOW\n(no floor)", ha="center", va="center", fontsize=5, color="#4a2a7a", zorder=10)
    # halls (v2): the mech aisle down the middle and the parking bays either side; ramps
    for h in d.get("halls", []):
        if not h.get("aisle"): continue
        ln = LineString(h["aisle"]); band = ln.buffer(4.2, cap_style=2)
        fill_poly(ax, band, C["mway"], 0.35, 3.5)
        n = int(h.get("stalls", 0))
        if n:
            (x0, y0), (x1, y1) = h["aisle"][0], h["aisle"][-1]
            L = math.hypot(x1 - x0, y1 - y0); ux, uy = (x1 - x0) / L, (y1 - y0) / L; nx_, ny_ = -uy, ux
            step = L / n
            for side in (1, -1):
                for k in range(n + 1):
                    bx_, by_ = x0 + ux * k * step + nx_ * side * 4.2, y0 + uy * k * step + ny_ * side * 4.2
                    ax.plot([bx_, bx_ + nx_ * side * 3.8], [by_, by_ + ny_ * side * 3.8], color="#e8f0ff", lw=0.8, zorder=5)
                hallg = unary_union([g for r_, g in rooms if r_["name"] == h["name"]] or [Polygon()])
                for k in range(n):
                    cx_, cy_ = x0 + ux * (k + 0.5) * step + nx_ * side * 6.1, y0 + uy * (k + 0.5) * step + ny_ * side * 6.1
                    if not hallg.contains(box(cx_ - 1.8, cy_ - 1.2, cx_ + 1.8, cy_ + 1.2)): continue   # (bay cut by the hull: no space)
                    mech_top = Rectangle((cx_ - 1.8, cy_ - 1.2), 3.6, 2.4, fc="#0d2b6e", ec="none", alpha=0.55, zorder=5)
                    ax.add_patch(mech_top)
            ax.text((x0 + x1) / 2, (y0 + y1) / 2 + 2.6, "%s: %d PARKING BAYS (5.0 m each), 8.4 m MECH AISLE" % (h["name"].upper(), 2 * n),
                    ha="center", fontsize=5.5, color="white", fontweight="bold", zorder=11)
    for rp in d.get("ramps", []):
        ln = LineString([rp["from"], rp["to"]])
        fill_poly(ax, ln.buffer(rp.get("width", 8.4) / 2, cap_style=2), "#ff9d2e", 0.35, 4.6)
        ax.add_patch(FancyArrowPatch(rp["from"], rp["to"], arrowstyle="-|>", mutation_scale=16, color="#b35a00", lw=2, zorder=11))
        mx_, my_ = (rp["from"][0] + rp["to"][0]) / 2, (rp["from"][1] + rp["to"][1]) / 2
        ax.text(mx_, my_ - 1.6, "%s: %.0f m long, down %.0f m (1:%.0f)" % (rp["name"].upper(), ln.length, rp.get("drop_m", 4), ln.length / max(rp.get("drop_m", 4), 0.1)),
                ha="center", fontsize=5.5, color="#7a3d00", fontweight="bold", zorder=11)
    # walls: every room's boundary and the deck's outer wall as solid bands; doors cut out of them
    walls = unary_union([g.boundary.buffer(WALL_T / 2, cap_style=2, join_style=2) for _, g in rooms] +
                        [outline.boundary.buffer(WALL_T / 2, join_style=1)])
    W_all = unary_union([pw, mw])
    door_pts = [Point(x, y) for x, y in d["door_marks"]] + [Point(x, y) for x, y in d.get("added_doors", [])] + \
               [Point(*rd["at"]) for rd in d.get("room_doors", [])]
    cuts = []; ndoor = {"pilot": 0, "mech": 0}
    for dp in door_pts:
        best = None
        for r, g in rooms:
            dd = g.boundary.distance(dp)
            if dd <= 1.3 and (best is None or dd < best[0]): best = (dd, r, g)
        if best is None: continue
        _, r, g = best
        ring = g.exterior if g.geom_type == "Polygon" else max(g.geoms, key=lambda q: q.area).exterior
        at = ring.interpolate(ring.project(dp))
        kind = "mech" if (r["kind"] == "mech" or (not mw.is_empty and mw.distance(dp) < 1.5)) else "pilot"
        t = tangent_at(ring, at)
        both_mech = sum(1 for r2, g2 in rooms if r2["kind"] == "mech" and g2.distance(dp) <= 1.3) >= 2
        if both_mech: kind = "mech"
        cut = door_rect(at, t, DOOR[kind][0], WALL_T * 3 if sum(1 for _, g2 in rooms if g2.distance(dp) <= 1.3) >= 2 else WALL_T)
        cuts.append((kind, cut, at, t)); ndoor[kind] += 1
    if cuts: walls = walls.difference(unary_union([cu.buffer(0.01) for _, cu, _, _ in cuts]))
    fill_poly(ax, walls, C["wall"], 0.9, 6)
    for kind, cu, at, t in cuts:
        fill_poly(ax, cu, C["mdoor" if kind == "mech" else "pdoor"], 0.9, 7)
        # frame: two jamb ticks
        n = np.array([-t[1], t[0]])
        for sgn in (-1, 1):
            e = np.array([at.x, at.y]) + t * sgn * (DOOR[kind][0] / 2 + 0.08)
            ax.plot([e[0] - n[0] * 0.35, e[0] + n[0] * 0.35], [e[1] - n[1] * 0.35, e[1] + n[1] * 0.35], color="#000", lw=1.0, zorder=8)
    # red: anything that crosses into something else
    reds = []
    gs = [g for _, g in rooms]
    for i in range(len(gs)):
        for j in range(i + 1, len(gs)):
            x = gs[i].intersection(gs[j])
            if x.area > 0.2: reds.append(x); issues.append("%s: %s overlaps %s (%.1f m2)" % (dk, rooms[i][0]["name"], rooms[j][0]["name"], x.area))
        x = gs[i].intersection(W_all)
        if x.area > 0.6: reds.append(x); issues.append("%s: %s overlaps a walkway (%.1f m2)" % (dk, rooms[i][0]["name"], x.area))
    out_ = allfloor.difference(outline.buffer(0.4))
    if out_.area > 9.0: reds.append(out_); issues.append("%s: %.1f m2 of floor outside the outer wall" % (dk, out_.area))
    for rg in reds: fill_poly(ax, rg, C["red"], 0.85, 9)
    # labels: key number, name, size
    for r, g in rooms:
        if g.area < 1: continue
        mrr = g.minimum_rotated_rectangle
        xs, ys = mrr.exterior.coords.xy
        e1 = math.hypot(xs[1] - xs[0], ys[1] - ys[0]); e2 = math.hypot(xs[2] - xs[1], ys[2] - ys[1])
        p = g.representative_point()
        no = ("%s " % r["key_no"]) if r.get("key_no") else ""
        if r["name"].startswith("Room ") and "," in r["name"]: r = dict(r, name="(unlabelled)")
        ax.text(p.x, p.y, "%s%s\n%.1f x %.1f m" % (no, r["name"].upper(), min(e1, e2), max(e1, e2)), ha="center", va="center",
                fontsize=4.6, color="#0a2a10", zorder=10, linespacing=1.0)
    for g in parts(pw) + parts(mw):
        if g.area < 6: continue
        wv = way_width(g)
        p = g.representative_point()
        ax.text(p.x, p.y, "%.1f m" % wv, fontsize=4.6, ha="center", va="center", color="#0b2c55", zorder=10,
                bbox=dict(fc="white", ec="#0b2c55", lw=0.3, pad=0.4, alpha=0.8))
    for l, g in lifts:
        ax.text(g.centroid.x, g.centroid.y, "%s\n%.1f x %.1f" % (l["name"].upper(), g.bounds[2] - g.bounds[0], g.bounds[3] - g.bounds[1]),
                ha="center", va="center", fontsize=4.6, fontweight="bold", zorder=10)
    for k, g in enumerate(stairs):
        ax.text(g.centroid.x, g.centroid.y, "STAIR", ha="center", va="center", fontsize=4.2, zorder=10, rotation=90)
    # overall dimensions
    dim(ax, (bx[0], bx[1]), (bx[0], bx[3]), "%.1f m" % (bx[3] - bx[1]), 6)
    dim(ax, (bx[0], bx[1]), (bx[2], bx[1]), "%.1f m" % (bx[2] - bx[0]), -5)
    # nose arrow + scale bar
    ax.add_patch(FancyArrowPatch((bx[2] + 9, bx[3] - 14), (bx[2] + 9, bx[3] - 2), arrowstyle="-|>", mutation_scale=14, color="#111", zorder=10))
    ax.text(bx[2] + 9, bx[3] - 16, "NOSE", ha="center", fontsize=7, fontweight="bold")
    sx, sy = bx[0], bx[1] - 13
    for k in range(5):
        ax.add_patch(Rectangle((sx + k * 5, sy), 5, 0.8, fc="#111" if k % 2 == 0 else "white", ec="#111", lw=0.5, zorder=10))
        ax.text(sx + k * 5, sy - 1.6, "%d" % (k * 5), ha="center", fontsize=5.5)
    ax.text(sx + 25, sy - 1.6, "25 m", ha="center", fontsize=5.5)
    # scale figure: the door openings with a mech and a pilot standing in them (front view, same scale)
    fx, fy = sx + 34, sy - 3
    ax.add_patch(Rectangle((fx, fy), DOOR["mech"][0], DOOR["mech"][1], fc="none", ec=C["mdoor"], lw=1.0, zorder=11))
    mech_figure(ax, fx + DOOR["mech"][0] / 2, fy)
    dim(ax, (fx, fy + DOOR["mech"][1]), (fx + DOOR["mech"][0], fy + DOOR["mech"][1]), "4.8", 0.9)
    dim(ax, (fx + DOOR["mech"][0], fy), (fx + DOOR["mech"][0], fy + DOOR["mech"][1]), "7.2", -0.9)
    ax.text(fx + 2.4, fy - 1.3, "MECH DOOR 4.8 x 7.2 m\nmech 6.0 x 3.6 m", ha="center", va="top", fontsize=5)
    px_ = fx + 10
    ax.add_patch(Rectangle((px_, fy), DOOR["pilot"][0], DOOR["pilot"][1], fc="none", ec=C["pdoor"], lw=1.0, zorder=11))
    pilot_figure(ax, px_ + 0.5, fy)
    ax.text(px_ + 0.5, fy - 1.3, "PILOT DOOR 1.0 x 2.1 m\npilot 1.8 m", ha="center", va="top", fontsize=5)
    # title + legend
    fz = d.get("floor_z")
    ax.text(bx[0] - 14, bx[3] + 6, "%s  -  %s DECK   floor z = %s m   |   doors: %d pilot, %d mech   |   all sizes in metres" %
            (SID.replace("_", " ").upper(), d["name"].upper(), "%.1f" % fz if fz is not None else "?", ndoor["pilot"], ndoor["mech"]),
            fontsize=8, fontweight="bold", va="top")
    leg = [("pilot room", C["proom"]), ("mech room", C["mroom"]), ("pilot walkway", C["pway"]), ("mech walkway", C["mway"]),
           ("lift", C["lift"]), ("stair", C["stair"]), ("pilot door", C["pdoor"]), ("mech door", C["mdoor"]),
           ("added by trace (gap fix)", C["fix"]), ("open void (no floor)", "#b9a3d6"), ("CROSSES / OVERLAPS", C["red"])]
    for k, (t, col) in enumerate(leg):
        lx, ly = bx[2] + 3, bx[1] + 2 + k * 2.2
        ax.add_patch(Rectangle((lx, ly), 1.6, 1.4, fc=col, ec="#333", lw=0.3, alpha=0.8, zorder=10))
        ax.text(lx + 2.2, ly + 0.7, t, fontsize=5, va="center")
    path = os.path.join(OUT, ("plan_v2_%s.png" if V2 else "plan_%s.png") % dk)
    fig.savefig(path, dpi=110, bbox_inches="tight", facecolor="white"); plt.close(fig)
    return path, ndoor

issues = []
order = B.get("order") or list(CFG["panels"].keys())
for dk in (ONLY or order):
    d = json.load(open(os.path.join(OUT, ("v2_%s.json" if V2 else "trace_%s.json") % dk)))
    p, nd = draw(dk, d, issues)
    print(p, nd)
json.dump(issues, open(os.path.join(OUT, "plan_issues.json"), "w"), indent=1)
print("issues:", len(issues)); print("\n".join(issues[:40]))
