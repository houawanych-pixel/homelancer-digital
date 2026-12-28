#!/usr/bin/env python3
"""card_library.py: every main room card of the tabletop as a ready piece for a SHUFFLED place (scripts/card_shuffle.gd).

The set ships are written whole by from_tabletop.py. A shuffled one is laid out by the game itself each time the job is taken, so it needs each
card with every choice of open doors: the outline, the solid boxes, where you can stand, the doors and the walled-up doorways. It is the same
code as from_tabletop.py's, run once a choice, unturned, with the card's top-left corner at 0,0 (metres). The game turns and moves them.

  python3 -I tools/shipgen/card_library.py <homelancer-tabletop folder>      writes assets/holodeck/card_library.json
"""
import json, os, sys, itertools
HERE = os.path.dirname(os.path.abspath(__file__)); TTF = sys.argv[1]
head = open(os.path.join(HERE, 'from_tabletop.py')).read().split('\nlinks = {}')[0]
sys.argv = ['from_tabletop.py', TTF, 'ship/unity-capital', 'none', 'tabletop_imperium']; g = {'__name__': 'lib', '__file__': os.path.join(HERE, 'from_tabletop.py')}; exec(compile(head, 'from_tabletop.py', 'exec'), g)
add, rooms, MOD, SQ, turner, OUT, lid = (g[k] for k in ('add', 'rooms', 'MOD', 'SQ', 'turner', 'OUT', 'lid')); DOOR_H, BIG_H, WIDE = g['DOOR_H'], g['BIG_H'], g['WIDE']
def take(k):
    r = rooms.pop(k); return {q: r[q] for q in ('r', 'poly', 'solid', 'free', 'cdoors', 'plugs')}
lib = {}
for n in list(range(1, 24)) + [25, 26, 27, 28, 29, 30]:
    i = 'S%02d' % n; m = MOD[i]; tile = m['category'] == 'hall' or n in (21, 22, 23, 25, 26, 27, 28, 29); W, H = (8, 8) if tile else (24, 16); at = {'N': (W / 2, 0), 'S': (W / 2, H), 'W': (0, H / 2), 'E': (W, H / 2)}
    sides = [str(d['side'] if isinstance(d, dict) and 'side' in d else d)[0].upper() for d in m['doors']]; big = {1: 'N', 4: 'S'}.get(n)
    furn = [q for q in m['furniture'] if not tile or 8 <= q['x'] <= 16 and 4 <= q['y'] <= 12]; h = m['wall_height'] if n != 19 else 4.4
    v = {}
    for wide in ([False, True] if big else [False]):
        for c in range(0, len(sides) + 1):
            for op in itertools.combinations(sides, c):
                if wide and big not in op or not op or n == 1 and 'W' in op: continue      # (the launch lock's west side is the way in from space)
                D, P = [], []
                for s in sides:
                    x, y = at[s]; k = 'NESW'.index(s); w2 = wide and s == big
                    if s in op: D.append([k, x, y, WIDE if w2 else 1, BIG_H if w2 else DOOR_H, s, 0])
                    else: P.append([k, x, y, 1, DOOR_H, None, 0])
                add('q', i + ('M' if wide else ''), 0, 0, 0, 0, tile, m['floor'], furn, D, P, 'x', 'pilot', h, 0); v[('M' if wide else '') + ''.join(op)] = take('q')
    guard = {'start': 0, 'hall': 0, 'gate': 0, 'room': 2, 'boss': 3}.get(m['category'] if m['category'] in ('hall', 'gate', 'boss') else 'room', 2)
    lib[i] = dict(label='CORRIDOR' if tile else m['name'].upper(), tile=tile, w=W * SQ, h=H * SQ, sides=''.join(sides), tall=h * SQ, guards=0 if n == 1 or tile else 3 if n == 17 else guard, kind='mech' if n in (1, 4) else 'pilot', v=v)
cars = {}
for s in range(4):                                                                                        # a lift or stairs car behind a doorway on side s of a room; 0,0 is the doorway
    t = turner(s, 24, 16); a = t(12, 16); ox, oy = -a[0], -a[1]; add('q', 'LIFT', 0, ox, oy, s, 0, lid['floor'], [], [[(s + 2) % 4, 0, 0, 1, DOOR_H, 'x', 0]], [], 'x', 'lift', 2.3, 0)
    dim = (24, 16) if s % 2 == 0 else (16, 24); cars['NESW'[s]] = dict(take('q'), turn=s, at=[(ox + dim[0] / 2) * SQ, (oy + dim[1] / 2) * SQ])
out = os.path.join(HERE, '..', '..', 'assets/holodeck/card_library.json'); json.dump(dict(source='tools/shipgen/card_library.py', cards=lib, cars=cars), open(out, 'w'), separators=(',', ':'))
print(os.path.getsize(out) // 1024, 'KB', len(lib), 'cards', sum(len(c['v']) for c in lib.values()), 'variants'); print({k: c['sides'] for k, c in lib.items()})
