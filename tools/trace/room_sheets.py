#!/usr/bin/env python3
"""Room sheets for a ship traced from a Grok deck stack sheet: for every room a top view, a side view and an isometric
view in metres, with a pilot and a mech drawn beside it for size, and the ship's silhouette showing where the room sits
(flat ghost in isometric, with the three axes).   usage: python3 room_sheets.py <ship id> <out dir>
Heights are the sheet's own (deck pitch, mech room heights); a ceiling is cut down where the hull's side view is lower
than the room, so the side view of the hull shapes the rooms."""
import sys, os, json, math
import numpy as np, cv2
from scipy import ndimage as ndi
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP

SHIP, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fleet_" + SHIP, "eng")
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
RS = CFG["room_sheets"]
img = cv2.cvtColor(cv2.imread(os.path.join(HERE, CFG["sheet"])), cv2.COLOR_BGR2RGB).astype(int)
K = float(CFG.get("k", 0.7)); PPM = float(RS["px_per_m"]); X0 = float(RS["x0"])
AX, Y0, NOSE, CYS = RS["ax"], RS["y0"], RS["nose"], RS["cys"]
SKIN = float(RS.get("skin", 0.6)); PITCH = float(RS.get("pitch", 4.0))
FLOOR = RS["floor_z"]; HEIGHT = RS["height"]; DECKS = [d for d in ["upper4", "upper3", "upper2", "upper", "main", "lower", "lower2", "lower3"] if d in RS["floor_z"]]
DNAME = CFG.get("deck_names", {})
MECH_H, MECH_W, PILOT_H = 6.0, 3.6, 1.8

def m_of(sx, sy):      # tracer px -> metres: x from the stern, y from the centre line (port is minus)
    return ((NOSE - (sy - Y0) / K) - X0) / PPM, ((sx - AX) / K) / PPM

# ---- the hull: top silhouette from the main deck panel, side silhouette from the sheet's side section
bg = np.array(RS.get("bg", [236, 239, 243]))
def not_bg(a, tol=14): return np.abs(a - bg).sum(2) > tol
p0 = CFG["panels"]["main"][0]; pan = img[p0:p0 + CFG["panel_h"]]
tm = ndi.binary_fill_holes(ndi.binary_closing(not_bg(pan), iterations=3)); tm = ndi.binary_opening(tm, iterations=4)
lab, n = ndi.label(tm); tm = lab == 1 + int(np.argmax(ndi.sum(tm, lab, range(1, n + 1))))
cnt = max(cv2.findContours(tm.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)[0], key=cv2.contourArea)
HULL_TOP = np.array([((x - X0) / PPM, (y - CYS) / PPM) for x, y in cv2.approxPolyDP(cnt, 1.5, True)[:, 0]])
sy0, sy1 = RS["side_rows"]; ZPX = RS["z0_row"]
sp = img[sy0:sy1]
sm = ndi.binary_opening(not_bg(sp), iterations=3)      # (the label leader lines are thin: gone before the holes are filled)
sm = ndi.binary_fill_holes(ndi.binary_closing(sm, iterations=4)); sm = ndi.binary_opening(sm, iterations=6)
lab, n = ndi.label(sm); sm = lab == 1 + int(np.argmax(ndi.sum(sm, lab, range(1, n + 1))))
cnt = max(cv2.findContours(sm.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)[0], key=cv2.contourArea)
HULL_SIDE = np.array([((x - X0) / PPM, (ZPX - (y + sy0)) / PPM) for x, y in cv2.approxPolyDP(cnt, 1.5, True)[:, 0]])
cols = np.where(sm.any(0))[0]
TOPZ = {int(c): (ZPX - (sy0 + np.argmax(sm[:, c]))) / PPM for c in cols}
def hull_top_z(xm):
    c = int(round(xm * PPM + X0)); c = min(max(c, cols.min()), cols.max()); return TOPZ.get(c, 0.0)
BOTZ = {int(c): (ZPX - (sy0 + sm.shape[0] - 1 - np.argmax(sm[::-1, c]))) / PPM for c in cols}
# the hull in 3D from both views (not the top view pushed up): at every point inside the top outline the hull is as
# tall as the side view says at that station, rounded off toward the outline (full height on the deepest line, none at the rim)
GR = float(RS.get("grid", 0.2)); ZMID = float(RS.get("z_mid", 24.5))
gx = np.arange(HULL_TOP[:, 0].min() - 1, HULL_TOP[:, 0].max() + 1 + GR, GR); gy = np.arange(HULL_TOP[:, 1].min() - 1, HULL_TOP[:, 1].max() + 1 + GR, GR)
mk = np.zeros((len(gy), len(gx)), np.uint8)
cv2.fillPoly(mk, [np.round(np.c_[(HULL_TOP[:, 0] - gx[0]) / GR, (HULL_TOP[:, 1] - gy[0]) / GR]).astype(np.int32)], 1)
ZTOP = np.full(mk.shape, -np.inf); ZBOT = np.full(mk.shape, np.inf)
if RS.get("glb"):
    # the ship's own model is the hull: its outer skin seen from above and from below, at the sheet's scale
    # (model: nose at -Z, up +Y; sheet: x from the stern, port is minus y)
    import trimesh
    gm = trimesh.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RS["glb"]), force="mesh")
    V = np.array(gm.vertices); F = np.array(gm.faces); sc = (HULL_TOP[:, 0].max() - HULL_TOP[:, 0].min()) / (V[:, 2].max() - V[:, 2].min())
    P = np.c_[(V[:, 2].max() - V[:, 2]) * sc + HULL_TOP[:, 0].min(), -V[:, 0] * sc, (V[:, 1] - V[:, 1].min()) * sc + HULL_SIDE[:, 1].min()]
    for tri in P[F]:
        j0, j1 = int(np.floor((tri[:, 0].min() - gx[0]) / GR)), int(np.ceil((tri[:, 0].max() - gx[0]) / GR))
        i0, i1 = int(np.floor((tri[:, 1].min() - gy[0]) / GR)), int(np.ceil((tri[:, 1].max() - gy[0]) / GR))
        j0, i0 = max(j0, 0), max(i0, 0); j1, i1 = min(j1, len(gx) - 1), min(i1, len(gy) - 1)
        if j1 < j0 or i1 < i0: continue
        X, Y = np.meshgrid(gx[j0:j1 + 1], gy[i0:i1 + 1])
        (ax_, ay_, az_), (bx_, by_, bz_), (cx_, cy_, cz_) = tri
        den = (by_ - cy_) * (ax_ - cx_) + (cx_ - bx_) * (ay_ - cy_)
        if abs(den) < 1e-9: continue
        w0 = ((by_ - cy_) * (X - cx_) + (cx_ - bx_) * (Y - cy_)) / den; w1 = ((cy_ - ay_) * (X - cx_) + (ax_ - cx_) * (Y - cy_)) / den; w2 = 1 - w0 - w1
        ins = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not ins.any(): continue
        Z = w0 * az_ + w1 * bz_ + w2 * cz_
        zt = ZTOP[i0:i1 + 1, j0:j1 + 1]; zb = ZBOT[i0:i1 + 1, j0:j1 + 1]
        zt[ins] = np.maximum(zt[ins], Z[ins]); zb[ins] = np.minimum(zb[ins], Z[ins])
    mk = np.isfinite(ZTOP).astype(np.uint8); mk = ndi.binary_closing(mk, iterations=2).astype(np.uint8) & np.isfinite(ZTOP)
    ZTOP = np.where(mk > 0, ZTOP, np.nan); ZBOT = np.where(mk > 0, ZBOT, np.nan)
    HULL_MODEL = (P, F)
def hull_z(x, y):
    i = int(round((y - gy[0]) / GR)); j = int(round((x - gx[0]) / GR))
    if i < 0 or j < 0 or i >= len(gy) or j >= len(gx) or not mk[i, j]: return ZMID, ZMID
    return float(ZTOP[i, j]), float(ZBOT[i, j])
LEN = HULL_TOP[:, 0].max() - HULL_TOP[:, 0].min(); BEAM = HULL_TOP[:, 1].max() - HULL_TOP[:, 1].min()
HGT = HULL_SIDE[:, 1].max() - HULL_SIDE[:, 1].min()

# ---- the rooms
kinds = json.load(open(os.path.join(HERE, "overrides.json"))).get("kinds", {})
ROOMS = []
for dk in DECKS:
    d = json.load(open(os.path.join(HERE, "plan.json" if dk == "main" else "deck_%s.json" % dk)))
    for nm, g in d["rooms"].items():
        pts = np.array([m_of(x, y) for x, y in g["coordinates"][0]])
        kind = kinds.get(nm, "pilot")
        h = HEIGHT.get(nm, HEIGHT.get("_" + kind, 3.0)); fz = FLOOR[dk]
        ROOMS.append({"deck": dk, "name": nm, "kind": kind, "pts": pts, "fz": fz, "h": h})

def profile(r):
    """side profile of the room (x, z): flat floor, ceiling at its height but never above the hull's inside"""
    x0, x1 = r["pts"][:, 0].min(), r["pts"][:, 0].max()
    xs = np.linspace(x0, x1, 40)
    yc = (r["pts"][:, 1].min() + r["pts"][:, 1].max()) / 2
    top = np.array([min(r["fz"] + r["h"], hull_z(x, yc)[0] - SKIN) for x in xs])
    top = np.maximum(top, r["fz"] + 2.2)
    # straighten: the ceiling is flat where it can be, and one straight slope where the hull cuts it
    full = r["fz"] + r["h"]
    if (top >= full - 0.05).all(): return [(x0, r["fz"]), (x1, r["fz"]), (x1, full), (x0, full)], False
    a, b = top[0], top[-1]
    flat = xs[top >= full - 0.05]
    pts = [(x0, r["fz"]), (x1, r["fz"]), (x1, b)]
    if len(flat): pts += [(flat.max(), full), (flat.min(), full)] if a < full - 0.05 and b < full - 0.05 else ([(flat.max(), full)] if b < full - 0.05 else [(flat.min(), full)])
    pts.append((x0, a))
    return pts, True

def iso(x, y, z): return ((x - y) * 0.866, (x + y) * 0.5 * -1 + z) if False else ((x + y) * 0.866, (x - y) * 0.5 + z)

def figure(ax, x, z, h, kind, col):
    """a standing figure h tall with its feet at (x, z): pilot or mech, as an outline"""
    if kind == "pilot":
        s = h / 1.8
        pts = [(-.12, 0), (-.2, .85), (-.3, .8), (-.33, 1.42), (-.14, 1.5), (-.1, 1.56), (-.12, 1.7), (0, 1.8), (.12, 1.7), (.1, 1.56), (.14, 1.5), (.33, 1.42), (.3, .8), (.2, .85), (.12, 0), (.02, 0), (0, .8), (-.02, 0)]
    else:
        s = h / 6.0
        pts = [(-1.3, 0), (-1.2, .5), (-.75, .6), (-.9, 2.3), (-.6, 2.6), (-.7, 3.2), (-1.8, 3.3), (-1.7, 4.9), (-1.2, 5.2), (-.45, 5.25), (-.4, 5.75), (0, 6.0), (.4, 5.75), (.45, 5.25), (1.2, 5.2), (1.7, 4.9), (1.8, 3.3), (.7, 3.2), (.6, 2.6), (.9, 2.3), (.75, .6), (1.2, .5), (1.3, 0), (.3, 0), (.25, 2.2), (-.25, 2.2), (-.3, 0)]
    ax.add_patch(MP([(x + px * s, z + pz * s) for px, pz in pts], closed=True, fc=col, ec="white", lw=0.6, alpha=0.9, zorder=6))

BG, INK, MECH, PILOT, LIFT, GHOST = "#0b0f14", "#e8eef5", "#2fae62", "#7fc8ff", "#f5cc3c", "#3a4654"
def colour(k): return {"mech": MECH, "lift": LIFT}.get(k, PILOT)
def dim(ax, a, b, txt, off=(0, 0), **kw):
    ax.annotate("", a, b, arrowprops=dict(arrowstyle="<->", color=INK, lw=0.8))
    ax.text((a[0] + b[0]) / 2 + off[0], (a[1] + b[1]) / 2 + off[1], txt, color=INK, fontsize=8, ha="center", va="center",
            bbox=dict(fc=BG, ec="none", pad=1.0), **kw)
def clean(ax):
    ax.set_facecolor(BG); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for s in ax.spines.values(): s.set_color("#243040")

def card(fig, gs, r):
    pts = r["pts"]; x0, x1, y0, y1 = pts[:, 0].min(), pts[:, 0].max(), pts[:, 1].min(), pts[:, 1].max()
    L, W = x1 - x0, y1 - y0; col = colour(r["kind"]); prof, _c = profile(r); prof = np.array(prof)
    cz = [hull_z(x, y)[0] - SKIN - r["fz"] for x, y in pts]; bz = [r["fz"] - hull_z(x, y)[1] - SKIN for x, y in pts]
    hmax = min(r["h"], max(max(cz), 2.2)); hmin = max(min(min(cz), r["h"]), 0.0); cut = hmin < r["h"] - 0.05
    r["low"] = hmin; r["floor_gap"] = min(bz)
    pad = max(L, W, hmax) * 0.22 + 1.2
    # top view
    ax = fig.add_subplot(gs[0]); clean(ax)
    ax.add_patch(MP(HULL_TOP, closed=True, fc="#141b24", ec=GHOST, lw=0.8))
    ax.add_patch(MP(pts, closed=True, fc=col + "55", ec=col, lw=1.6))
    ax.set_xlim(x0 - pad, x1 + pad); ax.set_ylim(y1 + pad, y0 - pad)
    dim(ax, (x0, y1 + pad * 0.45), (x1, y1 + pad * 0.45), "%.1f m" % L); dim(ax, (x0 - pad * 0.45, y0), (x0 - pad * 0.45, y1), "%.1f m" % W, rotation=90)
    ax.add_patch(plt.Rectangle((x0 + 0.4, y0 + 0.4), 0.5, 0.5, fc="white", ec="none", zorder=6))            # pilot footprint
    if r["kind"] == "mech": ax.add_patch(plt.Rectangle((x0 + 1.4, y0 + 0.4), 2.4, MECH_W, fc="#ff9d3c", ec="white", lw=0.5, zorder=6))
    ax.set_title("TOP", color="#8fa3b8", fontsize=8, loc="left", pad=2)
    # side view
    ax = fig.add_subplot(gs[1]); clean(ax)
    ax.add_patch(MP(HULL_SIDE, closed=True, fc="#141b24", ec=GHOST, lw=0.8))
    ax.add_patch(MP(prof, closed=True, fc=col + "55", ec=col, lw=1.6))
    ax.set_xlim(x0 - pad, x1 + pad); ax.set_ylim(r["fz"] - pad * 0.8, r["fz"] + hmax + pad * 0.8)
    figure(ax, x0 + min(0.8, L * 0.2), r["fz"], PILOT_H, "pilot", "white")
    if r["kind"] == "mech" or hmax >= MECH_H: figure(ax, x0 + min(4.0, L * 0.45), r["fz"], MECH_H, "mech", "#ff9d3c")
    dim(ax, (x1 + pad * 0.45, r["fz"]), (x1 + pad * 0.45, r["fz"] + hmax), "%.1f m" % hmax, rotation=90)
    if cut: ax.text(x0, r["fz"] + hmax + pad * 0.45, ("ceiling follows the hull: %.1f m at its lowest corner" % hmin) if hmin >= 2.0 else ("DOES NOT FIT: the hull leaves %.1f m here" % hmin), color="#ffb86b", fontsize=7, va="center")
    ax.set_title("SIDE", color="#8fa3b8", fontsize=8, loc="left", pad=2)
    # isometric view of the room
    ax = fig.add_subplot(gs[2]); clean(ax)
    fl = [iso(x, y, r["fz"]) for x, y in pts]
    ax.add_patch(MP(fl, closed=True, fc=col + "33", ec=col, lw=1.0))
    def top_z(x): return float(np.interp(x, [p[0] for p in sorted([tuple(q) for q in prof[2:]])], [p[1] for p in sorted([tuple(q) for q in prof[2:]])]))
    def ceil_at(x, y): return max(r["fz"] + 2.2, min(r["fz"] + r["h"], hull_z(x, y)[0] - SKIN))
    tp = [iso(x, y, ceil_at(x, y)) for x, y in pts]
    for (a, b) in zip(fl, tp): ax.plot([a[0], b[0]], [a[1], b[1]], color=col, lw=0.8)
    ax.add_patch(MP(tp, closed=True, fc=col + "22", ec=col, lw=1.4))
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    fx, fz_ = iso(x0 + min(0.8, L * 0.2), cy, r["fz"]); figure(ax, fx, fz_, PILOT_H, "pilot", "white")
    if r["kind"] == "mech" or hmax >= MECH_H: fx, fz_ = iso(x0 + min(4.0, L * 0.45), cy, r["fz"]); figure(ax, fx, fz_, MECH_H, "mech", "#ff9d3c")
    allp = np.array(fl + tp); m = pad * 0.5
    ax.set_xlim(allp[:, 0].min() - m, allp[:, 0].max() + m); ax.set_ylim(allp[:, 1].min() - m, allp[:, 1].max() + m)
    ax.set_title("ISOMETRIC", color="#8fa3b8", fontsize=8, loc="left", pad=2)
    # where it sits: the ship as a flat ghost, with the axes
    ax = fig.add_subplot(gs[3]); clean(ax)
    ax.add_patch(MP([iso(x, y, r["fz"]) for x, y in HULL_TOP], closed=True, fc="#1a2330", ec="#6b7d92", lw=0.8))
    xa, xb = HULL_TOP[:, 0].min(), HULL_TOP[:, 0].max(); yb = BEAM / 2
    for a, b, t in (((xa, 0, r["fz"]), (xb + 4, 0, r["fz"]), "length"), ((cx, -yb - 3, r["fz"]), (cx, yb + 3, r["fz"]), "beam"), ((cx, 0, r["fz"]), (cx, 0, r["fz"] + 14), "up")):
        p, q = iso(*a), iso(*b); ax.plot([p[0], q[0]], [p[1], q[1]], color="#ff5c5c" if t == "length" else ("#5cff8a" if t == "beam" else "#5cb8ff"), lw=0.9, ls="--")
        ax.text(q[0], q[1], t, color="#8fa3b8", fontsize=6.5, ha="left", va="bottom")
    ax.add_patch(MP(fl, closed=True, fc=col, ec="white", lw=0.8, zorder=5))
    for (a, b) in zip(fl, tp): ax.plot([a[0], b[0]], [a[1], b[1]], color=col, lw=0.6, zorder=5)
    ax.add_patch(MP(tp, closed=True, fc=col + "88", ec="white", lw=0.6, zorder=5))
    ax.autoscale_view(); ax.margins(0.04)
    ax.set_title("WHERE IT SITS", color="#8fa3b8", fontsize=8, loc="left", pad=2)
    return L, W, hmax, cut

def deck_sheet(dk):
    rs = [r for r in ROOMS if r["deck"] == dk]
    rs.sort(key=lambda r: (-(r["kind"] == "mech"), r["kind"] == "lift", -r["pts"][:, 0].mean()))
    n = len(rs); fig = plt.figure(figsize=(13, 1.2 + 3.1 * n), facecolor=BG)
    outer = fig.add_gridspec(n, 1, top=1 - 1.75 / (1.2 + 3.1 * n), bottom=0.01, left=0.02, right=0.98, hspace=0.42)
    fig.text(0.02, 1 - 0.35 / (1.2 + 3.1 * n), "%s  -  %s" % (RS["title"], DNAME.get(dk, dk).upper()), color=INK, fontsize=17, weight="bold", va="top")
    fig.text(0.02, 1 - 0.78 / (1.2 + 3.1 * n), "floor at %.0f m above the keel line   -   white figure = pilot %.1f m   -   orange figure = mech %.0f m x %.1f m   -   grey = the ship's hull" % (FLOOR[dk], PILOT_H, MECH_H, MECH_W), color="#8fa3b8", fontsize=9, va="top")
    rows = []
    for i, r in enumerate(rs):
        gs = outer[i].subgridspec(1, 4, wspace=0.06, width_ratios=[1, 1, 1, 1.25])
        L, W, H, cut = card(fig, gs, r)
        y = outer[i].get_position(fig).y1
        fig.text(0.02, y + 0.22 / (1.2 + 3.1 * n), "%s    %s room    %.1f x %.1f x %.1f m%s" % (r["name"].upper(), {"mech": "MECH", "lift": "LIFT"}.get(r["kind"], "PILOT"), L, W, H, "   (sloped ceiling)" if cut else ""),
                 color=colour(r["kind"]), fontsize=11, weight="bold", va="bottom")
        rows.append((dk, r["name"], r["kind"], round(L, 1), round(W, 1), round(H, 1), bool(cut), round(r["low"], 1), round(r["floor_gap"], 1)))
    p = os.path.join(OUT, "%s - rooms - %s.png" % (RS["file"], dk)); fig.savefig(p, dpi=105, facecolor=BG); plt.close(fig); print(p, n, "rooms")
    return rows

def ship_sheet():
    fig = plt.figure(figsize=(13, 17), facecolor=BG)
    gs = fig.add_gridspec(3, 1, height_ratios=[1.25, 1, 1.5], top=0.935, bottom=0.02, left=0.03, right=0.97, hspace=0.12)
    fig.text(0.03, 0.985, "%s  -  SHIP AND DECKS" % RS["title"], color=INK, fontsize=18, weight="bold", va="top")
    fig.text(0.03, 0.966, "length %.0f m   -   beam %.1f m   -   height %.1f m   -   deck to deck %.1f m   -   mech %.0f m tall, pilot %.1f m" % (LEN, BEAM, HGT, PITCH, MECH_H, PILOT_H), color="#8fa3b8", fontsize=10, va="top")
    ax = fig.add_subplot(gs[0]); clean(ax); ax.add_patch(MP(HULL_TOP, closed=True, fc="#141b24", ec="#8fa3b8", lw=1.2))
    for r in ROOMS:
        if r["deck"] == "main": ax.add_patch(MP(r["pts"], closed=True, fc=colour(r["kind"]) + "66", ec=colour(r["kind"]), lw=0.9))
    xa, xb = HULL_TOP[:, 0].min(), HULL_TOP[:, 0].max(); ya, yb = HULL_TOP[:, 1].min(), HULL_TOP[:, 1].max()
    ax.set_xlim(xa - 6, xb + 6); ax.set_ylim(yb + 7, ya - 4)
    dim(ax, (xa, yb + 4), (xb, yb + 4), "%.0f m" % LEN); dim(ax, (xa - 3.5, ya), (xa - 3.5, yb), "%.1f m" % BEAM, rotation=90)
    ax.set_title("TOP  (main deck rooms shown)   stern left, nose right", color="#8fa3b8", fontsize=9, loc="left")
    ax = fig.add_subplot(gs[1]); clean(ax); ax.add_patch(MP(HULL_SIDE, closed=True, fc="#141b24", ec="#8fa3b8", lw=1.2))
    for r in ROOMS:
        ax.add_patch(MP(profile(r)[0], closed=True, fc=colour(r["kind"]) + "44", ec=colour(r["kind"]), lw=0.7))
    za, zb = HULL_SIDE[:, 1].min(), HULL_SIDE[:, 1].max()
    for dk in DECKS: ax.plot([xa, xb], [FLOOR[dk]] * 2, color="#56687c", lw=0.5, ls=":"); ax.text(xb + 0.5, FLOOR[dk] + 0.4, dk.upper(), color="#8fa3b8", fontsize=7)
    figure(ax, xa - 2.5, za, MECH_H, "mech", "#ff9d3c"); figure(ax, xa - 5.0, za, PILOT_H, "pilot", "white")
    ax.set_xlim(xa - 7, xb + 7); ax.set_ylim(za - 4, zb + 3)
    dim(ax, (xb + 5, za), (xb + 5, zb), "%.1f m" % HGT, rotation=90)
    ax.set_title("SIDE  (every deck's rooms)", color="#8fa3b8", fontsize=9, loc="left")
    ax = fig.add_subplot(gs[2]); clean(ax)
    for dk in reversed(DECKS):
        z = FLOOR[dk]
        ax.add_patch(MP([iso(x, y, z) for x, y in HULL_TOP], closed=True, fc="#18212d", ec="#6b7d92", lw=0.7, alpha=0.75))
        for r in [q for q in ROOMS if q["deck"] == dk]:
            fl = [iso(x, y, z) for x, y in r["pts"]]; tp = [iso(x, y, z + min(r["h"], 3.0 if r["kind"] != "mech" else r["h"])) for x, y in r["pts"]]
            ax.add_patch(MP(fl, closed=True, fc=colour(r["kind"]) + "55", ec=colour(r["kind"]), lw=0.6))
            if r["kind"] == "mech":
                for a, b in zip(fl, tp): ax.plot([a[0], b[0]], [a[1], b[1]], color=MECH, lw=0.5)
                ax.add_patch(MP(tp, closed=True, fc=MECH + "22", ec=MECH, lw=0.7))
        p = iso(xb + 1, 0, z); ax.text(p[0] + 1, p[1], DNAME.get(dk, dk).upper(), color="#8fa3b8", fontsize=7.5, va="center")
    z = FLOOR["lower2"]; cx = (xa + xb) / 2
    for a, b, t, c in (((xa, 0, z), (xb + 5, 0, z), "length", "#ff5c5c"), ((cx, ya - 3, z), (cx, yb + 3, z), "beam", "#5cff8a"), ((cx, 0, z), (cx, 0, FLOOR["upper2"] + 8), "up", "#5cb8ff")):
        p, q = iso(*a), iso(*b); ax.plot([p[0], q[0]], [p[1], q[1]], color=c, lw=1.0, ls="--"); ax.text(q[0], q[1], t, color=c, fontsize=8)
    ax.autoscale_view(); ax.margins(0.03)
    ax.set_title("ISOMETRIC  (the five decks, hull as a flat ghost on each, with the axes)", color="#8fa3b8", fontsize=9, loc="left")
    p = os.path.join(OUT, "%s - ship and decks.png" % RS["file"]); fig.savefig(p, dpi=105, facecolor=BG); plt.close(fig); print(p)

os.makedirs(OUT, exist_ok=True)
np.savez_compressed(os.path.join(OUT, "hull_field.npz"), gx=gx, gy=gy, mask=mk, ztop=ZTOP, zbot=ZBOT, hull_top=HULL_TOP, hull_side=HULL_SIDE)
json.dump({"skin": SKIN, "floor_z": FLOOR, "decks": DECKS, "deck_names": DNAME, "rooms": [{"deck": r["deck"], "name": r["name"], "kind": r["kind"], "fz": r["fz"], "h": r["h"], "pts": r["pts"].tolist()} for r in ROOMS]}, open(os.path.join(OUT, "build.json"), "w"))
print("hull %.1f x %.1f x %.1f m" % (LEN, BEAM, HGT))
ship_sheet()
allrows = []
for dk in DECKS: allrows += deck_sheet(dk)
json.dump(allrows, open(os.path.join(OUT, "rooms.json"), "w"), indent=0)
