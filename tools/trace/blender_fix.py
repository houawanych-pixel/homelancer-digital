#!/usr/bin/env python3
"""Joins what Grok left unjoined in a blender_trace.py trace, and lists each fix (owner, Dec 10: "Where Grok left
walkway gaps (by hatches/stairs) or rooms with no walkway ... join them and list each fix"):
  1. the sheet.json "extra_ways" bridges (sheet px, already worked out for the game decks) become walkway strips;
  2. walkway pieces still apart: the nearest two pieces get a straight connector strip (pilot walkway width);
  3. a room with no door onto a walkway gets one, on its edge nearest a walkway (plus a short connector if the
     walkway is not right there).
Writes the fixes into trace_<deck>.json ("added_ways", "added_doors", "fixes"); run it once after blender_trace.py.
usage: python3 -I blender_fix.py <ship id>"""
import json, os, sys, glob
from shapely.geometry import Polygon, Point, box, LineString, mapping
from shapely.ops import unary_union, nearest_points

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
WAY_W = float(CFG.get("blender", {}).get("way_w_m", 2.4))     # pilot walkway width for connectors
REACH = 1.2

def polys(lst):
    out = []
    for P in lst:
        try: out.append(Polygon(P["outer"], P["holes"]).buffer(0))
        except Exception: pass
    return out
def ring(p):
    p = p.buffer(0)
    if p.geom_type == "MultiPolygon": p = max(p.geoms, key=lambda g: g.area)
    return {"outer": [[round(x, 3), round(y, 3)] for x, y in p.exterior.coords[:-1]], "holes": []}
def strip(a, b, w): return LineString([a, b]).buffer(w / 2, cap_style=2)

for f in sorted(glob.glob(os.path.join(OUT, "trace_*.json"))):
    if "report" in f: continue
    d = json.load(open(f)); dk = d["deck"]
    c = d["crop"]; ppm = d["px_per_m"]
    def to_m(x, y): return ((y - c["cy_px"]) / ppm, (x - c["x0_px"]) / ppm)
    fixes, added, adoors = [], [], []
    ways = polys(d["ways"]["pilot"]) + polys(d["ways"]["mech"])
    # 1. the known bridges
    for (x0, y0, x1, y1) in CFG.get("extra_ways", {}).get(dk, []):
        (ax, ay), (bx, by) = to_m(x0, y0), to_m(x1, y1)
        b = box(min(ax, bx), min(ay, by), max(ax, bx), max(ay, by)); added.append(b)
        fixes.append("walkway gap bridged at (%.1f, %.1f) m" % (b.centroid.x, b.centroid.y))
    links = [box(*l["min"], *l["max"]) for l in d["lifts"]] + [box(*s["min"], *s["max"]) for s in d["stairs"]]
    # 2. pieces still apart
    for _ in range(12):
        net = unary_union([g.buffer(0.3) for g in ways + added] + [g.buffer(0.5) for g in links])
        parts = sorted(getattr(net, "geoms", [net]), key=lambda g: -g.area)
        if len(parts) <= 1: break
        main = parts[0]; best = None
        for p in parts[1:]:
            a, b = nearest_points(p, main); dd = a.distance(b)
            if best is None or dd < best[0]: best = (dd, a, b, p)
        dd, a, b, p = best
        if dd > 25: fixes.append("! a walkway piece at (%.1f, %.1f) is %.0f m from the rest: left for the owner" % (p.centroid.x, p.centroid.y, dd)); break
        added.append(strip((a.x, a.y), (b.x, b.y), WAY_W))
        fixes.append("walkway piece at (%.1f, %.1f) joined to the main walkway (%.1f m connector)" % (p.centroid.x, p.centroid.y, dd))
    W = unary_union(ways + added)
    doors = [Point(x, y) for x, y in d["door_marks"]]
    # 3. rooms with no door
    for room in d["rooms"]:
        R = unary_union(polys(room["poly"]))
        if R.is_empty: continue
        if any(dp.distance(R) <= REACH and dp.distance(W) <= REACH for dp in doors): continue
        a, b = nearest_points(R.exterior if R.geom_type == "Polygon" else R.boundary, W)
        dd = a.distance(b)
        if dd > 15:
            fixes.append("! %s has no walkway within 15 m: left for the owner" % room["name"]); continue
        if dd > REACH:
            added.append(strip((a.x, a.y), (b.x, b.y), WAY_W)); W = W.union(added[-1])
        adoors.append([round(a.x, 3), round(a.y, 3)])
        fixes.append("%s: no door on the sheet; door added at (%.1f, %.1f)%s" % (room["name"], a.x, a.y, "" if dd <= REACH else " with a %.1f m walkway to it" % dd))
    d["added_ways"] = [ring(g) for g in added]
    d["added_doors"] = adoors
    d["fixes"] = fixes
    json.dump(d, open(f, "w"), indent=1)
    print(dk, "\n  " + "\n  ".join(fixes) if fixes else "  (nothing to fix)")
