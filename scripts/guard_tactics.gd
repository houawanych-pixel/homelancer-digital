class_name GuardTactics
## v13.601 (owner, Dec 27 2026, after playing the Capital Ship on his phone: "the characters that I'm fighting, they're not
## really that active ... we need a smarter group ... like my Global Mecha Strike: they have better fighting instinct").
## A guard who has seen you no longer stands where he was and fires. The guards of a room fight as a squad:
##   - one RUSHES you, the next two go round your LEFT and RIGHT, the rest HOLD at range;
##   - nobody stays put: every couple of seconds each picks a new spot he can shoot you from, clear of the others;
##   - under your crosshair he sidesteps; hurt, he ducks behind something, then comes back out;
##   - if you leave his sight, he comes to find you instead of waiting.
## He moves sideways and backwards with his gun still on you. Spots are the room's own open floor (the tabletop's cards),
## so he never walks into a machine or a wall.

static func run() -> float: return Data.GUARD_TAC_RUN if not GiantDeck.on() else Data.GIANT_RUN

static func on() -> bool:
	return Boarding.ROOMS.has("sbay") and Boarding.ROOMS["sbay"].has("card")

## Where this guard wants to stand now.
static func goal(s, e: Dictionary, n: Node3D, ppos: Vector3, dt: float) -> Vector3:
	var t: Dictionary = e.get("tac", {})
	if t.is_empty():
		t = {"role": "", "t": 0.0, "at": n.global_position, "dodge": 0.0, "hp": float(e.get("hp", 0.0)), "duck": 0.0}
		e["tac"] = t
	t["t"] = float(t["t"]) - dt
	t["dodge"] = float(t["dodge"]) - dt
	t["duck"] = float(t["duck"]) - dt
	var hp := float(e.get("hp", 0.0))
	var hit: bool = hp < float(t["hp"]) - 0.5
	t["hp"] = hp
	var me := n.global_position
	var flat := Vector3(ppos.x - me.x, 0, ppos.z - me.z)
	# under your crosshair: a quick step to the side
	if float(t["dodge"]) <= 0.0 and is_instance_valid(s.player) and flat.length() > 6.0:
		var aim: Vector3 = -s.player.global_basis.z
		if Vector3(aim.x, 0, aim.z).normalized().dot(-flat.normalized()) > Data.GUARD_TAC_AIMED or hit:
			var side := flat.normalized().cross(Vector3.UP) * (1.0 if s._rng.randf() < 0.5 else -1.0)
			for k in [1.0, -1.0]:
				var q: Vector3 = me + side * k * Data.GUARD_TAC_SIDESTEP * GiantDeck.k()
				if CardRooms.stands(q, 1.2 * GiantDeck.k()):
					t["at"] = q
					t["t"] = Data.GUARD_TAC_SIDESTEP * GiantDeck.k() / run() + 0.3
					t["dodge"] = s._rng.randf_range(Data.GUARD_TAC_DODGE_EVERY[0], Data.GUARD_TAC_DODGE_EVERY[1])
					return q
	if hit and hp < float(e.get("max", Data.GUARD_HP)) * Data.GUARD_TAC_HURT and float(t["duck"]) < -Data.GUARD_TAC_DUCK_AGAIN:
		t["duck"] = Data.GUARD_TAC_DUCK
		t["t"] = 0.0
	if float(t["t"]) > 0.0 and me.distance_to(t["at"]) > 1.5: return t["at"]
	if float(t["t"]) > -Data.GUARD_TAC_PAUSE and me.distance_to(t["at"]) <= 1.5: return t["at"]   # (a breath at the new spot: he fires)
	_roles(s, e)
	t["at"] = _pick(s, e, n, ppos)
	t["t"] = s._rng.randf_range(Data.GUARD_TAC_MOVE_EVERY[0], Data.GUARD_TAC_MOVE_EVERY[1])
	return t["at"]

## The squad's jobs, dealt out among the guards who are after you in this room (nearest first).
static func _roles(s, e: Dictionary) -> void:
	var room := Boarding.room_at((e["node"] as Node3D).global_position)
	var mates: Array = []
	for o: Dictionary in s.enemies:
		if not o.get("soldier", false) or not o.get("aggro", false) or o.get("dormant", false) or not is_instance_valid(o["node"]): continue
		if Boarding.room_at((o["node"] as Node3D).global_position) == room: mates.append(o)
	var pp: Vector3 = s.player.global_position
	mates.sort_custom(func(a, b): return (a["node"] as Node3D).global_position.distance_squared_to(pp) < (b["node"] as Node3D).global_position.distance_squared_to(pp))
	var jobs := ["rush", "left", "right", "hold"]
	for i in mates.size():
		if not mates[i].has("tac"): continue
		mates[i]["tac"]["role"] = jobs[mini(i, jobs.size() - 1)] if mates.size() > 1 else (["rush", "left", "right"][s._rng.randi() % 3])

static func _pick(s, e: Dictionary, n: Node3D, ppos: Vector3) -> Vector3:
	var gk := GiantDeck.k()   # (v13.650: machines fight across a room their own size)
	var me := n.global_position
	var room := Boarding.room_at(me)
	if room == "" or not Boarding.ROOMS[room].has("free"): return me
	var t: Dictionary = e["tac"]
	var proom := Boarding.room_at(ppos)
	var spots: Array = (Boarding.ROOMS[room]["free"] as Array).duplicate()
	if proom != "" and proom != room and Boarding.ROOMS[proom].has("free") and absf(float(Boarding.ROOMS[proom]["y"][0]) - float(Boarding.ROOMS[room]["y"][0])) < 1.0 and not Boarding.joint(room, proom).is_empty():
		spots += Boarding.ROOMS[proom]["free"]   # (through the door after you)
	var eye_y: float = Boarding.floor_at(ppos) + (Data.FOOT_H * 0.85 if gk <= 1.0 else Data.BOARD_LOS_Y)
	var eye := Vector3(ppos.x, eye_y, ppos.z)
	var aim: Vector3 = -s.player.global_basis.z
	var right := Vector3(aim.x, 0, aim.z).normalized().cross(Vector3.UP)
	var want: Array = (Data.GUARD_TAC_RANGE.get(str(t["role"]), Data.GUARD_TAC_RANGE["hold"]) as Array).map(func(v): return float(v) * gk)
	var duck: bool = float(t["duck"]) > 0.0
	var best := me
	var bs := -INF
	for f in spots:
		var q := Vector3(float(f[0]), me.y, float(f[1]))
		var d := Vector2(q.x - ppos.x, q.z - ppos.z).length()
		var sees: bool = s.board_wall_t(eye, Vector3(q.x, eye_y, q.z)) >= 1.0
		var sc := 0.0
		if duck: sc += 60.0 if not sees else -20.0   # hurt: out of your sight
		else: sc += 50.0 if sees else -10.0 - d * 0.5   # (no shot from anywhere: the spot nearest you, to come and find you)
		if d < float(want[0]): sc -= (float(want[0]) - d) * 2.5 / gk
		elif d > float(want[1]): sc -= (d - float(want[1])) * 1.2 / gk
		var sideways := Vector3(q.x - ppos.x, 0, q.z - ppos.z).normalized().dot(right)
		if str(t["role"]) == "left": sc += -sideways * 22.0
		elif str(t["role"]) == "right": sc += sideways * 22.0
		var step := me.distance_to(q)
		if step < Data.GUARD_TAC_MIN_STEP * GiantDeck.k(): sc -= 30.0   # he moves
		sc -= step * 0.25 / gk
		for o: Dictionary in s.enemies:   # clear of the others' spots
			if o == e or not o.has("tac"): continue
			var od: float = (o["tac"]["at"] as Vector3).distance_to(q)
			if od < Data.GUARD_TAC_APART * gk: sc -= (Data.GUARD_TAC_APART * gk - od) * 5.0 / gk
		sc += s._rng.randf() * 6.0
		if sc > bs:
			bs = sc
			best = q
	return best

## His step this frame: straight to his spot at a run, whichever way he faces.
static func vel(e: Dictionary, n: Node3D, to: Vector3) -> Vector3:
	var d := Vector3(to.x - n.global_position.x, 0, to.z - n.global_position.z)
	if d.length() < 1.2: return Vector3.ZERO
	return d.normalized() * run()
