#!/usr/bin/env python3
"""All decks stacked in one top view, each deck its own colour at 50 % (owner's Blueprint Rules: "one stacked view of
all decks, each in its own colour"). usage: python3 -I blueprint_stack.py <ship id> -> eng/blender/plan_stack.png"""
import json, os, sys
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from shapely.geometry import Polygon, box
from shapely.ops import unary_union
TR = os.path.dirname(os.path.abspath(__file__)); SID = sys.argv[1]
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json"))); B = CFG.get("blender", {})
order = B.get("order") or list(CFG["panels"].keys())
COLS = ["#e6194b", "#f58231", "#ffe119", "#3cb44b", "#4363d8", "#911eb4", "#46f0f0", "#808000"]
def polys(l):
    o = []
    for P in l:
        g = Polygon(P["outer"], P["holes"]).buffer(0)
        if not g.is_empty: o.append(g)
    return o
fig, ax = plt.subplots(figsize=(16, 11), dpi=110); ax.set_aspect("equal"); ax.axis("off")
for k, dk in enumerate(reversed(order)):          # lowest deck first, top deck drawn last
    d = json.load(open(os.path.join(OUT, "trace_%s.json" % dk))); col = COLS[k % len(COLS)]
    fl = unary_union([q for r in d["rooms"] for q in polys(r["poly"])] + polys(d["ways"]["pilot"]) + polys(d["ways"]["mech"]) + polys(d.get("added_ways", [])))
    for g in getattr(fl, "geoms", [fl]):
        ax.fill(*g.exterior.xy, color=col, alpha=0.28, lw=0)
    for P in polys(d["outline"]):
        for g in getattr(P, "geoms", [P]): ax.plot(*g.exterior.xy, color=col, lw=1.4, alpha=0.9)
    for l in d["lifts"]:
        ax.add_patch(plt.Rectangle(l["min"], l["max"][0] - l["min"][0], l["max"][1] - l["min"][1], fc="none", ec="#000", lw=1.2))
        ax.text(l["max"][0] + 0.5, l["max"][1], l["name"], fontsize=7)
    ax.plot([], [], color=col, lw=6, alpha=0.6, label="%s  (floor z %s m)" % (d["name"], d.get("floor_z")))
ax.legend(loc="lower right", fontsize=8, frameon=True)
ax.set_title("%s - ALL DECKS STACKED (top view, nose up, metres; lifts in black stand in the same spot on every deck)" % SID.replace("_", " ").upper(), fontsize=10)
ax.annotate("NOSE", xy=(0.97, 0.95), xytext=(0.97, 0.82), xycoords="axes fraction", arrowprops=dict(arrowstyle="-|>", color="k"), ha="center")
fig.savefig(os.path.join(OUT, "plan_stack.png"), bbox_inches="tight", facecolor="white")
print("ok")
