#!/usr/bin/env python3
"""After from_grok_sheet.py: ways, cards, the lifts through the decks they stand on, deck names and the game file
(the Imperium capital's finish_sheet.py, made general).
usage (from the repo root): python3 -I tools/trace/finish_grok_sheet.py <ship id>"""
import json, os, subprocess, sys
from shapely.geometry import shape
SID = sys.argv[1]
TR = os.path.dirname(os.path.abspath(__file__))
HERE = os.path.join(TR, "fleet_" + SID, "eng")
REPO = os.path.abspath(os.path.join(TR, "..", ".."))
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
py = lambda *a: subprocess.run([sys.executable, "-I"] + list(a), cwd=REPO, check=True)
# a fresh gameplay start: in at the entry room, the lifts on the main deck
PL = json.load(open(os.path.join(HERE, "plan.json")))["rooms"]
c0 = shape(PL[CFG["entry"]]).representative_point()
G0 = {"entry": {"room": CFG["entry"], "at": [round(c0.x), round(c0.y)]}, "locks": [], "guards": [], "wreck": [], "patrols": [], "targets": {},
      "lifts": [{"room": k, "at": [round(shape(PL[k]).centroid.x), round(shape(PL[k]).centroid.y)]} for k in PL if "Lift" in k]}
json.dump(G0, open(os.path.join(HERE, "gameplay.json"), "w"), indent=1)
json.dump(G0, open(os.path.join(HERE, "gameplay_v1.json"), "w"), indent=1)
py(os.path.join(TR, "fleet_ways.py"), SID)
py(os.path.join(TR, "fleet_formula.py"), SID)
gp = os.path.join(HERE, "gameplay.json"); G = json.load(open(gp))
ORDER = ["lower3", "lower2", "lower", "main", "upper", "upper2", "upper3", "upper4"]   # (v13.422: six-deck ships)
RD = {"main": PL}
for dk in ORDER:
    f_ = os.path.join(HERE, "deck_%s.json" % dk)
    if dk != "main" and os.path.exists(f_): RD[dk] = json.load(open(f_))["rooms"]
G["elevators"] = []
for nm in sorted({k for R_ in RD.values() for k in R_ if "Lift" in k}):   # a shaft joins the decks it stands on
    dks = [dk for dk in ORDER if dk in RD and nm in RD[dk]]
    if len(dks) < 2: continue
    c = shape(RD[dks[0]][nm]).centroid
    G["elevators"].append({"decks": dks, "at": [round(c.x), round(c.y)], "label": nm.upper(), "need": ({d: 3 for d in ("upper2", "upper3", "upper4") if d in dks})})
G["deck_names"] = CFG.get("deck_names", {})
if CFG.get("flip_slope"): G["flip_slope"] = CFG["flip_slope"]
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
st = [k for k in R if R[k].get("label", "").upper() == CFG["entry"].upper()][0]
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
