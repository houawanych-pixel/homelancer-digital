class_name Boarding
extends RefCounted
## v11.71 (owner's walk-through, Nov 3): the inside of a battleship, GREYBOX, big enough to fight in as a MECH on foot.
## Tunnels are wide enough for four mechs side by side, with a hexagon cross-section (the walls lean out, then back
## in); the halls are big. Every opening between two areas is a sliding DOOR that opens as you walk up.
##
##   IN:  the PORT LAUNCH BAY (one side of the ship) -> a tunnel down into the sunken MUSTER HALL -> the aft passage
##        to the CARGO HALL (heading for the back of the ship) -> the DESCENT RAMP, sloping down into the BELLY ->
##        the REACTOR ROOM: the reactor sits in a shield; their BOSS MECH fights you round it. Boss down = shield down.
##   OUT: blow the reactor and the descent ramp SEALS; the far door opens onto the BELLY RAMP, back up and forward along
##        the BELLY RUN to the FORWARD HOLD, where a door loops back round (the STARBOARD LOOP) to the STARBOARD LAUNCH
##        BAY on the other side of the ship: out. 90 seconds.
##   SIDE: from the muster hall the BRIDGE LIFT climbs to the BRIDGE: a mech guards it. On a bounty job it is your
##        bounty (it drops the pilot: tractor him in, take him back for the bounty); otherwise it holds a hostage.
##
## Units: metres. +X starboard, -Z toward the bow, +Z toward the stern. Floors are at different heights (the belly is
## lower); a ramp's floor slopes along its length.

static var sunk := {}   # system id -> true: you blew that battleship's reactor (this session: it is gone)

# name: {r: [x0, x1, z0, z1], y: [floor at the low end, floor at the high end] along `axis`, h: height, label, guards, hex}
const SHIP_ROOMS := {
	"lbay": {"r": [-420.0, -300.0, -60.0, 60.0], "y": [0.0, 0.0], "axis": "x", "h": 80.0, "label": "PORT LAUNCH BAY", "guards": 0, "hex": false},
	"t1": {"r": [-300.0, -160.0, -34.0, 34.0], "y": [0.0, -10.0], "axis": "x", "h": 50.0, "label": "ENTRY TUNNEL", "guards": 0, "hex": true},
	"muster": {"r": [-160.0, 40.0, -110.0, 110.0], "y": [-10.0, -10.0], "axis": "z", "h": 70.0, "label": "MUSTER HALL", "guards": 3, "hex": false},
	"t2": {"r": [-90.0, -22.0, 110.0, 330.0], "y": [-10.0, -10.0], "axis": "z", "h": 50.0, "label": "AFT PASSAGE", "guards": 0, "hex": true},
	"cargo": {"r": [-160.0, 60.0, 330.0, 520.0], "y": [-10.0, -10.0], "axis": "z", "h": 70.0, "label": "CARGO HALL", "guards": 3, "hex": false},
	"r1": {"r": [-60.0, 8.0, 520.0, 780.0], "y": [-10.0, -100.0], "axis": "z", "h": 50.0, "label": "DESCENT RAMP", "guards": 0, "hex": true},
	"reactor": {"r": [-200.0, 200.0, 780.0, 1060.0], "y": [-100.0, -100.0], "axis": "z", "h": 120.0, "label": "REACTOR ROOM (BELLY)", "guards": 2, "hex": false},
	"r2": {"r": [80.0, 148.0, 520.0, 780.0], "y": [-40.0, -100.0], "axis": "z", "h": 50.0, "label": "BELLY RAMP", "guards": 0, "hex": true},
	"t3": {"r": [80.0, 148.0, -100.0, 520.0], "y": [-40.0, -40.0], "axis": "z", "h": 50.0, "label": "BELLY RUN", "guards": 0, "hex": true},
	"fhold": {"r": [60.0, 260.0, -260.0, -100.0], "y": [-40.0, -40.0], "axis": "z", "h": 70.0, "label": "FORWARD HOLD", "guards": 2, "hex": false},
	"t4a": {"r": [260.0, 328.0, -260.0, -100.0], "y": [-40.0, -40.0], "axis": "z", "h": 50.0, "label": "STARBOARD LOOP", "guards": 0, "hex": true},
	"t4r": {"r": [260.0, 328.0, -100.0, 60.0], "y": [-40.0, 0.0], "axis": "z", "h": 50.0, "label": "STARBOARD LOOP", "guards": 0, "hex": true},
	"t4b": {"r": [260.0, 328.0, 60.0, 180.0], "y": [0.0, 0.0], "axis": "z", "h": 50.0, "label": "STARBOARD LOOP", "guards": 0, "hex": true},
	"sbay": {"r": [328.0, 448.0, 60.0, 180.0], "y": [0.0, 0.0], "axis": "x", "h": 80.0, "label": "STARBOARD LAUNCH BAY", "guards": 0, "hex": false},
	"t5": {"r": [-90.0, -22.0, -330.0, -110.0], "y": [40.0, -10.0], "axis": "z", "h": 50.0, "label": "BRIDGE LIFT", "guards": 0, "hex": true},
	"bridge": {"r": [-160.0, 40.0, -480.0, -330.0], "y": [40.0, 40.0], "axis": "z", "h": 50.0, "label": "BRIDGE", "guards": 1, "hex": false},
}
const WALL := 4.0                         # wall thickness
const SHIP_START_AT := Vector3(-380, 0, 0)     # where you land inside (the port bay), facing +X
const SHIP_START_FACE := Vector3(1, 0, 0)
const SHIP_CORE_AT := Vector3(0, -100, 940)    # the reactor (its foot on the belly deck)
const SHIP_CORE_SHIELD_R := 60.0               # the shield bubble round it
const SHIP_BOSS_AT := Vector3(0, -100, 1010)
const SHIP_BRIDGE_MECH_AT := Vector3(-60, 40, -440)
const SHIP_EXIT_X := 440.0                     # past this, at the starboard bay's open side: out
const SHIP_ENTRY_X := -416.0                   # (the port bay's open side: you can't walk back out there)
const SHIP_SEAL_DOOR := ["r1", "reactor"]      # slams shut when the reactor blows (the way you came)
const SHIP_ESCAPE_DOOR := ["reactor", "r2"]    # opens when the reactor blows (the way out)
const DOOR_OPEN_AT := 110.0               # m: a door slides open when you are this close
const SHIP_ROUTE_IN := ["lbay", "t1", "muster", "t2", "cargo", "r1", "reactor"]
const SHIP_ROUTE_OUT := ["reactor", "r2", "t3", "fhold", "t4a", "t4r", "t4b", "sbay"]

## v11.96 (owner: Armored Core facilities under every planet's bases): the layout in use. The battleship is the default;
## Boarding.use(Boarding.facility(...)) swaps in a generated facility (same room schema), use_ship() puts it back.
static var ROOMS: Dictionary = SHIP_ROOMS
static var START_AT: Vector3 = SHIP_START_AT
static var START_FACE: Vector3 = SHIP_START_FACE
static var CORE_AT: Vector3 = SHIP_CORE_AT
static var CORE_SHIELD_R: float = SHIP_CORE_SHIELD_R
static var BOSS_AT: Vector3 = SHIP_BOSS_AT
static var BRIDGE_MECH_AT: Vector3 = SHIP_BRIDGE_MECH_AT
static var EXIT_X: float = SHIP_EXIT_X
static var ENTRY_X: float = SHIP_ENTRY_X
static var SEAL_DOOR: Array = SHIP_SEAL_DOOR
static var ESCAPE_DOOR: Array = SHIP_ESCAPE_DOOR
static var ROUTE_IN: Array = SHIP_ROUTE_IN
static var ROUTE_OUT: Array = SHIP_ROUTE_OUT
static var KIND := "ship"   # "ship" | "facility"
## v13.96 (owner: "compose it, do top and bottom floor"): a fleet ship with an upper / lower deck stacked over / under
## its main deck. Rooms of different decks then share x/z: room_at picks the one whose floor is under you, two rooms
## only join where their floors meet, and the lifts are cars (one room per deck, same spot) joined by a shaft.
static var STACKED := false
static var INFO := {}       # a facility's name, depth, difficulty

static func use_ship() -> void:
	ROOMS = SHIP_ROOMS
	doors_dirty()
	LIFT_Y = {}
	START_AT = SHIP_START_AT
	START_FACE = SHIP_START_FACE
	CORE_AT = SHIP_CORE_AT
	CORE_SHIELD_R = SHIP_CORE_SHIELD_R
	BOSS_AT = SHIP_BOSS_AT
	BRIDGE_MECH_AT = SHIP_BRIDGE_MECH_AT
	EXIT_X = SHIP_EXIT_X
	ENTRY_X = SHIP_ENTRY_X
	SEAL_DOOR = SHIP_SEAL_DOOR
	ESCAPE_DOOR = SHIP_ESCAPE_DOOR
	ROUTE_IN = SHIP_ROUTE_IN
	ROUTE_OUT = SHIP_ROUTE_OUT
	KIND = "ship"
	INFO = {}
	STACKED = false

static var hub_blocked: Array = []   # v12.50: the breakout station's sealed passages ([room, tunnel] door pairs)
static var classic := false   # v12.18: the route test's hand-made battleship (its walkthrough knows the coordinates)

static func use(L: Dictionary) -> void:
	ROOMS = L["rooms"]
	doors_dirty()
	Imp2Rooms.late_boxes = []   # v13.543
	mark_bridge()
	for k in ROOMS:   # v13.541 (owner: "the pilot rooms are tall narrow areas"): people-height ceilings in the v2 kit's pilot rooms
		var R: Dictionary = ROOMS[k]
		if R.has("v2") and bool(R.get("pilot", false)) and not bool(R.get("bridge", false)) and float(R.get("h", 0.0)) > Data.PILOT_CEIL_H:
			R["h0"] = float(R["h"])
			R["h"] = Data.PILOT_CEIL_H
			R["low_ceil"] = true
	LIFT_Y = {}
	for k in ROOMS: if ROOMS[k].has("lift"): LIFT_Y[k] = minf(float(ROOMS[k]["y"][0]), float(ROOMS[k]["y"][1]))
	START_AT = L["start"]
	START_FACE = Vector3(1, 0, 0)
	CORE_AT = L["core"]
	CORE_SHIELD_R = 60.0
	BOSS_AT = L["boss"]
	BRIDGE_MECH_AT = L.get("bridge_mech", Vector3(1e6, 0, 1e6))   # (no bridge in a facility)
	EXIT_X = L["exit_x"]
	ENTRY_X = L["entry_x"]
	SEAL_DOOR = L["seal"]
	ESCAPE_DOOR = L["escape"]
	ROUTE_IN = L["route_in"]
	ROUTE_OUT = L["route_out"]
	KIND = str(L.get("kind", "facility"))
	INFO = L["info"]
	STACKED = INFO.has("fleet") and not ((INFO["fleet"] as Dictionary).get("elev", []) as Array).is_empty()
	KIT = bool((L.get("info", {}) as Dictionary).get("kit", false))
	if INFO.has("fleet") and not bool(L.get("_tidied", false)):
		_tidy_fleet()
		L["_tidied"] = true

## v13.397 (owner, circling spots on the deck map: "the corners don't mesh in very nicely ... and that top circle, I
## don't know what's going on there"): tidy a traced deck where pieces meet.
## 1. A doorway piece is never wider than the openings it joins (it stuck out past the hall as a little notch).
## 2. A shaped room (round, cut corners) gets a straight neck out to each doorway: its outline joins the door square
##    on, instead of an arc stopping short with a solid wedge between it and the door.
static func _tidy_fleet() -> void:
	var _t0 := Time.get_ticks_msec()
	var jl := doors()
	if OS.get_environment("HL_BTIME") != "": print("BTIME tidy doors1 %d" % (Time.get_ticks_msec() - _t0))
	var by: Dictionary = {}
	for d in jl:
		for rk in d["rooms"]:
			if not by.has(rk): by[rk] = []
			by[rk].append(d)
	for k in ROOMS:
		var R: Dictionary = ROOMS[k]
		if not bool(R.get("conn", false)): continue
		var ds: Array = by.get(k, [])
		if ds.size() < 2: continue
		var ax: String = ds[0]["axis"]
		var lo := -INF
		var hi := INF
		var same := true
		for d in ds:
			if str(d["axis"]) != ax: same = false
			lo = maxf(lo, float(d["lo"]))
			hi = minf(hi, float(d["hi"]))
		if not same or hi - lo < Data.TIDY_MIN_DOOR: continue
		var r: Array = R["r"]
		if ax == "x": R["r"] = [r[0], r[1], maxf(float(r[2]), lo), minf(float(r[3]), hi)]
		else: R["r"] = [maxf(float(r[0]), lo), minf(float(r[1]), hi), r[2], r[3]]
		doors_dirty()
	# 3. Two hall pieces running on from each other whose sides miss by a few metres: the narrower is widened to match
	#    (a step in the wall otherwise), unless that would push into another room.
	_deck_keys = {}
	for k in ROOMS:
		var yk := int(round(float(ROOMS[k]["y"][0])))
		if not _deck_keys.has(yk): _deck_keys[yk] = []
		_deck_keys[yk].append(k)
	for _pass in 2:
		for d in doors():
			var a: String = d["rooms"][0]
			var b: String = d["rooms"][1]
			if not (bool(ROOMS[a].get("flow", false)) and bool(ROOMS[b].get("flow", false))): continue
			var ax: String = d["axis"]   # the joint line is at x (pieces side by side in x): their sides are their z ends
			var ia := [2, 3] if ax == "x" else [0, 1]
			var ra: Array = ROOMS[a]["r"]
			var rb: Array = ROOMS[b]["r"]
			for e in 2:
				var va := float(ra[ia[e]])
				var vb := float(rb[ia[e]])
				var diff := absf(va - vb)
				if diff < 0.5 or diff > Data.TIDY_JOG: continue
				var wide := vb if (vb < va if e == 0 else vb > va) else va
				var nk := a if wide == vb else b
				var nr: Array = (ROOMS[nk]["r"] as Array).duplicate()
				nr[ia[e]] = wide
				if _rect_hits_other(nr, nk, [a, b], ROOMS[nk]["y"][0]): continue
				ROOMS[nk]["r"] = nr
				doors_dirty()
				ra = ROOMS[a]["r"]
				rb = ROOMS[b]["r"]
	_deck_keys = {}
	if OS.get_environment("HL_BTIME") != "": print("BTIME tidy passes %d" % (Time.get_ticks_msec() - _t0))
	jl = doors()
	if OS.get_environment("HL_BTIME") != "": print("BTIME tidy doors3 %d" % (Time.get_ticks_msec() - _t0))
	by = {}
	for d in jl:
		for rk in d["rooms"]:
			if not by.has(rk): by[rk] = []
			by[rk].append(d)
	for k in ROOMS:
		var R: Dictionary = ROOMS[k]
		if not R.has("poly") or R.has("card"): continue
		var lanes := door_lanes(R, by.get(k, []))
		if lanes.is_empty(): continue
		var r: Array = R["r"]
		var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
		var hs := Vector2((float(r[1]) - float(r[0])) * 0.5, (float(r[3]) - float(r[2])) * 0.5)
		var w := PackedVector2Array()
		for q in (R["poly"] as PackedVector2Array): w.append(c + q * hs)
		for ln: Rect2 in lanes:
			var rect := PackedVector2Array([ln.position, Vector2(ln.end.x, ln.position.y), ln.end, Vector2(ln.position.x, ln.end.y)])
			var mg := Geometry2D.merge_polygons(w, rect)
			var best := PackedVector2Array()
			for pg in mg:
				if not Geometry2D.is_polygon_clockwise(pg) == Geometry2D.is_polygon_clockwise(w): continue   # (skip holes)
				if pg.size() > best.size() or absf(_area(pg)) > absf(_area(best)): best = pg
			if best.size() >= 3: w = best
		var np := PackedVector2Array()
		for q in w: np.append(((q - c) / hs).clamp(Vector2(-1, -1), Vector2(1, 1)))
		R["poly"] = np

static var _deck_keys := {}   # v13.538: floor (rounded y) -> its room keys, for _rect_hits_other during the tidy
static func _rect_hits_other(r: Array, me: String, skip: Array, y: float) -> bool:
	var pool = ROOMS
	if not _deck_keys.is_empty():   # (only the rooms on that floor: 5x fewer on the Imperium Capital)
		pool = []
		for yk in _deck_keys:
			if absf(float(yk) - y) <= 20.0: pool += _deck_keys[yk]
	for k in pool:
		if k == me or k in skip: continue
		var o: Array = ROOMS[k]["r"]
		if absf(float(ROOMS[k]["y"][0]) - y) > 20.0: continue
		if minf(float(r[1]), float(o[1])) - maxf(float(r[0]), float(o[0])) > 0.5 and minf(float(r[3]), float(o[3])) - maxf(float(r[2]), float(o[2])) > 0.5: return true
	return false

static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	return a * 0.5

## v13.89 (owner: "use the same gameplay from the regular board missions ... I need all my controls"): a fleet ship's
## deck traced from the owner's HoloDeck plan (tools/trace/to_deck_json.py writes it under "board" in
## assets/holodeck/<id>.json) played by this same engine: rooms are their plan rects (shaped rooms keep their outline),
## hallways are rects that join with NO door ("flow"), and every plan doorway is a short connector with one sliding
## door on the room's side. "fleet" carries the key-card locks, the card carriers and the mission targets.
static func fleet_layout(path: String) -> Dictionary:
	if path.begins_with("shuffle:"):   # a random ship or facility: dealt now (scripts/card_shuffle.gd), the same deal for the same number
		var sb := CardShuffle.board(path)
		return {} if sb.is_empty() else board_layout(sb, path)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary) or not (d as Dictionary).has("board"): return {}
	return board_layout(d["board"], path)

static func board_layout(B: Dictionary, path: String) -> Dictionary:
	var rooms := {}
	for k in B["rooms"]:
		var R: Dictionary = (B["rooms"][k] as Dictionary).duplicate(true)
		R["r"] = (R["r"] as Array).map(func(v): return float(v))
		R["y"] = (R["y"] as Array).map(func(v): return float(v))
		R["guards"] = int(R["guards"])
		if R.has("poly"):
			var pv := PackedVector2Array()
			for q in R["poly"]: pv.append(Vector2(float(q[0]), float(q[1])))
			R["poly"] = pv
		rooms[k] = R
	var v3 := func(a) -> Vector3: return Vector3(float(a[0]), float(a[1]), float(a[2]))
	var info: Dictionary = (B["info"] as Dictionary).duplicate(true)
	info["fleet"] = B["fleet"]
	info["plan_map"] = {"scale": float(B["scale"]), "ax": float(B["ax"]), "cy": float(B["cy"]), "w": float(B["src_w"]), "h": float(B["src_h"])}
	if path.get_file().get_basename() in Data.KIT_SHIPS: info["kit"] = true   # v13.398
	var L := {"rooms": rooms, "start": v3.call(B["start"]), "core": v3.call(B["core"]), "boss": v3.call(B["boss"]),
		"exit_x": float(B["exit_x"]), "entry_x": float(B["entry_x"]), "seal": B["seal"], "escape": B["escape"],
		"route_in": B["route_in"], "route_out": B["route_out"], "kind": "hub", "info": info}
	return GiantDeck.grow(L) if GiantDeck.is_giant(str(info.get("look", ""))) else L   # v13.650: a machine faction's ship is mech size

## A doorway with no door: two hallway pieces, or a connector's hallway side (fleet decks).
static func open_joint(d: Dictionary) -> bool:
	var a: Dictionary = ROOMS[d["rooms"][0]]
	var b: Dictionary = ROOMS[d["rooms"][1]]
	if bool(a.get("flow", false)) or bool(b.get("flow", false)): return true
	if a.has("v2") and str(a.get("v2", "")) == str(b.get("v2", "-")): return true   # v13.524: two pieces of one traced room (Imperium Capital v2)
	# v13.591 (owner: "look at the Homelancer board game, build it like that layout"): a room that is not a plain rectangle
	# is laid as a few pieces that carry the same "part" name: they are one room, open to each other, and a doorway into
	# any of them is that room's door.
	if a.has("part") and str(a.get("part", "")) == str(b.get("part", "-")): return true
	if bool(a.get("conn", false)) and str(a.get("door_to", "")) != str(d["rooms"][1]) and not _same_v2(str(a.get("door_to", "")), b): return true
	if bool(b.get("conn", false)) and str(b.get("door_to", "")) != str(d["rooms"][0]) and not _same_v2(str(b.get("door_to", "")), a): return true
	return false

## v13.524: a v2 room is cut into box pieces; a doorway that meets two pieces of its room has a door on each
## v13.535 (owner: "it loaded forever before it got in"): the packs a boardable ship's interior needs, fetched from the
## moment its job is taken so they are down by the time you dock
static func interior_packs(id: String) -> Array:
	var out: Array = [PilotRig.PACK, "mechs", "crowd3d", "props_tripo"]   # (v13.574: + the door devices)
	# (v13.585: the Imperium capital is built from the room library now, tools/shipgen: no traced room models to fetch)
	if BoardingJobs.finished(id): out.append("tabletop_imperium")   # v13.597: the tabletop's finished rooms
	return out

## v13.536 (owner: "you can get the map data like Metroid: you go to a certain room and download the map"): one MAP
## ROOM per deck: an open (no card) mech room near the middle of the deck's lifts. {deck name: room key}
static func map_rooms() -> Dictionary:
	var out := {}
	var reps := ShipMap3D.room_reps(ROOMS)
	var by_deck := {}
	var lifts := {}
	for b in reps:
		var k := str(reps[b])
		var R: Dictionary = ROOMS[k]
		var dn := deck_name(float(R["y"][0]))
		var r: Array = R["r"]
		var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
		if str(R.get("kind", "")) == "lift":
			if not lifts.has(dn): lifts[dn] = []
			lifts[dn].append(c)
			continue
		if bool(R.get("pilot", false)) or int(R.get("key", 0)) > 0 or str(R.get("kind", "mech")) not in ["mech", ""]: continue
		if not by_deck.has(dn): by_deck[dn] = []
		by_deck[dn].append([k, c])
	for dn in by_deck:
		var aim := Vector2.ZERO
		for c in lifts.get(dn, []): aim += c
		if not (lifts.get(dn, []) as Array).is_empty(): aim /= float((lifts[dn] as Array).size())
		var best := ""
		var bd := INF
		for e in by_deck[dn]:
			var d: float = (e[1] as Vector2).distance_to(aim)
			if d < bd:
				bd = d
				best = str(e[0])
		if best != "": out[dn] = best
	return out

static func _same_v2(door_to: String, other: Dictionary) -> bool:
	if other.has("part") and ROOMS.has(door_to) and str((ROOMS[door_to] as Dictionary).get("part", "")) == str(other["part"]): return true   # v13.591
	return other.has("v2") and ROOMS.has(door_to) and str((ROOMS[door_to] as Dictionary).get("v2", "")) == str(other["v2"])

## v11.96 (owner: "every planet has bases ... Armored Core tunnels and missions, 2 at the minimum, 3 or 4 at most; the
## harder they are, the deeper and bigger they are and the more enemies; basic grey-box rooms, not square hallways:
## hexagon and pentagon tunnels, rooms that aren't just squares; a maze that draws you deeper"). A facility on a grid
## of 360 m cells: you come in at the west ENTRY BAY, wind east and down level by level through halls of different
## shapes (octagon, pillar hall, crossroads, split-level, ring round a pit) joined by hex or pentagon tunnels that ramp
## down, with dead-end side wings, to the REACTOR. Blow it: the way you came seals and the escape route opens, on east
## and back up to the EXIT SHAFT. Difficulty 1-4: deeper (more rooms and levels), bigger halls, more guards.
const CELL := 360.0
const SHAPES := ["oct", "pillars", "cross", "split", "ring", "hex"]
const UPPER_DECK := 30.0    # v12.19: deck-plan floors (the main deck is 0)
const LOWER_DECK := -24.0
static func facility(seed_key: String, difficulty: int, name := "Facility") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("facility:" + seed_key)
	var d := clampi(difficulty, 1, 4)
	var main_len := 3 + d * 2            # halls before the reactor: 5, 7, 9, 11
	var out_len := 2 + d                 # halls on the escape route
	var drop := 24.0 + d * 4.0           # m down per level
	var rooms := {}
	var cell_room := {}                  # Vector2i -> room key
	var level := {}                      # room key -> floor height
	var half := {}                       # room key -> [hx, hz]
	var put := func(k: String, c: Vector2i, hx: float, hz: float, y: float, label: String, guards: int, shape: String) -> void:
		var cx := float(c.x) * CELL
		var cz := float(c.y) * CELL
		rooms[k] = {"r": [cx - hx, cx + hx, cz - hz, cz + hz], "y": [y, y], "axis": "x", "h": 70.0 + d * 6.0, "label": label, "guards": guards, "hex": false, "shape": shape}
		cell_room[c] = k
		level[k] = y
		half[k] = [hx, hz]
	var tunnel := func(a: String, ca: Vector2i, b: String, cb: Vector2i, n: int) -> void:
		var tk := "t%d" % n
		var w := 34.0
		var xsec: String = ["hex", "pent"][rng.randi() % 2]
		var ra: Array = rooms[a]["r"]
		var rb: Array = rooms[b]["r"]
		if ca.y == cb.y:   # east-west
			var e := 1 if cb.x > ca.x else -1
			var x0: float = float(ra[1]) if e > 0 else float(rb[1])
			var x1: float = float(rb[0]) if e > 0 else float(ra[0])
			var cz := float(ca.y) * CELL
			var ys := [level[a], level[b]] if e > 0 else [level[b], level[a]]
			rooms[tk] = {"r": [x0, x1, cz - w, cz + w], "y": ys, "axis": "x", "h": 50.0, "label": "TUNNEL", "guards": 0, "hex": true, "xsec": xsec}
		else:              # north-south
			var e2 := 1 if cb.y > ca.y else -1
			var z0: float = float(ra[3]) if e2 > 0 else float(rb[3])
			var z1: float = float(rb[2]) if e2 > 0 else float(ra[2])
			var cx := float(ca.x) * CELL
			var ys2 := [level[a], level[b]] if e2 > 0 else [level[b], level[a]]
			rooms[tk] = {"r": [cx - w, cx + w, z0, z1], "y": ys2, "axis": "z", "h": 50.0, "label": "TUNNEL", "guards": 0, "hex": true, "xsec": xsec}
	var names := ["GATEHALL", "MUSTER", "FOUNDRY", "BARRACKS", "SUMP", "ARMORY", "DEPOT", "CONTROL", "PUMP HALL", "VAULT", "SILO", "WORKS", "GALLERY", "CISTERN"]
	# the entry bay (west, open side west)
	var c := Vector2i(0, 0)
	put.call("lbay", c, 90.0, 80.0, 0.0, "ENTRY BAY", 0, "rect")
	var route_in: Array = ["lbay"]
	var n := 0
	var y := 0.0
	var prev := "lbay"
	var pc := c
	var wander := func(from: Vector2i, east_bias: float) -> Vector2i:
		var opts: Array = []
		for dv in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0)]:
			var q: Vector2i = from + dv
			if cell_room.has(q) or q.x < 1 or absi(q.y) > 3: continue
			opts.append(q)
		if opts.is_empty(): return Vector2i(-999, 0)
		if rng.randf() < east_bias:
			for q in opts: if q.x > from.x: return q
		return opts[rng.randi() % opts.size()]
	for i in main_len:
		var q: Vector2i = wander.call(pc, 0.45)
		if q.x == -999: q = Vector2i(pc.x + 1, pc.y)
		if i % 2 == 1: y -= drop
		var hk := "h%d" % i
		var big := 1.0 + d * 0.12
		put.call(hk, q, minf(rng.randf_range(80.0, 125.0) * big, 140.0), minf(rng.randf_range(80.0, 125.0) * big, 140.0), y, names[i % names.size()], 1 + (d + i) / 3, SHAPES[rng.randi() % SHAPES.size()])
		n += 1
		tunnel.call(prev, pc, hk, q, n)
		route_in.append("t%d" % n)
		route_in.append(hk)
		# a dead-end side wing now and then (guards, and a maze to get lost in)
		if rng.randf() < 0.35 + d * 0.08:
			var sq: Vector2i = q + [Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 2]
			if not cell_room.has(sq) and absi(sq.y) <= 3:
				var sk := "s%d" % i
				put.call(sk, sq, rng.randf_range(70.0, 100.0), rng.randf_range(70.0, 100.0), y, "SIDE WING", 1 + d / 2, SHAPES[rng.randi() % SHAPES.size()])
				n += 1
				tunnel.call(hk, q, sk, sq, n)
		prev = hk
		pc = q
	# the reactor
	var rq: Vector2i = Vector2i(pc.x + 1, pc.y)
	y -= drop
	put.call("reactor", rq, 170.0, 150.0, y, "REACTOR HALL", d + 1, "ring")
	n += 1
	tunnel.call(prev, pc, "reactor", rq, n)
	var seal: Array = ["t%d" % n, "reactor"]
	route_in.append("t%d" % n)
	route_in.append("reactor")
	# the escape: on east and back up, to the exit shaft
	var route_out: Array = ["reactor"]
	prev = "reactor"
	pc = rq
	var esc: Array = []
	for i in out_len:
		var q2 := Vector2i(pc.x + 1, pc.y)   # (straight steps only: on east, or now and then a turn up or down)
		var dy: int = [-1, 0, 1][rng.randi() % 3] if i > 0 else 0
		if dy != 0 and absi(pc.y + dy) <= 3 and not cell_room.has(Vector2i(pc.x, pc.y + dy)): q2 = Vector2i(pc.x, pc.y + dy)
		y += drop * 0.7
		var ek := "fhold" if i == out_len / 2 else "e%d" % i
		put.call(ek, q2, rng.randf_range(80.0, 110.0), rng.randf_range(80.0, 110.0), y, "ESCAPE HALL" if ek != "fhold" else "COLLAPSING HALL", 2 + d / 2 if ek == "fhold" else 0, SHAPES[rng.randi() % SHAPES.size()])
		n += 1
		tunnel.call(prev, pc, ek, q2, n)
		if i == 0: esc = [prev, "t%d" % n]
		route_out.append("t%d" % n)
		route_out.append(ek)
		prev = ek
		pc = q2
	var xq := Vector2i(pc.x + 1, pc.y)
	put.call("sbay", xq, 90.0, 80.0, 0.0, "EXIT SHAFT", 0, "rect")
	n += 1
	tunnel.call(prev, pc, "sbay", xq, n)
	route_out.append("t%d" % n)
	route_out.append("sbay")
	_outlines(rooms, rng)
	var lb: Array = rooms["lbay"]["r"]
	var sb: Array = rooms["sbay"]["r"]
	var rr: Array = rooms["reactor"]["r"]
	var core := Vector3((float(rr[0]) + float(rr[1])) * 0.5, y + 0.0, (float(rr[2]) + float(rr[3])) * 0.5)
	core.y = level["reactor"]
	return {"rooms": rooms, "start": Vector3(float(lb[0]) + 40.0, 0.0, (float(lb[2]) + float(lb[3])) * 0.5), "core": core,
		"boss": core + Vector3(0, 0, 100.0), "exit_x": float(sb[1]) - 8.0, "entry_x": float(lb[0]) + 4.0, "seal": seal, "escape": esc,
		"route_in": route_in, "route_out": route_out,
		"info": {"name": name, "difficulty": d, "halls": main_len, "levels": int(round(-level["reactor"] / drop)), "rooms": rooms.size()}}

## v12.18 (owner: enemy battleships and stations as dungeons "like this", with deck-plan pictures for reference): a
## generated deck plan, different for every ship or station (seeded by its name), on the same 360 m grid and room schema
## as the facilities.
##  SHIP: a long hull, stern (west) to bow (east). You come in at the AFT HANGAR and work forward along the spine: big
##  halls (engineering, crew deck, mess, CIC, cargo) each with MIRRORED wings to port and starboard (barracks and
##  quarters, armory and weapons locker, med bay and cryo, gunnery and missile bay); the BRIDGE sits up a ramp off one
##  wing (its mech, bounty or hostage); the MAIN REACTOR mid-ship. Blow it and run on forward to the BOW LAUNCH BAY.
##  STATION: a hub and a ring. In at the WEST DOCK, along the west spoke to the ring, round the ring (rooms all round it,
##  pods off the outside), into the CORE at the centre: the reactor. Out the east side of the ring, along the east spoke,
##  to the EAST DOCK. Modules hang off the north and south of the ring.
##  Difficulty 1-4: longer hulls / more modules, bigger halls, more guards.
static func deckplan(seed_key: String, kind: String, difficulty: int, name := "Ship", occ: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("deck:%s:%s" % [kind, seed_key])
	var d := clampi(difficulty, 1, 4)
	var rooms := {}
	var cell_room := {}
	var level := {}
	var nt := [0]
	var put := func(k: String, c: Vector2i, hx: float, hz: float, y: float, label: String, guards: int, shape: String, hh := 0.0) -> void:
		var cx := float(c.x) * CELL
		var cz := float(c.y) * CELL
		rooms[k] = {"r": [cx - hx, cx + hx, cz - hz, cz + hz], "y": [y, y], "axis": "x", "h": (hh if hh > 0.0 else 70.0 + d * 6.0), "label": label, "guards": guards, "hex": false, "shape": shape}
		cell_room[c] = k
		level[k] = y
	var cell_of := {}
	var link := func(a: String, b: String) -> String:   # a tunnel between two rooms in neighbouring cells; returns its key
		nt[0] += 1
		var tk := "t%d" % nt[0]
		var w := 34.0
		var xsec: String = ["hex", "pent"][rng.randi() % 2]
		var ra: Array = rooms[a]["r"]
		var rb: Array = rooms[b]["r"]
		var ca: Vector2i = cell_of[a]
		var cb: Vector2i = cell_of[b]
		if ca.y == cb.y:
			var e := 1 if cb.x > ca.x else -1
			var x0: float = float(ra[1]) if e > 0 else float(rb[1])
			var x1: float = float(rb[0]) if e > 0 else float(ra[0])
			var cz := float(ca.y) * CELL
			rooms[tk] = {"r": [x0, x1, cz - w, cz + w], "y": [level[a], level[b]] if e > 0 else [level[b], level[a]], "axis": "x", "h": 50.0, "label": "CORRIDOR", "guards": 0, "hex": true, "xsec": xsec}
		else:
			var e2 := 1 if cb.y > ca.y else -1
			var z0: float = float(ra[3]) if e2 > 0 else float(rb[3])
			var z1: float = float(rb[2]) if e2 > 0 else float(ra[2])
			var cx := float(ca.x) * CELL
			rooms[tk] = {"r": [cx - w, cx + w, z0, z1], "y": [level[a], level[b]] if e2 > 0 else [level[b], level[a]], "axis": "z", "h": 50.0, "label": "CORRIDOR", "guards": 0, "hex": true, "xsec": xsec}
		return tk
	var room := func(k: String, c: Vector2i, hx: float, hz: float, y: float, label: String, guards: int, shape: String, hh := 0.0) -> void:
		put.call(k, c, hx, hz, y, label, guards, shape, hh)
		cell_of[k] = c
	var route_in: Array = []
	var route_out: Array = []
	var seal: Array = []
	var esc: Array = []
	var bridge_at := Vector3(1e6, 0, 1e6)
	var big := 1.0 + d * 0.1
	if kind == "ship":
		var spine := ["ENGINEERING", "CREW DECK", "MESS HALL", "COMMAND CIC", "CARGO DECK", "MACHINE SHOP", "COMMS CENTRE"]
		var pairs := [["BARRACKS", "CREW QUARTERS"], ["ARMORY", "WEAPONS LOCKER"], ["MED BAY", "CRYO PODS"], ["GUNNERY", "MISSILE BAY"],
			["GALLEY", "MESS"], ["CARGO BAY 1", "CARGO BAY 2"], ["REACTOR CONTROL", "ENGINE ROOM"], ["WORKSHOP", "STORAGE"]]
		var n_spine := 2 + d                     # spine halls before the reactor: 3-6
		room.call("lbay", Vector2i(0, 0), 95.0, 85.0, 0.0, "AFT HANGAR", 0, "rect", 80.0)
		route_in.append("lbay")
		var prev := "lbay"
		var bridge_hall := 1 + rng.randi() % maxi(1, n_spine - 1)
		for i in n_spine:
			var hk := "muster" if i == 0 else "h%d" % i
			var c := Vector2i(i + 1, 0)
			room.call(hk, c, minf(rng.randf_range(100.0, 130.0) * big, 150.0), minf(rng.randf_range(110.0, 140.0) * big, 155.0), 0.0, spine[i % spine.size()], 2 + (d + i) / 3, ["oct", "cross", "pillars", "hex"][rng.randi() % 4])
			route_in.append(link.call(prev, hk))
			route_in.append(hk)
			if i == bridge_hall:   # the bridge, up a ramp off the port wing; a comms room mirrors it to starboard
				room.call("bridge", Vector2i(i + 1, -1), 110.0, 90.0, 30.0, "BRIDGE", 1, "split", 60.0)
				link.call(hk, "bridge")
				room.call("comms%d" % i, Vector2i(i + 1, 1), 110.0, 90.0, 0.0, "COMMUNICATION CENTRE", 2, "split")
				link.call(hk, "comms%d" % i)
				var br: Array = rooms["bridge"]["r"]
				bridge_at = Vector3((float(br[0]) + float(br[1])) * 0.5, 30.0, (float(br[2]) + float(br[3])) * 0.5 - 30.0)
			elif rng.randf() < 0.55 + d * 0.1:   # mirrored wings: the same shape and size both sides
				var pr: Array = pairs[rng.randi() % pairs.size()]
				var whx := rng.randf_range(70.0, 105.0)
				var whz := rng.randf_range(65.0, 95.0)
				var wsh: String = SHAPES[rng.randi() % SHAPES.size()]
				var fl: float = [0.0, 0.0, UPPER_DECK, UPPER_DECK, LOWER_DECK][rng.randi() % 5]   # v12.19 (owner: different floors)
				for sd in [-1, 1]:
					var wk := "w%d%s" % [i, "p" if sd < 0 else "s"]
					room.call(wk, Vector2i(i + 1, sd), whx, whz, fl, str(pr[0 if sd < 0 else 1]), 1 + d / 2, wsh)
					link.call(hk, wk)
			prev = hk
		var rc := Vector2i(n_spine + 1, 0)
		room.call("reactor", rc, 170.0, 150.0, -20.0, "MAIN REACTOR", d + 1, "ring", 110.0)
		var tr: String = link.call(prev, "reactor")
		seal = [tr, "reactor"]
		route_in.append(tr)
		route_in.append("reactor")
		# the escape: forward to the bow
		route_out.append("reactor")
		prev = "reactor"
		var fwd := ["FORWARD MISSILE BAY", "GUNNERY DECK", "FORWARD HOLD", "OBSERVATION"]
		var n_out := 1 + (d + 1) / 2
		for i in n_out:
			var ek := "fhold" if i == 0 else "e%d" % i
			room.call(ek, Vector2i(n_spine + 2 + i, 0), rng.randf_range(90.0, 120.0), rng.randf_range(90.0, 120.0), 0.0, fwd[i % fwd.size()], (2 + d / 2) if i == 0 else 0, ["oct", "hex", "pillars"][rng.randi() % 3])
			var te: String = link.call(prev, ek)
			if i == 0: esc = [prev, te]
			route_out.append(te)
			route_out.append(ek)
			if rng.randf() < 0.5:   # mirrored side rooms by the bow too
				for sd in [-1, 1]:
					var sk := "b%d%s" % [i, "p" if sd < 0 else "s"]
					room.call(sk, Vector2i(n_spine + 2 + i, sd), 80.0, 70.0, LOWER_DECK, "ESCAPE PODS", 0, "rect")
					link.call(ek, sk)
			prev = ek
		room.call("sbay", Vector2i(n_spine + 2 + n_out, 0), 95.0, 85.0, 0.0, "BOW LAUNCH BAY", 0, "rect", 80.0)
		var tx: String = link.call(prev, "sbay")
		route_out.append(tx)
		route_out.append("sbay")
	elif kind == "hub":
		# v12.46 (owner: "a hub area design ... not such a big maze"): the breakout station.
		# v12.47 (owner: "Tripo space stations give you a good shell to build on"): the rooms follow the station's own
		# shape: `occ` is its top-down silhouette on a 5 x 5 grid of cells (Boarding.footprint of its GLB).
		# v12.50 (owner: "the path to the hangar is too easy, one straight path; certain ways blocked, go around, down and
		# up levels, at least 3 floors, use the other space"): the cells of the silhouette are joined as a maze (a
		# random tree, the longest of several tries between the west and east ends), every room on one of three decks
		# (UPPER / MAIN / LOWER, ramped lifts between), sealed side passages where a short cut would be, dead-end wings
		# (the security office with the lockdown console is one). The ARRIVALS dock juts out west, the HANGAR with
		# your ship east.
		if occ.size() != 25: occ = [false, false, true, false, false, false, true, true, true, false, true, true, true, true, true, false, true, true, true, false, false, false, true, false, false]
		var at := func(c: Vector2i) -> bool: return c.x >= 0 and c.x < 5 and c.y >= -2 and c.y <= 2 and bool(occ[(c.y + 2) * 5 + c.x])
		var comp := {}   # the connected cells round the middle
		var stack: Array = [Vector2i(2, 0)]
		if not at.call(Vector2i(2, 0)): occ[12] = true
		while not stack.is_empty():
			var c0: Vector2i = stack.pop_back()
			if comp.has(c0) or not at.call(c0): continue
			comp[c0] = true
			for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: stack.append(c0 + dv)
		if comp.size() < 8:   # too small a shape: a plain diamond
			comp = {}
			for c1 in [Vector2i(2, -2), Vector2i(1, -1), Vector2i(2, -1), Vector2i(3, -1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2)]: comp[c1] = true
		var cells: Array = comp.keys()
		var west: Vector2i = cells[0]
		var east: Vector2i = cells[0]
		for c2: Vector2i in cells:
			if c2.x < west.x or (c2.x == west.x and absi(c2.y) < absi(west.y)): west = c2
			if c2.x > east.x or (c2.x == east.x and absi(c2.y) < absi(east.y)): east = c2
		# a random maze over the cells; keep the try whose way from west to east is longest
		var best_par := {}
		var best_path: Array = []
		for tri in 24:
			var par := {west: west}
			var st2: Array = [west]
			while not st2.is_empty():
				var cur: Vector2i = st2.back()
				var nbs: Array = []
				for dv2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: Vector2i = cur + dv2
					if comp.has(nc) and not par.has(nc): nbs.append(nc)
				if nbs.is_empty():
					st2.pop_back()
					continue
				var pick: Vector2i = nbs[rng.randi() % nbs.size()]
				par[pick] = cur
				st2.append(pick)
			var path: Array = [east]
			while path.back() != west: path.append(par[path.back()])
			path.reverse()
			if path.size() > best_path.size():
				best_path = path
				best_par = par
		var on_path := {}
		for c3 in best_path: on_path[c3] = true
		# decks along the way: main, up, up, main, down, down, main ... (the hangar's end on the main deck)
		var pattern := [0, 0, 1, 1, 0, -1, -1, 0, 1, 1, 0, -1, -1, 0]
		var lvl := {}
		for i in best_path.size(): lvl[best_path[i]] = pattern[i % pattern.size()]
		lvl[east] = 0
		var ys := {-1: LOWER_DECK, 0: 0.0, 1: UPPER_DECK}
		var order: Array = best_path.duplicate()
		for c4: Vector2i in cells: if not on_path.has(c4): order.append(c4)
		for c5: Vector2i in order:   # the side cells: their parent's deck, or one up / down
			if lvl.has(c5): continue
			var pc: Vector2i = best_par[c5]
			var lp: int = lvl.get(pc, 0)
			lvl[c5] = clampi(lp + [0, 0, 1, -1][rng.randi() % 4], -1, 1)
		# rooms: the middle cell is the CENTRAL HUB; the side branch furthest from the way through is the SECURITY OFFICE
		var key := {}
		var depth := {}
		for c6: Vector2i in order:
			var dd := 0
			var q6: Vector2i = c6
			while not on_path.has(q6):
				q6 = best_par[q6]
				dd += 1
			depth[c6] = dd
		var sec: Vector2i = Vector2i(99, 99)
		for c7: Vector2i in cells:
			if not on_path.has(c7) and c7 != Vector2i(2, 0) and (sec == Vector2i(99, 99) or int(depth[c7]) > int(depth[sec]) or (int(depth[c7]) == int(depth[sec]) and absi(c7.x - 2) < absi(sec.x - 2))): sec = c7
		var labels_path := ["TRANSIT DECK", "CREW CONCOURSE", "MAINTENANCE BAY", "LOADING DOCK", "COMMS ROOM", "PROMENADE", "POWER ROOM", "ENGINEERING"]
		var labels_side := ["CREW QUARTERS", "MED BAY", "ARMORY", "CARGO HOLD", "MESS HALL", "WORKSHOP", "HYDROPONICS", "STORAGE", "OBSERVATION DECK", "DATA VAULT"]
		var lp_i := 0
		var ls_i := 0
		var have_cantina := false
		for c8: Vector2i in order:
			var k8 := "c%d_%d" % [c8.x, c8.y + 2]
			var lab := ""
			var g8 := 1
			var hx := rng.randf_range(92.0, 118.0)
			var hz := rng.randf_range(80.0, 100.0)
			var sh8: String = ["pillars", "oct", "cross", "hex", "split"][rng.randi() % 5]
			var hh := 0.0
			if c8 == Vector2i(2, 0):
				k8 = "reactor"
				lab = "CENTRAL HUB"
				g8 = 2 + d / 2
				hx = 150.0
				hz = 140.0
				sh8 = "ring"
				hh = 90.0
			elif c8 == east:
				k8 = "fhold"
				lab = "HANGAR CONCOURSE"
				g8 = 2
			elif c8 == sec:
				k8 = "secure"
				lab = "SECURITY OFFICE"
				g8 = 2
				sh8 = "pillars"
			elif not on_path.has(c8) and not have_cantina:
				k8 = "cantina"
				lab = "CANTINA"
				have_cantina = true
			elif on_path.has(c8):
				lab = labels_path[lp_i % labels_path.size()]
				lp_i += 1
				g8 = 1 + (1 if rng.randf() < 0.4 else 0)
			else:
				lab = labels_side[ls_i % labels_side.size()]
				ls_i += 1
			room.call(k8, c8, hx, hz, float(ys[lvl[c8]]), lab, g8, sh8, hh)
			key[c8] = k8
		# the docks, jutting out of the hull
		room.call("lbay", Vector2i(west.x - 1, west.y), 90.0, 80.0, float(ys[lvl[west]]), "ARRIVALS DECK", 0, "rect", 70.0)
		room.call("sbay", Vector2i(east.x + 1, east.y), 100.0, 90.0, 0.0, "HANGAR: YOUR SHIP", 0, "rect", 80.0)
		var tl: String = link.call("lbay", key[west])
		var tunnel := {}
		for c9: Vector2i in cells:
			if c9 == west: continue
			var t9: String = link.call(key[best_par[c9]], key[c9])
			tunnel[c9] = t9
			if lvl[c9] != lvl[best_par[c9]]:
				rooms[t9]["label"] = "LIFT %s" % ("UP" if lvl[c9] > lvl[best_par[c9]] else "DOWN")
				rooms[t9]["lift"] = true   # v12.51 (owner: "make real elevators"): a platform that carries you between decks
		var th: String = link.call("fhold", "sbay")
		# the short cuts that aren't there: sealed passages (red doors) between neighbours the maze doesn't join
		var blocked: Array = []
		var cand_n := 0   # v13.73 (owner: the CUTTER's short cuts): there is always at least one
		for c10: Vector2i in cells:
			for dv3 in [Vector2i(1, 0), Vector2i(0, 1)]:
				var o: Vector2i = c10 + dv3
				if not comp.has(o) or best_par.get(o, Vector2i(-9, -9)) == c10 or best_par.get(c10, Vector2i(-9, -9)) == o: continue
				cand_n += 1
				if rng.randf() < 0.55 or (blocked.is_empty() and cand_n >= 2):
					var tb: String = link.call(key[c10], key[o])
					rooms[tb]["label"] = "SEALED PASSAGE"
					blocked.append([key[c10], tb])
					blocked.append([key[o], tb])
		route_in = ["lbay"]
		route_out = ["lbay", tl]
		for i2 in best_path.size():
			if i2 > 0: route_out.append(tunnel[best_path[i2]])
			route_out.append(key[best_path[i2]])
		route_out.append(th)
		route_out.append("sbay")
		seal = ["-", "-"]
		esc = ["fhold", th]
		hub_blocked = blocked
		# v12.51 (owner's station plan: "that centre room, its real shape ... not Zelda rooms, but blend this too"): the
		# CENTRAL HUB is round, a ring corridor round an inner plaza and the central column; about a third of the other
		# rooms are round modules; the rest keep their cut / notched outlines
		rooms["reactor"]["poly"] = _round_poly(10)
		rooms["reactor"]["shape"] = "hubring"
		for k11 in rooms:
			if k11 == "reactor" or bool(rooms[k11]["hex"]) or str(k11) in ["lbay", "sbay"]: continue
			if rng.randf() < 0.35:
				rooms[k11]["poly"] = _round_poly(6)
				rooms[k11]["shape"] = "poly"
	else:
		# station: dock -> west spoke -> ring (round the north side) -> core; out: core -> east ring -> east spoke -> dock
		var cx := 3 + (1 if d >= 3 else 0)       # the hub's column (a longer west spoke on harder stations)
		room.call("lbay", Vector2i(0, 0), 95.0, 85.0, 0.0, "WEST DOCK", 0, "rect", 80.0)
		route_in.append("lbay")
		var prev := "lbay"
		for x in range(1, cx - 1):
			var sk := "muster" if x == 1 else "spw%d" % x
			room.call(sk, Vector2i(x, 0), rng.randf_range(90.0, 120.0) * big, rng.randf_range(80.0, 110.0), 0.0, ["SECURITY STATION", "CUSTOMS", "CARGO TRANSFER"][x % 3], 2 + d / 2, ["oct", "pillars", "cross"][rng.randi() % 3])
			route_in.append(link.call(prev, sk))
			route_in.append(sk)
			prev = sk
		var ring_names := {Vector2i(-1, 0): "WEST RING", Vector2i(-1, -1): "OFFICES", Vector2i(0, -1): "COMMAND RING", Vector2i(1, -1): "COMMUNICATIONS",
			Vector2i(1, 0): "EAST RING", Vector2i(1, 1): "MEDBAY", Vector2i(0, 1): "HYDROPONICS", Vector2i(-1, 1): "APARTMENTS"}
		var order := [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1)]
		var rk := {}
		for o in order:
			var k := "ring_%d_%d" % [o.x + 1, o.y + 1]
			if o == Vector2i(1, 0): k = "fhold"
			rk[o] = k
			var corner: bool = o.x != 0 and o.y != 0
			room.call(k, Vector2i(cx + o.x, o.y), 105.0 if corner else 120.0, 105.0 if corner else 100.0, 0.0, str(ring_names[o]), (1 + d / 2) if o != Vector2i(1, 0) else (2 + d / 2), "hex" if corner else ["oct", "pillars"][rng.randi() % 2])
		var ring_t := {}
		for i in order.size():   # the ring itself
			ring_t[i] = link.call(rk[order[i]], rk[order[(i + 1) % order.size()]])
		route_in.append(link.call(prev, rk[Vector2i(-1, 0)]))
		route_in.append_array([rk[order[0]], ring_t[0], rk[order[1]], ring_t[1], rk[order[2]]])
		room.call("reactor", Vector2i(cx, 0), 150.0, 140.0, -20.0, "STATION CORE", d + 1, "ring", 110.0)
		var tr2: String = link.call(rk[Vector2i(0, -1)], "reactor")
		seal = [tr2, "reactor"]
		route_in.append(tr2)
		route_in.append("reactor")
		var te2: String = link.call("reactor", rk[Vector2i(1, 0)])
		esc = ["reactor", te2]
		route_out = ["reactor", te2, rk[Vector2i(1, 0)]]
		# modules off the north and south of the ring (and the bridge-like command deck up north)
		var mods_n := ["HIGH-END APARTMENTS", "CORPORATE ZONE", "OBSERVATORY"]
		var mods_s := ["COMMERCIAL DISTRICT", "WORKSHOPS", "POWER REGULATOR"]
		for sd in [-1, 1]:
			var depth := 1 + (1 if d >= 2 else 0) + (1 if d >= 4 else 0)
			var pk: String = rk[Vector2i(0, sd)]
			for j in depth:
				var mk := "mod%s%d" % ["n" if sd < 0 else "s", j]
				var lab: String = (mods_n if sd < 0 else mods_s)[j % 3]
				if sd < 0 and j == depth - 1:
					mk = "bridge"
					lab = "COMMAND DECK"
				room.call(mk, Vector2i(cx, sd * (2 + j)), rng.randf_range(95.0, 125.0), rng.randf_range(85.0, 110.0), UPPER_DECK if sd < 0 else LOWER_DECK, lab, 1 + d / 2, SHAPES[rng.randi() % SHAPES.size()], 60.0 if mk == "bridge" else 0.0)
				link.call(pk, mk)
				pk = mk
			# pods off the ring's corners, outward
			for ox in [-1, 1]:
				if rng.randf() < 0.5 + d * 0.1:
					var pod := "pod%d%d" % [ox + 1, sd + 1]
					room.call(pod, Vector2i(cx + ox, sd * 2), 80.0, 75.0, UPPER_DECK if sd < 0 else LOWER_DECK, ["ESCAPE PODS", "DOCK " + ["A", "B", "C", "D"][rng.randi() % 4]][rng.randi() % 2], d / 2, "oct")
					link.call(rk[Vector2i(ox, sd)], pod)
		var br2: Array = rooms["bridge"]["r"]
		bridge_at = Vector3((float(br2[0]) + float(br2[1])) * 0.5, UPPER_DECK, (float(br2[2]) + float(br2[3])) * 0.5)
		prev = rk[Vector2i(1, 0)]
		for x in range(cx + 2, cx + 3 + d / 2):
			var ek2 := "spe%d" % x
			room.call(ek2, Vector2i(x, 0), rng.randf_range(85.0, 115.0), rng.randf_range(80.0, 100.0), 0.0, ["CARGO", "HANGAR DECK", "TRANSIT"][x % 3], 0, ["oct", "pillars", "cross"][rng.randi() % 3])
			var t3: String = link.call(prev, ek2)
			route_out.append(t3)
			route_out.append(ek2)
			prev = ek2
		var last_x := cx + 3 + d / 2
		room.call("sbay", Vector2i(last_x, 0), 95.0, 85.0, 0.0, "EAST DOCK", 0, "rect", 80.0)
		var t4: String = link.call(prev, "sbay")
		route_out.append(t4)
		route_out.append("sbay")
	_outlines(rooms, rng)
	var lb: Array = rooms["lbay"]["r"]
	var sb: Array = rooms["sbay"]["r"]
	var rr: Array = rooms["reactor"]["r"]
	var core := Vector3((float(rr[0]) + float(rr[1])) * 0.5, level["reactor"], (float(rr[2]) + float(rr[3])) * 0.5)
	return {"rooms": rooms, "start": Vector3(float(lb[0]) + 40.0, 0.0, (float(lb[2]) + float(lb[3])) * 0.5), "core": core,
		"boss": core + Vector3(0, 0, 90.0), "exit_x": float(sb[1]) - 8.0, "entry_x": float(lb[0]) + 4.0, "seal": seal, "escape": esc,
		"route_in": route_in, "route_out": route_out, "bridge_mech": bridge_at, "kind": kind,
		"info": {"name": name, "difficulty": d, "kind": kind, "rooms": rooms.size(), "blocked": hub_blocked.duplicate() if kind == "hub" else []}}

## v12.47: a station model's top-down silhouette on a 5 x 5 grid (row-major, rows north to south): a cell is in when
## at least half of its 5 x 5 sub-cells hold a triangle's middle. Also returns the model's bounds, so its shell can be
## set round the deck plan that was laid out from it. Empty when the file isn't there.
static func footprint(path: String) -> Dictionary:
	if not ResourceLoader.exists(path): return {}
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var pts := PackedVector3Array()
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null: continue
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != inst:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				for i in range(0, v.size() - 2, 3): pts.append(xf * ((v[i] + v[i + 1] + v[i + 2]) / 3.0))
			else:
				for i in range(0, idx.size() - 2, 3): pts.append(xf * ((v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0))
	inst.free()
	if pts.is_empty(): return {}
	var lo := pts[0]
	var hi := pts[0]
	for q in pts:
		lo = Vector3(minf(lo.x, q.x), minf(lo.y, q.y), minf(lo.z, q.z))
		hi = Vector3(maxf(hi.x, q.x), maxf(hi.y, q.y), maxf(hi.z, q.z))
	var F := 25
	var fine := {}
	for q in pts:
		var u := clampi(int((q.x - lo.x) / maxf(0.001, hi.x - lo.x) * F), 0, F - 1)
		var w := clampi(int((q.z - lo.z) / maxf(0.001, hi.z - lo.z) * F), 0, F - 1)
		fine[Vector2i(u, w)] = true
	var occ: Array = []
	for r in 5:
		for c in 5:
			var n := 0
			for du in 5:
				for dw in 5:
					if fine.has(Vector2i(c * 5 + du, r * 5 + dw)): n += 1
			occ.append(n >= 13)
	return {"occ": occ, "lo": lo, "hi": hi}

## v12.19 (owner: "blueprint map shapes more unique… with real shape"): every deck-plan room but the reactor gets its
## own outline: each corner square, cut, notched or rounded, by its own amount (a long cut both ends = an arrow, a
## notch = an L or T, round both ends = a capsule). Sides with a door keep their middle open; side rooms in a pair are
## mirror images; spine rooms are symmetric port/starboard like a hull. The walls in the game follow the same outline.
static func _outlines(rooms: Dictionary, rng: RandomNumberGenerator) -> void:
	var keys := rooms.keys()
	keys.sort()
	for k in keys:
		var R: Dictionary = rooms[k]
		if bool(R["hex"]) or k == "reactor" or R.has("poly"): continue
		var ds := _door_sides(rooms, k)
		var mate := ""
		if k.ends_with("p") and rooms.has(k.left(-1) + "s"): mate = k.left(-1) + "s"
		var mirror: bool = mate == "" and (k == "lbay" or k == "sbay" or k == "muster" or k == "fhold" or k.begins_with("h") or k.begins_with("e") or k.begins_with("sp"))
		if mate != "":   # a pair: the outline's doors are on facing sides
			var poly := _make_poly(rng, ds, false)
			R["poly"] = poly
			var flip := PackedVector2Array()
			for i in range(poly.size() - 1, -1, -1): flip.append(Vector2(poly[i].x, -poly[i].y))
			rooms[mate]["poly"] = flip
		else:
			R["poly"] = _make_poly(rng, ds, mirror)
		for kk in [k, mate]:
			if kk != "" and str(rooms[kk].get("shape", "")) in ["oct", "cross", "hex", "rect"]: rooms[kk]["shape"] = "poly"

## v13.560: the bridge room (and all its pieces), by the name of its model: its own name, a full-height ceiling
static func mark_bridge() -> void:
	var bridge_base := {}
	for k in ROOMS:
		if ROOMS[k].has("glb") and Data.BRIDGE_ROOMS.has(str(ROOMS[k]["glb"]).get_file().get_basename()): bridge_base[str(k)] = true
	for k in ROOMS:
		for b in bridge_base:
			if str(k) == b or str(k).begins_with(b + "_p"):
				var R: Dictionary = ROOMS[k]
				R["label"] = "BRIDGE"
				R["bridge"] = true
				if bool(R.get("low_ceil", false)):
					R.erase("low_ceil")
					R["h"] = float(R.get("h0", 42.5))
	if OS.get_environment("HL_DOORDBG") != "": print("BRIDGE rooms ", bridge_base.keys())

static var _kit_ops: Array = []
## v13.558: the room models' door openings (tools/kit: assets/ships/imperium_capital_v2/<deck>/openings.json) in world
## space, and the one a door sits in: [at, lo, hi, height], or [] when none is near
static func _kit_opening(d: Dictionary) -> Array:
	if _kit_ops.is_empty():
		var by_deck := {}
		var S := Imp2Rooms.S
		var cz := float(INFO.get("v2_cz", 0.0))
		for k in ROOMS:
			var R: Dictionary = ROOMS[k]
			if not R.has("glb") or str(k).contains("_p"): continue
			var g := str(R["glb"])
			var dk := g.get_base_dir()
			if not by_deck.has(dk):
				var fp := dk + "/openings.json"
				by_deck[dk] = JSON.parse_string(FileAccess.get_file_as_string(fp)) if FileAccess.file_exists(fp) else {}
			var mine = (by_deck[dk] as Dictionary).get(g.get_file().get_basename(), [])
			var y0 := minf(float(R["y"][0]), float(R["y"][1]))
			for o in mine:
				_kit_ops.append([float(o[0]) * S, y0, (float(o[1]) - cz) * S, float(o[2]), float(o[3]), float(o[4]) * S, float(o[5]) * S])
		if _kit_ops.is_empty(): _kit_ops.append([INF, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0])
	var ax := str(d["axis"])
	var mid := (float(d["lo"]) + float(d["hi"])) * 0.5
	var p := Vector2(float(d["at"]), mid) if ax == "x" else Vector2(mid, float(d["at"]))
	var best: Array = []
	var bd := INF
	for o in _kit_ops:
		if absf(float(o[1]) - float(d["base"])) > 12.0: continue
		var along_z: bool = absf(float(o[4])) > absf(float(o[3]))   # the wall runs along z: a door plane at x
		if along_z != (ax == "x"): continue
		var dist := p.distance_to(Vector2(float(o[0]), float(o[2])))
		if dist < bd and dist < maxf(24.0, float(o[5])):
			bd = dist
			best = o
	if best.is_empty(): return []
	var c: float = float(best[2]) if ax == "x" else float(best[0])
	return [float(best[0]) if ax == "x" else float(best[2]), c - float(best[5]) * 0.5, c + float(best[5]) * 0.5, float(best[6])]

static var _hatch := {}
## v13.549 (owner: "we don't have a door graphics"): the door picture on a sliding panel; each of the two panels shows its
## half, so the shut pair reads as one door. tint: the card / locked colour washes over the picture, it never replaces it
static func door_hatch(side: int, tint := Color(1, 1, 1, 0), variant := 0) -> Material:
	var k := "%d_%s_%d" % [side, tint.to_html(), variant]
	if not _hatch.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(Data.PANEL_DOORS[variant % Data.PANEL_DOORS.size()] if not Data.PANEL_DOORS.is_empty() else Data.PANEL_DOOR)   # v13.550: his 4 doors
		m.uv1_scale = Vector3(1.5, 2.0, 1.0)   # a BoxMesh lays its faces on a 3 x 2 sheet: half the picture per face
		m.uv1_offset = Vector3(0.5 * side, 0.0, 0.0)
		m.roughness = 0.55
		m.metallic = 0.3
		m.albedo_color = Data.DOOR_TINT   # v13.557: blue steel, so a door stands out from the warm grey walls
		if tint.a > 0.0:
			m.albedo_color = Color(1, 1, 1).lerp(tint, 0.55)
			m.emission_enabled = true
			m.emission = tint
			m.emission_energy_multiplier = 0.18
		_hatch[k] = m
	return _hatch[k]

## v13.571 (owner: "it should separate in the middle ... as it goes into the walls, like an elevator"): a door leaf's own
## material. The leaf slides sideways whole; whatever has passed its jamb is not drawn (it is "in the wall"), so the
## picture slides away and is never squashed. One per leaf (each has its own jamb): space._door_leaf sets jamb / outw.
static var _leaf_sh: Shader = null
static func door_leaf_mat(side: int, variant: int) -> ShaderMaterial:
	if _leaf_sh == null:
		_leaf_sh = Shader.new()
		_leaf_sh.code = """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.5, 2.0);
uniform vec2 uv_off = vec2(0.0);
uniform vec3 jamb = vec3(0.0);
uniform vec3 outw = vec3(0.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = UV * uv_scale + uv_off;
}
void fragment() {
	if (dot(wp - jamb, outw) > 0.0) discard;
	ALBEDO = texture(tex, UV).rgb * tint.rgb;
	ROUGHNESS = 0.55;
	METALLIC = 0.3;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _leaf_sh
	m.set_shader_parameter("tex", load(Data.PANEL_DOORS[variant % Data.PANEL_DOORS.size()] if not Data.PANEL_DOORS.is_empty() else Data.PANEL_DOOR))
	m.set_shader_parameter("tint", Data.DOOR_TINT)
	m.set_shader_parameter("uv_off", Vector2(0.5 * side, 0.0))
	return m

static func _door_sides(rooms: Dictionary, k: String) -> Dictionary:
	var r: Array = rooms[k]["r"]
	var out := {}
	if k == "lbay": out["xn"] = true
	if k == "sbay": out["xp"] = true
	for t in rooms:
		if not bool(rooms[t]["hex"]): continue
		var q: Array = rooms[t]["r"]
		if str(rooms[t]["axis"]) == "x" and float(q[2]) < float(r[3]) and float(q[3]) > float(r[2]):
			if is_equal_approx(float(q[1]), float(r[0])): out["xn"] = true
			if is_equal_approx(float(q[0]), float(r[1])): out["xp"] = true
		elif str(rooms[t]["axis"]) == "z" and float(q[0]) < float(r[1]) and float(q[1]) > float(r[0]):
			if is_equal_approx(float(q[3]), float(r[2])): out["zn"] = true
			if is_equal_approx(float(q[2]), float(r[3])): out["zp"] = true
	return out

## A room outline in -1..1 room space (x along the hull, y = z), corners in order.
static func _make_poly(rng: RandomNumberGenerator, doors: Dictionary, mirror_z: bool) -> PackedVector2Array:
	var cs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var styles := ["sq", "cut", "cut", "notch", "round", "round"]
	var same: String = styles[rng.randi() % styles.size()] if rng.randf() < 0.35 else ""
	var prm := {}
	for i in 4:
		var c: Vector2 = cs[i]
		if mirror_z and c.y > 0.0: continue
		var hd: bool = doors.has("zn" if c.y < 0 else "zp") or (mirror_z and (doors.has("zn") or doors.has("zp")))
		var vd: bool = doors.has("xn" if c.x < 0 else "xp")
		var st: String = same if same != "" else styles[rng.randi() % styles.size()]
		var amax := 0.38 if hd else (0.92 if st == "cut" else 0.7)
		var bmax := 0.38 if vd else (0.92 if st == "cut" else 0.7)
		prm[i] = [st, rng.randf_range(0.18, amax), rng.randf_range(0.18, bmax)]
	if mirror_z:
		prm[2] = prm[1]
		prm[3] = prm[0]
	var pts := PackedVector2Array()
	for i in 4:
		var c: Vector2 = cs[i]
		var st: String = prm[i][0]
		var a: float = prm[i][1]
		var b: float = prm[i][2]
		var hp := Vector2(c.x * (1.0 - a), c.y)
		var vp := Vector2(c.x, c.y * (1.0 - b))
		var inner := Vector2(c.x * (1.0 - a), c.y * (1.0 - b))
		var p1 := hp if i % 2 == 1 else vp
		var p2 := vp if i % 2 == 1 else hp
		match st:
			"sq": pts.append(c)
			"cut": pts.append_array([p1, p2])
			"notch": pts.append_array([p1, inner, p2])
			"round":
				for j in 6:
					var t := PI * 0.5 * j / 5.0
					pts.append(inner + (p1 - inner) * cos(t) + (p2 - inner) * sin(t))
	return pts

## The room's outline in world x/z (empty: a plain box).
static func outline(k: String) -> PackedVector2Array:
	var R: Dictionary = ROOMS[k]
	if not R.has("poly"): return PackedVector2Array()
	var r: Array = R["r"]
	var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	var h := Vector2((float(r[1]) - float(r[0])) * 0.5, (float(r[3]) - float(r[2])) * 0.5)
	var out := PackedVector2Array()
	for p in (R["poly"] as PackedVector2Array): out.append(c + p * h)
	return out

static func deck_name(y: float) -> String:
	if INFO.has("deck_names"):   # v13.175: a station's own decks (five, named), by the nearest floor
		var best := ""
		var bd := INF
		for dn in INFO["deck_names"]:
			var d := absf(float(dn[0]) - y)
			if d < bd:
				bd = d
				best = str(dn[1])
		return best
	return "UPPER DECK" if y > 15.0 else ("LOWER DECK" if y < -15.0 else "MAIN DECK")
## v13.175: the deck names, top deck first
static func deck_names() -> Array:
	if INFO.has("deck_names"):
		var dl: Array = (INFO["deck_names"] as Array).duplicate()
		dl.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
		return dl.map(func(d): return str(d[1]))
	return ["UPPER DECK", "MAIN DECK", "LOWER DECK"]
## the deck a built piece belongs to, by its height (a deck's walls stand up to 120 u over its floor)
static func deck_of_piece(y: float) -> String:
	if INFO.has("deck_names"):
		var best := ""
		var by := -INF
		for dn in INFO["deck_names"]:
			if float(dn[0]) <= y + 25.0 and float(dn[0]) > by:
				by = float(dn[0])
				best = str(dn[1])
		return best if best != "" else deck_name(y)
	return "UPPER DECK" if y > 62.0 else ("LOWER DECK" if y < -18.0 else "MAIN DECK")

static func rect(k: String) -> Array: return ROOMS[k]["r"]

## v13.295 (owner: "the alarm was super laggy"): a grid of which rooms touch each 40 m square, so asking "which room is
## this point in" looks at a handful of rooms, not all of them (a five-deck station has hundreds, asked thousands of
## times a frame by the camera, the guards and the floor checks). Rebuilt whenever ROOMS changes.
const GRID := 40.0
const GRID_PAD := 16.0
static var _grid := {}
static var _grid_src = null
static var _grid_n := -1
static func _grid_cells(p: Vector3) -> Array:
	if not is_same(_grid_src, ROOMS) or _grid_n != ROOMS.size():
		_grid.clear()
		_grid_src = ROOMS
		_grid_n = ROOMS.size()
		for k in ROOMS:
			var r: Array = ROOMS[k]["r"]
			for gx in range(floori((float(r[0]) - GRID_PAD) / GRID), floori((float(r[1]) + GRID_PAD) / GRID) + 1):
				for gz in range(floori((float(r[2]) - GRID_PAD) / GRID), floori((float(r[3]) + GRID_PAD) / GRID) + 1):
					var c := Vector2i(gx, gz)
					if not _grid.has(c): _grid[c] = []
					(_grid[c] as Array).append(k)
	return _grid.get(Vector2i(floori(p.x / GRID), floori(p.z / GRID)), [])

static func room_at(p: Vector3, pad := 0.0) -> String:
	var hit := ""
	var best := -INF
	var low := ""
	var lowy := INF
	for k in (_grid_cells(p) if pad > -GRID_PAD else ROOMS.keys()):
		var r: Array = ROOMS[k]["r"]
		if p.x > float(r[0]) + pad and p.x < float(r[1]) - pad and p.z > float(r[2]) + pad and p.z < float(r[3]) - pad:
			if not STACKED: return k
			var fy := minf(float(ROOMS[k]["y"][0]), float(ROOMS[k]["y"][1]))   # (v13.96: the deck under you)
			if fy <= p.y + DECK_PICK and fy > best:
				best = fy
				hit = k
			if fy < lowy:
				lowy = fy
				low = k
	return hit if hit != "" else low

const DECK_PICK := 20.0   # v13.96: a point belongs to the highest deck whose floor is at most this far above it
## v13.96: the floor of the deck a point is on (stacked ships); 0 elsewhere.
static func deck_y(p: Vector3) -> float:
	var k := room_at(p)
	return minf(float(ROOMS[k]["y"][0]), float(ROOMS[k]["y"][1])) if k != "" else 0.0

static func inside(p: Vector3, pad := 0.0) -> bool:
	return room_at(p, pad) != ""

## The deck height in a room at (x, z): flat, or sloping along a ramp.
static func floor_of(k: String, x: float, z: float) -> float:
	var R: Dictionary = ROOMS[k]
	var r: Array = R["r"]
	var ya: float = R["y"][0]
	var yb: float = R["y"][1]
	if is_equal_approx(ya, yb): return ya
	if R.has("lift"):   # v12.51: flat at each end, the platform between
		var u := x if R["axis"] == "x" else z
		var m := lift_mid(k)
		if absf(u - m) <= LIFT_HALF: return float(LIFT_Y.get(k, minf(ya, yb)))
		return ya if u < m else yb
	var t: float = clampf((x - float(r[0])) / (float(r[1]) - float(r[0])), 0.0, 1.0) if R["axis"] == "x" else clampf((z - float(r[2])) / (float(r[3]) - float(r[2])), 0.0, 1.0)
	return lerpf(ya, yb, t)

static func floor_at(p: Vector3) -> float:
	var k := room_at(p)
	if k == "": k = room_at(keep_in(p, 1.0))
	return floor_of(k, p.x, p.z) if k != "" else 0.0

static func roof_at(p: Vector3) -> float:
	var k := room_at(p)
	return floor_at(p) + (float(ROOMS[k]["h"]) if k != "" else 50.0)

## Clamp a point onto the nearest room floor (a mech that walks into a wall stays in).
static func keep_in(p: Vector3, pad := 10.0) -> Vector3:
	var kin := room_at(p, pad)
	# v13.186: on a ship with floors, a room of ANOTHER deck over the same spot doesn't count (a lower-deck guard walking
	# out past his deck's rooms was snapped up onto the main deck)
	if kin != "" and (not STACKED or absf(minf(float(ROOMS[kin]["y"][0]), float(ROOMS[kin]["y"][1])) - p.y) <= 45.0): return p
	var best := p
	var bd := INF
	for k in ROOMS:
		if STACKED and absf(minf(float(ROOMS[k]["y"][0]), float(ROOMS[k]["y"][1])) - p.y) > 45.0: continue   # (v13.96: this deck only)
		var r: Array = ROOMS[k]["r"]
		var cx := (float(r[0]) + float(r[1])) * 0.5
		var cz := (float(r[2]) + float(r[3])) * 0.5
		var q := Vector3(clampf(p.x, minf(float(r[0]) + pad, cx), maxf(float(r[1]) - pad, cx)), p.y, clampf(p.z, minf(float(r[2]) + pad, cz), maxf(float(r[3]) - pad, cz)))
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = q
	return best

## Where two rooms touch: {axis "x" (a wall of constant x) / "z", at, lo, hi, base (deck height there), h}, or {}.
static func joint(a: String, b: String) -> Dictionary:
	var A: Array = ROOMS[a]["r"]
	var B: Array = ROOMS[b]["r"]
	if STACKED and absf(float(ROOMS[a]["y"][0]) - float(ROOMS[b]["y"][0])) > 1.0: return {}   # (v13.96: another deck)
	if ROOMS[a].has("cdoors"):   # v13.597: a tabletop room: its doors are written down, two rooms side by side join nowhere else
		for d in ROOMS[a]["cdoors"]:
			if str(d[5]) == b: return {"axis": str(d[0]), "at": float(d[1]), "lo": float(d[2]), "hi": float(d[3]), "base": float(ROOMS[a]["y"][0]), "h": float(d[4]), "card": true}
		return {}
	for pair in [[A[1], B[0]], [A[0], B[1]]]:
		if absf(float(pair[0]) - float(pair[1])) < 0.5:
			var lo := maxf(float(A[2]), float(B[2]))
			var hi := minf(float(A[3]), float(B[3]))
			if hi - lo > 4.0: return {"axis": "x", "at": float(pair[0]), "lo": lo, "hi": hi, "base": floor_of(a, float(pair[0]), (lo + hi) * 0.5), "h": minf(float(ROOMS[a]["h"]), float(ROOMS[b]["h"]))}
	for pair in [[A[3], B[2]], [A[2], B[3]]]:
		if absf(float(pair[0]) - float(pair[1])) < 0.5:
			var lo := maxf(float(A[0]), float(B[0]))
			var hi := minf(float(A[1]), float(B[1]))
			if hi - lo > 4.0: return {"axis": "z", "at": float(pair[0]), "lo": lo, "hi": hi, "base": floor_of(a, (lo + hi) * 0.5, float(pair[0])), "h": minf(float(ROOMS[a]["h"]), float(ROOMS[b]["h"]))}
	return {}

static var _dcache: Array = []
static var _dcache_rooms = null
static func doors_dirty() -> void: _dcache_rooms = null
static func doors() -> Array:
	# v13.538 (owner: "it loaded forever"): worked out once per layout (it was done ~8 times per boarding: 15 s on the
	# Imperium Capital's 4000 pieces); doors_dirty() when a room's box changes
	if _dcache_rooms != null and is_same(_dcache_rooms, ROOMS) and not _dcache.is_empty(): return _dcache
	_dcache = _doors_find()
	_dcache_rooms = ROOMS
	return _dcache
## v13.654 (owner: Aurora "has access to the map, she knows what direction I'm facing, and she can say either go
## straight, go left, or go right. Or go back"): the doors to walk through from room a to room b on one deck (fewest
## rooms; [] when they are the same room or no way joins them). Each is a doors() entry.
static func route(a: String, b: String) -> Array:
	if a == b or not ROOMS.has(a) or not ROOMS.has(b): return []
	var adj := {}
	for jt in doors():
		var rr: Array = jt["rooms"]
		for pair in [[rr[0], rr[1]], [rr[1], rr[0]]]:
			if not adj.has(pair[0]): adj[pair[0]] = []
			(adj[pair[0]] as Array).append([pair[1], jt])
	var prev := {a: null}
	var q: Array = [a]
	var qi := 0
	while qi < q.size():
		var cur: String = q[qi]
		qi += 1
		if cur == b: break
		for nb in adj.get(cur, []):
			if prev.has(nb[0]): continue
			prev[nb[0]] = [cur, nb[1]]
			q.append(nb[0])
	if not prev.has(b): return []
	var out: Array = []
	var at := b
	while prev[at] != null:
		out.push_front(prev[at][1])
		at = prev[at][0]
	return out

## the middle of a doors() entry, on its floor
static func door_mid(jt: Dictionary) -> Vector3:
	var m := (float(jt["lo"]) + float(jt["hi"])) * 0.5
	return Vector3(float(jt["at"]), float(jt["base"]), m) if str(jt["axis"]) == "x" else Vector3(m, float(jt["base"]), float(jt["at"]))

static func _doors_find() -> Array:
	# v13.227: only pairs whose edges line up are tried (rooms bucketed by their edge lines): the same joints in the same
	# order as trying every pair, but a five-deck station (2000+ pieces) no longer takes seconds
	var out: Array = []
	var ks: Array = ROOMS.keys()
	var idx := {}
	var bx := {}   # round(x) of a left edge -> rooms;  bz: round(z) of a near edge -> rooms
	var bz := {}
	# v13.538: on stacked decks the buckets are per deck too (joint() never joins two decks): 5x fewer pairs to try
	var ys: Array = [0] if not STACKED else [-1, 0, 1]
	for i in ks.size():
		idx[ks[i]] = i
		var r: Array = ROOMS[ks[i]]["r"]
		var yk := int(round(float(ROOMS[ks[i]]["y"][0]))) + 4096 if STACKED else 0
		for e in [[bx, float(r[0])], [bx, float(r[1])], [bz, float(r[2])], [bz, float(r[3])]]:
			var key := int(round(float(e[1]))) * 16384 + yk
			if not (e[0] as Dictionary).has(key): (e[0] as Dictionary)[key] = []
			var lst: Array = (e[0] as Dictionary)[key]
			if lst.is_empty() or lst[lst.size() - 1] != i: lst.append(i)
	var pairs := {}
	for i in ks.size():
		var r: Array = ROOMS[ks[i]]["r"]
		var yk := int(round(float(ROOMS[ks[i]]["y"][0]))) + 4096 if STACKED else 0
		for e in [[bx, float(r[0])], [bx, float(r[1])], [bz, float(r[2])], [bz, float(r[3])]]:
			var key := int(round(float(e[1])))
			for kk in [key - 1, key, key + 1]:
				for dy in ys:
					for j in (e[0] as Dictionary).get(kk * 16384 + yk + dy, []):
						if j > i: pairs[i * 1000003 + j] = [i, j]
	var keys: Array = pairs.keys()
	keys.sort()
	for pk in keys:
		var ij: Array = pairs[pk]
		var jt := joint(ks[ij[0]], ks[ij[1]])
		if jt.is_empty(): continue
		jt["rooms"] = [ks[ij[0]], ks[ij[1]]]
		out.append(jt)
	return out

## the old way (every pair), kept for the check that the fast one finds the very same doors
static func doors_all() -> Array:
	var out: Array = []
	var ks: Array = ROOMS.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			var jt := joint(ks[i], ks[j])
			if jt.is_empty(): continue
			jt["rooms"] = [ks[i], ks[j]]
			out.append(jt)
	return out

static func is_door(d: Dictionary, pair: Array) -> bool:
	return (d["rooms"] as Array).has(pair[0]) and (d["rooms"] as Array).has(pair[1])

# ---------------------------------------------------------------- building (greybox)
static var _grid_tex: ImageTexture
## The greybox material: flat grey with a 10 m grid laid on in world space (so every surface reads its size).
## v13.265 (owner: "every ship, station and facility unique to its faction, with that faction's own texture panels"):
## a faction's wall / floor panels, drawn in code (one small picture each, laid on from all sides like the grey grid):
## its own pattern and colour. "" = the plain grey grid.
static var PANEL_FACTION := ""
const PANEL_STYLE := {
	"Unity": ["plates", Color(0.55, 0.6, 0.72), Color(0.85, 0.72, 0.35)],
	"Elyza": ["arcs", Color(0.7, 0.78, 0.7), Color(0.75, 0.68, 0.3)],
	"Imperium": ["rivets", Color(0.42, 0.4, 0.42), Color(0.7, 0.2, 0.18)],
	"Savagers": ["patched", Color(0.5, 0.4, 0.32), Color(0.7, 0.45, 0.2)],
	"Liberator": ["hazard", Color(0.5, 0.48, 0.45), Color(0.95, 0.55, 0.15)],
	"Covenant": ["hex", Color(0.5, 0.45, 0.6), Color(0.7, 0.5, 0.95)],
	"Orion": ["ribs", Color(0.55, 0.55, 0.5), Color(0.35, 0.6, 0.35)],
	"Solarion": ["chevron", Color(0.6, 0.55, 0.45), Color(0.95, 0.8, 0.35)],
	"Kaijurai": ["scales", Color(0.4, 0.3, 0.3), Color(0.8, 0.25, 0.2)],
}
static var _piece_mats := {}
## v13.542: "wall" / "wall_pilot" / "floor" / "ceiling", from the pieces cut out of the owner's sheet
static func piece_mat(kind: String, band := 0.0) -> ShaderMaterial:
	# v13.543 (owner: "four layers lying across, it should be just one full layer running across the wall"): band > 0
	# = one panel from the floor to that height (a wall's full height), cached per height
	var ck := kind + ("@%d" % int(round(band)) if band > 0.0 else "")
	if _piece_mats.has(ck): return _piece_mats[ck]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/holodeck/panels/hl_panel.gdshader")
	var path: String = {"wall": Data.PANEL_WALL, "wall_uv": Data.PANEL_WALL, "wall_pilot": Data.PANEL_WALL, "floor": Data.PANEL_FLOOR, "ceiling": Data.PANEL_CEIL, "door": Data.PANEL_DOOR}[kind]
	var t: Texture2D = load(path)
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("aspect", float(t.get_width()) / float(t.get_height()))
	m.set_shader_parameter("mode", 0 if kind.begins_with("wall") or kind == "door" else (1 if kind == "floor" else 2))
	if kind.begins_with("wall"):   # v13.543: the odd other panel
		var na := 0
		for ai in Data.PANEL_WALL_ALTS.size():
			if ResourceLoader.exists(Data.PANEL_WALL_ALTS[ai]):
				m.set_shader_parameter("alt%d" % (na + 1), load(Data.PANEL_WALL_ALTS[ai]))
				na += 1
		m.set_shader_parameter("alts", na)
		m.set_shader_parameter("alt_chance", Data.PANEL_ALT_CHANCE)
	m.set_shader_parameter("band_h", Data.PANEL_BAND_PILOT if kind == "wall_pilot" else Data.PANEL_BAND_MECH)
	m.set_shader_parameter("tile", Data.PANEL_FLOOR_TILE if kind == "floor" else Data.PANEL_CEIL_TILE)
	m.set_shader_parameter("tint", Color(0.72, 0.73, 0.76) if kind == "floor" else (Color(0.6, 0.6, 0.63) if kind == "ceiling" else Color(0.95, 0.95, 0.95)))
	if band > 0.0: m.set_shader_parameter("band_h", band)
	m.set_shader_parameter("use_uv", kind == "wall_uv")   # v13.548: room models carry the run of the wall in their UV
	var at: Array = Data.PANEL_WALL_ATLAS if kind.begins_with("wall") else (Data.PANEL_CEIL_ATLAS if kind == "ceiling" else [])
	if not at.is_empty() and ResourceLoader.exists(str(at[0])):   # v13.550: the owner's sheet as an atlas
		m.set_shader_parameter("atlas", load(str(at[0])))
		m.set_shader_parameter("atlas_cols", int(at[1]))
		m.set_shader_parameter("atlas_rows", int(at[2]))
		m.set_shader_parameter("aspect", 1.0)   # his panels are square
		m.set_shader_parameter("tint", Color(1, 1, 1))
	_piece_mats[ck] = m
	return m

static var _sheet_mats := {}
## v13.541: the owner's panel sheet, laid on in world space from every side (ceilings a shade darker)
static func sheet_mat(ceiling := false) -> StandardMaterial3D:
	if _sheet_mats.has(ceiling): return _sheet_mats[ceiling]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(Data.WALL_SHEET)
	m.albedo_color = Color(0.62, 0.62, 0.64) if ceiling else Color(0.95, 0.95, 0.95)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / Data.WALL_SHEET_SIZE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.62
	m.metallic = 0.3
	_sheet_mats[ceiling] = m
	return m

static var _panel_tex := {}
static func panel_mat(fac: String, floor_: bool) -> StandardMaterial3D:
	if not floor_ and Data.WALL_SHEET != "" and ResourceLoader.exists(Data.WALL_SHEET): return sheet_mat()   # v13.541 (v13.542: build's walls use piece_mat)
	var st: Array = PANEL_STYLE.get(fac, ["plates", Color(0.5, 0.5, 0.52), Color(0.4, 0.75, 1.0)])
	var key := "%s|%s" % [st[0], floor_]
	key = "%s|%s" % [fac, floor_]
	if not _panel_tex.has(key): _panel_tex[key] = _panel_image(str(st[0]), floor_, st[1], st[2])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.78, 0.78) if floor_ else Color.WHITE
	m.albedo_texture = _panel_tex[key]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / (16.0 if floor_ else 20.0)
	m.roughness = 0.7
	m.metallic = 0.25
	return m

## One 128 px panel picture, white-ish with darker seams (the material's colour tints it); the accent stripes are kept
## light so the faction colour reads on them.
static func _panel_image(style: String, floor_: bool, base := Color(0.5, 0.5, 0.52), accent := Color(0.4, 0.75, 1.0)) -> ImageTexture:
	var S := 128
	var img := Image.create(S, S, true, Image.FORMAT_RGB8)
	var seam := Color(0.42, 0.42, 0.44)
	for y in S:
		for x in S:
			var v := 1.0
			var u := float(x) / S
			var w := float(y) / S
			match style:
				"plates":   # big clean plates, thin seams, a small inset
					if x % 64 < 2 or y % 64 < 2: v = 0.42
					elif (x % 64 > 8 and x % 64 < 56) and (y % 64 == 8 or y % 64 == 55): v = 0.8
				"arcs":   # flowing arcs
					var a := fmod(sqrt(pow(u - 0.5, 2.0) + pow(w + 0.3, 2.0)) * 6.0, 1.0)
					v = 0.45 if a < 0.04 else (0.95 if a < 0.5 else 1.0)
				"rivets":   # heavy plates with rivets at the corners
					if x % 32 < 3 or y % 64 < 3: v = 0.38
					elif Vector2(x % 32 - 7, y % 64 - 7).length() < 2.5 or Vector2(x % 32 - 25, y % 64 - 7).length() < 2.5: v = 0.55
				"patched":   # mismatched patches
					var px := int(x / 40)
					var py := int(y / 28 + (px % 2) * 0.5)
					v = 0.78 + 0.22 * fmod(float(px * 7 + py * 13) * 0.37, 1.0)
					if x % 40 < 2 or (y + (px % 2) * 14) % 28 < 2: v = 0.4
				"hazard":   # plates, a band of hazard stripes along the bottom
					if y > 100 and ((x + y) / 12) % 2 == 0: v = 0.55
					elif x % 64 < 2 or y % 64 < 2: v = 0.42
				"hex":   # hex cells
					var q := Vector2(u * 6.0, w * 6.0 * 1.1547)
					var r := Vector2(fmod(q.x + (0.5 if int(q.y) % 2 == 1 else 0.0), 1.0) - 0.5, fmod(q.y, 1.0) - 0.5)
					v = 0.45 if absf(r.x) > 0.44 or absf(r.y) > 0.44 else 1.0
				"ribs":   # upright ribs
					v = 0.5 if x % 16 < 3 else (0.85 if x % 16 < 5 else 1.0)
					if y % 64 < 2: v = 0.45
				"chevron":   # chevrons
					v = 0.55 if (absi(x % 32 - 16) + y) % 24 < 3 else 1.0
				"scales":   # scales
					var c := Vector2(fmod(u * 8.0, 1.0) - 0.5, fmod(w * 8.0 + (0.5 if int(u * 8.0) % 2 == 1 else 0.0), 1.0))
					v = 0.5 if absf(c.length() - 0.5) < 0.06 else 0.95
			if floor_: v = lerpf(v, 0.85, 0.35)   # (the floor quieter than the walls)
			var c := Color(base.r * v, base.g * v, base.b * v)
			# the faction's accent: a trim line along each wall panel (the floor: a thin inlay), hazard stripes in it
			var trim: bool = (y % 64 >= 28 and y % 64 < 31) if not floor_ else (x % 64 >= 31 and x % 64 < 33 and y % 16 < 8)
			if style == "hazard" and y > 100 and ((x + y) / 12) % 2 == 0: trim = true
			if trim and v > 0.5: c = accent * (0.85 if floor_ else 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func grey(col: Color) -> StandardMaterial3D:
	if _grid_tex == null:
		var s := 64
		var img := Image.create(s, s, true, Image.FORMAT_RGB8)
		for y in s:
			for x in s:
				var line: bool = x < 2 or y < 2 or (x >= s / 2 - 1 and x <= s / 2) or (y >= s / 2 - 1 and y <= s / 2)
				img.set_pixel(x, y, Color(0.62, 0.62, 0.64) if line else Color(1, 1, 1))
		img.generate_mipmaps()
		_grid_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _grid_tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 20.0   # (one texture = 20 m: a line every 10 m)
	m.roughness = 0.85
	return m

## Build every area, its doors, lights and the reactor pit under `root`. Returns {"boxes": the solid walls,
## "doors": [{rooms, axis, at, lo, hi, base, h, panels, box, center, open, locked, sealed}], "alarm": the lamps,
## "path": the exit lights}.
## v13.227: deck_y (a ship / station with floors): build only the rooms on that deck (the others are built when you ride
## a lift to them); INF builds them all, as before.
## v13.397: the angled / inner walls of shaped rooms as true line walls ([holder, a, b, y0, y1], x/z), filled by build.
static var _segs_out: Array = []
static var KIT := false   # v13.398: this deck is dressed with the Kenney station kit (KitDress)
static func build(root: Node3D, tint: Color, deck_y := INF) -> Dictionary:
	var boxes: Array = []
	_segs_out = []
	if INFO.has("v2_cz"): mark_bridge()   # v13.560
	var wall_m: Material = (grey(Color(0.44, 0.45, 0.48)) if PANEL_FACTION == "" else panel_mat(PANEL_FACTION, false)) if not ResourceLoader.exists(Data.WALL_SHEET) else piece_mat("wall")   # v13.541/542: the owner's wall panel everywhere
	var deck_m := grey(Color(0.36, 0.37, 0.4)) if PANEL_FACTION == "" else panel_mat(PANEL_FACTION, true)
	var roof_m := grey(Color(0.22, 0.23, 0.26))
	var trim := ShipFactory.mat(tint.lerp(Color(0.3, 0.8, 1.0), 0.5) * 0.55, true)   # (a dim coloured glow: pure white strips glared)
	var door_m := grey(Color(0.62, 0.58, 0.48))
	var lamps: Array = []
	var lifts := {}
	var dl := doors()
	var only := deck_y != INF and STACKED
	var on_deck := func(k) -> bool: return not only or absf(minf(float(ROOMS[k]["y"][0]), float(ROOMS[k]["y"][1])) - deck_y) < 1.0
	if only: dl = dl.filter(func(d): return on_deck.call(d["rooms"][0]) and on_deck.call(d["rooms"][1]))
	var by_room := {}   # v13.227: each room's doors (not every door tried on every wall)
	for d in dl:
		for rk in d["rooms"]:
			if not by_room.has(rk): by_room[rk] = []
			(by_room[rk] as Array).append(d)
	var shaft_lo := {}   # v13.96: a lift car's roof / floor left open, so the shaft runs from deck to deck
	var shaft_hi := {}
	if STACKED:
		for e in (INFO["fleet"] as Dictionary).get("elev", []):
			var ks: Array = (e["rooms"] as Array).filter(func(k): return ROOMS.has(k))
			ks.sort_custom(func(a, b): return float(ROOMS[a]["y"][0]) < float(ROOMS[b]["y"][0]))
			for i in ks.size():   # (v13.175: every stop but the top has its roof open, every stop but the bottom its floor)
				if i < ks.size() - 1: shaft_lo[ks[i]] = true
				if i > 0: shaft_hi[ks[i]] = true
	for k in ROOMS:
		if only and not on_deck.call(k): continue
		var R: Dictionary = ROOMS[k]
		var c0 := root.get_child_count()   # v13.233: every piece knows its room (a station draws only the rooms round you)
		var r: Array = R["r"]
		var x0: float = r[0]
		var x1: float = r[1]
		var z0: float = r[2]
		var z1: float = r[3]
		var h: float = R["h"]
		var ylo: float = minf(float(R["y"][0]), float(R["y"][1]))
		var yhi: float = maxf(float(R["y"][0]), float(R["y"][1]))
		if R.has("card"):   # v13.597: a finished room of the tabletop: its own piece, its own solids, nothing of ours
			CardRooms.build(root, boxes, _segs_out, k, R)
			continue
		if R.has("lift"): _lift_build(root, k, deck_m, roof_m, trim, lifts)
		else:
			if not shaft_hi.has(k): _ramp(root, k, -WALL, deck_m)   # the deck (sloping on a ramp)
			if not shaft_lo.has(k): _ramp(root, k, h, roof_m)       # the roof, the same height over it
		for side in [["x", x0, z0, z1, -1.0], ["x", x1, z0, z1, 1.0], ["z", z0, x0, x1, -1.0], ["z", z1, x0, x1, 1.0]]:
			if k == "lbay" and side[0] == "x" and is_equal_approx(float(side[1]), x0): continue   # the port bay's open side (in)
			if k == "sbay" and side[0] == "x" and is_equal_approx(float(side[1]), x1) and not INFO.has("fleet"): continue   # the starboard bay's open side (out) (v13.92: a fleet ship's bay is closed: you leave by reaching it)
			var cuts: Array = []
			for d in by_room.get(k, []):
				if d["axis"] != side[0] or absf(float(d["at"]) - float(side[1])) > 0.5: continue
				cuts.append([float(d["lo"]), float(d["hi"])])
			cuts.sort_custom(func(a, b): return a[0] < b[0])
			var at := float(side[2])
			for c in cuts + [[float(side[3]), float(side[3])]]:
				if float(c[0]) - at > 0.5: _wall(root, boxes, side, at, float(c[0]), ylo, yhi + h, h, bool(R["hex"]) or str(R.get("shape", "")) == "hex", wall_m, str(R.get("xsec", "hex")), minf(x1 - x0, z1 - z0) * 0.5)
				at = maxf(at, float(c[1]))
		if R.has("v2"):   # v13.524: the Imperium Capital v2 kit rooms: the room's GLB shows it; the bare panels go (their collision stays)
			for ci in range(c0, root.get_child_count()):
				var ch := root.get_child(ci)
				if ch is MeshInstance3D:
					# v13.543 (owner: "I haven't been able to get past that floor that's black"): the deck stays (the
					# owner's floor plates, just under the model's own floor) so doorways and gaps between the
					# models aren't a black hole
					if (ch as MeshInstance3D).material_override == deck_m:
						(ch as MeshInstance3D).material_override = piece_mat("floor")
						(ch as Node3D).position.y -= 0.35
					else: ch.queue_free()
			if bool(R.get("low_ceil", false)):   # v13.541: a pilot room's ceiling at people height (this piece's part of it)
				var cm := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(x1 - x0, 1.0, z1 - z0)
				cm.mesh = pm
				cm.material_override = piece_mat("ceiling")
				cm.position = Vector3((x0 + x1) * 0.5, ylo + h + 0.5, (z0 + z1) * 0.5)
				cm.name = "LowCeiling"
				cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(cm)
			if R.has("glb"): Imp2Rooms.place(root, k, R)
			for ci in range(c0, root.get_child_count()): root.get_child(ci).set_meta("room", k)
			continue
		_shape(root, boxes, R, wall_m, trim, by_room.get(k, []))   # v11.96: pillars, corner blocks, a dividing ridge, a central column
		# light strips along the long walls, a glow line down the deck
		var long_z: bool = (z1 - z0) >= (x1 - x0)
		if long_z:
			for sx in [x0 + 1.0, x1 - 1.0]:
				_slab(root, Vector3(sx - 0.4, ylo + h * 0.16, z0 + 6), Vector3(sx + 0.4, ylo + h * 0.16 + 0.7, z1 - 6), trim, null)
			if not R.has("lift"): _ramp_strip(root, k, trim)
		else:
			for sz in [z0 + 1.0, z1 - 1.0]:
				_slab(root, Vector3(x0 + 6, ylo + h * 0.16, sz - 0.4), Vector3(x1 - 6, ylo + h * 0.16 + 0.7, sz + 0.4), trim, null)
			if not R.has("lift"): _ramp_strip(root, k, trim)
		# lamps: one every ~100 m (tunnels: down the middle)
		var nx := maxi(1, int(round((x1 - x0) / 110.0)))
		var nz := maxi(1, int(round((z1 - z0) / 110.0)))
		for ix in nx:
			for iz in nz:
				var lx := x0 + (x1 - x0) * (ix + 0.5) / nx
				var lz := z0 + (z1 - z0) * (iz + 0.5) / nz
				var fy := floor_of(k, lx, lz)
				_slab(root, Vector3(lx - 6, fy + h - 0.8, lz - 6), Vector3(lx + 6, fy + h - 0.2, lz + 6), trim, null)
				if bool(INFO.get("station", false)): continue   # v13.187: a station's ~1500 lamps blacked out phones: lit by the deck light instead
				var lamp := OmniLight3D.new()
				lamp.position = Vector3(lx, fy + h * 0.55, lz)   # (low enough not to burn the roof white)
				lamp.omni_range = 150.0
				lamp.light_energy = 1.15
				lamp.light_color = Color(1, 0.96, 0.9).lerp(tint, 0.0 if KIT else 0.12)   # (v13.399: a kit deck's lamps white: the faction tint turned it purple)
				root.add_child(lamp)
				lamps.append(lamp)
		if KIT and not R.has("lift"):   # v13.398 (owner: "big walls, big rooms ... a bunch of cardboard boxes"): Kenney's station kit instead of the bare panels
			var ol := outline_of(R)   # (only the wall panels on the room's outline go, and the low light strips: pillars and columns inside stay, the deck stays under the tiles)
			for ci in range(c0, root.get_child_count()):
				var ch := root.get_child(ci)
				if not (ch is MeshInstance3D): continue
				var mi := ch as MeshInstance3D
				var bb := mi.transform * mi.get_aabb()
				var cxz := Vector2(bb.get_center().x, bb.get_center().z)
				if mi.material_override == trim and bb.get_center().y < ylo + h * 0.5: mi.queue_free()
				elif mi.material_override == deck_m: mi.material_override = KitDress.mat("deck_mech" if KitDress.skin() == "imperial" and str(R.get("kind", "")) != "pilot" else "deck")   # v13.399: the Odyssey 2 look (a dark shiny deck, a light roof); v13.410: mech-size Imperial sheets
				elif mi.material_override == roof_m: mi.material_override = KitDress.mat("ceil_mech" if KitDress.skin() == "imperial" and str(R.get("kind", "")) != "pilot" else "ceil")
				elif mi.material_override == wall_m:
					var near := INF
					for i in ol.size():
						near = minf(near, cxz.distance_to(Geometry2D.get_closest_point_to_segment(cxz, ol[i], ol[(i + 1) % ol.size()])))
					if R.has("flow") or near < WALL * 3.0 or not Geometry2D.is_point_in_polygon(cxz, ol): mi.queue_free()   # (a hall has no pillars: all its slanted panels go)
					else:   # v13.404: the pillars and columns that stay wear the room's panel art too (they read as bare white boxes)
						var pil := str(R.get("kind", "")) == "pilot"
						var rt := KitDress.room_type(str(R.get("label", "")))
						if pil and rt == "other": rt = "pilot"
						mi.material_override = KitDress.wall_mat(rt, Data.KIT_TILE_PILOT if pil else Data.KIT_TILE_MECH)
			if not (Data.SYN_SHRINK and KitDress.shrink(root, boxes, k, R, by_room.get(k, []))): pass   # v13.405: Syndrome-sized pilot rooms
			KitDress.dress(root, boxes, k, R, by_room.get(k, []))
		for ci in range(c0, root.get_child_count()): root.get_child(ci).set_meta("room", k)
		# v13.568 (owner: "as I enter the door the floor is flickering ... that graphic is sitting right on top of the
		# floor"): a doorway piece's deck lay in the same plane as the room models' floors: it sits a hair proud, like a sill
		if INFO.has("v2_cz") and bool(R.get("conn", false)) and Data.V2_SILL_LIFT > 0.0:
			var fy := float(R["y"][0])
			for ci in range(c0, root.get_child_count()):
				var sm := root.get_child(ci) as MeshInstance3D
				if sm == null: continue
				var sb2: AABB = sm.transform * sm.get_aabb()
				if sb2.size.y <= WALL * 2.0 + 0.01 and absf(sb2.end.y - fy) < 0.05: sm.position.y += Data.V2_SILL_LIFT
	# the doors: two panels meeting in the middle that slide apart into the wall
	var out_doors: Array = []
	# v13.568 (owner: the little door slabs standing beside the big door): a doorway piece that touches several box
	# pieces of one room gets ONE door there, the widest; the slivers beside it are plain openings
	var widest := {}
	for d in dl:
		for ri in 2:
			if bool(ROOMS[d["rooms"][ri]].get("conn", false)):
				var wk := "%s|%s" % [str(d["rooms"][ri]), ShipMap3D.room_base(str(d["rooms"][1 - ri]))]
				widest[wk] = maxf(float(widest.get(wk, 0.0)), float(d["hi"]) - float(d["lo"]))
	for d in dl:
		if open_joint(d): continue   # (v13.89: a hallway running on, or a connector's hallway side: an opening, no door)
		var sliver := false
		for ri in 2:
			if bool(ROOMS[d["rooms"][ri]].get("conn", false)) and INFO.has("v2_cz"):
				if float(d["hi"]) - float(d["lo"]) < float(widest.get("%s|%s" % [str(d["rooms"][ri]), ShipMap3D.room_base(str(d["rooms"][1 - ri]))], 0.0)) - 0.5: sliver = true
		if sliver: continue
		var w: float = float(d["hi"]) - float(d["lo"])
		var h2: float = float(d["h"]) - 2.0
		var mid: float = (float(d["lo"]) + float(d["hi"])) * 0.5
		if INFO.has("v2_cz"):   # v13.558 (owner: "the door should fit in the square cutout"): the leaves fill the room model's own opening
			var op := _kit_opening(d)
			if not op.is_empty():
				d["at"] = op[0]
				d["lo"] = op[1]
				d["hi"] = op[2]
				w = op[2] - op[1]
				h2 = op[3]
			else:
				h2 = minf(h2, (Data.KIT_DOOR_H_MECH if w / Imp2Rooms.S >= 10.0 else Data.KIT_DOOR_H_PILOT) * Imp2Rooms.S)
		var thick := WALL * 0.8
		if bool(d.get("card", false)):   # v13.597: the leaves fill the piece's own frame
			h2 = float(d["h"]) + 0.2
			thick = 1.0
		var base: float = d["base"]
		var panels: Array = []
		for sgn in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(thick, h2, w * 0.5) if d["axis"] == "x" else Vector3(w * 0.5, h2, thick)
			mi.mesh = bm
			var dv: int = absi(hash(str(d.get("rooms", "")) + str(d["at"]))) % 4
			mi.set_meta("door_v", dv)
			mi.material_override = (door_leaf_mat(0 if sgn < 0.0 else 1, dv) if Data.DOOR_POCKET else door_hatch(0 if sgn < 0.0 else 1, Color(1, 1, 1, 0), dv)) if Data.PANEL_DOOR != "" else door_m   # v13.549: the door picture, half on each panel; v13.571: its own sliding material
			if mi.material_override is ShaderMaterial: mi.set_meta("hatch_side", 0 if sgn < 0.0 else 1)   # (a picture door: it keeps its picture when locked)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var stripe := MeshInstance3D.new()   # green: it will open; red: locked / sealed (the space code sets it)
			var sb := BoxMesh.new()
			var sth := 2.0 if not bool(d.get("card", false)) else 0.3   # (v13.597: a thin light bar on a people-size door)
			sb.size = Vector3(thick * 1.25, sth, w * 0.5 - 2.0) if d["axis"] == "x" else Vector3(w * 0.5 - 2.0, sth, thick * 1.25)
			stripe.mesh = sb
			stripe.position = Vector3(0, h2 * 0.1, 0)
			stripe.material_override = ShipFactory.mat(Color(0.3, 1.0, 0.45), true)
			stripe.name = "Stripe"
			mi.add_child(stripe)
			var closed_at := Vector3(float(d["at"]), base + h2 * 0.5, mid + sgn * w * 0.25) if d["axis"] == "x" else Vector3(mid + sgn * w * 0.25, base + h2 * 0.5, float(d["at"]))
			mi.position = closed_at
			mi.set_meta("closed_at", closed_at)
			mi.set_meta("open_off", (Vector3(0, 0, sgn * w * 0.5) if d["axis"] == "x" else Vector3(sgn * w * 0.5, 0, 0)))
			mi.set_meta("rooms", d["rooms"])
			root.add_child(mi)
			panels.append(mi)
		var a := Vector3(float(d["at"]) - WALL * 0.5, base, float(d["lo"])) if d["axis"] == "x" else Vector3(float(d["lo"]), base, float(d["at"]) - WALL * 0.5)
		if bool(d.get("card", false)): h2 = 60.0   # (a shut door stops a shot and a look at any height, like the walls)
		var b := Vector3(float(d["at"]) + WALL * 0.5, base + h2, float(d["hi"])) if d["axis"] == "x" else Vector3(float(d["hi"]), base + h2, float(d["at"]) + WALL * 0.5)
		d["panels"] = panels
		d["box"] = [root, AABB(a, b - a)]
		d["center"] = Vector3(float(d["at"]), base, mid) if d["axis"] == "x" else Vector3(mid, base, float(d["at"]))
		d["open"] = 0.0
		d["locked"] = is_door(d, ESCAPE_DOOR)
		d["sealed"] = false
		out_doors.append(d)
	# the reactor's pit ring
	for a in (0 if KIND == "hub" else 16):
		var ang := TAU * float(a) / 16.0
		var c := CORE_AT + Vector3(cos(ang), 0, sin(ang)) * (CORE_SHIELD_R + 14.0)
		_slab(root, c + Vector3(-4, 0, -4), c + Vector3(4, 14, 4), wall_m, null)
	# the way out, lit on the deck once the reactor blows (hidden until then)
	var path := Node3D.new()
	path.name = "ExitPath"
	path.visible = false
	root.add_child(path)
	var green := ShipFactory.mat(Color(0.3, 1.0, 0.45), true)
	var prev := START_AT if KIND == "hub" else CORE_AT
	for k in ROUTE_OUT.slice(1):
		var r: Array = ROOMS[k]["r"]
		var c := Vector3((float(r[0]) + float(r[1])) * 0.5, 0, (float(r[2]) + float(r[3])) * 0.5)
		var n := int(prev.distance_to(c) / 16.0)
		for i in n:
			var p := prev.lerp(c, (i + 0.5) / float(maxi(n, 1)))
			p.y = floor_at(p) + 0.3
			var bm := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = Vector3(5, 0.4, 5)
			bm.mesh = bx
			bm.material_override = green
			bm.position = p
			path.add_child(bm)
		prev = c
	# v13.545 (owner: "you still have like four images stacked on top of each other ... the wallpaper, it's one solid
	# image from top to bottom"): every built wall gets one panel from its foot to its top (its own height)
	if wall_m is ShaderMaterial:
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).material_override == wall_m:
				var hh := (mi as MeshInstance3D).get_aabb().size.y * absf((mi as Node3D).scale.y)
				if hh > 4.0: (mi as MeshInstance3D).material_override = piece_mat("wall", hh)
	return {"boxes": boxes, "doors": out_doors, "alarm": lamps, "path": path, "lifts": lifts, "segs": _segs_out.duplicate()}

## a lift passage: its two decks, the shaft face between them, the roof over the higher one, and the platform
static func _lift_build(root: Node3D, k: String, deck_m: Material, roof_m: Material, trim: Material, lifts: Dictionary) -> void:
	var R: Dictionary = ROOMS[k]
	var r: Array = R["r"]
	var ax: bool = R["axis"] == "x"
	var ya: float = float(R["y"][0])
	var yb: float = float(R["y"][1])
	var m := lift_mid(k)
	var lo := minf(ya, yb)
	var hi := maxf(ya, yb)
	var h: float = R["h"]
	var a0: float = float(r[0]) if ax else float(r[2])
	var a1: float = float(r[1]) if ax else float(r[3])
	var w0: float = float(r[2]) if ax else float(r[0])
	var w1: float = float(r[3]) if ax else float(r[1])
	var P := func(u: float, yy: float, w: float) -> Vector3: return Vector3(u, yy, w) if ax else Vector3(w, yy, u)
	var slab := func(u0: float, u1: float, y0: float, y1: float, mat: Material) -> void:
		var pa: Vector3 = P.call(u0, y0, w0)
		var pb: Vector3 = P.call(u1, y1, w1)
		_slab(root, Vector3(minf(pa.x, pb.x), minf(pa.y, pb.y), minf(pa.z, pb.z)), Vector3(maxf(pa.x, pb.x), maxf(pa.y, pb.y), maxf(pa.z, pb.z)), mat, null)
	slab.call(a0, m - LIFT_HALF, ya - WALL, ya, deck_m)       # the deck at the start end
	slab.call(m + LIFT_HALF, a1, yb - WALL, yb, deck_m)       # the deck at the far end
	slab.call(m - LIFT_HALF, m + LIFT_HALF, lo - WALL * 2.0, lo - WALL, deck_m)   # the shaft's floor
	var hi_side := 1.0 if yb > ya else -1.0                    # the higher deck's edge: a wall face down to the lower one
	var fu := m + LIFT_HALF * hi_side
	slab.call(minf(fu, fu + hi_side * WALL), maxf(fu, fu + hi_side * WALL), lo - WALL, hi, deck_m)
	slab.call(a0, a1, hi + h, hi + h + WALL, roof_m)          # the roof, over the higher deck
	# the platform: a deck plate with a glowing rim and caution bars
	var plat := Node3D.new()
	plat.name = "Lift_%s" % k
	root.add_child(plat)
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	var wd := (w1 - w0) - 6.0
	pm.size = Vector3(LIFT_HALF * 2.0 - 2.0, 1.6, wd) if ax else Vector3(wd, 1.6, LIFT_HALF * 2.0 - 2.0)
	plate.mesh = pm
	plate.material_override = grey(Color(0.5, 0.48, 0.42))
	plate.position = Vector3(0, -0.8, 0)
	plat.add_child(plate)
	for sd in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(1.2, 0.5, wd) if ax else Vector3(wd, 0.5, 1.2)
		bar.mesh = bb
		bar.material_override = ShipFactory.mat(Color(1.0, 0.75, 0.2), true)
		bar.position = Vector3(sd * (LIFT_HALF - 2.0), 0.2, 0) if ax else Vector3(0, 0.2, sd * (LIFT_HALF - 2.0))
		plat.add_child(bar)
	plat.position = P.call(m, lo, (w0 + w1) * 0.5)
	lifts[k] = plat

## One wall run (from a to b along the side). Tunnels lean: a vertical foot, a panel leaning OUT to the widest point,
## then one leaning back IN to the roof (a hexagon). The solid part is the floor-width wall (mechs walk on the deck).
## v11.96: what makes a facility hall more than a box (inside its rect; the solid parts are collision boxes too).
## oct: chamfered corners; pillars: four hexagonal columns; cross: four corner blocks leave a + of walkway (the doors are
## mid-wall); split: a waist-high ridge across the middle with a gap (cover); ring: a column in the middle to circle.
static func _shape(root: Node3D, boxes: Array, R: Dictionary, m: Material, trim: Material, dl: Array = []) -> void:
	if R.has("poly"): _poly_walls(root, boxes, R, m, trim, dl)
	var sh := str(R.get("shape", ""))
	if sh == "" or sh == "rect" or sh == "hex" or sh == "poly": return
	var r: Array = R["r"]
	var x0: float = r[0]
	var x1: float = r[1]
	var z0: float = r[2]
	var z1: float = r[3]
	var y: float = float(R["y"][0])
	var h: float = R["h"]
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var hx := (x1 - x0) * 0.5
	var hz := (z1 - z0) * 0.5
	match sh:
		"oct":
			var c := minf(hx, hz) * 0.42
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var mi := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(c * 1.42, h, WALL * 1.5)
					mi.mesh = bm
					mi.material_override = m
					mi.position = Vector3(cx + sx * (hx - c * 0.5), y + h * 0.5, cz + sz * (hz - c * 0.5))
					mi.rotation.y = PI * 0.25 * (1.0 if sx * sz > 0.0 else -1.0)
					root.add_child(mi)
					boxes.append([root, AABB(Vector3(cx + sx * hx - (c * 0.55 if sx > 0 else 0.0), y, cz + sz * hz - (c * 0.55 if sz > 0 else 0.0)), Vector3(c * 0.55, h, c * 0.55))])
		"pillars":
			for sx in [-0.5, 0.5]:
				for sz in [-0.5, 0.5]:
					var col := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.radial_segments = 6
					cm.top_radius = minf(hx, hz) * 0.12
					cm.bottom_radius = cm.top_radius * 1.25
					cm.height = h
					col.mesh = cm
					col.material_override = m
					col.position = Vector3(cx + sx * hx, y + h * 0.5, cz + sz * hz)
					root.add_child(col)
					var pr := cm.bottom_radius
					boxes.append([root, AABB(col.position - Vector3(pr * 0.85, h * 0.5, pr * 0.85), Vector3(pr * 1.7, h, pr * 1.7))])
		"cross":
			var bx := hx * 0.38
			var bz := hz * 0.38
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var a := Vector3(cx + sx * hx - (bx if sx > 0 else 0.0), y, cz + sz * hz - (bz if sz > 0 else 0.0))
					boxes.append(_slab(root, a, a + Vector3(bx, h * 0.6, bz), m, root))
		"split":
			var gap := minf(hx, hz) * 0.25
			if hx >= hz:
				boxes.append(_slab(root, Vector3(cx - 3, y, z0 + 10), Vector3(cx + 3, y + 9, cz - gap), m, root))
				boxes.append(_slab(root, Vector3(cx - 3, y, cz + gap), Vector3(cx + 3, y + 9, z1 - 10), m, root))
			else:
				boxes.append(_slab(root, Vector3(x0 + 10, y, cz - 3), Vector3(cx - gap, y + 9, cz + 3), m, root))
				boxes.append(_slab(root, Vector3(cx + gap, y, cz - 3), Vector3(x1 - 10, y + 9, cz + 3), m, root))
		"hubring":   # v12.51: the round hub: the central column, an inner ring wall (ways in on the diagonals, so you walk the
			# ring corridor round from the doors), short radial walls making alcoves along the outer wall
			var rmin := minf(hx, hz)
			var col := rmin * 0.24
			var cc := MeshInstance3D.new()
			var ccm := CylinderMesh.new()
			ccm.radial_segments = 16
			ccm.top_radius = col
			ccm.bottom_radius = col * 1.15
			ccm.height = h
			cc.mesh = ccm
			cc.material_override = m
			cc.position = Vector3(cx, y + h * 0.5, cz)
			root.add_child(cc)
			boxes.append([root, AABB(Vector3(cx - col * 0.85, y, cz - col * 0.85), Vector3(col * 1.7, h, col * 1.7))])
			_slab(root, Vector3(cx - col - 1.0, y + h * 0.4, cz - 0.5), Vector3(cx + col + 1.0, y + h * 0.4 + 0.8, cz + 0.5), trim, null)
			var ring_r := rmin * 0.56
			var gap := deg_to_rad(16.0)
			for q in 4:
				var a_mid := PI * 0.25 + PI * 0.5 * q   # the ways in: on the diagonals
				var nxt := a_mid + PI * 0.5
				_arc(root, boxes, Vector2(cx, cz), ring_r, a_mid + gap, nxt - gap, y, h * 0.55, m, trim)
			for q2 in 8:   # alcoves along the outer wall (between the doors)
				var a2 := PI * 0.125 + PI * 0.25 * q2
				if absf(fposmod(a2, PI * 0.5) - PI * 0.25) > PI * 0.2: continue
				var r_out := rmin * 0.97
				var pa2 := Vector2(cx, cz) + Vector2(cos(a2), sin(a2)) * r_out
				var pb2 := Vector2(cx, cz) + Vector2(cos(a2), sin(a2)) * (r_out - rmin * 0.22)
				_wall_seg(root, boxes, pa2, pb2, y, h * 0.7, m)
		"ring":
			if R.get("label", "") == "REACTOR HALL": return   # (the reactor itself is the middle)
			var cr := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.radial_segments = 8
			cy.top_radius = minf(hx, hz) * 0.28
			cy.bottom_radius = cy.top_radius
			cy.height = h
			cr.mesh = cy
			cr.material_override = m
			cr.position = Vector3(cx, y + h * 0.5, cz)
			root.add_child(cr)
			var rr := cy.top_radius
			boxes.append([root, AABB(Vector3(cx - rr * 0.85, y, cz - rr * 0.85), Vector3(rr * 1.7, h, rr * 1.7))])
			_slab(root, Vector3(cx - rr - 1.0, y + h * 0.4, cz - 0.5), Vector3(cx + rr + 1.0, y + h * 0.4 + 0.8, cz + 0.5), trim, null)

## v12.51: a round outline in -1..1 room space (quarter circles round each corner, flat in the middle of each side so
## every doorway stays open)
static func _round_poly(per: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var c: Vector2 = cs[i]
		var inner := c * 0.38
		var p1 := Vector2(c.x * 0.38, c.y) if i % 2 == 1 else Vector2(c.x, c.y * 0.38)
		var p2 := Vector2(c.x, c.y * 0.38) if i % 2 == 1 else Vector2(c.x * 0.38, c.y)
		for j in per:
			var t := PI * 0.5 * j / float(per - 1)
			pts.append(inner + (p1 - inner) * cos(t) + (p2 - inner) * sin(t))
	return pts

## a short straight wall between two points (any angle), solid as its bounding box
static func _wall_seg(root: Node3D, boxes: Array, pa: Vector2, pb: Vector2, y: float, h: float, m: Material) -> void:
	var mid := (pa + pb) * 0.5
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(pa.distance_to(pb), h, WALL)
	mi.mesh = bm
	mi.material_override = m
	mi.position = Vector3(mid.x, y + h * 0.5, mid.y)
	mi.rotation.y = -atan2(pb.y - pa.y, pb.x - pa.x)
	root.add_child(mi)
	var lo := Vector2(minf(pa.x, pb.x), minf(pa.y, pb.y)) - Vector2(WALL, WALL) * 0.5
	var hi := Vector2(maxf(pa.x, pb.x), maxf(pa.y, pb.y)) + Vector2(WALL, WALL) * 0.5
	boxes.append([root, AABB(Vector3(lo.x, y, lo.y), Vector3(hi.x - lo.x, h, hi.y - lo.y))])

## v12.51: an arc of wall (the hub's inner ring): drawn as short straight pieces, solid as small boxes
static func _arc(root: Node3D, boxes: Array, c: Vector2, rad: float, a0: float, a1: float, y: float, h: float, m: Material, trim: Material) -> void:
	var n := maxi(2, int(ceil((a1 - a0) * rad / 12.0)))
	for i in n:
		var pa := c + Vector2(cos(a0 + (a1 - a0) * i / n), sin(a0 + (a1 - a0) * i / n)) * rad
		var pb := c + Vector2(cos(a0 + (a1 - a0) * (i + 1) / n), sin(a0 + (a1 - a0) * (i + 1) / n)) * rad
		var mid := (pa + pb) * 0.5
		var ln := pa.distance_to(pb)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ln + WALL * 0.6, h, WALL)
		mi.mesh = bm
		mi.material_override = m
		mi.position = Vector3(mid.x, y + h * 0.5, mid.y)
		mi.rotation.y = -atan2(pb.y - pa.y, pb.x - pa.x)
		root.add_child(mi)
		var tr := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(ln, 1.0, WALL * 1.3)
		tr.mesh = tm
		tr.material_override = trim
		tr.position = Vector3(mid.x, y + h * 0.62, mid.y)
		tr.rotation.y = mi.rotation.y
		root.add_child(tr)
		var lo := Vector2(minf(pa.x, pb.x), minf(pa.y, pb.y)) - Vector2(WALL, WALL) * 0.5
		var hi := Vector2(maxf(pa.x, pb.x), maxf(pa.y, pb.y)) + Vector2(WALL, WALL) * 0.5
		boxes.append([root, AABB(Vector3(lo.x, y, lo.y), Vector3(hi.x - lo.x, h, hi.y - lo.y))])

## v12.51 (owner: "make real elevators"): the lifts between decks. A lift passage is flat at each end (its two
## decks); in the middle a platform carries you up or down. LIFT_Y = where each platform is now.
const LIFT_HALF := 22.0
static var LIFT_Y := {}
## v13.395 (owner: "I got stuck: the mech was too big for one of the strange rooms' little corner opening"): a shaped
## room whose doorway lands on a cut-off corner sealed it with a solid block (85 m across in a capital's hangar). Each
## doorway gets a lane (its full width) straight in until it is well inside the room's outline; nothing solid goes there.
## v13.398: a room's walls as you see them on the map: its outline (or box), broken where a doorway or a passage opens
## and left out where a doorway's lane runs through. [[a: Vector2, b: Vector2], ...] in x/z.
static func outline_of(R: Dictionary) -> PackedVector2Array:
	var r: Array = R["r"]
	if not R.has("poly"): return PackedVector2Array([Vector2(r[0], r[2]), Vector2(r[1], r[2]), Vector2(r[1], r[3]), Vector2(r[0], r[3])])
	var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	var hs := Vector2((float(r[1]) - float(r[0])) * 0.5, (float(r[3]) - float(r[2])) * 0.5)
	var out := PackedVector2Array()
	for q in (R["poly"] as PackedVector2Array): out.append(c + q * hs)
	return out

static func wall_runs(R: Dictionary, dl: Array) -> Array:
	var ol := outline_of(R)
	var lanes := door_lanes(R, dl)
	var out: Array = []
	var n := ol.size()
	for i in n:
		var a: Vector2 = ol[i]
		var b: Vector2 = ol[(i + 1) % n]
		var segs: Array = [[0.0, 1.0]]
		for d in dl:
			var at: float = d["at"]
			var on_x: bool = str(d["axis"]) == "x" and absf(a.x - at) < 0.6 and absf(b.x - at) < 0.6
			var on_z: bool = str(d["axis"]) == "z" and absf(a.y - at) < 0.6 and absf(b.y - at) < 0.6
			if not (on_x or on_z): continue
			var ea: float = a.y if on_x else a.x
			var eb: float = b.y if on_x else b.x
			if absf(eb - ea) < 0.01: continue
			var t0 := clampf((float(d["lo"]) - ea) / (eb - ea), 0.0, 1.0)
			var t1 := clampf((float(d["hi"]) - ea) / (eb - ea), 0.0, 1.0)
			var lo_t := minf(t0, t1)
			var hi_t := maxf(t0, t1)
			var nxt: Array = []
			for sg in segs:
				if hi_t <= sg[0] or lo_t >= sg[1]: nxt.append(sg)
				else:
					if lo_t > sg[0]: nxt.append([sg[0], lo_t])
					if hi_t < sg[1]: nxt.append([hi_t, sg[1]])
			segs = nxt
		if not lanes.is_empty() and _seg_hits_lanes(a, b, lanes): continue
		for sg in segs:
			var p0 := a.lerp(b, float(sg[0]))
			var p1 := a.lerp(b, float(sg[1]))
			if p0.distance_to(p1) >= 0.5: out.append([p0, p1])
	return out

static func door_lanes(R: Dictionary, dl: Array) -> Array:
	var out: Array = []
	if not R.has("poly"): return out
	var r: Array = R["r"]
	var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	var hs := Vector2((float(r[1]) - float(r[0])) * 0.5, (float(r[3]) - float(r[2])) * 0.5)
	var poly: PackedVector2Array = R["poly"]
	for d in dl:
		var at: float = d["at"]
		var lo: float = d["lo"]
		var hi: float = d["hi"]
		var ax: String = d["axis"]
		var inward := 0.0
		if ax == "x":
			if absf(at - float(r[0])) < 0.5: inward = 1.0
			elif absf(at - float(r[1])) < 0.5: inward = -1.0
		else:
			if absf(at - float(r[2])) < 0.5: inward = 1.0
			elif absf(at - float(r[3])) < 0.5: inward = -1.0
		if inward == 0.0: continue
		var room_len: float = (hs.x if ax == "x" else hs.y) * 2.0
		var depth := 4.0
		var mid := (lo + hi) * 0.5
		while depth < room_len:   # (in until the middle of the lane is inside the outline)
			var wp := Vector2(at + inward * depth, mid) if ax == "x" else Vector2(mid, at + inward * depth)
			if Geometry2D.is_point_in_polygon((wp - c) / hs, poly): break
			depth += 4.0
		depth = minf(depth + Data.DOOR_LANE_PAST, room_len)
		var a := at if inward > 0.0 else at - depth
		out.append(Rect2(a, lo, depth, hi - lo) if ax == "x" else Rect2(lo, a, hi - lo, depth))
	return out

static func _seg_hits_lanes(a: Vector2, b: Vector2, lanes: Array) -> bool:
	for ln: Rect2 in lanes:
		var g := ln.grow(-0.5)
		if g.has_point(a) or g.has_point(b): return true
		var cs := [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]
		for i in 4:
			if Geometry2D.segment_intersects_segment(a, b, cs[i], cs[(i + 1) % 4]) != null: return true
	return false

static func lift_mid(k: String) -> float:
	var r: Array = ROOMS[k]["r"]
	return (float(r[0]) + float(r[1])) * 0.5 if ROOMS[k]["axis"] == "x" else (float(r[2]) + float(r[3])) * 0.5

## v12.19: a room's own outline: a wall along every edge that isn't the box's side, and the space outside it solid.
static func _poly_walls(root: Node3D, boxes: Array, R: Dictionary, m: Material, trim: Material, dl: Array = []) -> void:
	var r: Array = R["r"]
	var y: float = float(R["y"][0])
	var h: float = R["h"]
	var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	var hs := Vector2((float(r[1]) - float(r[0])) * 0.5, (float(r[3]) - float(r[2])) * 0.5)
	var poly: PackedVector2Array = R["poly"]
	var n := poly.size()
	var lanes := door_lanes(R, dl)   # v13.395: a clear lane from each doorway into the open floor
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		if (absf(a.x) > 0.999 and absf(b.x) > 0.999 and signf(a.x) == signf(b.x)) or (absf(a.y) > 0.999 and absf(b.y) > 0.999 and signf(a.y) == signf(b.y)): continue
		var wa := c + a * hs
		var wb := c + b * hs
		if _seg_hits_lanes(wa, wb, lanes): continue   # (a wall across a doorway's lane: left out)
		var ln := wa.distance_to(wb)
		if ln < 0.5: continue
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ln + WALL, h, WALL)
		mi.mesh = bm
		mi.material_override = m
		var mid := (wa + wb) * 0.5
		mi.position = Vector3(mid.x, y + h * 0.5, mid.y)
		mi.rotation.y = -atan2(wb.y - wa.y, wb.x - wa.x)
		root.add_child(mi)
		var tr := MeshInstance3D.new()   # a glow strip along it, like the other walls
		var tm := BoxMesh.new()
		tm.size = Vector3(ln, 1.2, WALL * 1.3)
		tr.mesh = tm
		tr.material_override = trim
		tr.position = Vector3(mid.x, y + h * 0.62, mid.y)
		tr.rotation.y = mi.rotation.y
		root.add_child(tr)
		_segs_out.append([root, wa, wb, y, y + h])   # v13.397 (owner: "the corners don't move in very nicely"): this wall is solid where you see it
	var G := maxi(int(R.get("grid", 12)), int(ceil(maxf(hs.x, hs.y) * 2.0 / Data.POLY_CELL)))   # the solid part: a grid, each row's blocked run one box (v13.222: finer for an angled hallway; v13.395: never coarser than POLY_CELL m)
	for gz in G:
		var run := -1
		for gx in G + 1:
			var blocked := false
			if gx < G:
				var q := Vector2(-1.0 + (gx + 0.5) * 2.0 / G, -1.0 + (gz + 0.5) * 2.0 / G)
				blocked = not Geometry2D.is_point_in_polygon(q, poly)
				if blocked:   # v13.397: only a cell wholly outside the outline is solid (the outline wall itself stops you), so no step pokes into the room
					var cr2 := Rect2(Vector2(-1.0 + gx * 2.0 / G, -1.0 + gz * 2.0 / G), Vector2(2.0 / G, 2.0 / G))
					for cc in [cr2.position, Vector2(cr2.end.x, cr2.position.y), cr2.end, Vector2(cr2.position.x, cr2.end.y)]:
						if Geometry2D.is_point_in_polygon(cc, poly): blocked = false
					if blocked:
						for pv in poly:
							if cr2.has_point(pv): blocked = false
					if blocked:
						for i in n:
							if _seg_hits_lanes(poly[i], poly[(i + 1) % n], [cr2.grow(0.5)]): blocked = false
				if blocked and not lanes.is_empty():   # (v13.395: a cell in a doorway's lane stays open)
					var cr := Rect2(c + Vector2(-1.0 + gx * 2.0 / G, -1.0 + gz * 2.0 / G) * hs, Vector2(2.0 / G, 2.0 / G) * hs)
					for ln: Rect2 in lanes:
						if ln.intersects(cr):
							blocked = false
							break
			if blocked and run < 0: run = gx
			elif not blocked and run >= 0:
				var x0 := c.x + (-1.0 + run * 2.0 / G) * hs.x
				var x1 := c.x + (-1.0 + gx * 2.0 / G) * hs.x
				var z0 := c.y + (-1.0 + gz * 2.0 / G) * hs.y
				var z1 := c.y + (-1.0 + (gz + 1) * 2.0 / G) * hs.y
				boxes.append([root, AABB(Vector3(x0, y, z0), Vector3(x1 - x0, h, z1 - z0))])
				run = -1

static func _wall(root: Node3D, boxes: Array, side: Array, a: float, b: float, ylo: float, ytop: float, h: float, hex: bool, m: Material, xsec := "hex", halfw := 34.0) -> void:
	var axis: String = side[0]
	var at: float = side[1]
	var out: float = side[4]   # which way is outward
	var lo := Vector3(at - WALL * 0.5, ylo, a) if axis == "x" else Vector3(a, ylo, at - WALL * 0.5)
	var hi := Vector3(at + WALL * 0.5, ytop, b) if axis == "x" else Vector3(b, ytop, at + WALL * 0.5)
	if not hex:
		boxes.append(_slab(root, lo, hi, m, root))
		return
	# a tunnel: the solid wall stays at the deck's width (mechs walk on the deck), but you see a vertical foot, then a
	# panel leaning OUT to the widest point and one leaning back IN to the roof: a hexagon
	boxes.append([root, AABB(Vector3(minf(lo.x, hi.x), minf(lo.y, hi.y), minf(lo.z, hi.z)), (hi - lo).abs())])
	var foot := h * 0.22
	var bulge := h * 0.28
	var rise1 := h * 0.3
	var rise2 := (ytop - ylo) - foot - rise1
	var segs: Array = [[foot, rise1, bulge, 0.0], [foot + rise1, rise2, -bulge, bulge]]
	if xsec == "pent":   # v11.96: a pentagon: a tall upright foot, then the roof leans in to a ridge down the middle
		foot = h * 0.5
		segs = [[foot, (ytop - ylo) - foot, -halfw * 0.95, 0.0]]
	_slab(root, lo, Vector3(hi.x, ylo + foot, hi.z), m, null)
	var ln := b - a
	for seg in segs:
		var y0: float = ylo + float(seg[0])
		var dy: float = seg[1]
		var dx: float = seg[2]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var slant := sqrt(dy * dy + dx * dx)
		bm.size = Vector3(WALL, slant, ln) if axis == "x" else Vector3(ln, slant, WALL)
		mi.mesh = bm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var off: float = float(seg[3]) + dx * 0.5
		var ang := atan2(dx * out, dy)
		if axis == "x":
			mi.position = Vector3(at + out * off, y0 + dy * 0.5, (a + b) * 0.5)
			mi.rotation = Vector3(0, 0, -ang)
		else:
			mi.position = Vector3((a + b) * 0.5, y0 + dy * 0.5, at + out * off)
			mi.rotation = Vector3(ang, 0, 0)
		root.add_child(mi)

## A room's deck (dy = -WALL) or roof (dy = h): a flat slab, or a tilted one on a ramp.
static func _ramp(root: Node3D, k: String, dy: float, m: Material) -> void:
	var R: Dictionary = ROOMS[k]
	var r: Array = R["r"]
	var ya: float = float(R["y"][0])
	var yb: float = float(R["y"][1])
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var lx: float = float(r[1]) - float(r[0])
	var lz: float = float(r[3]) - float(r[2])
	var rise: float = yb - ya
	if R["axis"] == "x":
		bm.size = Vector3(sqrt(lx * lx + rise * rise), WALL, lz)
		mi.rotation = Vector3(0, 0, atan2(rise, lx))
	else:
		bm.size = Vector3(lx, WALL, sqrt(lz * lz + rise * rise))
		mi.rotation = Vector3(-atan2(rise, lz), 0, 0)
	mi.mesh = bm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roof: bool = dy > 0.0
	mi.position = Vector3((float(r[0]) + float(r[1])) * 0.5, (ya + yb) * 0.5 + (dy + WALL * 0.5 if roof else -WALL * 0.5), (float(r[2]) + float(r[3])) * 0.5)
	root.add_child(mi)

## The glow line down the middle of a room's deck (following a ramp's slope).
static func _ramp_strip(root: Node3D, k: String, m: Material) -> void:
	var R: Dictionary = ROOMS[k]
	var r: Array = R["r"]
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var lx: float = float(r[1]) - float(r[0]) - 8.0
	var lz: float = float(r[3]) - float(r[2]) - 8.0
	var rise: float = float(R["y"][1]) - float(R["y"][0])
	if R["axis"] == "x" and lx >= lz:
		bm.size = Vector3(sqrt(lx * lx + rise * rise), 0.2, 1.6)
		mi.rotation = Vector3(0, 0, atan2(rise, lx))
	elif R["axis"] == "z" and lz >= lx:
		bm.size = Vector3(1.6, 0.2, sqrt(lz * lz + rise * rise))
		mi.rotation = Vector3(-atan2(rise, lz), 0, 0)
	else:
		bm.size = Vector3(lx, 0.2, 1.6) if lx >= lz else Vector3(1.6, 0.2, lz)
	mi.mesh = bm
	mi.material_override = m
	mi.position = Vector3((float(r[0]) + float(r[1])) * 0.5, (float(R["y"][0]) + float(R["y"][1])) * 0.5 + 0.15, (float(r[2]) + float(r[3])) * 0.5)
	root.add_child(mi)

## One block of the ship: a mesh, and a solid box when `holder` is given.
static func _slab(root: Node3D, a: Vector3, b: Vector3, m: Material, holder) -> Array:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = (b - a).abs()
	mi.mesh = bm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = (a + b) * 0.5
	root.add_child(mi)
	if holder == null: return []
	return [holder, AABB(Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)), (b - a).abs())]
