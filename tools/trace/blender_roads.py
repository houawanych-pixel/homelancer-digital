#!/usr/bin/env python3
"""Deck plan v2: walkways as ROADS, rooms flush against them, one door per room (owner, Dec 10 2026:
"Real walkways are like roads ... parallel ... consistent size ... mech roads versus people", "rooms ... nice clean
lines that run right up against the walkways. There should be no gaps", "You can't have two doors right next to
each other").
From the raw trace (blender_trace.py) of one deck:
  1. ROADS: the centre lines of Grok's walkways (skeleton), short spurs pruned, junctions merged, every run made
     dead straight and snapped to 0/45/90 deg, runs lined up with each other; then each run is swept at ONE width:
     PILOT_W for people, MECH_W for mechs. Lifts and stairs get a square lobby (road width all round).
  2. ROOMS: each traced room grows into the empty space between it and the roads / its neighbours, so its walls sit
     right on the road edge and on the next room's wall (no gaps), then its edges are straightened and snapped.
  3. DOORS: one per room, on the wall it shares with a road, where Grok put its door (else mid-wall); mech size for
     mech rooms. Rooms touching no road get one door into the neighbour that has one.
Writes eng/blender/v2_<deck>.json (same layout as trace_<deck>.json) for blueprint_draw.py --v2.
usage: python3 -I blender_roads.py <ship id> <deck> [<deck> ...]"""
import json, os, sys, math
import numpy as np, cv2
import shapely
from scipy import ndimage as ndi
from skimage.morphology import skeletonize
from shapely.geometry import Polygon, Point, LineString, MultiLineString, box
from shapely.ops import unary_union, nearest_points, linemerge

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]; DECKS = sys.argv[2:]
OUT = os.path.join(TR, "fleet_" + SID, "eng", "blender")
CFG = json.load(open(os.path.join(TR, "fleet_" + SID, "eng", "sheet.json")))
B = CFG.get("blender", {})
PILOT_W = float(B.get("pilot_road_m", 3.0))      # people: 3.0 m road (two pilots pass, door 1.0 m)
MECH_W = float(B.get("mech_road_m", 8.4))        # mechs: 8.4 m road (two 3.6 m mechs pass with 0.4 m each side)
GROW = 3.5                                       # m a room may grow to reach a road / neighbour
CELL = 0.1
STEP = math.pi / 4

def polys(lst):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if not g.is_empty: out.append(g)
        except Exception: pass
    return out
def parts(g): return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if not q.is_empty]
def ring(q):
    return {"outer": [[round(x, 3), round(y, 3)] for x, y in q.exterior.coords[:-1]],
            "holes": [[[round(x, 3), round(y, 3)] for x, y in h.coords[:-1]] for h in q.interiors]}

class Grid:
    def __init__(self, geom):
        self.minx, self.miny, maxx, maxy = geom.bounds
        self.minx -= 2; self.miny -= 2
        self.nx = int((maxx + 2 - self.minx) / CELL) + 1; self.ny = int((maxy + 2 - self.miny) / CELL) + 1
    def raster(self, geom):
        m = np.zeros((self.ny, self.nx), np.uint8)
        for q in parts(geom):
            if q.geom_type != "Polygon": continue
            cv2.fillPoly(m, [np.round((np.array(q.exterior.coords) - [self.minx, self.miny]) / CELL).astype(np.int32)], 1)
            for h in q.interiors: cv2.fillPoly(m, [np.round((np.array(h.coords) - [self.minx, self.miny]) / CELL).astype(np.int32)], 0)
        return m.astype(bool)
    def xy(self, r, c): return (self.minx + c * CELL, self.miny + r * CELL)
    def vector(self, m, simp=0.05):
        cs, hier = cv2.findContours(m.astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
        out = []
        if hier is None: return out
        for i, c in enumerate(cs):
            if hier[0][i][3] != -1 or len(c) < 3: continue
            ext = [self.xy(p[0][1], p[0][0]) for p in c]
            holes = [[self.xy(p[0][1], p[0][0]) for p in cs[j]] for j in range(len(cs)) if hier[0][j][3] == i and len(cs[j]) >= 3]
            q = Polygon(ext, holes).buffer(0)
            if not q.is_empty: out += parts(q.simplify(simp))
        return out

def snap_dir(v):
    L = math.hypot(*v)
    if L < 1e-9: return v
    a = math.atan2(v[1], v[0]); k = round(a / STEP) * STEP
    return (math.cos(k) * L, math.sin(k) * L) if abs(a - k) < math.radians(22) else v

def centre_lines(way, G, keep_pts):
    """skeleton graph of a walkway -> list of straight polylines (metres)"""
    m = G.raster(way)
    sk = skeletonize(m)
    nb = ndi.convolve(sk.astype(int), np.ones((3, 3), int), mode="constant") - 1
    offs = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]
    node = sk & (nb != 2)
    seen = np.zeros_like(sk); paths = []
    for sy, sx in zip(*np.where(node)):
        for dy, dx in offs:
            y, x = sy + dy, sx + dx
            if not (0 <= y < G.ny and 0 <= x < G.nx) or not sk[y, x] or seen[y, x]: continue
            path = [(sy, sx), (y, x)]
            while not node[y, x]:
                seen[y, x] = True; nxt = None
                for ey, ex in offs:
                    yy, xx = y + ey, x + ex
                    if 0 <= yy < G.ny and 0 <= xx < G.nx and sk[yy, xx] and (yy, xx) != path[-2] and not seen[yy, xx]:
                        nxt = (yy, xx); break
                if nxt is None: break
                y, x = nxt; path.append(nxt)
            paths.append([G.xy(r, c) for r, c in path])
    lines = [LineString(p) for p in paths if len(p) >= 2]
    # prune short dead-end spurs (skeleton whiskers) unless they lead to a door / lift / stair
    for _ in range(6):
        ends = {}
        for ln in lines:
            for e in (ln.coords[0], ln.coords[-1]):
                k = (round(e[0], 1), round(e[1], 1)); ends[k] = ends.get(k, 0) + 1
        keep = []
        for ln in lines:
            a, b = ln.coords[0], ln.coords[-1]
            dead = ends[(round(a[0], 1), round(a[1], 1))] == 1 or ends[(round(b[0], 1), round(b[1], 1))] == 1
            tip = Point(a) if ends[(round(a[0], 1), round(a[1], 1))] == 1 else Point(b)
            wanted = any(tip.distance(p) < 2.5 for p in keep_pts)
            if dead and ln.length < 3.5 and not wanted: continue
            keep.append(ln)
        if len(keep) == len(lines): break
        lines = keep
    merged = linemerge(MultiLineString(lines)) if lines else MultiLineString()
    lines = list(merged.geoms) if hasattr(merged, "geoms") else [merged]
    out = []
    for ln in lines:
        if ln.length < 1.0: continue
        c = list(ln.simplify(0.9).coords)
        # straight runs on 0/45/90: rebuild each vertex from the previous one along the snapped direction
        P = [np.array(c[0])]
        for q in c[1:]:
            v = snap_dir(np.array(q) - P[-1]); P.append(P[-1] + np.array(v))
        out.append(P)
    return out

def align(polylines, tol=0.9):
    """line runs up with each other: vertex x's (and y's) within tol share one value (parallel roads, square joins)"""
    pts = [p for pl in polylines for p in pl]
    for axis in (0, 1):
        vals = sorted(set(round(float(p[axis]), 3) for p in pts))
        groups = []
        for v in vals:
            if groups and v - groups[-1][-1] <= tol: groups[-1].append(v)
            else: groups.append([v])
        mp = {v: float(np.mean(g)) for g in groups for v in g}
        for p in pts: p[axis] = mp[round(float(p[axis]), 3)]
    return polylines

def straighten_poly(q):
    """room outline: wobble off, edges near 0/45/90 set exactly on it, crisp corners"""
    q = q.buffer(0.25, join_style=2).buffer(-0.5, join_style=2).buffer(0.25, join_style=2)
    if q.is_empty: return q
    q = max(parts(q), key=lambda g: g.area).simplify(0.35)
    c = np.array(q.exterior.coords[:-1], float); n = len(c)
    if n < 3: return q
    E = []
    for i in range(n):
        a, b = c[i], c[(i + 1) % n]; v = b - a; L = np.hypot(*v)
        ang = math.atan2(v[1], v[0]); k = round(ang / STEP) * STEP
        d = np.array([math.cos(k), math.sin(k)]) if (L > 0.6 and abs(ang - k) < math.radians(12)) else (v / L if L > 0 else v)
        E.append(((a + b) / 2, d))
    P = []
    for i in range(n):
        (m0, d0), (m1, d1) = E[i - 1], E[i]
        den = d0[0] * d1[1] - d0[1] * d1[0]
        if abs(den) < 1e-3: P.append(c[i]); continue
        t = ((m1[0] - m0[0]) * d1[1] - (m1[1] - m0[1]) * d1[0]) / den
        p = m0 + d0 * t
        P.append(p if np.hypot(*(p - c[i])) < 1.5 else c[i])
    r = Polygon(P).buffer(0)
    return max(parts(r), key=lambda g: g.area) if not r.is_empty else q

for dk in DECKS:
    d = json.load(open(os.path.join(OUT, "trace_%s.json" % dk)))
    R = d.get("raw", {"outline": d["outline"], "rooms": [r["poly"] for r in d["rooms"]], "ways": d["ways"], "void": d.get("void", [])})
    outline = unary_union(polys(d["outline"]))
    hull = outline.buffer(0)
    voids = unary_union(polys(d.get("void", [])) or [Polygon()])
    lifts = [(l["name"], box(*l["min"], *l["max"])) for l in d["lifts"]]
    stairs = [box(*s["min"], *s["max"]) for s in d["stairs"]]
    G = Grid(hull)
    doors_grok = [Point(x, y) for x, y in d["door_marks"]]
    keep_pts = doors_grok + [g.centroid for _, g in lifts] + [g.centroid for g in stairs]
    notes = []
    # ---- 1. roads
    roads = []
    for kind, W in (("pilot", PILOT_W), ("mech", MECH_W)):
        raw = unary_union([q for P in R["ways"][kind] for q in polys([P]) if q.area >= 3.0 and not q.buffer(-0.4).is_empty])
        if raw.is_empty: continue
        pls = align(centre_lines(raw, G, keep_pts))
        for pl in pls:
            ln = LineString([tuple(p) for p in pl])
            if ln.length < 0.5: continue
            roads.append((kind, ln, W))
    road_geom = {"pilot": [], "mech": []}
    for kind, ln, W in roads:
        road_geom[kind].append(ln.buffer(W / 2, cap_style=2, join_style=2, mitre_limit=4))
        for e in (ln.coords[0], ln.coords[-1]):               # square junction / end blocks
            road_geom[kind].append(Point(e).buffer(W / 2, cap_style=3))
    # lobbies: a square of road width all round each lift + its stair
    lob = []
    for nm, lg in lifts:
        grp = unary_union([lg] + [s for s in stairs if s.distance(lg) < 1.5])
        x0, y0, x1, y1 = grp.bounds
        lob.append(box(x0 - PILOT_W, y0 - PILOT_W, x1 + PILOT_W, y1 + PILOT_W))
    pilot_u = unary_union(road_geom["pilot"] + lob).intersection(hull.buffer(-0.3, join_style=2)).difference(voids)
    mech_u = unary_union(road_geom["mech"]).intersection(hull.buffer(-0.3, join_style=2)).difference(voids) if road_geom["mech"] else Polygon()
    pilot_u = pilot_u.difference(mech_u)
    allroad = unary_union([pilot_u, mech_u])
    # ---- 2. rooms: grow into the gap up to the roads / neighbours, then straighten
    rooms = [(r, unary_union(polys(rp))) for r, rp in zip(d["rooms"], R["rooms"])]
    free = hull.buffer(-0.3, join_style=2).difference(allroad).difference(voids.buffer(0.01))
    for _, lg in lifts: free = free.difference(lg.buffer(0.01))
    for s in stairs: free = free.difference(s.buffer(0.01))
    seeds = np.zeros((G.ny, G.nx), np.int32)
    for i, (r, g) in enumerate(rooms): seeds[G.raster(g.intersection(free.buffer(0.5)))] = i + 1
    freem = G.raster(free)
    dist, (iy, ix) = ndi.distance_transform_edt(seeds == 0, return_indices=True)
    owner = seeds[iy, ix]; owner[(dist * CELL > GROW) | ~freem] = 0
    new_rooms = []
    for i, (r, g) in enumerate(rooms):
        m = (owner == i + 1)
        if not m.any(): continue
        geoms = G.vector(m)
        if not geoms: continue
        q = max(geoms, key=lambda x: x.area)
        # (clip in raster: robust) inside the free space, and off the rooms already placed
        qm = G.raster(straighten_poly(q)) & freem
        for _, q2 in new_rooms: qm &= ~G.raster(q2)
        gs = G.vector(qm, simp=0.05)
        if not gs: continue
        q = max(gs, key=lambda x: x.area)
        if q.area < 1: continue
        new_rooms.append((r, q))
    # ---- 3. doors: one per room
    doors = []; room_doors = []; noroad = []
    for r, q in new_rooms:
        mech = r["kind"] == "mech"
        dw = 4.8 if mech else 1.0
        target = mech_u if (mech and not mech_u.is_empty) else allroad
        shared = q.exterior.intersection(target.buffer(0.35, join_style=2))
        shared = [s for s in (shared.geoms if hasattr(shared, "geoms") else [shared]) if s.geom_type in ("LineString", "MultiLineString") and s.length >= dw + 0.6]
        if not shared and mech:
            shared = q.exterior.intersection(allroad.buffer(0.35, join_style=2))
            shared = [s for s in (shared.geoms if hasattr(shared, "geoms") else [shared]) if s.geom_type == "LineString" and s.length >= dw + 0.6]
        if not shared:
            noroad.append((r, q)); continue
        gd = [p for p in doors_grok if p.distance(q) < 1.6]
        best = None
        for s in shared:
            for p in (gd or [s.interpolate(0.5, normalized=True)]):
                t = s.project(p); t = min(max(t, dw / 2 + 0.3), s.length - dw / 2 - 0.3)
                at = s.interpolate(t); dd = at.distance(p)
                if best is None or dd < best[0]: best = (dd, at)
        doors.append([round(best[1].x, 3), round(best[1].y, 3)])
        if not gd: notes.append("%s: no door on Grok's sheet - door placed mid-wall on its road" % r["name"])
    for r, q in noroad:
        nb = min(((q.distance(q2), r2, q2) for r2, q2 in new_rooms if (r2, q2) not in noroad and r2 is not r), default=None, key=lambda t: t[0])
        if nb and nb[0] < 0.8:
            a, b = nearest_points(q.exterior, nb[2].exterior)
            room_doors.append({"at": [round((a.x + b.x) / 2, 3), round((a.y + b.y) / 2, 3)], "rooms": [r["name"], nb[1]["name"]]})
            notes.append("%s: touches no road - door into %s" % (r["name"], nb[1]["name"]))
        else:
            notes.append("! %s: touches no road and no room with a door" % r["name"])
    out = dict(d)
    out["outline"] = [ring(q) for q in parts(hull) if q.geom_type == "Polygon"]
    out["rooms"] = [dict(r, poly=[ring(q)]) for r, q in new_rooms]
    out["ways"] = {"pilot": [ring(q) for q in parts(pilot_u) if q.geom_type == "Polygon" and q.area > 0.5],
                   "mech": [ring(q) for q in parts(mech_u) if q.geom_type == "Polygon" and q.area > 0.5]}
    out["door_marks"] = doors; out["added_doors"] = []; out["added_ways"] = []; out["room_doors"] = room_doors
    out["roads"] = [{"kind": k, "line": [[round(x, 3), round(y, 3)] for x, y in ln.coords], "width": W} for k, ln, W in roads]
    out["fixes"] = notes
    out.pop("raw", None)
    json.dump(out, open(os.path.join(OUT, "v2_%s.json" % dk), "w"), indent=1)
    print(dk, "roads", len(roads), "rooms", len(new_rooms), "/", len(rooms), "doors", len(doors), "+", len(room_doors), "room-to-room")
    for n in notes: print("  ", n)
