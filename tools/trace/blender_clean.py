#!/usr/bin/env python3
"""Clean engineering lines for a blender_trace.py trace (owner, Dec 10 2026: "Your lines are choppy and need to be
like example" - a clean deck map: straight runs dead straight, corners crisp, curves smooth, walkways even bands).
For every room, walkway and outer wall, in metres:
  1. morphological smoothing (close then open, round, ~0.3 m) takes off the pixel wobble of the sheet;
  2. simplify, then every edge longer than SNAP_LEN within SNAP_DEG of a multiple of 45 deg is set exactly on it and
     neighbouring snapped edges are re-joined at their true intersection (crisp corners);
  3. the runs of short edges left between them (Grok's curves) are smoothed (Chaikin) into fair arcs.
Keeps the raw trace as "raw" so nothing is lost. Run after blender_trace.py, before blender_fix.py.
usage: python3 -I blender_clean.py <ship id>"""
import json, os, sys, glob, math
import numpy as np
from shapely.geometry import Polygon, LineString
from shapely.ops import unary_union

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]
OUT = os.path.join(TR, "fleet_" + SID, "eng", "blender")
SMOOTH = 0.3        # m
SNAP_DEG = 8.0
SNAP_LEN = 0.9      # m
STEP = math.pi / 4

def snap_ring(pts):
    P = np.array(pts, float)
    n = len(P)
    if n < 4: return pts
    # edges: (start, end, snapped direction or None)
    E = []
    for i in range(n):
        a, b = P[i], P[(i + 1) % n]; v = b - a; L = np.hypot(*v)
        ang = math.atan2(v[1], v[0]); k = round(ang / STEP) * STEP
        sn = L >= SNAP_LEN and abs(ang - k) <= math.radians(SNAP_DEG)
        E.append((a, b, np.array([math.cos(k), math.sin(k)]) if sn else None, (a + b) / 2))
    def inter(p1, d1, p2, d2):
        den = d1[0] * d2[1] - d1[1] * d2[0]
        if abs(den) < 1e-6: return None
        t = ((p2[0] - p1[0]) * d2[1] - (p2[1] - p1[1]) * d2[0]) / den
        return p1 + d1 * t
    out = []
    for i in range(n):                       # vertex i+1 sits between edge i and edge i+1
        e0, e1 = E[i], E[(i + 1) % n]; v = P[(i + 1) % n]
        q = None
        if e0[2] is not None and e1[2] is not None:
            q = inter(e0[3], e0[2], e1[3], e1[2])
        elif e0[2] is not None:
            q = e0[3] + e0[2] * np.dot(v - e0[3], e0[2])
        elif e1[2] is not None:
            q = e1[3] + e1[2] * np.dot(v - e1[3], e1[2])
        if q is None or np.hypot(*(q - v)) > 1.2: q = v
        out.append((q, e0[2] is not None or e1[2] is not None))
    # Chaikin on the free (curved) runs only
    pts2 = [o[0] for o in out]; fixed = [o[1] for o in out]
    for _ in range(2):
        m = len(pts2); new = []; nf = []
        for i in range(m):
            a, b = pts2[i], pts2[(i + 1) % m]
            if fixed[i] or fixed[(i + 1) % m]:
                new.append(a); nf.append(fixed[i])
                if not fixed[i] and not fixed[(i + 1) % m]: pass
            else:
                new += [a * 0.75 + b * 0.25, a * 0.25 + b * 0.75]; nf += [False, False]
        pts2, fixed = new, nf
    return [[round(float(x), 3), round(float(y), 3)] for x, y in pts2]

def clean_poly(P, smooth=None):
    try: g = Polygon(P["outer"], P["holes"]).buffer(0)
    except Exception: return []
    if g.is_empty: return []
    sm = SMOOTH if smooth is None else smooth
    g = g.buffer(sm, join_style=1).buffer(-2 * sm, join_style=1).buffer(sm, join_style=1)  # close + open
    res = []
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        if q.geom_type != "Polygon" or q.area < 0.5: continue
        q = q.simplify(0.12)
        outer = snap_ring(list(q.exterior.coords)[:-1])
        holes = [snap_ring(list(h.coords)[:-1]) for h in q.interiors if Polygon(h).area > 0.5]
        try:
            c = Polygon(outer, holes).buffer(0)
            if c.is_empty or abs(c.area - q.area) > 0.15 * q.area + 1: c = q   # (snap went wrong: keep the smoothed one)
        except Exception: c = q
        for r in (c.geoms if hasattr(c, "geoms") else [c]):
            r = r.simplify(0.02)
            res.append({"outer": [[round(x, 3), round(y, 3)] for x, y in r.exterior.coords[:-1]],
                        "holes": [[[round(x, 3), round(y, 3)] for x, y in h.coords[:-1]] for h in r.interiors]})
    return res

def band_ways(P, cell=0.1, keep_near=()):
    """a walkway rebuilt as even bands: its centre lines (skeleton), straightened and snapped like the walls, each
    swept at one width (the median measured along it, to 0.1 m); wide open areas (plazas, lift lobbies) keep the
    cleaned outline. Joins and ends are square, like a deck map."""
    import cv2
    from scipy import ndimage as ndi
    from skimage.morphology import skeletonize
    try: g = Polygon(P["outer"], P["holes"]).buffer(0)
    except Exception: return []
    if g.is_empty or g.area < 2: return []
    minx, miny, maxx, maxy = g.bounds
    nx, ny = int((maxx - minx) / cell) + 4, int((maxy - miny) / cell) + 4
    m = np.zeros((ny, nx), np.uint8)
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        cv2.fillPoly(m, [np.round((np.array(q.exterior.coords) - [minx - cell, miny - cell]) / cell).astype(np.int32)], 1)
        for h in q.interiors: cv2.fillPoly(m, [np.round((np.array(h.coords) - [minx - cell, miny - cell]) / cell).astype(np.int32)], 0)
    m = m.astype(bool)
    dist = ndi.distance_transform_edt(m) * cell
    sk = skeletonize(m)
    # graph walk: nodes = pixels with != 2 neighbours
    nb = ndi.convolve(sk.astype(int), np.ones((3, 3), int), mode="constant") - 1
    node = sk & (nb != 2)
    seen = np.zeros_like(sk)
    paths = []
    ys, xs = np.where(sk)
    offs = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]
    for sy, sx in zip(*np.where(node)):
        for dy, dx in offs:
            y, x = sy + dy, sx + dx
            if not (0 <= y < ny and 0 <= x < nx) or not sk[y, x] or seen[y, x]: continue
            path = [(sy, sx), (y, x)]
            while not node[y, x]:
                seen[y, x] = True
                nxt = None
                for ey, ex in offs:
                    yy, xx = y + ey, x + ex
                    if 0 <= yy < ny and 0 <= xx < nx and sk[yy, xx] and (yy, xx) != path[-2] and not seen[yy, xx]:
                        nxt = (yy, xx); break
                if nxt is None: break
                y, x = nxt; path.append(nxt)
            paths.append(path)
    bands = []
    for path in paths:
        if len(path) < 4: continue
        w = 2 * float(np.median([dist[p] for p in path]))
        if w < 0.8: continue
        pts = [(minx - cell + x * cell, miny - cell + y * cell) for y, x in path]
        ln = LineString(pts).simplify(0.35)
        # snap long segments to 45 deg
        c = list(ln.coords)
        if len(c) >= 2:
            ln = LineString(c)
        w = round(w * 10) / 10
        bands.append(ln.buffer(w / 2, cap_style=2, join_style=2, mitre_limit=2.0))
        bands.append(Polygon([(x, y) for x, y in ln.buffer(w / 2, cap_style=1).exterior.coords]).intersection(g.buffer(0.2)))  # rounded joins kept inside
    wide = g.buffer(-2.2, join_style=2).buffer(2.2, join_style=2)      # plazas and lobbies
    # where a door opens onto the walkway, the walkway reaches the door as Grok drew it
    if keep_near:
        from shapely.geometry import Point
        near_d = unary_union([Point(x, y).buffer(1.6) for x, y in keep_near])
        sm = g.buffer(SMOOTH, join_style=1).buffer(-2 * SMOOTH, join_style=1).buffer(SMOOTH, join_style=1)
        bands.append(sm.intersection(near_d))
    res = unary_union([b for b in bands if not b.is_empty] + ([wide] if not wide.is_empty else []))
    res = res.intersection(g.buffer(0.35, join_style=2))                 # never wider than Grok drew
    out = []
    for q in (res.geoms if hasattr(res, "geoms") else [res]):
        if q.geom_type == "Polygon" and q.area > 0.8:
            out += clean_poly({"outer": list(q.exterior.coords)[:-1], "holes": [list(h.coords)[:-1] for h in q.interiors]})
    return out

for f in sorted(glob.glob(os.path.join(OUT, "trace_*.json"))):
    if "report" in f: continue
    d = json.load(open(f))
    if "raw" not in d: d["raw"] = {"outline": d["outline"], "rooms": [r["poly"] for r in d["rooms"]], "ways": d["ways"], "void": d.get("void", [])}
    R = d["raw"]
    d["outline"] = [c for P in R["outline"] for c in clean_poly(P, smooth=0.75)]   # (hull band: wobble and spurs off)
    for r, rp in zip(d["rooms"], R["rooms"]): r["poly"] = [c for P in rp for c in clean_poly(P)]
    d["ways"] = {k: [c for P in v for c in band_ways(P, keep_near=d["door_marks"])] for k, v in R["ways"].items()}
    # open void only inside this deck's outer wall (the ghost of the other decks outside it is not void)
    ol = unary_union([Polygon(P["outer"], P["holes"]).buffer(0) for P in d["outline"]])
    vv = []
    for P in R.get("void", []):
        for c in clean_poly(P):
            q = Polygon(c["outer"], c["holes"]).buffer(0).intersection(ol.buffer(-0.2))
            for r in (q.geoms if hasattr(q, "geoms") else [q]):
                if r.geom_type == "Polygon" and r.area > 4:
                    vv.append({"outer": [[round(x, 3), round(y, 3)] for x, y in r.exterior.coords[:-1]], "holes": []})
    d["void"] = vv
    nv = sum(len(P["outer"]) for r in d["rooms"] for P in r["poly"])
    json.dump(d, open(f, "w"), indent=1)
    print(d["deck"], "rooms", len(d["rooms"]), "room vertices", nv)
