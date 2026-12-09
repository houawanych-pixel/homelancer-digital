#!/usr/bin/env python3
"""Deck templates cut from a ship's real hull, for laying rooms in: python3 hull_templates.py <room sheets dir>
"<TITLE>" "<file stem>" <out dir> <floor z> [<floor z> ...]   (reads hull_field.npz from room_sheets.py)
One panel per floor height: the floor that exists there and the clear height above every point (so ceilings slope with
the hull), a 5 m grid from the stern, and a side view with the floor lines."""
import sys, os, json
import numpy as np, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap, BoundaryNorm
D, TITLE, STEM, OUT = sys.argv[1:5]; FLOORS = sorted([float(v) for v in sys.argv[5:]], reverse=True)
d = np.load(os.path.join(D, "hull_field.npz")); zt, zb, gx, gy = d["ztop"], d["zbot"], d["gx"], d["gy"]; hs = d["hull_side"]
SK = 0.6; GR = gx[1] - gx[0]; BG = "#ffffff"
cols = ["#d9dee5", "#f3c6c6", "#bfe0ff", "#7fb8f0", "#8fd99a", "#2fae62", "#f2d24a"]
bounds = [-1, 0.01, 2.2, 3.0, 6.0, 9.0, 12.0, 99]; cm = ListedColormap(cols); nm = BoundaryNorm(bounds, cm.N)
labels = ["hull, no floor at this height", "under 2.2 m: crawl space / tanks only", "2.2-3 m: low pilot room, sloped ceiling", "3-6 m: pilot room", "6-9 m: tall room / gallery", "9-12 m: mech room", "12 m+: hangar height"]
n = len(FLOORS); fig = plt.figure(figsize=(12, 3.2 + 6.4 * (n + 1)), facecolor=BG)
gs = fig.add_gridspec(n + 1, 1, top=1 - 1.6 / (3.2 + 6.4 * (n + 1)), bottom=0.01, left=0.05, right=0.97, hspace=0.14)
fig.text(0.05, 1 - 0.3 / (3.2 + 6.4 * (n + 1)), "%s  -  DECK TEMPLATES FROM THE REAL HULL" % TITLE, fontsize=18, weight="bold", va="top")
fig.text(0.05, 1 - 0.85 / (3.2 + 6.4 * (n + 1)), "Cut from the game's ship model. Stern left, nose right, port at the top. Grid = 5 m. Colour = clear height above the floor at that point (0.6 m hull skin taken off).\nLay rooms only on coloured floor. A room's ceiling may not be higher than the colour under it; where the colour changes inside a room, the ceiling slopes or steps there.", fontsize=9.5, va="top")
ax = fig.add_subplot(gs[0]); ax.fill(hs[:, 0], hs[:, 1], fc="#e6eaf0", ec="#445", lw=1.2)
for i, f in enumerate(FLOORS):
    ok = np.isfinite(zt) & (zb + SK <= f) & (zt - SK >= f + 2.2); xs = gx[ok.any(0)]
    if len(xs): ax.plot([xs.min(), xs.max()], [f, f], color="#c0392b", lw=2); ax.text(xs.max() + 0.6, f, "DECK %d  floor %.0f m" % (n - i, f), fontsize=9, va="center", color="#c0392b")
ax.set_aspect("equal"); ax.set_xticks(np.arange(0, 80, 5)); ax.set_yticks(np.arange(0, 40, 5)); ax.grid(color="#c8ced6", lw=0.5); ax.set_xlim(-3, 90)
ax.set_title("SIDE VIEW with the floor lines (metres from the stern / above the keel)", loc="left", fontsize=11)
info = []
for i, f in enumerate(FLOORS):
    ax = fig.add_subplot(gs[i + 1]); inside = np.isfinite(zt); fl = inside & (zb + SK <= f); head = np.where(fl, np.maximum(zt - SK - f, 0), 0.0)
    img = np.where(inside, head, np.nan); img = np.where(inside & ~fl, 0.0, img)
    ax.imshow(np.ma.masked_invalid(img), extent=[gx[0], gx[-1], gy[-1], gy[0]], cmap=cm, norm=nm, interpolation="nearest")
    ax.contour(gx, gy, inside.astype(float), levels=[0.5], colors="#222", linewidths=1.2)
    ax.contour(gx, gy, np.nan_to_num(img), levels=[2.2, 3, 6, 9, 12], colors="#333", linewidths=0.4)
    ax.set_xticks(np.arange(0, 80, 5)); ax.set_yticks(np.arange(-25, 30, 5)); ax.grid(color="#8892a0", lw=0.35, alpha=0.6); ax.set_aspect("equal")
    a3, a9, a12 = (head >= 3).sum() * GR * GR, (head >= 9).sum() * GR * GR, (head >= 12).sum() * GR * GR
    ax.set_title("DECK %d   floor at %.0f m   -   pilot floor (3 m+) %d m2   -   mech floor (9 m+) %d m2   -   hangar floor (12 m+) %d m2" % (n - i, f, a3, a9, a12), loc="left", fontsize=11)
    info.append({"deck": n - i, "floor": f, "pilot_m2": int(a3), "mech_m2": int(a9), "hangar_m2": int(a12)})
    if i == 0:
        from matplotlib.patches import Patch
        ax.legend(handles=[Patch(fc=c, ec="#555", label=l) for c, l in zip(cols, labels)], loc="lower left", fontsize=7.5, ncol=2, framealpha=0.95)
os.makedirs(OUT, exist_ok=True)
p = os.path.join(OUT, "%s - deck templates from the real hull.png" % STEM); fig.savefig(p, dpi=100, facecolor=BG); print(p); print(json.dumps(info))
