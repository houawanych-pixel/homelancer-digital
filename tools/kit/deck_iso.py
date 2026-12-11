#!/usr/bin/env python3
"""Isometric cutaway render of a deck greybox GLB (ceilings hidden): whole deck + a close-up. usage: deck_iso.py deck.glb out.png title"""
import sys, numpy as np, trimesh, matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
glb, out, title = sys.argv[1], sys.argv[2], sys.argv[3]
m = trimesh.load(glb, force="mesh")
m.apply_transform(np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float))   # back to z-up
keep = m.triangles_center[:, 2] < 3.0
def draw(ax, mask, az=-55, el=38):
    a, e = np.radians(az), np.radians(el)
    fwd = np.array([np.cos(e) * np.cos(a), np.cos(e) * np.sin(a), -np.sin(e)]); right = np.cross(fwd, [0, 0, 1]); right /= np.linalg.norm(right); up = np.cross(right, fwd)
    F = m.faces[mask]; Nn = m.face_normals[mask]; vis = Nn @ fwd < 0.05
    tri = m.vertices[F[vis]]; o = np.argsort(-(tri.mean(1) @ fwd)); tri = tri[o]
    P2 = np.stack([tri @ right, tri @ up], -1)
    L = np.array([0.35, 0.55, 0.75]); L /= np.linalg.norm(L)
    sh = np.clip(Nn[vis][o] @ L, 0, 1) * 0.5 + 0.5
    fc = (m.visual.face_colors[mask][vis][o][:, :3] / 255.0 * sh[:, None]).clip(0, 1)
    ax.add_collection(PolyCollection(P2, facecolors=fc, edgecolors="none"))
    lo, hi = P2.reshape(-1, 2).min(0), P2.reshape(-1, 2).max(0); ax.set_xlim(lo[0], hi[0]); ax.set_ylim(lo[1], hi[1]); ax.set_aspect("equal"); ax.set_axis_off()
fig = plt.figure(figsize=(24, 22), dpi=90); fig.patch.set_facecolor("#0d1117")
a1 = fig.add_axes([0, 0.45, 1, 0.5]); draw(a1, keep); a1.set_title("WHOLE DECK", color="white", fontsize=16)
c = m.triangles_center
box_ = keep & (np.abs(c[:, 0] - np.median(c[:, 0])) < 40) & (c[:, 1] > -45) & (c[:, 1] < 45)
a2 = fig.add_axes([0.05, 0.0, 0.9, 0.44]); draw(a2, box_, el=42); a2.set_title("CLOSE-UP: 80 m of the middle (spine, lifts, cross halls, blast doors, rooms)", color="white", fontsize=16)
fig.suptitle(title, color="white", fontsize=19)
fig.savefig(out, facecolor=fig.get_facecolor()); print("ok")
