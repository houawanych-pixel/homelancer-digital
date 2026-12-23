#!/usr/bin/env python3
"""Imperium Capital v2 -> the game's boarding deck (assets/holodeck/imperium_capital.json "board").

The five decks traced from the owner's colour deck sheet (plan_<deck>.json, metres) and their 163 kit-room GLBs
(assets/ships/imperium_capital_v2/<deck>/<room>.glb) become the deck the boarding engine plays (scripts/boarding.gd):
  - every room is cut into axis-aligned box pieces on a 1 m grid (the engine finds rooms by their boxes). A room keeps
    one main piece; the rest of it are open pieces ("flow") that join it with no door. Each room is pulled in 0.6 m
    from its outline, so two rooms never touch: only a door joins them.
  - every plan door is a short connector piece across the wall gap ("conn", the sliding door on the room's side);
    4 m doors are pilot doors (the mech is kept out of pilot rooms / doors by the engine).
  - the four lifts (A-D) run through all five decks.
  - the card route keeps the owner's Dec 13 formula (route map v3, as v13.498): board in the aft HANGAR on the main
    deck; YELLOW card on the Lower Deck, ORANGE on the Upper Deck, RED on Upper Deck 2; the Throne Hall (the main
    deck's fore mech hall) behind red doors holds the target; the way out is an airlock on Lower Deck 2.
  - the room's GLB is named on its main piece ("glb"); the game shows it in place of the bare panels.
Units: 1 plan metre = S game units (S = 170 / 32: the decks' 32 m spacing becomes the engine's 170 u).
usage (repo root): python3 -I tools/trace/fleet_imperium_capital/decks_v2/to_board.py [--check]"""
import json, math, os, sys
from collections import deque
import numpy as np
from shapely.geometry import shape, Point, box as sbox
from shapely.ops import unary_union
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../../.."))
MAN = json.load(open(os.path.join(REPO, "assets/ships/imperium_capital_v2/manifest.json")))
DECKS = ["upper2", "upper", "main", "lower", "lower2"]
PRE = {"main": "", "upper": "u_", "lower": "l_", "upper2": "u2_", "lower2": "l2_"}
DY = {"main": 0.0, "upper": 170.0, "lower": -170.0, "upper2": 340.0, "lower2": -340.0}
S = 170.0 / 32.0
CELL = 1.0          # m: the box grid
INSET = 0.6         # m: each room pulled in from its outline (rooms never touch)
NAMES = {"upper2": "UPPER 2 - COMMAND / BRIEFING", "upper": "UPPER - CREW / COMMS", "main": "MAIN - HANGAR / THRONE HALL",
         "lower": "LOWER - VEHICLE BAY / DETENTION", "lower2": "LOWER 2 - CARGO / ESCAPE PODS"}
PILOT_HALL_W = 5.0  # m: a corridor narrower than this is a pilot way

plans = {d: json.load(open(os.path.join(HERE, "plan_%s.json" % d))) for d in DECKS}
man = {r["id"]: r for d in DECKS for r in MAN["decks"][d]}
CY = None
U = unary_union([shape(r["poly"]) for r in plans["main"]["rooms"]])
CY = round((U.bounds[1] + U.bounds[3]) / 2.0, 2)          # z = 0 at the middle of the main deck
gx = lambda x: round(x * S, 2)
gz = lambda y: round((y - CY) * S, 2)

def width_of(g):
    return 2.0 * g.area / max(1e-6, g.length)

def rect_runs(M, i0, j0):
    """cells of one label merged into boxes: runs along x, then stacked runs joined down y"""
    ny, nx = M.shape
    runs = []
    for j in range(ny):
        i = 0
        while i < nx:
            if M[j, i]:
                k = i
                while k + 1 < nx and M[j, k + 1]: k += 1
                runs.append([i0 + i, i0 + k + 1, j0 + j, j0 + j + 1]); i = k + 1
            else: i += 1
    merged = []
    for r in runs:
        for m in merged:
            if m[0] == r[0] and m[1] == r[1] and m[3] == r[2]: m[3] = r[3]; break
        else: merged.append(list(r))
    return merged

from shapely import contains_xy
rooms, pieces_of, info_of, problems = {}, {}, {}, []
door_rec, conns = [], 0
for d in DECKS:
    P = plans[d]; pre = PRE[d]; y = DY[d]
    U0 = unary_union([shape(r["poly"]) for r in P["rooms"]])
    i0, j0 = math.floor(U0.bounds[0]) - 4, math.floor(U0.bounds[1]) - 4
    nx, ny = math.ceil(U0.bounds[2]) - i0 + 5, math.ceil(U0.bounds[3]) - j0 + 5
    XX, YY = np.meshgrid(i0 + np.arange(nx) + 0.5, j0 + np.arange(ny) + 0.5)
    lab = np.full((ny, nx), -1, np.int32)          # room index, or 1000 + door number
    for idx, r in enumerate(P["rooms"]):
        rid = r["id"]; kind = r["kind"]
        g0 = shape(r["poly"]); g = g0.buffer(-INSET, join_style=2)
        if g.is_empty: problems.append(["empty", rid]); continue
        if g.geom_type != "Polygon": g = max(g.geoms, key=lambda q: q.area)
        m = contains_xy(g, XX, YY) & (lab < 0)
        lab[m] = idx
        info_of[rid] = {"deck": d, "kind": kind, "lift": P["lifts"].get(str(idx), ""), "g": g, "g0": g0,
                        "pilot": kind == "pilot" or (kind == "hall" and width_of(g0) < PILOT_HALL_W), "idx": idx}
    # doors: a box of cells from one room into the other, carved out of both
    dl = []
    for n, dd in enumerate(P["doors"]):
        ia, ib = dd["rooms"]; A = P["rooms"][ia]["id"]; B = P["rooms"][ib]["id"]
        if A not in info_of or B not in info_of: continue
        px, py = dd["at"]; w = float(dd["w"])
        from shapely.ops import nearest_points
        pa = nearest_points(info_of[A]["g"], Point(px, py))[0]; pb = nearest_points(info_of[B]["g"], Point(px, py))[0]
        dx, dy = pb.x - pa.x, pb.y - pa.y
        axx = abs(dx) >= abs(dy)
        a0, a1 = (min(pa.x, pb.x), max(pa.x, pb.x)) if axx else (min(pa.y, pb.y), max(pa.y, pb.y))
        cc = py if axx else px
        ok = None
        for ext in (1.0, 0.6):
            for ww in (w, w - 1.0, w * 0.75, 3.0):
                for sh in (0.0, 0.5, -0.5, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0):
                    c0, c1 = cc + sh - ww / 2, cc + sh + ww / 2
                    if axx: bx_ = [math.floor(a0 - ext), math.ceil(a1 + ext), round(c0), round(c1)]
                    else: bx_ = [round(c0), round(c1), math.floor(a0 - ext), math.ceil(a1 + ext)]
                    if bx_[1] - bx_[0] < 1 or bx_[3] - bx_[2] < 1: continue
                    sl = (slice(bx_[2] - j0, bx_[3] - j0), slice(bx_[0] - i0, bx_[1] - i0))
                    sub = lab[sl]
                    if set(np.unique(sub)) - {-1, ia, ib}: continue
                    if not ((sub == ia).any() and (sub == ib).any()): continue
                    ok = (sl, sub); break
                if ok: break
            if ok: break
        if not ok: problems.append(["door blocked", d, A, B, dd["at"]]); continue
        sl, sub = ok
        sub[:, :] = 1000 + n
        dl.append((n, A, B, w, "x" if axx else "z", dd["at"]))
    # pieces
    for idx, r in enumerate(P["rooms"]):
        rid = r["id"]
        if rid not in info_of: continue
        I = info_of[rid]; kind = I["kind"]
        rects = rect_runs(lab == idx, i0, j0)
        if not rects: problems.append(["no cells", rid]); continue
        rects.sort(key=lambda q: -(q[1] - q[0]) * (q[3] - q[2]))
        mk = man[rid]
        h = round(float(mk["height"]) * S, 1)
        label = {"mech": "MECH HALL", "hall": "CORRIDOR", "pilot": "CREW ROOM", "core": "REACTOR CORE", "lift": I["lift"].upper()}[kind]
        if r.get("label"): label = str(r["label"])   # v13.573: a room's own name on the plan (main_41: STAGING BAY, was the reactor)
        keys = []
        for n2, q in enumerate(rects):
            key = pre + ("r_%s" % rid if n2 == 0 else "r_%s_p%d" % (rid, n2))
            R = {"r": [gx(q[0]), gx(q[1]), gz(q[2]), gz(q[3])], "y": [y, y], "axis": "x" if q[1] - q[0] >= q[3] - q[2] else "z",
                 "h": h, "label": label, "guards": 0, "hex": False, "shape": "rect",
                 "kind": "lift" if kind == "lift" else ("pilot" if I["pilot"] else "mech"), "v2": rid}
            if I["pilot"]: R["pilot"] = True
            if kind == "hall": R["flow"] = True
            if n2 == 0: R["glb"] = "res://" + mk["glb"]
            rooms[key] = R; keys.append(key)
        pieces_of[rid] = keys
    for (n, A, B, w, ax, at) in dl:
        rects = rect_runs(lab == 1000 + n, i0, j0)
        if len(rects) != 1: problems.append(["door split", d, A, B, at, len(rects)]); continue
        q = rects[0]
        conns += 1
        key = pre + "d%d" % conns
        c = [gx(q[0]), gx(q[1]), gz(q[2]), gz(q[3])]
        # the sliding door goes on the room's side (not a corridor's): the piece of that room the box touches most
        def touch(rid):
            best, bk = 0.0, None
            for k in pieces_of.get(rid, []):
                r = rooms[k]["r"]
                ox = min(r[1], c[1]) - max(r[0], c[0]); oz = min(r[3], c[3]) - max(r[2], c[2])
                t = max(oz if (abs(r[1] - c[0]) < 0.5 or abs(r[0] - c[1]) < 0.5) else 0, ox if (abs(r[3] - c[2]) < 0.5 or abs(r[2] - c[3]) < 0.5) else 0)
                if t > best: best, bk = t, k
            return bk, best
        ka, ta = touch(A); kb, tb = touch(B)
        if ka is None or kb is None or ta < 4.0 or tb < 4.0: problems.append(["door touch", d, A, B, at, round(ta, 1), round(tb, 1)])
        pdoor = bool(info_of[A]["pilot"] or info_of[B]["pilot"]) or w <= 4.0
        hallA, hallB = info_of[A]["kind"] == "hall", info_of[B]["kind"] == "hall"
        door_to = (kb if hallA and not hallB else ka) or kb
        R = {"r": c, "y": [y, y], "axis": ax, "h": 64.0 if not pdoor else 30.0,
             "label": "PILOT DOOR" if pdoor else "DOOR", "guards": 0, "hex": False, "shape": "rect", "conn": True, "door_to": door_to,
             "kind": "pilot" if pdoor else "mech"}
        if pdoor: R["pilot"] = True
        if hallA and hallB: R["flow"] = True
        rooms[key] = R
        door_rec.append({"key": key, "deck": d, "a": A, "b": B, "at": at, "w": w})

# ---------------------------------------------------------------- the route (owner's formula, route map v3)
def find(d, pred, key):
    c = [rid for rid, I in info_of.items() if I["deck"] == d and pred(I)]
    return sorted(c, key=key)
main_mech = find("main", lambda I: I["kind"] == "mech", lambda r: info_of[r]["g0"].centroid.y)
throne = min(main_mech, key=lambda r: info_of[r]["g0"].centroid.y if info_of[r]["g0"].area > 8000 else 1e9)   # the long fore hall
hangar = max(main_mech, key=lambda r: info_of[r]["g0"].centroid.y)                                              # the aft hall
lifts = {}
for rid, I in info_of.items():
    if I["lift"]: lifts.setdefault(I["lift"], {})[I["deck"]] = rid

# graph: rooms joined by connectors (and the lifts between decks)
adj = {rid: [] for rid in info_of}
for dr in door_rec:
    adj[dr["a"]].append((dr["b"], dr["key"])); adj[dr["b"]].append((dr["a"], dr["key"]))
def lift_need(deck): return {"upper": 1, "upper2": 2}.get(deck, 0)
for L, by in lifts.items():
    ds = [d for d in DECKS if d in by]
    for a in ds:
        for b in ds:
            if a != b: adj[by[a]].append((by[b], "lift:" + b))

def far_room(deck, frm_set, pilot_only=True):
    """the room on this deck farthest (in rooms) from the lifts, reachable: a card holder's room"""
    starts = [r for r in frm_set if info_of[r]["deck"] == deck]
    dist = {s: 0 for s in starts}; q = deque(starts)
    while q:
        u = q.popleft()
        for v, via in adj[u]:
            if info_of[v]["deck"] != deck or v in dist: continue
            dist[v] = dist[u] + 1; q.append(v)
    c = [r for r in dist if info_of[r]["kind"] == "pilot" and (not pilot_only or True)]
    return max(c, key=lambda r: (dist[r], info_of[r]["g0"].area)) if c else None

lift_rooms = [r for by in lifts.values() for r in by.values()]
card_room = {1: far_room("lower", lift_rooms), 2: far_room("upper", lift_rooms), 3: far_room("upper2", lift_rooms)}
exit_room = max(find("lower2", lambda I: I["kind"] == "pilot", lambda r: 0), key=lambda r: abs(info_of[r]["g0"].centroid.x) + 0.01 * info_of[r]["g0"].centroid.y)

locks = []   # [connector key, key level]
for dr in door_rec:
    if throne in (dr["a"], dr["b"]): locks.append([dr["key"], 3, "throne"])
liftD_main = lifts.get("Lift D", {}).get("main"); liftB_upper = lifts.get("Lift B", {}).get("upper")
for dr in door_rec:
    if liftD_main in (dr["a"], dr["b"]) and dr["deck"] == "main" and throne not in (dr["a"], dr["b"]): locks.append([dr["key"], 1, "lift D"])
    if liftB_upper in (dr["a"], dr["b"]) and dr["deck"] == "upper": locks.append([dr["key"], 2, "lift B"])
lock_of = {k: lv for k, lv, _ in locks}

# play check: from the hangar with no cards, then each card in turn, everything the route needs is reachable
def reach(cards):
    seen = {hangar}; q = deque([hangar])
    while q:
        u = q.popleft()
        for v, via in adj[u]:
            if via.startswith("lift:"):
                if cards < lift_need(via[5:]): continue
            elif lock_of.get(via, 0) > cards: continue
            if v not in seen: seen.add(v); q.append(v)
    return seen
check = []
for c in range(4):
    s = reach(c)
    need = {0: card_room[1], 1: card_room[2], 2: card_room[3], 3: throne}[c]
    check.append([c, need, need in s, len(s)])
full = reach(3)
check.append(["exit", exit_room, exit_room in full, len(full)])
cut_off = [r for r in info_of if r not in full]

# ---------------------------------------------------------------- the board
def cpt(rid):
    I = info_of[rid]; k = pieces_of[rid][0]; r = rooms[k]["r"]
    return [round((r[0] + r[1]) / 2, 1), DY[I["deck"]], round((r[2] + r[3]) / 2, 1)]
for k in pieces_of[hangar]: pass
# the hangar's pieces take the engine's boarding-bay key "sbay" for its main piece
old = pieces_of[hangar][0]; rooms["sbay"] = rooms.pop(old); rooms["sbay"]["label"] = "HANGAR BAY"; pieces_of[hangar][0] = "sbay"
for k, R in rooms.items():
    if R.get("door_to") == old: R["door_to"] = "sbay"
for rid, I in info_of.items():
    lab = None
    if rid == throne: lab = "THRONE HALL"
    elif rid == exit_room: lab = "AIRLOCK"
    elif rid == card_room[1]: lab = "DETENTION BLOCK"
    elif rid == card_room[2]: lab = "COMMS ROOM"
    elif rid == card_room[3]: lab = "BRIEFING ROOM"
    if lab:
        for k in pieces_of.get(rid, []): rooms[k]["label"] = lab
for k in pieces_of[throne]: rooms[k]["guards"] = 0
rooms[pieces_of[throne][0]]["guards"] = 3
for c in (1, 2, 3): rooms[pieces_of[card_room[c]][0]]["guards"] = 2

tgt = cpt(throne)
lock_list = []
for k, lv, _ in locks:
    R = rooms[k]; lock_list.append({"rooms": [k, R["door_to"]], "key": lv})
elev = []
for L in sorted(lifts):
    by = lifts[L]; ks = [pieces_of[by[d]][0] for d in reversed(DECKS) if d in by]
    elev.append({"rooms": ks, "label": L.upper(), "need": {pieces_of[by[d]][0]: lift_need(d) for d in ("upper", "upper2") if d in by}})
levels = {}
for rid in info_of:
    lv = 3 if rid == throne else 0
    for k in pieces_of.get(rid, []): levels[k] = lv
hb = rooms["sbay"]["r"]
board = {"scale": round(S / 10.0, 6), "ax": 0.0, "cy": 0.0, "src_w": 0, "src_h": 0, "rooms": rooms,
         "start": [round((hb[0] + hb[1]) / 2, 1), 0.0, round((hb[2] + hb[3]) / 2, 1)], "exit_x": hb[1] + 6.0, "entry_x": -1.0e6,
         "core": tgt, "boss": tgt, "seal": ["none", "none"], "escape": ["none", "none"], "route_in": [], "route_out": [],
         "info": {"kind": "fleet", "blocked": [], "station": True, "v2": True, "v2_cz": CY,
                  "deck_names": [[DY[d], NAMES[d]] for d in DECKS]},
         "fleet": {"locks": lock_list, "cards": [{"room": pieces_of[card_room[c]][0], "key": c, "at": cpt(card_room[c])} for c in (1, 2, 3)],
                   "targets": {j: {"room": pieces_of[throne][0], "at": tgt, "key": 3} for j in ("sabotage", "capture", "rescue")},
                   "entry": "sbay", "levels": levels, "exit": {"room": pieces_of[exit_room][0], "at": cpt(exit_room)}, "elev": elev,
                   "decks": {d: DY[d] for d in DECKS}}}

# ---------------------------------------------------------------- deck map pictures (10 px per plan metre)
PX = 4.0
allU = unary_union([info_of[r]["g0"] for r in info_of])
bx0, by0, bx1, by1 = allU.bounds
W, H = int((bx1 - bx0) * PX) + 80, int((by1 - by0) * PX) + 80
ax_px = -bx0 * PX + 40; cy_px = (CY - by0) * PX + 40
board["scale"] = round(S / PX, 6); board["ax"] = round(ax_px, 2); board["cy"] = round(cy_px, 2); board["src_w"] = W; board["src_h"] = H
COL = {"mech": (200, 170, 40), "core": (210, 110, 30), "lift": (190, 195, 205), "hall": (200, 170, 40), "pilot": (40, 90, 170)}   # owner Dec 6: yellow = mech ways, blue = pilot rooms
tex = {}
try: font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
except Exception: font = ImageFont.load_default()
for d in DECKS:
    im = Image.new("RGB", (W, H), (6, 10, 22)); dr_ = ImageDraw.Draw(im, "RGBA")
    T = lambda x, y: ((x - bx0) * PX + 40, (y - by0) * PX + 40)
    for rid, I in info_of.items():
        if I["deck"] != d: continue
        kc = "pilot" if I["pilot"] and I["kind"] == "hall" else I["kind"]
        pts = [T(x, y) for x, y in I["g0"].exterior.coords]
        dr_.polygon(pts, fill=COL[kc] + (150,), outline=(235, 240, 255, 255))
    for x in (bx0, bx1): pass
    p = "res://assets/holodeck/imperium_capital_v2_%s.jpg" % d
    im.save(os.path.join(REPO, p[6:]), quality=86); tex[NAMES[d]] = p
board["info"]["plan_tex"] = tex[NAMES["main"]]
board["info"]["plan_tex_decks"] = tex

out = os.path.join(REPO, "assets/holodeck/imperium_capital.json")
D = json.load(open(out))
if "--check" not in sys.argv:
    if not os.path.exists(os.path.join(HERE, "imperium_capital_v1_board.json")):
        json.dump({"board": D["board"]}, open(os.path.join(HERE, "imperium_capital_v1_board.json"), "w"), separators=(",", ":"))
    D["board"] = board
    json.dump(D, open(out, "w"), separators=(",", ":"))

# overlaps (the engine takes the first box that holds a point)
ks = list(rooms); ov = 0
by_deck = {}
for k in ks: by_deck.setdefault(rooms[k]["y"][0], []).append(k)
for y, kk in by_deck.items():
    for i, a in enumerate(kk):
        A = rooms[a]["r"]
        for b in kk[i + 1:]:
            Bb = rooms[b]["r"]
            if min(A[1], Bb[1]) - max(A[0], Bb[0]) > 0.5 and min(A[3], Bb[3]) - max(A[2], Bb[2]) > 0.5: ov += 1
print("pieces", len(rooms), "connectors", conns, "overlaps", ov, "problems", len(problems))
for p in problems: print("  ", p)
print("hangar", hangar, "throne", throne, "cards", card_room, "exit", exit_room)
print("locks", [(k, lv, why) for k, lv, why in locks])
print("check", check)
print("cut off", len(cut_off), cut_off[:20])
