class_name CardShuffle
## The RANDOM ship and the RANDOM facility of a faction (owner, Dec 28 2026): laid out anew each time the job is taken, out of the tabletop's own finished
## rooms in the faction's colours (assets/holodeck/card_library.json, made by tools/shipgen/card_library.py).
##   What stays put, floor over floor: the middle of the place (a crossway with the LIFT and the STAIRS on it, so they line up). On a ship also the launch lock,
##   the hangar and the three objective rooms (cells, reactor, bridge). The rest is dealt: which rooms, on which floor, which way round, joined by hall tiles
##   (straight, T, crossway, dead end), never more than two hall tiles in a row.
##   Every deal is checked before it is used (check()). One that fails is dealt again.
const SQ := 4.0
const GAP := 170.0
const FOLDER := "tabletop_imperium"
const POOL := ["S02", "S03", "S05", "S06", "S07", "S08", "S09", "S10", "S11", "S12", "S13", "S14", "S15", "S16", "S30"]
const PEOPLE_ONLY := ["S02", "S09", "S10", "S13", "S16"]   # v13.650: mess, barracks, medbay, galley, officers: machines have none
const GOALS := {"rescue": "S18", "sabotage": "S19", "capture": "S17"}   # the cells, the reactor, the bridge
const SIDE := {"N": Vector2i(0, -1), "E": Vector2i(1, 0), "S": Vector2i(0, 1), "W": Vector2i(-1, 0)}
const HALLS := ["S21", "S22", "S23"]
static var _lib := {}
static var last_tries := 0   # (tests)

static func lib() -> Dictionary:
	if _lib.is_empty(): _lib = JSON.parse_string(FileAccess.get_file_as_string("res://assets/holodeck/card_library.json"))
	return _lib

## "shuffle:<ship|facility>:<faction>:<seed>" -> the board of that deal (the same as an assets/holodeck/*.json's "board")
static func board(path: String) -> Dictionary:
	var a := path.split(":")
	if a.size() < 4: return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(path)
	for i in 400:
		last_tries = i + 1
		var b := _deal(a[1], a[2], rng)
		if b.is_empty(): continue
		var bad := check(b)
		if bad == "":
			b["info"]["deal"] = a[3]
			return b
	push_error("CardShuffle: no deal passed for " + path)
	return {}

# ---- one deal. All in card squares: x right, z down, a card's top-left corner at ox, oz after its quarter turns r
var P: Array = []       # [{id, f, ox, oz, r, w, h, key}]
var cars: Array = []    # [{f, side, x, z, key, rect, kind}]
static func _turn(r: int, w: float, h: float, x: float, z: float) -> Vector2:
	match r:
		1: return Vector2(h - z, x)
		2: return Vector2(w - x, h - z)
		3: return Vector2(z, w - x)
	return Vector2(x, z)
static func _dim(id: String, r: int) -> Vector2i:
	var c: Dictionary = lib()["cards"][id]
	var d := Vector2i(int(c["w"] / SQ), int(c["h"] / SQ))
	return d if r % 2 == 0 else Vector2i(d.y, d.x)
static func _doors(id: String, r: int) -> Array:   # [[its own side, the point (from the top-left corner), the way out]]
	var c: Dictionary = lib()["cards"][id]
	var w := float(c["w"]) / SQ
	var h := float(c["h"]) / SQ
	var out: Array = []
	for s in str(c["sides"]):
		if id == "S01" and s == "W": continue   # (the way in from space)
		var at: Vector2 = {"N": Vector2(w / 2, 0), "S": Vector2(w / 2, h), "W": Vector2(0, h / 2), "E": Vector2(w, h / 2)}[s]
		var o: Vector2i = SIDE[s]
		for i in r: o = Vector2i(-o.y, o.x)
		out.append([s, Vector2i(_turn(r, w, h, at.x, at.y)), o])
	return out
func _fits(f: int, r: Rect2i) -> bool:
	for p in P: if int(p["f"]) == f and Rect2i(p["ox"], p["oz"], p["w"], p["h"]).intersects(r): return false
	for c in cars: if int(c["f"]) == f and (c["rect"] as Rect2i).intersects(r): return false
	return absi(r.position.x) < 90 and absi(r.position.y) < 90
func _put(id: String, f: int, r: int, at: Vector2i) -> Dictionary:
	var d := _dim(id, r)
	var p := {"id": id, "f": f, "ox": at.x, "oz": at.y, "r": r, "w": d.x, "h": d.y}
	P.append(p)
	return p
## put a card against a doorway (point, way out): every way it can go there -> [[r, corner, its side]]
static func _ways(id: String, at: Vector2i, o: Vector2i, side := "") -> Array:
	var out: Array = []
	for r in 4:
		for d in _doors(id, r):
			if (d[2] as Vector2i) == -o and (side == "" or side == str(d[0])): out.append([r, at - (d[1] as Vector2i), d[0]])
	return out
func _car(f: int, kind: String, at: Vector2i, o: Vector2i) -> void:
	var s: String = "N" if o == Vector2i(0, -1) else "E" if o == Vector2i(1, 0) else "S" if o == Vector2i(0, 1) else "W"
	var c: Dictionary = lib()["cars"][s]
	var q := Rect2(float(c["r"][0]), float(c["r"][2]), float(c["r"][1]) - float(c["r"][0]), float(c["r"][3]) - float(c["r"][2]))
	for b in c["solid"]: q = q.merge(Rect2(b[0], b[2], b[1] - b[0], b[3] - b[2]))
	var lo := Vector2i((Vector2(at) + q.position / SQ + Vector2(0.01, 0.01)).floor())
	var hi := Vector2i((Vector2(at) + q.end / SQ - Vector2(0.01, 0.01)).ceil())
	cars.append({"f": f, "side": s, "x": at.x, "z": at.y, "kind": kind, "rect": Rect2i(lo, hi - lo), "key": "f%d_%s" % [f + 1, kind], "o": o})
func _taken(f: int, at: Vector2i, o: Vector2i) -> bool:   # something stands at that doorway already
	for c in cars: if int(c["f"]) == f and Vector2i(c["x"], c["z"]) == at and (c["o"] as Vector2i) == o: return true
	return not _fits(f, Rect2i(at + (Vector2i(-1, 0) if o.y != 0 else Vector2i(0, -1)) + (o if o.x < 0 or o.y < 0 else Vector2i.ZERO), Vector2i(2, 1) if o.y != 0 else Vector2i(1, 2)))
func _open(f: int) -> Array:   # the free doorways of a floor: [card, point, way out]
	var out: Array = []
	for p in P:
		if int(p["f"]) != f or bool(p.get("goal", false)): continue
		for d in _doors(p["id"], p["r"]):
			if str(p["id"]) == "S04" and str(d[0]) == "S": continue   # (the mech's door is for the launch lock)
			if str(p["id"]) == "S01" and str(d[0]) == "N": continue
			var at: Vector2i = Vector2i(p["ox"], p["oz"]) + (d[1] as Vector2i)
			if not _taken(f, at, d[2]): out.append([p, at, d[2]])
	return out
static func _hall(id: String) -> bool: return bool(lib()["cards"][id]["tile"])
func _run(p: Dictionary) -> int: return int(p.get("run", 0)) if _hall(p["id"]) else 0   # hall tiles in a row up to here

static func _pick(rng: RandomNumberGenerator, a: Array): return a[rng.randi() % a.size()]
static func _mix(rng: RandomNumberGenerator, a: Array) -> Array:
	var b := a.duplicate()
	for i in range(b.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = b[i]
		b[i] = b[j]
		b[j] = t
	return b

static func _deal(what: String, fac: String, rng: RandomNumberGenerator) -> Dictionary:
	return CardShuffle.new()._lay(what, fac, rng)

func _lay(what: String, fac: String, rng: RandomNumberGenerator) -> Dictionary:
	var ship := what == "ship"
	var fixed := RandomNumberGenerator.new()   # what stays put on a faction's ship is always dealt the same
	fixed.seed = hash("ship:" + fac)
	var fr: RandomNumberGenerator = fixed if ship else rng
	var nf := 4 if ship else 3
	var turn := fr.randi() % 4
	var where := {"rescue": 1, "sabotage": 2, "capture": 3}   # the floor of each objective (0 = floor 1)
	if not ship:
		var fl := _mix(rng, [1, 2, 2])
		where = {"rescue": fl[0], "sabotage": fl[1], "capture": fl[2]}
	var hangar := ship or rng.randf() < 0.5
	var W := {}   # the crossway's four ways, turned
	for s in SIDE:
		var o: Vector2i = SIDE[s]
		for i in turn: o = Vector2i(-o.y, o.x)
		W[s] = o
	var mid := func(o: Vector2i) -> Vector2i: return Vector2i(4, 4) + o * 4   # its doorway on that way
	var pool := _mix(rng, POOL.filter(func(i): return not i in PEOPLE_ONLY) if GiantDeck.is_giant(fac) else POOL)
	if GiantDeck.is_giant(fac): pool += pool   # (fewer kinds of rooms: some come twice, floors apart)
	var per: Array = [3, 4, 4, 4] if ship else _mix(rng, [3, 4, 4])
	for f in nf:
		_put("S22", f, 0, Vector2i.ZERO)["run"] = 1
		_car(f, "lift", mid.call(W["W"]), W["W"])
		if f > 0: _car(f, "stairs_%d%d" % [f, f + 1], mid.call(W["N"] if f % 2 == 1 else W["E"]), W["N"] if f % 2 == 1 else W["E"])
		if f < nf - 1: _car(f, "stairs_%d%d" % [f + 1, f + 2], mid.call(W["N"] if f % 2 == 0 else W["E"]), W["N"] if f % 2 == 0 else W["E"])
		var goals: Array = where.keys().filter(func(g): return int(where[g]) == f)
		if f == 0:
			if hangar:
				var w0: Array = _pick(fr, _ways("S04", mid.call(W["S"]), W["S"], "W" if fr.randf() < 0.5 else "E"))
				if not _fits(0, Rect2i(w0[1], _dim("S04", w0[0]))): return {}
				var h := _put("S04", 0, w0[0], w0[1])
				var dd: Array = _doors("S04", h["r"]).filter(func(d): return str(d[0]) == "S")[0]
				var w1: Array = _ways("S01", Vector2i(h["ox"], h["oz"]) + (dd[1] as Vector2i), dd[2], "N")[0]
				if not _fits(0, Rect2i(w1[1], _dim("S01", w1[0]))): return {}
				_put("S01", 0, w1[0], w1[1])
			else:
				var w2: Array = _ways("S01", mid.call(W["S"]), W["S"], "E")[0]
				if not _fits(0, Rect2i(w2[1], _dim("S01", w2[0]))): return {}
				_put("S01", 0, w2[0], w2[1])
		elif not goals.is_empty():   # a room with doors all round on the crossway, and the objective rooms on its other doors
			var hubs := _mix(fr, ["S02", "S03"] if goals.size() > 1 else ["S02", "S03", "S05", "S06", "S07", "S08", "S30"])
			var done := false
			for id: String in hubs:
				if P.any(func(q): return str(q["id"]) == id): continue
				for w3 in _mix(fr, _ways(id, mid.call(W["S"]), W["S"])):
					if not _fits(f, Rect2i(w3[1], _dim(id, w3[0]))): continue
					var keep := P.size()
					var b := _put(id, f, w3[0], w3[1])
					var ds := _mix(fr, _doors(id, w3[0]).filter(func(d): return str(d[0]) != str(w3[2])))
					var ok := 0
					for g in goals:
						for d in ds:
							var gid: String = GOALS[g]
							var w5: Array = _ways(gid, (w3[1] as Vector2i) + (d[1] as Vector2i), d[2])[0]
							if not _fits(f, Rect2i(w5[1], _dim(gid, w5[0]))): continue
							_put(gid, f, w5[0], w5[1])["goal"] = true
							ok += 1
							break
					if ok == goals.size() and _open(f).any(func(q): return q[0] == b):   # (and a doorway left to go on by)
						done = true
						pool.erase(id)
						per[f] = int(per[f]) - 1
						break
					P.resize(keep)
				if done: break
			if not done: return {}
	for f in nf:   # and now the deal: the rest of the rooms
		for k in int(per[f]):
			if pool.is_empty(): break
			if not _grow(f, pool.pop_front(), rng): return {}
		if rng.randf() < 0.55:   # a dead end off a T or a crossway: somewhere to look, or to be caught
			for q in _mix(rng, _open(f)):
				if _run(q[0]) != 1: continue
				var w4: Array = _ways("S28", q[1], q[2])
				if w4.is_empty() or not _fits(f, Rect2i(w4[0][1], _dim("S28", w4[0][0]))): continue
				_put("S28", f, w4[0][0], w4[0][1])["run"] = 2
				q[0]["run"] = 2
				break
	return _write(what, fac, nf, where, rng)

## a room onto the floor: at a free doorway, straight away or over one or two hall tiles
func _grow(f: int, id: String, rng: RandomNumberGenerator) -> bool:
	for q in _mix(rng, _open(f)):
		for t in 6:
			var keep := P.size()
			var n := _pick(rng, [0, 0, 1, 1, 2]) as int
			var from: Dictionary = q[0]
			var at: Vector2i = q[1]
			var o: Vector2i = q[2]
			if _run(from) + n > 2 or (_run(from) == 0 and n == 0 and rng.randf() < 0.35): continue
			var run := _run(from) + n
			var ok := true
			var put: Array = []
			for i in n:
				var h: String = _pick(rng, HALLS)
				var w: Array = _pick(rng, _ways(h, at, o))
				if not _fits(f, Rect2i(w[1], _dim(h, w[0]))):
					ok = false
					break
				var p := _put(h, f, w[0], w[1])
				p["run"] = run
				put.append(p)
				var on: Array = _doors(h, w[0]).filter(func(d): return str(d[0]) != str(w[2]))
				var go: Array = _pick(rng, on)
				at = Vector2i(p["ox"], p["oz"]) + (go[1] as Vector2i)
				o = go[2]
			if ok:
				var ws := _mix(rng, _ways(id, at, o))
				ok = false
				for w in ws:
					if _fits(f, Rect2i(w[1], _dim(id, w[0]))):
						_put(id, f, w[0], w[1])
						ok = true
						break
			if ok:
				if n > 0 and _run(from) > 0: from["run"] = run
				return true
			P.resize(keep)
	return false

static func _spin(r: int, w: float, h: float, b: Array) -> Array:   # [x0, x1, z0, z1] turned (metres)
	var a := _turn(r, w, h, b[0], b[2])
	var c := _turn(r, w, h, b[1], b[3])
	return [minf(a.x, c.x), maxf(a.x, c.x), minf(a.y, c.y), maxf(a.y, c.y)]

## the laid cards -> rooms, doors, locks, lifts, key cards and targets, as tools/shipgen/from_tabletop.py writes them
func _write(what: String, fac: String, nf: int, where: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var L := lib()
	var goal_key := mini(4, nf)
	var ends := {}   # floor, point -> [[index in all, its side, way out]]
	var all: Array = []
	var hn := 0
	for p in P:
		if str(p["id"]) == "S01": p["key"] = "sbay"
		elif _hall(p["id"]):
			hn += 1
			p["key"] = "f%d_t_hall%d" % [int(p["f"]) + 1, hn]
		else: p["key"] = "f%d_r_%s" % [int(p["f"]) + 1, str(L["cards"][p["id"]]["label"]).to_lower().replace(" ", "_")]
		p["to"] = {}
		all.append(p)
		for d in _doors(p["id"], p["r"]):
			var k := [int(p["f"]), Vector2i(p["ox"], p["oz"]) + (d[1] as Vector2i)]
			if not ends.has(k): ends[k] = []
			ends[k].append([p, str(d[0]), d[2]])
	for k in ends:
		var e: Array = ends[k]
		if e.size() == 2 and (e[0][2] as Vector2i) == -(e[1][2] as Vector2i):
			var big: bool = [e[0][0]["id"], e[1][0]["id"]] in [["S01", "S04"], ["S04", "S01"]]
			if not big and ([e[0][0]["id"], e[0][1]] in [["S01", "N"], ["S04", "S"]] or [e[1][0]["id"], e[1][1]] in [["S01", "N"], ["S04", "S"]]): continue   # (that side is the mech's)
			var lock := goal_key if bool(e[0][0].get("goal", false)) or bool(e[1][0].get("goal", false)) else 0
			e[0][0]["to"][e[0][1]] = [e[1][0]["key"], lock, big]
			e[1][0]["to"][e[1][1]] = [e[0][0]["key"], lock, big]
	for c in cars:
		for e in ends.get([int(c["f"]), Vector2i(c["x"], c["z"])], []):
			var up: int = int(c["f"]) + 1 if str(c["kind"]).begins_with("stairs") and str(c["kind"]) == "stairs_%d%d" % [int(c["f"]) + 1, int(c["f"]) + 2] else 0
			if (e[2] as Vector2i) == (c["o"] as Vector2i):
				e[0]["to"][e[1]] = [c["key"], up, false]
				c["to"] = [e[0]["key"], up]
	var rooms := {}
	var locks: Array = []
	for p in all:
		var C: Dictionary = L["cards"][p["id"]]
		var v := ""
		var big2 := false
		for s in str(C["sides"]):
			if (p["to"] as Dictionary).has(s):
				v += s
				if bool(p["to"][s][2]): big2 = true
		if v == "" or not (C["v"] as Dictionary).has(("M" if big2 else "") + v): return {}
		var V: Dictionary = C["v"][("M" if big2 else "") + v]
		rooms[p["key"]] = _room(V, C, p, "M" if big2 else "", p["to"])
		for s in p["to"]:
			var t: Array = p["to"][s]
			if int(t[1]) > 0 and (str(p["key"]) < str(t[0]) or not str(t[0]).contains("_r_") and not str(t[0]).contains("_t_")): locks.append({"rooms": [p["key"], t[0]], "key": int(t[1])})
	for c in cars:
		if not c.has("to"): return {}
		var V: Dictionary = L["cars"][c["side"]]
		var ox := float(c["x"]) * SQ
		var oz := float(c["z"]) * SQ
		var q := _room(V, {"label": "STAIRS" if str(c["kind"]).begins_with("stairs") else "LIFT", "tall": 9.2, "guards": 0, "kind": "lift", "w": 0.0, "h": 0.0}, {"id": "LIFT", "f": c["f"], "ox": c["x"], "oz": c["z"], "r": 0}, "", {"x": [c["to"][0], c["to"][1], false]})
		q["turn"] = int(V["turn"])
		q["at"] = [float(V["at"][0]) + ox, float(V["at"][1]) + oz]
		q["pilot"] = true
		rooms[c["key"]] = q
	var elev: Array = [{"rooms": range(nf).map(func(f): return "f%d_lift" % (f + 1)), "label": "LIFT A", "need": {}}]
	for f in range(1, nf): elev[0]["need"]["f%d_lift" % (f + 1)] = f
	for f in nf - 1:
		var a := "f%d_stairs_%d%d" % [f + 1, f + 1, f + 2]
		var b := "f%d_stairs_%d%d" % [f + 2, f + 1, f + 2]
		elev.append({"rooms": [a, b], "label": "STAIRS %d-%d" % [f + 1, f + 2], "need": {b: f + 1}})
	var y := func(k: String) -> float: return float(rooms[k]["y"][0])
	var spot := func(k: String) -> Array: return [rooms[k]["free"][0][0], y.call(k), rooms[k]["free"][0][1]]
	# the key cards: each with a guard on its own floor
	var cards: Array = []
	for f in nf:
		var g: Array = all.filter(func(p): return int(p["f"]) == f and not _hall(p["id"]) and not bool(p.get("goal", false)) and not str(p["id"]) in ["S01", "S04"])
		if g.is_empty(): return {}
		var k := str(_pick(rng, g)["key"])
		cards.append({"room": k, "key": f + 1, "at": spot.call(k)})
	# Aurora's terminal: in the room nearest the way in, by the wall
	var dist := {"sbay": 0}
	var Q: Array = ["sbay"]
	while not Q.is_empty():
		var k: String = Q.pop_front()
		for d in rooms[k]["cdoors"]:
			if int(d[6]) == 0 and not dist.has(d[5]):
				dist[d[5]] = int(dist[k]) + 1
				Q.append(d[5])
	var tk := ""
	for p in all:
		if int(p["f"]) != 0 or _hall(p["id"]) or str(p["id"]) in ["S01", "S04"] or not dist.has(p["key"]): continue
		if tk == "" or int(dist[p["key"]]) < int(dist[tk]) or (int(dist[p["key"]]) == int(dist[tk]) and tk == str(cards[0]["room"])): tk = p["key"]
	if tk == "": return {}
	var ts: Array = rooms[tk]["free"][-1]
	var T := {}
	for g in where:
		var k := str(all.filter(func(p): return str(p["id"]) == GOALS[g])[0]["key"])
		var at: Array = spot.call(k)
		if g == "sabotage": at = [(float(rooms[k]["r"][0]) + float(rooms[k]["r"][1])) * 0.5, y.call(k), (float(rooms[k]["r"][2]) + float(rooms[k]["r"][3])) * 0.5]
		T[g] = {"room": k, "at": at, "key": goal_key}
	var sb: Dictionary = all.filter(func(p): return str(p["id"]) == "S01")[0]
	var st := _turn(sb["r"], 24, 16, 4.5, 8)
	var start := [(st.x + float(sb["ox"])) * SQ, 0.0, (st.y + float(sb["oz"])) * SQ]
	var names: Array = []
	var decks := {}
	for f in range(nf - 1, -1, -1): names.append([f * GAP, "FLOOR %d" % (f + 1)])
	for f in nf: decks["floor%d" % (f + 1)] = f * GAP
	var lv := levels(rooms, elev)
	var real := {}
	var x0 := INF; var x1 := -INF; var z0 := INF; var z1 := -INF
	for k in rooms:
		var r: Array = rooms[k]["r"]
		x0 = minf(x0, r[0]); x1 = maxf(x1, r[1]); z0 = minf(z0, r[2]); z1 = maxf(z1, r[3])
		if lv.has(k) and str(rooms[k]["kind"]) != "lift" and not rooms[k].has("flow_like"): real[k] = lv[k]
	return {"scale": 1.0, "ax": 0.0, "cy": 0.0, "src_w": x1 - x0, "src_h": z1 - z0, "rooms": rooms, "start": start, "exit_x": 1e6, "entry_x": -1e6, "core": T["sabotage"]["at"], "boss": T["sabotage"]["at"],
		"seal": ["none", "none"], "escape": ["none", "none"], "route_in": [], "route_out": [],
		"info": {"kind": "fleet", "look": fac, "blocked": [], "setmap": "shuffle/%s-%s" % [fac, what], "station": true, "facility": what == "facility", "cards": FOLDER, "door_open_at": 20.0, "stream_steps": 1, "deck_names": names,
			"terminal": {"room": tk, "at": [ts[0], 0.0, ts[1]]}},
		"fleet": {"locks": locks, "cards": cards, "targets": T, "entry": "sbay", "levels": real, "exit": {"room": "sbay", "at": start}, "elev": elev, "decks": decks}}

static func _room(V: Dictionary, C: Dictionary, p: Dictionary, big: String, to: Dictionary) -> Dictionary:
	var r := int(p["r"])
	var w := float(C["w"])
	var h := float(C["h"])
	var ox := float(p["ox"]) * SQ
	var oz := float(p["oz"]) * SQ
	var mv := func(b: Array) -> Array:
		var q := _spin(r, w, h, b)
		return [q[0] + ox, q[1] + ox, q[2] + oz, q[3] + oz]
	var rc: Array = mv.call(V["r"])
	var poly: Array = []
	for u in V["poly"]:
		var t := Vector2(u[0], u[1])
		for i in r: t = Vector2(-t.y, t.x)
		poly.append([t.x, t.y])
	var solid: Array = []
	for b in V["solid"]:
		var q: Array = mv.call(b)
		q.append(b[4])
		solid.append(q)
	var free: Array = []
	for f in V["free"]:
		var t := _turn(r, w, h, f[0], f[1])
		free.append([t.x + ox, t.y + oz])
	var rows := func(src: Array, real: bool) -> Array:
		var out: Array = []
		for d in src:
			var b: Array = [d[1], d[1], d[2], d[3]] if str(d[0]) == "x" else [d[2], d[3], d[1], d[1]]
			var q: Array = mv.call(b)
			var t: Array = to.get(str(d[5]), ["", 0]) if real else ["", 0]
			out.append(["x", q[0], q[2], q[3], d[4], t[0], t[1]] if is_equal_approx(q[0], q[1]) else ["z", q[2], q[0], q[1], d[4], t[0], t[1]])
		return out
	var out := {"r": rc, "y": [int(p["f"]) * GAP, int(p["f"]) * GAP], "axis": "x" if rc[1] - rc[0] >= rc[3] - rc[2] else "z", "h": float(C["tall"]), "label": C["label"], "guards": C["guards"], "hex": false, "shape": "poly", "kind": C["kind"],
		"poly": poly, "card": str(p["id"]) + big, "glb": "res://assets/ships/%s/%s.res" % [FOLDER, str(p["id"]) + big], "turn": r, "at": [ox + (w if r % 2 == 0 else h) * 0.5, oz + (h if r % 2 == 0 else w) * 0.5], "pivot": [12, 8],
		"cdoors": rows.call(V["cdoors"], true), "plugs": rows.call(V["plugs"], false), "solid": solid, "free": free}
	if str(C["kind"]) == "pilot": out["pilot"] = true
	if bool(C.get("tile", false)): out["flow_like"] = true
	return out

## the lowest key card that gets you into each room, from the launch lock
static func levels(rooms: Dictionary, elev: Array) -> Dictionary:
	var lv := {}
	for c in 5: for k in reach(rooms, elev, "sbay", c): if not lv.has(k): lv[k] = c
	return lv
static func reach(rooms: Dictionary, elev: Array, from: String, card: int) -> Dictionary:
	var seen := {from: true}
	var Q: Array = [from]
	while not Q.is_empty():
		var k: String = Q.pop_back()
		var nx: Array = []
		for d in rooms[k]["cdoors"]: if int(d[6]) <= card: nx.append(str(d[5]))
		for e in elev: if k in e["rooms"]: for o in e["rooms"]: if int((e["need"] as Dictionary).get(o, 0)) <= card: nx.append(str(o))
		for o in nx:
			if not seen.has(o):
				seen[o] = true
				Q.append(o)
	return seen

## "" = this deal can be played: Aurora's terminal before any locked door; each key card with the ones before it in hand; through every locked door; to all
## three objectives and back out; no two rooms in the same place; no more than two hall tiles in a row; the doors of two rooms agree.
static func check(b: Dictionary) -> String:
	var R: Dictionary = b["rooms"]
	var F: Dictionary = b["fleet"]
	var el: Array = F["elev"]
	var now := reach(R, el, "sbay", 0)
	if not now.has(b["info"]["terminal"]["room"]): return "the terminal is behind a locked door"
	for c in F["cards"]:
		if not reach(R, el, "sbay", int(c["key"]) - 1).has(c["room"]): return "key card %d can't be reached" % c["key"]
	var top: int = (F["cards"] as Array).size()
	var full := reach(R, el, "sbay", top)
	for k in R: if not full.has(k): return "no way to " + str(k)
	for l in F["locks"]:
		if int(l["key"]) > top: return "a door with no card"
		if reach(R, el, "sbay", int(l["key"]) - 1).has(l["rooms"][0]) and reach(R, el, "sbay", int(l["key"]) - 1).has(l["rooms"][1]) and not str(l["rooms"][1]).contains("stairs"): return "a way round the lock at " + str(l["rooms"])
	for g in F["targets"]:
		var tr := str(F["targets"][g]["room"])
		if reach(R, el, "sbay", int(F["targets"][g]["key"]) - 1).has(tr): return "the %s room is open too early" % g
		if not reach(R, el, tr, top).has("sbay"): return "no way back out from the %s room" % g
	var ks: Array = R.keys()
	for i in ks.size():
		var A: Dictionary = R[ks[i]]
		for d in A["cdoors"]:
			var o: Array = (R[d[5]]["cdoors"] as Array).filter(func(q): return str(q[5]) == str(ks[i]) and str(q[0]) == str(d[0]) and absf(float(q[1]) - float(d[1])) < 0.1 and absf(float(q[2]) - float(d[2])) < 0.1)
			if o.is_empty(): return "a door with one side: %s to %s" % [ks[i], d[5]]
		for j in range(i + 1, ks.size()):
			var B: Dictionary = R[ks[j]]
			if A["y"][0] != B["y"][0]: continue
			if minf(A["r"][1], B["r"][1]) - maxf(A["r"][0], B["r"][0]) > 0.05 and minf(A["r"][3], B["r"][3]) - maxf(A["r"][2], B["r"][2]) > 0.05: return "%s stands in %s" % [ks[i], ks[j]]
	for k in ks:
		if not R[k].has("flow_like"): continue
		var row := {k: true}
		var Q: Array = [k]
		while not Q.is_empty():
			for d in R[Q.pop_back()]["cdoors"]:
				if R[d[5]].has("flow_like") and not row.has(d[5]):
					row[d[5]] = true
					Q.append(d[5])
		if row.size() > 2: return "%d hall tiles in a row" % row.size()
	return ""
