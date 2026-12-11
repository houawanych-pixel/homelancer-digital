#!/usr/bin/env python3
"""Imperium capital ship MAIN DECK greybox (owner, Dec 11: "we gotta play these rooms ... make the level with the basic
things"). Stage 2 step 1 of the Homelancer Ship Pipeline doc: snapped on the 4 m grid inside the REAL hull slice
(imperium_fleet_capital.glb at the 600 m playable length, deck at +20 m, the fattest part of the body).
Layout (mirrored left/right): an 8 m main transit spine nose to tail; flanking corridors either side joined by cross
halls (loops, so you can circle and flank); blast doors (chokepoints) where cross halls meet the spine; two lift lobbies
on the spine; rooms fill the blocks between corridors, one door each onto a corridor. Walls sit on every grid edge
between walkable and solid or between different rooms, so every piece lines up like a kit.
Outputs tools/kit/imperium_main_deck.json (cells, rooms, doors, lifts), .glb (the walkable greybox) and _plan.png."""
import os, json, numpy as np, trimesh
from shapely.geometry import Polygon, box, Point
from shapely.ops import unary_union
from scipy import ndimage
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
G = 4.0; H = 3.2; DECK_Y = 20.0
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/imperium_fleet_capital.glb"), force="scene").to_geometry()
m.apply_scale(600 / m.extents[2]); m.apply_translation(-m.bounds.mean(0))
s = m.section(plane_origin=[0, DECK_Y + 1.5, 0], plane_normal=[0, 1, 0])
hull = unary_union([q for q in (Polygon(e[:, [2, 0]]).buffer(0) for e in s.discrete if len(e) >= 4) if q.area > 4])
hull = max((hull.geoms if hasattr(hull, "geoms") else [hull]), key=lambda q: q.area)
inner = hull.buffer(-3.0).buffer(-6).buffer(6)                 # 3 m hull wall; thin fins (< 12 m) are machinery, not floor
inner = max((inner.geoms if hasattr(inner, "geoms") else [inner]), key=lambda q: q.area)
# grid: x along the ship (nose -), y across; cell (i, j) covers x0+i*G .. , y = (j - J/2)*G .. (mirrored about y=0)
bx = inner.bounds; x0 = np.floor(bx[0] / G) * G; NI = int(np.ceil((bx[2] - x0) / G)); NJ = 2 * int(np.ceil(max(abs(bx[1]), abs(bx[3])) / G))
def cell_box(i, j): return box(x0 + i * G, (j - NJ / 2) * G, x0 + (i + 1) * G, (j - NJ / 2 + 1) * G)
inside = np.zeros((NI, NJ), bool)
for i in range(NI):
    for j in range(NJ // 2, NJ):                                # build the starboard half, mirror it
        inside[i, j] = inner.contains(cell_box(i, j))
inside[:, :NJ // 2] = inside[:, NJ // 2:][:, ::-1]
lab, n = ndimage.label(inside); inside = lab == 1 + np.argmax(ndimage.sum(inside, lab, range(1, n + 1)))
C = NJ // 2                                                     # the spine is cells C-1, C (8 m), centred on y = 0
kind = np.full((NI, NJ), "", object); kind[inside] = "solid_free"
cols = np.where(inside[:, C - 1] & inside[:, C])[0]; i0, i1 = cols.min() + 1, cols.max() - 1
for i in range(i0, i1 + 1): kind[i, C - 1] = kind[i, C] = "spine"
# flanking corridors: 4 rooms-deep blocks either side; corridor rows at C+4 / C-5 (16 m out), second loop at C+9 / C-10 where wide enough
def mir(j): return NJ - 1 - j
for jr in (C + 4, C + 9):
    for i in range(i0, i1 + 1):
        if inside[i, jr] and inside[i, mir(jr)] and kind[i, jr] == "solid_free":
            kind[i, jr] = kind[i, mir(jr)] = "flank"
# cross halls every 7 cells (28 m), from spine out to the outer flank, mirrored
cross_i = list(range(i0 + 3, i1 - 2, 7))
for i in cross_i:
    for j in range(C + 1, NJ):
        if not inside[i, j]: break
        if kind[i, j] == "solid_free": kind[i, j] = kind[i, mir(j)] = "cross"
        if j >= C + 9: break
# keep only flank cells that touch the network (drop stubs that ran past the last cross hall)
walk = np.isin(kind, ["spine", "flank", "cross"]); l2, n2 = ndimage.label(walk)
main = 1 + np.argmax(ndimage.sum(walk, l2, range(1, n2 + 1))); kind[walk & (l2 != main)] = "solid_free"
# lift lobbies (8 x 8 m) beside the spine at 1/3 and 2/3 of its length, both sides
lifts = []
for f in (0.33, 0.67):
    i = int(i0 + f * (i1 - i0))
    for j0 in (C + 1, C - 3):
        cells = [(i + a, j0 + b) for a in (0, 1) for b in (0, 1)]
        if all(inside[c] for c in cells):
            for c in cells: kind[c] = "lift"
            lifts.append({"cells": cells, "x": x0 + (i + 1) * G, "y": (j0 + 1 - NJ / 2) * G})
# rooms only inside the outer flanking loop (Star Citizen way: the rest of the hull - arms, fins, edges - is machinery)
band = np.zeros((NI, NJ), bool); band[:, mir(C + 9) + 1:C + 9] = True
band[:i0, :] = False; band[i1 + 1:, :] = False
kind[(kind == "solid_free") & ~band] = "machinery"
free = kind == "solid_free"; rl, rn = ndimage.label(free)
room_id = np.full((NI, NJ), -1); rooms = []
for k in range(1, rn + 1):
    cells = np.argwhere(rl == k)
    if len(cells) < 2: continue
    imin, jmin = cells.min(0); imax, jmax = cells.max(0)
    for a in range(imin, imax + 1, 3):
        for b in range(jmin, jmax + 1, 5):
            sub = [tuple(c) for c in cells if a <= c[0] < a + 3 and b <= c[1] < b + 5]
            if len(sub) < 2: continue
            rid = len(rooms)
            for c in sub: room_id[c] = rid; kind[c] = "room"
            rooms.append({"id": rid, "cells": sub})
# one door per room: the room cell edge onto a corridor nearest the room's middle
WALK = ("spine", "flank", "cross", "lift")
doors = []
for r in rooms:
    cand = []
    ci, cj = np.mean([c[0] for c in r["cells"]]), np.mean([c[1] for c in r["cells"]])
    for (i, j) in r["cells"]:
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = i + di, j + dj
            if 0 <= a < NI and 0 <= b < NJ and kind[a, b] in WALK:
                cand.append(((i - ci) ** 2 + (j - cj) ** 2 + (0 if kind[a, b] != "spine" else 0.5), (i, j), (a, b)))
    if cand:
        _, c0, c1 = min(cand); doors.append({"room": r["id"], "from": list(map(int, c0)), "to": list(map(int, c1))}); r["door"] = True
    else:
        r["door"] = False
        for c in r["cells"]: kind[c] = "machinery"; room_id[c] = -1
rooms = [r for r in rooms if r["door"]]
# blast doors (chokepoints) on cross halls where they leave the spine
blast = [(i, C + 1) for i in cross_i if kind[i, C + 1] == "cross"] + [(i, C - 2) for i in cross_i if kind[i, C - 2] == "cross"]
names = ["Mess Hall", "Medical Bay", "Armory", "Security", "Crew Lounge", "Briefing", "Quartermaster", "Comms", "Galley", "Storage", "Workshop", "Med Supply"]
for k, r in enumerate(sorted(rooms, key=lambda r: (abs(np.mean([c[1] for c in r["cells"]]) - C + 0.5), np.mean([c[0] for c in r["cells"]])))):
    r["name"] = names[k % len(names)] + ("" if k < len(names) else " %d" % (k // len(names) + 1))
# ---- checks ----
walkable = np.isin(kind, WALK + ("room",)); lw, nw = ndimage.label(walkable)
door_ok = all(r["door"] for r in rooms)
print("grid %d x %d cells, rooms %d (all with a door: %s), lifts %d, blast doors %d, walkable pieces %d" % (NI, NJ, len(rooms), door_ok, len(lifts), len(blast), nw))
# ---- geometry: floors, edge walls, door frames, lifts (kit style) ----
import importlib.util
spec = importlib.util.spec_from_file_location("kit", os.path.join(HERE, "imperium_kit.py"))
src = open(os.path.join(HERE, "imperium_kit.py")).read().split("PIECES = [")[0]
K = {"__file__": os.path.join(HERE, "imperium_kit.py")}; exec(compile(src, "kit", "exec"), K)
parts = []
def xy(i, j): return x0 + i * G, (j - NJ / 2) * G
door_edges = {(tuple(d["from"]), tuple(d["to"])) for d in doors} | {(tuple(d["to"]), tuple(d["from"])) for d in doors}
blast_set = set(blast)
for i in range(NI):
    for j in range(NJ):
        if not walkable[i, j]: continue
        X, Y = xy(i, j); P = box(X, Y, X + G, Y + G)
        fl = K["floor"](P, seam=G)
        tint = {"spine": [70, 110, 190], "flank": [190, 130, 50], "cross": [190, 130, 50], "lift": [200, 170, 50], "room": [80, 120, 90]}[kind[i, j]]
        for f in fl: f.visual.face_colors = np.array(tint + [255], np.uint8)
        parts += fl
        if kind[i, j] in ("spine",): parts += K["ceiling"](P, axis="x")
        for di, dj, p0, p1, nrm in ((1, 0, (X + G, Y + G), (X + G, Y), (-1, 0)), (-1, 0, (X, Y), (X, Y + G), (1, 0)),
                                    (0, 1, (X, Y + G), (X + G, Y + G), (0, -1)), (0, -1, (X + G, Y), (X, Y), (0, 1))):
            a, b = i + di, j + dj
            nb = kind[a, b] if (0 <= a < NI and 0 <= b < NJ) else ""
            same = (nb in WALK and kind[i, j] in WALK) or (kind[i, j] == "room" and nb == "room" and room_id[a, b] == room_id[i, j])
            if same: continue
            if ((i, j), (a, b)) in door_edges:
                if kind[i, j] == "room": parts += K["wall_with_door"](p0, p1, nrm)
                continue
            if nb in WALK + ("room",) and (kind[i, j] in WALK) and nb == "room": continue   # the room side builds the shared wall
            parts += K["walls"]([(p0, p1, nrm)])
for (i, j) in blast:
    X, Y = xy(i, j)
    for x_a, x_b in ((0.3, 1.95), (2.05, 3.7)):
        parts.append(K["paint"](K["ext"](box(X + x_a, Y + 0.15, X + x_b, Y + 0.45), 2.9), "frame"))
    parts.append(K["paint"](K["ext"](box(X + 0.2, Y, X + 3.8, Y + 0.6).difference(box(X + 0.3, Y + 0.1, X + 3.7, Y + 0.5)), 3.2), "trim"))
for L in lifts:
    cx, cy = L["x"], L["y"]
    sh = box(cx - 1.6, cy - 1.6, cx + 1.6, cy + 1.6).difference(box(cx - 1.4, cy - 1.4, cx + 1.4, cy + 1.4)).difference(box(cx - 0.7, cy - 1.7, cx + 0.7, cy - 1.3) if cy > 0 else box(cx - 0.7, cy + 1.3, cx + 0.7, cy + 1.7))
    parts.append(K["paint"](K["ext"](sh, 3.4), "lift"))
mesh = trimesh.util.concatenate([p for p in parts if p is not None])
hull_line = trimesh.load_path(np.c_[np.array(hull.exterior.coords), np.zeros(len(hull.exterior.coords))])
scene = trimesh.Scene(); scene.add_geometry(mesh, node_name="IMP_CAPITAL_MAIN_DECK", geom_name="main_deck")
scene.apply_transform(np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], float))
scene.export(os.path.join(HERE, "imperium_main_deck.glb"))
json.dump({"grid_m": G, "deck_y": DECK_Y, "x0": x0, "NI": NI, "NJ": NJ, "kind": kind.tolist(), "rooms": [{"id": r["id"], "name": r["name"], "cells": [list(map(int, c)) for c in r["cells"]]} for r in rooms],
           "doors": doors, "lifts": [{"cells": [list(map(int, c)) for c in L["cells"]], "x": L["x"], "y": L["y"]} for L in lifts], "blast_doors": [list(map(int, b)) for b in blast]},
          open(os.path.join(HERE, "imperium_main_deck.json"), "w"))
# ---- plan image: clean top view with the real hull, dimensions, legend ----
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP, Rectangle
fig, ax = plt.subplots(figsize=(26, 12), dpi=90); fig.patch.set_facecolor("#0d1117"); ax.set_facecolor("#0d1117")
ax.add_patch(MP(np.array(hull.exterior.coords), closed=True, fc="#1b222c", ec="#9aa4b2", lw=2))
CK = {"machinery": "#3a4250", "spine": "#3b82f6", "flank": "#f59e0b", "cross": "#f59e0b", "lift": "#facc15", "room": "#22c55e"}
for i in range(NI):
    for j in range(NJ):
        k = kind[i, j]
        if k in CK: X, Y = xy(i, j); ax.add_patch(Rectangle((X, Y), G, G, fc=CK[k], ec="none", alpha=0.85 if k not in ("room", "machinery") else 0.6))
for i in range(NI):                                               # walls as white lines on grid edges
    for j in range(NJ):
        if not walkable[i, j]: continue
        X, Y = xy(i, j)
        for di, dj, seg in ((1, 0, [(X + G, Y), (X + G, Y + G)]), (0, 1, [(X, Y + G), (X + G, Y + G)]), (-1, 0, [(X, Y), (X, Y + G)]), (0, -1, [(X, Y), (X + G, Y)])):
            a, b = i + di, j + dj; nb = kind[a, b] if (0 <= a < NI and 0 <= b < NJ) else ""
            same = (nb in WALK and kind[i, j] in WALK) or (kind[i, j] == "room" and nb == "room" and room_id[a, b] == room_id[i, j])
            if same or ((i, j), (a, b)) in door_edges: continue
            ax.plot(*zip(*seg), color="white", lw=1.4)
for d in doors:
    (i, j), (a, b) = d["from"], d["to"]; X, Y = xy(i, j)
    cxp, cyp = X + G / 2 + (a - i) * G / 2, Y + G / 2 + (b - j) * G / 2
    ax.plot(cxp, cyp, "s", color="white", ms=4)
for (i, j) in blast:
    X, Y = xy(i, j); ax.add_patch(Rectangle((X, Y + 1.6), G, 0.8, fc="#ef4444", ec="none"))
for r in rooms:
    cs = np.array(r["cells"]); X, Y = xy(cs[:, 0].mean() + 0.5, cs[:, 1].mean() + 0.5)
    w = (cs[:, 0].max() - cs[:, 0].min() + 1) * G; h = (cs[:, 1].max() - cs[:, 1].min() + 1) * G
    ax.text(X, Y, "%dx%d" % (w, h), color="white", fontsize=6, ha="center", va="center")
for L in lifts: ax.text(L["x"], L["y"], "LIFT", color="black", fontsize=7, ha="center", va="center", fontweight="bold")
b = hull.bounds
ax.annotate("", xy=(b[0], b[1] - 8), xytext=(b[2], b[1] - 8), arrowprops=dict(arrowstyle="<->", color="white"))
ax.text((b[0] + b[2]) / 2, b[1] - 14, "%d m" % round(b[2] - b[0]), color="white", ha="center", fontsize=11)
ax.annotate("", xy=(b[2] + 8, b[1]), xytext=(b[2] + 8, b[3]), arrowprops=dict(arrowstyle="<->", color="white"))
ax.text(b[2] + 12, 0, "%d m" % round(b[3] - b[1]), color="white", va="center", rotation=90, fontsize=11)
ax.text(b[0], b[3] + 10, "IMPERIUM CAPITAL - MAIN DECK GREYBOX (4 m grid, real hull at +20 m, nose left).  Blue = transit spine 8 m.  Orange = flanking loops / cross halls 4 m.  "
        "Red = blast doors.  Yellow = lifts.  Green = rooms (one door each).  Grey = machinery.  %d rooms, %d lifts." % (len(rooms), len(lifts)), color="white", fontsize=11)
ax.set_xlim(b[0] - 12, b[2] + 24); ax.set_ylim(b[1] - 22, b[3] + 18); ax.set_aspect("equal"); ax.set_axis_off()
fig.savefig(os.path.join(HERE, "imperium_main_deck_plan.png"), facecolor=fig.get_facecolor(), bbox_inches="tight")
print("ok", round(os.path.getsize(os.path.join(HERE, "imperium_main_deck.glb")) / 1e6, 2), "MB")
