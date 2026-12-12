#!/usr/bin/env python3
"""Imperium Capital: break up the one straight MECH HALL slab (owner Dec 11: "go ahead" on turns, side loops and
blast doors). Runs on eng/plan.json before finish_sheet.py's later steps; the sheet's original plan is kept as
eng/plan_sheet.json. Idempotent: does nothing once "Mech Hall" is gone.

Fore to aft (plan px, 10 px = 1 m; the old hall was x 459-601, y 241-711):
  MECH HALL FORE    full width, off the Launch Lock (keeps the starboard pilot door at y 274)
  MECH LOOP PORT /  two lanes either side of a solid machinery block (cover, flanking loop)
  MECH LOOP STBD    (keeps the starboard pilot door at y 405)
  MECH HALL MID     a chicane: pinched in from starboard, so the line of sight down the ship breaks
  MECH HALL AFT     full width into the hangar side (keeps the pilot doors at y 582 / 671 / 689)
Every joint is a door (chokepoints); none needs a card. All side doors on the old hall stay where they were."""
import json, os, shutil
from shapely.geometry import box, mapping

HERE = os.path.dirname(os.path.abspath(__file__))
P_PATH = os.path.join(HERE, "plan.json")
P = json.load(open(P_PATH))
if "Mech Hall" not in P["rooms"]:
    print("mech hall already split")
    raise SystemExit(0)
shutil.copyfile(P_PATH, os.path.join(HERE, "plan_sheet.json"))
X0, X1 = 458.9, 601.0
ISL0, ISL1 = 512.0, 548.0      # the machinery block between the loop lanes (3.6 m: cover a mech can hide behind)
GAP = 1.5                      # same seam the sheet leaves between rooms (the wall goes in it)
Y = [241.55, 336.0, 470.0, 577.0, 711.35]
rooms = {
    "Mech Hall Fore": box(X0, Y[0], X1, Y[1] - GAP),
    "Mech Loop Port": box(X0, Y[1], ISL0, Y[2] - GAP),
    "Mech Loop Starboard": box(ISL1, Y[1], X1, Y[2] - GAP),
    "Mech Hall Mid": box(X0, Y[2], 572.0, Y[3] - GAP),
    "Mech Hall Aft": box(X0, Y[3], X1, Y[4]),
}
del P["rooms"]["Mech Hall"]
for k, v in rooms.items():
    P["rooms"][k] = mapping(v)
mid = lambda a, b: round((a + b) / 2.0, 1)
P["doors"] += [
    [mid(X0, ISL0), Y[1] - GAP / 2, "h"], [mid(ISL1, X1), Y[1] - GAP / 2, "h"],       # fore -> both loop lanes
    [mid(X0, ISL0), Y[2] - GAP / 2, "h"], [mid(ISL1, 572.0), Y[2] - GAP / 2, "h"],    # both lanes -> mid
    [mid(X0, 572.0), Y[3] - GAP / 2, "h"],                                             # mid -> aft (the chokepoint)
]
json.dump(P, open(P_PATH, "w"), indent=1)
print("mech hall split into", list(rooms))
