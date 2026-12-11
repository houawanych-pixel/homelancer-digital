#!/usr/bin/env python3
"""Contact sheet of the fleet ships in the game (assets/ships/fleet, read only): one row per faction, one column per
class, each ship shaded in a 3/4 view, nose left. -> tools/trace/fleet_sheet.png"""
import os, numpy as np, trimesh, matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "assets/ships/fleet")
FACT = ["elyza", "imperium", "liberator", "unity", "covenant", "savagers", "solarion", "orion", "solrath"]
CLS = ["capital", "cruiser", "destroyer", "resupply", "trooptransport", "frigate", "escort", "scout", "bomber"]
LEN = {"capital": 2448, "cruiser": 1152, "destroyer": 920, "resupply": 800, "trooptransport": 680, "frigate": 600, "escort": 440, "scout": 45, "bomber": 30}
def path(f, c):
    p = os.path.join(D, "%s_fleet_%s.glb" % (f, c))
    if f == "solrath": p = os.path.join(D, "HL_Solrath_%s.glb" % {"trooptransport": "TroopTransport"}.get(c, c.capitalize()))
    return p if os.path.exists(p) else None
az, el = np.radians(-35), np.radians(28)
R = np.array([[np.cos(az), 0, np.sin(az)], [0, 1, 0], [-np.sin(az), 0, np.cos(az)]])
R = np.array([[1, 0, 0], [0, np.cos(el), -np.sin(el)], [0, np.sin(el), np.cos(el)]]) @ R
fig, axs = plt.subplots(len(FACT), len(CLS), figsize=(len(CLS) * 3.2, len(FACT) * 2.6), dpi=80)
for i, f in enumerate(FACT):
    for j, c in enumerate(CLS):
        ax = axs[i, j]; ax.set_axis_off()
        if i == 0: ax.set_title("%s\n(%s m)" % (c.upper().replace("TROOPTRANSPORT", "TROOP TRANS."), LEN[c]), fontsize=11, fontweight="bold")
        if j == 0: ax.text(-0.15, 0.5, f.upper(), transform=ax.transAxes, rotation=90, va="center", ha="center", fontsize=12, fontweight="bold")
        p = path(f, c)
        if not p: ax.text(0.5, 0.5, "none", ha="center", va="center", color="#999", transform=ax.transAxes); continue
        m = trimesh.load(p, force="scene").to_geometry(); m.apply_translation(-m.bounds.mean(0)); m.apply_scale(1 / m.extents.max())
        V = m.vertices @ R.T; N = m.face_normals @ R.T
        vis = N[:, 2] > 0; T = V[m.faces][vis]; o = np.argsort(T[:, :, 2].mean(1)); T = T[o]
        L = np.array([0.4, 0.6, 0.7]); L /= np.linalg.norm(L)
        sh = np.clip(N[vis][o] @ L, 0, 1) * 0.7 + 0.25
        ax.add_collection(PolyCollection(T[:, :, :2], facecolors=plt.cm.bone(sh * 0.9), edgecolors="none"))
        ax.set_xlim(-0.6, 0.6); ax.set_ylim(-0.5, 0.5); ax.set_aspect("equal")
fig.suptitle("HOMELANCER FLEET SHIPS IN THE GAME (each drawn to fit its box; real length under the class name)", fontsize=16)
fig.tight_layout(); fig.savefig(os.path.join(ROOT, "tools/trace/fleet_sheet.png"), facecolor="white"); print("ok")
