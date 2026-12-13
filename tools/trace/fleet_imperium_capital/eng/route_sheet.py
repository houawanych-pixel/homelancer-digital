#!/usr/bin/env python3
"""Imperium Capital: the dungeon route from the owner's Nano Banana route map (v3, Dec 13 2026) laid onto the REAL
five decks (eng/plan.json = main, deck_upper.json, deck_lower.json, unused_decks/deck_upper2.json + deck_lower2.json;
source frame, nose up, 10 px = 1 m). Lifts A-D are the real shafts, the same spot on every deck.
Owner's route logic kept: START on the Main Deck, yellow card on the Lower Deck, orange on the Upper Deck, red on Upper
Deck 2, the boss behind the red door on the Main Deck (Mech Hall Fore, to become the Throne Hall), EXIT on Lower Deck 2.
Fix of v3: the path from START to Lift B is OPEN (the Lower Deck's fore half, where the cards are, is only reached by Lifts B and D); the yellow door sits between the lift lobby and the forward ship.
Paths are walked on each deck's real floor (shortest path on the walkable area), red = mech-size, blue = on foot only.
usage: python3 route_sheet.py  ->  route_on_real_decks.png, route.json"""
import json, os
import numpy as np
from shapely.geometry import shape, Point
from PIL import Image, ImageDraw
from skimage.graph import route_through_array
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.patches import Polygon as MP, FancyBboxPatch

HERE = os.path.dirname(os.path.abspath(__file__))
DECKS = [("UPPER DECK 2", "unused_decks/deck_upper2.json"), ("UPPER DECK", "deck_upper.json"), ("MAIN DECK", "plan.json"),
         ("LOWER DECK", "deck_lower.json"), ("LOWER DECK 2", "unused_decks/deck_lower2.json")]
D = {n: json.load(open(os.path.join(HERE, f))) for n, f in DECKS}
MECHY = ("Hangar", "Hall", "Bay", "Reactor", "Engine", "Cargo", "Mech", "Lift", "Lobby", "Launch", "Vehicle", "Thruster")
def is_mech(room): return any(k in room for k in MECHY)
def ctr(deck, room):
    c = shape(D[deck]["rooms"][room]).centroid
    return (c.x, c.y)

# the route: (deck, from, to, what happens at 'to')
LEGS = [
    ("MAIN DECK", "Hangar Bay", "Lift B", "START at the docking port, open way to Lift B"),
    ("LOWER DECK", "Lift B", "Detention Block (starboard)", "YELLOW card"),
    ("LOWER DECK", "Detention Block (starboard)", "Lift B", ""),
    ("MAIN DECK", "Lift B", "Lift D", "through the YELLOW door"),
    ("UPPER DECK", "Lift D", "Comms Room", "ORANGE card"),
    ("UPPER DECK", "Comms Room", "Lift B", "through the ORANGE door"),
    ("UPPER DECK 2", "Lift B", "Briefing Room", "RED card"),
    ("UPPER DECK 2", "Briefing Room", "Lift B", ""),
    ("MAIN DECK", "Lift B", "Mech Hall Fore", "through the RED door: THRONE HALL boss"),
    ("MAIN DECK", "Mech Hall Fore", "Lift C", "after the boss"),
    ("LOWER DECK 2", "Lift C", "Airlock Vestibule (starboard)", "EXIT: escape pods"),
]
DOOR_AT = {3: ("yellow", 0.5), 5: ("orange", 0.55), 8: ("red", 0.8)}   # leg index -> key door colour, place along the leg

def walk_grid(deck):
    fl = shape(D[deck]["floor"])
    x0, y0, x1, y1 = fl.bounds
    W, H = int(x1 - x0) + 4, int(y1 - y0) + 4
    im = Image.new("L", (W, H), 0); dr = ImageDraw.Draw(im)
    for g in (fl.geoms if hasattr(fl, "geoms") else [fl]):
        dr.polygon([(x - x0 + 2, y - y0 + 2) for x, y in g.exterior.coords], fill=255)
        for h in g.interiors: dr.polygon([(x - x0 + 2, y - y0 + 2) for x, y in h.coords], fill=0)
    for r in D[deck]["rooms"].values():   # every room box counts as floor too (doors join them)
        for g in (shape(r).geoms if hasattr(shape(r), "geoms") else [shape(r)]):
            dr.polygon([(x - x0 + 2, y - y0 + 2) for x, y in g.exterior.coords], fill=255)
    a = np.asarray(im) > 0
    return a, x0 - 2, y0 - 2

GR = {n: walk_grid(n) for n, _ in DECKS}
def path(deck, p, q):
    a, ox, oy = GR[deck]
    cost = np.where(a, 1.0, 1e6)
    s = (int(p[1] - oy), int(p[0] - ox)); e = (int(q[1] - oy), int(q[0] - ox))
    pts, c = route_through_array(cost, s, e, fully_connected=True, geometric=True)
    pts = np.array(pts)[:, ::-1].astype(float); pts[:, 0] += ox; pts[:, 1] += oy
    return pts[::6].tolist() + [list(q)], c < 1e5

route = []
for i, (dk, a, b, note) in enumerate(LEGS):
    pts, ok = path(dk, ctr(dk, a), ctr(dk, b))
    route.append({"deck": dk, "from": a, "to": b, "note": note, "pts": pts, "ok": bool(ok), "mech": is_mech(a) and is_mech(b)})
    L = sum(np.hypot(*(np.diff(np.array(pts), axis=0).T))) / 10.0
    print("%2d %-13s %-30s -> %-30s %5.0f m %s %s" % (i + 1, dk, a, b, L, "ok" if ok else "BLOCKED", note))

# ---------------- draw: five decks side by side, nose up, the owner's red holographic look ----------------
RED, DIM, BLUE = "#ff2a2a", "#5a0c0c", "#4fb4ff"
COLS = {"yellow": "#ffd21a", "orange": "#ff8a1a", "red": "#ff1f1f"}
fig, axs = plt.subplots(1, 5, figsize=(40, 15.5), dpi=70, gridspec_kw=dict(wspace=0.02)); fig.patch.set_facecolor("#060606")
for ax, (dk, _) in zip(axs, DECKS):
    d = D[dk]; ax.set_facecolor("#060606")
    fl = shape(d["floor"])
    for g in (fl.geoms if hasattr(fl, "geoms") else [fl]):
        ax.add_patch(MP(np.array(g.exterior.coords), closed=True, fc="#2a0505", ec=RED, lw=2.2))
    for nm, r in d["rooms"].items():
        g = shape(r)
        for gg in (g.geoms if hasattr(g, "geoms") else [g]):
            ax.add_patch(MP(np.array(gg.exterior.coords), closed=True, fc=("#4a0808" if is_mech(nm) else "#300606"), ec="#c81e1e", lw=0.9))
        if nm.startswith("Lift"):
            c = g.centroid
            ax.add_patch(FancyBboxPatch((c.x - 16, c.y - 16), 32, 32, boxstyle="round,pad=2", fc="#0b2a55", ec="#7fc4ff", lw=2, zorder=6))
            ax.text(c.x, c.y, nm[-1], color="white", fontsize=15, ha="center", va="center", fontweight="bold", zorder=7)
        elif g.area > 2200:
            c = g.representative_point()
            ax.text(c.x, c.y, nm.replace(" (port)", "\n(port)").replace(" (starboard)", "\n(stbd)"), color="#ffb0b0", fontsize=8, ha="center", va="center", zorder=3)
    ax.set_title(dk, color="#ff4d4d", fontsize=22, fontweight="bold")
    x0, y0, x1, y1 = (115, 40, 945, 1500)
    ax.plot([x0 + 20, x0 + 520], [y1 - 20, y1 - 20], color="white", lw=3)
    for k in range(0, 51, 10): ax.plot([x0 + 20 + k * 10] * 2, [y1 - 20, y1 - 32], color="white", lw=2); ax.text(x0 + 20 + k * 10, y1 - 40, "%dm" % k, color="white", fontsize=9, ha="center")
    ax.set_xlim(x0, x1); ax.set_ylim(y1, y0); ax.set_aspect("equal"); ax.set_axis_off()
AX = {dk: ax for ax, (dk, _) in zip(axs, DECKS)}
for i, lg in enumerate(route):
    ax = AX[lg["deck"]]; p = np.array(lg["pts"])
    ax.plot(p[:, 0], p[:, 1], color=(RED if lg["mech"] else BLUE), lw=(7 if lg["mech"] else 4), alpha=0.95, zorder=8, solid_capstyle="round")
    ax.annotate("", xy=p[-1], xytext=p[max(0, len(p) - 4)], arrowprops=dict(arrowstyle="-|>", color="white", lw=2, mutation_scale=22), zorder=9)
    m = p[len(p) // 2]
    ax.text(m[0] + 14, m[1], str(i + 1), color="black", fontsize=11, fontweight="bold", zorder=10,
            bbox=dict(boxstyle="circle,pad=0.25", fc="white", ec="none"))
    if i in DOOR_AT:
        col, t = DOOR_AT[i]; q = p[int((len(p) - 1) * t)]
        ax.add_patch(FancyBboxPatch((q[0] - 22, q[1] - 7), 44, 14, boxstyle="round,pad=1", fc=COLS[col], ec="white", lw=1.5, zorder=11))
        ax.text(q[0], q[1] - 20, col.upper() + " DOOR", color=COLS[col], fontsize=10, ha="center", fontweight="bold", zorder=11)
    t = p[-1]
    if "card" in lg["note"]:
        col = lg["note"].split()[0].lower()
        ax.plot(t[0], t[1], marker="D", ms=17, mfc=COLS[col], mec="white", mew=2, zorder=12)
        ax.text(t[0], t[1] + 30, col.upper() + " CARD", color=COLS[col], fontsize=11, ha="center", fontweight="bold", zorder=12)
    if "THRONE" in lg["note"]:
        ax.text(t[0], t[1] - 34, "THRONE HALL\n(BOSS)", color="white", fontsize=13, ha="center", fontweight="bold", zorder=12,
                bbox=dict(boxstyle="round,pad=0.4", fc="#8a0000", ec="white"))
    if lg["note"].startswith("EXIT"):
        ax.text(t[0], t[1] + 38, "EXIT\n(escape pods)", color="white", fontsize=13, ha="center", fontweight="bold", zorder=12,
                bbox=dict(boxstyle="round,pad=0.4", fc="#0a6b2a", ec="white"))
    if lg["note"].startswith("START"):
        s = p[0]; ax.text(s[0], s[1] + 40, "START", color="white", fontsize=14, ha="center", fontweight="bold", zorder=12,
                          bbox=dict(boxstyle="round,pad=0.4", fc="#0b2a55", ec="#7fc4ff"))
steps = "   ".join("%d %s" % (i + 1, (lg["note"] or ("back to " + lg["to"]))) for i, lg in enumerate(route))
fig.text(0.01, 0.025, "ROUTE: " + steps, color="white", fontsize=14, wrap=True)
fig.text(0.01, 0.075, "Lifts need the card for the deck above: Lift D goes up with the YELLOW card, Lift B up to Upper Deck 2 with the ORANGE card. ", color="#ffd21a", fontsize=14)
fig.text(0.01, 0.05, "Red = mech-size way   Blue = on foot only   A-D = the 4 real lift shafts (same spot on every deck)   Numbers = order to play",
         color="#ffb0b0", fontsize=13)
fig.suptitle("IMPERIUM CAPITAL - DUNGEON ROUTE ON THE REAL DECKS (nose up)", color="#ff4d4d", fontsize=26, fontweight="bold")
fig.savefig(os.path.join(HERE, "route_on_real_decks.png"), facecolor=fig.get_facecolor(), bbox_inches="tight")
json.dump([{k: v for k, v in lg.items() if k != "pts"} for lg in route], open(os.path.join(HERE, "route.json"), "w"), indent=1)
print("blocked legs:", sum(not lg["ok"] for lg in route))
