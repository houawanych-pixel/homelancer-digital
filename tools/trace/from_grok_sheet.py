#!/usr/bin/env python3
"""A GROK "DECK STACK" sheet (owner's block, Dec 9 2026: top plan + side section per deck, nose right, colour-coded)
-> eng/plan.json (main deck) + eng/deck_<upper2|upper|lower|lower2>.json + source.jpg, in the ship's source frame
(nose up, mirror line x = AX). The Imperium capital's from_sheet.py, made general: only the TOP plans are read (the
side sections under them use the same colours); room names are read off the rooms (tesseract) with eng/sheet.json
"names" to correct them; hatches, docking ports, escape pods, stairs and junction dots are walkway floor.
usage: python3 from_grok_sheet.py <ship id>      (config: fleet_<id>/eng/sheet.json)"""
import json, os, re, sys
import cv2, numpy as np
from scipy import ndimage as ndi
from shapely.geometry import LineString, Polygon, box, mapping, Point
from shapely.ops import unary_union, nearest_points
import pytesseract

TR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TR)
import planlib
SID = sys.argv[1]
HERE = os.path.join(TR, "fleet_" + SID, "eng")
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
SHEET = os.path.join(HERE, CFG["sheet"])
K = float(CFG.get("k", 0.7))          # source px per sheet px
PANELS = {k: int(v[0]) for k, v in CFG["panels"].items()}   # deck -> first row of its TOP plan on the sheet
PH = int(CFG["panel_h"])
COL = {"mroom": (30, 122, 62), "proom": (176, 222, 142), "mway": (26, 68, 150), "pway": (150, 196, 240), "lift": (245, 204, 60), "reactor": (245, 140, 30)}
TOLS = {"mway": 24, "reactor": 40, "lift": 40}
DECO = {"stair": (252, 232, 150), "dock": (30, 90, 160), "pod": (200, 120, 20), "hatch": (40, 60, 80), "dot": (255, 255, 255)}   # walkway floor
GHOST = tuple(CFG.get("ghost", (214, 221, 229)))
T = planlib.T
NAMES = CFG.get("names", {})          # deck -> {text read off the sheet (upper case): the room's name}
SKIP = set(CFG.get("skip", []))
EXTRA_WAYS = {k: [tuple(r) for r in v] for k, v in CFG.get("extra_ways", {}).items()}
REACTOR_NAME = CFG.get("reactor", {})
LOBBIES = {}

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

def read_name(pan, m):
    ys, xs = np.where(m)
    crop = pan[ys.min():ys.max() + 1, xs.min():xs.max() + 1].astype(np.uint8).copy()
    mm = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    g = cv2.cvtColor(crop, cv2.COLOR_RGB2GRAY)
    fill = int(np.median(g[mm]))
    g[~mm] = fill                                    # (only this room's own lettering)
    if fill < 128: g = 255 - g
    g = cv2.resize(g, None, fx=3, fy=3, interpolation=cv2.INTER_CUBIC)
    g = cv2.threshold(g, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)[1]
    g = cv2.copyMakeBorder(g, 20, 20, 20, 20, cv2.BORDER_CONSTANT, value=255)
    t = pytesseract.image_to_string(g, config="--psm 11").upper()
    t = re.sub(r"H ?[0-9.]+ ?M\b", " ", t)
    t = re.sub(r"[^A-Z0-9/&() ]+", " ", t)
    words = [w for w in t.split() if len(w) > 1 or w.isdigit()]
    while words and (words[0].isdigit() or len(words[0]) < 3 or words[0] in ("(4)", "(5)")): words.pop(0)
    return " ".join(words).strip()

SHAFTS = {}
def deck(dk):
    y0 = PANELS[dk]; pan = img[y0:y0 + PH]
    masks = {c: ndi.binary_opening(near(pan, v, TOLS.get(c, 45)), iterations=1) for c, v in COL.items()}
    # decorations count as walkway only where they sit on / beside walkway (white only as a small junction dot: the
    # white margins round the rooms are not floor)
    pw = ndi.binary_dilation(masks["pway"], iterations=6)
    add_pw = np.zeros(pan.shape[:2], bool)
    for c, v in DECO.items():
        dl, dn = ndi.label(ndi.binary_closing(near(pan, v, 30), iterations=2))
        sizes = ndi.sum(np.ones_like(dl), dl, range(1, dn + 1))
        for i in range(1, dn + 1):
            if 20 < sizes[i - 1] < (700 if c == "dot" and not CFG.get("margins_are_floor") else 30000):
                dm = dl == i
                if (dm & pw).any(): add_pw |= dm
    big = masks["pway"] | add_pw
    lab0, n0 = ndi.label(masks["pway"])
    small = np.isin(lab0, [i for i in range(1, n0 + 1) if (lab0 == i).sum() < 2200])     # (door bars stay as they are)
    masks["pway"] = ndi.binary_closing(big & ~small, iterations=4) | small
    if dk not in REACTOR_NAME and masks["reactor"].sum() > 400:
        # a power trunk drawn inside a room is part of that room (its ring and notches would cut the room's box short)
        rr = ndi.binary_dilation(ndi.binary_fill_holes(ndi.binary_closing(masks["reactor"], iterations=3)), iterations=int(CFG.get("reactor_grow", 26)))
        if (rr & masks["proom"]).any():
            masks["proom"] = masks["proom"] | (rr & ~masks["mroom"] & ~masks["mway"] & ~masks["pway"] & ~masks["lift"]); masks["reactor"][:] = False
    L = np.zeros(pan.shape[:2], int); info = {}; nid = 0
    def add(m, kind, name):
        nonlocal nid
        nid += 1; L[m & (L == 0)] = nid; info[nid] = (kind, name); return nid
    j = 0; order = []
    for cls in ("mroom", "proom", "mway", "pway", "lift", "reactor"):
        lab, n = ndi.label(masks[cls])
        for i in range(1, n + 1):
            cm = lab == i
            if cm.sum() < 400: continue
            order.append((j, cls, cm)); j += 1
    for (x0_, y0_, x1_, y1_) in EXTRA_WAYS.get(dk, []):
        order.append((j, "pway", np.pad(np.ones((y1_ - y0_, x1_ - x0_), bool), ((y0_, PH - y1_), (x0_, pan.shape[1] - x1_))))); j += 1
    lifts_m = np.zeros_like(masks["lift"]); reac = np.zeros_like(masks["lift"])
    seen = {}; BARS = []; FORCE = set()
    for j, cls, cm in order:
        if cls in ("mroom", "proom"):
            cm = ndi.binary_fill_holes(ndi.binary_closing(cm, iterations=2))
            raw = read_name(pan, cm)
            cy_, cx_ = ndi.center_of_mass(cm)
            key = "%d,%d" % (round(cx_ / 20) * 20, round(cy_ / 20) * 20)      # (a room can also be named by where it is)
            nm = NAMES.get(dk, {}).get(key, NAMES.get(dk, {}).get(raw, raw.title()))
            print("    %s %s at %s  %d px  reads %r -> %r" % (dk, cls, key, cm.sum(), raw, nm))
            if not nm or raw in SKIP or nm in SKIP: print("  ! %s: a %s piece of %d px reads %r: skipped" % (dk, cls, cm.sum(), raw)); continue
            seen[nm] = seen.get(nm, 0) + 1
            if seen[nm] > 1: nm = "%s %s" % (nm, "BCDEFG"[seen[nm] - 2])
            add(cm, cls, nm)
        elif cls in ("mway", "pway"):
            if cm.sum() < 2200 and ndi.distance_transform_edt(cm).max() < 11:   # a short bar on a wall = a door drawn between two rooms
                BARS.append(cm); continue
            holes = ndi.binary_fill_holes(cm) & ~cm
            hl, hn = ndi.label(holes)
            for i in range(1, hn + 1):
                if (hl == i).sum() < 1500 and not (masks["lift"] & (hl == i)).any(): cm = cm | (hl == i)
            add(cm, cls, None)
        elif cls == "lift": lifts_m |= cm
        else: reac |= cm
    LIFTS = []
    if lifts_m.any():   # (a lift's X splits it into triangles: a lift is the box round one cluster)
        cl, cn = ndi.label(ndi.binary_dilation(lifts_m, iterations=4))
        for i in range(1, cn + 1):
            yy, xx = np.where(cl == i)
            if len(xx) < 600: continue
            m = np.zeros_like(lifts_m); m[yy.min() + 5:yy.max() - 4, xx.min() + 5:xx.max() - 4] = True
            LIFTS.append(add(m, "lift", None))
    if reac.sum() > 400 and dk in REACTOR_NAME:
        r = ndi.binary_fill_holes(ndi.binary_closing(reac, iterations=3)); add(r, "reactor", REACTOR_NAME[dk])
    # the outlines between pieces belong to the nearest piece (up to 5 px), so the pieces touch
    dist, (iy, ix) = ndi.distance_transform_edt(L == 0, return_indices=True)
    grow = (L == 0) & (dist <= 5)
    L[grow] = L[iy[grow], ix[grow]]
    # door bars: the two rooms a bar joins get a door there (the bar's own pixels go to the nearer room)
    for bm in BARS:
        ids = [int(v) for v in np.unique(L[ndi.binary_dilation(bm, iterations=7)]) if v and info[int(v)][0] not in ("mway", "pway")]
        if len(ids) >= 2:
            d2, (jy, jx) = ndi.distance_transform_edt(~np.isin(L, ids), return_indices=True)
            L[bm] = L[jy[bm], jx[bm]]
            for a_ in ids:
                for b_ in ids:
                    if a_ < b_: FORCE.add((a_, b_))
            print("    bar: a door between", [info[v][1] for v in ids])
        else:   # (a bar that isn't between two rooms is a bit of walkway)
            d2, (jy, jx) = ndi.distance_transform_edt(L == 0, return_indices=True)
            hall_ids = [int(v) for v in np.unique(L[ndi.binary_dilation(bm, iterations=7)]) if v and info[int(v)][0] in ("mway", "pway")]
            if hall_ids: L[bm & (L == 0)] = hall_ids[0]
    # the lifts are named by where they stand on the sheet (the same shaft has the same name on every deck)
    lc = {i: ndi.center_of_mass(L == i) for i in LIFTS}
    for i, (cy, cx) in lc.items():
        best = None
        for nm, (sx, sy) in SHAFTS.items():
            if abs(sx - cx) < 40 and abs(sy - cy) < 40: best = nm
        if best is None:
            best = "Lift " + "ABCDEFGH"[len(SHAFTS)]; SHAFTS[best] = (cx, cy)
        info[i] = ("lift", CFG.get("shaft_names", {}).get(best, best))
    rooms, halls, kinds = {}, [], {}
    for i, (kind, nm) in info.items():
        m = L == i
        if kind in ("mway", "pway") and CFG.get("straight_ways"):
            # engineering-clean walkways: the drawn (rounded, hand-shaped) walkway is rebuilt from straight runs, the
            # biggest first, each run stretched as far as the drawing lets it so the runs join square
            G = int(CFG.get("way_cell", 8)); MINC = int(CFG.get("way_min_cells", 3))
            hh_, ww_ = m.shape[0] // G, m.shape[1] // G
            cells = m[:hh_ * G, :ww_ * G].reshape(hh_, G, ww_, G).mean((1, 3)) >= 0.55
            left = cells.copy()
            for _ in range(60):
                r = max_rect(left)
                if r is None: break
                x0c, y0c, x1c, y1c = r
                if min(x1c - x0c, y1c - y0c) < MINC or (x1c - x0c) * (y1c - y0c) < MINC * (MINC + 1): break
                while x0c > 0 and cells[y0c:y1c, x0c - 1].all(): x0c -= 1
                while x1c < ww_ and cells[y0c:y1c, x1c].all(): x1c += 1
                while y0c > 0 and cells[y0c - 1, x0c:x1c].all(): y0c -= 1
                while y1c < hh_ and cells[y1c, x0c:x1c].all(): y1c += 1
                left[y0c:y1c, x0c:x1c] = False
                halls.append(rect_src((x0c * G, y0c * G, x1c * G, y1c * G)))
            continue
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
            if not ((mechish(n1) and mechish(n2)) or "Lift" in n1 or "Lift" in n2 or i1 not in has_hall or i2 not in has_hall or (min(i1, i2), max(i1, i2)) in FORCE): continue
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
    halls = halls + [box(*w_) for w_ in CFG.get("ways_src", {}).get(dk, [])]     # (short links the sheet shows as a dashed route)
    halls = [unary_union([h.buffer(1.5, join_style=2) for h in halls]).buffer(-1.5, join_style=2).difference(rb)]   # (touching walkways are one floor)
    halls = [q for h in halls for q in getattr(h, "geoms", [h]) if q.area > 30]
    uniq = []
    for d in doors:
        if not any(abs(d[0] - e[0]) < 12 and abs(d[1] - e[1]) < 12 and d[2] == e[2] for e in uniq): uniq.append(d)
    # clean walkway edges: straighten the traced outline and drop slivers (they become thin rects that overlap the doors')
    MW = float(CFG.get("min_way", 1.5))     # (anything thinner than 2 x this is not a walkway: the white rims round rooms)
    hs = unary_union(halls).simplify(1.5).buffer(0).buffer(-MW, join_style=2).buffer(MW, join_style=2)
    halls = [q for q in getattr(hs, "geoms", [hs]) if q.area > 30]
    rb = unary_union(list(rooms.values()))
    hs = unary_union(halls).difference(rb)
    halls = [q for q in getattr(hs, "geoms", [hs]) if q.area > 30]
    # walkway islands: the sheet draws its corridors with small gaps where they pass the hull frames; an island within
    # reach of another walkway is joined to it by a short straight run
    BR = float(CFG.get("bridge", 0))
    while BR > 0 and len(halls) > 1:
        halls.sort(key=lambda h: h.area)
        done = False
        for i_, h_ in enumerate(halls):
            rest = unary_union(halls[:i_] + halls[i_ + 1:])
            pa, pb = nearest_points(h_, rest)
            if pa.distance(pb) <= BR:
                # a square link: a straight box across the gap, or a dog-leg of two when the ends are not in line
                w_ = planlib.DOOR / 2 + T; e_ = 6.0
                def leg(p, q):
                    return box(min(p[0], q[0]) - (w_ if p[0] == q[0] else e_), min(p[1], q[1]) - (w_ if p[1] == q[1] else e_),
                               max(p[0], q[0]) + (w_ if p[0] == q[0] else e_), max(p[1], q[1]) + (w_ if p[1] == q[1] else e_))
                A_, B_ = (pa.x, pa.y), (pb.x, pb.y)
                if abs(A_[0] - B_[0]) <= w_: mx_ = (A_[0] + B_[0]) / 2; run = leg((mx_, A_[1]), (mx_, B_[1]))
                elif abs(A_[1] - B_[1]) <= w_: my_ = (A_[1] + B_[1]) / 2; run = leg((A_[0], my_), (B_[0], my_))
                else: run = unary_union([leg(A_, (B_[0], A_[1])), leg((B_[0], A_[1]), B_)])
                run = run.difference(rb)
                hs = unary_union(halls + [run])
                halls = [q for q in getattr(hs, "geoms", [hs]) if q.area > 30]
                print("  + a walkway island joined across a %d px gap" % pa.distance(pb)); done = True; break
        if not done: break
    # slide each door along its wall to where the whole doorway looks straight out onto walkway (or the next room),
    # so the game's door connector runs straight across and never through a walkway
    hu = unary_union(halls)
    for n_, g_ in rooms.items():   # a room with no door at all gets one (looked for on every side, below)
        if not any(g_.buffer(0.8).contains(Point(d[0], d[1])) for d in uniq):
            bx0, by0, bx1, by1 = g_.bounds
            uniq.append([round((bx0 + bx1) / 2, 1), by1, "h"]); print("  . %s had no door" % n_)
    fixed = []
    uniq = uniq + [list(d_) for d_ in CFG.get("doors", {}).get(dk, [])]     # (doors the sheet shows as a dashed route only)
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
        else:
            # no side of the box looks straight onto walkway here (the room is an odd shape and its box sits back from
            # the edge): run a short straight doorway from the nearest box side out to the walkway
            res = None
            for o2, fx_, sg2, lo2, hi2 in (("h", y0_, -1, x0, x1), ("h", y1, 1, x0, x1), ("v", x0, -1, y0_, y1), ("v", x1, 1, y0_, y1)):
                for t in np.arange(lo2 + dd, hi2 - dd + 0.01, 2.0):
                    for dep in range(3, 90, 2):
                        pts = [Point(t + u, fx_ + sg2 * (dep + e)) if o2 == "h" else Point(fx_ + sg2 * (dep + e), t + u) for u in (-planlib.DOOR / 2, 0, planlib.DOOR / 2) for e in (0, 5)]
                        if all(hu.contains(q) for q in pts):
                            if res is None or dep < res[0]: res = (dep, o2, fx_, sg2, float(t))
                            break
                        mid = Point(t, fx_ + sg2 * dep) if o2 == "h" else Point(fx_ + sg2 * dep, t)
                        if any(rooms[n].contains(mid) for n in rooms if n != own[0]): break
            if res:
                dep, o2, fx_, sg2, t = res
                e0, e1 = sorted([0.0, sg2 * (dep + 6.0)])
                halls.append(box(t - dd, fx_ + e0, t + dd, fx_ + e1) if o2 == "h" else box(fx_ + e0, t - dd, fx_ + e1, t + dd))
                fixed.append([round(t, 1), fx_, o2] if o2 == "h" else [fx_, round(t, 1), o2])
                print("  + %s: a %d px doorway run out to the walkway" % (own[0], dep))
            else:
                # still nothing straight ahead: a doorway out of the nearest box side, then on to the nearest walkway
                pa, pb = nearest_points(g.exterior, hu)
                dist_ = pa.distance(pb)
                if dist_ <= float(CFG.get("reach", 0)):
                    sides = [("h", y0_, -1, abs(pa.y - y0_)), ("h", y1, 1, abs(pa.y - y1)), ("v", x0, -1, abs(pa.x - x0)), ("v", x1, 1, abs(pa.x - x1))]
                    o2, fx_, sg2, _ = min(sides, key=lambda q: q[3])
                    if o2 == "h":
                        t = min(max(pa.x, x0 + dd), x1 - dd); d0 = (t, fx_); d1 = (t, fx_ + sg2 * 14.0)
                    else:
                        t = min(max(pa.y, y0_ + dd), y1 - dd); d0 = (fx_, t); d1 = (fx_ + sg2 * 14.0, t)
                    # (a square dog-leg: straight out of the door as far as the walkway's line, then across to it;
                    #  the door slides along its wall to where the dog-leg clears the other rooms)
                    others = unary_union([rooms[n] for n in rooms if n != own[0]])
                    lo_, hi_ = (x0 + dd, x1 - dd) if o2 == "h" else (y0_ + dd, y1 - dd)
                    cands = sorted(np.arange(lo_, hi_ + 0.01, 2.0), key=lambda q: abs(q - t))
                    run = None; best_ = None
                    for t2 in cands:
                        far = (pb.y if o2 == "h" else pb.x) + sg2 * (dd + 1.0)      # (the cross leg lies just inside the walkway)
                        if (far - fx_) * sg2 < 14: far = fx_ + sg2 * 14.0
                        if o2 == "h": pts = [(t2, fx_), (t2, far), (pb.x, far)]
                        else: pts = [(fx_, t2), (far, t2), (far, pb.y)]
                        cand = LineString(pts).buffer(dd, cap_style=3, join_style=2)
                        ov_ = cand.intersection(others).area
                        if ov_ < 1.0: run = cand; t = t2; break
                        if best_ is None or ov_ < best_[0]: best_ = (ov_, cand, t2)
                    if run is None and best_ is not None: run, t = best_[1], best_[2]     # (the squarest run that clips least; never a diagonal)
                    if run is None:
                        run = LineString([d0, d1, (pb.x, pb.y)]).buffer(dd, cap_style=3, join_style=2)
                    run = run.difference(unary_union([rooms[n] for n in rooms]))
                    halls.append(run); hu = unary_union(halls)
                    fixed.append([round(t, 1), fx_, o2] if o2 == "h" else [fx_, round(t, 1), o2])
                    print("  + %s: a doorway run %d px round to the walkway" % (own[0], dist_))
                else: fixed.append([x, y, o]); print("  ! %s door at %.0f,%.0f looks onto nothing (%d px from a walkway)" % (own[0], x, y, dist_))
    uniq = fixed
    rb = unary_union(list(rooms.values()))
    hs = unary_union(halls).difference(rb).buffer(-1.2, join_style=2).buffer(1.2, join_style=2).difference(rb)     # (no hairline strips)
    halls = [q for q in getattr(hs, "geoms", [hs]) if q.area > 30]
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
    S = planlib.Ship(SID, HERE, os.path.join(HERE, "..", "source.jpg"), AX, rooms, halls, [tuple(d) for d in doors], start=start, center_y=SH / 2.0)
    floor, walls = planlib.build(S)
    starts = [start] + [tuple(int(v) for v in l) for l in lifts]   # (a deck counts as reached from any of its lifts)
    ok = set()
    for st_ in starts:
        ok |= {k for k, v in planlib.reach(S, floor, walls, st_).items() if v}
    bad = [k for k in rooms if k not in ok]
    base = {"ship": SID, "units": "source px", "px_per_m": planlib.PX_PER_M, "thickness": T, "door": planlib.DOOR,
            "mirror_x": AX, "start": list(start), "rooms": {k: mapping(g) for k, g in rooms.items()}, "halls": [mapping(h) for h in halls],
            "center_y": SH / 2.0, "diag": [], "doors": doors, "proposed_doors": [], "floor": mapping(floor), "walls": mapping(walls)}
    if dk == "main":
        json.dump(base, open(os.path.join(HERE, "plan.json"), "w"))
        planlib.draw(S, floor, walls, os.path.join(HERE, "plan.png"), os.path.join(HERE, "plan_on_map.jpg"))
    else:
        base.update({"deck": dk, "level": {"upper4": 4, "upper3": 3, "upper2": 2, "upper": 1, "lower": -1, "lower2": -2, "lower3": -3}[dk], "proposed": False, "lifts": lifts,
                     "hull": mapping(HULL), "check_failures": [], "source": "Grok deck stack sheet"})
        json.dump(base, open(os.path.join(HERE, "deck_%s.json" % dk), "w"))
        planlib.draw(S, floor, walls, os.path.join(HERE, "deck_%s.png" % dk), os.path.join(HERE, "deck_%s_on_map.jpg" % dk))
    return bad

report = {}
for dk, (rooms, halls, doors, kinds, lifts) in out.items():
    if dk == "main": st = rooms[CFG["entry"]].centroid.coords[0]
    else:
        lk = sorted(n for n in rooms if kinds[n] == "lift")[0]; st = rooms[lk].centroid.coords[0]
    bad = write(dk, rooms, halls, doors, lifts, (int(st[0]), int(st[1])))
    report[dk] = bad
    print(dk, "unreachable:", bad)
ov = {"kinds": {k: v for k, v in allkinds.items()}, "entry": CFG["entry"]}
if CFG.get("C"): ov["C"] = CFG["C"]
json.dump(ov, open(os.path.join(HERE, "overrides.json"), "w"), indent=1)
json.dump({"frame": [SW, SH, AX], "unreachable": report, "lifts": {dk: out[dk][4] for dk in out}}, open(os.path.join(HERE, "from_sheet_report.json"), "w"), indent=1)
