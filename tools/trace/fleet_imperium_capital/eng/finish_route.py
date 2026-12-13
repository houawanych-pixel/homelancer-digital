#!/usr/bin/env python3
"""(v13.498 finish_route.py: finish_sheet.py with the owner's route map on all five decks.)
Imperium capital from the owner's DECK STACK sheet, after from_sheet.py: ways, cards, the four lifts through all
three decks, deck names and the game file (the station_v2/finish.py steps, for a ship).
usage (from the repo root): python3 -I tools/trace/fleet_imperium_capital/eng/finish_sheet.py"""
import json, os, subprocess, sys
from shapely.geometry import shape, Point
SID = "imperium_capital"
HERE = os.path.dirname(os.path.abspath(__file__)); TR = os.path.abspath(os.path.join(HERE, "..", ".."))
REPO = os.path.abspath(os.path.join(TR, "..", ".."))
py = lambda *a: subprocess.run([sys.executable, "-I"] + list(a), cwd=REPO, check=True)
py(os.path.join(HERE, "mech_hall_layout.py"))   # owner Dec 11: the one mech-hall slab broken into loops, a chicane and chokepoints
py(os.path.join(TR, "fleet_ways.py"), SID)
# v13.498 (owner Dec 13: "go ahead and build it into the game"): the owner's Nano Banana route (route map v3) on all
# five real decks instead of the auto formula. Cards: yellow on the Lower Deck, orange on the Upper Deck, red on Upper
# Deck 2; the boss (all three jobs) in the Throne Hall (the old Mech Hall Fore) behind red doors; the way out on Lower
# Deck 2. Lifts A-D run through all five decks: up to the Upper Deck needs yellow, up to Upper Deck 2 needs orange.
gp = os.path.join(HERE, "gameplay.json"); G = json.load(open(gp))
D5 = {d: json.load(open(os.path.join(HERE, "plan.json" if d == "main" else "deck_%s.json" % d))) for d in ("upper2", "upper", "main", "lower", "lower2")}
def cpt(d, nm):
    g = shape(D5[d]["rooms"][nm]); c = g.centroid if g.centroid.within(g) else g.representative_point()
    return [round(c.x, 1), round(c.y, 1)]
def doors_of(d, nm, pad=4.0):
    g = shape(D5[d]["rooms"][nm]).buffer(pad)
    return [[dd[0], dd[1]] for dd in D5[d]["doors"] if g.contains(Point(dd[0], dd[1]))]
PL = D5["main"]["rooms"]
G["entry"] = {"room": "Hangar Bay", "at": cpt("main", "Hangar Bay")}
G["targets"] = {k: {"room": "Throne Hall", "at": cpt("main", "Throne Hall"), "key": 3} for k in ("sabotage", "capture", "rescue")}
G["guards"] = [{"deck": "lower", "key": 1, "room": "Detention Block (starboard)", "at": cpt("lower", "Detention Block (starboard)")},
               {"deck": "upper", "key": 2, "room": "Comms Room", "at": cpt("upper", "Comms Room")},
               {"deck": "upper2", "key": 3, "room": "Briefing Room", "at": cpt("upper2", "Briefing Room")}]   # (rk / tw read "deck")
G["locks"] = [{"door": dd, "key": 3, "why": "the Throne Hall (red door)"} for dd in doors_of("main", "Throne Hall")] + \
             [{"door": dd, "key": 1, "why": "the yellow door by Lift D"} for dd in doors_of("main", "Lift D")]
G["exit"] = {"deck": "lower2", "room": "Airlock Vestibule (starboard)", "at": cpt("lower2", "Airlock Vestibule (starboard)")}
G["room_guards"] = {"Throne Hall": 3}
G["room_level"] = {nm: (3 if nm == "Throne Hall" else 0) for nm in PL}
G["decks"] = {
    "lower": {"room_guards": {"Detention Block (starboard)": 2}},
    "upper": {"room_guards": {"Comms Room": 2}, "locks": [{"door": dd, "key": 2, "why": "the orange door by Lift B"} for dd in doors_of("upper", "Lift B")]},
    "upper2": {"room_guards": {"Briefing Room": 2}},
}
print("locks: red", len(doors_of("main", "Throne Hall")), "yellow", len(doors_of("main", "Lift D")), "orange", len(doors_of("upper", "Lift B")))
DECKS = ["lower2", "lower", "main", "upper", "upper2"]
G["elevators"] = []
for nm in ("Lift A", "Lift B", "Lift C", "Lift D"):   # (the sheet's four shafts run through every deck)
    c = shape(PL[nm]).centroid
    G["elevators"].append({"decks": DECKS, "at": [round(c.x), round(c.y)], "label": nm.upper(), "need": {"upper": 1, "upper2": 2}})
G["deck_names"] = {"upper2": "UPPER 2 - COMMAND / BRIEFING", "upper": "UPPER - CREW / COMMS", "main": "MAIN - HANGAR / THRONE HALL",
                   "lower": "LOWER - VEHICLE BAY / DETENTION", "lower2": "LOWER 2 - CARGO / ESCAPE PODS"}
json.dump(G, open(gp, "w"), indent=1)
py(os.path.join(TR, "to_deck_json.py"), os.path.join("tools", "trace", "fleet_" + SID), "--decks", "--out", os.path.join("assets", "holodeck", SID + ".json"))
D = json.load(open(os.path.join(REPO, "assets", "holodeck", SID + ".json")))
print(SID, "lifts:", [(e["label"], len(e["rooms"])) for e in D["board"]["fleet"].get("elev", [])])

# the walkways traced off the sheet are free-form, so a door connector can run over the edge of a hall rect. Trim:
# the connector stops at the walkway it reaches (they then touch, which is the engine's joint); a thin hall strip
# alongside a doorway gives way to the doorway.
p = os.path.join(REPO, "assets", "holodeck", SID + ".json"); D = json.load(open(p)); R = D["board"]["rooms"]
def ov(a, b): return min(a[1], b[1]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[2], b[2])
for _ in range(4):
    keys = list(R); bad = 0
    for i, k1 in enumerate(keys):
        for k2 in keys[i + 1:]:
            if k1 not in R or k2 not in R: continue
            if abs(float(R[k1]["y"][0]) - float(R[k2]["y"][0])) >= 1: continue   # (another deck)
            a1, a2 = R[k1]["r"], R[k2]["r"]; w, h = ov(a1, a2)
            if w <= 0.5 or h <= 0.5: continue
            bad += 1
            d, hk = (k1, k2) if R[k1].get("conn") else (k2, k1) if R[k2].get("conn") else (None, None)
            if d is None or (not R[hk].get("flow") and not R[hk].get("conn")):   # (a connector over a room: it ends at that room)
                if d is not None:
                    dr, hr = R[d]["r"], R[hk]["r"]
                    if R[d]["axis"] == "z":
                        if hr[2] > dr[2]: dr[3] = hr[2]
                        else: dr[2] = hr[3]
                    else:
                        if hr[0] > dr[0]: dr[1] = hr[0]
                        else: dr[0] = hr[1]
                else: print("  rooms overlap:", k1, k2)
                continue
            dr, hr = R[d]["r"], R[hk]["r"]; rr = R[R[d]["door_to"]]["r"]
            run = (2, 3) if R[d]["axis"] == "z" else (0, 1)
            sd = (0, 1) if run == (2, 3) else (2, 3)
            if hr[run[0]] >= dr[run[0]] - 0.6 and hr[run[1]] <= dr[run[1]] + 0.6 and R[hk].get("flow") and \
               hr[sd[0]] >= dr[sd[0]] - 12 and hr[sd[1]] <= dr[sd[1]] + 12:   # (a walkway bit inside the doorway's run: the doorway's)
                del R[hk]; continue
            if R[d]["axis"] == "z":
                lat = min(dr[1], hr[1]) - max(dr[0], hr[0])
                if lat > 4.0:   # (the walkway is across the doorway: the connector ends at it)
                    if abs(dr[2] - rr[3]) < 0.6 or dr[2] >= rr[3] - 0.6: dr[3] = max(dr[2] + 0.6, hr[2])
                    else: dr[2] = min(dr[3] - 0.6, hr[3])
                    if ov(dr, hr)[1] > 0.5: hr[2 if hr[2] < dr[2] else 3] = dr[3] if hr[2] >= dr[2] else dr[2]
                else:
                    if hr[0] < dr[0]: hr[1] = dr[0]
                    else: hr[0] = dr[1]
            else:
                lat = min(dr[3], hr[3]) - max(dr[2], hr[2])
                if lat > 4.0:
                    if dr[0] >= rr[1] - 0.6: dr[1] = max(dr[0] + 0.6, hr[0])
                    else: dr[0] = min(dr[1] - 0.6, hr[1])
                else:
                    if hr[2] < dr[2]: hr[3] = dr[2]
                    else: hr[2] = dr[3]
            if hr[1] - hr[0] < 1.0 or hr[3] - hr[2] < 1.0: del R[hk]
    if not bad: break
left = [(k1, k2) for i, k1 in enumerate(list(R)) for k2 in list(R)[i + 1:] if min(ov(R[k1]["r"], R[k2]["r"])) > 0.5 and abs(float(R[k1]["y"][0]) - float(R[k2]["y"][0])) < 1]
# every room reached from the boarding bay (touching rect edges > 4 u, on one floor, plus the lifts)
def joint(A, B):
    for p1, p2 in ((A[1], B[0]), (A[0], B[1])):
        if abs(p1 - p2) < 0.5 and min(A[3], B[3]) - max(A[2], B[2]) > 4.0: return True
    for p1, p2 in ((A[3], B[2]), (A[2], B[3])):
        if abs(p1 - p2) < 0.5 and min(A[1], B[1]) - max(A[0], B[0]) > 4.0: return True
    return False
fl = lambda k: float(R[k]["y"][0])
st = [k for k in R if R[k].get("label", "").upper() == "HANGAR BAY"][0]
seen = {st}; q = [st]; elev = D["board"]["fleet"].get("elev", [])
while q:
    k = q.pop()
    nb = [k2 for k2 in R if k2 not in seen and abs(fl(k2) - fl(k)) < 1 and joint(R[k]["r"], R[k2]["r"])]
    nb += [k2 for e in elev if k in e["rooms"] for k2 in e["rooms"] if k2 not in seen and k2 in R]
    for k2 in nb: seen.add(k2); q.append(k2)
cut = [R[k]["label"] + " " + k for k in R if k not in seen and not R[k].get("flow") and not R[k].get("conn")]
# v13.410: the other decks' rooms carry the sheet's own kind too (light green = pilot: low roof, pilot-size panels;
# dark green = mech), and a pilot room's doorway is a pilot door. (to_deck_json only knows the main deck's kinds.)
KD = {k.upper(): v for k, v in json.load(open(os.path.join(HERE, "overrides.json")))["kinds"].items()}
for k, v in R.items():
    if v.get("flow") or v.get("conn") or v.get("kind") or k == "sbay" or v.get("lift"): continue
    kd = KD.get(v.get("label", ""), "pilot")
    if kd == "lift": continue
    v["kind"] = kd
    if kd == "pilot": v.update({"pilot": True, "h": 12.0})
for k, v in R.items():
    if v.get("conn") and not v.get("kind") and R.get(v.get("door_to", ""), {}).get("kind") == "pilot":
        v.update({"kind": "pilot", "pilot": True, "h": 12.0, "label": "PILOT DOOR"})
json.dump(D, open(p, "w"), separators=(",", ":"))
print("overlaps left:", left, "\nrooms not reached:", cut)
