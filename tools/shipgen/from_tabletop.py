#!/usr/bin/env python3
"""from_tabletop.py: a ship for the game, made of the Homelancer Tabletop's own finished rooms (docs/HANDOFF_TABLETOP_ROOMS.md).

The tabletop makes the rooms; the game only uses them. A ship is its room cards laid door to door, one floor at a time, and every card
has one finished 3D piece. This writes the deck the boarding engine plays (assets/holodeck/<id>.json, "board"):
each card is ONE room with its real outline, its doors where the cards join (two squares wide in the middle of an edge), solid boxes for
the furniture and for what lies outside its walls, and places to stand. scripts/card_rooms.gd shows the piece and makes it solid.

  python3 -I tools/shipgen/from_tabletop.py <homelancer-tabletop folder> <set map> <game ship id> <piece folder in assets/ships>
  e.g. ... ../../hova-matrix/homelancer-tabletop ship imperium_capital tabletop_imperium
Needs node (the tabletop's rules place the cards) and shapely. The pieces: tools/shipgen/tabletop_pieces.gd.
"""
import json, os, subprocess, sys, tempfile
from shapely.geometry import box, Polygon
from shapely.affinity import affine_transform
SQ = 4.0            # metres a square: the pilot is 3.8 m, so a door is 5.8 m high and 6.9 m clear, a people room 9.2 m, a mech room 20.8 m
DECK_GAP = 170.0
TALL = 60.0         # solid walls run up this far: shots and guards' eyes are tested well over head height
DOOR_H, BIG_H = 1.45, 3.6      # squares, under the lintel
BIG = {frozenset(('S01', 'S04')): {'S01': 'S01M', 'S04': 'S04M'}}   # the mech stays in the launch lock and the hangar: the door between those two is mech size
WIDE = 2.1
LOW = {'crates': 1.2, 'crate': 1.1, 'table': .8, 'bed': .8, 'bed2': .8, 'sofa': .8, 'chair': .8, 'ammo': .7, 'counter': .8, 'panel': 1.0, 'panel2': 1.0, 'desk': 1.0, 'desk2': 1.0, 'coil': 1.3, 'plant': 1.2, 'way': 0, 'pad': 0, 'hazard': 0, 'liftpad': 0, 'claw': 0}
MECHS = ('S01', 'S04')
TT, NAME, SHIP, FOLDER = sys.argv[1:5]
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
KEYN = {'Y': 1, 'O': 2, 'R': 3, 'P': 4}; OUT = [(0, -1), (1, 0), (0, 1), (-1, 0)]
tmp = tempfile.mkdtemp(); f = os.path.join(tmp, 'ship.js'); subprocess.run(['node', os.path.join(TT, 'tools/walk/ship.js'), NAME, f], check=True, stdout=subprocess.DEVNULL)
R = json.loads(open(f).read().split('window.WALK_SHIP=')[1].rstrip().rstrip(';'))['rooms']; MOD = {m['id']: m for m in json.load(open(os.path.join(TT, 'rooms/modules.json')))['rooms']}
missing = sorted({r['id'].split('#')[0] for r in R if not MOD[r['id'].split('#')[0]].get('model')})
if missing: raise SystemExit('these cards have no finished 3D piece: %s' % missing)
lid = json.loads(json.dumps(dict(floor=[[9.5, 10.5], [14.5, 10.5], [14.5, 15.5], [9.5, 15.5]], furniture=[], doors=[])))   # the lift car's own piece (LIFT)
def turner(r, w, h):        # card squares (x right, y down) after its quarter turns, as the tabletop turns a card
    return {0: lambda x, y: (x, y), 1: lambda x, y: (h - y, x), 2: lambda x, y: (w - x, h - y), 3: lambda x, y: (y, w - x)}[r]
src = lambda r: r['id'].split('#')[0]; by = {r['id']: r for r in R}; nf = max(r['f'] for r in R) + 1; KEYN['P'] = min(4, nf)      # a small ship has as many colors as floors: its last door takes the last of them, and nobody asks for a card that isn't there
def key(r):
    if r['kind'] == 'start': return 'sbay'
    return 'f%d_%s_%s' % (r['f'] + 1, 'r' if not r['t'] else 't', r['name'].lower().replace(' ', '_')) + ('' if '#' not in r['id'] else r['id'].split('#')[1])
rooms, locks, stops, graph, mid_of = {}, [], {}, {}, {}
def rects(P):               # an area made of straight pieces, as few boxes as it takes (half-square grid)
    x0, y0, x1, y1 = [round(v * 2) for v in P.bounds]; g = [[P.contains(box(x / 2 + .02, y / 2 + .02, x / 2 + .48, y / 2 + .48)) for x in range(x0, x1)] for y in range(y0, y1)]; out = []
    for j in range(len(g)):
        for i in range(len(g[0])):
            if not g[j][i]: continue
            w = 1
            while i + w < len(g[0]) and g[j][i + w]: w += 1
            h = 1
            while j + h < len(g) and all(g[j + h][i:i + w]): h += 1
            for b in range(h):
                for a in range(w): g[j + b][i + a] = False
            out.append(((x0 + i) / 2, (y0 + j) / 2, (x0 + i + w) / 2, (y0 + j + h) / 2))
    return out
def add(k, piece, floor, ox, oy, r, tile, outline, furniture, doors, plugs, label, kind, h, guards, **kw):
    """one room. outline and furniture in card squares; doors and plugs [side s, x, y, half width, height, other key or None, lock]"""
    w, hh = (24, 16); t0 = turner(r, w, hh) if not tile else None
    if tile: tt = turner(r, 8, 8); t0 = lambda x, y: tt(x - 8, y - 4)
    at = lambda x, y: tuple(a + b for a, b in zip(t0(x, y), (ox, oy)))
    P = Polygon([at(x, y) for x, y in outline]).buffer(0)
    dim = (8, 8) if tile else (24, 16) if r % 2 == 0 else (16, 24)
    if piece == 'LIFT': lim = P
    else: lim = box(ox + .5, oy + .5, ox + dim[0] - .5, oy + dim[1] - .5)
    P = P.intersection(lim); P = max(getattr(P, 'geoms', [P]), key=lambda g: g.area)
    cd, pl = [], []
    for s, x, y, hw, dh, other, lock in doors + plugs:
        o = OUT[s]; b = box(x - hw, y, x + hw, y + .52) if o[1] < 0 else box(x - hw, y - .52, x + hw, y) if o[1] > 0 else box(x - .52, y - hw, x, y + hw) if o[0] > 0 else box(x, y - hw, x + .52, y + hw)
        row = ['z' if o[0] == 0 else 'x', (y if o[0] == 0 else x) * SQ, ((x if o[0] == 0 else y) - hw) * SQ, ((x if o[0] == 0 else y) + hw) * SQ, dh * SQ, other or '', lock]
        if other: P = P.union(b); cd.append(row)
        else: row[1] -= .5 * SQ * (o[0] + o[1]); pl.append(row)
    P = Polygon(P.exterior).simplify(.01); bx = P.bounds; full = box(ox, oy, ox + dim[0], oy + dim[1]) if piece != 'LIFT' else box(*bx)   # (never past the car's own edge: it would wall up the doorway next to it)
    c = ((bx[0] + bx[2]) / 2, (bx[1] + bx[3]) / 2); hs = ((bx[2] - bx[0]) / 2, (bx[3] - bx[1]) / 2)
    solid = [[round(v * SQ, 2) for v in (a, c2, b, d)] + [TALL] for a, b, c2, d in rects(full.difference(P))]
    F = []
    for q in furniture:
        tall = LOW.get(q['kind'], 2.2)
        if tall <= 0: continue
        fw, fh = q['w'] * .94, q['h'] * .94; cx, cy = q['x'] + q['w'] / 2, q['y'] + q['h'] / 2; tn = q['turn'] % 180
        if 25 < tn < 65 or 115 < tn < 155: fw = fh = min(fw, fh) * 1.25
        a, b = at(cx - fw / 2, cy - fh / 2), at(cx + fw / 2, cy + fh / 2); x0, x1, y0, y1 = min(a[0], b[0]), max(a[0], b[0]), min(a[1], b[1]), max(a[1], b[1])
        F.append(box(x0, y0, x1, y1)); solid.append([round(v * SQ, 2) for v in (x0, x1, y0, y1, tall)])
    clear = P.buffer(-1.0); free = []
    for i in range(int(bx[0]), int(bx[2]) + 1):
        for j in range(int(bx[1]), int(bx[3]) + 1):
            p = box(i + .1, j + .1, i + .9, j + .9)
            if clear.contains(p) and all(g.distance(p) > .45 for g in F) and all(abs(d[1] / SQ - (i + .5 if d[0] == 'x' else j + .5)) > 1.6 or abs((d[2] + d[3]) / 2 / SQ - (j + .5 if d[0] == 'x' else i + .5)) > 1.8 for d in cd): free.append((i + .5, j + .5))
    if not free and tile: free = [((bx[0] + bx[2]) / 2, (bx[1] + bx[3]) / 2)]      # (a hall tile, all doorway: its middle)
    if not free: raise SystemExit('nowhere to stand in ' + k)
    free.sort(key=lambda p: (p[0] - c[0]) ** 2 + (p[1] - c[1]) ** 2); mid_of[k] = c
    rooms[k] = dict(r=[round(v * SQ, 2) for v in (bx[0], bx[2], bx[1], bx[3])], y=[floor * DECK_GAP] * 2, axis='x' if hs[0] >= hs[1] else 'z', h=h * SQ, label=label, guards=guards, hex=False, shape='poly', kind=kind,
        poly=[[round((x - c[0]) / hs[0], 5), round((y - c[1]) / hs[1], 5)] for x, y in list(P.exterior.coords)[:-1]], card=piece, glb='res://assets/ships/%s/%s.res' % (FOLDER, piece), turn=r,
        at=[round((ox + dim[0] / 2) * SQ, 2), round((oy + dim[1] / 2) * SQ, 2)] if piece != 'LIFT' else None, pivot=[12, 8], cdoors=cd, plugs=pl, solid=solid, free=[[round(x * SQ, 1), round(y * SQ, 1)] for x, y in free], **({'pilot': True} if kind == 'pilot' else {}), **kw)
links = {}
for r in R:
    k = key(r); m = MOD[src(r)]; piece = src(r); D, PL = [], []; big = None
    for q in r['doors']:
        if q['to'] and not q['link'] and frozenset((src(r), src(by[q['to']]))) in BIG: big = BIG[frozenset((src(r), src(by[q['to']])))][src(r)]; hw, dh = WIDE, BIG_H
        else: hw, dh = 1, DOOR_H
        lock = KEYN.get(q['lock'] or '', 0)
        if q['link']:
            ends = tuple(sorted([(r['f'], q['x'], q['y'])] + [(s['floor'], s['x'], s['y']) for s in q['stops']])); links.setdefault(ends, q['link']); lk = 'f%d_%s_%d_%d' % (r['f'] + 1, q['link'], q['x'] + 100, q['y'] + 100); stops[(r['f'], q['x'], q['y'])] = lk
            up = lock if q['link'] == 'stairs' and any(s['floor'] > r['f'] for s in q['stops']) else 0     # the color door is on the floor you climb from
            D.append([q['s'], q['x'], q['y'], hw, dh, lk, up]); graph.setdefault(k, []).append((lk, up)); graph.setdefault(lk, []).append((k, 0))
            if up: locks.append(dict(rooms=[k, lk], key=up))
        elif q['start']: PL.append([q['s'], q['x'], q['y'], hw, dh, None, 0])
        else:
            o = key(by[q['to']]); D.append([q['s'], q['x'], q['y'], hw, dh, o, lock]); graph.setdefault(k, []).append((o, lock))
            if lock and k < o: locks.append(dict(rooms=[k, o], key=lock))
    for d, n, e in r['shut']:                                                                              # a doorway nobody uses is shut for good
        t = turner(r['r'], *((8, 8) if r['t'] else (24, 16))); W, H = (8, 8) if r['t'] else (24, 16); px, py = {'N': (W / 2, 0), 'S': (W / 2, H), 'W': (0, H / 2), 'E': (W, H / 2)}[d]; x, y = t(px, py); PL.append([('NESW'.index(d) + r['r']) % 4, x + r['x'], y + r['y'], 1, DOOR_H, None, 0])
    fl = m['floor']; mech = src(r) in MECHS; guard = {'start': 0, 'hall': 0, 'gate': 0, 'room': 2, 'boss': 3}.get(r['kind'], 2)
    add(k, big or piece, r['f'], r['x'], r['y'], r['r'], r['t'], fl, [q for q in m['furniture'] if not r['t'] or 8 <= q['x'] <= 16 and 4 <= q['y'] <= 12], D, PL, 'CORRIDOR' if r['kind'] == 'hall' else r['name'].upper(), 'mech' if mech else 'pilot', m['wall_height'] if src(r) != 'S19' else 4.4, guard, **({'flow_like': True} if r['t'] else {}))
elev = []
for ends, kind in links.items():                                                                           # a lift car behind every way between floors
    ks = []
    for e in ends:
        lk = stops[e]; ks.append(lk); r = next(r for r in R if r['f'] == e[0] and any(q['link'] and (q['x'], q['y']) == e[1:] for q in r['doors'])); q = next(q for q in r['doors'] if q['link'] and (q['x'], q['y']) == e[1:])
        turn = {0: 0, 1: 1, 2: 2, 3: 3}[q['s']]                                                            # the car's own door is on its south side: it backs away from the room
        t = turner(turn, 24, 16); a = t(12, 16); ox, oy = q['x'] - a[0], q['y'] - a[1]; back = OUT[(q['s'] + 2) % 4]
        add(lk, 'LIFT', e[0], ox, oy, turn, 0, lid['floor'], [], [[(q['s'] + 2) % 4, q['x'], q['y'], 1, DOOR_H, key(r), 0]], [], 'STAIRS' if kind == 'stairs' else 'LIFT', 'lift', 2.3, 0); dim = (24, 16) if turn % 2 == 0 else (16, 24); rooms[lk]['at'] = [round((ox + dim[0] / 2) * SQ, 2), round((oy + dim[1] / 2) * SQ, 2)]; rooms[lk]['pilot'] = True
        for d in rooms[key(r)]['cdoors']:
            if d[5] == lk and d[6]: rooms[lk]['cdoors'][0][6] = d[6]
    fs = [e[0] for e in ends]; elev.append(dict(rooms=ks, label='STAIRS %d-%d' % (min(fs) + 1, max(fs) + 1) if kind == 'stairs' else 'LIFT', need={k2: min(e[0], 4) for k2, e in zip(ks, ends) if e[0] > 0}))
n = 0
for e in elev:
    if e['label'] == 'LIFT': e['label'] = 'LIFT ' + 'ABCD'[n]; n += 1
# ---- checks: every door is on both sides, no two rooms overlap, everything is reached with the cards in order
bad = []
for k, r in rooms.items():
    for d in r['cdoors']:
        o = [q for q in rooms[d[5]]['cdoors'] if q[5] == k]
        if not o or o[0][:5] != d[:5]: bad.append('door %s %s' % (k, d))
ks = list(rooms)
for i, a in enumerate(ks):
    for b in ks[i + 1:]:
        A, B = rooms[a], rooms[b]
        if A['y'] == B['y']:   # nothing solid of one room may stand in another, or in a doorway between them
            Bp = Polygon([((B['r'][0] + B['r'][1]) / 2 + x * (B['r'][1] - B['r'][0]) / 2, (B['r'][2] + B['r'][3]) / 2 + z * (B['r'][3] - B['r'][2]) / 2) for x, z in B['poly']]).buffer(-.05)
            for q in A['solid']:
                if q[4] >= TALL and box(q[0], q[2], q[1], q[3]).intersects(Bp): bad.append('%s stands in %s' % (a, b)); break
        if A['y'] == B['y'] and min(A['r'][1], B['r'][1]) - max(A['r'][0], B['r'][0]) > .05 and min(A['r'][3], B['r'][3]) - max(A['r'][2], B['r'][2]) > .05: bad.append('overlap %s %s' % (a, b))
level = {}
for c in range(5):
    seen, Q = {'sbay'}, ['sbay']
    for k in Q:
        nx = [o for o, l in graph.get(k, []) if l <= c]
        for e in elev:
            if k in e['rooms']: nx += [o for o in e['rooms'] if e['need'].get(o, 0) <= c]
        for o in nx:
            if o not in seen: seen.add(o); Q.append(o)
    for k in seen: level.setdefault(k, c)
bad += ['never reached: ' + k for k in rooms if k not in level]
flr = lambda k: rooms[k]['y'][0]
def spot(k): return [rooms[k]['free'][0][0], flr(k), rooms[k]['free'][0][1]]
cards = []
for c in range(1, min(4, nf) + 1):                                                                         # the board game's rule: the card for the next floor is with this floor's guard
    g = [key(r) for r in R if r['f'] == c - 1 and key(r) != 'sbay' and MOD[src(r)]['category'] == 'room' and not r['t'] and level.get(key(r), 9) < c]
    if not g: bad.append('no room for card %d' % c); continue
    cards.append(dict(room=g[0], key=c, at=spot(g[0])))
T = {}
for r in R:
    n2 = {'rescue': 'rescue', 'destroy': 'sabotage', 'capture': 'capture'}.get(r['kind'])
    if n2: k = key(r); m2 = mid_of[k]; T[n2] = dict(room=k, at=[round(m2[0] * SQ, 1), flr(k), round(m2[1] * SQ, 1)] if n2 == 'sabotage' else spot(k), key=level.get(k, 4))
bad += ['no target ' + q for q in ('sabotage', 'capture', 'rescue') if q not in T]
if bad: raise SystemExit('PROBLEMS (%d): %s' % (len(bad), bad[:12]))
real = {k for k, r in rooms.items() if r['kind'] != 'lift' and not r.get('flow_like')}; xs = [r['r'] for r in rooms.values()]
sb = rooms['sbay']; sr = next(r for r in R if r['kind'] == 'start'); t = turner(sr['r'], 24, 16)(4.5, 8); start = [round((t[0] + sr['x']) * SQ, 1), 0.0, round((t[1] + sr['y']) * SQ, 1)]
names = sorted([[f * DECK_GAP, 'FLOOR %d' % (f + 1)] for f in range(nf)], reverse=True)
board = dict(scale=1.0, ax=0.0, cy=0.0, src_w=max(r[1] for r in xs) - min(r[0] for r in xs), src_h=max(r[3] for r in xs) - min(r[2] for r in xs), rooms=rooms, start=start, exit_x=1e6, entry_x=-1e6, core=T['sabotage']['at'], boss=T['sabotage']['at'], seal=['none'] * 2, escape=['none'] * 2, route_in=[], route_out=[],
    info=dict(kind='fleet', look=NAME.split('/')[1].split('-')[0] if '/' in NAME else 'imperium', **({'facility': True} if NAME.startswith('facility/') else {}), blocked=[], setmap=NAME, station=True, cards=FOLDER, door_open_at=20.0, stream_steps=1, deck_names=names),
    fleet=dict(locks=locks, cards=cards, targets=T, entry='sbay', levels={k: v for k, v in level.items() if k in real}, exit=dict(room='sbay', at=start), elev=elev, decks={'floor%d' % (f + 1): f * DECK_GAP for f in range(nf)}))
live = os.path.join(ROOT, 'assets/holodeck', SHIP + '.json'); doc = json.load(open(live)) if os.path.exists(live) else {}; doc.pop('board', None); doc.setdefault('objectives', {})
for q, v in T.items(): doc['objectives'][q] = dict(deck='main', room=rooms[v['room']]['label'], at=[0, 0], need=v['key'])
doc.update(source='tools/shipgen/from_tabletop.py', method='the Homelancer Tabletop\'s own finished rooms, set map "%s", one square = %g m' % (NAME, SQ), board=board); json.dump(doc, open(live, 'w'), separators=(',', ':'))
print('wrote', live, os.path.getsize(live) // 1024, 'KB;', len(R), 'cards,', len(elev), 'ways between floors; pieces:', ','.join(sorted({r['card'] for r in rooms.values()})))
print('  targets', {q: (v['room'], v['key']) for q, v in T.items()}, '\n  cards', [(c['key'], c['room']) for c in cards], '\n  locks', [(l['rooms'], l['key']) for l in locks], '\n  lifts', [(e['label'], e['need']) for e in elev])
