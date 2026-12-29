class_name PlayShip
## v13.597 (owner: "Test it yourself from the mission board, phone-sized, start to finish"): a player with a stick and a trigger.
## It takes the boarding job off the station's board, flies to the ship, breaks its shield and presses BOARD; EJECTs from the mech
## at the last mech room, walks the rooms with the stick held (real walls, furniture and doors), shoots each card guard until he
## drops his card, rides the stairs and lifts, does the job, walks all the way back and leaves. Nothing is teleported aboard.
##   HL_PLAYSHIP=sabotage|capture|rescue   HL_SHOT_DIR=...   (run with --fixed-fps 60)
var t: Node            # autotest
var main: Node
var s: Node
var STEP := 2.0
var gk := 1.0   # v13.650: the size of the place against a people ship (GiantDeck): 1, or a machine ship, where the mech walks it all
var cells := {}        # floor y -> {Vector2i: room}
var log_: Array = []
var steps_walked := 0.0
var stuck_at := ""
var seen_rooms := {}
var fallbacks: Array = []

func say(x: String) -> void:
	print("[play] ", x)
	log_.append(x)

func shot(name: String) -> void:
	if OS.get_environment("HL_SHOT_DIR") == "": return
	RenderingServer.render_loop_enabled = true
	for i in 6: await t.get_tree().process_frame
	await t._capture("play_" + name)
	RenderingServer.render_loop_enabled = OS.get_environment("HL_DRAW") != ""

func run(test: Node, kind: String) -> void:
	t = test
	main = t.main
	if kind == "reach":
		reach(OS.get_environment("HL_PLAYID").trim_suffix("_random"))
		return
	main.start_game()
	await t._until(func(): return main.state == "flight", 10.0)
	await t._wait(1.0)
	if kind == "hunters":
		await hunters_run()
		return
	var pid := OS.get_environment("HL_PLAYID")
	if pid.begins_with("station_"):
		await station_visit(pid.trim_prefix("station_").capitalize(), kind)
		return
	if pid.begins_with("facility_"):
		await facility(pid, kind)
		return
	# ---- the mission board (a Unity station lists its rival's big ships)
	var sid := OS.get_environment("HL_PLAYID") if OS.get_environment("HL_PLAYID") != "" else "imperium_capital"
	var rnd := sid.ends_with("_random")   # (a faction's random ship: HL_PLAYID=<faction>_random)
	var foe := sid.split("_")[0].capitalize() if rnd else str(FleetCatalog.get_entry(sid)["faction"])
	var sys := "solara"
	if foe != "Imperium" and not GiantDeck.is_giant(foe):   # the first system whose station belongs to that faction's rival: its board has the job
		for q in Data.SYSTEMS:
			var st = Data.SYSTEMS[q].get("station", {})
			if st is Dictionary and str((st as Dictionary).get("kind", "station")) == "station" and Factions.rival(str(Factions.owner_of(st, Data.SYSTEMS[q]))) == foe and not SystemBuilder.is_enemy_space(Data.SYSTEMS[q]) and not (st as Dictionary).is_empty():
				sys = str(q)
				break
	var own := str(Factions.owner_of(Data.SYSTEMS[sys]["station"], Data.SYSTEMS[sys]))
	say("the job is on the board at %s (%s, %s)" % [str(Data.SYSTEMS[sys]["station"]["name"]), sys, own])
	if Factions.hostile(own):   # (their station would arrest you at the dock: a new pilot has to win the Savagers over before he sees their jobs)
		Factions.set_neutral(own)
		say("%s hate a new pilot: standing set to neutral first" % own)
	main._load_system(sys, "station")
	await t._until(func(): return main.state == "flight" and main.space.sys_id == sys, 15.0)
	await t._wait(1.0)
	main.dock_walk = false   # (docked straight into the station's pages)
	main.dock(main.space.station)
	await t._until(func(): return main.state == "hub" and main.hub.visible, 60.0)
	t._check("%s: docked at the station" % kind, main.state == "hub" and main.hub.visible, main.state)
	main.hub.show_screen("boarding")
	await t._wait(0.4)
	await shot("%s_1_board" % kind)
	var jobs: Array = BoardingJobs.offers(sys, own).filter(func(o): return str(o["id"]) == sid and bool(o.get("random", false)) == rnd)
	t._check("%s: %s has its three jobs on the board (the Capital's come first)" % [kind, sid], jobs.size() == 3 and str(BoardingJobs.offers(sys, own)[0]["id"]) .ends_with("_capital"), str(jobs.map(func(o): return o["kind"])))
	var want: Array = jobs.filter(func(o): return str(o["kind"]) == (kind if kind != "tour" else "sabotage"))
	if want.is_empty(): return
	var row := "Take_Board_" + str(want[0]["key"])
	var take := main.hub.find_child(row, true, false) as Button
	var brief := main.hub.find_child("Brief_" + row, true, false) as Button
	if brief != null: brief.pressed.emit()
	await t._wait(0.3)
	take = main.hub.find_child(row, true, false) as Button
	t._check("%s: it is on the mission board" % kind, take != null, main.hub.last_read.left(200))
	if take == null: return
	take.pressed.emit()
	await t._wait(0.3)
	t._check("%s: ACCEPT takes that job" % kind, str(main.hub.board_job.get("kind", "")) == str(want[0]["kind"]), str(main.hub.board_job.get("title", "")))
	if rnd and OS.get_environment("HL_DEAL") != "": main.hub.board_job["deal"] = OS.get_environment("HL_DEAL")   # (one deal again)
	say("job taken: %s; the ship: %s" % [main.hub.board_job.get("title", ""), main.hub.board_job.get("id", "")])
	if rnd:
		var rw := main.hub.find_child(row, true, false) as Control
		var up: Node = rw
		while up != null and not up is ScrollContainer: up = up.get_parent()
		if up != null: (up as ScrollContainer).ensure_control_visible(rw)
		await t._wait(0.3)
		await shot("%s_1_taken" % kind)
		t._check("%s: only this job shows as yours" % kind, main.hub.find_children("Accepted_Take_Board_*", "", true, false).size() == 1 and str(main.hub.board_job["id"]) in BoardingJobs.random_hulls(foe), str(main.hub.board_job["id"]))
	if kind != "tour" and OS.get_environment("HL_PLAYSKIP") == "":
		if not await fly(kind): return
	else: await beside_it()
	await t._until(func(): return main.space.board_ready, 10.0)
	await shot("%s_2_outside" % kind)
	t._check("%s: shield down beside the ship: the game offers BOARD" % kind, main.space.prompt() == "board", main.space.prompt())
	var t0 := Time.get_ticks_msec()
	main._on_hud("board")
	await t._until(func(): return main.state == "flight" and is_instance_valid(main.space) and main.space.boarding and main.hud.visible, 150.0)
	s = main.space
	say("aboard in %.1f s, %d rooms placed" % [(Time.get_ticks_msec() - t0) / 1000.0, CardRooms.placed])
	await t._wait(0.5)
	gk = GiantDeck.k()
	if gk > 1.0: STEP = 2.0 * gk
	RenderingServer.render_loop_enabled = OS.get_environment("HL_DRAW") != ""
	if kind == "tour":
		await tour()
		return
	await inside(kind)

func inside(kind: String) -> void:
	var F: Dictionary = Boarding.INFO["fleet"]
	var b: Dictionary = s.board
	t._check("%s: you come aboard in the mech, in the launch lock" % kind, GS.form == "mech" and not s.escape_pilot and room() == "sbay", room())
	await shot("%s_3_launch_lock" % kind)
	if gk > 1.0:
		t._check("%s: a machine ship: no room is too low for the mech, and the crew are mechs" % kind, Boarding.ROOMS.values().all(func(R): return not bool(R.get("pilot", false))) and s.enemies.filter(func(e): return bool(e.get("soldier", false))).all(func(e): return e.has("giant") and bool(e["mech"])), "")
	else:
		if not await on_foot(kind): return
	if Boarding.INFO.has("terminal"):   # a random place: Aurora has no map until she is at the terminal
		var T: Dictionary = Boarding.INFO["terminal"]
		say("deal %s, %d rooms, dealt in %d tries" % [Boarding.INFO.get("deal", ""), Boarding.ROOMS.size(), CardShuffle.last_tries])
		t._check("%s: Aurora has no map yet: no route, no marks" % kind, s.aurora_blind() and s.fleet_waypoint() == s.BLIND_LINE and s.fleet_route().is_empty(), "")
		await shot("%s_5_map_before" % kind)
		var tok: bool = await go(Vector3(float(T["at"][0]), 6.0, float(T["at"][2])), 7.0 * gk)
		await t._wait(0.4)
		var fm: Dictionary = b["fleet"]
		t._check("%s: at the terminal, before any locked door, she plugs in: every floor mapped, the first step marked" % kind, tok and bool(fm.get("plugged", false)) and (fm["mapped"] as Dictionary).size() == Boarding.deck_names().size() and bool(fm.get("wp_on", false)) and not s._fleet_has(1), stuck_at)
		await walk_to(CardRooms.spot(room()), 3.0 * gk)
		s.yaw = atan2(-(float(T["at"][0]) - s.player.global_position.x), -(float(T["at"][2]) - s.player.global_position.z))
		s.pitch = 0.0
		await t._wait(0.5)
		await shot("%s_5_terminal" % kind)
	# ---- the cards, floor by floor, and the job
	var ok := true
	var fl: Dictionary = b["fleet"]
	var need := int(fl.get("need", 0))
	if OS.get_environment("HL_JUMP") != "":   # (a look at the last fight only: every card in hand, straight to the job's room)
		for k in range(1, need + 1): b["fleet"]["cards"][k] = true
		var jt: Vector3 = fl["target_at"]
		s.player.global_position = CardRooms.spot(Boarding.room_at(jt)) + Vector3(0, 6, 0)
		await t._wait(1.0)
	for k in range(1, need + 1):
		if s._fleet_has(k): continue
		var g := carrier(k)
		if g.is_empty():
			t._check("%s: somebody carries the %s card" % [kind, ShipInterior.KEY_NAME[k]], false, "")
			return
		var at: Vector3 = (g["node"] as Node3D).global_position
		say("%s card: %s in %s" % [ShipInterior.KEY_NAME[k], (g["node"] as Node3D).name, Boarding.room_at(at)])
		if not await go(at, 24.0 * gk): break
		await fight(g, k, kind)
		if not s._fleet_has(k):
			t._check("%s: beating the %s guard gives his card" % [kind, ShipInterior.KEY_NAME[k]], false, "")
			return
	t._check("%s: every card taken from its guard on foot (%d)" % [kind, need], range(1, need + 1).all(func(k): return s._fleet_has(k)) and stuck_at == "", stuck_at)
	if stuck_at != "": return
	if bool(Boarding.INFO.get("facility", false)):   # (one run a facility: the other two jobs' rooms are walked to as well)
		for q in F["targets"]:
			if str(q) == kind: continue
			var oat: Array = F["targets"][q]["at"]
			var there: bool = await go(Vector3(float(oat[0]), float(oat[1]) + 6.0, float(oat[2])), 26.0 if str(q) == "sabotage" else 14.0)
			t._check("%s: the way to the %s job's room is open too" % [kind, q], there, stuck_at)
	var tgt: Vector3 = fl["target_at"]
	ok = await go(tgt, (26.0 if kind == "sabotage" else 14.0) * gk)
	t._check("%s: walked to the %s" % [kind, Boarding.ROOMS[str(F["targets"][kind]["room"])]["label"]], ok, stuck_at)
	await shot("%s_6_target" % kind)
	if kind == "sabotage": await shoot_until(b["core"], func(): return bool(fl["done"]), 180.0)
	elif kind == "capture":
		await shoot_until(fl["captain"], func(): return bool(fl["done"]) or not s.enemies.has(fl["captain"]), 150.0)
		if not bool(fl["done"]):
			main._on_hud("tractor")
			await t._until(func(): return bool(fl["done"]), 6.0)
	else:
		await go((fl["hostage"] as Node3D).global_position, 5.0 if gk <= 1.0 else 12.0)
		await t._until(func(): return bool(fl.get("pod", false)), 6.0)
		s.tractor()
		await t._until(func(): return bool(fl["done"]), 8.0)
	t._check("%s: the job is done" % kind, bool(fl["done"]), "")
	await shot("%s_7_done" % kind)
	# ---- all the way back, and out
	var back: Vector3 = Boarding.START_AT
	ok = await go(back, 6.0 if gk <= 1.0 else 12.0, true)
	t._check("%s: walked all the way back to the launch lock" % kind, ok or not is_instance_valid(s) or main.state != "flight", stuck_at)
	RenderingServer.render_loop_enabled = true
	await t._until(func(): return main.state == "flight" and is_instance_valid(main.space) and not main.space.boarding, 40.0)
	t._check("%s: out of the ship, back in space" % kind, main.state == "flight" and not main.space.boarding, main.state)
	await shot("%s_8_out" % kind)
	say("walked %d m through %d rooms; helped by the test: %s" % [int(steps_walked), seen_rooms.size(), str(fallbacks) if not fallbacks.is_empty() else "never"])

## HL_PLAYSHIP=reach HL_PLAYID=<faction>_random: 30 deals of its random ship, each floor flooded with somebody your size: every room of it in one piece
func reach(f: String) -> void:
	var bad: Array = []
	for sd in 30:
		Boarding.use(Boarding.fleet_layout("shuffle:ship:%s:%d" % [f, sd]))
		cells = {}
		gk = GiantDeck.k()
		if gk > 1.0: STEP = 2.0 * gk
		for k in Boarding.ROOMS: CardRooms.close_gaps(Boarding.ROOMS[k])
		for y in 4:
			var g := grid(y * 170.0, 1.9 if gk <= 1.0 else 6.0)
			var all := {}
			for c in g: all[g[c]] = true
			var hit := {}
			var from: Vector2i = g.keys()[0]
			var seen := {from: true}
			var q: Array = [from]
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				hit[g[c]] = true
				for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if g.has(c + n) and not seen.has(c + n):
						seen[c + n] = true
						q.append(c + n)
			if hit.size() < all.size(): bad.append([sd, y + 1, all.keys().filter(func(k): return not hit.has(k)) if hit.size() * 2 > all.size() else hit.keys()])
	t._check("30 deals of the %s random ship: every room can be walked to" % f, bad.is_empty(), str(bad).left(900))

func on_foot(kind: String) -> bool:
	# ---- the mech: through its own door into the hangar, and no further
	var hang := "sbay"
	for d in Boarding.ROOMS["sbay"]["cdoors"]: if float(d[4]) > 10.0: hang = str(d[5])   # (a mech-size door: into the hangar)
	var ok := true
	if hang != "sbay": ok = await walk_to(CardRooms.spot(hang), 1.0, 5.0)
	t._check("%s: the mech walks from the launch lock into the hangar" % kind, ok and room() == hang, "%s %s" % [room(), stuck_at])
	await shot("%s_4_hangar" % kind)
	var kept := true
	for d in Boarding.ROOMS[hang]["cdoors"]:
		if float(d[4]) > 10.0: continue
		var c := door_mid(d)
		await push(c, 3.0)
		var over: float = absf((s.player.global_position.x if str(d[0]) == "x" else s.player.global_position.z) - float(d[1]))
		if room() != hang or over < 2.0: kept = false
	t._check("%s: a people door keeps the mech in the hangar" % kind, kept, room())
	main._on_hud("eject")
	await t._wait(1.0)
	t._check("%s: EJECT puts the pilot on foot" % kind, s.escape_pilot and s.pilot_rig != null, "")
	await shot("%s_5_on_foot" % kind)
	return true

## HL_PLAYSHIP=tour: a picture from inside every room (the pilot stands with his back to the far side, looking at the middle)
func tour() -> void:
	var ids: Array = Boarding.ROOMS.keys()
	if OS.get_environment("HL_ROOMS") != "": ids = Array(OS.get_environment("HL_ROOMS").split(","))
	if gk <= 1.0: main._on_hud("eject")
	await t._wait(0.6)
	for k in ids:
		var R: Dictionary = Boarding.ROOMS[k]
		var mid := CardRooms.spot(k)
		var at := mid
		for f in R["free"]: if Vector2(f[0], f[1]).distance_to(Vector2(mid.x, mid.z)) > Vector2(at.x, at.z).distance_to(Vector2(mid.x, mid.z)): at = Vector3(f[0], mid.y, f[1])
		s.player.global_position = Vector3(at.x, mid.y + 6.0, at.z)
		var r: Array = R["r"]
		s.yaw = atan2(-((float(r[0]) + float(r[1])) * 0.5 - at.x), -((float(r[2]) + float(r[3])) * 0.5 - at.z))
		s.pitch = 0.0
		keep_alive()
		await t._wait(0.7)
		await shot("room_%s" % k)
		say("%s: pilot shown %s, camera %s of %s, pulled in %.1f m, view %s" % [k, s.model.is_visible_in_tree(), str(s._cam_rel), str(s._cam_off), s.cam_clipped, GS.view])

func room() -> String: return Boarding.room_at(s.player.global_position)
func door_mid(d: Array) -> Vector3:
	var u := (float(d[2]) + float(d[3])) * 0.5
	return Vector3(float(d[1]), s.player.global_position.y, u) if str(d[0]) == "x" else Vector3(u, s.player.global_position.y, float(d[1]))
func carrier(k: int) -> Dictionary:
	for e in s.enemies: if int(e.get("card", 0)) == k and is_instance_valid(e.get("node")): return e
	return {}
func live() -> bool: return is_instance_valid(s) and s == main.space and s.boarding and main.state == "flight"
func keep_alive() -> void:   # (the bot doesn't dodge: it is kept on its feet; what is tested is the ship)
	GS.hull = GS.max_hull()

func beside_it() -> void:   # (straight to the ship, its shield down: for a look at the rooms only)
	main.hub.launch_btn.pressed.emit()
	await t._until(func(): return main.state == "flight" and not main.hub.visible and is_instance_valid(main.board_ship), 60.0)
	var ship: Node3D = main.board_ship
	for e in main.space.enemies.duplicate():
		if e.get("node") != null and is_instance_valid(e["node"]) and main.board_escort.has(e): e["node"].queue_free(); main.space.enemies.erase(e)
	t._tp(ship.global_transform * Vector3((ship.get_meta("hit_half") as Vector3).x + 150.0, 0, 0), ship.global_position)
	await t._wait(0.5)
	main.board_damage(5000.0)

## LAUNCH, GO TO (the autopilot flies there), guns on the hull until the shield fails, then in close: as a player does it
func fly(kind: String) -> bool:
	for i in 3:   # (it can send you to the hangar page first)
		main.hub.launch_btn.pressed.emit()
		if await t._until(func(): return not main.hub.visible, 20.0): break
	await t._until(func(): return main.state == "flight" and is_instance_valid(main.space) and not main.hub.visible and is_instance_valid(main.board_ship), 60.0)
	var ok: bool = main.state == "flight" and not main.hub.visible and is_instance_valid(main.board_ship)
	t._check("%s: LAUNCH takes you out, the ship is out there" % kind, ok, main.state)
	if not ok: return false
	await t._wait(2.0)
	await shot("%s_2_launched" % kind)
	if OS.get_environment("HL_BEHIND") != "":   # the worst place for the ship to wait: straight through the station from where you launch
		var st0: Vector3 = main.space.station.global_position
		main.board_ship.global_position = st0 + (st0 - main.space.player.global_position).normalized() * 40000.0
	var ship: Node3D = main.board_ship
	s = main.space
	say("the ship waits %.1f km away, %d fighters with it" % [s.player.global_position.distance_to(ship.global_position) / 1000.0, main.board_escort.size()])
	RenderingServer.render_loop_enabled = OS.get_environment("HL_DRAW") != ""
	main._on_hud("goto")
	var secs := 0
	while main.board_hull_dist(s.player.global_position) > 700.0 and secs < 400:
		await t._wait(1.0)
		keep_alive()
		secs += 1
		if s.autopilot == null and secs % 5 == 0: main._on_hud("goto")
		if secs == 30 and s.vel.length() < 1.0:
			say("  not moving: state %s, autopilot %s, controls %s, warp %s, holding %s, hud %s, docks with %s, contacts %s" % [main.state, str(s.autopilot), s.controls, s.warp_state, s.holding, main.hud.visible, s.prompt(), str(s.enemies.filter(func(e): return is_instance_valid(e["node"]) and (e["node"] as Node3D).global_position.distance_to(s.player.global_position) < 5000.0).map(func(e): return (e["node"] as Node).name))])
			await shot("%s_2_stopped" % kind)
		if secs % 30 == 0: say("  %d s: %.1f km to go, %.0f m/s" % [secs, main.board_hull_dist(s.player.global_position) / 1000.0, s.vel.length()])
	ok = main.board_hull_dist(s.player.global_position) <= 700.0
	t._check("%s: GO TO flies you to the ship" % kind, ok, "%d s, %.1f km short" % [secs, main.board_hull_dist(s.player.global_position) / 1000.0])
	if not ok or OS.get_environment("HL_FLYONLY") != "": return false   # (HL_FLYONLY=1: just the flight out)
	await shot("%s_2_arrive" % kind)
	s.autopilot = null
	secs = 0
	while main.board_power() > 50.0 and secs < 240 * 60:
		s.target = ship
		aim_at(ship)
		s.fire_held = true
		main.hud.move_vec = Vector2.ZERO
		s.move = Vector2(0, -1) if main.board_hull_dist(s.player.global_position) < 150.0 else (Vector2(0, 1) if main.board_hull_dist(s.player.global_position) > 600.0 else Vector2.ZERO)
		keep_alive()
		await t.get_tree().process_frame
		secs += 1
	s.fire_held = false
	t._check("%s: your guns bring its shield down" % kind, main.board_power() <= 50.0, "%d %% after %d s" % [int(main.board_power()), secs / 60])
	secs = 0
	while not s.board_ready and secs < 60 * 60:   # in close
		aim_at(ship)
		s.move = Vector2(0, 1)
		keep_alive()
		await t.get_tree().process_frame
		secs += 1
	s.move = Vector2.ZERO
	return true

## where a person (or the mech) can stand on this floor, worked out from the same solids the game uses
func grid(y: float, pad: float) -> Dictionary:
	var key := "%d_%.1f" % [int(y), pad]
	if cells.has(key): return cells[key]
	var g := {}
	for k in Boarding.ROOMS:
		var R: Dictionary = Boarding.ROOMS[k]
		if absf(float(R["y"][0]) - y) > 1.0: continue
		var r: Array = R["r"]
		var ol := Boarding.outline(k)
		for ix in range(int(floor(float(r[0]) / STEP)), int(ceil(float(r[1]) / STEP)) + 1):
			for iz in range(int(floor(float(r[2]) / STEP)), int(ceil(float(r[3]) / STEP)) + 1):
				var p := Vector2(ix, iz) * STEP
				if not Geometry2D.is_point_in_polygon(p, ol): 
					var on_door := false
					for d in R["cdoors"]:
						var u := p.y if str(d[0]) == "x" else p.x
						var v := p.x if str(d[0]) == "x" else p.y
						if absf(v - float(d[1])) < STEP and u > float(d[2]) and u < float(d[3]): on_door = true
					if not on_door: continue
				var ok := true
				for i in ol.size():
					var a := ol[i]
					var b := ol[(i + 1) % ol.size()]
					if CardRooms._is_door(R, a, b): continue
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < pad: ok = false; break
				if ok:
					for bx in R["solid"]:
						if p.x > float(bx[0]) - pad and p.x < float(bx[1]) + pad and p.y > float(bx[2]) - pad and p.y < float(bx[3]) + pad: ok = false; break
				if ok: g[Vector2i(ix, iz)] = k
	cells[key] = g
	return g

func path(from: Vector3, to: Vector3, reach: float, pad: float, round_mechs := true) -> Array:
	var y := Boarding.deck_y(from)
	var g := grid(y, pad)
	var shut := {}
	for d in s.board_doors:   # a door whose card you don't have is a wall
		if absf(float(d["base"]) - y) > 1.0 or int(d.get("key", 0)) <= 0 or s._fleet_has(int(d["key"])): continue
		var c: Vector3 = d["center"]
		for ix in range(-3, 4): for iz in range(-3, 4): shut[Vector2i(int(round(c.x / STEP)) + ix, int(round(c.z / STEP)) + iz)] = true
	for e in (s.enemies if round_mechs else []):   # and he walks round a mech, not into it
		if not is_instance_valid(e.get("node")) or bool(e.get("soldier", false)) or not bool(e.get("walker", false)): continue
		var c: Vector3 = (e["node"] as Node3D).global_position
		if absf(c.y - y) > 20.0 or Vector2(c.x - to.x, c.z - to.z).length() < 6.0: continue
		for ix in range(-2, 3): for iz in range(-2, 3): shut[Vector2i(int(round(c.x / STEP)) + ix, int(round(c.z / STEP)) + iz)] = true
	var a := Vector2i(int(round(from.x / STEP)), int(round(from.z / STEP)))
	if not g.has(a):
		var bd := INF
		for c in g:
			var dd := Vector2(c).distance_to(Vector2(from.x, from.z) / STEP)
			if dd < bd: bd = dd; a = c
	var prev := {a: a}
	var q: Array = [a]
	var qi := 0
	var goal = null
	var best := INF
	while qi < q.size():
		var c: Vector2i = q[qi]
		qi += 1
		var dd := (Vector2(c) * STEP).distance_to(Vector2(to.x, to.z))
		if dd < best: best = dd; goal = c
		if dd <= maxf(reach, STEP): break
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var e: Vector2i = c + n
			if prev.has(e) or not g.has(e) or shut.has(e): continue
			if n.x != 0 and n.y != 0 and not (g.has(c + Vector2i(n.x, 0)) and g.has(c + Vector2i(0, n.y))): continue
			prev[e] = c
			q.append(e)
	if goal == null or best > maxf(reach, STEP * 1.6): return []
	var out: Array = []
	var c2: Vector2i = goal
	while c2 != a:
		out.push_front(Vector3(c2.x * STEP, from.y, c2.y * STEP))
		c2 = prev[c2]
	return out

func stick(on: bool) -> void:
	main.hud.move_vec = Vector2(0, -1) if on else Vector2.ZERO
	s.move = Vector2(0, 1) if on else Vector2.ZERO

func push(to: Vector3, sec: float) -> void:   # hold the stick at a point for a while
	for i in int(sec * 60.0):
		var p: Vector3 = s.player.global_position
		s.yaw = atan2(-(to.x - p.x), -(to.z - p.z))
		stick(true)
		keep_alive()
		await t.get_tree().process_frame
	stick(false)

func walk_to(to: Vector3, reach: float, pad := 1.9) -> bool:
	if gk > 1.0: pad = 6.0   # (the mech)
	for attempt in 4:
		var wps := path(s.player.global_position, to, reach, pad)
		if wps.is_empty(): wps = path(s.player.global_position, to, reach, pad, false)
		if wps.is_empty():
			if Vector2(to.x - s.player.global_position.x, to.z - s.player.global_position.z).length() <= maxf(reach, 4.0): return true
			stuck_at = "no way from %s to %s on %s" % [room(), Boarding.room_at(to), Boarding.deck_name(Boarding.deck_y(s.player.global_position))]
			say(stuck_at)
			return false
		var i := 0
		var still := 0
		var last: Vector3 = s.player.global_position
		var fr := 0
		while i < wps.size():
			if not live(): stick(false); return true
			var p: Vector3 = s.player.global_position
			while i < wps.size() - 1 and Vector2(wps[i].x - p.x, wps[i].z - p.z).length() < 2.4 * (1.0 if gk <= 1.0 else 2.2): i += 1
			var w: Vector3 = wps[i]
			var d := Vector2(w.x - p.x, w.z - p.z).length()
			if d < 1.6 * (1.0 if gk <= 1.0 else 2.2): i += 1; continue
			s.yaw = atan2(-(w.x - p.x), -(w.z - p.z))
			s.pitch = 0.0
			stick(true)
			keep_alive()
			seen_rooms[room()] = true
			await t.get_tree().process_frame
			fr += 1
			if fr % 30 == 0:
				var moved := Vector2(s.player.global_position.x - last.x, s.player.global_position.z - last.z).length()
				steps_walked += moved
				still = still + 1 if moved < 1.0 else 0
				last = s.player.global_position
				if still >= 5: break
		stick(false)
		if i >= wps.size():
			stuck_at = ""
			return true
		say("held up at %s in %s, going to %s (try %d)" % [str(s.player.global_position.round()), room(), str(wps[i]), attempt + 1])
		for e in s.enemies.duplicate():   # (somebody stands in the way: shoot him, as anyone would)
			if live() and is_instance_valid(e.get("node")) and (bool(e.get("soldier", false)) or not s.escape_pilot and bool(e.get("walker", false))) and (e["node"] as Node3D).global_position.distance_to(s.player.global_position) < (9.0 if s.escape_pilot else 14.0):   # (in the mech: an enemy mech in the doorway too)
				await shoot_until(e, func(): return not s.enemies.has(e), 4.0 if bool(e.get("soldier", false)) else 15.0, false)
		if attempt == 1:
			var pp: Vector3 = s.player.global_position
			say("   vel %s controls %s move %s keypad %s riding %s phase %s prev %s spot %s" % [str(s.vel), s.controls, str(s.move), str(s.keypad.keys()), str(s._elev.filter(func(e): return bool(e["ride"])).size()), str(s.board.get("phase")), str(s._board_prev), str(s.freeze_t) if "freeze_t" in s else "-"])
			for m in 6:
				var q0: Vector3 = s.player.global_position
				s.yaw = atan2(-(wps[i].x - q0.x), -(wps[i].z - q0.z))
				stick(true)
				await t.get_tree().process_frame
				say("   frame: %s -> %s vel %s fwd %s" % [str(q0), str(s.player.global_position), str(s.vel), str(-s.player.global_basis.z)])
			for bx in s.surf_boxes:
				if (bx[1] as AABB).grow(4.0).has_point(pp): say("   by box %s of %s" % [str(bx[1]), str((bx[0] as Node).name) if is_instance_valid(bx[0]) else "-"])
			for sg in s.board_segs:
				if Vector2(pp.x, pp.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(pp.x, pp.z), sg[1], sg[2])) < 4.0 and pp.y > float(sg[3]) and pp.y < float(sg[4]): say("   by wall %s %s" % [str(sg[1]), str(sg[2])])
			for e in s.enemies:
				if is_instance_valid(e.get("node")) and (e["node"] as Node3D).global_position.distance_to(pp) < 14.0: say("   by %s at %s" % [(e["node"] as Node).name, str((e["node"] as Node3D).global_position.round())])
			for d in s.board_doors:
				if (d["center"] as Vector3).distance_to(pp) < 16.0: say("   by door %s open %.2f key %s sealed %s" % [str(d["center"]), float(d["open"]), str(d.get("key", 0)), str(d.get("sealed", false))])
		await push(s.player.global_position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)) * gk, 0.6)
	stuck_at = "stuck in %s at %s" % [room(), str(s.player.global_position.round())]
	await shot("stuck")
	return false

## to any place on the ship: the lifts and stairs on the way are ridden
func go(to: Vector3, reach: float, leaving := false) -> bool:
	var ty := Boarding.deck_y(to)
	say("  going from %s %s to %s %s" % [room(), str(s.player.global_position.round()), Boarding.room_at(to), str(to.round())])
	for hop in 12:
		if not live(): return leaving
		var y := Boarding.deck_y(s.player.global_position)
		if absf(ty - y) < 1.0: return await walk_to(to, reach)
		var way := ride_plan(y, ty)
		if way.is_empty():
			stuck_at = "no ride from %s to %s with the cards in hand" % [Boarding.deck_name(y), Boarding.deck_name(ty)]
			say(stuck_at)
			return false
		var e: Dictionary = way[0]
		say("  floor %d, wants %d: takes %s from %s %s" % [int(y), int(ty), str(e["label"]), room(), str(s.player.global_position.round())])
		var here := ""
		for st in e["stops"]: if absf(float(st[1]) - y) < 1.0: here = str(st[0])
		var c: Vector2 = s._stop_c(here)
		if not await walk_to(Vector3(c.x, y, c.y), 1.0 * gk): return false
		await push(Vector3(c.x, y, c.y), 0.2)
		var sh := OS.get_environment("HL_SHOT_DIR") != "" and not shots_done.has(str(way[1]))
		if (e["stops"] as Array).size() > 2 or Boarding.INFO.has("cards"):   # (v13.602: every ride on a card ship is its button)
			await t._until(func(): return not s.lift_choice().is_empty(), 12.0)
			main._on_hud("lift_up" if float(way[1]) > y else "lift_down")
		if not await t._until(func(): return bool(e["ride"]), 12.0):
			stuck_at = "the %s doesn't leave %s" % [str(e["label"]), Boarding.deck_name(y)]
			say(stuck_at + " prompt '%s'" % s.prompt())
			return false
		if sh: await shot("ride_%d" % int(way[1]))
		await t._until(func(): return not bool(e["ride"]), 20.0)
		shots_done[str(way[1])] = true
		await t._wait(0.3)
		say("%s to %s" % [str(e["label"]), Boarding.deck_name(Boarding.deck_y(s.player.global_position))])
		if absf(Boarding.deck_y(s.player.global_position) - float(way[1])) > 1.0:
			if (e["stops"] as Array).size() <= 2: return false
		if sh: await shot("floor_%d" % int(way[1]))
	return false
var shots_done := {}

## the next ride towards a floor: [lift, the floor it takes you to]. Only stops you can walk to and have the card for
func ride_plan(y: float, ty: float) -> Array:
	var q: Array = [[y, s.player.global_position, []]]
	var seen := {}
	while not q.is_empty():
		var n: Array = q.pop_front()
		var ny: float = n[0]
		if absf(ny - ty) < 1.0: return n[2]
		for e in s._elev:
			var st: Array = e["stops"]
			for i in st.size():
				if absf(float(st[i][1]) - ny) > 1.0: continue
				var c: Vector2 = s._stop_c(str(st[i][0]))
				var from: Vector3 = n[1]
				if Vector2(from.x, from.z).distance_to(c) > 6.0 * gk and path(Vector3(from.x, ny + 6.0, from.z), Vector3(c.x, ny, c.y), 1.0 * gk, 1.9 if gk <= 1.0 else 6.0).is_empty(): continue
				for j in [i - 1, i + 1]:
					if j < 0 or j >= st.size() or seen.has(str(st[j][0])): continue
					var nd := int((e["need"] as Dictionary).get(str(st[j][0]), 0))
					if nd > 0 and not s._fleet_has(nd): continue
					seen[str(st[j][0])] = true
					var c2: Vector2 = s._stop_c(str(st[j][0]))
					q.append([float(st[j][1]), Vector3(c2.x, float(st[j][1]) + 6.0, c2.y), n[2] if not (n[2] as Array).is_empty() else [e, float(st[j][1])]])
	return []

func aim_at(n: Node3D, up := 0.0) -> void:
	var p: Vector3 = s.player.global_position
	var a: Vector3 = n.global_position + Vector3(0, up, 0)
	s.yaw = atan2(-(a.x - p.x), -(a.z - p.z))
	s.pitch = clampf(atan2(a.y - p.y, Vector2(a.x - p.x, a.z - p.z).length()), -0.6, 0.6)

func shoot_until(e: Dictionary, done: Callable, sec: float, follow := true) -> void:
	for i in int(sec * 60.0):
		if done.call() or not live(): break
		if s.enemies.has(e) and is_instance_valid(e.get("node")):
			aim_at(e["node"])
			s.target = e["node"]
			if i % 300 == 200:
				var np: Vector3 = (e["node"] as Node3D).global_position
				say("   (hit_r %s dormant %s locked %s, near him %s, crew near %s, things near %s)" % [str(e["def"].get("hit_r")), str(e.get("dormant")), str(e.get("locked")),
					str(s.enemies.filter(func(o): return is_instance_valid(o.get("node")) and (o["node"] as Node3D).global_position.distance_to(np) < 12.0).map(func(o): return [str((o["node"] as Node3D).name), o.get("hp"), o.get("locked")])),
					str(s.life.civs.filter(func(c): return (c["node"] as Node3D).global_position.distance_to(np) < 25.0).map(func(c): return [c["state"], (c["node"] as Node3D).global_position.round()])) if s.life != null else "",
					str(s.life.props.filter(func(c): return (c["aabb"] as AABB).get_center().distance_to(np) < 25.0).map(func(c): return [c["broken"], c.get("hp"), c["aabb"]])) if s.life != null else ""])
				say("   shooting from %s at %s: hp %s, sight %s, wall %s, energy %.0f, bolts %s" % [str(s.player.global_position.round()), str(np.round()), str(e.get("hp")), s.board_los(e["node"]), str(s.board_wall_hit(s.player.global_position, np)), GS.energy, str(s.bolts.filter(func(b): return str(b.get("owner")) == "player" and is_instance_valid(b["node"])).map(func(b): return [(b["node"] as Node3D).global_position.round(), (b["vel"] as Vector3).round()]).slice(0, 3))])
				for bx in s.surf_boxes:
					if CardRooms.real_box(bx).has_point(s.player.global_position): say("   INSIDE a box: %s of %s (top %.1f), solid ones %s" % [str(bx[1]), str((bx[0] as Node).name) if is_instance_valid(bx[0]) else "-", float(bx[2]) if bx.size() > 2 else -1.0, str(Boarding.room_at(s.player.global_position))])
			if follow and i % 120 == 119 and not e.get("board_core", false) and (not s.board_los(e["node"]) or Vector2((e["node"] as Node3D).global_position.x - s.player.global_position.x, (e["node"] as Node3D).global_position.z - s.player.global_position.z).length() > 30.0):
				s.fire_held = false
				await walk_to((e["node"] as Node3D).global_position, (20.0 if s.board_los(e["node"]) else 7.0) * gk)
			if follow and i % 480 == 479 and not e.get("board_core", false) and is_instance_valid(e.get("node")):   # (one of the crew cowers in the line of fire and takes every shot: step round him, as anybody would)
				s.fire_held = false
				await walk_to(CardRooms.spot(room()) if i % 960 > 500 else (e["node"] as Node3D).global_position, 4.0)
		s.fire_held = i % 240 < 170   # (bursts: the gun's energy comes back in between)
		keep_alive()
		await t.get_tree().process_frame
	s.fire_held = false
	stuck_at = ""   # (a side step in a fight that found no room is not being stuck)

func fight(g: Dictionary, k: int, kind: String) -> void:
	await shoot_until(g, func(): return s._fleet_has(k) or not s.enemies.has(g), 45.0 if gk <= 1.0 else 120.0)
	if not s._fleet_has(k) and not s.enemies.has(g):   # (he drops it: walk over it)
		await t._wait(0.5)
	if k == 1: await shot("%s_card" % kind)
	if not s._fleet_has(k) and s.enemies.has(g):
		fallbacks.append("%s guard" % ShipInterior.KEY_NAME[k])
		s._destroy_unit(g)
		await t._wait(0.4)
	say("%s card in hand: %s" % [ShipInterior.KEY_NAME[k], s._fleet_has(k)])

## HL_PLAYID=station_<faction> HL_PLAYSHIP=visit: dock, WALK THE STATION, on foot to every service on every floor (ENTER opens its page, BACK TO DECK), and back to the ship.
## =alarm: their lockdown: from the cells to your ship. =tour: a picture of every room
func station_visit(fac: String, kind: String) -> void:
	var sys := ""
	for q in Data.SYSTEMS:
		if main.card_station(str(q)).ends_with("station_%s.json" % fac.to_lower()) and not SystemBuilder.is_enemy_space(Data.SYSTEMS[q]):
			sys = str(q)
			break
	t._check("%s: %s has a station with the tabletop's rooms" % [kind, fac], sys != "", sys)
	if sys == "": return
	if Factions.hostile(fac): Factions.set_neutral(fac)
	main._load_system(sys, "station")
	await t._until(func(): return main.state == "flight" and main.space.sys_id == sys, 15.0)
	await t._wait(1.0)
	main.dock_walk = false
	main.dock(main.space.station)
	await t._until(func(): return main.state == "hub" and main.hub.visible, 60.0)
	t._check("%s: docked at %s" % [kind, main.hub.base.get("name", "")], main.state == "hub" and main.hub.visible, main.state)
	if kind == "alarm": main._escape_in_space()
	else: main.walk_station()
	await t._until(func(): return main.state == "flight" and is_instance_valid(main.space) and main.space.boarding and main.hud.visible, 150.0)
	s = main.space
	await t._wait(0.5)
	t._check("%s: the station inside is made of the tabletop's rooms (%d)" % [kind, CardRooms.placed], CardRooms.placed > 4 and SpaceSystem.card_station(), "")
	RenderingServer.render_loop_enabled = OS.get_environment("HL_DRAW") != ""
	if kind == "tour":
		await tour()
		return
	if kind == "alarm":
		t._check("alarm: you start on foot in the cells, everybody after you", s.escape_pilot and str(Boarding.ROOMS[room()]["label"]) == "DETENTION CELLS" and s.stealth == "alert", "%s %s" % [room(), s.stealth])
		await shot("alarm_1_cells")
	else:
		t._check("visit: aboard in the launch lock, a guest", room() == "sbay" and s.stealth == "neutral", "%s %s" % [room(), s.stealth])
		await shot("visit_1_lock")
		main._on_hud("eject")
		await t._wait(1.0)
		t._check("visit: every service has its room", s.station_spots.size() == SpaceSystem.CARD_SERVICES.size(), str(s.station_spots.size()))
		var spots: Array = s.station_spots.duplicate()
		spots.sort_custom(func(a, b): return (a["pos"] as Vector3).y < (b["pos"] as Vector3).y)
		for sp in spots:
			var ok: bool = await go((sp["pos"] as Vector3) + Vector3(0, 6, 0), 5.0)
			await t._wait(0.2)
			var pr: String = s.prompt()
			await shot("visit_%s" % sp["screen"])
			main._on_hud("spot")
			await t._wait(0.5)
			var opened: bool = main.state == "hub" and main.hub.visible
			await shot("visit_%s_page" % sp["screen"])
			main.back_to_deck()
			await t._wait(0.3)
			t._check("visit: walked to the %s, ENTER opens it, BACK TO DECK" % sp["label"], ok and pr == "spot" and opened and main.state == "flight" and s.stealth == "neutral", "%s prompt %s opened %s %s %s" % [stuck_at, pr, opened, main.state, s.stealth])
			if not ok: return
	var ok2: bool = await go(Boarding.START_AT, 6.0, true)
	await t._until(func(): return main.state in ["hub", "flight"] and not (is_instance_valid(main.space) and main.space.boarding), 60.0)
	t._check("%s: back to your ship, and out" % kind, (ok2 or not live()) and not main.space.boarding, "%s %s" % [stuck_at, main.state])
	RenderingServer.render_loop_enabled = true
	await shot("%s_9_out" % kind)
	say("walked %d m through %d rooms; helped by the test: %s" % [int(steps_walked), seen_rooms.size(), "never"])

## HL_PLAYID=facility_<faction>_<a|b> HL_PLAYSHIP=rescue|capture|sabotage: from the ground outside a real site of that faction, through the job, and back outside
func facility(pid: String, kind: String) -> void:
	var fac := pid.split("_")[1].capitalize()
	main.facility_pick = pid.right(1)
	var sys := ""
	for q in Data.SYSTEMS:
		if str(Data.SYSTEMS[q].get("faction", "")) == Factions.rival(fac) and str((Data.SYSTEMS[q].get("planet", {}) as Dictionary).get("id", "")) != "" and Surface.PLANETS.has(str(Data.SYSTEMS[q]["planet"]["id"])):
			sys = str(q)
			break
	t._check("%s: a world where %s holds a facility" % [kind, fac], sys != "", sys)
	if sys == "": return
	main._load_system(sys, "station")
	await t._until(func(): return main.state == "flight" and main.space.sys_id == sys, 15.0)
	var plid := str(Data.SYSTEMS[sys]["planet"]["id"])
	var site: Dictionary = {}
	site = (Surface.facility_sites(plid)[0] as Dictionary).duplicate()
	var n := 0
	var name0 := str(site["name"])
	while ["sabotage", "capture", "rescue"][absi(hash("mission:%s:%s" % [str(site.get("planet", "")), str(site["name"])])) % 3] != kind:
		n += 1
		site["name"] = "%s %d" % [name0, n]   # (a site always has the same job: another name to get the one asked for)
	say("%s on %s (%s)%s" % [site["name"], plid, sys, "" if n == 0 else ", renamed for the test"])
	main._load_surface(plid, int(site["tile"]))
	await t._until(func(): return main.state == "flight" and main.space.surface_mode, 60.0)
	await t._wait(1.0)
	for q in 60:
		if (main.space.facility_base_at(name0)[0] as Vector3) != Vector3.INF: break
		await t._wait(0.5)
	var base: Vector3 = main.space.facility_base_at(name0)[0]
	if base != Vector3.INF:
		main.space.player.global_position = base + Vector3(0, 110, 330)
		main.space.yaw = 0.0
		main.space.pitch = -0.15
		await t._wait(0.5)
	await shot("%s_0_outside" % kind)
	main.enter_facility(site)
	await t._until(func(): return main.state == "flight" and is_instance_valid(main.space) and main.space.boarding and main.hud.visible, 150.0)
	s = main.space
	await t._wait(0.5)
	t._check("%s: inside is made of the tabletop's rooms (%d), %s's people hold it" % [kind, CardRooms.placed, fac], CardRooms.placed > 4 and str(main.board_from.get("faction", "")) == fac and str(main.board_from.get("kind", "")) == kind, str(main.board_from.get("kind", "")))
	RenderingServer.render_loop_enabled = OS.get_environment("HL_DRAW") != ""
	if kind == "tour":
		await tour()
		return
	await inside(kind)
	t._check("%s: back on the ground outside" % kind, main.space.surface_mode, "")

## HL_PLAYSHIP=hunters (v13.651, scripts/hunters.gd): the couple in the sun, the chase through warp, the battleship of a system nobody holds, and an
## attack on a station by each of the two, one driven off and one not
func hunters_run() -> void:
	await into("solara")
	var H: Hunters = s.hunters
	t._check("a system with a sun has its couple of Coronae in it", H != null and H.nests.size() == 1 and int(H.nests[0]["n"]) == 2, "")
	await t._until(func(): return H.ready_models("corona") and H.ready_models("cybermorph"), 30.0)
	var q: Dictionary = H.nests[0]
	t._tp((q["at"] as Vector3) + ((q["at"] as Vector3) - s.sun_pos).normalized() * 5200.0, q["at"])
	await t._until(func(): return bool(q["awake"]) and not (q["units"] as Array).is_empty(), 10.0)
	t._check("come near and they wake and come for you", bool(q["awake"]) and (q["units"] as Array).size() == 2 and (q["units"] as Array).all(func(e): return bool(e["aggro"])), str(q["units"].size()))
	await hold(func(): return s.enemies.has(q["units"][0]) and (q["units"][0]["node"] as Node3D).global_position.distance_to(s.player.global_position) < 700.0, 40.0)
	if not (q["units"] as Array).is_empty(): aim_at(q["units"][0]["node"])
	await t._wait(0.3)
	await shot("h1_sun")
	var e0: Dictionary = q["units"][0]
	var sh0 := float(e0["sh"])
	s._damage_enemy(e0, 500.0, Vector3.INF, -1.0)
	s._damage_enemy(e0, 500.0, Vector3.INF, 0.25)
	t._check("a plain gun, a missile, a hull gun: nothing", s.enemies.has(e0) and is_equal_approx(float(e0["sh"]), sh0), "%s" % str(e0["sh"]))
	# the player's own guns: what he starts with, then the Shieldbreaker
	await gun_at(e0, 6.0)
	t._check("your first gun does nothing to it either", s.enemies.has(e0) and is_equal_approx(float(e0["sh"]), sh0), str(e0["sh"]))
	GS.credits += 700
	say(GS.buy_weapon("nx_blue"))
	var set0: Dictionary = Loadout.active_set(Loadout.current("ship"))
	say("guns: %s" % str(set0))
	for m in set0: if Data.WEAPONS.has(str(set0[m])): set0[m] = "nx_blue"
	GS.changed.emit()
	s.set_player_model()
	await gun_at(e0, 40.0)
	t._check("with the Nexus Blue Shieldbreaker it goes down", not s.enemies.has(e0), str(e0["sh"]))
	# ---- the chase
	t._tp(s.player.global_position, s.station.global_position)
	await t._wait(0.5)
	s.move = Vector2(0, 1)
	s.request_warp()
	await hold(func(): return s.warp_state == "on", 20.0, false)
	t._check("the warp drive engages with them after you", s.warp_state == "on", s.warp_state)
	var tail := 1e9
	for i in 60 * 20:
		keep_alive()
		if s.warp_state == "on":
			for e in H.chasers(): tail = minf(tail, (e["node"] as Node3D).global_position.distance_to(s.player.global_position))
		if i == 200: await shot("h2_warp")
		if H.disrupted > 0: break
		await t.get_tree().process_frame
	s.move = Vector2.ZERO
	t._check("they are in the warp behind you, and a cruise disruptor knocks your drive out", H.disrupted > 0 and s.warp_state == "off" and tail < 1600.0, "%.0f m behind, %d" % [tail, H.disrupted])
	await shot("h3_disrupted")
	H.chase_t = Data.HUNTER_CHASE_TIME + 1.0
	await t._wait(0.5)
	t._check("after a while they turn back to their sun", H.chasers().is_empty() and not bool(q["awake"]), "")
	# ---- the attacks
	for who in ["corona", "cybermorph"]:
		await into("solara")
		H = s.hunters
		var st: Node3D = s.station
		t._tp(st.global_position + (s.sun_pos - st.global_position).normalized() * (float(st.get_meta("radius", 400.0)) + 1500.0) + Vector3(900, 500, 0), st.global_position)
		Hunters.force = who
		await hold(func(): return not H.event.is_empty(), 30.0)
		t._check("%s: an attack begins, unannounced" % who, not H.event.is_empty() and str(H.event["who"]) == who, "")
		if H.event.is_empty(): continue
		await shot("h4_%s_coming" % who)
		await hold(func(): return str(H.event.get("state", "")) == "on", 40.0)
		t._check("%s: %s calls for help" % [who, H.event.get("name", "")], str(H.event.get("state", "")) == "on" and is_instance_valid(H.event.get("label")), "")
		await hold(func(): return H.event.is_empty() or (H.event["units"] as Array).size() >= 6, 30.0)
		var ld: Node3D = H.event["lead"]["node"]
		t._tp(ld.global_position + (st.global_position - ld.global_position).normalized() * 1500.0 + Vector3(0, 350, 0), ld.global_position)
		await hold(func(): return false, 2.0)
		aim_at(ld)
		await t._wait(0.2)
		await shot("h5_%s_attack" % who)
		if who == "corona":
			var rep0 := float(GS.rep.get(Factions.axis_key("Unity"), 0.0))
			s._damage_enemy(H.event["lead"], 9.0e5, Vector3.INF, 1.0)
			await hold(func(): return H.event.is_empty(), 5.0)
			t._check("corona: its battleship down, the rest are gone, and the station remembers it", H.event.is_empty() and H.chasers().is_empty() and float(GS.rep.get(Factions.axis_key("Unity"), 0.0)) != rep0, "")
		else:
			H.event["meter"] = 2.0
			await hold(func(): return H.event.is_empty(), 20.0)
			t._check("cybermorph: nobody drives them off: they leave, the station is still there to dock at", H.event.is_empty() and is_instance_valid(s.station) and H.chasers().is_empty(), "")
	# ---- a system nobody holds
	await into("void_1")
	H = s.hunters
	t._check("a system no faction holds: many round the sun, more round the world, with a battleship", H.nests.size() == 2 and int(H.nests[0]["n"]) >= 5 and bool(H.nests[1]["big"]), str(H.nests.size()))
	if H.nests.size() < 2: return
	q = H.nests[1]
	t._tp((q["at"] as Vector3) + Vector3(0, 900, 5800), q["at"])
	await hold(func(): return bool(q["awake"]), 10.0)
	await t._wait(0.3)
	await shot("h6_void")
	await hold(func(): return (q["units"] as Array).size() >= 19, 40.0)
	t._check("the battleship lets its swarm out: 20 after you at once, no more", (q["units"] as Array).size() >= 19 and (q["units"] as Array).size() <= Data.CORONA_OUT, str(q["units"].size()))
	for i in 60 * 6:   # (looking at the nearest of them)
		var nr: Array = (q["units"] as Array).filter(func(e): return s.enemies.has(e) and is_instance_valid(e["node"]))
		nr.sort_custom(func(a, b): return (a["node"] as Node3D).global_position.distance_to(s.player.global_position) < (b["node"] as Node3D).global_position.distance_to(s.player.global_position))
		if not nr.is_empty(): aim_at(nr[0]["node"])
		keep_alive()
		if i > 60 and not nr.is_empty() and (nr[0]["node"] as Node3D).global_position.distance_to(s.player.global_position) < 260.0: break
		await t.get_tree().process_frame
	await shot("h7_swarm")
	t._tp((q["lead"]["node"] as Node3D).global_position + Vector3(900, 700, 1700), (q["lead"]["node"] as Node3D).global_position)
	aim_at(q["lead"]["node"])
	await t._wait(0.3)
	await shot("h8_battleship")

func into(sys: String) -> void:
	main._load_system(sys, "station")
	await t._until(func(): return main.state == "flight" and main.space.sys_id == sys, 20.0)
	await t._wait(1.0)
	s = main.space
func hold(done: Callable, sec: float, stop := true) -> void:
	for i in int(sec * 60.0):
		if done.call(): return
		keep_alive()
		if stop: s.move = Vector2.ZERO
		await t.get_tree().process_frame
func gun_at(e: Dictionary, sec: float) -> void:
	for i in int(sec * 60.0):
		if not s.enemies.has(e): break
		aim_at(e["node"])
		s.target = e["node"]
		s.fire_held = i % 240 < 170
		keep_alive()
		await t.get_tree().process_frame
	s.fire_held = false
