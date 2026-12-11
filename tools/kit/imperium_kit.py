#!/usr/bin/env python3
"""Imperium interior KIT v1 (owner, Dec 11: "take a playbook from the pros" - Bethesda kit method, Star Citizen modular
ships). Every piece sits on the 4 m grid; deck height 4 m (3.2 m clear). Walls are swept profiles (kick base, inset
panel, leaning upper panel, light soffit), not plain boxes; doors have bevelled frames; floors have 1 m plate seams.
Pilot walkway 4 m, mech road 24 m (6 squares), mech decks 8 m.
Writes tools/kit/imperium_kit_v1.glb (one named node per piece, laid out in a row) and imperium_kit_v1.png (contact sheet)."""
import os, numpy as np, trimesh
from shapely.geometry import Polygon, box
from shapely.ops import unary_union
OUT = os.path.dirname(os.path.abspath(__file__))
G = 4.0
COL = {"floor": [70, 74, 82], "wall": [118, 122, 130], "trim": [150, 30, 34], "light": [255, 214, 150], "frame": [52, 55, 62],
       "grate": [90, 96, 104], "lift": [230, 190, 40], "mech": [140, 40, 44]}
def paint(m, c): m.visual.face_colors = np.array(COL[c] + [255], np.uint8); return m
def ext(poly2d, h, z0=0.0):
    ps = [q for q in (poly2d.geoms if hasattr(poly2d, "geoms") else [poly2d]) if q.geom_type == "Polygon" and q.area > 1e-4]
    m = trimesh.util.concatenate([trimesh.creation.extrude_polygon(q, h) for q in ps]); m.apply_translation([0, 0, z0]); return m
# wall profile in (depth into room u, height v); swept along a wall edge
def wall_profile(H=3.2):
    return Polygon([(0, 0), (0.30, 0), (0.30, 0.25), (0.14, 0.32), (0.14, 2.15), (0.20, 2.25), (0.42, 2.85), (0.70, 2.95), (0.70, H), (0, H)])
def sweep(profile, p0, p1, inward, z0=0.0):
    """profile (u,v) along segment p0->p1 (xy); u goes toward 'inward' (unit xy), v is up"""
    p0, p1 = np.array(p0, float), np.array(p1, float); L = np.linalg.norm(p1 - p0)
    if L < 1e-3: return None
    m = trimesh.creation.extrude_polygon(profile, L)           # profile in XY, length along Z
    d = (p1 - p0) / L; n = np.array(inward, float)
    M = np.eye(4); M[:3, 0] = [n[0], n[1], 0]; M[:3, 1] = [0, 0, 1]; M[:3, 2] = [d[0], d[1], 0]; M[:3, 3] = [p0[0], p0[1], z0]
    m.apply_transform(M); return m
def floor(poly, z0=0.0, seam=1.0):
    parts = [paint(ext(poly, 0.25, z0 - 0.25), "floor")]
    minx, miny, maxx, maxy = poly.bounds
    for x in np.arange(minx + seam, maxx, seam):                   # raised plates between seams
        pass
    plates = []
    for x in np.arange(minx, maxx, seam):
        for y in np.arange(miny, maxy, seam):
            p = box(x + 0.02, y + 0.02, x + seam - 0.02, y + seam - 0.02).intersection(poly)
            if p.area > 0.05: plates.append(p)
    if plates: parts.append(paint(ext(unary_union(plates).buffer(0), 0.03, z0), "floor"))
    return parts
def ceiling(poly, H=3.2, light_w=0.35, axis="x"):
    parts = [paint(ext(poly, 0.25, H), "frame")]
    c = poly.centroid; minx, miny, maxx, maxy = poly.bounds
    strip = box(minx, c.y - light_w / 2, maxx, c.y + light_w / 2) if axis == "x" else box(c.x - light_w / 2, miny, c.x + light_w / 2, maxy)
    parts.append(paint(ext(strip.intersection(poly), 0.04, H - 0.04), "light"))
    return parts
def walls(edges, H=3.2):
    """edges: list of (p0, p1, inward) - wall runs; returns swept walls + red trim line"""
    out = []
    for p0, p1, n in edges:
        w = sweep(wall_profile(H), p0, p1, n)
        if w is not None: out.append(paint(w, "wall"))
        t = sweep(Polygon([(0.14, 1.20), (0.18, 1.20), (0.18, 1.32), (0.14, 1.32)]), p0, p1, n)
        if t is not None: out.append(paint(t, "trim"))
    return out
def frame(p, d, n, w=1.0, h=2.1, t=0.18):
    """bevelled door frame at point p (xy) in a wall running along d, facing n"""
    prof = Polygon([(-0.05, 0), (t, 0), (t + 0.06, 0.06), (t + 0.06, t), (-0.05, t)])
    out = []
    d = np.array(d, float); n = np.array(n, float); p = np.array(p, float)
    a, b = p - d * w / 2, p + d * w / 2
    for q in (a - d * t, b):                                   # jambs
        m = trimesh.creation.extrude_polygon(Polygon([(0, -0.1), (t, -0.1), (t, 0.75), (0, 0.75)]), h + t)
        M = np.eye(4); M[:3, 0] = [d[0], d[1], 0]; M[:3, 1] = [n[0], n[1], 0]; M[:3, 2] = [0, 0, 1]; M[:3, 3] = [q[0], q[1], 0]
        m.apply_transform(M); out.append(paint(m, "frame"))
    hd = sweep(Polygon([(-0.1, h), (0.75, h), (0.75, h + t), (-0.1, h + t)]), a - d * t, b + d * t, n)
    out.append(paint(hd, "frame"))
    return out
def wall_with_door(p0, p1, n, door_w=1.0, door_h=2.1, H=3.2):
    p0, p1 = np.array(p0, float), np.array(p1, float); L = np.linalg.norm(p1 - p0); d = (p1 - p0) / L; mid = (p0 + p1) / 2
    out = walls([(p0, mid - d * door_w / 2, n), (mid + d * door_w / 2, p1, n)], H)
    lint = sweep(wall_profile(H).intersection(box(0, door_h, 1, H)), mid - d * door_w / 2, mid + d * door_w / 2, n)
    if lint is not None: out.append(paint(lint, "wall"))
    return out + frame(mid, d, n, door_w, door_h)
# ---- pieces (each built around its own origin, footprint on the 4 m grid) ----
def sq(w, l): return box(0, 0, w, l)
E = lambda x0, y0, x1, y1, nx, ny: ((x0, y0), (x1, y1), (nx, ny))
def hall_straight():
    P = sq(G, G); return floor(P) + ceiling(P, axis="y") + walls([E(0, 0, 0, G, 1, 0), E(G, G, G, 0, -1, 0)])
def hall_corner():
    P = sq(G, G); return floor(P) + ceiling(P) + walls([E(0, 0, 0, G, 1, 0), E(G, 0, 0, 0, 0, 1)])
def hall_t():
    P = sq(G, G); return floor(P) + ceiling(P) + walls([E(0, 0, G, 0, 0, 1)])
def hall_cross():
    P = sq(G, G); return floor(P) + ceiling(P)
def hall_end():
    P = sq(G, G); return floor(P) + ceiling(P, axis="y") + walls([E(0, 0, 0, G, 1, 0), E(G, G, G, 0, -1, 0), E(G, G, 0, G, 0, -1)])
def door_piece():
    P = sq(G, G); return floor(P) + ceiling(P, axis="y") + walls([E(0, 0, 0, G, 1, 0)]) + wall_with_door((G, G), (G, 0), (-1, 0))
def blast_door():
    P = sq(G, G); parts = floor(P) + ceiling(P, axis="y") + walls([E(0, 0, 0, G, 1, 0), E(G, G, G, 0, -1, 0)])
    for x0, x1 in ((0.3, 1.95), (2.05, 3.7)):                  # two leaves, chevron edges, red hazard trim
        leaf = Polygon([(x0, 1.85), (x1, 1.85), (x1, 2.15), (x0, 2.15)])
        parts.append(paint(ext(leaf, 2.9), "frame"))
        parts.append(paint(ext(Polygon([(x0, 1.83), (x1, 1.83), (x1, 1.87), (x0, 1.87)]), 0.25, 1.3), "trim"))
    parts.append(paint(ext(box(0.2, 1.7, 3.8, 2.3).difference(box(0.3, 1.8, 3.7, 2.2)), 3.2), "frame"))
    return parts
def catwalk():
    P = sq(G, G); parts = [paint(ext(box(0, 0, G, G).difference(box(0.3, 0.3, G - 0.3, G - 0.3)), 0.15, -0.15), "frame")]
    for y in np.arange(0.35, G - 0.3, 0.18): parts.append(paint(ext(box(0.3, y, G - 0.3, y + 0.06), 0.05, -0.05), "grate"))
    for x in (0.08, G - 0.14):                                 # rails
        for z in (0.55, 1.05): parts.append(paint(ext(box(x, 0, x + 0.06, G), 0.06, z), "frame"))
        for y in (0.05, G / 2, G - 0.1): parts.append(paint(ext(box(x, y, x + 0.06, y + 0.06), 1.1), "frame"))
    return parts
def stairs():
    parts = []; n = 16; rise = G / n; run = 2 * G / n
    for i in range(n):
        parts.append(paint(ext(box(0.3, i * run, G - 0.3, (i + 1) * run + 0.02), rise * (i + 1) - 0.0 if i == 0 else rise, rise * i if i else 0), "floor"))
        parts.append(paint(ext(box(0.3, i * run, G - 0.3, i * run + 0.05), 0.02, rise * (i + 1)), "light"))
    for x in (0.15, G - 0.21):
        m = trimesh.creation.extrude_polygon(Polygon([(0, 1.0), (2 * G, G + 1.0), (2 * G, G + 1.1), (0, 1.1)]), 0.06)
        M = np.eye(4); M[:3, 0] = [0, 1, 0]; M[:3, 1] = [0, 0, 1]; M[:3, 2] = [1, 0, 0]; M[:3, 3] = [x, 0, 0]
        m.apply_transform(M); parts.append(paint(m, "frame"))
    return parts
def lift_lobby():
    P = sq(2 * G, 2 * G); parts = floor(P.difference(box(G - 1.6, G - 1.6, G + 1.6, G + 1.6))) + ceiling(P)
    shaft = box(G - 1.6, G - 1.6, G + 1.6, G + 1.6).difference(box(G - 1.4, G - 1.4, G + 1.4, G + 1.4))
    parts.append(paint(ext(shaft.difference(box(G - 0.7, G - 1.7, G + 0.7, G - 1.3)), 3.4), "lift"))
    parts.append(paint(ext(box(G - 1.4, G - 1.4, G + 1.4, G + 1.4), 0.1, -0.4), "lift"))
    parts += walls([E(0, 0, 0, 2 * G, 1, 0), E(2 * G, 2 * G, 2 * G, 0, -1, 0), E(2 * G, 2 * G, 0, 2 * G, 0, -1)])
    return parts
def room(w, l):
    P = sq(w, l); return floor(P) + ceiling(P) + walls([E(0, 0, 0, l, 1, 0), E(w, l, w, 0, -1, 0), E(w, l, 0, l, 0, -1)]) + wall_with_door((0, 0), (w, 0), (0, 1))
def mech_road():
    W, L, H = 24.0, 8.0, 7.2; P = sq(W, L)
    parts = floor(P, seam=2.0)
    parts.append(paint(ext(box(W / 2 - 0.15, 0, W / 2 + 0.15, L), 0.03, 0.03), "lift"))
    for x in (0.0, W - 0.6):                                   # guide rails at road edges
        parts.append(paint(ext(box(x, 0, x + 0.6, L), 0.4), "mech"))
    parts += walls([E(0, 0, 0, L, 1, 0), E(W, L, W, 0, -1, 0)], H=H)
    for x in (2.0, W - 2.6):                                   # ribs every 8 m
        parts.append(paint(ext(box(x, L / 2 - 0.3, x + 0.6, L / 2 + 0.3), H), "frame"))
    parts.append(paint(ext(box(0, L / 2 - 0.4, W, L / 2 + 0.4), 0.5, H), "frame"))
    return parts
def mech_door():
    W, L, H = 24.0, 4.0, 7.2; P = sq(W, L); parts = floor(P, seam=2.0)
    left = box(0, 1.6, W / 2 - 2.4, 2.4); right = box(W / 2 + 2.4, 1.6, W, 2.4)
    parts += [paint(ext(left, H), "wall"), paint(ext(right, H), "wall"), paint(ext(box(W / 2 - 2.4, 1.6, W / 2 + 2.4, 2.4), H - 7.2 + 0.01 if H > 7.2 else 0.3, 7.2 - 0.3), "frame")]
    for s in (-1, 1):
        parts.append(paint(ext(box(W / 2 + s * 2.4 - 0.4, 1.4, W / 2 + s * 2.4 + 0.4, 2.6), 7.4), "trim"))
    return parts
PIECES = [("HALL_STRAIGHT_4x4", hall_straight), ("HALL_CORNER_4x4", hall_corner), ("HALL_T_4x4", hall_t), ("HALL_CROSS_4x4", hall_cross),
          ("HALL_END_4x4", hall_end), ("DOOR_4x4", door_piece), ("BLAST_DOOR_4x4", blast_door), ("CATWALK_4x4", catwalk), ("STAIRS_4x8_rise4", stairs),
          ("LIFT_LOBBY_8x8", lift_lobby), ("ROOM_8x8", lambda: room(8, 8)), ("ROOM_8x12", lambda: room(8, 12)), ("ROOM_12x16", lambda: room(12, 16)),
          ("MECH_ROAD_24x8", mech_road), ("MECH_DOOR_24x4", mech_door)]
scene = trimesh.Scene(); built = []; x = 0.0
for name, fn in PIECES:
    m = trimesh.util.concatenate([p for p in fn() if p is not None])
    w = m.bounds[1][0] - m.bounds[0][0]
    m2 = m.copy(); m2.apply_translation([x - m.bounds[0][0], 0, 0])
    scene.add_geometry(m2, node_name="IMP_" + name, geom_name=name); built.append((name, m)); x += w + 4
Y_UP = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], float)   # z-up build -> y-up glTF
scene.apply_transform(Y_UP)
scene.export(os.path.join(OUT, "imperium_kit_v1.glb"))
# contact sheet
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
az, el = np.radians(-50), np.radians(42)
fwd = np.array([np.cos(el) * np.cos(az), np.cos(el) * np.sin(az), -np.sin(el)])      # camera looks along fwd (down onto the piece)
right = np.cross(fwd, [0, 0, 1]); right /= np.linalg.norm(right); up = np.cross(right, fwd)
fig, axs = plt.subplots(3, 5, figsize=(25, 15), dpi=80)
for ax, (name, m) in zip(axs.flat, built):
    top = m.bounds[1][2]
    keep = (m.triangles_center[:, 2] < top - 0.3) if not name.startswith(("STAIRS", "CATWALK")) else np.ones(len(m.faces), bool)                 # cutaway: ceiling lid off so the inside shows
    V = m.vertices - m.bounds.mean(0); F = m.faces[keep]; Nn = m.face_normals[keep]
    vis = Nn @ fwd < 0.05
    tri = V[F[vis]]; depth = (tri.mean(1) @ fwd); o = np.argsort(-depth); tri = tri[o]
    P2 = np.stack([tri @ right, tri @ up], -1)
    L = -np.array([0.35, 0.55, -0.75]); L /= np.linalg.norm(L)
    sh = np.clip(-(Nn[vis][o] @ L), 0, 1) * 0.55 + 0.45
    fc = m.visual.face_colors[keep][vis][o][:, :3] / 255.0 * sh[:, None]
    ax.add_collection(PolyCollection(P2, facecolors=fc.clip(0, 1), edgecolors=(0, 0, 0, 0.12), linewidths=0.2))
    r = np.abs(P2).max() * 1.05; ax.set_xlim(-r, r); ax.set_ylim(-r, r); ax.set_aspect("equal"); ax.set_axis_off()
    ax.set_title(name.replace("_", " "), fontsize=13, fontweight="bold")
fig.suptitle("IMPERIUM INTERIOR KIT v1 - 15 pieces on the 4 m grid (pilot halls 4 m, mech road 24 m, mech decks 8 m). cutaway (ceilings hidden here, present in the model)", fontsize=17)
fig.tight_layout(); fig.savefig(os.path.join(OUT, "imperium_kit_v1.png"), facecolor="#dfe3e8")
print("kit ok", len(built), "pieces", round(os.path.getsize(os.path.join(OUT, "imperium_kit_v1.glb")) / 1e6, 2), "MB")
