#!/usr/bin/env python3
"""shipgen.py: build a capital ship's decks the Cobra Remission way (owner, Dec 26 2026: "it made a lot of rooms,
different rooms, section by section, and then it just connected them").

Every room is ONE clean piece from a room library (cells wide x cells deep, height, corner style, mech or pilot size).
Rooms sit on a 64 m lattice, always a cell apart, and are joined at door sockets by straight hallways that turn only at
right angles. Angled walls are single cut-corner panels in the room's outline, never stair steps. Each deck is built
as one half and mirrored about the ship's centre line. Lifts stand in the same place on every deck.

Writes the game's deck file (assets/holodeck/<id>.json, key "board"): the same format the boarding engine already
plays, so key cards, doors, lifts, guards, the map and Aurora all keep working.

  python3 -I tools/shipgen/shipgen.py imperium_capital [seed]
"""
import json, math, random, sys, os
from collections import deque

C = 64.0                 # lattice cell (m)
NX, NZ = 17, 31          # cells across (odd: a centre column) and along the ship
CX = NX // 2
MECH_W, MECH_H, MECH_DOOR = 40.0, 64.0, 40.0      # mech hallway width, hall / door height, door width
# v13.594 (owner: "the people rooms need good entryways for people ... two people can walk side by side, and the height
# of the door as well: not the height of a mech ... a smaller walking tube ... the rooms smaller, more natural for
# people, facility standard, not a little bedroom"). The pilot is 3.8 m tall in the game (Data.PILOT_H), so: a door
# 9 m wide (two abreast, with the 4 m walls) and 9 m high, a hallway 12 m wide and 10 m high, rooms 12 m high.
# Proven by the on-foot walk test (HL_WALKFOOT): hall 12 m wide and 10 m high, door 9 m wide and 9 m high.
PILOT_W, PILOT_H, PILOT_DOOR = 12.0, 10.0, 9.0    # pilot hallway width, hallway height, door width
PILOT_DOOR_H = 9.0
# a people room's own size in metres (wide, deep), whatever lattice cells it reserves; default below
PEOPLE_SIZE = {'bridge': (132, 76), 'command': (132, 76), 'barracks': (72, 44), 'brief': (64, 44), 'mission': (64, 44), 'detention': (72, 44), 'cells': (72, 44),
               'canteen': (72, 44), 'cantina': (72, 44), 'market': (72, 44), 'weapons': (64, 44), 'observe': (72, 44), 'pods': (64, 40), 'lab': (64, 44)}
PEOPLE_DEFAULT = (48, 40)
PEOPLE_ROOM_H = {'bridge': 16.0, 'command': 16.0}
DOOR_D = 12.0            # a doorway's depth: one real frame with thickness (a mech hall's corner square ends at it)
MECH_ROOM_H, PILOT_ROOM_H = 100.0, 12.0
DECK_GAP = 170.0

# key: label, cells wide, cells deep, corner style (c cut, r round, n notch, - square), corner size m, kind, guards, weight
LIB = {
    'hangar':   ['HANGAR BAY', 7, 4, 'c', 56, 'mech', 2, 0],
    'lobby':    ['LIFT LOBBY', 3, 3, 'c', 28, 'mech', 0, 0],
    'lift':     ['LIFT', 2, 2, '-', 0, 'lift', 0, 0],
    'hall':     ['MECH HALL', 3, 3, 'c', 32, 'mech', 2, 3],
    'staging':  ['STAGING BAY', 3, 2, 'c', 20, 'mech', 2, 3],
    'vehicle':  ['VEHICLE BAY', 5, 3, 'c', 36, 'mech', 2, 2],
    'cargo':    ['CARGO HOLD', 5, 3, 'n', 28, 'mech', 2, 3],
    'armory':   ['MECH ARMORY', 3, 3, 'n', 24, 'mech', 2, 2],
    'engineer': ['ENGINEERING', 5, 3, 'c', 30, 'mech', 2, 2],
    'throne':   ['THRONE HALL', 5, 5, 'c', 70, 'mech', 2, 0],
    'reactor':  ['REACTOR CORE', 5, 5, 'r', 120, 'mech', 2, 0],
    'crew':     ['CREW ROOM', 2, 2, 'c', 14, 'pilot', 1, 4],
    'barracks': ['BARRACKS', 3, 2, 'n', 14, 'pilot', 2, 3],
    'comms':    ['COMMS ROOM', 2, 2, 'r', 40, 'pilot', 1, 2],
    'brief':    ['BRIEFING ROOM', 3, 2, 'c', 18, 'pilot', 1, 2],
    'detention':['DETENTION BLOCK', 3, 2, 'n', 16, 'pilot', 2, 0],
    'medbay':   ['MEDICAL BAY', 2, 2, 'r', 30, 'pilot', 1, 2],
    'security': ['SECURITY POST', 2, 2, 'c', 14, 'pilot', 2, 2],
    'bridge':   ['BRIDGE', 5, 3, 'c', 60, 'pilot', 2, 0],
    'pods':     ['ESCAPE PODS', 3, 2, 'c', 18, 'pilot', 0, 0],
}
# bottom to top: key, deck name, y, rooms that must be there, the mix of rooms that fill it, how many filler pairs
DECKS = [
    ['lower2', 'LOWER 2 - REACTOR / CARGO', -2 * DECK_GAP, ['reactor'], ['cargo', 'engineer', 'staging', 'hall', 'crew', 'security'], 5],
    ['lower', 'LOWER - VEHICLE BAY / DETENTION', -DECK_GAP, ['detention'], ['vehicle', 'armory', 'staging', 'barracks', 'security', 'crew', 'medbay'], 6],
    ['main', 'MAIN - HANGAR / THRONE HALL', 0.0, ['hangar', 'throne'], ['staging', 'hall', 'armory', 'crew', 'security', 'barracks'], 5],
    ['upper', 'UPPER - CREW / COMMS', DECK_GAP, ['pods'], ['crew', 'barracks', 'comms', 'medbay', 'brief', 'hall', 'staging'], 6],
    ['upper2', 'UPPER 2 - COMMAND / BRIDGE', 2 * DECK_GAP, ['bridge'], ['brief', 'comms', 'security', 'crew', 'hall'], 5],
]
PREFIX = {'lower4': 'l4_', 'lower3': 'l3_', 'lower2': 'l2_', 'lower': 'l_', 'main': '', 'upper': 'u_', 'upper2': 'u2_'}
MAXKEY = 3
EXIT = ''            # the room type you leave by ('' = the way you came in)
INFO = {'station': True}
LIFT_NEED = {'upper': 1, 'upper2': 2}
ENTRY = 'hangar'                                     # the room type you come aboard in (its key is "sbay")
THROUGH = ('hall', 'lobby', 'hangar', 'throne')      # centre-line rooms that may lead on to others
SPINE = ['hall', 'hall']                             # what the centre line gets before the deck's own big rooms
TARGETS = {'sabotage': ('lower2', ['reactor']), 'capture': ('upper2', ['bridge']), 'rescue': ('lower', ['detention'])}
CARDS = {1: ('lower', ['armory', 'vehicle', 'staging', 'barracks', 'security']), 2: ('upper', ['comms', 'brief', 'barracks', 'medbay', 'crew']), 3: ('upper2', ['brief', 'comms', 'security', 'crew'])}
EXTRA_LOCKS = ('armory', 'security', 'cargo', 'engineer', 'brief', 'comms')
LOBBY = {}                                           # deck key -> the room type at the lift core (default 'lobby')

# ---- a space station (owner, Dec 26: "space stations are going to have more glass windows where you can see the
# skyboxes"; "their builds can be more open"): a round main hub at the centre, dock pads fore and aft, concourses for
# a spine, shops and services in the wings. Rooms marked glass are the ones that get windows.
STATION_LIB = {
    'hub':      ['MAIN HUB (CENTRAL CUSTOMS)', 5, 5, 'r', 110, 'mech', 2, 0],
    'lobby':    ['LIFT CONCOURSE', 3, 3, 'r', 60, 'mech', 0, 0],
    'lift':     ['LIFT', 2, 2, '-', 0, 'lift', 0, 0],
    'dock':     ['DOCK PAD', 5, 5, 'c', 80, 'mech', 2, 0],
    'hall':     ['TRANSIT CONCOURSE', 3, 3, 'r', 60, 'mech', 1, 2],
    'cargo':    ['CARGO INSPECTION', 5, 3, 'c', 36, 'mech', 2, 2],
    'mechshop': ['MECH DEALER', 3, 3, 'c', 32, 'mech', 1, 2],
    'freight':  ['FREIGHTER DOCKS', 5, 3, 'c', 40, 'mech', 2, 3],
    'mhangar':  ['MECH HANGAR', 5, 3, 'c', 36, 'mech', 2, 3],
    'hold':     ['CARGO HOLD', 3, 3, 'n', 24, 'mech', 1, 2],
    'maint':    ['MAINTENANCE BAY', 5, 3, 'n', 28, 'mech', 2, 2],
    'life':     ['LIFE SUPPORT', 3, 3, 'r', 50, 'mech', 1, 2],
    'relay':    ['POWER RELAY', 3, 2, 'c', 20, 'mech', 1, 2],
    'reactor':  ['REACTOR CORE', 5, 5, 'r', 120, 'mech', 2, 0],
    'market':   ['MARKET', 3, 2, 'c', 18, 'pilot', 1, 3],
    'weapons':  ['WEAPONS DEALER', 3, 2, 'n', 14, 'pilot', 1, 2],
    'cantina':  ['CANTINA', 3, 2, 'r', 40, 'pilot', 1, 3],
    'medbay':   ['MEDBAY', 2, 2, 'r', 30, 'pilot', 1, 2],
    'mission':  ['MISSION BRIEFING', 3, 2, 'c', 18, 'pilot', 1, 2],
    'customs':  ['CUSTOMS OFFICE', 2, 2, 'c', 14, 'pilot', 2, 2],
    'security': ['SECURITY POST', 2, 2, 'c', 14, 'pilot', 2, 2],
    'crewq':    ['CREW QUARTERS', 2, 2, 'c', 14, 'pilot', 1, 4],
    'pilotq':   ['PILOT QUARTERS', 2, 2, 'c', 14, 'pilot', 1, 3],
    'observe':  ['OBSERVATION LOUNGE', 3, 2, 'r', 44, 'pilot', 1, 3],
    'detention':['DETENTION', 3, 2, 'n', 16, 'pilot', 2, 0],
    'comms':    ['COMMS ROOM', 2, 2, 'r', 40, 'pilot', 1, 2],
    'office':   ["COMMANDER'S OFFICE", 2, 2, 'c', 14, 'pilot', 1, 2],
    'command':  ['COMMAND CENTER', 5, 3, 'c', 60, 'pilot', 2, 0],
}
GLASS = ('hub', 'dock', 'hall', 'lobby', 'cantina', 'observe', 'command', 'market', 'freight')
STATION_DECKS = [
    ['lower2', 'HANGAR DECK', -2 * DECK_GAP, [], ['mhangar', 'freight', 'hold', 'customs', 'security', 'crewq'], 6],
    ['lower', 'ENGINEERING DECK', -DECK_GAP, ['reactor'], ['maint', 'life', 'relay', 'hold', 'security', 'crewq'], 6],
    ['main', 'MAIN HUB DECK', 0.0, ['dock', 'dock'], ['cargo', 'mechshop', 'market', 'weapons', 'cantina', 'medbay', 'mission', 'customs'], 8],
    ['upper', 'HABITAT DECK', DECK_GAP, ['detention'], ['crewq', 'pilotq', 'cantina', 'observe', 'medbay', 'market', 'hall'], 8],
    ['upper2', 'COMMAND DECK', 2 * DECK_GAP, ['command'], ['office', 'comms', 'security', 'mission', 'observe', 'hall'], 6],
]
# ---- a planet facility (owner: "facilities are underground, so they can go in any direction"): five floors going
# down from the surface lift, no windows, four cards (yellow, orange, red, purple), the objective on the deepest floor.
FACILITY_LIB = {
    'surface':  ['SURFACE LIFT', 5, 3, 'c', 40, 'mech', 2, 0],
    'exit':     ['EXIT SHAFT', 3, 3, 'c', 30, 'mech', 0, 0],
    'lobby':    ['LIFT JUNCTION', 3, 3, 'c', 28, 'mech', 0, 0],
    'lift':     ['LIFT', 2, 2, '-', 0, 'lift', 0, 0],
    'hall':     ['TUNNEL JUNCTION', 3, 3, 'c', 36, 'mech', 1, 2],
    'cavern':   ['CAVERN', 5, 5, 'r', 110, 'mech', 2, 2],
    'depot':    ['VEHICLE DEPOT', 5, 3, 'c', 36, 'mech', 2, 3],
    'ore':      ['ORE PROCESSING', 5, 3, 'n', 28, 'mech', 2, 2],
    'machine':  ['MACHINE SHOP', 3, 3, 'n', 24, 'mech', 2, 3],
    'armory':   ['ARMORY', 3, 3, 'n', 24, 'mech', 2, 2],
    'storage':  ['STORAGE VAULT', 3, 2, 'c', 20, 'mech', 1, 3],
    'pump':     ['PUMP ROOM', 3, 2, 'r', 40, 'mech', 1, 2],
    'biolab':   ['BIO LAB', 5, 3, 'r', 60, 'mech', 2, 0],
    'reactor':  ['REACTOR HALL', 5, 5, 'r', 120, 'mech', 2, 0],
    'command':  ['COMMAND CENTER', 5, 3, 'c', 60, 'pilot', 2, 0],
    'control':  ['OPERATIONS CONTROL', 2, 2, 'c', 14, 'pilot', 2, 3],
    'office':   ['OPERATIONS OFFICE', 2, 2, 'c', 14, 'pilot', 1, 2],
    'canteen':  ['CANTEEN', 3, 2, 'c', 18, 'pilot', 1, 2],
    'quarters': ['QUARTERS', 2, 2, 'c', 14, 'pilot', 1, 4],
    'clinic':   ['CLINIC', 2, 2, 'r', 30, 'pilot', 1, 2],
    'security': ['SECURITY POST', 2, 2, 'c', 14, 'pilot', 2, 3],
    'cells':    ['HOLDING CELLS', 3, 2, 'n', 16, 'pilot', 2, 2],
    'lab':      ['RESEARCH LAB', 3, 2, 'r', 36, 'pilot', 1, 3],
    'server':   ['SERVER ROOM', 2, 2, 'n', 14, 'pilot', 1, 2],
}
def use_facility(difficulty):
    global LIB, DECKS, LIFT_NEED, ENTRY, THROUGH, SPINE, TARGETS, CARDS, EXTRA_LOCKS, LOBBY, NX, NZ, CX, MAXKEY, EXIT, INFO
    LIB = FACILITY_LIB
    n = 3 + difficulty   # more rooms each side the harder the base
    DECKS = [
        ['lower4', 'SUB-LEVEL 4', -4 * DECK_GAP, ['reactor', 'biolab'], ['cavern', 'machine', 'pump', 'security', 'server', 'lab'], n],
        ['lower3', 'SUB-LEVEL 3', -3 * DECK_GAP, ['command'], ['ore', 'armory', 'storage', 'lab', 'server', 'security', 'cells'], n],
        ['lower2', 'SUB-LEVEL 2', -2 * DECK_GAP, [], ['cavern', 'ore', 'machine', 'storage', 'cells', 'clinic', 'quarters', 'control'], n + 1],
        ['lower', 'SUB-LEVEL 1', -DECK_GAP, [], ['depot', 'storage', 'armory', 'canteen', 'quarters', 'office', 'control', 'clinic'], n + 1],
        ['main', 'ENTRY LEVEL', 0.0, ['surface', 'exit'], ['depot', 'machine', 'storage', 'security', 'office', 'quarters', 'canteen'], n],
    ]
    NX, NZ = 21, 31; CX = NX // 2
    MAXKEY = 4 if difficulty >= 3 else 3   # the owner's 3-to-4 key method: purple only from level 3 up
    LIFT_NEED = {'lower2': 1, 'lower3': 2, 'lower4': MAXKEY}   # the last card opens the lifts down to SUB-LEVEL 4
    ENTRY, EXIT, THROUGH, SPINE = 'surface', 'exit', ('hall', 'lobby', 'surface', 'exit'), ['hall', 'hall']
    LOBBY = {}
    INFO = {'station': False, 'facility': True, 'difficulty': difficulty}
    TARGETS = {'sabotage': ('lower4', ['reactor']), 'capture': ('lower4', ['reactor']), 'rescue': ('lower4', ['reactor'])}
    CARDS = {1: ('lower', ['control', 'office', 'storage', 'armory', 'quarters', 'canteen']), 2: ('lower2', ['cells', 'control', 'storage', 'clinic', 'quarters', 'machine']),
             3: ('lower3', ['server', 'security', 'storage', 'cells'])}
    if MAXKEY == 4: CARDS[4] = ('lower3', ['lab', 'armory', 'server', 'security'])   # purple is found one floor above what it opens
    EXTRA_LOCKS = ('security', 'server', 'armory', 'storage', 'office')

def use_station():
    global LIB, DECKS, LIFT_NEED, ENTRY, THROUGH, SPINE, TARGETS, CARDS, EXTRA_LOCKS, LOBBY, NX, NZ, CX
    LIB, DECKS = STATION_LIB, STATION_DECKS
    NX, NZ = 25, 33; CX = NX // 2
    LIFT_NEED = {'upper2': 2}
    ENTRY, THROUGH, SPINE = 'dock', ('hall', 'lobby', 'hub', 'dock'), ['hall', 'hall']
    LOBBY = {'main': 'hub'}
    TARGETS = {'sabotage': ('lower', ['reactor']), 'capture': ('upper2', ['command']), 'rescue': ('upper', ['detention'])}
    CARDS = {1: ('lower', ['relay', 'hold', 'security', 'life', 'maint']), 2: ('upper', ['pilotq', 'crewq', 'medbay', 'observe']), 3: ('upper2', ['office', 'comms', 'security', 'mission'])}
    EXTRA_LOCKS = ('security', 'customs', 'office', 'comms', 'relay', 'hold')
DIRS = [(0, -1), (1, 0), (0, 1), (-1, 0)]   # toward the bow (-z), starboard, the stern (+z), port

def cell_x(i): return (i - CX) * C
def cell_z(j): return (j - NZ // 2) * C

class Room:
    def __init__(s, t, i, j, swap=False):
        L = LIB[t]
        s.t, s.label, s.w, s.d, s.k, s.q, s.kind, s.guards = t, L[0], L[1], L[2], L[3], L[4], L[5], L[6]
        s.swap = swap
        if swap: s.w, s.d = s.d, s.w
        s.i, s.j = i, j
        s.doors = [None] * 4
        s.key = ''
    def cells_rect(s): return [cell_x(s.i) - C / 2, cell_x(s.i + s.w - 1) + C / 2, cell_z(s.j) - C / 2, cell_z(s.j + s.d - 1) + C / 2]
    def sock_cell(s): return (CX if s.centred() else s.i + s.w // 2), s.j + s.d // 2
    def rect(s):
        if s.kind != 'pilot': return s.cells_rect()
        # a people room: its own size, centred on its door-socket square (so a door sits mid-wall on every side)
        w, d = PEOPLE_SIZE.get(s.t, PEOPLE_DEFAULT)
        if s.swap: w, d = d, w
        ci, cj = s.sock_cell()
        cr = s.cells_rect(); cx, cz = cell_x(ci), cell_z(cj)
        hw = min(w / 2, cx - cr[0], cr[1] - cx); hd = min(d / 2, cz - cr[2], cr[3] - cz)
        return [cx - hw, cx + hw, cz - hd, cz + hd]
    def centred(s): return s.i + s.i + s.w - 1 == 2 * CX
    def sock(s, side):   # the door socket on a side: (wall point x, z, the cell just outside)
        r = s.rect()
        ci, cj = s.sock_cell()
        if side == 0: return cell_x(ci), r[2], (ci, s.j - 1)
        if side == 2: return cell_x(ci), r[3], (ci, s.j + s.d)
        if side == 1: return r[1], cell_z(cj), (s.i + s.w, cj)
        return r[0], cell_z(cj), (s.i - 1, cj)
    def poly(s):   # outline in -1..1 of its rect: one straight panel per cut, a round corner in 5 panels
        r = s.rect(); hw, hd = (r[1] - r[0]) / 2, (r[3] - r[2]) / 2
        clear = (PILOT_DOOR if s.kind == 'pilot' else MECH_DOOR) / 2 + 5   # a cut corner never reaches the door in the middle of the wall
        q = min(s.q, hw - clear, hd - clear)
        if s.k == '-' or q <= 2: return None
        P = []
        for sx, sz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            if s.k == 'c': c = [(hw, hd - q), (hw - q, hd)]
            elif s.k == 'n': c = [(hw, hd - q), (hw - q, hd - q), (hw - q, hd)]
            else: c = [(hw - q + q * math.cos(a), hd - q + q * math.sin(a)) for a in [k * math.pi / 10 for k in range(6)]]
            c = [(x * sx, z * sz) for x, z in c]
            if sx * sz < 0: c.reverse()
            P += c
        return [[round(x / hw, 4), round(z / hd, 4)] for x, z in P]

class Deck:
    def __init__(s, key, name, y, rng):
        s.key, s.name, s.y, s.r = key, name, y, rng
        s.own = {}            # cell -> room index, or ('c', corridor index)
        s.rooms, s.cors = [], []
    def fits(s, R):
        for j in range(R.j - 1, R.j + R.d + 1):
            for i in range(R.i - 1, R.i + R.w + 1):
                if i < 1 or j < 1 or i >= NX - 1 or j >= NZ - 1 or (i, j) in s.own: return False
        return True
    def mark(s, R, v):
        for j in range(R.j, R.j + R.d):
            for i in range(R.i, R.i + R.w):
                if v is None: s.own.pop((i, j), None)
                else: s.own[(i, j)] = v
    def place(s, t, i, j, swap=False):
        R = Room(t, i, j, swap)
        if not s.fits(R): return -1
        s.rooms.append(R); s.mark(R, len(s.rooms) - 1)
        return len(s.rooms) - 1
    def mirror_i(s, i, w=1): return NX - 1 - (i + w - 1)
    def path(s, a, sa, b, sb, maxlen, half):
        """Shortest run of free cells from room a's socket to room b's. half: 1 starboard only, 0 the centre column only."""
        A, B = s.rooms[a], s.rooms[b]
        if A.doors[sa] or B.doors[sb]: return None
        p, q = A.sock(sa), B.sock(sb)
        ok = lambda c: 0 < c[0] < NX - 1 and 0 < c[1] < NZ - 1 and c not in s.own and (c[0] > CX if half == 1 else c[0] == CX)
        if not ok(p[2]) or not ok(q[2]): return None
        prev = {p[2]: None}; Q = deque([p[2]])
        while Q:
            c = Q.popleft()
            if c == q[2]: break
            for dx, dz in DIRS:
                n = (c[0] + dx, c[1] + dz)
                if n not in prev and ok(n):
                    # a hallway keeps a clear cell from every room and hallway it does not belong to
                    clear = True
                    for ex, ez in DIRS + [(1, 1), (1, -1), (-1, 1), (-1, -1)]:
                        o = s.own.get((n[0] + ex, n[1] + ez))
                        if o is not None and o != a and o != b: clear = False
                    if clear: prev[n] = c; Q.append(n)
        if q[2] not in prev: return None
        cells = []; c = q[2]
        while c is not None: cells.append(c); c = prev[c]
        cells.reverse()
        return cells if len(cells) <= maxlen else None
    def link(s, a, b, maxlen=10, half=1):
        A, B = s.rooms[a], s.rooms[b]
        best = None
        for sa in range(4):
            for sb in range(4):
                if half == 1 and (A.centred() and sa == 3 or B.centred() and sb == 3): continue
                cells = s.path(a, sa, b, sb, maxlen, half)
                if cells and (best is None or len(cells) < len(best[2])): best = (sa, sb, cells)
        if not best: return False
        sa, sb, cells = best
        pilot = A.kind == 'pilot' or B.kind == 'pilot'
        cid = len(s.cors)
        for c in cells: s.own[c] = ('c', cid)
        s.cors.append({'a': a, 'b': b, 'sa': sa, 'sb': sb, 'cells': cells, 'pilot': pilot})
        A.doors[sa] = cid; B.doors[sb] = cid
        return True
    def add(s, t, frm, half=1, tries=40):
        F = s.rooms[frm]
        for _ in range(tries):
            swap = s.r.random() < 0.5 and LIB[t][1] != LIB[t][2]
            if half == 0: swap = LIB[t][1] % 2 == 0   # on the centre line a room is an odd number of cells wide, so it mirrors onto itself
            w, d = (LIB[t][2], LIB[t][1]) if swap else (LIB[t][1], LIB[t][2])
            if half == 0 and w % 2 == 0: return -1
            side = s.r.choice([0, 1, 2] if half == 1 else [0, 2])
            gap = 2 + s.r.randrange(3)
            if half == 0: i = CX - w // 2
            elif side == 1: i = F.i + F.w + gap
            else: i = max(CX + 2, F.i + s.r.randrange(-1, max(1, F.w)))
            if side == 0: j = F.j - gap - d
            elif side == 2: j = F.j + F.d + gap
            else: j = F.j + s.r.randrange(-1, max(1, F.d))
            if half == 1 and i <= CX + 1: continue
            n = s.place(t, i, j, swap)
            if n < 0: continue
            if s.link(frm, n, 9, half): return n
            s.mark(s.rooms[n], None); s.rooms.pop()
        return -1

def build_deck(spec, rng, lift_at):
    key, name, y, must, mix, pairs = spec
    for attempt in range(60):
        D = Deck(key, name, y, rng)
        lt = LOBBY.get(key, 'lobby'); lw = LIB[lt][1]
        lobby = D.place(lt, CX - lw // 2, lift_at[1] - LIB[lt][2] // 2)
        liftA = D.place('lift', lift_at[0], lift_at[1])
        if lobby < 0 or liftA < 0 or not D.link(lobby, liftA, 6, 1): continue
        ok = True
        centre = [lobby]
        for t in SPINE + must:   # a spine of mech halls on the centre line, then the deck's own big rooms fore and aft
            n = -1
            for _ in range(30):
                n = D.add(t, rng.choice([c for c in centre if D.rooms[c].t in THROUGH]), 0)
                if n >= 0: break
            if n < 0: ok = False; break
            centre.append(n)
        if not ok: continue
        side_rooms = [liftA]
        bag = [t for t in mix for _ in range(LIB[t][7])]
        used = {}
        for g in range(160):
            if len(side_rooms) - 1 >= pairs: break
            t = rng.choice(bag)
            if used.get(t, 0) >= 2: continue
            open_c = [c for c in centre if D.rooms[c].doors[1] is None and D.rooms[c].t in THROUGH]   # a centre-line room has one starboard door; a locked objective room is never a way through
            open_s = [c for c in side_rooms[1:] if sum(1 for d in D.rooms[c].doors if d is not None) < 3]
            cand = open_c + open_s + open_s
            if not cand: break
            frm = rng.choice(cand)
            n = D.add(t, frm, 1, 8)
            if n >= 0: side_rooms.append(n); used[t] = used.get(t, 0) + 1
        if len(side_rooms) - 1 < pairs: continue
        loops = 0
        for g in range(60):   # a couple of loops, so there is more than one way round (flanking routes)
            if loops >= 2: break
            a, b = rng.choice(side_rooms[1:] + centre), rng.choice(side_rooms[1:])
            if a != b and not any(c['a'] in (a, b) and c['b'] in (a, b) for c in D.cors) and D.link(a, b, 7, 1): loops += 1
        return D, lobby, liftA
    raise ValueError('no layout for deck ' + key)

def hall_rects(cells, p, q, w, sa, sb):
    """The hallway as straight pieces that meet end to end (never overlapping): door frame, runs, door frame."""
    pts = [(cell_x(i), cell_z(j)) for i, j in cells]
    da, db = DIRS[sa], DIRS[sb]
    start = (p[0] + da[0] * DOOR_D, p[1] + da[1] * DOOR_D)
    end = (q[0] + db[0] * DOOR_D, q[1] + db[1] * DOOR_D)
    line = [start] + pts + [end]
    V = [line[0]]
    for k in range(1, len(line) - 1):   # keep only the turning points
        a, b, c = line[k - 1], line[k], line[k + 1]
        if (abs(b[0] - a[0]) > 0.01) != (abs(c[0] - b[0]) > 0.01): V.append(b)
    V.append(line[-1])
    V = [v for k, v in enumerate(V) if k == 0 or abs(v[0] - V[k - 1][0]) + abs(v[1] - V[k - 1][1]) > 0.01]
    out = []
    for k in range(len(V) - 1):
        a, b = V[k], V[k + 1]
        alongx = abs(b[0] - a[0]) > abs(b[1] - a[1])
        sgn = 1 if (b[0] - a[0] if alongx else b[1] - a[1]) > 0 else -1
        a0 = (a[0] if alongx else a[1]) + (sgn * w / 2 if k > 0 else 0)             # after the corner square of the run before
        b0 = (b[0] if alongx else b[1]) + (sgn * w / 2 if k < len(V) - 2 else 0)    # this run owns its far corner square
        lo, hi = min(a0, b0), max(a0, b0)
        if hi - lo < 0.5: continue
        out.append(([lo, hi, a[1] - w / 2, a[1] + w / 2] if alongx else [a[0] - w / 2, a[0] + w / 2, lo, hi], 'x' if alongx else 'z'))
    return out

def door_rect(p, side, w):
    d = DIRS[side]
    if d[0] == 0: return [p[0] - w / 2, p[0] + w / 2, min(p[1], p[1] + d[1] * DOOR_D), max(p[1], p[1] + d[1] * DOOR_D)], 'z'
    return [min(p[0], p[0] + d[0] * DOOR_D), max(p[0], p[0] + d[0] * DOOR_D), p[1] - w / 2, p[1] + w / 2], 'x'

def mir(r): return [-r[1], -r[0], r[2], r[3]]

def main():
    ship = sys.argv[1] if len(sys.argv) > 1 else 'imperium_capital'
    seed0 = int(sys.argv[2]) if len(sys.argv) > 2 else 2026
    if ship.startswith('station'): use_station()
    if ship.startswith('facility_d'): use_facility(int(ship[10]))
    for seed in range(seed0, seed0 + 300):   # a layout that fails any check is thrown away, never patched
        try: return build(ship, seed)
        except ValueError as e: print('  seed', seed, 'rejected:', str(e)[:150])
    raise SystemExit('no layout passed')

def build(ship, seed):
    rng = random.Random(seed)
    lift_at = (CX + (5 if LIB is STATION_LIB else 4), NZ // 2)
    rooms, elevA, elevB, graph, room_deck, conn_of = {}, [], [], {}, {}, {}
    def R4(v): return [round(x, 2) for x in v]
    def put(k, r, y, axis, h, label, kind, guards=0, poly=None, **kw):
        d = {'r': R4(r), 'y': [y, y], 'axis': axis, 'h': h, 'label': label, 'guards': guards, 'hex': False, 'shape': 'poly' if poly else 'rect', 'kind': kind}
        if kind == 'pilot': d['pilot'] = True
        if poly: d['poly'] = poly
        d.update(kw); rooms[k] = d
    def edge(a, b, via): graph.setdefault(a, []).append((b, via)); graph.setdefault(b, []).append((a, via))
    pieces = {}
    for spec in DECKS:
        D, lobby, liftA = build_deck(spec, rng, lift_at)
        pre = PREFIX[D.key]
        names = {}
        count = {}
        for n, Rm in enumerate(D.rooms):   # room keys: the hangar keeps the engine's entry name "sbay"
            if Rm.t == ENTRY and 'sbay' not in rooms and not any(v[0] == 'sbay' for v in names.values()) and D.key == 'main': names[n] = ('sbay', None)
            elif Rm.t == 'lift': names[n] = (pre + 'liftA', pre + 'liftB')
            else:
                c = count.get(Rm.t, 0); count[Rm.t] = c + 1
                base = '%sr_%s%s' % (pre, Rm.t, '' if c == 0 else str(c + 1))
                names[n] = (base, None) if Rm.centred() else (base + '_s', base + '_p')
        for n, Rm in enumerate(D.rooms):
            h = MECH_ROOM_H if Rm.kind in ('mech', 'lift') else PEOPLE_ROOM_H.get(Rm.t, PILOT_ROOM_H)
            for side, k in enumerate(names[n]):
                if k is None: continue
                r = Rm.rect() if side == 0 else mir(Rm.rect())
                label = Rm.label + (' A' if Rm.t == 'lift' and side == 0 else ' B' if Rm.t == 'lift' else '')
                poly = Rm.poly()
                put(k, r, D.y, 'x' if Rm.w >= Rm.d else 'z', h, label, Rm.kind, Rm.guards, poly, lib=Rm.t, **({'glass': True} if LIB is STATION_LIB and Rm.t in GLASS else {}))
                room_deck[k] = D.key
        elevA.append(names[liftA][0]); elevB.append(names[liftA][1])
        hn = 0
        for cid, K in enumerate(D.cors):
            A, B = D.rooms[K['a']], D.rooms[K['b']]
            p, q = A.sock(K['sa']), B.sock(K['sb'])
            w, h, dw = (PILOT_W, PILOT_H, PILOT_DOOR) if K['pilot'] else (MECH_W, MECH_H, MECH_DOOR)
            kind = 'pilot' if K['pilot'] else 'mech'
            both = [0] if (A.centred() and B.centred()) else [0, 1]
            for side in both:
                ka = names[K['a']][0] if side == 0 or names[K['a']][1] is None else names[K['a']][1]
                kb = names[K['b']][0] if side == 0 or names[K['b']][1] is None else names[K['b']][1]
                tag = '%sc%d%s' % (pre, cid, '' if len(both) == 1 else '_s' if side == 0 else '_p')
                f = (lambda r: r) if side == 0 else mir
                ra, ax = door_rect(p, K['sa'], dw); rb, bx = door_rect(q, K['sb'], dw)
                da, db = tag + '_da', tag + '_db'
                dh = PILOT_DOOR_H if K['pilot'] else h
                put(da, f(ra), D.y, ax, dh, 'PILOT DOOR' if K['pilot'] else 'DOOR', kind, conn=True, door_to=ka)
                put(db, f(rb), D.y, bx, dh, 'PILOT DOOR' if K['pilot'] else 'DOOR', kind, conn=True, door_to=kb)
                conn_of.setdefault(ka, []).append(da); conn_of.setdefault(kb, []).append(db)
                for m, (hr, hax) in enumerate(hall_rects(K['cells'], p, q, w, K['sa'], K['sb'])):
                    put('%s_h%d' % (tag, m), f(hr), D.y, hax, h, 'PILOT WAY' if K['pilot'] else 'CORRIDOR', kind, flow=True)
                    room_deck['%s_h%d' % (tag, m)] = D.key
                room_deck[da] = room_deck[db] = D.key
                edge(ka, kb, (da, db))
        pieces[D.key] = (D, names)
    # ---- the card chain, the Cobra way: each colour's card sits behind the colour before it ----
    def pick(deck, libs, far=True):   # a dead-end room first (locking it never cuts a way through)
        ks = sorted(k for k, v in rooms.items() if room_deck.get(k) == deck and v.get('lib') in libs)
        leaf = [k for k in ks if len(graph.get(k, [])) == 1]
        ks = leaf or ks
        if not ks: raise ValueError('no room of ' + str(libs) + ' on ' + deck)
        return ks[-1 if far else 0]
    targets = {k: pick(*v) for k, v in TARGETS.items()}
    card_rooms = {}
    for n, v in CARDS.items():   # two cards never share a room
        ks = sorted(k for k, r in rooms.items() if room_deck.get(k) == v[0] and r.get('lib') in v[1] and k not in card_rooms.values() and k not in targets.values())
        leaf = [k for k in ks if len(graph.get(k, [])) == 1]
        if not (leaf or ks): raise ValueError('no room for card %d' % n)
        card_rooms[n] = (leaf or ks)[-1]
    lock = {t: MAXKEY for t in targets.values()}
    if LIB is not FACILITY_LIB: lock[targets['rescue']] = 2
    for n in card_rooms:
        if n > 1: lock[card_rooms[n]] = n - 1
    for dk, k0 in [('main', 1), ('lower', 1), ('lower2', 2), ('upper', 2), ('upper2', 3), ('lower3', 3), ('lower4', 4)]:   # a few more locked rooms per deck (dead ends only: a lock never cuts a way through)
        free = sorted(k for k, v in rooms.items() if room_deck.get(k) == dk and v.get('lib') in EXTRA_LOCKS and k not in lock and k not in card_rooms.values() and len(graph.get(k, [])) == 1)
        for k in free[:2]: lock[k] = k0
    locks = [{'rooms': [c, k], 'key': lv} for k, lv in sorted(lock.items()) for c in conn_of.get(k, [])]
    deck_y = {s[0]: s[2] for s in DECKS}
    # what you can reach holding cards up to n (lifts carry you between decks; the upper decks ask for a card)
    def reach(n):
        seen = {'sbay'}; Q = deque(['sbay'])
        while Q:
            k = Q.popleft()
            nxt = [b for b, _ in graph.get(k, [])]
            for stack in (elevA, elevB):
                if k in stack: nxt += [o for o in stack if LIFT_NEED.get(room_deck[o], 0) <= n]
            for b in nxt:
                if b not in seen and lock.get(b, 0) <= n: seen.add(b); Q.append(b)
        return seen
    level = {}
    for n in range(MAXKEY + 1):
        for k in reach(n): level.setdefault(k, n)
    named = [k for k, v in rooms.items() if 'lib' in v]
    problems = [k for k in named if k not in level]
    for n in sorted(card_rooms):
        if level.get(card_rooms[n], 9) > n - 1: problems.append('card %d out of reach (%s) level %s nbrs %s' % (n, card_rooms[n], level.get(card_rooms[n]), [(b, lock.get(b, 0), level.get(b)) for b, _ in graph.get(card_rooms[n], [])]))
    for k, t in targets.items():
        if level.get(t, 9) > MAXKEY: problems.append('target ' + k)
    # nothing touches or overlaps unless it is a doorway or a hallway joint
    keys = list(rooms)
    for a in range(len(keys)):
        ra, ya = rooms[keys[a]]['r'], rooms[keys[a]]['y'][0]
        for b in range(a + 1, len(keys)):
            rb = rooms[keys[b]]['r']
            if rooms[keys[b]]['y'][0] != ya: continue
            ox, oz = min(ra[1], rb[1]) - max(ra[0], rb[0]), min(ra[3], rb[3]) - max(ra[2], rb[2])
            if ox > 0.05 and oz > 0.05: problems.append('overlap %s %s' % (keys[a], keys[b]))
            elif ox > -0.05 and oz > -0.05 and max(ox, oz) > 0.05:
                A, B = rooms[keys[a]], rooms[keys[b]]
                fine = (A.get('conn') and (A['door_to'] == keys[b] or B.get('flow'))) or (B.get('conn') and (B['door_to'] == keys[a] or A.get('flow'))) or (A.get('flow') and B.get('flow'))
                if not fine: problems.append('touch %s %s' % (keys[a], keys[b]))
    if problems: raise ValueError(str(problems[:6]))
    for k in rooms: level.setdefault(k, level.get(rooms[k].get('door_to', ''), 0))
    def mid(k): r = rooms[k]['r']; return [round((r[0] + r[1]) / 2, 1), rooms[k]['y'][0], round((r[2] + r[3]) / 2, 1)]
    hang = rooms['sbay']['r']
    exit_room = next((k for k, v in sorted(rooms.items()) if EXIT and v.get('lib') == EXIT), 'sbay')
    for v in rooms.values(): v.pop('lib', None)
    xs = [v['r'] for v in rooms.values()]
    board = {
        'scale': 1.0, 'ax': 0.0, 'cy': 0.0, 'src_w': NX * C, 'src_h': NZ * C, 'rooms': rooms,
        'start': mid('sbay'), 'exit_x': round(hang[1] + 6.0, 2), 'entry_x': -1000000.0,
        'core': mid(targets['sabotage']), 'boss': mid(targets['sabotage']),
        'seal': ['none', 'none'], 'escape': ['none', 'none'], 'route_in': [], 'route_out': [],
        'info': dict({'kind': 'fleet', 'blocked': [], 'kit3': True, 'deck_names': [[s[2], s[1]] for s in (DECKS if LIB is FACILITY_LIB else reversed(DECKS))]}, **INFO),
        'fleet': {'locks': locks,
                  'cards': [{'room': card_rooms[n], 'key': n, 'at': mid(card_rooms[n])} for n in sorted(card_rooms)],
                  'targets': {k: {'room': t, 'at': mid(t), 'key': lock[t]} for k, t in targets.items()},
                  'entry': 'sbay', 'levels': level, 'exit': {'room': exit_room, 'at': mid(exit_room)},
                  'elev': [{'rooms': elevA, 'label': 'LIFT A', 'need': {k: LIFT_NEED[room_deck[k]] for k in elevA if room_deck[k] in LIFT_NEED}},
                           {'rooms': elevB, 'label': 'LIFT B', 'need': {k: LIFT_NEED[room_deck[k]] for k in elevB if room_deck[k] in LIFT_NEED}}],
                  'decks': deck_y}}
    root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
    out = os.path.join(root, 'assets', 'facilities' if LIB is FACILITY_LIB else 'holodeck', ship + '.json')
    # The file's other top-level entries are kept as they are: the mission board reads "objectives" there to know which
    # jobs the ship offers (v13.585 dropped them and the board said DECK NOT BUILT YET), and the old flat deck viewer
    # reads the rest.
    doc = {}
    if os.path.exists(out):
        doc = json.load(open(out)); doc.pop('board', None)
    doc.setdefault('objectives', {})
    for k, t in targets.items(): doc['objectives'].setdefault(k, {'deck': 'main', 'room': rooms[t]['label'], 'at': [0, 0], 'need': lock[t]})
    doc.update({'source': 'tools/shipgen/shipgen.py', 'seed': seed, 'method': 'room library on a lattice, joined at door sockets (Cobra Remission)', 'board': board})
    json.dump(doc, open(out, 'w'))
    per = {}
    for k, v in rooms.items(): per.setdefault(room_deck.get(k, '?'), []).append(v)
    print('wrote', out, os.path.getsize(out) // 1024, 'KB;', len(rooms), 'pieces')
    for s in DECKS:
        L = per[s[0]]
        print('  %-7s rooms %2d  hall pieces %2d  doors %2d' % (s[0], sum(1 for v in L if not v.get('flow') and not v.get('conn')), sum(1 for v in L if v.get('flow')), sum(1 for v in L if v.get('conn'))))
    print('  cards', card_rooms, 'targets', targets, 'locked rooms', len(lock))
    return board

if __name__ == '__main__':
    main()
