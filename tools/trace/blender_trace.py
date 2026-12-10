#!/usr/bin/env python3
"""Exact trace of a Grok deck stack sheet for a Blender build (owner, Dec 10 2026: "trace EXACTLY what's drawn ...
Follow Grok's curves and angles as clean engineering lines").

Unlike from_grok_sheet.py (which squares everything off for the game decks) this keeps the drawn shapes: every room
outline, walkway and the deck's own outer wall are contours of the sheet's colour fields, smoothed a little and
simplified to clean segments (straight edges stay straight, curves become fine arcs of short segments).

Reads fleet_<id>/eng/sheet.json (panels, panel_h) and writes fleet_<id>/eng/blender/trace_<deck>.json in METRES:
  x = across (port -, starboard +), y = along (nose +), measured off the sheet's own scale bar.
usage: python3 -I blender_trace.py <ship id>"""
import json, os, re, sys
import cv2, numpy as np
from scipy import ndimage as ndi
from shapely.geometry import Polygon, Point, mapping
from shapely.ops import unary_union
import pytesseract

TR = os.path.dirname(os.path.abspath(__file__))
SID = sys.argv[1]
HERE = os.path.join(TR, "fleet_" + SID, "eng")
OUT = os.path.join(HERE, "blender"); os.makedirs(OUT, exist_ok=True)
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
BCFG = CFG.get("blender", {})
img = cv2.cvtColor(cv2.imread(os.path.join(HERE, CFG["sheet"])), cv2.COLOR_BGR2RGB).astype(int)
PANELS = {k: int(v[0]) for k, v in CFG["panels"].items()}
PH = int(CFG["panel_h"])
COL = {"mroom": (30, 122, 62), "proom": (176, 222, 142), "mway": (26, 68, 150), "pway": (150, 196, 240),
       "lift": (245, 204, 60), "reactor": (245, 140, 30)}
TOL = {"mway": 24, "reactor": 40, "lift": 40}
DECO = {"stair": (252, 232, 150), "dock": (30, 90, 160), "pod": (200, 120, 20), "hatch": (40, 60, 80), "dot": (255, 255, 255)}
BG = (232, 232, 240)
GHOST = tuple(CFG.get("ghost", (214, 221, 229)))
NAMES = CFG.get("names", {})
FLOOR_Z = BCFG.get("floor_z", {})

def near(a, c, tol): return np.abs(a - np.array(c)).sum(2) < tol

# ---- scale: the bar under each plan (ticks every 10 m, "0" first)
def scale_bar(dk):
    y0 = PANELS[dk] + PH - 160
    g = cv2.cvtColor(img[y0:y0 + 220].astype(np.uint8), cv2.COLOR_RGB2GRAY)
    best = None
    for r in range(0, g.shape[0] - 30):
        cols = np.where((g[r:r + 25] < 150).sum(0) >= 6)[0]
        if len(cols) < 6: continue
        groups = np.split(cols, np.where(np.diff(cols) > 3)[0] + 1)
        cx = [float(np.mean(gp)) for gp in groups]
        d = np.diff(cx)
        steps = [v for v in d if 200 < v < 300]
        if len(steps) >= 5:
            step = float(np.median(steps))
            # the 0 tick: first tick that starts a run of evenly spaced ticks
            for i, c in enumerate(cx):
                run = [c + k * step for k in range(5)]
                if all(min(abs(np.array(cx) - t)) < 4 for t in run):
                    best = (step / 10.0, c); break
            if best: break
    return best

# ---- one frame for every deck: the main deck's ship centre line (rows) and the scale bar's 0 (columns)
PPM, X0 = scale_bar("main")
pan = img[PANELS["main"]:PANELS["main"] + PH]
hm = ndi.binary_fill_holes(ndi.binary_closing(~near(pan, BG, 18), iterations=3))
lab, n = ndi.label(hm); hm = lab == 1 + int(np.argmax(ndi.sum(hm, lab, range(1, n + 1))))
ys, xs = np.where(hm); CY = (ys.min() + ys.max()) / 2.0
print("scale %.2f px/m, 0 m at x %.1f, centre row %.1f" % (PPM, X0, CY))

def to_m(x, y): return [round((y - CY) / PPM, 3), round((x - X0) / PPM, 3)]

def clean_contours(m, eps_px=0.9, sigma=1.2, min_area=300):
    """outer contours (with holes) of a mask, as lists of metre points: smoothed, then simplified"""
    m8 = m.astype(np.uint8)
    cnts, hier = cv2.findContours(m8, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    polys = []
    if hier is None: return polys
    def simp(c):
        c = c[:, 0].astype(float)
        if len(c) > 12:
            k = ndi.gaussian_filter1d(c, sigma, axis=0, mode="wrap")
            c = k
        c = cv2.approxPolyDP(c.astype(np.float32).reshape(-1, 1, 2), eps_px, True)[:, 0]
        return [to_m(float(x), float(y)) for x, y in c]
    for i, c in enumerate(cnts):
        if hier[0][i][3] != -1 or cv2.contourArea(c) < min_area: continue
        holes = [simp(cnts[j]) for j in range(len(cnts)) if hier[0][j][3] == i and cv2.contourArea(cnts[j]) >= min_area]
        polys.append({"outer": simp(c), "holes": holes})
    return polys

def read_name(p, m):
    ys, xs = np.where(m)
    crop = p[ys.min():ys.max() + 1, xs.min():xs.max() + 1].astype(np.uint8).copy()
    mm = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    g = cv2.cvtColor(crop, cv2.COLOR_RGB2GRAY)
    fill = int(np.median(g[mm])); g[~mm] = fill
    if fill < 128: g = 255 - g
    g = cv2.resize(g, None, fx=3, fy=3, interpolation=cv2.INTER_CUBIC)
    g = cv2.threshold(g, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)[1]
    g = cv2.copyMakeBorder(g, 20, 20, 20, 20, cv2.BORDER_CONSTANT, value=255)
    t = pytesseract.image_to_string(g, config="--psm 11").upper()
    t = re.sub(r"H ?[0-9.]+ ?M\b", " ", t); t = re.sub(r"[^A-Z0-9/&() ]+", " ", t)
    words = [w for w in t.split() if len(w) > 1 or w.isdigit()]
    lead = []
    while words and (words[0].isdigit() or len(words[0]) < 3): lead.append(words.pop(0))
    read_name.num = next((int(w) for w in lead if w.isdigit() and 0 < int(w) < 40), None)   # Grok's key number (circle)
    return " ".join(words).strip()

def door_ticks(p, rooms_m, ways_m):
    """the sheet draws a door as short dark ticks across the gap between a room and a walkway: find dark thin marks
    that touch both a room's margin and a walkway's margin; a door = the middle of one such cluster"""
    dark = (p.sum(2) < 330) & ~near(p, COL["mway"], 40) & ~near(p, COL["mroom"], 40)
    rz = ndi.binary_dilation(rooms_m, iterations=7); wz = ndi.binary_dilation(ways_m, iterations=7)
    lab, n = ndi.label(ndi.binary_dilation(dark & rz & wz, iterations=6))
    out = []
    for i in range(1, n + 1):
        m = lab == i
        if not 6 <= m.sum() <= 2500: continue
        cy, cx = ndi.center_of_mass(m)
        out.append((cx, cy))
    return out

DECKS = BCFG.get("order") or list(PANELS.keys())
SHAFTS = {}
VOTES = {}
report = {}
for dk in DECKS:
    y0 = PANELS[dk]; p = img[y0:y0 + PH]
    ppm_dk = scale_bar(dk)
    if ppm_dk and abs(ppm_dk[0] - PPM) > 0.15: print("  ! %s: scale %.2f differs from main %.2f" % (dk, ppm_dk[0], PPM))
    mk = {c: ndi.binary_opening(near(p, v, TOL.get(c, 45)), iterations=1) for c, v in COL.items()}
    # deck outline: everything drawn for this deck (not the page and not the ghost of the other decks), notches kept
    deckm = ~near(p, BG, 18) & ~near(p, GHOST, 14)
    # (the scale bar and room key sit under the plan: cut below the lowest drawn floor, never through a wing tip)
    anyfloor = mk["proom"] | mk["mroom"] | mk["pway"] | mk["mway"] | mk["lift"]
    low = int(np.where(anyfloor.any(1))[0].max()) + 12
    deckm[low:] = False
    deckm = ndi.binary_opening(deckm, iterations=2)
    deckm = ndi.binary_fill_holes(ndi.binary_closing(deckm, iterations=4))
    lab, n = ndi.label(deckm)
    sizes = ndi.sum(deckm, lab, range(1, n + 1))
    deckm = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 0.05 * sizes.max()])
    # rooms
    rooms = []
    for cls in ("mroom", "proom"):
        lab, n = ndi.label(mk[cls])
        for i in range(1, n + 1):
            cm = lab == i
            if cm.sum() < 400: continue
            cm = ndi.binary_fill_holes(ndi.binary_closing(cm, iterations=3))
            raw = read_name(p, cm)
            cy, cx = ndi.center_of_mass(cm)
            key = "%d,%d" % (round(cx / 20) * 20, round(cy / 20) * 20)
            nm = NAMES.get(dk, {}).get(key, NAMES.get(dk, {}).get(raw, raw.title() or "Room %s" % key))
            rooms.append({"name": nm, "read": raw, "at_px": key, "key_no": read_name.num, "kind": "mech" if cls == "mroom" else "pilot",
                          "poly": clean_contours(cm), "_m": cm})
    # walkways (pilot + mech): drawn walkway plus its stairs / hatches / dots / pods that sit on it
    ways = {}
    for cls in ("pway", "mway"):
        w = mk[cls].copy()
        wz = ndi.binary_dilation(w, iterations=6)
        for c, v in DECO.items():
            dl, dn = ndi.label(ndi.binary_closing(near(p, v, 30), iterations=2))
            for i in range(1, dn + 1):
                dm = dl == i
                if 20 < dm.sum() < (700 if c == "dot" else 30000) and (dm & wz).any(): w |= dm
        w = ndi.binary_closing(w, iterations=3)
        holes = ndi.binary_fill_holes(w) & ~w
        hl, hn = ndi.label(holes)
        for i in range(1, hn + 1):
            hm_ = hl == i
            # small holes, and label boxes (mostly white / lettering) are walkway; hatched islands and rooms are not
            whiteish = near(p, (248, 248, 248), 30)[hm_].mean() if hm_.any() else 0
            if hm_.sum() < 1500 or (whiteish > 0.45 and not (mk["proom"] | mk["mroom"] | mk["lift"])[hm_].any()): w |= hm_
        ways[cls] = w
    # lifts (one box round each yellow cluster) and stairs
    lifts = []
    cl, cn = ndi.label(ndi.binary_dilation(mk["lift"], iterations=4))
    for i in range(1, cn + 1):
        yy, xx = np.where(cl == i)
        if len(xx) < 600: continue
        cx, cy = (xx.min() + xx.max()) / 2, (yy.min() + yy.max()) / 2
        # one shaft = one spot on every deck; its letter is voted from Grok's "LIFT X" labels at the end
        nm = None
        for k, (sx, sy) in SHAFTS.items():
            if abs(sx - cx) < 40 and abs(sy - cy) < 40: nm = k
        if nm is None: nm = "S%d" % (len(SHAFTS) + 1); SHAFTS[nm] = (cx, cy)
        ry0, ry1 = max(0, yy.min() - 30), min(p.shape[0], yy.max() + 30); rx0, rx1 = max(0, xx.min() - 30), min(p.shape[1], xx.max() + 30)
        g_ = cv2.resize(cv2.cvtColor(p[ry0:ry1, rx0:rx1].astype(np.uint8), cv2.COLOR_RGB2GRAY), None, fx=3, fy=3, interpolation=cv2.INTER_CUBIC)
        for rot in (None, cv2.ROTATE_90_CLOCKWISE, cv2.ROTATE_90_COUNTERCLOCKWISE):
            gi = g_ if rot is None else cv2.rotate(g_, rot)
            txt_ = pytesseract.image_to_string(gi, config="--psm 11").upper()
            for mt in re.finditer(r"LIFT ?([A-H])\b", txt_): VOTES.setdefault(nm, []).append(mt.group(1))
            if "CORE" in txt_: VOTES.setdefault(nm, []).append("CORE")
        if not VOTES.get(nm):    # (label further off: a wider look)
            ry0, ry1 = max(0, yy.min() - 80), min(p.shape[0], yy.max() + 80); rx0, rx1 = max(0, xx.min() - 80), min(p.shape[1], xx.max() + 80)
            g_ = cv2.resize(cv2.cvtColor(p[ry0:ry1, rx0:rx1].astype(np.uint8), cv2.COLOR_RGB2GRAY), None, fx=3, fy=3, interpolation=cv2.INTER_CUBIC)
            for mt in re.finditer(r"LIFT ?([A-H])\b", pytesseract.image_to_string(g_, config="--psm 11").upper()):
                VOTES.setdefault(nm, []).append("?" + mt.group(1))
        a, b = to_m(xx.min(), yy.min()), to_m(xx.max(), yy.max())
        lifts.append({"name": nm, "min": [min(a[0], b[0]), min(a[1], b[1])], "max": [max(a[0], b[0]), max(a[1], b[1])]})
    stairs = []
    sl, sn = ndi.label(ndi.binary_closing(near(p, DECO["stair"], 30), iterations=3))
    for i in range(1, sn + 1):
        yy, xx = np.where(sl == i)
        if len(xx) < 800: continue
        a, b = to_m(xx.min(), yy.min()), to_m(xx.max(), yy.max())
        stairs.append({"min": [min(a[0], b[0]), min(a[1], b[1])], "max": [max(a[0], b[0]), max(a[1], b[1])]})
    seen = {}
    for r in rooms:                                        # (two rooms Grok labelled alike get "2", "3")
        seen[r["name"]] = seen.get(r["name"], 0) + 1
        if seen[r["name"]] > 1: r["name"] = "%s (%d)" % (r["name"], seen[r["name"]])
    # tech layer (purple hatching): open void over a taller room below (hangar / launch bay roof) - not floor
    voidm = ndi.binary_fill_holes(ndi.binary_closing(near(p, (224, 216, 232), 22) | near(p, (176, 144, 120), 40) & ndi.binary_dilation(near(p, (224, 216, 232), 22), iterations=3), iterations=4))
    voidm = ndi.binary_opening(voidm, iterations=3)
    allrooms = np.zeros(p.shape[:2], bool)
    for r in rooms: allrooms |= r["_m"]
    doors = [to_m(x, y) for x, y in door_ticks(p, allrooms, ways["pway"] | ways["mway"])]
    deck = {"ship": SID, "deck": dk, "name": CFG.get("deck_names", {}).get(dk, dk.upper()), "floor_z": FLOOR_Z.get(dk),
            "px_per_m": PPM, "outline": clean_contours(deckm, eps_px=1.2, min_area=5000),
            "rooms": [{k: v for k, v in r.items() if k != "_m"} for r in rooms],
            "ways": {"pilot": clean_contours(ways["pway"]), "mech": clean_contours(ways["mway"])},
            "lifts": lifts, "stairs": stairs, "door_marks": doors, "void": clean_contours(voidm, min_area=3000),
            "crop": {"y0": y0, "h": PH, "x0_px": X0, "cy_px": CY}}
    json.dump(deck, open(os.path.join(OUT, "trace_%s.json" % dk), "w"), indent=1)
    report[dk] = {"rooms": len(rooms), "pilot_ways": len(deck["ways"]["pilot"]), "mech_ways": len(deck["ways"]["mech"]),
                  "lifts": [l["name"] for l in lifts], "stairs": len(stairs), "door_marks": len(doors)}
    print(dk, report[dk])
    for r in rooms: print("   %-6s %-24s reads %r at %s" % (r["kind"], r["name"], r["read"], r["at_px"]))
json.dump(report, open(os.path.join(OUT, "trace_report.json"), "w"), indent=1)
# shaft letters: the most-read label per shaft, each letter used once (else the next free letter)
from collections import Counter
names, used = {}, set()
for sh in sorted(SHAFTS, key=lambda k: -len(VOTES.get(k, []))):
    vs = VOTES.get(sh, [])
    if vs.count("CORE") > len(vs) / 2: names[sh] = "Core Lift"; continue
    for letter, _ in Counter([v.lstrip("?") for v in vs if v != "CORE"]).most_common():
        if letter not in used: names[sh] = "Lift " + letter; used.add(letter); break
# (where Grok's label can't be read: sheet.json blender.lift_names {"Lift A": [x, y] metres})
for nm_, (lx, ly) in BCFG.get("lift_names", {}).items():
    for sh, (cx, cy) in SHAFTS.items():
        mx, my = to_m(cx, cy)
        if sh not in names and abs(mx - lx) < 3 and abs(my - ly) < 3 and nm_ not in names.values(): names[sh] = nm_; used.add(nm_[-1])
for sh in SHAFTS:
    if sh not in names:
        letter = next(c for c in "ABCDEFGH" if c not in used); used.add(letter); names[sh] = "Lift " + letter
print("lift shafts:", {names[k]: VOTES.get(k, []) for k in SHAFTS})
for dk in DECKS:
    f = os.path.join(OUT, "trace_%s.json" % dk); d = json.load(open(f))
    for l in d["lifts"]: l["name"] = names[l["name"]]
    json.dump(d, open(f, "w"), indent=1)
