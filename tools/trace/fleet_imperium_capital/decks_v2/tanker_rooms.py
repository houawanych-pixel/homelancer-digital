#!/usr/bin/env python3
"""Imperium Capital: the pilot zones of a deck turned into real rooms, the way the MGS2 Tanker study measured them
(owner, Dec 14: "Capital ship" built the Tanker way).

Measured on the Tanker's Deck-A (20 x 23 m for a whole deck): rooms 3-10 m, corridors 1-2.4 m, ceilings 2.7 m, a
corridor loop with rooms off it, every wall shared, corners closed. So here:
  - the mech halls, hangar, throne hall, lifts and the 14 m mech corridors stay as they are (the Tanker's holds);
  - each pilot zone (the light-green blocks on the owner's sheet, 300-5000 m2) is cut into rooms along its long side:
    a 2.4 m corridor down it (one side if the zone is narrow, the middle if wide, two corridors if wider still), room
    bands 6-9 m deep, rooms 5-9 m wide in a varied run (not one size repeated), each with a 1 m door onto the corridor;
  - the zone's own doors onto the mech corridor stay where the deck plan has them, and its corridor reaches them;
  - walls are the solid mass between rooms (corners can't stay open), doors cut clean through.
Output: rooms_<deck>.json and rooms_<deck>.png (white walls on black with sizes), plus a walk check."""
import json, math, os, sys
from shapely.geometry import shape, box, Point, LineString, Polygon, MultiPolygon, mapping
from shapely.ops import unary_union
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
CORR = 2.4          # corridor width (Tanker: 1-2.4 m)
BAND = (6.0, 9.0)   # room depth range
RUN = [7.0, 9.0, 6.0, 8.0, 5.5, 7.5]   # room widths along the corridor, cycled so rooms aren't all one size
DOOR = 1.0
WALL = 0.25


def polys(g):
    return [g] if isinstance(g, Polygon) else [p for p in getattr(g, "geoms", []) if isinstance(p, Polygon)]


def split_zone(zid, P, ext_doors, seed):
    """cut one pilot zone into corridors and rooms; returns ([(kind, poly)], [doors])"""
    x0, y0, x1, y1 = P.bounds
    along_y = (y1 - y0) >= (x1 - x0)
    W = (x1 - x0) if along_y else (y1 - y0)
    # how many corridors and where (offsets across the short side): narrow zones get one corridor along the side the
    # zone's door is on; wider ones a corridor down the middle of each strip, rooms either side no deeper than 9 m
    if W < 2 * BAND[0] + CORR - 0.5:
        side = 0
        if ext_doors:
            d = ext_doors[0]
            side = 0 if ((d[0] - x0) if along_y else (d[1] - y0)) < W / 2 else 1
        cors = [0.0] if side == 0 else [W - CORR]
    else:
        n = max(1, math.ceil((W - 0.5) / (2 * BAND[1] + CORR)))
        S = W / n
        cors = [j * S + S / 2 - CORR / 2 for j in range(n)]
    # bands between corridors
    edges = [0.0]
    for c in cors: edges += [c, c + CORR]
    edges.append(W)
    pieces = []
    def strip(a, b):   # a band across the short side from offset a to b, full length
        return box(x0 + a, y0, x0 + b, y1) if along_y else box(x0, y0 + a, x1, y0 + b)
    corr_polys = [strip(c, c + CORR).intersection(P) for c in cors]
    L0, L1 = (y0, y1) if along_y else (x0, x1)
    ends = []
    if len(cors) > 1:   # cross corridors at both ends: the corridors make a loop, like the Tanker's
        a0, a1 = cors[0], cors[-1] + CORR
        for t0 in (L0 + 0.0, L1 - CORR):
            e = (box(x0 + a0, t0, x0 + a1, t0 + CORR) if along_y else box(t0, y0 + a0, t0 + CORR, y0 + a1)).intersection(P)
            if not e.is_empty: ends.append(e)
    corr_polys += ends
    cut_ends = unary_union(ends) if ends else Polygon()
    k = seed
    bands = []
    for a, b in zip(edges[0::2], edges[1::2]):   # a band between two corridors deeper than 9 m: two rows back to back
        if b - a > BAND[1] + 0.5: bands += [(a, (a + b) / 2), ((a + b) / 2, b)]
        else: bands.append((a, b))
    for a, b in bands:
        if b - a < 2.0: continue
        t = L0
        while t < L1 - 0.5:
            w = RUN[k % len(RUN)]; k += 1
            t2 = min(L1, t + w)
            if L1 - t2 < 3.0: t2 = L1          # no thin leftovers at the end
            cell = (box(x0 + a, t, x0 + b, t2) if along_y else box(t, y0 + a, t2, y0 + b)).intersection(P).difference(cut_ends)
            for g in polys(cell):
                if g.area > 0.5: pieces.append(g)
            t = t2
    # small bits (< 9 m2 or thinner than 2 m) join the neighbour they share most wall with
    rooms = []
    for g in pieces:
        mrr = g.minimum_rotated_rectangle; xs, ys = mrr.exterior.coords.xy
        e = sorted(math.hypot(xs[i + 1] - xs[i], ys[i + 1] - ys[i]) for i in range(4))
        rooms.append([g, g.area >= 9.0 and e[0] >= 2.0])
    for r in rooms:
        if r[1]: continue
        best = max((o for o in rooms if o is not r and o[1]), key=lambda o: o[0].buffer(0.05).intersection(r[0].buffer(0.05)).area, default=None)
        if best is not None and best[0].buffer(0.05).intersects(r[0]):
            best[0] = unary_union([best[0], r[0]]).buffer(0.01, join_style=2).buffer(-0.01, join_style=2)
            r[0] = None
    out = [("corridor", c) for cp in corr_polys for c in polys(cp) if c.area > 1]
    out += [("room", r[0]) for r in rooms if r[0] is not None and r[1] or (r[0] is not None and r[0].area > 4)]
    # doors: each room to the corridor it shares the longest wall with (or, failing that, any neighbour)
    doors = []
    cor_u = unary_union([c for kk, c in out if kk == "corridor"]) if any(kk == "corridor" for kk, c in out) else Polygon()
    for kk, g in out:
        if kk != "room": continue
        best = None   # the single longest stretch of wall it shares with one corridor (a room between two corridors
        for kc, cp in out:   # would otherwise get its door in the middle of the room)
            if kc != "corridor": continue
            sh = g.buffer(0.15, join_style=2).intersection(cp.buffer(0.15, join_style=2))
            for piece in polys(sh):
                if piece.area >= 0.2 and (best is None or piece.area > best.area): best = piece
        if best is None: continue
        c = best.centroid; doors.append((c.x, c.y, DOOR))
    return out, doors, k


def build(deck):
    plan = json.load(open(os.path.join(HERE, "plan_%s.json" % deck)))
    R = plan["rooms"]
    keep, out_rooms, doors = [], [], []
    for d in plan["doors"]:   # deck-plan doors stay (zone to hall, hall to hall, mech doors)
        doors.append((d["at"][0], d["at"][1], min(d["w"], 12.0) if d["w"] > 4 else 1.6))
    k = 0
    for i, r in enumerate(R):
        P = shape(r["poly"]).buffer(0)
        if r["kind"] != "pilot" or P.area < 120:
            out_rooms.append({"id": r["id"], "kind": r["kind"], "poly": P, "zone": r["id"]}); continue
        ext = [tuple(d["at"]) for d in plan["doors"] if i in d["rooms"]]
        if P.centroid.x < -0.5: continue       # port side: built as the mirror of starboard below
        parts, ds, k = split_zone(r["id"], P, ext, k)
        for n, (kind, g) in enumerate(parts):
            out_rooms.append({"id": "%s_%s%d" % (r["id"], kind[0], n), "kind": kind, "poly": g, "zone": r["id"]})
        doors += ds
        # zone doors: the deck door lands in a room or corridor of the zone; make sure that piece reaches a corridor
    # mirror-true: port pilot zones are the starboard ones mirrored (the deck is symmetric)
    from shapely import affinity
    zc = {r["id"]: shape(r["poly"]).centroid.x for r in R}
    for rr in list(out_rooms):   # (zones on the centre line were built whole: not mirrored)
        if rr["kind"] in ("room", "corridor") and zc.get(rr["zone"], 0.0) > 0.5:
            out_rooms.append({"id": rr["id"] + "_p", "kind": rr["kind"], "poly": affinity.scale(rr["poly"], -1, 1, origin=(0, 0)), "zone": rr["zone"] + "_p"})
    centre_zones = [shape(r["poly"]) for r in R if r["kind"] == "pilot" and abs(zc[r["id"]]) <= 0.5]
    for (x, y, w) in list(doors):
        if any(z.buffer(1.0).contains(Point(x, y)) for z in centre_zones): continue
        if x > 0.5 and not any(abs(-x - x2) < 0.3 and abs(y - y2) < 0.3 for x2, y2, _ in doors): doors.append((-x, y, w))
    return out_rooms, doors


def walls_of(rooms, doors):
    deck = unary_union([r["poly"] for r in rooms])
    closed = deck.buffer(0.6, join_style=2).buffer(-0.6, join_style=2)
    mass = closed.buffer(WALL / 2, join_style=2).difference(unary_union([r["poly"].buffer(-WALL / 2, join_style=2) for r in rooms]))
    cuts = []
    for x, y, w in doors:
        P = Point(x, y)
        loc = mass.intersection(P.buffer(max(1.0, w / 2 + 0.5)))
        if loc.is_empty: continue
        bx = loc.bounds
        horiz = (bx[2] - bx[0]) >= (bx[3] - bx[1])
        cuts.append(box(x - w / 2, y - 1.0, x + w / 2, y + 1.0) if horiz else box(x - 1.0, y - w / 2, x + 1.0, y + w / 2))
    mass = mass.difference(unary_union(cuts)).buffer(0)
    mass = unary_union([g for g in polys(mass) if g.area > 0.05])
    if cuts:   # a doorway has floor under it even where the two rooms' outlines leave a gap
        closed = unary_union([closed] + [c.intersection(deck.buffer(1.5, join_style=2)) for c in cuts]).buffer(0)
    return closed, mass


def walk_check(rooms, mass, closed, start_kind="mech"):
    """the walkable floor (deck minus walls), shrunk by a 0.25 m person radius; every room must lie in the same piece
    as the biggest mech hall"""
    floor = closed.difference(mass.buffer(0.02)).buffer(-0.25, join_style=2)
    big = max((r for r in rooms if r["kind"] == start_kind), key=lambda r: r["poly"].area)
    main = max((g for g in polys(floor) if g.intersects(big["poly"])), key=lambda g: g.intersection(big["poly"]).area)
    miss = []
    for r in rooms:
        inner = r["poly"].buffer(-0.5, join_style=2)
        if inner.is_empty: inner = r["poly"]
        if main.intersection(inner).area < 0.3 * inner.area: miss.append(r["id"])
    return miss


COL = {"mech": (200, 60, 50), "core": (250, 130, 0), "lift": (240, 200, 0), "hall": (120, 120, 130), "corridor": (90, 160, 210), "room": (60, 110, 200), "pilot": (60, 110, 200)}


def draw(deck, rooms, mass, miss, path, sc=4):
    deckp = unary_union([r["poly"] for r in rooms]); x0, y0, x1, y1 = deckp.bounds; pad = 12
    W = int((x1 - x0 + 2 * pad) * sc); H = int((y1 - y0 + 2 * pad) * sc) + 90
    im = Image.new("RGB", (W, H), (0, 0, 0)); dr = ImageDraw.Draw(im)
    T = lambda x, y: ((x - x0 + pad) * sc, (y - y0 + pad) * sc + 90)
    for r in rooms:
        c = tuple(int(v * 0.3) for v in COL[r["kind"]])
        for g in polys(r["poly"]): dr.polygon([T(*p) for p in g.exterior.coords], fill=c)
    for g in polys(mass):
        dr.polygon([T(*p) for p in g.exterior.coords], fill=(255, 255, 255))
        for h in g.interiors: dr.polygon([T(*p) for p in h.coords], fill=(0, 0, 0))
    f = ImageFont.truetype(FONT, 11)
    for r in rooms:
        if r["kind"] != "room": continue
        b = r["poly"].bounds; c = r["poly"].representative_point()
        dr.text(T(c.x, c.y), "%.0fx%.0f" % (b[2] - b[0], b[3] - b[1]), font=f, fill=(150, 210, 255), anchor="mm")
    for rid in miss:
        r = [q for q in rooms if q["id"] == rid][0]; c = r["poly"].representative_point(); x, y = T(c.x, c.y)
        dr.ellipse([x - 8, y - 8, x + 8, y + 8], outline=(255, 0, 0), width=3)
    F = ImageFont.truetype(FONT, 30); g = (255, 210, 80)
    nroom = sum(1 for r in rooms if r["kind"] == "room")
    dr.text((20, 14), "IMPERIUM CAPITAL - %s - Tanker-scale rooms (%d rooms, %d cut off)" % (deck.upper(), nroom, len(miss)), font=F, fill=(255, 255, 255))
    dr.text((20, 54), "red = mech halls (stay big)  grey = 14 m mech corridors  blue = rooms  light blue = 2.4 m corridors  white = walls", font=ImageFont.truetype(FONT, 18), fill=g)
    dr.line([(W - 40 - 20 * sc, 30), (W - 40, 30)], fill=(255, 255, 255), width=4)
    dr.text((W - 40 - 10 * sc, 40), "20 m", font=ImageFont.truetype(FONT, 16), fill=(255, 255, 255), anchor="mt")
    ax0 = T(x0, y1)[0]; ay = T(x0, y1)[1] + 30
    dr.line([(ax0, ay), (T(x1, y1)[0], ay)], fill=g, width=2); dr.text(((ax0 + T(x1, y1)[0]) / 2, ay + 6), "%.0f m" % (x1 - x0), font=ImageFont.truetype(FONT, 18), fill=g, anchor="mt")
    im.save(path)


if __name__ == "__main__":
    for deck in (sys.argv[1:] or ["main"]):
        rooms, doors = build(deck)
        closed, mass = walls_of(rooms, doors)
        miss = walk_check(rooms, mass, closed)
        for it in range(10):   # anything still cut off gets a door onto the reached neighbour it shares most wall with
            if not miss: break
            byid = {r["id"]: r for r in rooms}
            reached = [r for r in rooms if r["id"] not in miss]
            added = 0
            for rid in miss:
                g = byid[rid]["poly"]; best = None
                for o in reached:
                    bd = 0.6 if it < 4 else 1.5
                    sh = g.buffer(bd, join_style=2).intersection(o["poly"].buffer(bd, join_style=2))
                    for piece in polys(sh):
                        if piece.area > 1.5 and (best is None or piece.area > best[0].area): best = (piece, o)
                if best is None: continue
                c = best[0].centroid
                w = 4.0 if byid[rid]["kind"] in ("mech", "lift", "core") and best[1]["kind"] in ("mech", "hall", "lift", "core") else 1.2
                doors.append((c.x, c.y, w)); added += 1
            if not added: break
            closed, mass = walls_of(rooms, doors)
            miss = walk_check(rooms, mass, closed)
        draw(deck, rooms, mass, miss, os.path.join(HERE, "rooms_%s.jpg" % deck))
        json.dump({"deck": deck, "rooms": [{"id": r["id"], "kind": r["kind"], "zone": r["zone"], "poly": mapping(r["poly"])} for r in rooms],
                   "doors": doors, "walls": mapping(mass)}, open(os.path.join(HERE, "rooms_%s.json" % deck), "w"))
        print(deck, "rooms", sum(1 for r in rooms if r["kind"] == "room"), "corridors", sum(1 for r in rooms if r["kind"] == "corridor"), "cut off", len(miss), miss[:12])
