#!/usr/bin/env python3
"""Imperium Capital: the owner's 5-deck stack sheet (Dec 8 2026, "IMPERIUM CAPITAL WARSHIP - DECK STACK", top view,
nose right) -> eng/plan.json (main deck) + eng/deck_<upper2|upper|lower|lower2>.json + source.jpg, in this ship's
source frame (nose up, mirror line x = AX, 10 px = 1 m).

How: the sheet's colours are its legend (dark green = mech room, light green = people room, dark blue = mech walkway,
light blue = people walkway, yellow = lift, orange = reactor). Every coloured piece is one room / walkway; the thin
outlines between pieces are given to the nearest piece so pieces touch. The game's rooms are boxes, so each room is its
biggest inside box; the walkways keep their real outline. Doors go where a room box meets a walkway (or a mech room,
lobby or lift meets its neighbour). Names were read off the sheet (tesseract + checked by eye).
usage: python3 from_sheet.py <sheet.png>"""
import json, os, sys
import cv2, numpy as np
from scipy import ndimage as ndi
from shapely.geometry import Polygon, box, mapping, Point
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
TR = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, TR)
import planlib

SHEET = sys.argv[1]
PANELS = {"upper2": 761, "upper": 1467, "main": 2173, "lower": 2879, "lower2": 3585}
PH = 696
K = 1.45            # source px per sheet px (Hangar Bay ~22 x 33 m, the old main deck's scale)
COL = {"mroom": (30, 122, 62), "proom": (176, 222, 142), "mway": (26, 68, 150), "pway": (150, 196, 240), "lift": (245, 204, 60), "reactor": (246, 150, 40)}   # (the sheet colours, measured)
GHOST = (210, 212, 226)
T = planlib.T

NAMES = {
 "main": {0: "Hangar Bay", 1: "Engine Room", 2: "Launch Lock", 3: "Mech Hall", 4: "Tool Crib", 5: "Gym", 6: "Suit Lockers", 7: "Workshop",
          8: "Security Post", 9: "Flight Control", 10: "Parts Storage", 11: "Supply Room", 12: "Airlock Vestibule (aft port)", 13: "Spares Store",
          14: "Sensor Room", 15: "Damage Control", 16: "Watch Office", 17: "Armory", 18: "Barracks", 19: "Mech Tech Office", 20: "Brig Checkpoint",
          21: "Prow Sensors", 22: "Damage Locker Annex", 23: "Galley Annex", 24: "Damage Locker", 25: "Pilot Lounge", 26: "Ready Room",
          27: "Maint Closet", 28: "Airlock Vestibule (aft starboard)", 29: "Med Station", 30: "Head", 31: "Locker Room", 32: "Storage"},
 "upper": {4: "Observation (port)", 5: "Observation Nook (port)", 6: "Galley", 7: "CIC", 8: "Crew Bunks (port)", 9: "Medbay",
           10: "Crew Quarters (port)", 11: "Officers Stair (port)", 12: "Crew Quarters Aft", 13: "Crew Quarters (starboard)",
           14: "Crew Bunks (starboard)", 15: "Mess Hall", 16: "Surgery", 17: "Officers Stair (starboard)", 18: "Comms Room",
           19: "Observation (starboard)", 20: "Observation Nook (starboard)"},
 "upper2": {2: "Briefing Room", 3: "Sensor Closet", 4: "Sensors (port)", 5: "Sensors (starboard)", 6: "Wardroom"},
 "lower": {0: "Vehicle Bay", 1: "Cargo Hold A", 2: "Aft Thruster Bay", 3: "Gun Battery (port)", 4: "Thruster Maint (port)",
           5: "Detention Block (port)", 6: "Weapon Control", 7: "Airlock Vestibule (fore port)", 8: "Guard Post (port)",
           9: "Guard Post (starboard)", 10: "Detention Block (starboard)", 11: "Fire Control", 12: "Airlock Vestibule (fore starboard)",
           13: "Thruster Maint (starboard)", 14: "Gun Battery (starboard)"},
 "lower2": {1: "Cargo Hold B", 5: "Coolant Radiator (port)", 6: "Ammo Locker (port)", 7: "Radiator Access (port)", 8: "Airlock Vestibule (port)",
            9: "Coolant Plant (port)", 10: "Magazine (port)", 11: "Coolant Pump (port)", 12: "Engineering (port)", 13: "Engineering (starboard)",
            14: "Coolant Pump (starboard)", 15: "Magazine (starboard)", 16: "Coolant Plant (starboard)", 17: "Airlock Vestibule (starboard)",
            18: "Ammo Locker (starboard)", 19: "Radiator Access (starboard)", 20: "Coolant Radiator (starboard)"},
}
LOBBIES = {"upper2": {0, 1}, "upper": {0, 1, 2, 3}, "lower2": {0, 2, 3, 4}}
EXTRA_WAYS = {"lower2": [(415, 249, 474, 271), (415, 424, 474, 446), (398, 285, 431, 312), (398, 384, 431, 411),
                         (770, 178, 785, 200), (770, 496, 785, 518), (328, 112, 368, 136), (328, 560, 368, 584)],
              "lower": [(506, 215, 560, 237), (506, 460, 560, 482), (555, 128, 580, 150), (555, 547, 580, 569)]}   # x0, y0, x1, y1 on the deck panel
REACTOR_NAME = {"main": "Reactor Core", "lower": "Reactor Core Lower Ring", "lower2": "Reactor Core Base"}

img = cv2.cvtColor(cv2.imread(SHEET), cv2.COLOR_BGR2RGB).astype(int)

def near(a, c, tol): return np.abs(a - np.array(c)).sum(2) < tol

def max_rect(m):
    """biggest axis-aligned rectangle of True cells: (x0, y0, x1, y1) inclusive-exclusive"""
    h, w = m.shape; hist = np.zeros(w, int); best = (0, None)
    for y in range(h):
        hist = np.where(m[y], hist + 1, 0)
        st = []
        for x in range(w + 1):
            cur = hist[x] if x < w else 0
            s = x
            while st and st[-1][1] >= cur:
                s, hh = st.pop()
                a = hh * (x - s)
                if a > best[0]: best = (a, (s, y - hh + 1, x, y + 1))
            st.append((s, cur))
    return best[1]

# ---- the frame, from the main deck panel's ghost hull
pan = img[PANELS["main"]:PANELS["main"] + PH]
hullm = near(pan, GHOST, 26) | sum(near(pan, c, 60) for c in COL.values()).astype(bool)
hullm = ndi.binary_closing(hullm, iterations=3); hullm = ndi.binary_fill_holes(hullm)
lab, n = ndi.label(hullm); big = 1 + int(np.argmax(ndi.sum(hullm, lab, range(1, n + 1)))); hullm = lab == big
ys, xs = np.where(hullm)
NOSE, TAIL = xs.max(), xs.min(); CYS = (ys.min() + ys.max()) / 2.0
SW = int((ys.max() - ys.min()) * K) + 80; SH = int((NOSE - TAIL) * K) + 80
AX = SW / 2.0; Y0 = 40.0
def to_src(x, y): return (AX + K * (y - CYS), Y0 + K * (NOSE - x))
def poly_src(cnt): return Polygon([to_src(float(x), float(y)) for x, y in cnt])
def rect_src(r):   # sheet rect (x0, y0, x1, y1) -> source box
    (ax, ay), (bx, by) = to_src(r[0], r[1]), to_src(r[2], r[3])
    return box(min(ax, bx), min(ay, by), max(ax, bx), max(ay, by))
cnts, _ = cv2.findContours(hullm.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
HULL = poly_src(cv2.approxPolyDP(max(cnts, key=cv2.contourArea), 1.2, True)[:, 0]).buffer(0)
print("frame: sheet nose %d tail %d centre %.1f -> source %d x %d, AX %.1f" % (NOSE, TAIL, CYS, SW, SH, AX))

def deck(dk):
    y0 = PANELS[dk]; pan = img[y0:y0 + PH]
    masks = {c: ndi.binary_opening(near(pan, v, 45), iterations=1) for c, v in COL.items()}   # (the same masks as the id sheets)
    L = np.zeros(pan.shape[:2], int); info = {}; nid = 0
    def add(m, kind, name):
        nonlocal nid
        nid += 1; L[m & (L == 0)] = nid; info[nid] = (kind, name); return nid
    # the same component order as the id sheets (comps.py): mroom, proom, ...
    j = 0; order = []
    for cls in ("mroom", "proom", "mway", "pway", "lift", "reactor"):
        lab, n = ndi.label(masks[cls])
        for i in range(1, n + 1):
            cm = lab == i
            if cm.sum() < 60: continue
            order.append((j, cls, cm)); j += 1
    for (x0_, y0_, x1_, y1_) in EXTRA_WAYS.get(dk, []):   # (catwalks the sheet is missing, painted in as walkway)
        order.append((j, "pway", np.pad(np.ones((y1_ - y0_, x1_ - x0_), bool), ((y0_, PH - y1_), (x0_, pan.shape[1] - x1_))))); j += 1
    lifts_m = np.zeros_like(masks["lift"]); reac = np.zeros_like(masks["lift"])
    for j, cls, cm in order:
        if cls in ("mroom", "proom"):
            cm = ndi.binary_fill_holes(cm)
            if j in LOBBIES.get(dk, ()): add(cm, "lobby", None)
            else:
                nm = NAMES.get(dk, {}).get(j)
                if nm is None: print("  ! %s comp %d (%s) has no name, skipped" % (dk, j, cls)); continue
                add(cm, cls, nm)
        elif cls in ("mway", "pway"):
            if cls == "mway" and ndi.distance_transform_edt(cm).max() < 4.5: continue   # (a thin dark-blue line is a mech wall with door ticks, not a walkway)
            holes = ndi.binary_fill_holes(cm) & ~cm
            hl, hn = ndi.label(holes)
            for i in range(1, hn + 1):
                if (hl == i).sum() < 260: cm = cm | (hl == i)
            add(cm, cls, None)
        elif cls == "lift": lifts_m |= cm
        else: reac |= cm
    LIFTS = []
    if lifts_m.any():   # (each lift's X splits it into triangles: a lift is the box round one cluster)
        cl, cn = ndi.label(ndi.binary_dilation(lifts_m, iterations=4))
        for i in range(1, cn + 1):
            yy, xx = np.where(cl == i)
            if len(xx) < 200: continue
            m = np.zeros_like(lifts_m); m[yy.min() + 3:yy.max() - 2, xx.min() + 3:xx.max() - 2] = True
            LIFTS.append(add(m, "lift", None))
    if reac.sum() > 400 and dk in REACTOR_NAME:
        r = ndi.binary_fill_holes(ndi.binary_closing(reac, iterations=3)); add(r, "reactor", REACTOR_NAME[dk])
    if dk == "upper":   # the BRIDGE DOME WELL (dashed ring at panel 742,348, r 40) is the bridge: a room that walkway runs into
        yy_, xx_ = np.ogrid[:L.shape[0], :L.shape[1]]
        disk = (xx_ - 742) ** 2 + (yy_ - 348) ** 2 <= 34 ** 2
        nid += 1; L[disk] = nid; info[nid] = ("proom", "Bridge")
    # the outlines between pieces belong to the nearest piece (up to 5 px), so the pieces touch
    dist, (iy, ix) = ndi.distance_transform_edt(L == 0, return_indices=True)
    grow = (L == 0) & (dist <= 5)
    L[grow] = L[iy[grow], ix[grow]]
    # name the lifts and lobbies by where they sit (A aft-top, B fore-top, C aft-bottom, D fore-bottom, as the sheet)
    lc = {i: ndi.center_of_mass(L == i) for i in LIFTS}
    if lc:
        xs_ = sorted(set(round(c[1] / 40) for c in lc.values()))
        for i, (cy, cx) in lc.items():
            fore = round(cx / 40) == max(xs_); top = cy < CYS
            info[i] = ("lift", "Lift " + {(False, True): "A", (True, True): "B", (False, False): "C", (True, False): "D"}[(fore, top)])
    for i, (kind, nm) in list(info.items()):
        if kind == "lobby":
            cy, cx = ndi.center_of_mass(L == i)
            near_l = min(lc, key=lambda q: (lc[q][0] - cy) ** 2 + (lc[q][1] - cx) ** 2)
            info[i] = ("mroom", "Lobby " + info[near_l][1][-1])
    rooms, halls, kinds = {}, [], {}
    for i, (kind, nm) in info.items():
        m = L == i
        if kind in ("mway", "pway"):
            cnts, _ = cv2.findContours(m.astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
            for c in cnts:
                if cv2.contourArea(c) < 40: continue
                p = poly_src(cv2.approxPolyDP(c, 1.0, True)[:, 0])
                if p.is_valid and p.area > 0: halls.append(p)
                else: halls.append(p.buffer(0))
            continue
        r = max_rect(m)
        if r is None: continue
        g = rect_src(r)
        if nm == "Bridge Dome": pass
        rooms[nm] = g
        kinds[nm] = {"mroom": "mech", "proom": "pilot", "lift": "lift", "reactor": "mech"}[kind]
    # doors from the sheet itself: where two pieces touch. A room's box sits inside its piece, so a short connector
    # (part of the walkway) runs from the touching edge to the box side, with the door on the box side.
    rid = {info[i][1]: i for i in info if info[i][1] in rooms}
    hall_ids = {i for i in info if info[i][0] in ("mway", "pway")}
    mechish = lambda nm: kinds.get(nm) in ("mech", "lift")
    up, dn, lf, rt = L[:-1, :] != L[1:, :], None, None, None
    contacts = {}
    for (a, b) in ((L[:-1, :], L[1:, :]), (L[:, :-1], L[:, 1:])):
        m = (a != b) & (a > 0) & (b > 0)
        yy, xx = np.where(m)
        for y_, x_, i1, i2 in zip(yy, xx, a[m], b[m]):
            k = (min(i1, i2), max(i1, i2)); contacts.setdefault(k, []).append((x_, y_))
    doors, conns = [], []
    def side_of(g, p, other):   # the box side facing the other piece: its door looks out onto that piece
        x0, y0_, x1, y1 = g.bounds; px, py = p
        dd = planlib.DOOR / 2 + T
        cl = lambda v, lo, hi: min(max(v, lo + dd), hi - dd)
        cands = [(cl(px, x0, x1), y0_, "h", 0, -1), (cl(px, x0, x1), y1, "h", 0, 1), (x0, cl(py, y0_, y1), "v", -1, 0), (x1, cl(py, y0_, y1), "v", 1, 0)]
        def looks(c):
            for k_ in (5, 8, 12, 16):
                qx, qy = c[0] + c[3] * k_, c[1] + c[4] * k_
                bx, by = int(round(NOSE - (qy - 40) / K)), int(round((qx - AX) / K + CYS))
                if 0 <= by < L.shape[0] and 0 <= bx < L.shape[1] and L[max(by - 2, 0):by + 3, max(bx - 2, 0):bx + 3].__eq__(other).any(): return True
            return False
        good = [c for c in cands if looks(c)] or cands
        c = min(good, key=lambda c: (c[0] - px) ** 2 + (c[1] - py) ** 2)
        return (c[0], c[1], c[2])
    has_hall = set()
    for (i1, i2), pts in contacts.items():
        for a_, b_ in ((i1, i2), (i2, i1)):
            if info[a_][1] in rooms and b_ in hall_ids and len(pts) >= 6: has_hall.add(a_)
    for (i1, i2), pts in sorted(contacts.items(), key=lambda kv: -len(kv[1])):
        if len(pts) < 6: continue
        n1, n2 = info[i1][1], info[i2][1]
        r1, r2 = n1 in rooms and i1 not in hall_ids, n2 in rooms and i2 not in hall_ids
        if not (r1 or r2): continue
        if r1 and r2:   # room to room: mech rooms, lifts and lobbies open into each other; a people room only if it has no walkway
            if not ((mechish(n1) and mechish(n2)) or "Lift" in n1 or "Lift" in n2 or i1 not in has_hall or i2 not in has_hall): continue
        P = np.array(pts, float); c = P.mean(0)
        p = P[np.argmin(((P - c) ** 2).sum(1))]
        ps = to_src(float(p[0]), float(p[1]))
        ends = []
        for ok, nm, oth in ((r1, n1, i2), (r2, n2, i1)):
            if ok:
                q = side_of(rooms[nm], ps, oth); doors.append([round(q[0], 1), round(q[1], 1), q[2]]); ends.append(q)
            else: ends.append((ps[0], ps[1], ends[0][2] if ends else "h"))
        (ax_, ay_, o_), (bx_, by_, _) = ends[0], ends[1]
        w_ = planlib.DOOR / 2 + T
        if o_ == "h": cb = box(min(ax_, bx_) - w_, min(ay_, by_) - 1, max(ax_, bx_) + w_, max(ay_, by_) + 1)
        else: cb = box(min(ax_, bx_) - 1, min(ay_, by_) - w_, max(ax_, bx_) + 1, max(ay_, by_) + w_)
        conns.append(cb)
    rb = unary_union([g for g in rooms.values()])
    halls = halls + [c_.difference(rb) for c_ in conns]
    halls = [unary_union([h.buffer(1.5, join_style=2) for h in halls]).buffer(-1.5, join_style=2).difference(rb)]   # (touching walkways are one floor)
    halls = [q for h in halls for q in getattr(h, "geoms", [h]) if q.area > 30]
    uniq = []
    for d in doors:
        if not any(abs(d[0] - e[0]) < 12 and abs(d[1] - e[1]) < 12 and d[2] == e[2] for e in uniq): uniq.append(d)
    # clean walkway edges: straighten the traced outline and drop slivers (they become thin rects that overlap the doors')
    hs = unary_union(halls).simplify(1.5).buffer(0).buffer(-1.5, join_style=2).buffer(1.5, join_style=2)
    halls = [q for q in getattr(hs, "geoms", [hs]) if q.area > 30]
    rb = unary_union(list(rooms.values()))
    hs = unary_union(halls).difference(rb)
    halls = [q for q in getattr(hs, "geoms", [hs]) if q.area > 30]
    # slide each door along its wall to where the whole doorway looks straight out onto walkway (or the next room),
    # so the game's door connector runs straight across and never through a walkway
    hu = unary_union(halls)
    fixed = []
    for x, y, o in uniq:
        own = [n for n, g in rooms.items() if g.buffer(0.6).contains(Point(x, y)) and not g.buffer(-0.6).contains(Point(x, y))]
        if not own: fixed.append([x, y, o]); continue
        g = rooms[own[0]]; x0, y0_, x1, y1 = g.bounds
        sgn = (1 if abs(y - y1) < abs(y - y0_) else -1) if o == "h" else (1 if abs(x - x1) < abs(x - x0) else -1)
        others = unary_union([hu] + [rooms[n] for n in rooms if n != own[0]])
        dd = planlib.DOOR / 2 + T
        lo, hi = ((x0, x1) if o == "h" else (y0_, y1))
        best = None
        t0 = x if o == "h" else y
        for t in np.arange(lo + dd, hi - dd + 0.01, 1.0):
            hit = 0; tot = 0
            for u in np.linspace(-planlib.DOOR / 2, planlib.DOOR / 2, 5):
                for dpt in (2, 5, 8, 11):
                    q = Point(t + u, y + sgn * dpt) if o == "h" else Point(x + sgn * dpt, t + u)
                    tot += 1; hit += others.contains(q)
            sc = (hit / tot, -abs(t - t0))
            if best is None or sc > best[0]: best = (sc, t)
        if best and best[0][0] >= 0.99:
            t = best[1]; fixed.append([round(t, 1), y, o] if o == "h" else [x, round(t, 1), o])
        else: fixed.append([x, y, o]); print("  ! %s door at %.0f,%.0f looks onto nothing" % (own[0], x, y))
    uniq = fixed
    # v13.409 (owner's room art: angled armoured corners, not boxes): every room's corners are cut at 45 deg, as far as
    # its doors allow (a door keeps T clear of the cut); lifts stay square (the car)
    for nm, g in list(rooms.items()):
        if kinds.get(nm) == "lift": continue
        x0, y0_, x1, y1 = g.bounds; w, h = x1 - x0, y1 - y0_
        cmax = min(16.0, 0.14 * min(w, h))
        if cmax < 3: continue
        cut = []
        for cx_, cy_, sx, sy in ((x0, y0_, 1, 1), (x1, y0_, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)):
            c = cmax
            for dx, dy, o in uniq:
                if o == "h" and abs(dy - cy_) < 1.5 and x0 - 1 <= dx <= x1 + 1: c = min(c, abs(dx - cx_) - planlib.DOOR / 2 - T)
                if o == "v" and abs(dx - cx_) < 1.5 and y0_ - 1 <= dy <= y1 + 1: c = min(c, abs(dy - cy_) - planlib.DOOR / 2 - T)
            cut.append(max(0.0, c))
        pts = []
        for (cx_, cy_, sx, sy), c in zip(((x0, y0_, 1, 1), (x1, y0_, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)), cut):
            if c < 2: pts.append((cx_, cy_))
            elif sx == sy: pts += [(cx_, cy_ + sy * c), (cx_ + sx * c, cy_)]
            else: pts += [(cx_ + sx * c, cy_), (cx_, cy_ + sy * c)]
        rooms[nm] = Polygon(pts).buffer(0)
    lifts = [list(map(lambda v: round(v, 1), rooms[n].centroid.coords[0])) for n in rooms if kinds[n] == "lift"]
    return rooms, halls, uniq, kinds, lifts

class _S: pass
src_img = None
allkinds = {}
out = {}
for dk in PANELS:
    rooms, halls, doors, kinds, lifts = deck(dk)
    allkinds.update(kinds)
    out[dk] = (rooms, halls, doors, kinds, lifts)
    print(dk, "rooms", len(rooms), "halls", len(halls), "doors", len(doors), "lifts", sorted(n for n in rooms if kinds[n] == "lift"))

# source.jpg: the sheet's main deck turned into this frame (the in-game map's picture)
M = cv2.getAffineTransform(np.float32([[NOSE, CYS], [NOSE, CYS + 100], [NOSE - 100, CYS]]),
                           np.float32([to_src(NOSE, CYS), to_src(NOSE, CYS + 100), to_src(NOSE - 100, CYS)]))
srcpic = cv2.warpAffine(cv2.imread(SHEET)[PANELS["main"]:PANELS["main"] + PH], M, (SW, SH), flags=cv2.INTER_CUBIC, borderValue=(240, 228, 226))
cv2.imwrite(os.path.join(HERE, "..", "source.jpg"), srcpic, [cv2.IMWRITE_JPEG_QUALITY, 90])

def write(dk, rooms, halls, doors, lifts, start):
    S = planlib.Ship("imperium_capital", HERE, os.path.join(HERE, "..", "source.jpg"), AX, rooms, halls, [tuple(d) for d in doors], start=start, center_y=SH / 2.0)
    floor, walls = planlib.build(S)
    starts = [start] + [tuple(int(v) for v in l) for l in lifts]   # (a deck counts as reached from any of its lifts)
    ok = set()
    for st_ in starts:
        ok |= {k for k, v in planlib.reach(S, floor, walls, st_).items() if v}
    bad = [k for k in rooms if k not in ok]
    base = {"ship": "imperium_capital", "units": "source px", "px_per_m": planlib.PX_PER_M, "thickness": T, "door": planlib.DOOR,
            "mirror_x": AX, "start": list(start), "rooms": {k: mapping(g) for k, g in rooms.items()}, "halls": [mapping(h) for h in halls],
            "center_y": SH / 2.0, "diag": [], "doors": doors, "proposed_doors": [], "floor": mapping(floor), "walls": mapping(walls)}
    if dk == "main":
        json.dump(base, open(os.path.join(HERE, "plan.json"), "w"))
        planlib.draw(S, floor, walls, os.path.join(HERE, "plan.png"), os.path.join(HERE, "plan_on_map.jpg"))
    else:
        base.update({"deck": dk, "level": {"upper2": 2, "upper": 1, "lower": -1, "lower2": -2}[dk], "proposed": False, "lifts": lifts,
                     "hull": mapping(HULL), "check_failures": [], "source": "owner deck stack sheet, Dec 8 2026"})
        json.dump(base, open(os.path.join(HERE, "deck_%s.json" % dk), "w"))
        planlib.draw(S, floor, walls, os.path.join(HERE, "deck_%s.png" % dk), os.path.join(HERE, "deck_%s_on_map.jpg" % dk))
    return bad

report = {}
for dk, (rooms, halls, doors, kinds, lifts) in out.items():
    if dk == "main": st = rooms["Hangar Bay"].centroid.coords[0]
    else:
        lk = sorted(n for n in rooms if kinds[n] == "lift")[0]; st = rooms[lk].centroid.coords[0]
    bad = write(dk, rooms, halls, doors, lifts, (int(st[0]), int(st[1])))
    report[dk] = bad
    print(dk, "unreachable:", bad)
ov = {"kinds": {k: v for k, v in allkinds.items()}, "C": "Reactor Core", "entry": "Hangar Bay"}
json.dump(ov, open(os.path.join(HERE, "overrides.json"), "w"), indent=1)
json.dump({"frame": [SW, SH, AX], "unreachable": report, "lifts": {dk: out[dk][4] for dk in out}}, open(os.path.join(HERE, "from_sheet_report.json"), "w"), indent=1)
