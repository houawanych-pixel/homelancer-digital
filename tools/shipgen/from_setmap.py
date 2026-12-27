#!/usr/bin/env python3
"""from_setmap.py: build a ship, station or facility for the game from the Homelancer board game's set map
(owner, Dec 27 2026: "look at the Homelancer tabletop ... look at the way the stages are made ... they got a pretty
good blueprint for you"; "you got these long walkways, that's dumb"; "not too tight, I don't want them shoulder to
shoulder against the walls").

The board game lays a floor as a handful of room cards (24 x 16 squares) joined door to door, with small hall tiles
between them (T, cross, straight: 8 x 8 squares). tools/shipgen/tabletop/setmaps.json is that data, exported from the
tabletop's rooms/maps.js with its own rules (card places, quarter turns, door points, stairs and lifts per floor).

Here one square is SQ metres. A card becomes ONE clean room (its outline has cut corners: single angled panels, never
stair steps) with a short doorway stub out to the card's edge on each side that is really joined to a neighbour;
a door nobody joins is a plain wall. A hall tile is a small junction with an arm per door. Mech cards and hall tiles are
mech size; the other rooms are people size (people door, people-height stub). Stairs and lifts are lift stops placed
just outside the doorway the board game gave them; a ride loads the next floor.

  python3 -I tools/shipgen/from_setmap.py <set map name> <game deck id> [up|down]
  e.g. python3 -I tools/shipgen/from_setmap.py ship imperium_capital up
"""
import json, os, sys
from collections import deque
SQ = 12.0
DECK_GAP = 170.0
DOOR_D = 8.0
MECH_W, MECH_HALL_H, MECH_ROOM_H = 40.0, 64.0, 90.0   # (owner: "not too tight, I don't want them shoulder to shoulder against the walls")
PEOPLE_W, PEOPLE_HALL_H, PEOPLE_DOOR, PEOPLE_DOOR_H, PEOPLE_ROOM_H = 16.0, 12.0, 10.0, 12.0, 14.0   # (the door is as high as its way: a lower lintel put the chase camera inside the wall)
PEOPLE_SIZE = {'boss': (132, 76), 'capture': (132, 76), 'rescue': (96, 60), 'destroy': (132, 76), 'room': (84, 52), 'loot': (72, 48), 'safe': (72, 48)}
LIFT = 48.0
KEYN = {'Y': 1, 'O': 2, 'R': 3, 'P': 4}
OUT = [(0, -1), (1, 0), (0, 1), (-1, 0)]   # door side: 0 north (-z), 1 east, 2 south, 3 west
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
MAPS = json.load(open(os.path.join(ROOT, 'tools', 'shipgen', 'tabletop', 'setmaps.json')))

def turn_rect(r, rot):   # a rectangle in the card's own squares (24 x 16), after quarter turns clockwise, as the tabletop turns a card
    def t(x, y):
        return (x, y) if rot == 0 else (16 - y, x) if rot == 1 else (24 - x, 16 - y) if rot == 2 else (y, 24 - x)
    a, b = t(r[0], r[2]), t(r[1], r[3])
    return [min(a[0], b[0]), max(a[0], b[0]), min(a[1], b[1]), max(a[1], b[1])]

def body_of(cells):   # the room itself on the card: the block of floor, without the doorway stubs
    H, W = len(cells), len(cells[0])
    rows = [j for j in range(H) if sum(1 for ch in cells[j] if ch != ' ') >= 8]
    cols = [i for i in range(W) if sum(1 for j in range(H) if cells[j][i] != ' ') >= 6]
    x0, x1, y0, y1 = min(cols), max(cols) + 1, min(rows), max(rows) + 1
    # how far the corners are cut, in squares (the first and last body rows start in from the side)
    cut = min(next((i for i in range(x0, x1) if cells[y0][i] != ' '), x0) - x0, next((i for i in range(x0, x1) if cells[y1 - 1][i] != ' '), x0) - x0)
    return [x0, x1, y0, y1], max(0, cut)

def build(name, ship, direction):
    M = MAPS[name]
    cards = M['cards']
    rooms, graph, lock, conn_of, deck_of, label_of = {}, {}, {}, {}, {}, {}
    nfloors = max(c['floor'] for c in cards) + 1
    sign = 1.0 if direction == 'up' else -1.0
    def Y(f): return sign * f * DECK_GAP
    def R4(v): return [round(x, 2) for x in v]
    def put(k, r, f, h, label, kind, **kw):
        d = {'r': R4(r), 'y': [Y(f), Y(f)], 'axis': 'x' if r[1] - r[0] >= r[3] - r[2] else 'z', 'h': h, 'label': label, 'guards': 0, 'hex': False, 'shape': 'rect', 'kind': kind}
        if kind == 'pilot': d['pilot'] = True
        d.update(kw); rooms[k] = d; deck_of[k] = f
    links = M['links']
    ends = {}   # (floor, x, y) -> link index, stop index
    for li, L in enumerate(links):
        for si, e in enumerate(L[1:]): ends[(e[0], e[1], e[2])] = (li, si)
    # every door point on each floor: who stands at it
    at = {}
    for ci, c in enumerate(cards):
        for d in c['doors']: at.setdefault((c['floor'], d['x'], d['y']), []).append((ci, d))
    key_of, rect_of, mech_of = {}, {}, {}
    count = {}
    for ci, c in enumerate(cards):
        f = c['floor']; pre = 'f%d_' % (f + 1)
        ox, oz = c['x'] * SQ, c['y'] * SQ
        cw, cd = c['w'] * SQ, c['h'] * SQ
        if c['tile']:
            key_of[ci] = '%st%d' % (pre, ci); mech_of[ci] = True
            cx, cz = ox + cw / 2, oz + cd / 2
            rect_of[ci] = [cx - MECH_W / 2, cx + MECH_W / 2, cz - MECH_W / 2, cz + MECH_W / 2]
            continue
        slug = c['name'].lower().replace(' ', '_')
        n = count.get((f, slug), 0); count[(f, slug)] = n + 1
        k = 'sbay' if c['kind'] == 'start' else '%sr_%s%s' % (pre, slug, '' if n == 0 else str(n + 1))
        key_of[ci] = k; mech_of[ci] = bool(c['mech']); label_of[k] = c['name'].upper()
        if c['mech']:
            b, cut = body_of(c['cells'])
            tr = turn_rect(b, c['r'])
            r = [ox + tr[0] * SQ, ox + tr[1] * SQ, oz + tr[2] * SQ, oz + tr[3] * SQ]
            q = max(cut, 2) * SQ
            h, kind = MECH_ROOM_H, 'mech'
        else:
            pw, pd = PEOPLE_SIZE.get(c['kind'], PEOPLE_SIZE['room'])
            if c['r'] % 2: pw, pd = pd, pw
            cx, cz = ox + cw / 2, oz + cd / 2
            r = [cx - pw / 2, cx + pw / 2, cz - pd / 2, cz + pd / 2]
            q = 14.0; h, kind = (16.0 if c['kind'] in ('boss', 'capture') else PEOPLE_ROOM_H), 'pilot'
        rect_of[ci] = r
        hw, hd = (r[1] - r[0]) / 2, (r[3] - r[2]) / 2
        clear = (MECH_W if c['mech'] else PEOPLE_DOOR) / 2 + 5
        q = min(q, hw - clear, hd - clear)
        poly = None
        if q > 3:
            P = []
            for sx, sz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
                cc = [(hw, hd - q), (hw - q, hd)]
                cc = [(x * sx, z * sz) for x, z in cc]
                if sx * sz < 0: cc.reverse()
                P += cc
            poly = [[round(x / hw, 4), round(z / hd, 4)] for x, z in P]
        put(k, r, f, h, c['name'].upper(), kind, guards=(2 if c['mech'] else 1) if c['kind'] != 'start' else 0, **({'poly': poly, 'shape': 'poly'} if poly else {}))
    # ---- hall tiles: a small junction and an arm for every door that is really used
    def used(f, d):
        return len(at.get((f, d['x'], d['y']), [])) == 2 or (f, d['x'], d['y']) in ends
    stops = {}   # link index -> {stop index: room key}
    piece_n = [0]
    def pk(pre, tag): piece_n[0] += 1; return '%s%s%d' % (pre, tag, piece_n[0])
    for ci, c in enumerate(cards):
        f = c['floor']; pre = 'f%d_' % (f + 1)
        k = key_of[ci]; r = rect_of[ci]
        if c['tile']: put(k, r, f, MECH_HALL_H, 'CORRIDOR', 'mech', flow=True)
        for d in c['doors']:
            if not used(f, d): continue
            px, pz = d['x'] * SQ, d['y'] * SQ
            o = OUT[d['s']]
            other = [x for x in at[(f, d['x'], d['y'])] if x[0] != ci]
            people = not mech_of[ci] or (other and not mech_of[other[0][0]])
            w = PEOPLE_W if people else MECH_W
            hh = PEOPLE_HALL_H if people else MECH_HALL_H
            kind = 'pilot' if people else 'mech'
            # from the room's (or junction's) wall out to the card edge, along the door's line
            wall = r[2] if d['s'] == 0 else r[1] if d['s'] == 1 else r[3] if d['s'] == 2 else r[0]
            edge = pz if o[0] == 0 else px
            line = px if o[0] == 0 else pz
            def span(a, b, wd):
                lo, hi = min(a, b), max(a, b)
                return [line - wd / 2, line + wd / 2, lo, hi] if o[0] == 0 else [lo, hi, line - wd / 2, line + wd / 2]
            sgn = o[1] if o[0] == 0 else o[0]
            a = wall
            if not c['tile']:   # a real door in the room's wall
                dw = PEOPLE_DOOR if people else MECH_W
                b = edge if abs(edge - wall) < DOOR_D + 3 else wall + sgn * DOOR_D
                ck = pk(pre, 'd')
                put(ck, span(a, b, dw), f, PEOPLE_DOOR_H if people else MECH_HALL_H, 'PILOT DOOR' if people else 'DOOR', kind, conn=True, door_to=k)
                conn_of.setdefault(k, []).append(ck)
                if c['doors'] and d['key'] in KEYN: lock[k] = max(lock.get(k, 0), KEYN[d['key']])
                a = b
            if abs(edge - a) > 0.5: put(pk(pre, 'h'), span(a, edge, w), f, hh, 'PILOT WAY' if people else 'CORRIDOR', kind, flow=True)
            if other:
                ko = key_of[other[0][0]]
                if ko not in graph.get(k, []): graph.setdefault(k, []).append(ko); graph.setdefault(ko, []).append(k)
            if (f, d['x'], d['y']) in ends:   # the stairs or lift stop stands just outside this doorway
                li, si = ends[(f, d['x'], d['y'])]
                lk = '%s%s%d' % (pre, 'stairs' if links[li][0] == 'stairs' else 'lift', li + 1)
                half = LIFT / 2
                lr = [px - half, px + half, pz - LIFT, pz] if d['s'] == 0 else [px, px + LIFT, pz - half, pz + half] if d['s'] == 1 else [px - half, px + half, pz, pz + LIFT] if d['s'] == 2 else [px - LIFT, px, pz - half, pz + half]
                put(lk, lr, f, MECH_HALL_H, ('STAIRS' if links[li][0] == 'stairs' else 'LIFT %s' % 'ABCD'[sum(1 for q in links[:li] if q[0] == 'lift')]), 'lift')
                label_of[lk] = rooms[lk]['label']
                stops.setdefault(li, {})[si] = lk
                graph.setdefault(k, []).append(lk); graph.setdefault(lk, []).append(k)
    # ---- stairs and lifts
    elev = []
    for li, L in enumerate(links):
        st = stops.get(li, {})
        if len(st) < 2: raise SystemExit('link %d lost a stop: %s' % (li, st))
        ks = [st[i] for i in sorted(st)]
        need = {}
        for k in ks:
            f = deck_of[k]
            if L[0] == 'stairs':
                if f == max(deck_of[x] for x in ks): need[k] = min(f, 4)   # the colour door: the card of the floor you climb to
            elif f > 0: need[k] = min(f, 4)
        elev.append({'rooms': ks if direction == 'up' else list(reversed(ks)), 'label': rooms[ks[0]]['label'] if L[0] == 'lift' else 'STAIRS %d-%d' % (deck_of[ks[0]] + 1, deck_of[ks[-1]] + 1), 'need': need})
    # ---- what you can reach with the cards up to n
    def reach(n):
        seen = {'sbay'}; Q = deque(['sbay'])
        while Q:
            k = Q.popleft()
            nxt = list(graph.get(k, []))
            for e in elev:
                if k in e['rooms']: nxt += [o for o in e['rooms'] if e['need'].get(o, 0) <= n]
            for b in nxt:
                if b not in seen and lock.get(b, 0) <= n: seen.add(b); Q.append(b)
        return seen
    level = {}
    maxkey = 4
    for n in range(maxkey + 1):
        for k in reach(n): level.setdefault(k, n)
    named = [key_of[ci] for ci, c in enumerate(cards)] + [k for k in rooms if rooms[k]['kind'] == 'lift']
    problems = ['unreachable ' + k for k in named if k not in level]
    # the card for floor n+1 is with the guard on floor n (the board game's rule)
    card_rooms = {}
    for f in range(nfloors - 1):
        if f + 1 > maxkey: break
        g = [key_of[ci] for ci, c in enumerate(cards) if c['floor'] == f and c['guard'] and not c['tile'] and level.get(key_of[ci], 9) <= f]
        if not g: g = [key_of[ci] for ci, c in enumerate(cards) if c['floor'] == f and not c['tile'] and c['kind'] == 'room' and level.get(key_of[ci], 9) <= f]
        if not g: problems.append('no room for card %d on floor %d' % (f + 1, f + 1)); continue
        card_rooms[f + 1] = sorted(g)[-1]
    kinds = {'rescue': 'rescue', 'destroy': 'sabotage', 'capture': 'capture'}
    targets = {}
    for ci, c in enumerate(cards):
        if c['kind'] in kinds: targets[kinds[c['kind']]] = key_of[ci]
    for k in ('sabotage', 'capture', 'rescue'):
        if k not in targets: problems.append('no target ' + k)
        elif level.get(targets[k], 9) > maxkey: problems.append('target out of reach ' + k)
    keys = list(rooms)
    for a in range(len(keys)):
        A = rooms[keys[a]]; ra = A['r']
        for b in range(a + 1, len(keys)):
            B = rooms[keys[b]]; rb = B['r']
            if A['y'][0] != B['y'][0]: continue
            ox, oz = min(ra[1], rb[1]) - max(ra[0], rb[0]), min(ra[3], rb[3]) - max(ra[2], rb[2])
            if ox > 0.05 and oz > 0.05: problems.append('overlap %s %s' % (keys[a], keys[b]))
            elif ox > -0.05 and oz > -0.05 and max(ox, oz) > 0.05:
                if not (A.get('conn') or B.get('conn') or A.get('flow') or B.get('flow')): problems.append('touch %s %s' % (keys[a], keys[b]))
    if problems: raise SystemExit('PROBLEMS (%d): %s' % (len(problems), problems[:10]))
    for k in rooms: level.setdefault(k, level.get(rooms[k].get('door_to', ''), 0))
    def mid(k): r = rooms[k]['r']; return [round((r[0] + r[1]) / 2, 1), rooms[k]['y'][0], round((r[2] + r[3]) / 2, 1)]
    xs = [v['r'] for v in rooms.values()]
    sab = targets['sabotage']
    names = [[Y(f), 'FLOOR %d' % (f + 1)] for f in range(nfloors)]
    names.sort(key=lambda a: -a[0])
    board = {'scale': 1.0, 'ax': 0.0, 'cy': 0.0, 'src_w': max(r[1] for r in xs) - min(r[0] for r in xs), 'src_h': max(r[3] for r in xs) - min(r[2] for r in xs), 'rooms': rooms,
             'start': mid('sbay'), 'exit_x': 1000000.0, 'entry_x': -1000000.0, 'core': mid(sab), 'boss': mid(sab),
             'seal': ['none', 'none'], 'escape': ['none', 'none'], 'route_in': [], 'route_out': [],
             'info': {'kind': 'fleet', 'blocked': [], 'kit3': True, 'setmap': name, 'station': True, 'deck_names': names},
             'fleet': {'locks': [{'rooms': [c, k], 'key': lv} for k, lv in sorted(lock.items()) for c in conn_of.get(k, [])],
                       'cards': [{'room': card_rooms[n], 'key': n, 'at': mid(card_rooms[n])} for n in sorted(card_rooms)],
                       'targets': {k: {'room': t, 'at': mid(t), 'key': lock.get(t, 0)} for k, t in targets.items()},
                       'entry': 'sbay', 'levels': level, 'exit': {'room': 'sbay', 'at': mid('sbay')},
                       'elev': elev, 'decks': {'floor%d' % (f + 1): Y(f) for f in range(nfloors)}}}
    live = os.path.join(ROOT, 'assets', 'holodeck', ship + '.json')
    doc = json.load(open(live)) if os.path.exists(live) else {}
    doc.pop('board', None); doc.pop('seed', None)
    doc.setdefault('objectives', {})
    for k, t in targets.items(): doc['objectives'].setdefault(k, {'deck': 'main', 'room': rooms[t]['label'], 'at': [0, 0], 'need': lock.get(t, 0)})
    doc.update({'source': 'tools/shipgen/from_setmap.py', 'method': 'the Homelancer board game set map "%s", one square = %d m' % (name, SQ), 'board': board})
    json.dump(doc, open(live, 'w'))
    print('wrote', live, os.path.getsize(live) // 1024, 'KB;', len(rooms), 'pieces;', nfloors, 'floors')
    for f in range(nfloors):
        L = [v for k, v in rooms.items() if deck_of[k] == f]
        print('  floor %d: rooms %2d  pieces %3d  %s' % (f + 1, sum(1 for v in L if not v.get('flow') and not v.get('conn')), len(L), ', '.join(sorted(set(v['label'] for v in L if not v.get('flow') and not v.get('conn'))))))
    print('  cards', card_rooms, '\n  targets', targets, '\n  locks', lock, '\n  ways between floors', [(e['label'], e['need']) for e in elev])

if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else 'up')
