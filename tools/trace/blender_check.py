#!/usr/bin/env python3
"""Checks a blender_trace.py trace against the owner's map rules before anything is shown or extruded:
every room has a door onto a walkway, the walkways of a deck are one network (or joined by lifts / stairs),
lifts stand in the same spot on every deck they serve, and mech walkways have real mech headroom (~7 m clear).
usage: python3 -I blender_check.py <ship id>   -> eng/blender/check.json + printout"""
import json, os, sys, glob
from shapely.geometry import Polygon, Point, box
from shapely.ops import unary_union

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]
OUT = os.path.join(TR, "fleet_" + SID, "eng", "blender")
CFG = json.load(open(os.path.join(TR, "fleet_" + SID, "eng", "sheet.json")))
MECH_CLEAR = float(CFG.get("blender", {}).get("mech_clear_m", 7.0))
DOOR_REACH = 1.2     # m: a door mark this close to a room and to a walkway joins them

def polys(lst):
    out = []
    for P in lst:
        try: out.append(Polygon(P["outer"], P["holes"]).buffer(0))
        except Exception: pass
    return out

decks = {}
for f in glob.glob(os.path.join(OUT, "trace_*.json")):
    if "report" in f: continue
    d = json.load(open(f)); decks[d["deck"]] = d
order = CFG.get("blender", {}).get("order") or list(CFG["panels"].keys())
fz = CFG.get("blender", {}).get("floor_z", {})
res = {}
for dk in order:
    d = decks[dk]; r = {"no_door": [], "door_not_on_way": [], "way_pieces": 0, "lifts": [l["name"] for l in d["lifts"]]}
    ways = polys(d["ways"]["pilot"]) + polys(d["ways"]["mech"]) + polys(d.get("added_ways", []))
    W = unary_union(ways) if ways else Polygon()
    links = unary_union([box(*l["min"], *l["max"]).buffer(0.5) for l in d["lifts"]] + [box(*s["min"], *s["max"]).buffer(0.5) for s in d["stairs"]] or [Polygon()])
    net = unary_union([W.buffer(0.3), links])
    r["way_pieces"] = len(getattr(net, "geoms", [net])) if not net.is_empty else 0
    doors = [Point(x, y) for x, y in d["door_marks"] + d.get("added_doors", [])]
    for dp in doors:
        if dp.distance(W) > DOOR_REACH: r["door_not_on_way"].append([round(dp.x, 1), round(dp.y, 1)])
    for room in d["rooms"]:
        R = unary_union(polys(room["poly"]))
        if R.is_empty: continue
        touch = [dp for dp in doors if dp.distance(R) <= DOOR_REACH and dp.distance(W) <= DOOR_REACH]
        if not touch:
            r["no_door"].append(room["name"] + (" (mech)" if room["kind"] == "mech" else ""))
    res[dk] = r
# lifts: same spot on every deck (centre within 1 m)
seen = {}
for dk in order:
    for l in decks[dk]["lifts"]:
        c = ((l["min"][0] + l["max"][0]) / 2, (l["min"][1] + l["max"][1]) / 2)
        seen.setdefault(l["name"], []).append((dk, c))
lift_moves = []
for nm, lst in seen.items():
    c0 = lst[0][1]
    for dk, c in lst[1:]:
        if abs(c[0] - c0[0]) > 1.0 or abs(c[1] - c0[1]) > 1.0: lift_moves.append("%s moves %.1f m on %s" % (nm, max(abs(c[0] - c0[0]), abs(c[1] - c0[1])), dk))
# mech headroom: clear height over each mech walkway / mech room = up to the next deck above with floor over it
low_mech = []
for i, dk in enumerate(order):
    d = decks[dk]
    mech = polys(d["ways"]["mech"]) + [p for room in d["rooms"] if room["kind"] == "mech" for p in polys(room["poly"])]
    if not mech or fz.get(dk) is None: continue
    M = unary_union(mech)
    above = [k for k in order if fz.get(k) is not None and fz[k] > fz[dk]]
    above.sort(key=lambda k: fz[k])
    for k in above:
        da = decks[k]
        fl = unary_union(polys(da["ways"]["pilot"]) + polys(da["ways"]["mech"]) + [p for room in da["rooms"] for p in polys(room["poly"])])
        over = M.intersection(fl)
        if over.area > 1.0:
            clear = fz[k] - fz[dk] - 1.0       # 1 m structural gap under the next floor
            if clear < MECH_CLEAR:
                low_mech.append("%s mechway under %s floor: %.1f m clear over %.0f m2" % (dk, k, clear, over.area))
            M = M.difference(fl)
        if M.area < 1.0: break
out = {"decks": res, "lift_moves": lift_moves, "mech_headroom": low_mech}
json.dump(out, open(os.path.join(OUT, "check.json"), "w"), indent=1)
for dk in order:
    r = res[dk]
    print("%-7s lifts %s | walkway networks %d | rooms with no door: %s | doors off walkway: %d" % (dk, ",".join(r["lifts"]), r["way_pieces"], r["no_door"] or "none", len(r["door_not_on_way"])))
print("lift moves:", lift_moves or "none")
print("mech headroom:", low_mech or "all >= %.0f m" % MECH_CLEAR)
