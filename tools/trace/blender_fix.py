#!/usr/bin/env python3
"""Joins what Grok left unjoined in a blender_trace.py trace, and lists each fix (owner, Dec 10: "Where Grok left
walkway gaps (by hatches/stairs) or rooms with no walkway ... join them and list each fix").
Every connector is ROUTED through free deck space (inside the outer wall, never through another room or a lift),
so a fix never cuts across a room:
  1. walkway pieces still apart: the nearest piece is joined to the main walkway by a routed connector;
  2. a room with no door onto a walkway gets one where a routed connector from the walkway meets it; if no free
     route exists, it gets a door through its wall into the neighbouring room that already has walkway access.
Writes "added_ways", "added_doors", "room_doors", "fixes" into trace_<deck>.json; run once after blender_trace.py.
usage: python3 -I blender_fix.py <ship id>"""
import json, os, sys, glob
import numpy as np, cv2
from scipy import ndimage as ndi
from skimage.graph import route_through_array
from shapely.geometry import Polygon, Point, LineString, box
from shapely.ops import unary_union, nearest_points

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
WAY_W = float(CFG.get("blender", {}).get("way_w_m", 1.4))     # connector clear width (pilot door 1.0 m + margin)
REACH = 1.2
G = 0.2                                                         # routing grid, m

def polys(lst):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if not g.is_empty: out.append(g)
        except Exception: pass
    return out
def parts(g): return list(g.geoms) if hasattr(g, "geoms") else ([g] if not g.is_empty else [])
def ring(p):
    p = p.buffer(0)
    if p.geom_type == "MultiPolygon": p = max(p.geoms, key=lambda g: g.area)
    return {"outer": [[round(x, 3), round(y, 3)] for x, y in p.exterior.simplify(0.05).coords[:-1]], "holes": []}

for f in sorted(glob.glob(os.path.join(OUT, "trace_*.json"))):
    if "report" in f: continue
    d = json.load(open(f)); dk = d["deck"]
    fixes, added, adoors, rdoors, stub_via, island_rooms = [], [], [], [], [], set()
    rooms = [(r["name"], unary_union(polys(r["poly"]))) for r in d["rooms"]]
    ways0 = [q for g in polys(d["ways"]["pilot"]) + polys(d["ways"]["mech"]) for q in parts(g)]
    # slivers (a hairline of walkway colour along a seam, a stray dot): too thin or too small to walk on
    keep = [q for q in ways0 if q.area >= 3.0 and not q.buffer(-0.4).is_empty]
    for q in ways0:
        if q not in keep and q.area > 0.3: fixes.append("walkway sliver at (%.1f, %.1f), %.1f m2, too thin to walk: dropped" % (q.centroid.x, q.centroid.y, q.area))
    ways = unary_union(keep)
    d["dropped_ways"] = [ring(q) for q in ways0 if q not in keep and q.area > 0.3]
    lifts = [box(*l["min"], *l["max"]) for l in d["lifts"]]
    stairs = [box(*s["min"], *s["max"]) for s in d["stairs"]]
    outline = unary_union(polys(d["outline"]) + [ways.buffer(0.3)] + [g.buffer(0.3) for _, g in rooms])
    minx, miny, maxx, maxy = outline.bounds
    nx, ny = int((maxx - minx) / G) + 3, int((maxy - miny) / G) + 3
    def raster(geom):
        m = np.zeros((ny, nx), np.uint8)
        for p in parts(geom):
            if p.geom_type != "Polygon": continue
            pts = np.round((np.array(p.exterior.coords) - [minx, miny]) / G).astype(np.int32)
            cv2.fillPoly(m, [pts], 1)
            for h in p.interiors:
                cv2.fillPoly(m, [np.round((np.array(h.coords) - [minx, miny]) / G).astype(np.int32)], 0)
        return m.astype(bool)
    inside = raster(outline.buffer(-0.15))
    roomm = {nm: raster(g.buffer(0.15)) for nm, g in rooms}
    voids = unary_union(polys(d.get("void", [])) or [Polygon()])
    blocked = ~inside | raster(unary_union(lifts)) if lifts else ~inside
    if not voids.is_empty: blocked = blocked | raster(voids.buffer(0.2))
    for m in roomm.values(): blocked = blocked | m
    # clearance: a connector's centre keeps WAY_W/2 from anything blocked
    clear = ndi.distance_transform_edt(~blocked) * G
    def cell(p): return (int(round((p[1] - miny) / G)), int(round((p[0] - minx) / G)))
    def to_xy(c): return (minx + c[1] * G, miny + c[0] * G)
    def route(src_mask, dst_mask, allow=None):
        """cheapest path through free space; where Grok's gap is narrower than a full connector, a tighter one (>= 0.8 m)"""
        for half in (WAY_W / 2, 0.4):
            r = _route(src_mask, dst_mask, allow, half)
            if r is not None: return r
        return None
    def _route(src_mask, dst_mask, allow, half):
        free = (clear >= half - 1e-6)
        if allow is not None: free = free | allow
        free = free | src_mask | dst_mask
        cost = np.where(free, 1.0, 1e6)
        # start / end: the nearest free cells of src and dst to each other
        sd = ndi.distance_transform_edt(~dst_mask)
        sy, sx = np.where(src_mask & free)
        if len(sx) == 0: return None
        k = int(np.argmin(sd[sy, sx])); start = (sy[k], sx[k])
        ss = ndi.distance_transform_edt(~src_mask)
        ey, ex = np.where(dst_mask & free)
        if len(ex) == 0: return None
        k = int(np.argmin(ss[ey, ex])); end = (ey[k], ex[k])
        path, c = route_through_array(cost, start, end, fully_connected=True, geometric=True)
        if c >= 1e6: return None
        pts = [to_xy(p) for p in path]
        # keep only the part outside src and dst
        pts = [p for p, q in zip(pts, path) if not src_mask[q] and not dst_mask[q]] or pts[:2]
        if len(pts) < 2: pts = [to_xy(start), to_xy(end)]
        line = LineString([to_xy(start)] + pts + [to_xy(end)]).simplify(0.3)
        return line
    # 1. walkway pieces apart
    mroom_open = [g.buffer(0.3) for (nm, g), r in zip(rooms, d["rooms"]) if r["kind"] == "mech"]   # hangar / bays are open floor
    net_parts = lambda: sorted(parts(unary_union([ways.buffer(0.3)] + [g.buffer(0.3) for g in added] + [g.buffer(0.5) for g in lifts + stairs] + mroom_open)), key=lambda g: -g.area)
    # landings: the open floor Grok leaves white round each lift and stair is floor (within 1.5 m, not in a room)
    free_geom = outline.buffer(-0.15).difference(unary_union([g.buffer(0.15) for _, g in rooms] + [voids.buffer(0.2)]))
    for k, lk in enumerate(lifts + stairs):
        land = lk.buffer(1.5).intersection(free_geom)
        land = unary_union([q for q in parts(land) if q.geom_type == "Polygon" and q.intersects(lk.buffer(0.2))])
        if land.area > 0.5:
            added.append(land)
    fixes.append("lift and stair landings (the white floor round them on the sheet) made walkway")
    for _ in range(12):
        ps = net_parts()
        if len(ps) <= 1: break
        mainm = raster(ps[0]); best = None
        for p in ps[1:]:
            dd = p.distance(ps[0])
            if best is None or dd < best[0]: best = (dd, p)
        dd, p = best
        line = route(raster(p), mainm)
        if line is None or line.length > 40:
            # a stub boxed in by voids and rooms (a hatch pocket): reached through the room beside it
            nb = min(((g.distance(p), nm, g) for nm, g in rooms), default=None)
            if any(p.intersects(Polygon(sv["piece"]["outer"]).buffer(1.0)) for sv in stub_via):
                # the room it opens into is itself cut off on this deck: only the floor hatches reach it
                island = ", ".join(sorted({sv["room"] for sv in stub_via}))
                fixes.append("! %s and the hatch pockets beside it are cut off on this deck (only the floor hatches reach them): left for the owner" % island)
                island_rooms.update(sv["room"] for sv in stub_via)
                break
            if nb and nb[0] < 1.5:
                a, b = nearest_points(nb[2].boundary, p)
                adoors.append([round(a.x, 3), round(a.y, 3)]); stub_via.append({"piece": ring(p), "room": nb[1]})
                ways = unary_union([ways, p])
                fixes.append("walkway stub at (%.1f, %.1f) (hatch pocket, no free route): door added into %s at (%.1f, %.1f)" % (p.centroid.x, p.centroid.y, nb[1], a.x, a.y))
                mroom_open.append(p.buffer(0.3).union(nb[2].buffer(1.3)))   # (the room reaches the walkway it has a door onto)
                continue
            fixes.append("! walkway piece at (%.1f, %.1f) has no free route to the rest: left for the owner" % (p.centroid.x, p.centroid.y)); break
        g = line.buffer(WAY_W / 2, cap_style=2, join_style=2); added.append(g)
        fixes.append("walkway piece at (%.1f, %.1f) joined to the main walkway (%.1f m routed connector)" % (p.centroid.x, p.centroid.y, line.length))
    W = unary_union([ways] + added)
    doors = [Point(x, y) for x, y in d["door_marks"]]
    has = {nm: any(dp.distance(g) <= REACH and dp.distance(W) <= REACH for dp in doors) for nm, g in rooms}
    # 2. rooms with no door
    for nm, g in rooms:
        if has[nm] or g.area < 1: continue
        dd = g.distance(W)
        if dd <= REACH:
            a, b = nearest_points(g.boundary, W)
            adoors.append([round(a.x, 3), round(a.y, 3)]); has[nm] = True
            fixes.append("%s: no door on the sheet; door added at (%.1f, %.1f) onto the walkway beside it" % (nm, a.x, a.y)); continue
        line = route(raster(W), roomm[nm]) if dd < 15 else None
        if line is not None and line.length < 15:
            g2 = line.buffer(WAY_W / 2, cap_style=2, join_style=2); added.append(g2); W = W.union(g2)
            end = Point(line.coords[-1]); a, _ = nearest_points(g.boundary, end)
            adoors.append([round(a.x, 3), round(a.y, 3)]); has[nm] = True
            fixes.append("%s: no door on the sheet; door added at (%.1f, %.1f) with a %.1f m walkway to it" % (nm, a.x, a.y, line.length))
            continue
        # neighbour room with access, through a shared wall
        nb = None
        for nm2, g2 in rooms:
            if nm2 != nm and has.get(nm2) and g.distance(g2) < 1.2:
                if nb is None or g.distance(g2) < nb[0]: nb = (g.distance(g2), nm2, g2)
        if nb:
            a, b = nearest_points(g.boundary, nb[2].boundary)
            rdoors.append({"at": [round((a.x + b.x) / 2, 3), round((a.y + b.y) / 2, 3)], "rooms": [nm, nb[1]]}); has[nm] = True
            fixes.append("%s: no free route to a walkway; door added through the wall into %s at (%.1f, %.1f)" % (nm, nb[1], a.x, a.y))
        else:
            fixes.append("! %s: no walkway and no neighbour room with access: left for the owner" % nm)
    d["added_ways"] = [ring(g) for g in added]
    d["added_doors"] = adoors
    d["room_doors"] = rdoors
    d["stubs_via_room"] = stub_via
    d["hatch_only_rooms"] = sorted(island_rooms)
    d["fixes"] = fixes
    json.dump(d, open(f, "w"), indent=1)
    print(dk, "\n  " + "\n  ".join(fixes) if fixes else "  (nothing to fix)")
