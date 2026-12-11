#!/usr/bin/env python3
"""Top, side and isometric views of a real ship GLB (read only), shaded, with the red silhouette and a metre grid.
usage: python3 -I ship_views.py <glb> <length_m> <out.png> <title>   (ships face -Z: nose drawn left)"""
import sys, numpy as np, trimesh, matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
from shapely.geometry import Polygon
from shapely.ops import unary_union
glb, L, out, title = sys.argv[1], float(sys.argv[2]), sys.argv[3], sys.argv[4]
m = trimesh.load(glb, force="scene").to_geometry()
m.apply_scale(L / m.extents[2]); m.apply_translation(-m.bounds.mean(0))
V, F, N = m.vertices, m.faces, m.face_normals
FC = None                                                    # real colours from the model's own texture (owner: "give me a colour")
try:
    img = np.asarray(m.visual.material.baseColorTexture.convert("RGB"), float) / 255.0
    uv = m.visual.uv[F].mean(1); h_, w_ = img.shape[:2]
    FC = img[np.clip(((1 - uv[:, 1] % 1) * (h_ - 1)).astype(int), 0, h_ - 1), np.clip(((uv[:, 0] % 1) * (w_ - 1)).astype(int), 0, w_ - 1)]
except Exception as e:
    print("no texture colours:", e)
def view(ax, R, ttl, sil=True, grid=True):
    """R: 3x3, rows = screen x, screen y, toward viewer"""
    P = V @ R.T; n = N @ R.T
    vis = n[:, 2] > 0; tri = P[F][vis]; o = np.argsort(tri[:, :, 2].mean(1)); tri = tri[o]
    Lt = np.array([0.35, 0.55, 0.75]); Lt /= np.linalg.norm(Lt)
    sh = np.clip(n[vis][o] @ Lt, 0, 1) * 0.7 + 0.25
    cols = (FC[vis][o] * sh[:, None] * 1.15).clip(0, 1) if FC is not None else plt.cm.Greys_r(sh * 0.88)
    ax.add_collection(PolyCollection(tri[:, :, :2], facecolors=cols, edgecolors="none", zorder=2))
    if sil:
        s = unary_union([Polygon(t) for t in P[F][:, :, :2] if Polygon(t).area > 1e-6 * L * L])
        for q in (s.geoms if hasattr(s, "geoms") else [s]):
            c = np.array(q.exterior.coords); ax.plot(c[:, 0], c[:, 1], color="#c0392b", lw=1.4, zorder=3)
    lo, hi = P[:, :2].min(0), P[:, :2].max(0); pad = 0.04 * L
    ax.set_xlim(lo[0] - pad, hi[0] + pad); ax.set_ylim(lo[1] - pad, hi[1] + pad); ax.set_aspect("equal")
    if grid:
        step = 10 ** np.floor(np.log10(L / 6)); step *= 5 if L / step > 25 else (2 if L / step > 12 else 1)
        ax.set_xticks(np.arange(np.ceil((lo[0]) / step) * step, hi[0] + 1, step)); ax.set_yticks(np.arange(np.ceil(lo[1] / step) * step, hi[1] + 1, step))
        ax.grid(alpha=0.3, zorder=0); ax.tick_params(labelsize=8)
        ax.set_xlabel("metres (grid %d m)" % step, fontsize=9)
    else: ax.set_axis_off()
    ax.set_title(ttl, fontsize=13)
# screen x = along (nose left = -Z left), screen y = across (top) / up (side)
TOP = np.array([[0, 0, 1], [-1, 0, 0], [0, 1, 0]], float)      # looking down; starboard (-X) up
SIDE = np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0]], float)      # from the port side
az, el = np.radians(-45), np.radians(35.26)                      # true isometric, from above the front-left, nose toward lower-left
Ry = np.array([[np.cos(az), 0, np.sin(az)], [0, 1, 0], [-np.sin(az), 0, np.cos(az)]])
Rx = np.array([[1, 0, 0], [0, np.cos(el), -np.sin(el)], [0, np.sin(el), np.cos(el)]])
ISO = Rx @ Ry
Rx2 = np.array([[1, 0, 0], [0, np.cos(-el), -np.sin(-el)], [0, np.sin(-el), np.cos(-el)]])
ISO_UNDER = Rx2 @ Ry                                                # the same isometric, seen from below (owner: "under view")
fig = plt.figure(figsize=(22, 17), dpi=100)
fig.suptitle(title, fontsize=17)
a = fig.add_axes([0.03, 0.53, 0.46, 0.40]); view(a, TOP, "TOP (from above), nose left")
b = fig.add_axes([0.03, 0.06, 0.46, 0.40]); view(b, SIDE, "SIDE, nose left")
c = fig.add_axes([0.51, 0.50, 0.48, 0.45]); view(c, ISO, "ISOMETRIC FROM ABOVE (35.26 deg)", grid=False)
d = fig.add_axes([0.51, 0.03, 0.48, 0.45]); view(d, ISO_UNDER, "ISOMETRIC FROM BELOW (35.26 deg)", grid=False)
fig.savefig(out, facecolor="white"); print("ok", [round(x) for x in m.extents])
