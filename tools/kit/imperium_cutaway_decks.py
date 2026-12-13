#!/usr/bin/env python3
"""Imperium capital ship: 5 decks greyboxed from the owner's Gemini cutaway (Dec 12, design_dec12/battleship_concept_decks.png).
TRACED from the cutaway (side view): deck order and roles, where each deck starts and ends along the ship, the bulkhead lines
between rooms, the red reactor column that runs through every deck. Art x 838 (nose tip) .. 1482 (stern) = the game's 600 m.
The art's deck HEIGHTS are not to scale (it draws 60 m decks), so decks sit 16 m apart (mech rooms need 12 m walls).
ACROSS the ship (not in the cutaway) the owner's Gemini main-deck plan (owner_gemini_main_deck_plan_dec12.jpg) is the pattern:
a row of big rooms down the middle, an 8 m walkway loop round them, a band of side rooms, a 4 m outer walkway, outer rooms,
grey machinery to the hull. Every room has a door; lifts line up through all decks beside the core.
Outputs tools/kit/imperium_cutaway_decks.json/.glb, _section.png (trace on the art), _plans.png, _iso.png."""
import os, json, numpy as np, trimesh
from shapely.geometry import Polygon, box, Point, LineString, MultiPolygon
from shapely.ops import unary_union
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
ART = os.path.join(ROOT, "tools/trace/fleet_imperium_capital/design_dec12/battleship_concept_decks.png")
G = 4.0; L = 600.0; A0, A1, X0, X1 = 975, 1482, -288.0, 288.0                   # the art's room span (front of D5 .. stern) -> the hull's usable length
def ax2x(a): return round((X0 + (a - A0) * (X1 - X0) / (A1 - A0)) / G) * G       # art px -> ship x (nose -), snapped to the 4 m grid
CORE = (1312, 1385)                                                              # the red reactor column (every deck)
# deck: name, y (m), art start, art end, art bulkheads, band names front -> back ("CORE" = the column band), centre width
DECKS = [
    ("D1 COMMAND", 36, 1180, 1470, [1243], ["Command Bridge", "War Room", "CORE", "Flag Deck / Throne Hall"], 56),
    ("D2 OPERATIONS", 20, 1028, 1482, [1080, 1182, 1240, 1440], ["Fore Sensors", "Operations Center", "Comms", "Intelligence", "CORE", "Security", "Officers' Mess"], 56),
    ("D3 HANGAR & MECH BAY", 4, 1075, 1482, [1235], ["Hangar Bay", "Mech Bay", "CORE", "Mech Workshop"], 72),
    ("D4 REACTOR / ENGINEERING", -12, 1020, 1480, [1100, 1170, 1235], ["Fore Engineering", "Power Distribution", "Engineering", "Engineering Control", "REACTOR CORE", "Engine Room"], 56),
    ("D5 CREW & SUPPORT", -28, 975, 1470, [1025, 1085, 1135, 1235], ["Armory", "Medical Bay", "Mess Hall", "Crew Quarters", "Crew Quarters Aft", "CORE", "Cargo & Supply Hold"], 56),
]
SIDE = {"D1": ["Officer Cabin", "Captain's Office", "Tactical Store", "Signals"], "D2": ["Sensor Room", "Records", "Comms Relay", "Interrogation"],
        "D3": ["Parts Store", "Pilot Ready Room", "Munitions", "Flight Control"], "D4": ["Coolant", "Workshop", "Spares", "Fuse Room"],
        "D5": ["Crew Cabins", "Galley", "Lockers", "Storage"]}
COR_W, SIDE_D, OUT_W, OUT_MAX, HUB_R = 8.0, 24.0, 4.0, 20.0, 22.0
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/imperium_fleet_capital.glb"), force="scene").to_geometry()
m.apply_scale(L / m.extents[2]); m.apply_translation(-m.bounds.mean(0))
def part(g): return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if not q.is_empty]
def big(g): return max(part(g), key=lambda q: q.area)
def clean(g, a=40): return unary_union([q for q in part(g) if q.geom_type == "Polygon" and q.area >= a])
out = []
for name, Y, s0, s1, walls, names, WC in DECKS:
    tag = name.split()[0]
    sec = m.section(plane_origin=[0, Y + 1.5, 0], plane_normal=[0, 1, 0])
    hull = big(unary_union([q for q in (Polygon(e[:, [2, 0]]).buffer(0) for e in sec.discrete if len(e) >= 4) if q.area > 4]))
    hull = Polygon(np.r_[np.array(hull.exterior.coords)[:, :2]])
    inner = big(hull.buffer(-3.0).buffer(-6).buffer(6))
    xa, xb = ax2x(s0), ax2x(s1)
    deck = inner.intersection(box(xa, -500, xb, 500))
    W = max(abs(deck.bounds[1]), abs(deck.bounds[3]))
    cut = sorted(set([ax2x(w) for w in walls] + [ax2x(CORE[0]), ax2x(CORE[1])]))
    edges = [xa] + cut + [xb]
    bands = list(zip(edges[:-1], edges[1:]))
    assert len(bands) == len(names), (tag, len(bands), len(names))
    h = WC / 2; y1 = h + COR_W; y2 = y1 + SIDE_D; y3 = y2 + OUT_W
    rooms, walk = [], []
    def room(poly, nm, kind="room"):
        poly = clean(poly.intersection(deck))
        for q in part(poly):
            if q.area >= 200 and min(q.bounds[2] - q.bounds[0], q.bounds[3] - q.bounds[1]) >= 10:
                rooms.append({"name": nm, "poly": q, "kind": kind})
    cx = [(a + b) / 2 for a, b in bands]
    core_i = names.index("CORE") if "CORE" in names else names.index("REACTOR CORE")
    kx = cx[core_i]
    # walkways: inner loop (8 m) both sides, cross halls (8 m) on every bulkhead out to the outer walkway, outer walkway (4 m)
    walk.append(box(xa, h, xb, y1)); walk.append(box(xa, -y1, xb, -h))
    for x in cut: walk.append(box(x - COR_W / 2, -y3, x + COR_W / 2, y3))
    walk.append(box(xa, y2, xb, y3)); walk.append(box(xa, -y3, xb, -y2))
    walk.append(box(xa - 0, -h, xa + COR_W, h))                                  # fore cross hall joins the two loops
    walk.append(box(xb - COR_W, -h, xb, h))                                      # aft cross hall
    ka, kb = bands[core_i]
    hub = Point(kx, 0).buffer(HUB_R, 48)
    walk.append(box(ka, -h, kb, h).difference(hub))                             # walkway round the column
    lx = kx + HUB_R + 3                                                          # two lifts just aft of the column, same place on every deck
    lifts = [box(lx, 2, lx + 12, 14), box(lx, -14, lx + 12, -2)]
    walkU = clean(unary_union(walk).intersection(deck).difference(unary_union(lifts)))
    # big centre rooms between the cross halls
    for (a, b), nm in zip(bands, names):
        if nm in ("CORE",): continue
        if nm == "REACTOR CORE": room(hub, nm, "reactor"); continue
        room(box(a, -h, b, h).difference(walkU), nm, "big")
    # side rooms (24 m deep) and outer rooms (to the hull, max 20 m), split along the ship every ~24 m between cross halls
    sn = SIDE[tag]; k = 0
    for a, b in bands:
        lo, hi = a + COR_W / 2, b - COR_W / 2
        n = max(1, int(round((hi - lo) / 24)))
        xs = [lo + (hi - lo) * i / n for i in range(n + 1)]
        for i in range(n):
            for sgn in (1, -1):
                ya, yb = (y1, y2) if sgn > 0 else (-y2, -y1)
                p = box(xs[i], ya, xs[i + 1], yb)
                room(p.difference(walkU), sn[k % len(sn)]); k += 1
                oa, ob = (y3, y3 + OUT_MAX) if sgn > 0 else (-y3 - OUT_MAX, -y3)
                room(box(xs[i], oa, xs[i + 1], ob).difference(walkU), sn[(k + 1) % len(sn)]); k += 1
    lifts = [q for q in (big(l.intersection(deck)) if not l.intersection(deck).is_empty else None for l in lifts) if q is not None and q.area > 80]
    # doors: each room opens onto the walkway it shares the longest edge with, at the middle of that edge
    walkall = unary_union([walkU] + lifts)
    for r in rooms:
        sh = r["poly"].buffer(0.05).intersection(walkall.buffer(0.05))
        if sh.is_empty: r["door"] = None; continue
        c = big(sh).centroid; r["door"] = (round(c.x, 1), round(c.y, 1))
    rooms = [r for r in rooms if r["door"]]
    floor = unary_union([walkall] + [r["poly"] for r in rooms])
    pieces = part(floor.buffer(0.1))
    out.append({"name": name, "tag": tag, "y": Y, "hull": hull, "inner": inner, "deck": deck, "walk": walkU, "lifts": lifts,
                "rooms": rooms, "bands": bands, "names": names, "core": (kx, HUB_R), "pieces": len(pieces), "span": (xa, xb), "W": W})
    print("%-26s y %+4d  %4d..%4d m  rooms %3d  lifts %d  walkable pieces %d" % (name, Y, xa, xb, len(rooms), len(lifts), len(pieces)))
# ---------- section trace on the art ----------
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP
from PIL import Image
art = np.asarray(Image.open(ART).convert("RGB"))
fig, ax = plt.subplots(figsize=(20, 7), dpi=90); fig.patch.set_facecolor("#0d1117")
ax.imshow(art[40:290, 820:1500] // 2 + 0, extent=(820, 1500, 290, 40))
floorsY = {"D1": 107, "D2": 130, "D3": 164, "D4": 198, "D5": 232}
topY = {"D1": 78, "D2": 107, "D3": 130, "D4": 164, "D5": 198}
for D, (name, Y, s0, s1, walls, names, WC) in zip(out, DECKS):
    t = D["tag"]; ax.plot([s0, s1], [floorsY[t]] * 2, color="#22c55e", lw=2.5)
    for w in walls + list(CORE):
        if s0 < w < s1: ax.plot([w, w], [topY[t], floorsY[t]], color="#facc15", lw=2)
    ax.plot([s0, s0], [topY[t], floorsY[t]], color="#22c55e", lw=2); ax.plot([s1, s1], [topY[t], floorsY[t]], color="#22c55e", lw=2)
    ax.text(1505, (topY[t] + floorsY[t]) / 2, name, color="white", fontsize=10, va="center")
ax.set_xlim(820, 1640); ax.set_ylim(290, 40); ax.set_axis_off()
ax.set_title("TRACE CHECK: green = deck floors and ends, yellow = bulkheads, over your cutaway (dimmed)", color="white", fontsize=13)
fig.savefig(os.path.join(HERE, "imperium_cutaway_decks_section.png"), facecolor=fig.get_facecolor(), bbox_inches="tight"); plt.close(fig)
# ---------- top plans ----------
COLK = {"big": "#16a34a", "room": "#15803d", "reactor": "#dc2626"}
fig, axs = plt.subplots(5, 1, figsize=(22, 46), dpi=70); fig.patch.set_facecolor("#0d1117")
for ax, D in zip(axs, out):
    ax.set_facecolor("#0d1117")
    ax.add_patch(MP(np.array(D["hull"].exterior.coords), closed=True, fc="#1b222c", ec="#9aa4b2", lw=1.5))
    for q in part(D["deck"]): ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc="#3a4250", ec="none"))
    for q in part(D["walk"]): ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc="#2563eb", ec="white", lw=1.2))
    for q in D["lifts"]: ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc="#facc15", ec="white", lw=1.2)); ax.text(q.centroid.x, q.centroid.y, "LIFT", fontsize=8, ha="center", va="center", fontweight="bold")
    kx, R = D["core"]
    if not any(r["kind"] == "reactor" for r in D["rooms"]): ax.add_patch(plt.Circle((kx, 0), R, fc="#7f1d1d", ec="#ef4444", lw=2)); ax.text(kx, 0, "REACTOR\nCOLUMN", color="white", fontsize=8, ha="center", va="center")
    for r in D["rooms"]:
        q = r["poly"]; ax.add_patch(MP(np.array(q.exterior.coords), closed=True, fc=COLK[r["kind"]], ec="white", lw=1.4))
        bx = q.bounds; c = q.representative_point()
        fs = 10 if r["kind"] != "room" else 6
        ax.text(c.x, c.y, "%s\n%dx%d m" % (r["name"], bx[2] - bx[0], bx[3] - bx[1]), color="white", fontsize=fs, ha="center", va="center", fontweight="bold" if fs > 6 else None)
        ax.plot(*r["door"], "s", color="#ef4444", ms=5)
    xa, xb = D["span"]
    ax.annotate("", xy=(xa, -D["W"] - 8), xytext=(xb, -D["W"] - 8), arrowprops=dict(arrowstyle="<->", color="white"))
    ax.text((xa + xb) / 2, -D["W"] - 16, "%d m" % (xb - xa), color="white", ha="center", fontsize=10)
    ax.set_title("%s   (deck at %+d m, %d rooms, nose left, walkway loop blue, doors red)" % (D["name"], D["y"], len(D["rooms"])), color="white", fontsize=15, loc="left")
    ax.set_xlim(-310, 310); ax.set_ylim(-200, 200); ax.set_aspect("equal"); ax.set_axis_off()
fig.savefig(os.path.join(HERE, "imperium_cutaway_decks_plans.png"), facecolor=fig.get_facecolor(), bbox_inches="tight"); plt.close(fig)
# ---------- 3D greybox: floors + walls with door gaps, decks stacked ----------
def ext(p, hgt, z0, col):
    ms = []
    for q in part(p):
        if q.geom_type != "Polygon" or q.area < 0.05: continue
        t = trimesh.creation.extrude_polygon(q, hgt); t.apply_translation([0, 0, z0]); t.visual.face_colors = np.array(col + [255], np.uint8); ms.append(t)
    return ms
parts, glb = [], []
for D in out:
    z = D["y"]; dp = []
    dp += ext(D["walk"], 0.5, z - 0.5, [60, 110, 210])
    for q in D["lifts"]: dp += ext(q, 0.5, z - 0.5, [220, 190, 40])
    for r in D["rooms"]: dp += ext(r["poly"], 0.5, z - 0.5, [200, 50, 40] if r["kind"] == "reactor" else [70, 150, 90])
    wall_h = 12.0 if D["tag"] == "D3" else 6.0
    lines = [r["poly"].exterior for r in D["rooms"]] + [q.exterior for q in part(unary_union([D["walk"]] + D["lifts"] + [r["poly"] for r in D["rooms"]]))]
    gaps = unary_union([Point(r["door"]).buffer(3.0 if r["kind"] == "room" else 6.0) for r in D["rooms"]])
    w = unary_union([LineString(l.coords).buffer(0.4, cap_style=2, join_style=2) for l in lines]).difference(gaps)
    dp += ext(w, wall_h, z, [205, 210, 220])
    kx, R = D["core"]
    if not any(r["kind"] == "reactor" for r in D["rooms"]): dp += ext(Point(kx, 0).buffer(R - 0.5, 32), 15.5, z - 0.5, [150, 30, 30])
    else: dp += ext(Point(kx, 0).buffer(7, 32), 15.5, z - 0.5, [255, 60, 40])
    parts += dp; glb.append((D["tag"], trimesh.util.concatenate(dp)))
mesh = trimesh.util.concatenate(parts)
sc = trimesh.Scene()
for tg, g in glb: sc.add_geometry(g, node_name="IMP_CAPITAL_" + tg, geom_name=tg)
sc.apply_transform(np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], float))   # z-up -> y-up
sc.export(os.path.join(HERE, "imperium_cutaway_decks.glb"))
json.dump({"source": "design_dec12/battleship_concept_decks.png + owner_gemini_main_deck_plan_dec12.jpg", "grid_m": G, "length_m": L,
           "decks": [{"name": D["name"], "y": D["y"], "span": D["span"], "walkable_pieces": D["pieces"],
                      "rooms": [{"name": r["name"], "kind": r["kind"], "door": r["door"], "poly": [list(map(lambda v: round(v, 2), c)) for c in r["poly"].exterior.coords]} for r in D["rooms"]],
                      "lifts": [[list(map(lambda v: round(v, 2), c)) for c in q.exterior.coords] for q in D["lifts"]],
                      "walk": [[list(map(lambda v: round(v, 2), c)) for c in q.exterior.coords] for q in part(D["walk"])]} for D in out]},
          open(os.path.join(HERE, "imperium_cutaway_decks.json"), "w"))
# ---------- isometric render (decks pulled apart so each reads) ----------
from matplotlib.collections import PolyCollection
def iso(ax, ms, az=-58, el=34):
    a, e = np.radians(az), np.radians(el)
    fwd = np.array([np.cos(e) * np.cos(a), np.cos(e) * np.sin(a), -np.sin(e)]); right = np.cross(fwd, [0, 0, 1]); right /= np.linalg.norm(right); up = np.cross(right, fwd)
    allp = []
    for M in ms:                                                # lowest deck first, so the deck above covers it
        Nn = M.face_normals; vis = Nn @ fwd < 0.05
        tri = M.vertices[M.faces[vis]]; o = np.argsort(-(tri.mean(1) @ fwd)); tri = tri[o]
        P2 = np.stack([tri @ right, tri @ up], -1); Lg = np.array([0.35, 0.55, 0.75]); Lg /= np.linalg.norm(Lg)
        shd = np.clip(Nn[vis][o] @ Lg, 0, 1) * 0.5 + 0.5
        fc = (M.visual.face_colors[vis][o][:, :3] / 255.0 * shd[:, None]).clip(0, 1)
        ax.add_collection(PolyCollection(P2, facecolors=fc, edgecolors="none")); allp.append(P2.reshape(-1, 2))
    P2 = np.concatenate(allp); lo, hi = P2.min(0), P2.max(0); ax.set_xlim(lo[0], hi[0]); ax.set_ylim(lo[1], hi[1]); ax.set_aspect("equal"); ax.set_axis_off()
fig = plt.figure(figsize=(22, 26), dpi=70); fig.patch.set_facecolor("#0d1117")
spread = []
for i, (tg, g) in enumerate(glb):
    g2 = g.copy(); g2.apply_translation([0, 0, (4 - i) * 110 - out[i]["y"]]); spread.insert(0, g2)
a1 = fig.add_axes([0, 0, 1, 0.95]); iso(a1, spread)
for i, D in enumerate(out):
    pass
fig.suptitle("IMPERIUM CAPITAL - 5 DECKS FROM YOUR CUTAWAY (pulled apart; top D1 Command -> bottom D5 Crew). Green rooms, blue walkways, yellow lifts, red reactor column",
             color="white", fontsize=15)
fig.savefig(os.path.join(HERE, "imperium_cutaway_decks_iso.png"), facecolor=fig.get_facecolor()); plt.close(fig)
print("ok", round(os.path.getsize(os.path.join(HERE, "imperium_cutaway_decks.glb")) / 1e6, 2), "MB")
