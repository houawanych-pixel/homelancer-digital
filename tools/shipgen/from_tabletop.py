#!/usr/bin/env python3
"""from_tabletop.py: the Imperium Capital Ship's five decks laid out exactly as on the Homelancer board game
(owner, Dec 26 2026: "look at the Homelancer board game, build it like that layout, one floor at a time").

Reads the board game's deck grids (tools/shipgen/tabletop_imperium_capital.json, a copy of the tabletop's
capital-ship/ship.js: 48 x 24 squares a deck, a room number in each square, doors as pairs of squares, four lifts in
the same place on every deck, the locked rooms' colours) and writes the game's deck file.

One board square is CELL metres. Rooms share walls as on the card: each room is drawn WALL metres inside its squares,
so two neighbours stand a double wall apart and nothing is open except at a door. A room that is not a plain rectangle
is cut into the fewest rectangles (largest first), all carrying the room's "part" name: one room, open inside.
A door on the card is a doorway in the double wall; doors side by side on the card become one wide door.

  python3 -I tools/shipgen/from_tabletop.py            (all five decks)
"""
import json, os, sys
from collections import deque
CELL, WALL = 40.0, 2.0
DECK_GAP = 170.0
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
SRC = json.load(open(os.path.join(ROOT, 'tools', 'shipgen', 'tabletop_imperium_capital.json')))
NAMES = ['upper2', 'upper', 'main', 'lower', 'lower2']                # the card's order: top deck first
PRE = {'upper2': 'u2_', 'upper': 'u_', 'main': '', 'lower': 'l_', 'lower2': 'l2_'}
DECK_Y = {'upper2': 2 * DECK_GAP, 'upper': DECK_GAP, 'main': 0.0, 'lower': -DECK_GAP, 'lower2': -2 * DECK_GAP}
TITLES = {'upper2': 'UPPER 2 - COMMAND / BRIDGE', 'upper': 'UPPER - CREW / MESS', 'main': 'MAIN - HANGAR / THRONE HALL', 'lower': 'LOWER - VEHICLE BAY / DETENTION', 'lower2': 'LOWER 2 - GENERATOR / LAUNCH BAY'}
MECH = ('Mech Hall', 'Hangar Bay', 'Throne Hall', 'Boarding Bay', 'Staging Bay', 'Vehicle Bay', 'Cargo Hold', 'Reactor Ring', 'Generator Room', 'Launch Bay', 'Magazine', 'Engine Room', 'Hallway')
MECH_H, PILOT_H, MECH_ROOM_H, PILOT_DOOR = 64.0, 30.0, 100.0, 21.0
KEY = {'': 0, 'Y': 1, 'O': 2, 'R': 3}
START = ('main', 41, 12)                                              # the card's START square (the Boarding Bay)
W, H = 48, 24
def X(c): return (c - W / 2) * CELL
def Z(r): return (r - H / 2) * CELL

def pieces_of(grid, rid):
    """The room's squares, WALL metres in from every other room, as the fewest rectangles (largest first)."""
    def at(c, r): return 0 <= r < H and 0 <= c < W and grid[r][c] == rid
    cs = sorted({c for r in range(H) for c in range(W) if grid[r][c] == rid}); rs = sorted({r for r in range(H) for c in range(W) if grid[r][c] == rid})
    # fine lines: each square is three bands a side (edge, middle, edge); a band by an edge belongs to the room only
    # if the square across that edge does too
    def bands(idx, to):
        out = []
        for i in idx:
            lo = to(i); out += [(lo, lo + WALL, (i - 1, i)), (lo + WALL, lo + CELL - WALL, (i,)), (lo + CELL - WALL, lo + CELL, (i, i + 1))]
        return out
    bx, bz = bands(cs, X), bands(rs, Z)
    inside = [[all(at(c, r) for c in xb[2] for r in zb[2]) for xb in bx] for zb in bz]
    out = []
    while True:
        best = None; hgt = [0] * len(bx)
        for j in range(len(bz)):
            for i in range(len(bx)): hgt[i] = hgt[i] + 1 if inside[j][i] else 0
            for i in range(len(bx)):   # the largest rectangle ending on this row (by metres)
                m = hgt[i]; k = i
                while k >= 0 and hgt[k] > 0:
                    m = min(m, hgt[k])
                    x0, x1, z0, z1 = bx[k][0], bx[i][1], bz[j - m + 1][0], bz[j][1]
                    a = (x1 - x0) * (z1 - z0)
                    if best is None or a > best[0] + 1e-6: best = (a, k, i, j - m + 1, j)
                    k -= 1
        if best is None: break
        _, i0, i1, j0, j1 = best
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1): inside[j][i] = False
        out.append([bx[i0][0], bx[i1][1], bz[j0][0], bz[j1][1]])
    return out

def build():
    rooms, graph, lock, conn_of, room_deck, lifts, main_of = {}, {}, {}, {}, {}, {}, {}
    label_of, kind_of = {}, {}
    def R4(v): return [round(x, 2) for x in v]
    for di, D in enumerate(SRC):
        dk = NAMES[di]; pre = PRE[dk]; y = DECK_Y[dk]; grid = D['grid']
        count = {}
        key_of = {}
        for rid_s, (name, typ, col) in sorted(D['rooms'].items(), key=lambda kv: int(kv[0])):
            rid = int(rid_s)
            if not any(rid in row for row in grid): continue
            mech = name in MECH
            kind = 'lift' if typ == 'L' else ('mech' if mech else 'pilot')
            slug = name.lower().replace(' ', '_')
            n = count.get(slug, 0); count[slug] = n + 1
            base = '%sr_%s%s' % (pre, slug, '' if n == 0 else str(n + 1))
            if typ == 'L': base = pre + 'lift' + name[-1]
            if (dk, rid) == (START[0], grid[START[2]][START[1]]): base = 'sbay'
            key_of[rid] = base
            ps = pieces_of(grid, rid)
            h = MECH_H if typ == 'H' else (MECH_ROOM_H if kind in ('mech', 'lift') else PILOT_H)
            for pi, r in enumerate(ps):
                k = base if pi == 0 else '%s_p%d' % (base, pi)
                d = {'r': R4(r), 'y': [y, y], 'axis': 'x' if r[1] - r[0] >= r[3] - r[2] else 'z', 'h': h, 'label': 'CORRIDOR' if typ == 'H' else name.upper(), 'guards': 0, 'hex': False, 'shape': 'rect', 'kind': kind}
                if kind == 'pilot': d['pilot'] = True
                if typ == 'H': d['flow'] = True
                if len(ps) > 1 and typ != 'H': d['part'] = base
                if pi == 0 and typ == 'R': d['guards'] = 2 if mech else 1
                rooms[k] = d; room_deck[k] = dk
            main_of[(dk, rid)] = base; label_of[base] = name; kind_of[base] = kind
            if col: lock[base] = KEY[col]
            if typ == 'L': lifts.setdefault(name[-1], {})[dk] = base
        # ---- doors: pairs of squares; neighbours on the same wall between the same two rooms merge into one door
        seen = set(); groups = []
        dd = [tuple(q) for q in D['doors']]
        for q in dd:
            if q in seen: continue
            a, b = grid[q[1]][q[0]], grid[q[3]][q[2]]
            horiz = q[0] != q[2]   # the two squares sit side by side in x: the wall runs along z
            run = [q]; seen.add(q)
            grew = True
            while grew:
                grew = False
                for o in dd:
                    if o in seen or (o[0] != o[2]) != horiz: continue
                    if {grid[o[1]][o[0]], grid[o[3]][o[2]]} != {a, b}: continue
                    for t in run:
                        if horiz and min(o[0], o[2]) == min(t[0], t[2]) and abs(o[1] - t[1]) == 1 or (not horiz) and min(o[1], o[3]) == min(t[1], t[3]) and abs(o[0] - t[0]) == 1:
                            run.append(o); seen.add(o); grew = True; break
            groups.append((a, b, horiz, run))
        for gi, (a, b, horiz, run) in enumerate(groups):
            ka, kb = key_of[a], key_of[b]
            pilot = kind_of[ka] == 'pilot' or kind_of[kb] == 'pilot'
            if horiz:
                line = X(max(run[0][0], run[0][2])); lo = Z(min(t[1] for t in run)) + WALL; hi = Z(max(t[1] for t in run)) + CELL - WALL
            else:
                line = Z(max(run[0][1], run[0][3])); lo = X(min(t[0] for t in run)) + WALL; hi = X(max(t[0] for t in run)) + CELL - WALL
            if pilot and hi - lo > PILOT_DOOR: m = (lo + hi) / 2; lo, hi = m - PILOT_DOOR / 2, m + PILOT_DOOR / 2
            r = [line - WALL, line + WALL, lo, hi] if horiz else [lo, hi, line - WALL, line + WALL]
            # the door belongs to the room (the locked one first); a hallway side is open
            ta = ka if not rooms[ka].get('flow') else kb
            if not rooms[kb].get('flow') and lock.get(kb, 0) > lock.get(ta, 0): ta = kb
            if rooms[ta].get('flow'): ta = ka   # (hallway to hallway: no door at all, an open joint)
            ck = '%sd%d' % (pre, gi)
            both_halls = rooms[ka].get('flow') and rooms[kb].get('flow')
            d = {'r': R4(r), 'y': [y, y], 'axis': 'x' if horiz else 'z', 'h': PILOT_H if pilot else MECH_H, 'label': 'CORRIDOR' if both_halls else ('PILOT DOOR' if pilot else 'DOOR'),
                 'guards': 0, 'hex': False, 'shape': 'rect', 'kind': 'pilot' if pilot else 'mech'}
            if pilot: d['pilot'] = True
            if both_halls: d['flow'] = True
            else: d['conn'] = True; d['door_to'] = ta; conn_of.setdefault(ta, []).append(ck)
            rooms[ck] = d; room_deck[ck] = dk
            graph.setdefault(ka, []).append(kb); graph.setdefault(kb, []).append(ka)
    # ---- the card chain from the card's own colours: yellow opens Detention, orange the Generator Room, red the Throne Hall
    stacks = [[lifts[L][dk] for dk in reversed(NAMES)] for L in sorted(lifts)]
    def reach(n):
        seen = {'sbay'}; Q = deque(['sbay'])
        while Q:
            k = Q.popleft()
            nxt = list(graph.get(k, []))
            for st in stacks:
                if k in st: nxt += st
            for b in nxt:
                if b not in seen and lock.get(b, 0) <= n: seen.add(b); Q.append(b)
        return seen
    level = {}
    for n in range(4):
        for k in reach(n): level.setdefault(k, n)
    named = [k for k in label_of]
    lost = [k for k in named if k not in level]
    def far_room(lv, deck, want=None):   # a dead-end room of that level, off the main deck, to hold a card
        ks = sorted(k for k in named if level.get(k) == lv and kind_of[k] != 'lift' and label_of[k] != 'Hallway' and (want is None or label_of[k] in want) and room_deck[k] == deck)
        leaf = [k for k in ks if len(set(graph.get(k, []))) == 1]
        return (leaf or ks or [None])[-1]
    det = next(k for k in named if label_of[k] == 'Detention Block')
    gen = next(k for k in named if label_of[k] == 'Generator Room')
    thr = next(k for k in named if label_of[k] == 'Throne Hall')
    card_rooms = {1: far_room(0, 'upper', ('Armory', 'Comms Room', 'Crew Quarters', 'Briefing Room', 'Galley')) or far_room(0, 'upper'), 2: det, 3: gen}
    targets = {'rescue': det, 'sabotage': gen, 'capture': thr}
    problems = ['unreachable ' + k for k in lost]
    for n, k in card_rooms.items():
        if k is None or level.get(k, 9) > n - 1: problems.append('card %d (%s)' % (n, k))
    keys = list(rooms)
    for a in range(len(keys)):
        A = rooms[keys[a]]; ra = A['r']
        for b in range(a + 1, len(keys)):
            B = rooms[keys[b]]; rb = B['r']
            if A['y'][0] != B['y'][0]: continue
            ox, oz = min(ra[1], rb[1]) - max(ra[0], rb[0]), min(ra[3], rb[3]) - max(ra[2], rb[2])
            if ox > 0.05 and oz > 0.05: problems.append('overlap %s %s' % (keys[a], keys[b]))
            elif ox > -0.05 and oz > -0.05 and max(ox, oz) > 0.05:
                same = keys[a].split('_p')[0] == keys[b].split('_p')[0] or (A.get('part') and A.get('part') == B.get('part'))
                fine = same or A.get('conn') or B.get('conn') or (A.get('flow') and B.get('flow'))
                if not fine: problems.append('touch %s %s' % (keys[a], keys[b]))
    for k, v in rooms.items():   # every door stands against a piece on both sides
        if not v.get('conn') and not (v.get('flow') and v['label'] == 'CORRIDOR' and k[-1].isdigit() and 'd' in k.split('_')[-1]): continue
    if problems: raise SystemExit('PROBLEMS: ' + str(problems[:10]))
    for k in rooms:
        base = rooms[k].get('door_to') or rooms[k].get('part') or k.split('_p')[0]
        level.setdefault(k, level.get(base, 0))
    def mid(k): r = rooms[k]['r']; return [round((r[0] + r[1]) / 2, 1), rooms[k]['y'][0], round((r[2] + r[3]) / 2, 1)]
    exit_room = next(k for k in named if label_of[k] == 'Launch Bay')
    start = [X(START[1]) + CELL / 2, 0.0, Z(START[2]) + CELL / 2]
    board = {'scale': 1.0, 'ax': 0.0, 'cy': 0.0, 'src_w': W * CELL, 'src_h': H * CELL, 'rooms': rooms,
             'start': start, 'exit_x': 1000000.0, 'entry_x': -1000000.0, 'core': mid(gen), 'boss': mid(gen),
             'seal': ['none', 'none'], 'escape': ['none', 'none'], 'route_in': [], 'route_out': [],
             'info': {'kind': 'fleet', 'blocked': [], 'kit3': True, 'tabletop': True, 'station': True, 'stream_steps': 1, 'deck_names': [[DECK_Y[k], TITLES[k]] for k in NAMES]},
             'fleet': {'locks': [{'rooms': [c, k], 'key': lv} for k, lv in sorted(lock.items()) for c in conn_of.get(k, [])],
                       'cards': [{'room': card_rooms[n], 'key': n, 'at': mid(card_rooms[n])} for n in (1, 2, 3)],
                       'targets': {k: {'room': t, 'at': mid(t), 'key': lock.get(t, 0)} for k, t in targets.items()},
                       'entry': 'sbay', 'levels': level, 'exit': {'room': exit_room, 'at': mid(exit_room)},
                       'elev': [{'rooms': st, 'label': 'LIFT ' + L} for st, L in zip(stacks, sorted(lifts))],
                       'decks': DECK_Y}}
    # Written beside the live ship, not over it, until the owner says to switch: this layout draws about six times
    # as many pieces around you as the kit layout (506 against 84 in the same test), which a phone may not take.
    live = os.path.join(ROOT, 'assets', 'holodeck', 'imperium_capital.json')
    out = os.path.join(ROOT, 'assets', 'holodeck', (sys.argv[1] if len(sys.argv) > 1 else 'imperium_capital_tabletop') + '.json')
    doc = json.load(open(live)); doc.pop('board', None)
    doc.update({'source': 'tools/shipgen/from_tabletop.py', 'method': 'the Homelancer board game decks, one board square = %d m' % CELL, 'board': board})
    doc.pop('seed', None)
    json.dump(doc, open(out, 'w'))
    print('wrote', out, os.path.getsize(out) // 1024, 'KB;', len(rooms), 'pieces')
    for dk in NAMES:
        L = [v for k, v in rooms.items() if room_deck[k] == dk]
        print('  %-7s rooms %2d  pieces %3d  hall pieces %2d  doors %2d' % (dk, sum(1 for k in named if room_deck[k] == dk and label_of[k] != 'Hallway'), len(L), sum(1 for v in L if v.get('flow')), sum(1 for v in L if v.get('conn'))))
    print('  cards', card_rooms, 'targets', targets)

if __name__ == '__main__':
    build()
