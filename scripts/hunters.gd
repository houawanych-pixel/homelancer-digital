class_name Hunters
extends Node
## v13.651 (owner, Dec 28 2026): the two enemies nobody can make peace with, out in space.
##   CORONAE: beings of light that feed on suns. A couple in every sun; many round the suns and worlds of systems no faction holds, with one giant
##   battleship; and now and then, never announced, one comes out of a sun and goes for whatever is near. Only what destroys shields hurts them.
##   CYBERMORPHS: machines. They raid stations and worlds.
## Neither uses trade lanes: they follow you through warp, and their cruise disruptors knock your warp drive out. A station or world under
## attack calls for help. There is no pay in it: they are a threat, not a job.
## One small node per system (space.gd: _setup makes it, _process ticks it, _damage_enemy asks corona_hit).

var s                       # the SpaceSystem
var t := 0.0
var nests: Array = []       # [{at: Vector3, units: [], big: {} or null, left, awake}]
var event := {}             # the attack going on: {who, target, meter, lead, units, t, state}
var roll_t := 0.0
var chase_t := 0.0          # s they have been after you
var warp_on := 0.0          # s you have been at warp with them behind you
var disrupt_cd := 0.0
var shot := {}              # a disruptor bolt on its way {node, t, from}
var said := {}
var disrupted := 0          # (tests)
static var force := ""      # (tests) "corona" / "cybermorph": the next roll is that attack
static var off := false     # (tests of other things)
static var chance := not OS.get_cmdline_user_args().has("--autotest")   # (the route tests are left in peace: an attack only when asked for)

static func attach(space) -> void:
	if off or space.surface_mode or space.boarding: return
	var h := Hunters.new()
	h.name = "Hunters"
	h.s = space
	space.add_child(h)
	space.hunters = h
	h._nests()

## a system no faction holds
static func unclaimed(sys: Dictionary) -> bool:
	return not Factions.has(str(sys.get("faction", ""))) and FleetCatalog.holder(sys) == "" and not SystemBuilder.is_enemy_space(sys)

# ---------------------------------------------------------------- the Coronae's look: a stand-in hull made of light
static var _mats := {}      # size -> [the hull's light, its glow]
const LIGHT := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float k = 1.0;   // (so the light runs along a needle and a battleship alike)
varying vec3 lp;
void vertex() { lp = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz * k; }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float flow = 0.5 + 0.5 * sin(lp.z * 9.0 + lp.y * 5.0 - TIME * 3.5 + sin(lp.x * 7.0 + TIME) * 1.6);
	vec3 deep = vec3(0.93, 0.26, 0.02);
	vec3 gold = vec3(1.0, 0.7, 0.18);
	ALBEDO = mix(mix(deep, gold, flow * 0.8), vec3(1.0, 0.97, 0.86), clamp(rim * 1.25, 0.0, 1.0));
}
"""
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float power = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float beams = 0.55 + 0.25 * sin(a * 7.0 + TIME * 0.6) + 0.2 * sin(a * 13.0 - TIME * 0.9) + 0.15 * sin(a * 23.0 + TIME * 1.7);   // (a sun's rays)
	float body = pow(max(0.0, 1.0 - r), 2.4);
	float g = body * mix(1.0, beams * 1.5, smoothstep(0.1, 0.5, r));
	ALBEDO = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.86, 0.5), body) * g * power;
}
"""
static func light_up(e: Dictionary, size: float) -> void:
	if not _mats.has(size):
		var hull := ShaderMaterial.new()
		hull.shader = Shader.new()
		hull.shader.code = LIGHT
		hull.set_shader_parameter("k", 2.0 / size)
		var glow := ShaderMaterial.new()
		glow.shader = Shader.new()
		glow.shader.code = GLOW
		glow.set_shader_parameter("power", 1.5 if size < 500.0 else 0.85)
		_mats[size] = [hull, glow]
	for c in (e["node"] as Node3D).find_children("*", "GeometryInstance3D", true, false):
		var gi := c as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if gi is MeshInstance3D: gi.material_override = _mats[size][0]
	var h := MeshInstance3D.new()
	h.name = "Halo"
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * size
	h.mesh = qm
	h.material_override = _mats[size][1]
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.extra_cull_margin = size
	(e["node"] as Node3D).add_child(h)

func _corona(kind: String, at: Vector3, home: Vector3) -> Dictionary:
	var e: Dictionary = s.spawn_unit(kind, at, home)
	e["corona"] = true
	e["hunter"] = true
	e["provoked"] = true
	e["group"] = -77
	e["node"].name = "%s %d" % [str(e["def"]["name"]), s._enemy_serial]
	e["node"].remove_meta("pilot")
	light_up(e, float(e["def"]["glow"]))
	if bool(e["def"].get("capital", false)):
		e["l"] = 0.0
		e["r"] = 0.0
		e["invasion"] = true
	return e

## your shots on one: only what is made to destroy shields does anything
func corona_hit(e: Dictionary, dmg: float, hit: Vector3, sf: float) -> void:
	var at: Vector3 = e["node"].global_position if hit == Vector3.INF else hit
	wake(e)
	if sf < Data.CORONA_SHIELD_SHARE:
		s._spark(at, Color(1.0, 0.8, 0.4), 5.0, 0.15)
		if t - float(said.get("shrug", -99.0)) > 12.0:
			said["shrug"] = t
			_aurora("Our shots go right through it: there's no hull there, only energy. You need a gun that destroys shields, like the Nexus Blue Shieldbreaker. If you don't have one, run!")
		return
	e["sh"] = float(e["sh"]) - dmg * sf
	e["sh_cd"] = 8.0
	s._spark(at, Color(0.4, 0.8, 1.0), 9.0, 0.22)
	s._popup(at, "-%d" % roundi(dmg * sf), Color(0.45, 0.85, 1.0))
	Sfx.play("shield_hit", -14.0, 1.2)
	if float(e["sh"]) <= 0.0:
		s._spark(at, Color(1.0, 0.95, 0.8), 60.0 if bool(e["def"].get("capital", false)) else 24.0, 0.5)
		s._destroy_unit(e)

func _aurora(line: String) -> void:
	s.hail_face = "evee"
	s.hail.emit("Aurora", line, false)

# ---------------------------------------------------------------- where they live
func _nests() -> void:
	if s.sun_pos == Vector3.INF: return
	var rr := RandomNumberGenerator.new()
	rr.randomize()
	var toward := func(from: Vector3, to: Vector3) -> Vector3: return (to - from).normalized()
	var free := unclaimed(s.sys)
	var d1: Vector3 = toward.call(s.sun_pos, s.planet.global_position if is_instance_valid(s.planet) else Vector3.ZERO)
	_nest(s.sun_pos + (d1 + _off(rr) * 0.35).normalized() * s.sun_radius * Data.CORONA_SUN_AT, Data.CORONA_IN_SUN if not free else Data.CORONA_ROUND_SUN, false)
	if free and is_instance_valid(s.planet):
		var pr := float(s.planet.get_meta("radius", 3000.0))
		var side: Vector3 = (toward.call(s.planet.global_position, s.sun_pos) + _off(rr) * 0.5).normalized()
		_nest(s.planet.global_position + side * (pr + Data.CORONA_WORLD_OFF), Data.CORONA_ROUND_WORLD, true)
func _off(rr: RandomNumberGenerator) -> Vector3: return Vector3(rr.randfn(0, 1), rr.randfn(0, 0.3), rr.randfn(0, 1))
func _nest(at: Vector3, n: int, big: bool) -> void:
	nests.append({"at": at, "n": n, "big": big, "units": [], "lead": {}, "left": Data.CORONA_SWARM if big else 0, "awake": false, "built": false})

## they are put there when you are near enough to see them (their hull comes with a content pack)
func _build(q: Dictionary) -> void:
	q["built"] = true
	for i in int(q["n"]):
		q["units"].append(_corona("corona_ray", (q["at"] as Vector3) + Vector3(s._rng.randfn(0, 1), s._rng.randfn(0, 0.4), s._rng.randfn(0, 1)) * 260.0, q["at"]))
	if bool(q["big"]): q["lead"] = _corona("corona_battleship", q["at"], q["at"])

func ready_models(who: String) -> bool:
	var pk := "hostile_unknown" if who == "corona" else "hostile_cybermorph"
	if Packs.is_ready(pk): return true
	Packs.request(pk)
	return false

func wake(e: Dictionary) -> void:
	if e.get("chaser", false): return
	for q in nests:
		if q["units"].has(e) or (not (q["lead"] as Dictionary).is_empty() and is_same(q["lead"], e)):
			_wake_nest(q)
			return
	_after_you(e)
func _after_you(e: Dictionary) -> void:
	e["chaser"] = true
	e["invasion"] = true   # (it does not lose sight of you at 1.4 km, as a patrol does)
	e["aggro"] = true
func _wake_nest(q: Dictionary) -> void:
	if bool(q["awake"]): return
	q["awake"] = true
	chase_t = 0.0
	for e in q["units"]: if s.enemies.has(e): _after_you(e)
	Sfx.play("alarm", -10.0, 0.7)
	_aurora("Something is moving out of the light... They're Coronae! They eat suns. Go, go, go!" if bool(q["big"]) else "There's something alive in that sun. Coronae! They've seen us.")

# ---------------------------------------------------------------- every frame
func tick(dt: float) -> void:
	t += dt
	if not is_instance_valid(s.player) or s.surface_mode or s.boarding: return
	var pp: Vector3 = s.player.global_position
	for q in nests:
		var d: float = pp.distance_to(q["at"])
		if not bool(q["built"]):
			if d < Data.CORONA_SEE_AT and ready_models("corona"): _build(q)
			continue
		q["units"] = (q["units"] as Array).filter(func(e): return s.enemies.has(e))
		if not bool(q["awake"]):
			if d < Data.CORONA_WAKE and not s.cloaked and s.controls: _wake_nest(q)
			continue
		_pour(q["lead"], q, dt)
	if nests.any(func(q): return bool(q["awake"])) or str(event.get("who", "")) == "corona": s.call_cd = maxf(s.call_cd, 5.0)   # (they have no radio, and nothing to say)
	_event_tick(dt)
	_chase(dt)
	if event.is_empty() and s.controls and (s.sun_pos != Vector3.INF or force == "cybermorph"):
		roll_t += dt
		if force != "" or roll_t >= Data.HUNTER_ROLL_EVERY:
			roll_t = 0.0
			if force == "corona" or (force == "" and chance and randf() < Data.CORONA_CHANCE): _attack("corona")
			elif force == "cybermorph" or (chance and randf() < Data.CYBER_CHANCE and Factions.has(str(s.sys.get("faction", "")))): _attack("cybermorph")

## a battleship lets its swarm out, a few at a time, never more than so many flying (phones)
func _pour(lead: Dictionary, q: Dictionary, dt: float) -> void:
	if lead.is_empty() or not s.enemies.has(lead) or int(q["left"]) <= 0: return
	q["cd"] = float(q.get("cd", 0.0)) - dt
	if float(q["cd"]) > 0.0 or (q["units"] as Array).size() >= Data.CORONA_OUT: return
	q["cd"] = 0.45
	q["left"] = int(q["left"]) - 1
	var n: Node3D = lead["node"]
	var dir: Vector3 = (s.player.global_position - n.global_position).normalized()
	var e := _corona("corona_ray", n.global_position + dir * 500.0 + Vector3(s._rng.randfn(0, 1), s._rng.randfn(0, 0.5), s._rng.randfn(0, 1)) * 140.0, n.global_position)
	e["vel"] = dir * 90.0
	if q.get("event", false): e["home"] = event["target"].global_position
	_after_you(e)
	q["units"].append(e)

# ---------------------------------------------------------------- after you, warp or no warp
func chasers() -> Array:
	return s.enemies.filter(func(e): return is_instance_valid(e.get("node")) and not bool(e["def"].get("capital", false)) and (bool(e.get("chaser", false))
		or (bool(e.get("aggro", false)) and (str(e.get("faction", "")) == "Cybermorph" or str(e["def"].get("faction", "")) == "Cybermorph") and not s.cloaked)))

func _chase(dt: float) -> void:
	disrupt_cd = maxf(0.0, disrupt_cd - dt)
	_shot_tick(dt)
	var ch := chasers()
	if ch.is_empty() or s.cloaked:
		warp_on = 0.0
		if s.cloaked: _give_up()
		return
	chase_t += dt
	var P: Node3D = s.player
	var warp: bool = s.warp_state == "on"
	for e in ch:
		if str(e["def"].get("faction", "")) == "Cybermorph": _after_you(e)
	if chase_t > Data.HUNTER_CHASE_TIME and event.is_empty() and not s.sys.get("enemy_faction", "") == "Cybermorph":
		_give_up()
		return
	var back: Vector3 = (-s.vel).normalized() if s.vel.length() > 5.0 else P.global_basis.z
	var up := Vector3.UP
	var side := back.cross(up).normalized()
	for i in ch.size():
		var e: Dictionary = ch[i]
		var n: Node3D = e["node"]
		if event.has("units") and (event["units"] as Array).has(e) and not warp and n.global_position.distance_to(P.global_position) > 4000.0: continue   # (busy with the station)
		var place: Vector3 = P.global_position + back * (520.0 + 46.0 * (i % 7)) + side * ((i % 5) - 2.0) * 90.0 + up * ((i / 5) % 4 - 1.5) * 60.0
		var d := n.global_position.distance_to(P.global_position)
		if warp:   # in the same warp as you: they stay on your tail
			e["warping"] = float(e.get("warping", 0.0)) + dt
			if float(e["warping"]) < 0.8 + 0.12 * (i % 10): continue   # (one after the other)
			n.global_position = place if d > 1800.0 else n.global_position.lerp(place, minf(1.0, dt * 3.0)) + s.vel * dt
			SpaceSystem.face(n, (P.global_position - n.global_position).normalized())
			e["vel"] = s.vel
		else:
			if float(e.get("warping", 0.0)) > 0.0:
				e["warping"] = 0.0
				e["vel"] = (P.global_position - n.global_position).normalized() * float(e["def"]["speed"])
			if d > Data.HUNTER_LEASH:   # left behind: it warps in after you
				e["late"] = float(e.get("late", 0.0)) + dt
				if float(e["late"]) > 1.5 + 0.2 * (i % 10):
					e["late"] = 0.0
					n.global_position = place + back * 300.0
					s._spark(n.global_position, Color(1.0, 0.9, 0.6), 18.0, 0.3)
	if warp:
		warp_on += dt
		if warp_on > 1.5 and t - float(said.get("warp", -99.0)) > 40.0:
			said["warp"] = t
			_aurora("They're in the warp with us! %d of them, right behind." % ch.size())
		if warp_on > Data.DISRUPT_AFTER and disrupt_cd <= 0.0 and shot.is_empty(): _disruptor(ch)
	else: warp_on = 0.0

## the cruise disruptor: a slow bright bolt you can see coming; it knocks the warp drive out
func _disruptor(ch: Array) -> void:
	var from: Node3D = ch[0]["node"]
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 9.0
	sm.height = 18.0
	sm.radial_segments = 12
	sm.rings = 6
	m.mesh = sm
	m.material_override = s._glow_mat(Color(0.7, 0.4, 1.0))
	m.name = "CruiseDisruptor"
	s.add_child(m)
	m.global_position = from.global_position
	shot = {"node": m, "t": 0.0, "off": from.global_position - s.player.global_position}
	Sfx.play("missile_lock_beep", -2.0, 0.7)
	s.message.emit("CRUISE DISRUPTOR INCOMING!")
func _shot_tick(dt: float) -> void:
	if shot.is_empty(): return
	shot["t"] = float(shot["t"]) + dt
	var k := float(shot["t"]) / Data.DISRUPT_FLY
	var m: Node3D = shot["node"]
	if k < 1.0:
		m.global_position = s.player.global_position + (shot["off"] as Vector3) * (1.0 - k)
		return
	m.queue_free()
	shot = {}
	disrupt_cd = Data.DISRUPT_EVERY
	if s.warp_state == "off": return   # (you dropped out first: it flies past)
	disrupted += 1
	s._spark(s.player.global_position, Color(0.75, 0.5, 1.0), 40.0, 0.4)
	s.hit_shake = maxf(s.hit_shake, 1.0)
	Sfx.play("shield_hit", -2.0, 0.6)
	s.autopilot = null
	s.drop_warp("CRUISE DISRUPTOR HIT: your warp drive is out! Fight them off.")

## they turn back (you hid, or it has gone on long enough)
func _give_up() -> void:
	var any := false
	for q in nests:
		if not bool(q["awake"]): continue
		any = true
		q["awake"] = false
		q["left"] = Data.CORONA_SWARM if bool(q["big"]) else 0
		for e in q["units"]:
			if s.enemies.has(e):
				(e["node"] as Node).queue_free()
				s.enemies.erase(e)
		q["units"] = []
		if (q["lead"] as Dictionary).is_empty() or s.enemies.has(q["lead"]):
			for i in int(q["n"]): q["units"].append(_corona("corona_ray", (q["at"] as Vector3) + Vector3(s._rng.randfn(0, 1), s._rng.randfn(0, 0.4), s._rng.randfn(0, 1)) * 260.0, q["at"]))
	chase_t = 0.0
	if any: _aurora("They've turned back to their light. We're clear.")

# ---------------------------------------------------------------- an attack on a station or a world
func _attack(who: String) -> void:
	force = ""
	if not ready_models(who):
		roll_t = Data.HUNTER_ROLL_EVERY - 5.0   # (its ships are still coming down: again in a moment)
		force = who
		return
	var tg: Node3D = s.station if is_instance_valid(s.station) else s.planet
	if is_instance_valid(s.planet) and is_instance_valid(s.station) and randf() < 0.35: tg = s.planet
	if tg == null: return
	var from: Vector3
	if who == "corona": from = s.sun_pos + (tg.global_position - s.sun_pos).normalized() * s.sun_radius * 1.02
	else: from = tg.global_position + Vector3(s._rng.randfn(0, 1), s._rng.randfn(0, 0.2), s._rng.randfn(0, 1)).normalized() * 60000.0
	var r: float = float(tg.get_meta("radius", 400.0))
	var aside: Vector3 = ((from - tg.global_position).normalized() + Vector3(s._rng.randfn(0, 0.25), 0.12, s._rng.randfn(0, 0.25))).normalized()
	var stand: Vector3 = tg.global_position + aside * (r + Data.RAID_STAND_OFF)
	var lead: Dictionary
	if who == "corona": lead = _corona("corona_battleship", from, stand)
	else:
		lead = s.spawn_unit("cybermorph_dreadnought", from, stand)
		lead["provoked"] = true
		lead["invasion"] = true
		lead["hunter"] = true
		lead["l"] = 0.0
		lead["r"] = 0.0
		lead["faction"] = "Cybermorph"
		lead["node"].name = "Cybermorph Dreadnought"
	event = {"who": who, "target": tg, "name": str(tg.name), "meter": 100.0, "lead": lead, "units": [], "t": 0.0, "state": "coming", "from": from, "stand": stand, "left": Data.CORONA_SWARM if who == "corona" else Data.CYBER_WAVE, "event": true, "n": 0}
	SpaceSystem.face(lead["node"], (stand - from).normalized())
	Sfx.play("alarm", -4.0, 0.8)
	if who == "corona": _aurora("Pilot... the sun just moved. Something huge is coming out of it!")
	else: _aurora("Warp signatures, a lot of them. Cybermorphs, coming in on %s!" % event["name"])

func _event_tick(dt: float) -> void:
	if event.is_empty(): return
	var lead: Dictionary = event["lead"]
	var tg: Node3D = event["target"]
	if not is_instance_valid(tg):
		event = {}
		return
	event["t"] = float(event["t"]) + dt
	var up: bool = s.enemies.has(lead) and is_instance_valid(lead.get("node"))
	if str(event["state"]) == "coming":
		var k := clampf((float(event["t"]) - 3.0) / Data.RAID_COMES, 0.0, 1.0)
		if up:
			(lead["node"] as Node3D).global_position = (event["from"] as Vector3).lerp(event["stand"], 1.0 - pow(1.0 - k, 3.0))
			lead["cd"] = 2.0
		if k < 1.0 and up: return
		event["state"] = "on"
		s.hail.emit("%s Control" % event["name"], "[scared]MAYDAY, MAYDAY! %s is under attack by %s! Any ship that can hear this: help us!" % [event["name"], "the Coronae" if event["who"] == "corona" else "Cybermorphs"], false)
		s.message.emit("%s IS UNDER ATTACK. Drive them off: destroy the %s.%s" % [str(event["name"]).to_upper(), "Corona battleship" if event["who"] == "corona" else "Cybermorph dreadnought", " Only guns that destroy shields hurt it." if event["who"] == "corona" else ""])
		if up and s.nav_route.is_empty(): s.set_destination(lead["node"])
		_sign(tg)
		return
	event["units"] = (event["units"] as Array).filter(func(e): return s.enemies.has(e))
	var near: bool = s.player.global_position.distance_to(event["stand"]) < Data.RAID_NEAR
	if up:
		if event["who"] == "corona": _pour_event(lead, dt, "corona")
		else: _pour_event(lead, dt, "cybermorph")
	else:   # its battleship is gone: the rest break off
		for e in event["units"]:
			if s.enemies.has(e):
				s._spark((e["node"] as Node3D).global_position, Color(1.0, 0.9, 0.6), 18.0, 0.3)
				(e["node"] as Node).queue_free()
				s.enemies.erase(e)
		_end(true)
		return
	# they fire on it; it holds for a few minutes
	event["cd"] = float(event.get("cd", 0.0)) - dt
	if float(event["cd"]) <= 0.0 and near:
		event["cd"] = 0.35
		var src: Array = [lead] + (event["units"] as Array).slice(0, 4)
		var f: Vector3 = (src[s._rng.randi() % src.size()]["node"] as Node3D).global_position
		var to: Vector3 = tg.global_position + Vector3(s._rng.randfn(0, 1), s._rng.randfn(0, 1), s._rng.randfn(0, 1)).normalized() * float(tg.get_meta("radius", 400.0)) * 0.5
		s._spawn_bolt(f, (to - f).normalized() * 900.0, 0.0, Color(1.0, 0.75, 0.3) if event["who"] == "corona" else Color(1.0, 0.2, 0.75), "fx", minf(3.0, f.distance_to(to) / 900.0))
	event["meter"] = float(event["meter"]) - dt * 100.0 / Data.RAID_HOLDS
	var lb = event.get("label")
	if lb != null and is_instance_valid(lb): (lb as Label3D).text = "UNDER ATTACK  ·  SHIELDS %d%%" % int(ceil(maxf(0.0, float(event["meter"]))))
	if float(event["meter"]) < 35.0 and not event.has("said35"):
		event["said35"] = true
		s.hail.emit("%s Control" % event["name"], "[scared]Our shields are failing! We can't hold much longer!", false)
	if float(event["meter"]) <= 0.0:
		for e in [lead] + (event["units"] as Array):
			if s.enemies.has(e):
				(e["node"] as Node).queue_free()
				s.enemies.erase(e)
		_end(false)

func _pour_event(lead: Dictionary, dt: float, who: String) -> void:
	event["pcd"] = float(event.get("pcd", 0.0)) - dt
	var out: int = Data.CORONA_OUT if who == "corona" and s.player.global_position.distance_to(event["stand"]) < Data.RAID_NEAR else Data.CYBER_OUT
	if float(event["pcd"]) > 0.0 or int(event["left"]) <= 0 or (event["units"] as Array).size() >= out: return
	event["pcd"] = 0.6
	event["left"] = int(event["left"]) - 1
	var n: Node3D = lead["node"]
	var at: Vector3 = n.global_position + ((event["target"] as Node3D).global_position - n.global_position).normalized() * 480.0 + Vector3(s._rng.randfn(0, 1), s._rng.randfn(0, 0.5), s._rng.randfn(0, 1)) * 160.0
	var e: Dictionary
	if who == "corona": e = _corona("corona_ray", at, event["stand"])
	else:
		var g: Array = s.spawn_mission_group(at, "Cybermorph", 1, 2, "", -9)
		if g.is_empty(): return
		e = g[0]
		e["home"] = event["stand"]
		e["hunter"] = true
	if s.player.global_position.distance_to(event["stand"]) < Data.RAID_NEAR: _after_you(e)
	event["units"].append(e)

func _sign(tg: Node3D) -> void:
	var lb := Label3D.new()
	lb.name = "UnderAttack"
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.fixed_size = true
	lb.pixel_size = 0.0011
	lb.font_size = 40
	lb.outline_size = 10
	lb.modulate = Color(1.0, 0.45, 0.3)
	tg.add_child(lb)
	lb.position = Vector3(0, float(tg.get_meta("radius", 400.0)) * 1.1, 0)
	event["label"] = lb

func _end(won: bool) -> void:
	var lb = event.get("label")
	if lb != null and is_instance_valid(lb): (lb as Node).queue_free()
	var own := str(s.sys.get("faction", ""))
	if won:
		s.hail.emit("%s Control" % event["name"], "[smile]They're running! You saved us, pilot. %s won't forget it." % event["name"], false)
		if Factions.has(own): Factions.adjust(own, Data.RAID_REP)   # (no pay: they remember it)
	else:
		s.hail.emit("%s Control" % event["name"], "[sad]Our shields are gone... they took what they came for and left. We're still here. Barely.", false)
	s.message.emit("%s: the attack is over." % event["name"])
	chase_t = 0.0
	event = {}
