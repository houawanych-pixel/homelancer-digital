#!/usr/bin/env python3
"""Clean engineering redraw of the Imperium Capital decks (owner, Dec 13: "choppiness ... open lines that need to be
connected"). Reads deck_<name>.json (left untouched), straightens every room and hall (simplify, snap to a 0.5 m grid,
square up near-axis edges), mirrors the starboard half onto port about the ship axis, closes slivers so the outline is
one unbroken line, cuts the standard doors back in and draws white-on-black plans with dimensions.
Writes deck_<name>_clean.png and deck_<name>_clean.json (review only; the game still uses the original decks)."""
import json, math, os, sys
from shapely.geometry import shape, mapping, Polygon, MultiPolygon, box, LineString
from shapely.ops import unary_union
from shapely import affinity, set_precision
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
PX_M = 10.0            # source px per metre
GRID = 5.0             # 0.5 m
SC = 2                 # render scale
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
NAMES = {"lower2": "LOWER DECK 2", "lower": "LOWER DECK", "main": "MAIN DECK", "upper": "UPPER DECK", "upper2": "UPPER DECK 2"}


def polys(g):
    if g.is_empty: return []
    return [g] if isinstance(g, Polygon) else [p for p in getattr(g, "geoms", []) if isinstance(p, Polygon)]


def square(p: Polygon, tol=GRID) -> Polygon:
    """simplify, snap to the grid, and make near-horizontal / near-vertical edges exact"""
    p = p.buffer(0).simplify(2.5, preserve_topology=True)
    out = []
    for ring in [p.exterior] + list(p.interiors):
        pts = [(round(x / GRID) * GRID, round(y / GRID) * GRID) for x, y in ring.coords[:-1]]
        n = len(pts)
        for _ in range(2):
            for i in range(n):
                a, b = pts[i], pts[(i + 1) % n]
                if abs(a[1] - b[1]) <= tol and abs(a[0] - b[0]) > abs(a[1] - b[1]):
                    y = round((a[1] + b[1]) / 2 / GRID) * GRID
                    pts[i] = (a[0], y); pts[(i + 1) % n] = (b[0], y)
                elif abs(a[0] - b[0]) <= tol and abs(a[1] - b[1]) > abs(a[0] - b[0]):
                    x = round((a[0] + b[0]) / 2 / GRID) * GRID
                    pts[i] = (x, a[1]); pts[(i + 1) % n] = (x, b[1])
        out.append(pts)
    q = Polygon(out[0], out[1:]).buffer(0)
    q = max(polys(q), key=lambda g: g.area) if polys(q) else p
    return Polygon(q.exterior.coords).simplify(0.01)


def mirror_true(g, mx):
    big = 1e5
    right = g.intersection(box(mx, -big, big, big))
    return unary_union([right, affinity.scale(right, -1, 1, origin=(mx, 0))]).buffer(0)


def clean(d):
    mx = float(d["mirror_x"])
    rooms = {}
    for name, gj in d["rooms"].items():
        rooms[name] = square(shape(gj))
    # mirror: starboard rooms win, port partners become their mirror; centre rooms are made symmetric
    names = list(rooms)
    for n in names:
        p = rooms[n]; cx = p.centroid.x
        if abs(cx - mx) < 6:
            q = mirror_true(p, mx)
            rooms[n] = max(polys(q), key=lambda g: g.area) if polys(q) else p
        elif cx > mx:
            m = affinity.scale(p, -1, 1, origin=(mx, 0))
            best = min((o for o in names if rooms[o].centroid.x < mx),
                       key=lambda o: rooms[o].centroid.distance(m.centroid), default=None)
            if best is not None and rooms[best].centroid.distance(m.centroid) < 40:
                rooms[best] = m
    halls = unary_union([square(shape(h)) for h in d["halls"]]).buffer(0)
    halls = mirror_true(halls, mx)
    floor = unary_union(list(rooms.values()) + [halls])
    floor = floor.buffer(3, join_style=2).buffer(-3, join_style=2)          # close slivers and open seams
    floor = mirror_true(floor, mx)
    floor = unary_union([g for g in polys(floor) if g.area > 400])
    floor = set_precision(floor, 0.5)
    # doors: the source's door points, mirrored to match; kept only where they sit on a room edge
    doors = []
    for x, y, ax in d["doors"]:
        x = float(x); y = float(y)
        for px in ([x, 2 * mx - x] if abs(x - mx) > 6 else [x]):
            doors.append((px, y, ax))
    uniq = []
    for p in doors:
        if all(math.hypot(p[0] - q[0], p[1] - q[1]) > 6 for q in uniq): uniq.append(p)
    return rooms, halls, floor, uniq, mx


def draw(dname, rooms, floor, doors, mx, lifts, out_png):
    minx, miny, maxx, maxy = floor.bounds
    pad = 90
    W = int((maxx - minx + 2 * pad) * SC) + 1; H = int((maxy - miny + 2 * pad + 40) * SC) + 1
    im = Image.new("RGB", (W, H), (0, 0, 0)); dr = ImageDraw.Draw(im)
    T = lambda x, y: ((x - minx + pad) * SC, (y - miny + pad + 40) * SC)
    door_w = 16.0
    cuts = unary_union([box(x - door_w / 2, y - 5, x + door_w / 2, y + 5) if ax == "h" else box(x - 5, y - door_w / 2, x + 5, y + door_w / 2)
                        for x, y, ax in doors])
    lines = []
    for g in polys(floor):                                     # the outline: one closed line per ring
        for r in [g.exterior] + list(g.interiors): lines.append(LineString(r.coords))
    drawn = unary_union(lines)
    for n, p in sorted(rooms.items(), key=lambda kv: -kv[1].area):   # room walls inside the floor; a wall already
        L = LineString(p.exterior.coords).difference(drawn.buffer(4))  # drawn within 0.7 m is the same wall (no doubles)
        lines.append(L); drawn = unary_union([drawn, L])
    lw = int(2.0 * SC)
    for L in lines:
        L = L.difference(cuts) if not L.is_empty else L
        for seg in ([L] if isinstance(L, LineString) else list(getattr(L, "geoms", []))):
            if seg.is_empty or seg.length < 9: continue   # no stubs under 0.9 m
            dr.line([T(*c) for c in seg.coords], fill=(255, 255, 255), width=lw, joint="curve")
    # labels fitted inside each room
    for n, p in rooms.items():
        txt = n.upper().replace(" (PORT)", "\n(PORT)").replace(" (STARBOARD)", "\n(STBD)")
        bx = p.bounds; bw = (bx[2] - bx[0]) * SC * 0.86; bh = (bx[3] - bx[1]) * SC * 0.7
        for fs in range(22, 7, -1):
            f = ImageFont.truetype(FONT, fs)
            l, t, r, b = dr.multiline_textbbox((0, 0), txt, font=f, align="center")
            if r - l <= bw and b - t <= bh: break
        c = p.representative_point(); cx, cy = T(c.x, c.y)
        dr.multiline_text((cx - (r - l) / 2, cy - (b - t) / 2), txt, font=f, fill=(140, 220, 255), align="center")
    # dimensions: overall length and width, and a 10 m bar
    f = ImageFont.truetype(FONT, 22)
    L_m = (maxy - miny) / PX_M; W_m = (maxx - minx) / PX_M
    x0, y0 = T(minx, miny); x1, y1 = T(maxx, maxy)
    dx = x0 - 50
    dr.line([(dx, y0), (dx, y1)], fill=(255, 210, 80), width=3)
    for yy in (y0, y1): dr.line([(dx - 12, yy), (dx + 12, yy)], fill=(255, 210, 80), width=3)
    dr.text((dx - 18, (y0 + y1) / 2), "%.1f m" % L_m, font=f, fill=(255, 210, 80), anchor="rm")
    dy = y1 + 50
    dr.line([(x0, dy), (x1, dy)], fill=(255, 210, 80), width=3)
    for xx in (x0, x1): dr.line([(xx, dy - 12), (xx, dy + 12)], fill=(255, 210, 80), width=3)
    dr.text(((x0 + x1) / 2, dy + 16), "%.1f m" % W_m, font=f, fill=(255, 210, 80), anchor="mt")
    bx0 = W - 40 - 10 * PX_M * SC
    dr.line([(bx0, 60), (W - 40, 60)], fill=(255, 255, 255), width=5)
    dr.text(((bx0 + W - 40) / 2, 72), "10 m", font=f, fill=(255, 255, 255), anchor="mt")
    dr.text((30, 24), "IMPERIUM CAPITAL - %s (clean plan)" % NAMES.get(dname, dname.upper()), font=ImageFont.truetype(FONT, 30), fill=(255, 255, 255))
    im.save(out_png)


def run(dname):
    src = os.path.join(HERE, "plan.json" if dname == "main" else "deck_%s.json" % dname)
    d = json.load(open(src))
    rooms, halls, floor, doors, mx = clean(d)
    draw(dname, rooms, floor, doors, mx, d.get("lifts", []), os.path.join(HERE, "deck_%s_clean.png" % dname))
    json.dump({"deck": dname, "px_per_m": PX_M, "mirror_x": mx, "rooms": {n: mapping(p) for n, p in rooms.items()},
               "halls": mapping(halls), "floor": mapping(floor), "doors": doors,
               "source": os.path.basename(src) + " cleaned by clean_decks.py"},
              open(os.path.join(HERE, "deck_%s_clean.json" % dname), "w"))
    ring_count = sum(1 + len(g.interiors) for g in polys(floor))
    print(dname, "rooms", len(rooms), "floor pieces", len(polys(floor)), "rings", ring_count, "doors", len(doors))


if __name__ == "__main__":
    for n in (sys.argv[1:] or ["upper"]): run(n)
