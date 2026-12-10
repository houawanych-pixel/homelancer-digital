#!/usr/bin/env python3
"""Deck plan from a hand-laid ROAD plan (owner, Dec 10 2026, after Grok was cancelled: "you're gonna have to do it").
The roads are laid by hand as centre lines in fleet_<id>/eng/design/<deck>.json (right half, mirrored), so they are
real roads: straight, parallel, ONE width per kind (pilot / mech). Everything else follows from them:
  - lobbies: a box round each lift + stair;
  - rooms: the deck inside the hull, minus roads, lobbies, lifts, stairs and the open void, is cut between Grok's
    rooms (taken from the trace) by straight walls (Voronoi between the rooms' centres), so every room runs right
    up against the road and against its neighbours: no gaps (walls get their thickness only when extruded);
  - doors: ONE per room, centred on its longest wall shared with a road or lobby (mech size for mech rooms).
Writes eng/blender/v2_<deck>.json for blueprint_draw.py --v2 and prints a check list.
usage: python3 -I blender_design.py <ship id> <deck>"""
import json, os, sys, math
import numpy as np
import shapely
from shapely.geometry import Polygon, Point, LineString, box, MultiPoint
from shapely.ops import unary_union, voronoi_diagram
from shapely import affinity

TR = os.path.dirname(os.path.abspath(__file__))
SID, DK = sys.argv[1], sys.argv[2]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json"))); B = CFG.get("blender", {})
W = {"pilot": float(B.get("pilot_road_m", 3.0)), "mech": float(B.get("mech_road_m", 8.4))}
DOOR = {"pilot": 1.0, "mech": 4.8}
SPEC = json.load(open(os.path.join(HERE, "design", DK + ".json")))
d = json.load(open(os.path.join(OUT, "trace_%s.json" % DK)))
P2 = lambda g: shapely.set_precision(shapely.make_valid(g), 0.01)

def polys(lst):
    out = []
    for P in lst:
        try:
            g = Polygon(P["outer"], P["holes"]).buffer(0)
            if not g.is_empty: out.append(g)
        except Exception: pass
    return out
def parts(g): return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if not q.is_empty and q.geom_type == "Polygon"]
def ring(q): return {"outer": [[round(x, 3), round(y, 3)] for x, y in q.exterior.coords[:-1]],
                     "holes": [[[round(x, 3), round(y, 3)] for x, y in h.coords[:-1]] for h in q.interiors]}
mir = lambda g: affinity.scale(g, -1, 1, origin=(0, 0))

hull = P2(unary_union(polys(d["outline"])))
lifts = {l["name"]: box(*l["min"], *l["max"]) for l in d["lifts"]}
stairs = [box(*s["min"], *s["max"]) for s in d["stairs"]]
# roads
road = {"pilot": [], "mech": []}
for r in SPEC["roads"]:
    ln = LineString(r["pts"]); w = W[r["kind"]]
    g = ln.buffer(w / 2, cap_style=2, join_style=2, mitre_limit=5)
    g = unary_union([g] + [Point(p).buffer(w / 2, cap_style=3) for p in r["pts"]])
    road[r["kind"]].append(g)
    if SPEC.get("mirror_x"): road[r["kind"]].append(mir(g))
lob = [box(*b["box"]) for b in SPEC.get("lobbies", [])]
mech_u = P2(unary_union(road["mech"])).intersection(hull) if road["mech"] else Polygon()
pilot_u = P2(unary_union(road["pilot"] + lob)).intersection(hull).difference(mech_u)
roads_u = P2(unary_union([pilot_u, mech_u]))
solid = P2(unary_union(list(lifts.values()) + stairs))
void = P2(unary_union(polys(d.get("void", [])) or [Polygon()])).intersection(hull).difference(roads_u.buffer(0.01))
# rooms: free deck split between Grok's rooms by straight Voronoi walls
free = P2(hull.difference(roads_u).difference(solid).difference(void))
seeds = []
for r in d["rooms"]:
    g = unary_union(polys(r["poly"]))
    if g.is_empty: continue
    seeds.append((r, g.representative_point()))
vd = voronoi_diagram(MultiPoint([p for _, p in seeds]), envelope=hull.buffer(30))
cells = {}
for c in vd.geoms:
    for i, (r, p) in enumerate(seeds):
        if c.contains(p): cells[i] = c
rooms, issues = [], []
for i, (r, p) in enumerate(seeds):
    c = cells.get(i)
    if c is None: continue
    g = P2(c.intersection(free))
    ps = parts(g)
    if not ps: issues.append("%s: no space left for it (roads took it)" % r["name"]); continue
    # the piece holding the room's own centre (or the biggest)
    main = next((q for q in ps if q.buffer(0.01).contains(p)), max(ps, key=lambda q: q.area))
    if main.area < 4: issues.append("%s: only %.1f m2 left" % (r["name"], main.area))
    # no slivers: anything under 2 m wide is not a usable room (it goes to the open void edge / spare)
    thick = P2(main.buffer(-1.0, join_style=2).buffer(1.0, join_style=2)).intersection(main)
    tp = parts(thick)
    if tp:
        keep = next((q for q in tp if q.buffer(0.01).contains(p)), max(tp, key=lambda q: q.area))
        main = keep
    rooms.append((r, main.simplify(0.05)))
# leftover free scraps (cut off from their room by a road) join the touching room, else are flagged
used = unary_union([q for _, q in rooms])
for q in parts(free.difference(used.buffer(0.02))):
    if q.area < 1.5 or q.buffer(-1.0).is_empty: continue      # (slivers stay empty floor edge)
    nb = max(((q.buffer(0.05).intersection(g).area, k) for k, (_, g) in enumerate(rooms)), default=(0, None))
    if nb[0] > 0 and nb[1] is not None:
        r, g = rooms[nb[1]]; rooms[nb[1]] = (r, P2(g.union(q)).simplify(0.05))
    else:
        issues.append("spare floor %.0f m2 at (%.1f, %.1f): no room touches it" % (q.area, q.centroid.x, q.centroid.y))
# multi-deck halls (owner, Dec 10: the engine room is one huge space running up through several decks, like a big
# starship engine hall): on the decks above its floor the room is open to the deck below, with a catwalk ring
for at in SPEC.get("atriums", []):
    k = next((i for i, (r, g) in enumerate(rooms) if r["name"] == at["room"]), None)
    if k is None: issues.append("! atrium room %s not found" % at["room"]); continue
    r, g = rooms.pop(k)
    cw = float(at.get("catwalk", W["pilot"]))
    # one gallery along the side the road comes in (a lookout over the hall), the rest open to the deck below
    ring_ = P2(g.intersection(roads_u.buffer(cw, join_style=2)))
    hole = P2(g.difference(ring_))
    void = P2(unary_union([void, hole]))
    pilot_u = P2(unary_union([pilot_u, ring_]))
    roads_u = P2(unary_union([pilot_u, mech_u]))
    issues.append("%s: open to the deck below here (one tall hall), %.0f m gallery on the road side" % (at["room"], cw))
# doors: one per room, centred on its longest wall run shared with a road / lobby
doors, room_doors = [], []
access = P2(roads_u.buffer(0.05))
def runs(g, target, minlen):
    s = g.boundary.intersection(target)
    segs = [x for x in (s.geoms if hasattr(s, "geoms") else [s]) if x.geom_type in ("LineString", "MultiLineString")]
    segs = [shapely.line_merge(x) if x.geom_type == "MultiLineString" else x for x in segs]
    flat = []
    for x in segs: flat += list(x.geoms) if hasattr(x, "geoms") else [x]
    # split each run at its corners: a door sits on one straight wall
    out = []
    for x in flat:
        c = list(x.coords)
        for a, b in zip(c[:-1], c[1:]):
            if math.dist(a, b) >= minlen: out.append(LineString([a, b]))
    return out
for r, g in rooms:
    kind = "mech" if r["kind"] == "mech" else "pilot"
    rr = runs(g, access, DOOR[kind] + 0.6)
    if rr:
        s = max(rr, key=lambda x: x.length); at = s.interpolate(0.5, normalized=True)
        doors.append({"at": [round(at.x, 3), round(at.y, 3)], "room": r["name"], "kind": kind})
    else:
        nb = [(r2, g2) for r2, g2 in rooms if r2 is not r and runs(g2, access, DOOR["pilot"] + 0.6)]
        best = None
        for r2, g2 in nb:
            rr2 = runs(g, g2.buffer(0.05), DOOR["pilot"] + 0.6)
            if rr2:
                s = max(rr2, key=lambda x: x.length)
                if best is None or s.length > best[0].length: best = (s, r2)
        if best:
            at = best[0].interpolate(0.5, normalized=True)
            room_doors.append({"at": [round(at.x, 3), round(at.y, 3)], "rooms": [r["name"], best[1]["name"]]})
            issues.append("%s: no wall on a road - door through to %s" % (r["name"], best[1]["name"]))
        else:
            issues.append("! %s: no wall on a road and no neighbour with one" % r["name"])
# roads must be one network (lobbies included) and reach every lift
net = parts(roads_u.buffer(0.05))
if len(net) > 1: issues.append("! roads are %d separate pieces" % len(net))
for nm, lg in lifts.items():
    if lg.distance(roads_u) > 0.1: issues.append("! %s not on a road" % nm)
out = dict(d)
out.pop("raw", None)
out["outline"] = [ring(q) for q in parts(hull)]
out["rooms"] = [dict(r, poly=[ring(x) for x in parts(q)]) for r, q in rooms]
out["ways"] = {"pilot": [ring(q) for q in parts(pilot_u)], "mech": [ring(q) for q in parts(mech_u)]}
out["void"] = [ring(q) for q in parts(void) if q.area > 4]
out["door_marks"] = [x["at"] for x in doors]; out["added_doors"] = []; out["added_ways"] = []
out["room_doors"] = room_doors; out["fixes"] = issues; out["doors_v2"] = doors
out["road_w"] = W
json.dump(out, open(os.path.join(OUT, "v2_%s.json" % DK), "w"), indent=1)
print("%s: %d rooms, %d doors (+%d room-to-room), roads %s m" % (DK, len(rooms), len(doors), len(room_doors), W))
for x in issues: print("  ", x)
