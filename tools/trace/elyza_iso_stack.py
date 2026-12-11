#!/usr/bin/env python3
"""Elyza Cruiser at 300 m from the real GLB: (1) exploded isometric of the 22 real floor outlines (4 m apart, hull cut
1.5 m above each floor), coloured by floor zone, plus the assembled stack inside the faint hull; (2) shaded top and
bottom views of the real ship with their silhouettes. -> blender/elyza_iso_stack.png, blender/elyza_top_bottom.png"""
import os, numpy as np, trimesh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
from shapely.geometry import Polygon
from shapely.ops import unary_union
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "tools/trace/fleet_elyza_cruiser/eng/blender")
m = trimesh.load(os.path.join(ROOT, "assets/ships/fleet/elyza_cruiser.glb"), force="scene").to_geometry()
m.apply_scale(300 / (m.bounds[1][2] - m.bounds[0][2])); m.apply_translation(-(m.bounds[0] + m.bounds[1]) / 2)
ZONES = [(4, "F1-F4 lower engineering", "#3949ab"), (8, "F5-F8 lower cargo", "#1e88e5"), (12, "F9-F12 main deck + reactor", "#43a047"),
         (16, "F13-F16 living", "#fdd835"), (20, "F17-F20 upper deck + sensors", "#fb8c00"), (22, "F21-F22 bridge + command", "#e53935")]
def zone(i):
    for top, name, col in ZONES:
        if i + 1 <= top: return name, col
def section(y):
    s = m.section(plane_origin=[0, y, 0], plane_normal=[0, 1, 0])
    if s is None: return None
    ps = [Polygon(e[:, [2, 0]]).buffer(0) for e in s.discrete if len(e) >= 4]
    g = unary_union([p for p in ps if p.area > 1]) if ps else None
    return g if g is not None and not g.is_empty else None
floors = []
y = np.floor(m.bounds[0][1] / 4) * 4
while y < m.bounds[1][1]:
    g = section(y + 1.5)
    if g is not None and g.area > 150: floors.append((y, g.simplify(0.4)))
    y += 4
C30, S30 = np.cos(np.pi / 6), 0.5
def P(x, y, z):                                               # true isometric, nose toward lower-left
    return (x - y) * C30, (x + y) * S30 + z
from matplotlib.patches import Polygon as MP
def slab2(ax, g, du, dv, z, col, thick, alpha=0.9, ec="#222", lw=0.6):
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        R = np.array(q.exterior.coords)                      # (along, across)
        segs = []
        for a_, b_ in zip(R[:-1], R[1:]):
            quad = [P(a_[0], a_[1], z), P(b_[0], b_[1], z), P(b_[0], b_[1], z + thick), P(a_[0], a_[1], z + thick)]
            segs.append((-(a_[0] + b_[0] + a_[1] + b_[1]), quad))
        for _, quad in sorted(segs, key=lambda t: t[0]):
            ax.add_patch(MP(np.array(quad) + [du, dv], closed=True, fc=col, ec="none", alpha=alpha))
        top = np.array([P(x, y, z + thick) for x, y in R]) + [du, dv]
        ax.add_patch(MP(top, closed=True, fc=col, ec=ec, lw=lw, alpha=alpha))
        for hole in q.interiors:
            H_ = np.array([P(x, y, z + thick) for x, y in np.array(hole.coords)]) + [du, dv]
            ax.add_patch(MP(H_, closed=True, fc="white", ec=ec, lw=lw))
import matplotlib.colors as mc
def darker(c, k=0.7): r, g_, b_ = mc.to_rgb(c); return (r * k, g_ * k, b_ * k)
fig = plt.figure(figsize=(30, 25), dpi=100)
ax = fig.add_axes([0, 0, 1, 0.95]); ax.set_aspect("equal"); ax.set_axis_off()
fig.suptitle("ELYZA CRUISER 300 m - REAL HULL, ISOMETRIC FLOOR STACK\n22 floors 4 m apart, hull cut 1.5 m above each floor, nose forward-left, coloured by zone", fontsize=24, y=0.99)
STEP = 72                                                     # exploded spacing along the stack diagonal (drawing only)
n = len(floors)
for i in range(n - 1, -1, -1):                                # top floor first (back), bottom floor last (front)
    y, g = floors[i]; name, col = zone(i)
    k = n - 1 - i                                             # 0 for the top floor
    du, dv = k * STEP * 0.5 - 880, -k * STEP * 0.866 + 820
    slab2(ax, g, du, dv, 0, col, 3.0)
    b = g.bounds
    lx, ly = P(b[0], b[3], 0)
    ax.text(lx + du - 12, ly + dv, "F%d  floor %+d m\n(%d m long, %d m wide)" % (i + 1, y, round(b[2] - b[0]), round(b[3] - b[1])),
            fontsize=12, ha="right", va="center", bbox=dict(fc="white", ec=darker(col), lw=1.5, pad=3))
# assembled, true heights, inside the faint real hull
AX0, AY0, SC = 560, 480, 1.9
V, F = m.vertices, m.faces
def P2(v): u, w = P(v[..., 2], v[..., 0], v[..., 1]); return np.stack([u * SC + AX0, w * SC + AY0], -1)
from matplotlib.collections import PolyCollection
ax.add_collection(PolyCollection(P2(V[F]), facecolors=(0.55, 0.6, 0.68, 0.025), edgecolors=(0.35, 0.38, 0.45, 0.05), linewidths=0.3))
for i, (y, g) in enumerate(floors):
    for q in (g.geoms if hasattr(g, "geoms") else [g]):
        R = np.array(q.exterior.coords)
        pts = np.array([P(x_, y_, y + 1.0) for x_, y_ in R]) * SC + [AX0, AY0]
        ax.add_patch(MP(pts, closed=True, fc=zone(i)[1], ec=darker(zone(i)[1]), lw=0.5, alpha=0.6))
ax.text(AX0, AY0 - 330, "ASSEMBLED - true floor heights, inside the real hull", fontsize=18, fontweight="bold", ha="center")
for k, (top, name, col) in enumerate(ZONES):
    ax.add_patch(plt.Rectangle((260, -300 - k * 50), 45, 34, color=col)); ax.text(320, -283 - k * 50, name, fontsize=16, va="center")
ax.text(260, -560 - 6 * 40, "Real Elyza hull sliced every 4 m. Zones from your concept sheet. Rooms and roads come next.", fontsize=14)
ax.set_xlim(-1300, 950); ax.set_ylim(-820, 1020)
fig.savefig(os.path.join(OUT, "elyza_iso_stack.png"), facecolor="white", bbox_inches="tight"); plt.close(fig)

# top and bottom shaded views
def shaded(ax, from_top):
    n = m.face_normals; up = 1 if from_top else -1
    vis = n[:, 1] * up > 0
    tri = V[F][vis]; depth = tri[:, :, 1].mean(1) * up
    order = np.argsort(depth); tri = tri[order]
    L = np.array([0.35, 0.85 * up, -0.4]); L /= np.linalg.norm(L)
    sh = np.clip(n[vis][order] @ L, 0, 1) * 0.65 + 0.3
    xs = tri[:, :, 2]; ys = tri[:, :, 0] * (1 if from_top else -1)
    from matplotlib.collections import PolyCollection
    ax.add_collection(PolyCollection(np.stack([xs, ys], 2), facecolors=plt.cm.Greys_r(sh * 0.85), edgecolors="none"))
    sil = unary_union([Polygon(t) for t in V[F][:, :, [2, 0]] if Polygon(t).area > 1e-4])
    for q in (sil.geoms if hasattr(sil, "geoms") else [sil]):
        P = np.array(q.exterior.coords); ax.plot(P[:, 0], P[:, 1] * (1 if from_top else -1), color="#c0392b", lw=1.6)
    ax.set_xlim(-158, 158); ax.set_ylim(-55, 55); ax.set_aspect("equal")
    ax.set_xticks(range(-150, 151, 50)); ax.set_xticklabels(["%d m" % (v + 150) for v in range(-150, 151, 50)])
    ax.grid(alpha=0.25); ax.axhline(0, color="#c0392b", lw=0.6, ls="--")
fig, (a, b) = plt.subplots(2, 1, figsize=(20, 14), dpi=110)
shaded(a, True); a.set_title("TOP VIEW (from above) - real Elyza GLB, 300 m, nose left. Red = silhouette", fontsize=14)
shaded(b, False); b.set_title("BOTTOM VIEW (from below, as if lying on your back under it) - nose left. Red = silhouette", fontsize=14)
fig.tight_layout(); fig.savefig(os.path.join(OUT, "elyza_top_bottom.png"), facecolor="white")
print(len(floors), "floors ok")
