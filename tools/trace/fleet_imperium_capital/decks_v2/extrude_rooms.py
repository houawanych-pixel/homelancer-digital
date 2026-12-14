#!/usr/bin/env python3
"""Build every room of the Imperium Capital v2 decks as its own 3D piece (owner, Dec 13: "build them all one room at a
time"; rooms load one at a time in the game, the lifts hide the deck loads).

Input: plan_<deck>.json from trace_v2.py (metres, x = starboard, y = toward the tail).
Output, per room: assets/ships/imperium_capital_v2/<deck>/<room_id>.glb in deck coordinates (Godot: x, y up,
z = toward the tail), with three named surfaces: floor, walls (with the door openings and a lintel over each door),
ceiling. UVs are in metres / TILE so the shared Imperium trim sheet repeats; the game applies the material by surface
name (no texture copies in 170 files). Plus manifest.json: every room's deck, kind, bounds, file and its doors."""
import json, math, os, sys
import numpy as np
import trimesh
from shapely.geometry import shape, Point, Polygon, MultiPolygon, box
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../../.."))
OUT = os.path.join(REPO, "assets/ships/imperium_capital_v2")
DECKS = ["upper2", "upper", "main", "lower", "lower2"]
HEIGHT = {"mech": 24.0, "core": 24.0, "lift": 24.0, "hall": 12.0, "pilot": 8.0}
DOOR_H = {12.0: 18.0}             # mech doors 12 m wide, 18 m tall; pilot doors 3.5 m tall
WALL_T = 0.3                      # each room owns half the 0.6 m wall
TILE = 8.0                        # trim sheet repeat in metres


def polys(g):
    return [g] if isinstance(g, Polygon) else [p for p in getattr(g, "geoms", []) if isinstance(p, Polygon)]


def prism(poly, z0, z1):
    """shapely polygon (plan metres) -> trimesh solid from height z0 to z1, Godot axes (x, y up, z = plan y)"""
    m = trimesh.creation.extrude_polygon(poly, z1 - z0)
    v = m.vertices.copy()
    m.vertices = np.column_stack([v[:, 0], v[:, 2] + z0, v[:, 1]])
    m.invert() if False else None
    # extrude_polygon is right-handed in (x, y, z); swapping y and z mirrors it: flip the faces back outward
    m.faces = m.faces[:, ::-1]
    return m


def uv_box(m):
    """per-face planar UVs in metres / TILE: floors and ceilings from x, z; walls along their run and up"""
    m = m.copy(); m.unmerge_vertices()
    n = m.face_normals; v = m.vertices; uv = np.zeros((len(v), 2))
    for fi, f in enumerate(m.faces):
        a = np.abs(n[fi])
        for vi in f:
            x, y, z = v[vi]
            if a[1] > 0.7: uv[vi] = (x / TILE, z / TILE)
            elif a[0] > a[2]: uv[vi] = (z / TILE, y / TILE)
            else: uv[vi] = (x / TILE, y / TILE)
    m.visual = trimesh.visual.TextureVisuals(uv=uv)
    return m


def build_room(rid, kind, poly, doors):
    H = HEIGHT[kind]
    poly = poly.buffer(0)
    floor = prism(poly, -0.2, 0.0)
    ceil = prism(poly, H, H + 0.2)
    band = poly.difference(poly.buffer(-WALL_T, join_style=2))
    cuts, lintels = [], []
    for d in doors:
        w = d["w"]; dh = DOOR_H.get(w, 3.5)
        sq = Point(d["at"]).buffer(w / 2, cap_style=3)
        if not sq.intersects(band.buffer(0.5)): continue
        cuts.append(sq)
        if dh < H: lintels.append((sq, dh))
    walls = band.difference(unary_union(cuts)) if cuts else band
    parts = [prism(p, 0.0, H) for p in polys(walls) if p.area > 0.01]
    for sq, dh in lintels:
        for p in polys(band.intersection(sq)):
            if p.area > 0.01: parts.append(prism(p, dh, H))
    wall = trimesh.util.concatenate(parts) if parts else None
    scene = trimesh.Scene()
    scene.add_geometry(uv_box(floor), node_name="floor", geom_name="floor")
    if wall is not None: scene.add_geometry(uv_box(wall), node_name="walls", geom_name="walls")
    scene.add_geometry(uv_box(ceil), node_name="ceiling", geom_name="ceiling")
    return scene, H


def main():
    manifest = {"ship": "imperium_capital", "version": 2, "units": "m", "deck_gap": 32.0, "decks": {}}
    total = 0
    for dn in DECKS:
        plan = json.load(open(os.path.join(HERE, "plan_%s.json" % dn)))
        os.makedirs(os.path.join(OUT, dn), exist_ok=True)
        rooms = plan["rooms"]; doors = plan["doors"]
        entries = []
        for i, r in enumerate(rooms):
            mine = [d for d in doors if i in d["rooms"]]
            scene, H = build_room(r["id"], r["kind"], shape(r["poly"]), mine)
            path = os.path.join(OUT, dn, r["id"] + ".glb")
            scene.export(path)
            b = shape(r["poly"]).bounds
            entries.append({"id": r["id"], "kind": r["kind"], "height": H, "glb": os.path.relpath(path, REPO),
                            "bounds": [round(v, 2) for v in b],
                            "lift": plan["lifts"].get(str(i), ""),
                            "doors": [{"to": "%s_%d" % (dn, [k for k in d["rooms"] if k != i][0]), "at": d["at"], "w": d["w"]} for d in mine]})
            total += 1
        manifest["decks"][dn] = entries
        print(dn, len(entries), "rooms")
    json.dump(manifest, open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
    sz = sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(OUT) for f in fs)
    print("total", total, "rooms, %.1f MB" % (sz / 1e6))


if __name__ == "__main__":
    main()
