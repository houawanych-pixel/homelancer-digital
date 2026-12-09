#!/usr/bin/env python3
"""A ship's traced decks against its real hull model: python3 hull_fit.py <room sheets dir> "<TITLE>" "<file stem>"
Reads hull_field.npz + build.json written by room_sheets.py; draws, for every deck, where a 3 m pilot room, a 9 m mech
room and a 12 m hangar really fit under the hull at that floor height, with the sheet's rooms on top (red = sticks out)."""
import sys, os, json
import numpy as np, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap
from matplotlib.patches import Patch
D, TITLE, STEM = sys.argv[1], sys.argv[2], sys.argv[3]
d = np.load(os.path.join(D, "hull_field.npz")); zt, zb, gx, gy = d["ztop"], d["zbot"], d["gx"], d["gy"]
b = json.load(open(os.path.join(D, "build.json"))); SK = b["skin"]; GR = gx[1] - gx[0]; BG = "#0b0f14"
fig, axs = plt.subplots(len(b["decks"]), 1, figsize=(11, 6.2 * len(b["decks"])), facecolor=BG)
fig.subplots_adjust(top=0.955, bottom=0.01, left=0.03, right=0.97, hspace=0.1)
fig.text(0.03, 0.99, "%s  -  THE SHEET'S DECKS AGAINST THE REAL HULL" % TITLE, color="#e8eef5", fontsize=17, weight="bold", va="top")
fig.text(0.03, 0.975, "the game's own ship model at the sheet's scale, cut at each deck's floor height: where a room of that height really fits under the hull", color="#8fa3b8", fontsize=9.5, va="top")
cm = ListedColormap(["#0b0f14", "#2a3340", "#2f6fb0", "#2fae62", "#b6f05a"]); tot = bad = 0; out = []
for ax, dk in zip(axs, b["decks"]):
    f = b["floor_z"][dk]; inside = np.isfinite(zt); fl = inside & (zb + SK <= f); head = np.where(fl, zt - SK - f, 0)
    cls = np.zeros(zt.shape, int); cls[inside] = 1; cls[fl & (head >= 3)] = 2; cls[fl & (head >= 9)] = 3; cls[fl & (head >= 12)] = 4
    ax.imshow(cls, extent=[gx[0], gx[-1], gy[-1], gy[0]], cmap=cm, vmin=0, vmax=4, interpolation="nearest")
    n = nb = 0
    for r in b["rooms"]:
        if r["deck"] != dk: continue
        p = np.array(r["pts"]); need = min(r["h"], 3.0) if r["kind"] != "mech" else r["h"]; ok = True
        for x, y in p:
            i = int(round((y - gy[0]) / GR)); j = int(round((x - gx[0]) / GR))
            if not (0 <= i < zt.shape[0] and 0 <= j < zt.shape[1]) or not fl[i, j] or head[i, j] < need: ok = False
        n += 1; nb += (not ok); out.append([dk, r["name"], bool(ok)])
        ax.plot(np.r_[p[:, 0], p[0, 0]], np.r_[p[:, 1], p[0, 1]], color="white" if ok else "#ff4d4d", lw=1.6)
        ax.text(p[:, 0].mean(), p[:, 1].mean(), r["name"], color="white" if ok else "#ff9d9d", fontsize=6.5, ha="center", va="center")
    tot += n; bad += nb
    ax.set_title("%s   floor at %.0f m   -   %d of %d rooms fit   -   pilot-height floor here: %d m2" % (b["deck_names"].get(dk, dk).upper(), f, n - nb, n, (cls >= 2).sum() * GR * GR), color="#e8eef5", fontsize=11, loc="left")
    ax.set_facecolor(BG); ax.set_xticks([]); ax.set_yticks([])
    for s in ax.spines.values(): s.set_color("#243040")
axs[0].legend(handles=[Patch(fc="#2a3340", label="inside the hull outline, but no room fits at this height"), Patch(fc="#2f6fb0", label="3 m pilot room fits"), Patch(fc="#2fae62", label="9 m mech room fits"), Patch(fc="#b6f05a", label="12 m hangar fits"), Patch(fc="none", ec="white", label="the sheet's room: fits"), Patch(fc="none", ec="#ff4d4d", label="the sheet's room: sticks out of the hull")],
              loc="lower left", fontsize=8, facecolor=BG, edgecolor="#243040", labelcolor="#e8eef5", ncol=2)
fig.savefig(os.path.join(D, "%s - decks against the real hull.png" % STEM), dpi=100, facecolor=BG)
json.dump(out, open(os.path.join(D, "hull_fit.json"), "w")); print("%d rooms, %d stick out of the hull" % (tot, bad))
