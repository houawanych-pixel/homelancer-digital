#!/usr/bin/env python3
"""Owner: "make the floor an object". Every deck of capital_zone_blocks.py becomes its own named 3D object (a 4 m block
from the real hull slice), coloured by zone; wings/fins per deck are their own grey objects. New file only, the original
GLB is never touched. -> blender/capital_decks.glb (Y up, nose -Z, metres, 600 m long)"""
import os, runpy, numpy as np, trimesh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.colors as mc
HERE = os.path.dirname(os.path.abspath(__file__))
sv = plt.Figure.savefig; plt.Figure.savefig = lambda *a, **k: None
G = runpy.run_path(os.path.join(HERE, "capital_zone_blocks.py")); plt.Figure.savefig = sv
ZONES, decks, raw, polys, OUT = G["ZONES"], G["decks"], G["raw"], G["polys"], G["OUT"]
M = np.array([[0, 1, 0, 0], [0, 0, 1, 0], [1, 0, 0, 0], [0, 0, 0, 1]], float)   # (along, across, up) -> (x across, y up, z along)
def block(g, y, h, rgba):
    parts = []
    for q in polys(g):
        try: t = trimesh.creation.extrude_polygon(q, h)
        except Exception: continue
        t.apply_translation([0, 0, y]); t.apply_transform(M); parts.append(t)
    if not parts: return None
    t = trimesh.util.concatenate(parts); t.visual.face_colors = rgba; return t
scene = trimesh.Scene(); zmap = {y: zi for zi, y, _ in decks}; n = 0; fl = 0
for i, (y, body, fin) in enumerate(raw):
    if y in zmap:
        zi = zmap[y]; name, _, col = ZONES[zi]
        fl += 1
        t = block(body, y, 3.6, (np.array(mc.to_rgba(col)) * 255).astype(np.uint8))
        if t is not None: scene.add_geometry(t, node_name="DECK_%02d_Z%02d_%s_%+dm" % (fl, zi + 1, name.replace(" & ", "_").replace(" ", "_"), y), geom_name="deck_%d" % i); n += 1
    if not fin.is_empty:
        t = block(fin, y, 3.6, np.array([170, 170, 170, 255], np.uint8))
        if t is not None: scene.add_geometry(t, node_name="FIN_%+dm" % y, geom_name="fin_%d" % i); n += 1
p = os.path.join(OUT, "capital_decks.glb"); scene.export(p)
print(n, "objects,", fl, "floor decks,", round(os.path.getsize(p) / 1e6, 1), "MB")
