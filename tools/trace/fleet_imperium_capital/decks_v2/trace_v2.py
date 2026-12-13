#!/usr/bin/env python3
"""Imperium Capital decks v2: traced from the owner's colour deck sheet (source.jpg, Dec 13 2026; the five decks of
route map Correction 2, left to right UPPER 2, UPPER, MAIN, LOWER, LOWER 2).

Colours on the sheet: light green = pilot rooms, dark green / dark blue = mech halls and bays, light blue =
corridors, yellow squares = lifts A-D, orange = reactor / lift hub. Each colour area is read as its own room (the dark
outlines between them are the walls), straightened onto a grid, mirrored about the deck's own axis (the starboard
half wins), and given one standard door to its best neighbour. Writes per deck: plan_<deck>.json (metres) and the
review sheets plans.png (white lines on black, with dimensions) and plans_on_source.jpg (red over the sheet)."""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
import cv2
from shapely.geometry import Polygon, MultiPolygon, LineString, box, mapping, Point
from shapely.ops import unary_union
from shapely import affinity

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
DECKS = ["upper2", "upper", "main", "lower", "lower2"]
TITLE = {"upper2": "UPPER DECK 2", "upper": "UPPER DECK", "main": "MAIN DECK", "lower": "LOWER DECK", "lower2": "LOWER DECK 2"}
SHIP_LEN_M = 600.0          # the route map's scale: the whole ship (main deck tip to tail) is 600 m
SNAP = 1.0                  # straighten onto a 1 m grid
DOOR_MECH = 12.0            # door widths in metres (mech halls / pilot rooms)
DOOR_PILOT = 4.0


def masks(im):
    R, G, B = im[..., 0], im[..., 1], im[..., 2]
    m = {
        "pilot": (G > R + 25) & (G > B + 25) & (G > 165),
        "mech": ((G > R + 40) & (G > B + 40) & (G < 165) & (G > 90)) | ((B > 130) & (B > R + 80) & (G < 130)),
        "hall": (B > 200) & (G > 160) & (R < 160) & (B > R + 60),
        "lift": (R > 190) & (G > 170) & (B < 130),
        "core": (R > 200) & (G > 90) & (G < 190) & (B < 90),
    }
    # the Lower Deck hangar bay is drawn plain grey: the grey piece round its centre
    grey = (np.abs(R - 225) < 9) & (np.abs(G - 230) < 9) & (np.abs(B - 233) < 9)
    lab, _ = nd.label(grey)
    hb = lab == lab[650, 1820]
    m["mech"] = m["mech"] | nd.binary_closing(hb, iterations=3)
    return m


def comps(mask, min_px, close=2):
    mk = nd.binary_closing(mask, iterations=close)
    mk = nd.binary_fill_holes(mk)
    lab, n = nd.label(mk)
    out = []
    for i in range(1, n + 1):
        c = lab == i
        if c.sum() < min_px: continue
        cs, _ = cv2.findContours(c.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        cs = max(cs, key=cv2.contourArea)
        if len(cs) < 3: continue
        p = Polygon(cs[:, 0, :]).buffer(0)
        if p.area > 0: out.append(p)
    return out


def square(p, s):
    """straighten: simplify, snap to the grid, make near-axis edges exact"""
    p = p.buffer(0).simplify(1.2 * s, preserve_topology=True)
    if isinstance(p, MultiPolygon): p = max(p.geoms, key=lambda g: g.area)
    pts = [(round(x / s) * s, round(y / s) * s) for x, y in p.exterior.coords[:-1]]
    n = len(pts)
    for _ in range(2):
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            if abs(a[1] - b[1]) <= 1.5 * s and abs(a[0] - b[0]) > abs(a[1] - b[1]):
                y = round((a[1] + b[1]) / 2 / s) * s; pts[i] = (a[0], y); pts[(i + 1) % n] = (b[0], y)
            elif abs(a[0] - b[0]) <= 1.5 * s and abs(a[1] - b[1]) > abs(a[0] - b[0]):
                x = round((a[0] + b[0]) / 2 / s) * s; pts[i] = (x, a[1]); pts[(i + 1) % n] = (x, b[1])
    q = Polygon(pts).buffer(0)
    if isinstance(q, MultiPolygon): q = max(q.geoms, key=lambda g: g.area)
    return q.simplify(0.01) if q.area > 0 else p


def mirror_rooms(rooms, ax):
    """rooms: list of (kind, poly). Keep the starboard (right) half; port is its mirror; centre rooms made symmetric"""
    out = []
    big = 1e5
    for kind, p in rooms:
        c = p.centroid.x
        if p.bounds[0] < ax - 0.5 and p.bounds[2] > ax + 0.5:       # spans the axis
            r = p.intersection(box(ax, -big, big, big))
            q = unary_union([r, affinity.scale(r, -1, 1, origin=(ax, 0))]).buffer(0)
            if isinstance(q, MultiPolygon): q = max(q.geoms, key=lambda g: g.area)
            out.append((kind, q))
        elif c >= ax:
            out.append((kind, p)); out.append((kind, affinity.scale(p, -1, 1, origin=(ax, 0))))
    return out


def trace():
    im = np.array(Image.open(os.path.join(HERE, "source.jpg")).convert("RGB")).astype(int)
    H, W = im.shape[:2]
    M = masks(im)
    allm = np.zeros((H, W), bool)
    for v in M.values(): allm |= v
    # deck panels: five columns of coloured floor
    cols = nd.binary_closing(allm.any(0), iterations=25)
    lab, n = nd.label(cols)
    spans = sorted([(np.where(lab == i)[0].min(), np.where(lab == i)[0].max()) for i in range(1, n + 1)])
    spans = [s for s in spans if s[1] - s[0] > 150]
    assert len(spans) == 5, spans
    # scale: the main deck's floor runs nose to tail
    ys = np.where(allm[:, spans[2][0]:spans[2][1]].any(1))[0]
    m_per_px = SHIP_LEN_M / float(ys.max() - ys.min())
    decks = {}
    for dn, (x0, x1) in zip(DECKS, spans):
        x0 -= 10; x1 += 10
        sub = {k: v[:, x0:x1] for k, v in M.items()}
        floor = np.zeros_like(sub["pilot"])
        for v in sub.values(): floor |= v
        fx = np.where(floor.any(0))[0]
        ax_px = (fx.min() + fx.max()) / 2.0
        rooms = []
        for kind, min_px in (("mech", 250), ("pilot", 120), ("hall", 80), ("lift", 120), ("core", 300)):
            for p in comps(sub[kind], min_px, close=1 if kind in ("hall", "lift") else 2):
                q = affinity.scale(p, m_per_px, m_per_px, origin=(0, 0))
                rooms.append((kind, q))
        ax = ax_px * m_per_px
        rooms = [(k, square(p, SNAP)) for k, p in rooms]
        rooms = mirror_rooms(rooms, ax)
        # shift so the axis is x = 0 and the deck's top is y = 0 (same y for every deck: lifts line up)
        rooms = [(k, affinity.translate(p, -ax, -ys.min() * m_per_px)) for k, p in rooms]
        decks[dn] = {"rooms": rooms, "src": (x0, x1, ax_px)}
    return decks, m_per_px, ys.min(), im


def doors_and_names(dn, rooms):
    """doors: every shared wall between a public space (corridor, mech hall, lift, hub) and its neighbour gets one
    standard door at its middle; pilot rooms that are still cut off get one door to their best pilot neighbour"""
    walls_gap = 6.0   # the drawn outlines are 4-6 m thick at this scale
    grown = [p.buffer(walls_gap / 2 + 0.6) for _, p in rooms]
    public = ("hall", "mech", "lift", "core")
    shared = {}
    for i in range(len(rooms)):
        for j in range(i + 1, len(rooms)):
            sh = grown[i].intersection(grown[j])
            if sh.is_empty or sh.area < 4: continue
            mrr = sh.minimum_rotated_rectangle
            xs, ys = mrr.exterior.coords.xy
            e = sorted(math.hypot(xs[k + 1] - xs[k], ys[k + 1] - ys[k]) for k in range(4))
            if e[-1] < 5: continue
            shared[(i, j)] = (e[-1], sh.centroid)
    def door(i, j):
        ln, c = shared[(i, j)] if (i, j) in shared else shared[(j, i)]
        ki, kj = rooms[i][0], rooms[j][0]
        mech = ki != "pilot" and kj != "pilot"
        return {"at": [round(c.x, 1), round(c.y, 1)], "w": DOOR_MECH if mech else DOOR_PILOT, "rooms": [i, j]}
    doors = [door(i, j) for (i, j) in shared if rooms[i][0] in public or rooms[j][0] in public]
    for _ in range(6):
        hubs = [i for i, (k, _) in enumerate(rooms) if k in ("lift", "hall")]
        if not hubs: break
        seen = reach(rooms, doors, max(hubs, key=lambda i: rooms[i][1].area))
        added = False
        for (i, j), (ln, c) in sorted(shared.items(), key=lambda kv: -kv[1][0]):
            if (i in seen) != (j in seen):
                doors.append(door(i, j)); seen |= reach(rooms, doors, i if i in seen else j); added = True
        if not added: break
    return doors


def reach(rooms, doors, start):
    adj = {i: set() for i in range(len(rooms))}
    for d in doors:
        a, b = d["rooms"]; adj[a].add(b); adj[b].add(a)
    seen = {start}; st = [start]
    while st:
        u = st.pop()
        for v in adj[u]:
            if v not in seen: seen.add(v); st.append(v)
    return seen


COL = {"mech": (200, 60, 50), "pilot": (60, 140, 230), "hall": (230, 230, 230), "lift": (240, 200, 0), "core": (250, 130, 0)}


def draw(decks, path, scale=2.2):
    font = ImageFont.truetype(FONT, 16); big = ImageFont.truetype(FONT, 26)
    widths = []
    for dn in DECKS:
        u = unary_union([p for _, p in decks[dn]["rooms"]]); widths.append(u.bounds)
    pad = 40
    colw = [int((b[2] - b[0]) * scale) + 2 * pad for b in widths]
    Hm = max(b[3] for b in widths)
    W = sum(colw) + 40; Hh = int(Hm * scale) + 220
    im = Image.new("RGB", (W, Hh), (0, 0, 0)); dr = ImageDraw.Draw(im)
    xo = 20
    for dn, b, cw in zip(DECKS, widths, colw):
        ox = xo + pad - b[0] * scale; oy = 90
        T = lambda x, y: (ox + x * scale, oy + y * scale)
        rooms = decks[dn]["rooms"]; doors = decks[dn]["doors"]
        cut = unary_union([Point(d["at"]).buffer(d["w"] / 2) for d in doors]) if doors else Polygon()
        for k, p in rooms:
            fill = tuple(int(c * 0.28) for c in COL[k])
            dr.polygon([T(*c) for c in p.exterior.coords], fill=fill)
        for k, p in rooms:
            L = LineString(p.exterior.coords).difference(cut)
            for g in ([L] if isinstance(L, LineString) else list(getattr(L, "geoms", []))):
                if g.length > 0.8: dr.line([T(*c) for c in g.coords], fill=(255, 255, 255), width=2)
        dr.text((xo + cw / 2, 30), TITLE[dn], font=big, fill=(255, 255, 255), anchor="mt")
        dr.text((xo + cw / 2, 62), "%.0f m wide" % (b[2] - b[0]), font=font, fill=(255, 210, 80), anchor="mt")
        dr.text((xo + cw / 2, oy + b[3] * scale + 14), "%.0f m long" % (b[3] - b[1]), font=font, fill=(255, 210, 80), anchor="mt")
        bad = decks[dn].get("unreached", [])
        for i in bad:
            c = rooms[i][1].representative_point(); x, y = T(c.x, c.y)
            dr.ellipse([x - 6, y - 6, x + 6, y + 6], outline=(255, 0, 0), width=3)
        xo += cw
    yk = Hh - 60; xk = 30
    for k, nm in (("mech", "mech hall / bay"), ("pilot", "pilot room"), ("hall", "corridor"), ("lift", "lift"), ("core", "reactor / hub")):
        dr.rectangle([xk, yk, xk + 22, yk + 22], fill=tuple(int(c * 0.5) for c in COL[k]), outline=(255, 255, 255))
        dr.text((xk + 30, yk + 2), nm, font=font, fill=(255, 255, 255)); xk += 230
    dr.line([(W - 260, yk + 11), (W - 260 + 50 * scale, yk + 11)], fill=(255, 255, 255), width=4)
    dr.text((W - 260 + 25 * scale, yk + 18), "50 m", font=font, fill=(255, 255, 255), anchor="mt")
    im.save(path)


def main():
    decks, mpp, ytop, src = trace()
    report = {}
    for dn in DECKS:
        rooms = decks[dn]["rooms"]
        doors = doors_and_names(dn, rooms)
        decks[dn]["doors"] = doors
        lifts = [i for i, (k, _) in enumerate(rooms) if k == "lift"]
        hubs = [i for i, (k, _) in enumerate(rooms) if k in ("lift", "hall")]
        start = max(hubs, key=lambda i: rooms[i][1].area) if hubs else 0
        seen = reach(rooms, doors, start)
        # cut-off rooms (the sheet leaves gaps): a short link corridor to the nearest joined room, doors at both ends
        from shapely.ops import nearest_points
        links = 0
        while len(seen) < len(rooms) and links < 40:
            best = None
            for i in range(len(rooms)):
                if i in seen: continue
                for j in seen:
                    dd = rooms[i][1].distance(rooms[j][1])
                    if best is None or dd < best[0]: best = (dd, i, j)
            dd, i, j = best
            a, b = nearest_points(rooms[i][1], rooms[j][1])
            w = DOOR_MECH if rooms[i][0] in ("lift", "mech", "core") else DOOR_PILOT + 2
            link = LineString([a, b]).buffer(w / 2, cap_style=2).buffer(0) if a.distance(b) > 0.1 else Point(a).buffer(w / 2)
            rooms.append(("hall", link)); k = len(rooms) - 1
            doors.append({"at": [round(a.x, 1), round(a.y, 1)], "w": w, "rooms": [i, k]})
            doors.append({"at": [round(b.x, 1), round(b.y, 1)], "w": w, "rooms": [k, j]})
            seen = reach(rooms, doors, start); links += 1
        decks[dn]["unreached"] = [i for i in range(len(rooms)) if i not in seen]
        report[dn] = {"links": links, "rooms": len(rooms), "lifts": len(lifts), "doors": len(doors), "unreached": len(decks[dn]["unreached"])}
        json.dump({"deck": dn, "units": "m", "axis_x": 0.0, "m_per_src_px": mpp,
                   "rooms": [{"id": "%s_%d" % (dn, i), "kind": k, "poly": mapping(p)} for i, (k, p) in enumerate(rooms)],
                   "doors": doors}, open(os.path.join(HERE, "plan_%s.json" % dn), "w"))
    draw(decks, os.path.join(HERE, "plans.png"))
    print(json.dumps(report), "m/px %.3f" % mpp)


if __name__ == "__main__":
    main()
