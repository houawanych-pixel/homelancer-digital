class_name SpaceSystem
extends Node3D
## One star system in flight: environment, player flight, combat, AI, docking and gate proximity.

signal enemy_killed(reward: int, name: String)
signal mission_done(said: String)   # v1.5f: a mission ended (paid, or "failed")
signal player_destroyed
signal message(text: String)
signal atmosphere_entered(planet_node: Node3D) # flew into a planet that has a surface
signal tile_edge(dir: Vector2i)                 # crossed the edge of a planet tile
signal leave_atmosphere                         # climbed above the ceiling of a planet tile
signal collided(kind: String, dmg: float, k: float)   # Job L: a damaging collision (k = 0..1 how hard, for feedback)
signal board_request(e: Dictionary)   # v11.45: the mech is at a battleship's open side hangar (shield down): go inside
signal board_exit(won: bool)          # v11.45: out of the battleship again (won: the core blew and you got out)

const DOCK_RANGE_STATION := Data.DOCK_RANGE_STATION
const DOCK_RANGE_PLANET := Data.DOCK_RANGE_PLANET # measured from the planet surface
const GATE_RANGE := 640.0   # v11.89: 2x with the gates (was 320)

var sys: Dictionary
var sys_id := ""
var player: Node3D
var model: Node3D
var cam: Camera3D
var env: WorldEnvironment
var controls := true

# player flight state
var yaw := 0.0
var pitch := 0.0
var vel := Vector3.ZERO
var move := Vector2.ZERO # x strafe, y forward(+)/back(-)
var aim := Vector2.ZERO # stick deflection -1..1
var fire_held := false
var foot_aim := false     # v13.400: the pilot on foot is aiming (the camera tucks in over his shoulder)
var _foot_aim_t := 0.0
var fire_lock := false            # v1.4l: the FIRE button: on = the guns fire nonstop until you press it again
var shield_cd := 0.0
var energy_cd := 0.0
var repair_cd := 0.0
var missile_cd := 0.0
var mine_cd := 0.0
var lock_time := 0.0
var enemy_dodge_chance := Data.ENEMY_DODGE_CHANCE
var mines_live: Array = []
var loot: Array = [] # {node, vel, value, life}
var tractor_t := 0.0
# ---- planet surface mode (see surface.gd): one flat tile of a planet instead of a star system
var surface_mode := false
var planet_id := ""
var tile := 0
var tile_root: Node3D
var surf_busy := false   # a tile / atmosphere transition is running
var entering := false    # atmosphere entry from space is running
var altitude := 0.0
var _water := false
var atmo_depth := 0.0     # 0 outside a planet's outer atmosphere .. 1 at the entry sphere
var planet_hazard := 0    # 0 none, 1 warp near planet (warning), 2 warp impact
var sun_pos := Vector3.INF      # where the sun's sphere sits (INF = no sun here, e.g. on a planet)
var sun_glow: MeshInstance3D
var sun_core: MeshInstance3D
var sun_body: Node3D
var sun_surface := false        # on the surface of a star
var heat_shielded := false      # on a star with a working heat shield
var _sun_burned := false
var sun_flare := 0.0            # 0..1: how hard the sun blooms on screen (looking at it, and close)
var sun_hazard := 0             # 0 none, 1 heat warning, 2 burned up
var _atmo_rumbled := false
var _edge_warned := false
var _sky: ProceduralSkyMaterial
var player_vis := {} # the player ship's wing sections (Sections handle)
var player_spark := 3.0
signal system_used(id: String, text: String)
var warp_state := "off" # off | charging | on
var warp_t := 0.0
var engine_kill := false
var warp_drift := false   # v1.9u: engines were cut at warp, so the drift carries warp speed
var braking := false
var thrust_held := false
var boosting := false
var thrust_arc := 0.0   # v1.5n: the nose-up arc on the ship model while THRUST is on (radians)
var call_cd := 0.0
var holding := false   # stopped and staying stopped (after a full stop) until the stick moves
static var cruise_assist := true   # centred stick holds Data.CRUISE (the route test turns it off for its fixed setups)
var _particle_acc := 0.0
var _booster_want := 0.0   # v13.533: how hard the warp booster burns this frame (0 = off)
var _booster_fx: Node3D = null
signal hail(from: String, line: String, hostile: bool)
signal enemy_hail(pilot: Dictionary)
signal enemy_chatter(pilot: Dictionary, line: String)   # a generic pilot's short radio line ("[normal]..." / "[damaged]...")
var chatter_cd := 0.0
var last_chatter := {}      # {pilot, event, state, line} of the latest generic chatter (route test / debugging)
var _warp_spotted := false
var _group_serial := 0
const TAUNTS := ["Give up, cadet. Power down and we might let you drift home.",
	"Nice ship. It'll look better in our colours.",
	"You're a long way from your patrol, little lancer.",
	"Turn around now and nobody has to hear about this.",
	"Your escort isn't coming. It's just you and us."]
var gun_cd := 0.0
var mount_next := {}   # v1.9e: mount index -> time it can fire again
var shield_delay := 0.0
var hit_shake := 0.0
var autopilot: Node3D = null # fly toward this node when set
var speed_now := 0.0

# world objects
var station: Node3D
var carrier: Node3D
var planet: Node3D
var gate: Node3D
var gates: Array = []            # every gate in this system (gate = the first one)
var gate_portals: Array = []
var sun_radius: float = Data.SUN_RADIUS   # void systems have a small sun
var gate_portal: MeshInstance3D
var gate_standin: Node3D          # the code-made ring, shown until the "structures" pack arrives
var gate_model: MeshInstance3D    # the owner's jump gate ring (assets/structures/jump_gate_ring.glb)
var jump_rings: Array = []
const GATE_RING_PATH := "res://assets/structures/jump_gate_ring.glb"
const GATE_RING_SCALE := 44.0     # the model's clear opening has radius 1.0
const GATE_RING_TRIS := 5316
const JUMP_RINGS := 6
const DOCK_RING_SCALE := 26.0      # docking gate ring: opening radius, the same as the old green beacon ring
const DOCK_ARCH_SCALE := 140.0     # the arch piece is about 0.64 long: 90 m when placed
const DOCK_GATE_TRIS := 5316 + 4 * 2264
var station_model: MeshInstance3D   # the owner's station model, for stations whose data says "model"
const STATION_WIDTH := 170.0 * Data.STATION_SIZE   # the model is 1.0 wide; its ring then sits where the code-made ring was (v11.21 owner: every station twice as big)
const STATION_TRIS := 14900
var nebula_center := Vector3.ZERO
var nebula_radius := 0.0
var nebula_color := Color.WHITE
var belt_center := Vector3.ZERO
const BlockAsteroid := preload("res://scripts/block_asteroid.gd")
var asteroids: Array = []        # v1.7x: the field's block asteroids (each also has a [centre, radius] entry in rocks)
var belt_radius := 0.0
var rocks: Array = [] # [Vector3 pos, float radius]
var enemies: Array = [] # Dictionaries
var traffic: Array = []
var fleet_visitors: Array = []   # v12.97: FleetCatalog ships in their own faction's systems: {id, node, mode, ...}
var freighters: Array = []   # v11.63: the lane freighters {node, type, faction, lane, track, s, hp, max, boost_hp, boost_max, len, dead}
var _freighter_wait := 0.0   # v11.63: s until a destroyed freighter is replaced
var tanker: Node3D           # the big liquid tanker by the planet
var bolts: Array = []
var missiles_live: Array = []
var enemy_missiles: Array = []    # Job M: missiles flying at the player
var volley_queue: Array = []      # Job M: the rest of a volley, launched VOLLEY_GAP apart
var missile_warn := -1.0          # distance of the nearest missile homing on you (-1 = none)
var missiles_evaded := 0          # enemy missiles you shook off
var sig_stats := {"darts": 0, "kinks": 0, "impacts": 0, "blooms": 0, "brands": 0}   # Job N: signature attack counters
var sig_pending: Array = []       # delayed parts of a signature impact (the bloom after the punch)
var sig_brands: Array = []        # lock-brand scorches still pulsing
var _hex_mesh: ArrayMesh
var retargets := 0                # missiles that picked a new target after theirs was gone
var enemy_evades := 0             # your missiles an enemy shook off
var effects: Array = []
var popups: Array = [] # floating damage numbers: {pos, text, col, life}
var target: Node3D = null
var respawn_timer := 0.0
var in_nebula := 0.0 # 0..1 how deep inside
var in_belt := false
var time := 0.0
var _enemy_serial := 0

var _bolt_mesh: BoxMesh
var _bolt_halo: BoxMesh
var _laser_sfx_cd := 0.0
var _rng := _test_rng()   # Nov 2 (owner): the route test runs the sims on a fixed seed, so fleet battles play the same every run
static func _test_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	if "--autotest" in OS.get_cmdline_user_args(): r.seed = 1234
	return r

# ---------------------------------------------------------------- build
func setup(id: String, arrival: String) -> void:
	await _setup(id, arrival, false)

## v1.5d: the same build spread over several frames (one step a frame), for the jump: the warp effect keeps moving
## while the next system is built behind it instead of freezing for one long frame. Nothing runs here until the end.
func setup_staged(id: String, arrival: String) -> void:
	await _setup(id, arrival, true)

func _setup(id: String, arrival: String, staged: bool) -> void:
	set_process(staged == false)
	sys_id = id
	sys = Data.SYSTEMS[id]
	sun_radius = Data.SUN_RADIUS * (0.35 if sys.get("small_sun", false) else 1.0)
	_rng.seed = hash(id)
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(Data.BOLT_CORE_W, Data.BOLT_CORE_W, Data.BOLT_LEN)   # bright core (v10.6: a longer streak, Freelancer style)
	_bolt_halo = BoxMesh.new()
	_bolt_halo.size = Vector3(Data.BOLT_HALO_W, Data.BOLT_HALO_W, Data.BOLT_LEN * 1.3)    # soft glow around it, so bolts read at range and on phones
	_prof("start")
	Packs.request("kaijurai_fleet")   # v6.2: the enemy-space ships, fetched in the background
	for fpk in _fleet_packs_here(): Packs.request(fpk)   # v11.32: the factions' battleships and starfighters (v13.535: only this system's)
	var hold := FleetCatalog.holder(sys)
	if Data.HOSTILE_FLEET_FILES.has(hold): Packs.request(FleetCatalog.pack_of(hold))   # v13.383: this system's hostile fleet (its fighters and big ships)
	Packs.request("faction_fighters")   # v11.68: their Level 2 and Level 3 fighters
	Packs.request("cargo_ships")   # v11.68: the lane freighters
	_build_environment()
	_prof("environment (sky, sun, camera)")
	_build_station(sys["station"])
	if bool(sys["station"].get("hidden_hub", false)): station.visible = false   # v12.3: the uncharted areas have no port (the Kaijurai hive holds its place)
	_prof("station")
	if staged: await get_tree().process_frame
	_build_planet(sys["planet"])
	_prof("planet")
	if staged: await get_tree().process_frame
	for gd in sys["gates"]: _build_gate(gd)
	if gates.is_empty():   # v6.2: an open square has no gate: a hidden marker far away stands in (never in range)
		gate = _placeholder("-", "none", Vector3(0, -1000000, 0), {"name": "-", "to": "", "pos": Vector3(0, -1000000, 0)})
		gates = [gate]
	else:
		gate = gates[0]
		gate_portal = gate_portals[0]
		gate_standin = gate.get_meta("standin")
		_gate_model()
		if gate_model == null and not Packs.pack_ready.is_connected(_on_gate_pack): Packs.pack_ready.connect(_on_gate_pack)
	_prof("gate")
	if staged: await get_tree().process_frame
	_build_belt(sys["asteroids"])
	_build_ring()   # v1.8f
	_prof("asteroid belt")
	_build_nebula(sys["nebula"])
	_build_beacon()
	_build_buoys()   # v10.4
	_prof("nebula")
	if staged: await get_tree().process_frame
	_build_player()
	_prof("player ship")
	if staged: await get_tree().process_frame
	_named_down = {}
	_incursion = Factions.raider_of(str(sys.get("faction", ""))) if randf() < Data.INCURSION_CHANCE else ""
	faction_mech(str(sys.get("faction", "")))   # v1.9i: fetch this space's own mech early (its patrols and ground jobs use it)
	if SystemBuilder.is_unknown(sys): _spawn_zone()   # v10.8 (owner): the unknown areas hold Kaijurai carriers; v12.68: now charted zones (wildlife, pirates, drones, derelicts; the brood squares keep the carriers)
	if kaiju_space(): _spawn_kaiju_patrols()
	else: for p in (sys["patrols"] as Array).slice(0, Data.PATROL_GROUPS + (Data.ENEMY_SPACE_GROUPS if SystemBuilder.is_enemy_space(sys) else 0)): _spawn_group(p, (Data.ROSTER_PATROL_SIZE if Factions.replaces_patrols(str(sys.get("faction", ""))) else 2) + (Data.ENEMY_SPACE_EXTRA if SystemBuilder.is_enemy_space(sys) else 0))   # v1.8v: fewer wings; v6.2: more in enemy space; v11.99 (owner: "very heavy in enemy activity"): every wing out
	spawn_guard()
	spawn_bounty()
	_fleet_patrols()   # v11.38
	_prof("patrols")
	if staged: await get_tree().process_frame
	_build_traffic()
	_spawn_fleet_catalog()   # v12.97: the faction's 9-class fleet (FleetCatalog), placeholder stand-ins
	_build_carrier()
	_prof("traffic + carrier")
	if staged: await get_tree().process_frame
	_build_lanes()
	_prof("trade lanes")
	_build_freighters()   # v11.63
	place_player(arrival)
	spawn_hunters()
	set_process(true)

## One line of memory numbers (GPU textures, GPU buffers, engine RAM, node count) for load/soak testing.
static func memory_report() -> String:
	return "[memory] textures %.1f MB · buffers %.1f MB · RAM %.1f MB · nodes %d · objects %d" % [
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)]

var _prof_t := 0
## Startup timing per step, printed when HL_PROFILE is set (and always on the web, so the browser log shows it).
func _prof(step: String) -> void:
	var now := Time.get_ticks_usec()
	if step != "start" and (OS.has_feature("web") or OS.get_environment("HL_PROFILE") != ""):
		print("[profile] %s: %d ms" % [step, (now - _prof_t) / 1000])
	_prof_t = now

var launch_from: Node3D = null   # v1.9d: the 3D station you docked at (you launch from it again)
func place_player(arrival: String) -> void:
	var at: Vector3
	var face: Vector3
	player.visible = true   # (hidden when the ship blew up)
	if surface_mode:
		if station.get_meta("kind", "") == "station":
			at = dock_point(station)
			face = Vector3(0, 0, 1)
		else:
			at = Vector3(0, 1200, 0)
			face = Vector3(0, 0, -1)
		player.global_position = at
		_face(face)
		vel = -player.global_basis.z * 10.0
		_update_camera(1.0, true)
		return
	if arrival.begins_with("orbit:"):
		# climbing out of a planet tile: appear above that part of the planet, facing away from it
		# "orbit:<tile>" = the main planet; "orbit:<tile>:<planet id>" = one of the system's other planets (v1.4l)
		var parts := arrival.split(":")
		var pid: String = planet.get_meta("info")["id"]
		var centre: Vector3 = planet.global_position
		var prad: float = planet.get_meta("radius")
		if parts.size() > 2 and parts[2] != pid:
			for mp: Dictionary in sys.get("more_planets", []):
				if mp["id"] == parts[2]:
					pid = parts[2]
					centre = mp["pos"]
					prad = float(mp["radius"])
		var d := Surface.direction_from_tile(pid, int(parts[1]))
		at = centre + d * (prad * Data.ATMO_OUTER + 60.0)
		face = d
		player.global_position = at
		_face(face)
		vel = -player.global_basis.z * 30.0
		_update_camera(1.0, true)
		return
	if arrival.begins_with("edge:"):
		# v6.2: flew across the tile border from the next system: come in at this tile's opposite edge, same heading
		var e := arrival.split(":")
		player.global_position = SystemBuilder.CENTRE + Vector3(float(e[1]), float(e[2]), float(e[3]))
		yaw = float(e[4])
		pitch = float(e[5])
		player.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
		vel = -player.global_basis.z * float(e[6])
		_update_camera(1.0, true)
		return
	if arrival == "sunorbit":
		# climbing out of the star: appear outside its heat zone, on the side facing the system, flying home
		var sd := sun_pos.normalized()
		player.global_position = sun_pos - sd * (sun_radius * Data.SUN_WARN + 300.0)
		_face(-sd)
		vel = -player.global_basis.z * 30.0
		_update_camera(1.0, true)
		return
	if arrival.begins_with("gate"):
		# come out of the gate that leads back to where you came from ("gate:<system>"), else the first gate
		var ag: Node3D = gate
		for g in gates:
			if arrival == "gate:" + str(g.get_meta("info").get("to", "")): ag = g
		at = ag.global_position + ag.global_basis.z * 150.0
		face = ag.global_basis.z
	elif arrival == "planet":
		at = dock_point(planet) + (dock_point(planet) - planet.global_position).normalized() * 40.0
		face = (station.global_position - at).normalized()
	elif is_instance_valid(launch_from) and launch_from.has_meta("dock"):   # v1.9d: back out of the station you docked at
		at = dock_point(launch_from) + Vector3(0, 0, 30)
		face = Vector3(0, 0, 1)
	else:
		at = dock_point(station) + Vector3(0, 0, 30)
		face = Vector3(0, 0, 1)
	launch_from = null
	player.global_position = at
	_face(face)
	vel = -player.global_basis.z * 10.0
	_update_camera(1.0, true)

func _face(dir: Vector3) -> void:
	dir = dir.normalized()
	yaw = atan2(-dir.x, -dir.z)
	pitch = asin(clampf(dir.y, -1.0, 1.0))
	player.basis = Basis.from_euler(Vector3(pitch, yaw, 0))

func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	_pano = pano
	# the system's own painted sky (the "sky" pack, assets/sky/<system>.jpg); stars-and-haze made in code until it arrives
	if Packs.is_ready(sky_pack()) and ResourceLoader.exists(sky_path()): pano.panorama = load(sky_path())
	else:
		pano.panorama = _star_panorama(sys["sky_tint"], sys["nebula"]["color"])
		if not Packs.pack_ready.is_connected(_on_sky_pack): Packs.pack_ready.connect(_on_sky_pack)
		Packs.request(sky_pack())
	sky.sky_material = pano
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = sys["ambient"]
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = sys["star"]
	sun.light_energy = 1.25
	var d: Vector3 = (sys["sun_dir"] as Vector3).normalized()
	sun.look_at_from_position(Vector3.ZERO, d, Vector3.UP)
	add_child(sun)
	# The sun: an invisible sphere holds its place (and is the kill line); a bright core you can see from anywhere
	# and a billboard glow ride on it. It sits far out, toward the edge of the system but not on the border.
	sun_pos = SystemBuilder.sun_pos_of(sys)   # v8.9: in the middle of an unknown area, else far out along its light
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = sun_radius
	sm.height = sun_radius * 2.0
	sm.radial_segments = 48
	sm.rings = 24
	core.mesh = sm
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = (sys["star"] as Color).lerp(Color.WHITE, 0.6)
	core.material_override = cm
	core.name = "SunCore"
	core.position = sun_pos
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	sun_core = core
	sun_body = _placeholder("%s's Star" % sys["name"], "sun", sun_pos, {"id": sys_id + "_sun"})   # the real place: what you fly into
	sun_body.set_meta("radius", sun_radius)
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * sun_radius * 6.0
	glow.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _radial_texture(sys["star"], 0.0)
	glow.material_override = m
	glow.name = "Sun"
	glow.position = sun_pos
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	sun_glow = glow
	cam = Camera3D.new()
	cam.far = Data.SPACE_CAM_FAR   # v1.9k (owner: a far planet flickered on and off): far enough for every planet in the system
	cam.near = 0.5
	cam.fov = 70.0
	cam.current = true
	cam.top_level = true   # v9.1: placed by _set_cam / the draw shift, never moved with the system
	add_child(cam)

var _pano: PanoramaSkyMaterial
## Hand-made systems keep their sky in the shared "sky" pack; every other system has its own small pack (sky_<id>),
## fetched when you arrive there, so the game never downloads skies it does not show.
func sky_pack() -> String: return "sky" if Data.CORE_SYSTEMS.has(sys_id) else "sky_" + sys_id
func sky_path() -> String: return ("res://assets/sky/%s.jpg" if Data.CORE_SYSTEMS.has(sys_id) else "res://assets/skies/%s.jpg") % sys_id
func _on_sky_pack(pk: String) -> void:
	if pk == sky_pack() and _pano != null and not surface_mode and ResourceLoader.exists(sky_path()): _pano.panorama = load(sky_path())

## Job AB: the sky picture on show right now (the painted one, or the stars-and-haze made in code).
func sky_texture() -> Texture2D:
	return _pano.panorama if _pano != null else null

func _star_panorama(tint: Color, band: Color) -> ImageTexture:
	var w := 1024
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(tint * 0.35, 1.0))
	# faint galactic band of soft blobs
	var blob := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	var bc: Color = (tint * 1.4).lerp(band, 0.45)
	for by in 24:
		for bx in 48:
			var dd := Vector2((bx - 23.5) / 24.0, (by - 11.5) / 12.0).length()
			blob.set_pixel(bx, by, Color(bc.r, bc.g, bc.b, clampf(1.0 - dd, 0.0, 1.0) * 0.07))
	for i in 260:
		var x := _rng.randi_range(-24, w - 24)
		var y := int(h * 0.5 + sin(float(x) / w * TAU) * h * 0.12 + _rng.randfn(0.0, h * 0.05)) - 12
		img.blend_rect(blob, Rect2i(0, 0, 48, 24), Vector2i(x, y))
	for i in 2600:
		var x := _rng.randi_range(0, w - 1)
		var y := _rng.randi_range(0, h - 1)
		var b := pow(_rng.randf(), 3.0)
		var c := Color(0.75 + b * 0.25, 0.8 + b * 0.2, 1.0).lerp(Color(1.0, 0.85, 0.7), _rng.randf() * 0.5) * (0.35 + b * 0.9)
		img.set_pixel(x, y, c)
		if b > 0.75 and x + 1 < w: img.set_pixel(x + 1, y, c * 0.6)
	return ImageTexture.create_from_image(img)

func _radial_texture(col: Color, core: float) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - s / 2.0 + 0.5, y - s / 2.0 + 0.5).length() / (s / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 2.2) + (1.0 if d < core else 0.0) * 0.8
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _cloud_texture(col: Color, seed_v: int) -> ImageTexture:
	var s := 96
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 0.045
	n.fractal_octaves = 3
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0)
			var v := (n.get_noise_2d(x, y) + 1.0) * 0.5
			var a := clampf((1.0 - d) * 1.4, 0.0, 1.0) * clampf(v * 1.6 - 0.35, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r * (0.7 + v * 0.5), col.g * (0.7 + v * 0.5), col.b * (0.8 + v * 0.3), a))
	return ImageTexture.create_from_image(img)

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, col: Color, scl := Vector3.ONE, rot := Vector3.ZERO, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	mi.material_override = ShipFactory.mat(col, emissive, 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_station(d: Dictionary) -> void:
	station = Node3D.new()
	station.name = d["name"]
	station.position = d["pos"]
	station.set_meta("kind", "station")
	station.set_meta("info", d)
	station.set_meta("radius", 70.0)
	add_child(station)
	var c: Color = d["color"]
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 16
	cyl.rings = 1
	var box := BoxMesh.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 52.0
	torus.outer_radius = 60.0
	torus.rings = 40
	torus.ring_segments = 8
	var body := Node3D.new()
	station.add_child(body)
	if ShipFactory.has_real_model("station") or (Data.NO_STATION_STANDIN and d.has("model")):
		# real station model: 150 units tall, round docking port facing +Z (front face at about z = 45)
		# v13.258 (owner: "it loads that small round one first, then the real one: that's memory on something not needed"):
		# a station with its own model shows nothing until that model is in (you start docked inside, it loads meanwhile)
		if not (Data.NO_STATION_STANDIN and d.has("model")): body.add_child(ShipFactory.build("station"))
		for i in 5:
			for s in [-1.0, 1.0]:
				var gl := _mesh(body, BoxMesh.new(), Vector3(s * 12, -6, 64 + i * 14), Color(0.3, 1.0, 0.6), Vector3(1.2, 1.2, 1.2), Vector3.ZERO, true)
				gl.set_meta("blink", i * 0.12)
		station.set_meta("body", body)
		_station_model()
		if d.has("model") and station_model == null and not Packs.pack_ready.is_connected(_on_gate_pack): Packs.pack_ready.connect(_on_gate_pack)
		return
	_mesh(body, cyl, Vector3.ZERO, c, Vector3(14, 70, 14))
	_mesh(body, cyl, Vector3(0, 40, 0), c.darkened(0.3), Vector3(22, 10, 22))
	_mesh(body, cyl, Vector3(0, -40, 0), c.darkened(0.3), Vector3(22, 10, 22))
	_mesh(body, torus, Vector3.ZERO, c.darkened(0.15))
	for i in 4:
		var a := i * PI / 2.0
		_mesh(body, box, Vector3(cos(a) * 30, 0, sin(a) * 30), c.darkened(0.25), Vector3(48, 4, 4), Vector3(0, -rad_to_deg(a), 0))
	# solar wings
	for s in [-1.0, 1.0]:
		_mesh(body, box, Vector3(0, s * 62, 0), Color(0.12, 0.2, 0.42), Vector3(90, 1.5, 22))
	# docking bay facing +Z with guide lights
	_mesh(body, box, Vector3(0, 0, 44), c.darkened(0.4), Vector3(26, 16, 30))
	_mesh(body, box, Vector3(0, 0, 59.2), Color(0.02, 0.03, 0.05), Vector3(18, 10, 0.5))
	for i in 5:
		for s in [-1.0, 1.0]:
			var l := _mesh(body, BoxMesh.new(), Vector3(s * 12, -6, 64 + i * 14), Color(0.3, 1.0, 0.6), Vector3(1.2, 1.2, 1.2), Vector3.ZERO, true)
			l.set_meta("blink", i * 0.12)
	for i in 8:
		var a2 := i * TAU / 8.0
		_mesh(body, BoxMesh.new(), Vector3(cos(a2) * 60, 0, sin(a2) * 60), Color(1.0, 0.85, 0.5), Vector3(2, 2, 2), Vector3.ZERO, true)
	station.set_meta("body", body)
	_station_model()
	if d.has("model") and station_model == null and not Packs.pack_ready.is_connected(_on_gate_pack): Packs.pack_ready.connect(_on_gate_pack)

## A station whose data names a model (assets/structures/<model>.glb) wears it once the "structures" pack is in.
## The code-made station stays as the stand-in until then; the green docking guide lights are kept.
func _station_model() -> void:
	if station_model != null or not is_instance_valid(station) or station.get_meta("kind", "") != "station": return
	var d: Dictionary = station.get_meta("info")
	if not d.has("model") or not station.has_meta("body"): return
	if Data.is_st3d(d["model"]):   # v1.9d: the owner's 3D stations: three LODs from their own pack (v1.9q: or the RETOPO set)
		var key := str(d["model"])
		if not Packs.is_ready(key):
			_want_st3d(key)
			return
		var holder := station3d(key)
		if holder == null: return
		var body3: Node3D = station.get_meta("body")
		for ch in body3.get_children():
			if ch is Node3D and not ch.has_meta("blink"): ch.visible = false
		body3.add_child(holder)
		station_model = holder.get_meta("lod0")
		_set_box(station, holder)   # v1.9q: a box to bump into instead of the sphere
		return
	var path := "res://assets/structures/%s.glb" % d["model"]
	if not (Packs.is_ready("structures") and ResourceLoader.exists(path)): return
	var sc := (load(path) as PackedScene).instantiate()
	var found := sc.find_children("*", "MeshInstance3D", true, false)
	if not found.is_empty():
		var body: Node3D = station.get_meta("body")
		for ch in body.get_children():
			if ch is Node3D and not ch.has_meta("blink"): ch.visible = false
		station_model = MeshInstance3D.new()
		station_model.mesh = (found[0] as MeshInstance3D).mesh
		station_model.scale = Vector3.ONE * STATION_WIDTH * float(Data.STATION_MODEL_SCALE.get(d["model"], 1.0))
		station_model.rotation_degrees.y = float(Data.STATION_MODEL_YAW.get(d["model"], 0.0))
		station_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(station_model)
	sc.free()

## v1.9d (Station3D-Retopo v1): one of the owner's 3D stations as a node: LOD0 / LOD1 / LOD2 switched by distance
## (visibility ranges), scaled to the standard station width (provisional) and turned so its front (-Z in the file)
## faces the docking approach. Null until its pack is in.
func station3d(key: String, scale_k := 1.0) -> Node3D:
	var base := "res://assets/stations3d/%s" % key
	if not ResourceLoader.exists(base + ".glb"): return null
	var holder := Node3D.new()
	holder.name = "Station3D"
	holder.set_meta("station3d", key)
	var sc := STATION_WIDTH * Data.st3d_scale(key) * scale_k
	holder.scale = Vector3.ONE * sc
	holder.rotation_degrees.y = float(Data.STATION3D_YAW.get(key, Data.STATION3D_DEFAULT_YAW))
	var ranges: Array = Data.STATION3D_LOD   # [LOD0 out to, LOD1 out to] (m)
	var files := [base + ".glb", base + "_lod1.glb", base + "_lod2.glb"]
	for i in 3:
		if not ResourceLoader.exists(files[i]): continue
		var ps := load(files[i]) as PackedScene
		if ps == null: continue
		var inst := ps.instantiate()
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			var mi := MeshInstance3D.new()
			mi.name = "LOD%d" % i
			mi.mesh = (found[0] as MeshInstance3D).mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_begin = 0.0 if i == 0 else float(ranges[i - 1])
			mi.visibility_range_end = float(ranges[i]) if (i < 2 and ResourceLoader.exists(files[i + 1])) else 0.0   # v1.9q: a single-file model stays drawn at any distance
			holder.add_child(mi)
			holder.set_meta("lod%d" % i, mi)
		inst.free()
	if not holder.has_meta("lod0"):
		holder.free()
		return null
	return holder

## v1.9q: a simple collision box for a 3D model (the RETOPO stations): the mesh's own bounds, kept in the model's frame
## so it turns and scales with it. The bump test pushes the ship out through the nearest face.
func _set_box(n: Node3D, holder: Node3D) -> void:
	var mi: MeshInstance3D = holder.get_meta("lod0", null)
	if mi == null or mi.mesh == null: return
	n.set_meta("box_holder", holder)
	n.set_meta("box_aabb", mi.transform * mi.mesh.get_aabb())
	if n.has_meta("front_z"): n.remove_meta("front_z")
	var hm: MeshInstance3D = mi   # v13.236 (owner: "they should all have the new object"): the hull is the model you see (LOD0), not the lighter copy
	if hm.mesh.get_faces().size() / 3 > Data.HULL_MAX_TRIS: hm = holder.get_meta("lod1", mi)   # (a very heavy model: its lighter LOD)
	_hull_body(n, holder, [hm])

# ---------------------------------------------------------------- v13.164 (owner: "I'm not even touching the space
# station and I'm getting hit ... make the station's hitbox its actual shape"): stations and the big fleet ships
# collide by their own triangles (a physics trimesh queried with a ball the size of your ship), not their outer box.
const HULL_LAYER := 1 << 19
func _hull_body(n: Node3D, holder: Node3D, meshes: Array) -> void:
	if not Data.HULL_SHAPES or n.has_meta("hull_body"): return
	var par := holder.get_parent() as Node3D
	if par == null: return
	# (the shape is built at full size: a tiny mesh scaled up a thousand times makes the physics rays miss)
	var sk := Transform3D(Basis.from_scale(holder.transform.basis.get_scale()), Vector3.ZERO)
	var t0 := Time.get_ticks_msec()
	var faces := PackedVector3Array()
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		var xf := Transform3D.IDENTITY   # (the mesh's frame relative to the holder)
		var c: Node = mi
		while c != null and c != holder:
			if c is Node3D: xf = (c as Node3D).transform * xf
			c = c.get_parent()
		var full := sk * xf
		for v in mi.mesh.get_faces(): faces.append(full * v)
	if faces.is_empty(): return
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	sh.backface_collision = true
	var sb := StaticBody3D.new()
	sb.name = "HullShape"
	sb.collision_layer = HULL_LAYER
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = sh
	sb.add_child(cs)
	par.add_child(sb)
	sb.transform = Transform3D(holder.transform.basis.orthonormalized(), holder.transform.origin)
	n.set_meta("hull_body", sb)
	if OS.is_debug_build(): print("[hull] %s: %d triangles, %d ms" % [n.name, faces.size() / 3, Time.get_ticks_msec() - t0])

var _hull_ball: SphereShape3D
var _hull_prev := Vector3.INF
var hull_hits := 0   # (checks)
## Push the ship out of a hull's real shape. True when it touched.
func _push_out_hull(n: Node3D, kind: String) -> bool:
	var sb: StaticBody3D = n.get_meta("hull_body")
	if not is_instance_valid(sb) or not sb.is_inside_tree(): return false
	var ss := get_world_3d().direct_space_state
	var r: float = Data.RETOPO_BOX_PAD
	var p := player.global_position
	var hit := false
	var nrm := Vector3.ZERO
	if _hull_prev != Vector3.INF and _hull_prev.distance_to(p) > 0.01 and _hull_prev.distance_to(p) < 400.0:   # the way you moved since last frame (+ your size): the first face on it stops you
		var mdir := (p - _hull_prev).normalized()
		var rq := PhysicsRayQueryParameters3D.create(_hull_prev, p + mdir * r, HULL_LAYER)
		var rh := ss.intersect_ray(rq)
		if not rh.is_empty() and rh["collider"] == sb:
			nrm = rh["normal"]
			if nrm.dot(mdir) > 0.0: nrm = -nrm
			p = (rh["position"] as Vector3) - mdir * r + nrm * 0.5
			hit = true
	if _hull_ball == null:
		_hull_ball = SphereShape3D.new()
	_hull_ball.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _hull_ball
	q.collision_mask = HULL_LAYER
	for it in 3:   # (a corner can need more than one push)
		q.transform = Transform3D(Basis.IDENTITY, p)
		var ri := ss.get_rest_info(q)
		if ri.is_empty() or ri["rid"] != sb.get_rid(): break
		var cp: Vector3 = ri["point"]
		var cn: Vector3 = ri["normal"]
		if cn.length() < 0.5: cn = (p - cp).normalized()
		var mv := player.global_position - _hull_prev if _hull_prev != Vector3.INF else -vel
		if mv.length() > 0.05 and cn.dot(mv) > 0.0: cn = -cn   # (the face points back the way you came: out)
		p = cp + cn * (r + 0.05)
		nrm = cn
		hit = true
	if not hit and n.has_meta("hit_half"):   # v13.172: deep inside the hull (warped in, spawned in, or it moved onto you): no face is near, so
		# look out along the six axes; when nearly every way meets the hull you are inside it: out by the shortest way
		var hh: Vector3 = n.get_meta("hit_half")
		var lp := n.global_transform.affine_inverse() * p
		if absf(lp.x) < hh.x and absf(lp.y) < hh.y and absf(lp.z) < hh.z:
			var reach := hh.length() * 2.2
			var best_d := INF
			var best_p := Vector3.INF
			var best_n := Vector3.ZERO
			var met := 0
			for dv in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
				var rq2 := PhysicsRayQueryParameters3D.create(p, p + dv * reach, HULL_LAYER)
				rq2.hit_back_faces = true
				var rh2 := ss.intersect_ray(rq2)
				if rh2.is_empty() or rh2["collider"] != sb: continue
				met += 1
				var dd := p.distance_to(rh2["position"])
				if dd < best_d:
					best_d = dd
					best_p = (rh2["position"] as Vector3) + dv * (r + 1.0)
					best_n = dv
			if met >= 5 and best_p != Vector3.INF:
				p = best_p
				nrm = best_n
				hit = true
	if not hit: return false
	player.global_position = p
	hull_hits += 1
	if not inside_wall_safe(): collision_damage(kind, -vel.dot(nrm))
	if vel.dot(nrm) < 0.0: vel = vel - nrm * vel.dot(nrm) * 1.5
	return true

## v11.37 (owner: "there was a mission with battleships and I flew through it. It needs to be solid"): the big ships
## (every capital: battleships, cruisers, frigates, the fleet patrols) get a box from their own mesh bounds, in the
## model's frame so it turns with the ship; flying into it pushes you out and hurts like hitting a station.
func _ship_box(node: Node3D, model: Node3D) -> void:
	var box := AABB(); var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var xf := Transform3D.IDENTITY
		var c: Node = m
		while c != null and c != model:   # (the mesh's frame relative to the model root, without needing the tree)
			if c is Node3D: xf = (c as Node3D).transform * xf
			c = c.get_parent()
		var b: AABB = xf * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first: return
	node.set_meta("box_holder", model)
	node.set_meta("box_aabb", box)
	node.set_meta("ship_box", true)

## v13.236 (owner: "the spaceships, the space stations should not have the old object, they should have the new
## object"): every ship collides by its real shape, not its outer box. Built the first time you come near; the shape
## follows the ship as it flies. Effect meshes (shields, flames, glows, see-through parts) are left out.
const _HULL_SKIP := ["shield", "flame", "glow", "trail", "thrust", "halo", "bolt", "beam", "fx", "light", "label", "ring", "bubble", "plume", "exhaust"]
func _ship_hull(n: Node3D) -> StaticBody3D:
	if not Data.HULL_SHAPES: return null
	if n.has_meta("hull_dyn"):
		var sb0 = n.get_meta("hull_dyn")
		if is_instance_valid(sb0):
			(sb0 as StaticBody3D).global_transform = Transform3D(n.global_basis.orthonormalized(), n.global_position)
			return sb0
		return null
	if n.has_meta("hull_dyn_tried"): return null
	n.set_meta("hull_dyn_tried", true)
	var sk := Basis.from_scale(n.global_basis.get_scale())
	var faces := PackedVector3Array()
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var low := str(mi.name).to_lower()
		var skip := false
		for w in _HULL_SKIP: if low.contains(w): skip = true
		var mo := mi.material_override
		if mo is ShaderMaterial or (mo is BaseMaterial3D and (mo as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED): skip = true
		if skip: continue
		var xf := Transform3D.IDENTITY
		var c: Node = mi
		while c != null and c != n:
			if c is Node3D: xf = (c as Node3D).transform * xf
			c = c.get_parent()
		var full := Transform3D(sk, Vector3.ZERO) * xf
		for v in mi.mesh.get_faces(): faces.append(full * v)
		if faces.size() / 3 > Data.HULL_MAX_TRIS: break
	if faces.is_empty(): return null
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	sh.backface_collision = true
	var sb := StaticBody3D.new()
	sb.name = "HullShape"
	sb.collision_layer = HULL_LAYER
	sb.collision_mask = 0
	sb.top_level = true
	var cs := CollisionShape3D.new()
	cs.shape = sh
	sb.add_child(cs)
	n.add_child(sb)
	sb.global_transform = Transform3D(n.global_basis.orthonormalized(), n.global_position)
	n.set_meta("hull_dyn", sb)
	n.set_meta("hull_body", sb)
	ship_hulls += 1
	return sb
var ship_hulls := 0   # (checks) ships given their real shape
## Push the player out of a ship: its real shape when it has one (else its box). True when it touched.
func _bump_ship_shape(n: Node3D, kind: String) -> bool:
	if _ship_hull(n) != null: return _push_out_hull(n, kind)
	if n.has_meta("ship_box"): return _push_out_box(n.get_meta("box_holder"), n.get_meta("box_aabb"), kind)
	return false

var ship_bumps := 0   # (checks)
func _bump_ships() -> void:
	if not is_instance_valid(player): return   # v11.99 (owner: "all ships should be solid"): at warp too
	var p := player.global_position
	for e in enemies:
		var n: Node3D = e["node"]
		if not is_instance_valid(n): continue
		if not n.has_meta("ship_box"): _solid_box(n)
		if n.global_position.distance_to(p) > maxf(float(e["def"].get("hit_r", 60.0)) * 4.0 + 200.0, _box_reach(n)): continue   # v13.71: a battleship's far end counts too
		if n.has_meta("ship_box") and _bump_ship_shape(n, "ship"): ship_bumps += 1
	# v11.99 (owner: "I went through a cargo ship ... everything should be a solid"): freighters, traffic, patrols
	for lst in [freighters, traffic, fleet_patrols]:
		for f in lst:
			var fv = f.get("node", null) if f is Dictionary else f
			if fv == null or not is_instance_valid(fv): continue   # (v13.164: a freed one is skipped before it's typed)
			var fn: Node3D = fv
			if not fn.visible: continue
			if not fn.has_meta("ship_box"): _solid_box(fn)
			if fn.global_position.distance_to(p) > maxf(1600.0, _box_reach(fn)): continue   # v13.71 (owner: "all ships should be solid"): big ones are longer than 1.6 km
			if fn.has_meta("ship_box") and _bump_ship_shape(fn, "ship"): ship_bumps += 1
	for v in fleet_visitors:   # v13.71 (owner: "all ship should be solid"): the faction fleet catalog ships, by their hull box
		var vn: Node3D = v.get("node", null)
		if vn == null or not is_instance_valid(vn) or not vn.has_meta("hit_half"): continue
		var vh: Vector3 = vn.get_meta("hit_half")
		if vn.global_position.distance_to(p) > vh.length() + 300.0: continue
		if vn.has_node("FleetModel"):   # v13.143: a real model: solid by its meshes' own box
			_solid_box(vn)
			if not vn.has_meta("hull_tried"):   # v13.164: its real shape
				vn.set_meta("hull_tried", true)
				var fm: Node3D = vn.get_node("FleetModel")
				_hull_body(vn, fm, fm.find_children("*", "MeshInstance3D", true, false))
			if vn.has_meta("hull_body") and (vn.get_meta("hull_body") as Node).is_inside_tree():
				if _push_out_hull(vn, "ship"): ship_bumps += 1
				continue
			if vn.has_meta("ship_box") and _push_out_box(vn.get_meta("box_holder"), vn.get_meta("box_aabb"), "ship"): ship_bumps += 1
			continue
		if _push_out_box(vn, AABB(-vh, vh * 2.0), "ship"): ship_bumps += 1
	_bump_lane_rings(p)
	_hull_prev = player.global_position   # v13.164
	for n in fleet_guard:
		if not is_instance_valid(n) or not n.has_meta("ship_box"): continue
		if n.global_position.distance_to(p) > float(n.get_meta("radius", 60.0)) * 4.0 + 200.0: continue
		if _bump_ship_shape(n, "station"): ship_bumps += 1

## v13.71: how far from a ship's middle its solid box can reach (0 when it has none)
func _box_reach(n: Node3D) -> float:
	if not n.has_meta("box_aabb") or not is_instance_valid(n.get_meta("box_holder", null)): return 0.0
	if not n.has_meta("box_reach"):
		var bb: AABB = n.get_meta("box_aabb")
		var hd: Node3D = n.get_meta("box_holder")
		var far := maxf((bb.position).length(), (bb.end).length())
		n.set_meta("box_reach", far * hd.global_transform.basis.get_scale().x + 300.0)
	return float(n.get_meta("box_reach"))

## v11.99: a ship with no box yet gets one from its own meshes, once (tried once even if it has no mesh).
func _solid_box(n: Node3D) -> void:
	if n.has_meta("box_tried"): return
	n.set_meta("box_tried", true)
	_ship_box(n, n)

## v11.99 (owner: "even the trade lanes ... should be a solid"): the ring frames are solid (the hole in the middle is
## the way through). Off the lane only: riding it, nothing is solid.
var _ring_pts: Array = []   # [centre, lane direction]
func _bump_lane_rings(p: Vector3) -> void:
	if not lane.is_empty(): return
	var R: float = Data.LANE_RING_RADIUS
	var T: float = R * Data.LANE_RING_TUBE
	for rp in _ring_pts:
		var c: Vector3 = rp[0]
		if absf(c.x - p.x) > R + T or absf(c.z - p.z) > R + T or absf(c.y - p.y) > R + T: continue
		var dir: Vector3 = rp[1]
		var v := p - c
		var radial := v - dir * v.dot(dir)
		if radial.length() < 0.01: continue
		var q := c + radial.normalized() * R
		var d := p.distance_to(q)
		if d >= T: continue
		var nrm := (p - q).normalized() if d > 0.01 else dir
		player.global_position = q + nrm * T
		collision_damage("station", -vel.dot(nrm))
		if vel.dot(nrm) < 0.0: vel = vel - nrm * vel.dot(nrm) * 1.5
		ship_bumps += 1
		return

func _bump_box(body: Node3D) -> void:
	if body.has_meta("hull_body") and is_instance_valid(body.get_meta("hull_body")) and (body.get_meta("hull_body") as Node).is_inside_tree():   # v13.164: its real shape
		_push_out_hull(body, "station")
		return
	_push_out_box(body.get_meta("box_holder"), body.get_meta("box_aabb"), "station")

## Push the ship out of a model's box through the nearest face (box = the mesh bounds in the holder's own frame).
## v13.329 (owner: "I went through a wall and now I'm stuck ... I'm in a different area"): inside a ship or station the
## walls are thin boxes, and a fast step (sprint, dash, grapple, a sword flip, a low frame rate on a phone) could land
## past a wall's middle, so the old push (out by the nearest face) threw you out on the FAR side. Now, with where you
## were last frame (prev), you're always put back on the side you came from, and a step that jumped right over a wall
## is caught too.
## v13.330 (owner: "that needs to be applied everywhere, all maps"): every box wall in the game (ship and station
## interiors, planet bases and buildings, city towers, skyways, station props) uses the same rule: you're put back on
## the side of the wall you came from, and a step that went clean over a wall is caught. _step_prev() is where you
## were at the start of this frame, or INF after a teleport (a warp, a dock, a lift: a jump no step could make).
var _step_from := Vector3.INF
var _step_dt := 0.016
func _step_prev() -> Vector3:
	if _step_from == Vector3.INF or not is_instance_valid(player): return Vector3.INF
	var d := _step_from.distance_to(player.global_position)
	if d < 0.001 or d > maxf(40.0, vel.length() * _step_dt * 3.0 + 5.0): return Vector3.INF
	return _step_from

## The box face (0 -x, 1 +x, 2 -y, 3 +y, 4 -z, 5 +z) to push q out by, coming from qp (INF: unknown), or -1 = not
## touching. Inside: the face on the side you came from (else the nearest). Outside: the face the step went in by,
## if it crossed the whole box (then crossed = true in out).
static func _wall_face(q: Vector3, qp: Vector3, lo: Vector3, hi: Vector3, out: Dictionary = {}) -> int:
	var best := -1
	if q.x <= lo.x or q.x >= hi.x or q.y <= lo.y or q.y >= hi.y or q.z <= lo.z or q.z >= hi.z:
		if qp == Vector3.INF: return -1
		best = _seg_box_face(qp, q, lo, hi)
		if best >= 0: out["crossed"] = true
		return best
	if qp != Vector3.INF:
		var bp := INF
		for i in 3:
			if qp[i] <= lo[i] and q[i] - lo[i] < bp: bp = q[i] - lo[i]; best = i * 2
			elif qp[i] >= hi[i] and hi[i] - q[i] < bp: bp = hi[i] - q[i]; best = i * 2 + 1
	if best < 0:
		var pens := [q.x - lo.x, hi.x - q.x, q.y - lo.y, hi.y - q.y, q.z - lo.z, hi.z - q.z]
		best = 0
		for i in 6:
			if pens[i] < pens[best]: best = i
	return best

func _push_out_box(hd: Node3D, bb: AABB, kind: String, prev := Vector3.INF) -> bool:
	if prev == Vector3.INF: prev = _step_prev()
	var xf := hd.global_transform
	var k := maxf(xf.basis.get_scale().x, 0.001)
	var pad := (Data.BOARD_PILOT_PAD if boarding and (escape_pilot or on_foot) else (Data.BOARD_MECH_PAD if boarding else Data.RETOPO_BOX_PAD)) / k   # v13.156 (owner: "I can't fit in the door as a pilot"): the pilot's own size, not the ship's; v13.395: the mech's own size aboard (it got stuck in a corner opening)
	var inv := xf.affine_inverse()
	var q := inv * player.global_position
	var lo := bb.position - Vector3.ONE * pad
	var hi := bb.end + Vector3.ONE * pad
	var qp := inv * prev if prev != Vector3.INF else Vector3.INF
	var wo := {}
	var best := _wall_face(q, qp, lo, hi, wo)
	if best < 0: return false
	if wo.has("crossed"):
		walls_crossed += 1
		q = qp   # (back where you were: just short of the face you hit)
	var axis := best / 2
	q[axis] = lo[axis] if best % 2 == 0 else hi[axis]
	var local_n := Vector3.ZERO
	local_n[axis] = -1.0 if best % 2 == 0 else 1.0
	var n2 := (xf.basis * local_n).normalized()
	player.global_position = xf * q
	if not (kind == "ground" and ground_mode) and not inside_wall_safe(): collision_damage(kind, -vel.dot(n2))
	if vel.dot(n2) < 0.0: vel = vel - n2 * vel.dot(n2) * (1.0 if ground_mode else 1.5)
	if ground_mode and n2.y > 0.7: grounded = true   # standing on a roof
	return true

## v13.397 (owner: "in the corners ... they don't move in very nicely"): a shaped room's angled wall is a real line:
## you're kept your own size away from it on the side you came from (it was a staircase of blocks behind the wall).
var board_segs: Array = []   # [holder, a: Vector2, b: Vector2, y0, y1] in the holder's x/z
func _push_out_seg(sg: Array, prev := Vector3.INF) -> bool:
	var hd: Node3D = sg[0]
	if not is_instance_valid(hd): return false
	var xf := hd.global_transform
	var k := maxf(xf.basis.get_scale().x, 0.001)
	var pad := (Data.BOARD_PILOT_PAD if (escape_pilot or on_foot) else Data.BOARD_MECH_PAD) / k
	var inv := xf.affine_inverse()
	var q := inv * player.global_position
	if q.y < float(sg[3]) - 1.0 or q.y > float(sg[4]) + 1.0: return false
	var a: Vector2 = sg[1]
	var b: Vector2 = sg[2]
	var p := Vector2(q.x, q.z)
	var ab := b - a
	var L2 := ab.length_squared()
	if L2 < 0.01: return false
	var t := clampf((p - a).dot(ab) / L2, 0.0, 1.0)
	var cp := a + ab * t
	var off := p - cp
	var crossed := false
	var side := signf(ab.cross(p - a))
	if prev != Vector3.INF:
		var qp := inv * prev
		var ps := signf(ab.cross(Vector2(qp.x, qp.z) - a))
		if ps != 0.0 and side != 0.0 and ps != side and t > 0.0 and t < 1.0:
			crossed = true   # (stepped clean across it: back to your side)
			side = ps
	if off.length() >= pad and not crossed: return false
	var nrm := Vector2(-ab.y, ab.x).normalized() * (side if side != 0.0 else 1.0)
	if t <= 0.0 or t >= 1.0:   # (past an end: round it)
		nrm = off.normalized() if off.length() > 0.001 else nrm
	var np := cp + nrm * pad
	player.global_position = xf * Vector3(np.x, q.y, np.y)
	var n3 := (xf.basis * Vector3(nrm.x, 0.0, nrm.y)).normalized()
	if vel.dot(n3) < 0.0: vel -= n3 * vel.dot(n3)
	return true

var walls_crossed := 0   # (tests) steps that jumped clean over a wall, caught
## The face (0 -x, 1 +x, 2 -y, 3 +y, 4 -z, 5 +z) where the step a -> b first enters the box, or -1 if it misses it.
static func _seg_box_face(a: Vector3, b: Vector3, lo: Vector3, hi: Vector3) -> int:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	var face := -1
	for i in 3:
		if absf(d[i]) < 1e-6:
			if a[i] <= lo[i] or a[i] >= hi[i]: return -1
			continue
		var ta := (lo[i] - a[i]) / d[i]
		var tb := (hi[i] - a[i]) / d[i]
		var f := i * 2 if d[i] > 0.0 else i * 2 + 1
		if ta > tb: var tt := ta; ta = tb; tb = tt
		if ta > t0: t0 = ta; face = f
		t1 = minf(t1, tb)
		if t0 >= t1: return -1
	return face

## v1.9q RETOPO planetary buildings: a faction's Command Center and Hangar stand on its homeworld (the system's main
## planet), sat on the ground near the sector centre, each with a simple box to collide with. Built when the
## faction's building pack is in (asked for on landing).
var surf_boxes: Array = []   # [holder, AABB]
func building_faction() -> String:
	if not surface_mode and planet_id == "": return ""
	for sid in Data.RETOPO_BUILDINGS:
		if planet_id == "%s_planet" % sid: return str(Data.RETOPO_BUILDINGS[sid])
	return ""

func _faction_buildings() -> void:
	surf_boxes = []
	var fac := building_faction()
	if fac == "" or tile != 0 or not is_instance_valid(tile_root): return
	var pk := "bld_%s" % fac.to_lower()
	if not Packs.is_ready(pk):
		if not Packs.pack_ready.is_connected(_on_bld_pack): Packs.pack_ready.connect(_on_bld_pack)
		Packs.request(pk)
		return
	for kind: String in Data.BUILDING_KINDS:
		var path := Data.building_file(fac, kind)
		if not ResourceLoader.exists(path): continue
		var ps := load(path) as PackedScene
		if ps == null: continue
		var inst := ps.instantiate()
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
		inst.free()
		if mesh == null: continue
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = mesh
		var holder := Node3D.new()
		holder.name = "HL_%s_%s" % [fac, kind]
		holder.set_meta("building", kind)
		holder.add_child(mi)
		var bb := mesh.get_aabb()
		var w: float = float(Data.BUILDING_WIDTH[kind]) / maxf(maxf(bb.size.x, bb.size.z), 0.001)
		var half := maxf(bb.size.x, bb.size.z) * w * 0.5
		var site := building_site(Data.BUILDING_SPOT[kind], half, surf_boxes)
		holder.scale = Vector3.ONE * w
		holder.rotation_degrees.y = float(Data.BUILDING_YAW[kind])
		holder.position = Vector3(site.x, site.y - Data.BUILDING_SINK - bb.position.y * w, site.z)
		holder.set_meta("half", half)
		tile_root.add_child(holder)
		surf_boxes.append([holder, bb])

## The flattest dry ground for a building near `want` (sector-local x, z): candidates on a grid round it, scored by how
## uneven the ground under its footprint is (plus a little for distance), away from buildings already placed.
## Returns (x, lowest ground under the footprint, z), so no corner floats.
func building_site(want: Vector2, half: float, placed: Array) -> Vector3:
	var best := Vector3(want.x, _ground(want.x, want.y), want.y)
	var best_score := INF
	var r: int = Data.BUILDING_SEARCH_STEPS
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var c := want + Vector2(i, j) * Data.BUILDING_SEARCH_STEP
			var clash := false
			for bx: Array in placed:
				var hp: Node3D = bx[0]
				if Vector2(hp.position.x, hp.position.z).distance_to(c) < half + float(hp.get_meta("half", half)) + Data.BUILDING_GAP: clash = true
			if clash: continue
			var lo := INF
			var hi := -INF
			for o: Vector2 in Data.BUILDING_PROBES:
				var g := _ground(c.x + o.x * half, c.y + o.y * half)
				lo = minf(lo, g)
				hi = maxf(hi, g)
			if _water and lo < 0.5: continue   # not in the sea
			var score := (hi - lo) + c.distance_to(want) * 0.02
			if score < best_score:
				best_score = score
				best = Vector3(c.x, lo, c.y)
	return best

## v11.91 (owner's 17 Tripo bases, slimmed for phones, approved Nov 4): a faction's bases stand on its worlds
## (Data.PLANET_BASES: system -> [[file, name, side]]), named, round the sector centre on the flattest ground near
## their spot; a hostile one gets gun batteries and a generator beside it (the base parts). Their own pack ("bases3d").
var planet_bases: Array = []   # (tests) the base holders on this sector
var port_bases: Array = []     # (tests) v13.240: the bases standing on the ports' islands

## v13.241 (owner: "a base should spawn when you take on a mission, planetary infiltrate base, in a random location a
## good distance from the docking hub; it should have a shield like the ship, and enemy mechs protect it like the
## ships"): the RAID job's base: a bunker compound at the job's spot (only while the job is yours, on its tile), its
## SHIELD GENERATOR (the whole base is its hit area: knock the shield down, then the hull to half, and the generator is
## gone, as a battleship's) under a shield dome, and its guard mechs. Shield down: land by it and INFILTRATE (its three
## floors). Done, it's gone.
## v13.256 (owner: "copy its object shape and give it a transparent blue shield scaled a little over it, until the
## shield is destroyed, then it goes away, with sparks"): a shield shell. Every mesh of the model drawn again, pushed out
## along its normals by grow_m metres, as a see-through glowing blue skin. _shell_break flickers it, throws sparks over
## it and fades it out.
const SHELL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.3, 0.72, 1.0, 1.0);
uniform float grow = 0.0;
uniform float k = 1.0;
varying vec3 wp;
void vertex() {
	VERTEX += NORMAL * grow;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float band = 0.5 + 0.5 * sin(wp.y * 0.35 - TIME * 2.2);
	ALBEDO = col.rgb;
	ALPHA = clamp((0.08 + rim * 0.75) * (0.7 + 0.3 * band) * k, 0.0, 1.0);
}
"""
static var _shell_shader: Shader
func _shield_shell(src: Node3D, grow_m: float) -> Node3D:
	if _shell_shader == null:
		_shell_shader = Shader.new()
		_shell_shader.code = SHELL_SHADER
	var root := Node3D.new()
	root.name = "ShieldShell"
	var mats: Array = []
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var m0 := mi as MeshInstance3D
		if m0.mesh == null: continue
		var nm := str(m0.name).to_lower()
		if _HULL_SKIP.any(func(w): return nm.contains(w)): continue
		var xf := Transform3D.IDENTITY   # (its place in src, without needing the tree)
		var n: Node = m0
		var hidden := false   # v13.362 (owner: "shields with the silhouette ... not a sphere around it"): a hidden mark
		while n != null and n != src:   # (the boarding bay's sphere, lit only when the shield is down) is not hull
			if n is Node3D:
				xf = (n as Node3D).transform * xf
				if not (n as Node3D).visible or str(n.name).to_lower().contains("mark"): hidden = true
			n = n.get_parent()
		if hidden: continue
		var sc := xf.basis.get_scale() * src.scale
		var c := MeshInstance3D.new()
		c.mesh = m0.mesh
		c.transform = xf
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mt := ShaderMaterial.new()
		mt.shader = _shell_shader
		mt.set_shader_parameter("grow", grow_m / maxf(maxf(absf(sc.x), absf(sc.y)), maxf(absf(sc.z), 0.0001)))
		c.material_override = mt
		root.add_child(c)
		mats.append(mt)
	root.set_meta("mats", mats)
	src.add_child(root)
	return root

func _shell_k(root: Node3D, k: float) -> void:
	if not is_instance_valid(root): return
	for mt in root.get_meta("mats", []): (mt as ShaderMaterial).set_shader_parameter("k", k)

func _shell_break(root: Node3D) -> void:
	if not is_instance_valid(root) or bool(root.get_meta("breaking", false)): return
	root.set_meta("breaking", true)
	var bb := AABB()
	var first := true
	for c in root.get_children():
		if c is MeshInstance3D:
			var a: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb() if root.is_inside_tree() else AABB()
			bb = a if first else bb.merge(a)
			first = false
	var tw := root.create_tween()
	for f in [0.15, 1.3, 0.05, 1.0, 0.25, 1.1]:   # the flicker
		tw.tween_callback(_shell_k.bind(root, f))
		tw.tween_interval(0.07)
	for i in 14:   # sparks crackling over it as it fades
		tw.tween_callback(func():
			if not is_instance_valid(root) or bb.size == Vector3.ZERO: return
			var p := bb.get_center() + Vector3(randf_range(-0.5, 0.5) * bb.size.x, randf_range(-0.1, 0.5) * bb.size.y, randf_range(-0.5, 0.5) * bb.size.z)
			_spark(p, Color(0.45, 0.85, 1.0), maxf(bb.size.length() * 0.05, 6.0), 0.45)
			_shell_k(root, 1.0 - float(i) / 14.0))
		tw.tween_interval(0.08)
	tw.tween_callback(func():
		if is_instance_valid(root):
			root.visible = false
			root.queue_free())
	Sfx.play("explosion", -6.0, 1.6)

var raid_base: Dictionary = {}   # the generator unit (tests)
func raid_site_here() -> Dictionary:
	var m: Dictionary = GS.mission
	if m.is_empty() or str(m.get("kind", "")) != "facility" or not bool(m.get("raid", false)): return {}
	if str(m.get("planet", "")) != planet_id or int(m.get("tile", -1)) != tile: return {}
	var pt: Dictionary = (m.get("points", [{}]) as Array)[0]
	return {"name": str(m["site"]), "file": "HL_Asset_BunkerPillar", "bunker": true, "faction": str(m.get("faction", "Savagers")), "side": "hostile",
		"difficulty": int(m.get("difficulty", 1)), "tile": tile, "spot": Vector2(float(pt.get("x", 0.0)), float(pt.get("z", 0.0))), "planet": planet_id, "raid": true}

func _raid_setup(h: Node3D, site: Dictionary) -> void:
	var pieces: Array = []
	for n in tile_root.get_children():
		if n is Node3D and n != h and str(n.get_meta("raid_of", "")) == str(site["name"]): pieces.append(n)
	var e := _shield_base(h, site, pieces, int(Data.RAID_GUARDS[clampi(int(site.get("difficulty", 1)), 1, 4)]))
	raid_base = e
	message.emit("RAID: %s. Its shield generator is up and their mechs are on guard. Knock the shield down, then land by it and INFILTRATE." % str(site["name"]))

## v13.257 (owner: "enemy factions' bases too ... you can go after them any time"): a hostile base's shield: its
## generator (a unit you shoot: at half its hull the shield goes, never destroyed from outside), a blue shell over
## every building, and guard mechs if any. Entry (facility_candidate) waits for it.
func _shield_base(h: Node3D, site: Dictionary, pieces: Array, guards: int) -> Dictionary:
	var lv := clampi(int(site.get("difficulty", 1)), 1, 4)
	var half := float(h.get_meta("half", 80.0))
	var g := _ground(h.position.x, h.position.z)
	var c := Vector3(h.position.x, g + half * 0.35, h.position.z)
	var e := spawn_unit("raid_base", c, c, "none")
	(e["model"] as Node3D).visible = false
	e["def"] = (e["def"] as Dictionary).duplicate()
	e["def"]["hit_r"] = half * 1.1
	e["hp"] = float(Data.RAID_HP[lv]); e["max"] = e["hp"]
	e["sh"] = float(Data.RAID_SHIELD[lv]); e["sh_max"] = e["sh"]
	e["raid_base"] = true
	e["site"] = site   # (v13.314)
	e["walker"] = false
	(e["node"] as Node3D).name = "%s shield generator" % str(site["name"])
	var shells: Array = [_shield_shell(h, Data.SHELL_GROW_BASE)]   # v13.256: the shield, the shape of the base's own buildings
	for n in pieces: if is_instance_valid(n): shells.append(_shield_shell(n as Node3D, Data.SHELL_GROW_BASE))
	e["raid_dome"] = shells[0]
	e["shells"] = shells
	h.set_meta("raid_e", e)
	if guards > 0: spawn_ground_mechs(Vector3(c.x, g, c.z), str(site.get("faction", "Savagers")), guards, -43, 1 if lv >= 3 else 0)
	return e

func _raid_open(e: Dictionary) -> void:
	e["shield_broken"] = true
	e["sh"] = 0.0
	for sh in e.get("shells", [e.get("raid_dome", null)]): if is_instance_valid(sh): _shell_break(sh)   # v13.256: flicker, sparks, gone
	_spark((e["node"] as Node3D).global_position, Color(0.4, 0.85, 1.0), 60.0, 0.6)
	Sfx.play("explosion", -2.0, 0.7)
	message.emit("SHIELD GENERATOR DOWN! Land by the base and INFILTRATE it.")
	_prefetch_facility(e.get("site", {}))

## v13.314: start downloading what going inside needs (shield down, or close to a base), so INFILTRATE is quick.
var _prefetched := {}
func _prefetch_facility(site: Dictionary) -> void:
	var p := get_parent()
	if p == null or not p.has_method("facility_packs"): return
	var key := str(site.get("name", "?"))
	if _prefetched.has(key): return
	_prefetched[key] = true
	for n in p.facility_packs(site, str(site.get("faction", ""))): Packs.request(str(n))

## v13.241: where a facility's base stands on this tile (its main building), and how big; Vector3.INF if not here.
func facility_base_at(site_name: String) -> Array:
	for h in planet_bases:
		if is_instance_valid(h) and h.has_meta("facility") and str((h.get_meta("facility") as Dictionary).get("name", "")) == site_name:
			return [Vector3(h.global_position.x, _ground(h.global_position.x, h.global_position.z), h.global_position.z), float(h.get_meta("half", 80.0))]
	return [Vector3.INF, 0.0]

## v13.241: a fixed facility you blew stays down while you're here (it's rebuilt when you come back).
func base_blown(site_name: String) -> void:
	if not raid_base.is_empty():
		for sh in raid_base.get("shells", [raid_base.get("raid_dome", null)]): if is_instance_valid(sh): (sh as Node3D).visible = false
	for n in tile_root.get_children() if is_instance_valid(tile_root) else []:
		if n is Node3D and (str(n.get_meta("raid_of", "")) == site_name or (n.has_meta("facility") and str((n.get_meta("facility") as Dictionary).get("name", "")) == site_name)):
			(n as Node3D).visible = false
			surf_boxes = surf_boxes.filter(func(bx): return bx[0] != n)

## The job's done: the base goes (main calls it once you're paid).
func raid_clear(site_name: String) -> void:
	for n in tile_root.get_children() if is_instance_valid(tile_root) else []:
		if n is Node3D and (str(n.get_meta("raid_of", "")) == site_name or (n.has_meta("facility") and str((n.get_meta("facility") as Dictionary).get("name", "")) == site_name and bool((n.get_meta("facility") as Dictionary).get("raid", false)))):
			n.queue_free()
	planet_bases = planet_bases.filter(func(b): return is_instance_valid(b) and not (b.has_meta("raid_e") and bool((b.get_meta("facility", {}) as Dictionary).get("raid", false))))   # (v13.257: an enemy faction's own shielded bases stay)
	if not raid_base.is_empty() and enemies.has(raid_base):
		if is_instance_valid(raid_base.get("node", null)): (raid_base["node"] as Node3D).queue_free()
		enemies.erase(raid_base)
	raid_base = {}
func _planet_bases() -> void:
	planet_bases = []
	if not is_instance_valid(tile_root) or planet_id == "": return
	var list: Array = (Surface.facility_sites(planet_id) as Array).filter(func(st): return int(st.get("tile", 0)) == tile)   # v12.54: each on its own sector
	var rsite := raid_site_here()   # v13.241: the raid job's own base, on its tile
	if not rsite.is_empty(): list.append(rsite)
	var ports: Array = []   # v13.240 (owner): the world's base on each port's floating island
	for l in Surface.locations_in(planet_id, tile):
		var pb := Surface.pad_base(planet_id, l)
		if not pb.is_empty(): ports.append([l, pb])
	if list.is_empty() and ports.is_empty(): return
	if not Packs.is_ready("bases3d"):
		if not Packs.pack_ready.is_connected(_on_bases_pack): Packs.pack_ready.connect(_on_bases_pack)
		Packs.request("bases3d")
		return
	port_bases = []
	for lp in ports:
		var l0: Dictionary = lp[0]
		var pb0: Dictionary = lp[1]
		var at0: Vector2 = pb0["at"]
		var to_pad: Vector2 = (l0["pos"] as Vector2) - at0
		var hb := _ground_prop("res://assets/bases3d/%s.glb" % str(pb0["file"]), Data.PAD_BASE_WIDTH, at0, true, atan2(to_pad.x, to_pad.y))   # (its front to the pad)
		if hb == null: continue
		hb.name = "%s (%s)" % [str(pb0["name"]), str(l0["name"])]
		hb.set_meta("port_base", str(l0["id"]))
		port_bases.append(hb)
	for i in list.size():
		var site: Dictionary = list[i]
		var lay: Array = Surface.compound(site) if site.get("bunker", false) else []   # v12.1: a bunker is a compound of 3-6 parts
		var spot: Vector2 = site["spot"]
		var h := _ground_prop("res://assets/bases3d/%s.glb" % str(lay[0][0] if not lay.is_empty() else site["file"]), float(lay[0][2]) if not lay.is_empty() else Data.BASE_WIDTH, spot + (lay[0][1] as Vector2 if not lay.is_empty() else Vector2.ZERO), true, float(lay[0][3]) if not lay.is_empty() else 0.0)   # (on its own pad; v12.2: a fort's gate tower)
		if h == null: continue
		h.name = str(site["name"])
		h.set_meta("base", str(site["file"]))
		h.set_meta("side", _fac_side(site))
		h.set_meta("facility", site)
		planet_bases.append(h)
		if not lay.is_empty():   # v12.1 (owner: "use the bunker assets to design a 3 to 6 combination to create a facility")
			for pc in lay.slice(1):
				var pp := spot + (pc[1] as Vector2)
				var ph := _ground_prop("res://assets/bases3d/%s.glb" % str(pc[0]), float(pc[2]), pp, true, float(pc[3]), pc[4] if pc.size() > 4 else Vector3.ONE)
				if ph != null:
					ph.name = "%s %s" % [str(site["name"]), str(pc[0]).trim_prefix("HL_Asset_")]
					if site.get("raid", false): ph.set_meta("raid_of", str(site["name"]))
			if site.get("raid", false): _raid_setup(h, site)
			elif Data.ENEMY_BASE_SHIELDS and _fac_side(site) == "hostile":   # v13.257: an enemy faction's own base: shielded, no job needed
				var bp: Array = []
				for n in tile_root.get_children():
					if n is Node3D and str(n.name).begins_with(str(site["name"]) + " "): bp.append(n)
				_shield_base(h, site, bp, 0)
			continue
		if _fac_side(site) == "hostile":   # its defences: gun batteries either side and a generator behind
			var defs: Array = []
			for k in 3:
				var part := "HL_Asset_GunBattery" if k < 2 else "HL_Asset_Generator"
				var off := Vector2((-1.0 if k == 0 else 1.0) * Data.BASE_WIDTH * 0.75, 0.0) if k < 2 else Vector2(0.0, -Data.BASE_WIDTH * 0.8)
				var p := Vector2(h.position.x, h.position.z) + off
				var dp := _ground_prop("res://assets/bases3d/%s.glb" % part, Data.BASE_PART_WIDTH, p, true)
				if dp != null: defs.append(dp)
			if Data.ENEMY_BASE_SHIELDS: _shield_base(h, site, defs, 0)   # v13.257: an enemy faction's own base: shielded, no job needed

## v12.54 (owner: "ally factions: five-ship patrols per tile, they can call for backup, five or ten more; an enemy
## world: ten to twenty ships per tile in groups, and they call twenty or thirty"): the planet's patrols on this sector.
static var patrols_on := true   # (tests switch them off unless they're testing them)
var _patrol_called := false
var patrol_backup := 0          # (tests) ships that came as backup
func _tile_patrols() -> void:
	_patrol_called = false
	if not patrols_on or not Data.PLANET_PATROLS or sun_surface or boarding or planet_id == "" or not is_instance_valid(player): return
	var P: Dictionary = Surface.PLANETS.get(planet_id, {})
	var sides := Surface.planet_sides(planet_id, P)
	var enemy := sides.is_empty()
	var fac: String = sides[0] if not enemy else str((Data.SYSTEMS.get(sys_id, {}) as Dictionary).get("faction", ""))
	if not Factions.has(fac): fac = "Kaijurai"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|patrol|%d" % [planet_id, tile, Time.get_ticks_msec()])
	var total: int = rng.randi_range(int(Data.PLANET_PATROL_ENEMY[0]), int(Data.PLANET_PATROL_ENEMY[1])) if enemy else Data.PLANET_PATROL_ALLY
	var pp := player.global_position
	while total > 0:
		var n := mini(5, total)
		total -= n
		var a := rng.randf() * TAU
		var d := rng.randf_range(1500.0, 3200.0)
		var x := clampf(pp.x + cos(a) * d, -Surface.EDGE + 300.0, Surface.EDGE - 300.0)
		var z := clampf(pp.z + sin(a) * d, -Surface.EDGE + 300.0, Surface.EDGE - 300.0)
		var at := Vector3(x, _ground(x, z) + rng.randf_range(250.0, 450.0), z)
		for e in spawn_mission_group(at, fac, n, Data.PATROL_MAX_SLOT, "", -7):
			e["patrol"] = true
			e["patrol_enemy"] = enemy
			e["home"] = at
			if enemy:
				e["aggro"] = true
				e["provoked"] = true

## v12.58 (owner: flying inside the mothership: "moving side to side, no damage; thrusting forward or up into a wall,
## damage; the dodge and the thrust-forward attack, none")
func inside_wall_safe() -> bool:
	return boarding and GS.form != "mech" and (dodge_t > 0.0 or sword_kind == "burst" or not (thrust_held or boosting))

## v12.58 (owner): over an enemy world there's no job for it: one of their battleships may simply be up there, with
## its fighters. Strip its shield, board it, break it from the inside.
func _tile_wild_capital(force := false) -> Dictionary:
	if surface_mode == false or sun_surface or boarding or planet_id == "" or not is_instance_valid(player): return {}
	if not Surface.planet_sides(planet_id, Surface.PLANETS.get(planet_id, {})).is_empty(): return {}
	if not GS.mission.is_empty() and str(GS.mission.get("kind", "")) == "planet_invasion": return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|wildbs|%d" % [planet_id, tile, Time.get_ticks_msec()])
	if not force and rng.randf() > Data.WILD_BATTLESHIP_CHANCE: return {}
	var fac := str((Data.SYSTEMS.get(sys_id, {}) as Dictionary).get("enemy_faction", ""))
	if not Factions.has(fac): fac = "Kaijurai"
	var a := rng.randf() * TAU
	var x := clampf(player.global_position.x + cos(a) * 2600.0, -Surface.EDGE + 600.0, Surface.EDGE - 600.0)
	var z := clampf(player.global_position.z + sin(a) * 2600.0, -Surface.EDGE + 600.0, Surface.EDGE - 600.0)
	var e := spawn_planet_capital(Vector3(x, _ground(x, z) + Data.PLANET_BS_ALT, z), fac, -8)   # v13.384: high over the city
	if e.is_empty(): return e
	e["wild"] = true
	for f in spawn_mission_group(Vector3(x, _ground(x, z) + 450.0, z), fac, 6, Data.PATROL_MAX_SLOT, "", -8):
		f["aggro"] = true
		f["provoked"] = true
	message.emit("Evee: \"A %s battleship's holding over this sector. Strip its shield and we can board it.\"" % fac)
	return e

## a patrol under fire calls for backup (once per sector): it arrives a few seconds later
func _patrol_backup(e: Dictionary) -> void:
	if _patrol_called or not surface_mode: return
	_patrol_called = true
	var enemy := bool(e.get("patrol_enemy", false))
	var span: Array = Data.PLANET_BACKUP_ENEMY if enemy else Data.PLANET_BACKUP_ALLY
	var n := randi_range(int(span[0]), int(span[1]))
	var fac := str(e.get("faction", "Kaijurai"))
	var at: Vector3 = (e["node"] as Node3D).global_position
	message.emit("%s patrol: \"Taking fire! Requesting backup!\" %d more inbound." % [fac, n])
	await get_tree().create_timer(Data.PLANET_BACKUP_DELAY).timeout
	if not is_inside_tree() or not surface_mode: return
	var left := n
	while left > 0:
		var k := mini(5, left)
		left -= k
		var off := Vector3(randf_range(-900, 900), randf_range(200, 400), randf_range(-900, 900))
		for b in spawn_mission_group(at + off, fac, k, Data.PATROL_MAX_SLOT, "", -7):
			b["aggro"] = true
			b["provoked"] = true
			b["patrol"] = true
			patrol_backup += 1

## v12.54: a facility's side as things stand: its faction's (hostile if they're hostile to you)
func _fac_side(site: Dictionary) -> String:
	var f := str(site.get("faction", ""))
	if f == "": return str(site.get("side", "hostile"))
	return "hostile" if (f == "Enemy" or not Factions.has(f) or Factions.hostile(f)) else "neutral"

func _on_bases_pack(pk: String) -> void:
	if pk != "bases3d" or not surface_mode or not is_inside_tree() or not planet_bases.is_empty(): return
	if Packs.pack_ready.is_connected(_on_bases_pack): Packs.pack_ready.disconnect(_on_bases_pack)
	_planet_bases()

## One model stood on the ground at (sector-local) `want`, `width` m across, with a box to bump into. Null if missing.
## v13.240 (owner: "there was an invisible ceiling I was standing on"): a base model is solid by its own shape (made
## when you come near), not its box (the box roofed over its arches and dome); other buildings keep their box.
var surf_hulls := 0   # (checks)
## v13.302: the city's megatowers are solid: each is a few upright drums (CityTowers.solids); in one, you're pushed out
## to its side (or onto its top / under it, whichever is nearest) and lose the speed going in. (A mesh hull let fast
## ships through its thin walls.)
const TowerBreakScript := preload("res://scripts/tower_break.gd")
var tower_break: Node3D = null   # v13.471: the towers break where missiles hit them (scripts/tower_break.gd)
var tower_solids: Array = []   # [AABB] of every tower part, skyway, tunnel and the capitol on this tile (v13.304: boxes)
var _tower_tile := ""
var tower_hits := 0            # (tests)
func _tower_push(_dt: float) -> void:
	var tk := "%s|%d" % [planet_id, tile]
	if tk != _tower_tile:
		_tower_tile = tk
		tower_solids = []
		if Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, tile):
			var cr := CityPlan.rect(planet_id, tile)
			for rz in cr.size.y:
				for rx in cr.size.x:
					for tw in CityPlan.towers(planet_id, tile, cr.position + Vector2i(rx, rz)): tower_solids.append_array(CityTowers.solids(tw))
			tower_solids.append_array(CityTowers.parts_solids(CityTowers.city_links(planet_id, tile)[0]))
	if tower_solids.is_empty(): return
	var pad: float = Data.TOWER_PAD_R_FOOT if (on_foot or escape_pilot) else Data.RETOPO_BOX_PAD
	var p := player.global_position
	var pv := _step_prev()
	var tb: Node = tower_break if is_instance_valid(tower_break) else null
	for bx: AABB in tower_solids:
		if tb != null and not tb.cuts.is_empty() and tb.holed(bx):   # v13.472: a holed tower is a shell you can fly into
			var inner := bx.grow(-(Data.TOWER_VOXEL + pad))
			if inner.size.x > 0.0 and inner.size.z > 0.0:
				if inner.has_point(p):   # v13.473: inside, the floors are solid: land on one, or bump the one above
					for fl: AABB in tb.floors_of(bx):
						if p.x < fl.position.x or p.x > fl.end.x or p.z < fl.position.z or p.z > fl.end.z: continue
						var top := fl.end.y + pad
						var bot := fl.position.y - pad
						if p.y > bot and p.y < top:
							if pv.y >= fl.get_center().y:
								p.y = top
								if vel.y < 0.0: vel.y = 0.0
							else:
								p.y = bot
								if vel.y > 0.0: vel.y = 0.0
							player.global_position = p
							tower_hits += 1
					continue
				if tb.passable(p): continue
				if inner.has_point(pv):   # inside: the walls hold you in, except through a hole
					player.global_position = Vector3(clampf(p.x, inner.position.x, inner.end.x), clampf(p.y, inner.position.y, inner.end.y), clampf(p.z, inner.position.z, inner.end.z))
					p = player.global_position
					vel *= 0.3
					tower_hits += 1
					continue
		var lo := bx.position - Vector3(pad, pad, pad)
		var hi := bx.end + Vector3(pad, pad, pad)
		var wo := {}
		var best := _wall_face(p, pv, lo, hi, wo)   # v13.330: back out the side you came in
		if best < 0: continue
		if wo.has("crossed"):
			walls_crossed += 1
			p = pv
		var nrm: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP, Vector3.FORWARD, Vector3.BACK][best]
		match best:
			0: p.x = lo.x
			1: p.x = hi.x
			2: p.y = lo.y
			3: p.y = hi.y
			4: p.z = lo.z
			5: p.z = hi.z
		var into := -vel.dot(nrm)
		player.global_position = p
		if into > 0.0:
			vel += nrm * into
			if not (on_foot or escape_pilot) and nrm != Vector3.UP: collision_damage("ground", into)
		tower_hits += 1

func _surf_push(bx: Array) -> void:
	var h: Node3D = bx[0]
	if Data.HULL_SHAPES and h.has_meta("real_shape"):
		if not h.has_meta("hull_tried") and h.global_position.distance_to(player.global_position) < float(h.get_meta("half", 100.0)) * 3.0 + 300.0:
			h.set_meta("hull_tried", true)
			_hull_body(h, h, h.find_children("*", "MeshInstance3D", true, false))
			if h.has_meta("hull_body"): surf_hulls += 1
		if h.has_meta("hull_body"):
			_push_out_hull(h, "ground")
			if h.has_meta("facility"): _out_of_base(h, bx[1])
			return
	_push_out_box(h, bx[1], "ground")

## v13.314 (owner: "I went to the facility on the planet and I was underneath it"): a base's real shape has gaps a ship
## can slip through (into the dome, under its floor). Deep inside its footprint, you're put back outside it, by the
## side you were nearest, on the ground. (INFILTRATE is how you go in.)
var base_rescues := 0   # (checks)
func _out_of_base(h: Node3D, bb: AABB) -> void:
	var q := h.global_transform.affine_inverse() * player.global_position
	var c := bb.get_center()
	var k: float = Data.BASE_INSIDE_K
	if absf(q.x - c.x) > bb.size.x * 0.5 * k or absf(q.z - c.z) > bb.size.z * 0.5 * k or q.y > bb.end.y: return
	var sb: StaticBody3D = h.get_meta("hull_body")   # under its roof (inside or below it), not flying over a low part of it
	if not is_instance_valid(sb): return
	var top := (h.global_transform * Vector3(c.x, bb.end.y, c.z)).y + 20.0
	var rq := PhysicsRayQueryParameters3D.create(player.global_position, Vector3(player.global_position.x, top, player.global_position.z), HULL_LAYER)
	var rh := get_world_3d().direct_space_state.intersect_ray(rq)
	if rh.is_empty() or rh["collider"] != sb: return
	var hc := h.global_transform * c
	var away := Vector2(player.global_position.x - hc.x, player.global_position.z - hc.z)
	if away.length() < 0.5: away = Vector2(0, 1)
	var out := Vector2(hc.x, hc.z) + away.normalized() * (float(h.get_meta("half", 80.0)) + Data.BASE_OUT_GAP)
	player.global_position = Vector3(out.x, _ground(out.x, out.y) + Data.BASE_OUT_GAP * 0.5, out.y)
	vel = Vector3.ZERO
	base_rescues += 1
	message.emit("You can't get inside the base that way: land by it and INFILTRATE.")

func _ground_prop(path: String, width: float, want: Vector2, exact := false, rot := 0.0, stretch := Vector3.ONE) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var ps := load(path) as PackedScene
	if ps == null: return null
	var inst: Node3D = ps.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	var bb := ShipFactory._aabb(inst, Transform3D.IDENTITY)
	var w: float = width / maxf(maxf(bb.size.x, bb.size.z), 0.001)
	var half := maxf(bb.size.x, bb.size.z) * w * 0.5
	var site := Vector3(want.x, _ground(want.x, want.y), want.y) if exact else building_site(want, half, surf_boxes)
	holder.scale = Vector3.ONE * w * stretch
	holder.rotation.y = rot
	holder.position = Vector3(site.x, site.y - Data.BUILDING_SINK - bb.position.y * w, site.z)
	holder.set_meta("half", half)
	if path.contains("/bases3d/"): holder.set_meta("real_shape", true)   # v13.240
	tile_root.add_child(holder)
	surf_boxes.append([holder, bb])
	return holder

func _on_bld_pack(pk: String) -> void:
	if not pk.begins_with("bld_") or not surface_mode or not is_inside_tree() or not surf_boxes.is_empty(): return
	_faction_buildings()

var _st3d_wanted := {}   # v1.9d: station packs asked for in this system
func _want_st3d(key: String) -> void:
	if _st3d_wanted.has(key): return
	_st3d_wanted[key] = true
	if not Packs.pack_ready.is_connected(_on_st3d_pack): Packs.pack_ready.connect(_on_st3d_pack)
	Packs.request(key)

func _on_st3d_pack(pk: String) -> void:
	if not Data.is_st3d(pk) or surface_mode or not is_inside_tree(): return
	_station_model()
	_extras_st3d()

## v1.9d: the other stations of a system that wear a 3D model: dockable (their hub pages), a sphere to bump into.
var docks3d: Array = []
func _extras_st3d() -> void:
	for n: Node3D in docks3d + roamers:
		if not is_instance_valid(n) or n.has_meta("dressed") or not n.has_meta("station3d"): continue
		var key: String = n.get_meta("station3d")
		if not Packs.is_ready(key):
			_want_st3d(key)
			continue
		var holder := station3d(key, float(n.get_meta("scale_k", 1.0)))
		if holder == null: continue
		for ch in n.get_children():
			if ch is Node3D and not ch.has_meta("blink"): ch.visible = false
		n.add_child(holder)
		n.set_meta("dressed", true)
		_set_box(n, holder)   # v1.9q

## v1.9d: Cybermorph battleships that roam the system on a slow loop (not docks).
## v11.32: also a capital's own fleet (Data.FACTION_FLEET), on its own loop ("orbit", "speed", "side" metas).
var roamers: Array = []
func _update_roamers(dt: float) -> void:
	for n: Node3D in roamers:
		if not is_instance_valid(n): continue
		var orb: float = float(n.get_meta("orbit", Data.ROAMER_ORBIT)) + float(n.get_meta("side", 0.0))
		var a: float = float(n.get_meta("angle")) + dt * float(n.get_meta("speed", Data.ROAMER_SPEED)) / float(n.get_meta("orbit", Data.ROAMER_ORBIT))
		n.set_meta("angle", a)
		var c: Vector3 = n.get_meta("centre")
		var p := c + Vector3(cos(a), 0.0, sin(a)) * orb + Vector3(0, sin(a * 2.0) * Data.ROAMER_BOB, 0)
		var ahead := c + Vector3(cos(a + 0.05), 0.0, sin(a + 0.05)) * orb
		n.global_position = p
		if ahead.distance_to(p) > 0.1: n.look_at(Vector3(ahead.x, p.y, ahead.z), Vector3.UP)

# planet type: deep, shallow, land, high, sea level (-1 = no sea), polar caps, cloud cover, atmosphere tint
const PLANET_LOOKS := {
	"terran": [Color(0.05, 0.16, 0.42), Color(0.12, 0.42, 0.7), Color(0.25, 0.48, 0.2), Color(0.52, 0.45, 0.32), -0.05, true, 0.75, Color(0.45, 0.7, 1.0)],
	"jungle": [Color(0.03, 0.2, 0.3), Color(0.08, 0.45, 0.5), Color(0.12, 0.5, 0.18), Color(0.3, 0.6, 0.25), -0.05, true, 0.75, Color(0.45, 1.0, 0.7)],
	"ocean": [Color(0.02, 0.1, 0.4), Color(0.1, 0.45, 0.8), Color(0.75, 0.7, 0.5), Color(0.3, 0.55, 0.3), 0.28, true, 0.8, Color(0.4, 0.7, 1.0)],
	"ice": [Color(0.55, 0.7, 0.85), Color(0.75, 0.87, 0.95), Color(0.88, 0.93, 0.98), Color(0.6, 0.72, 0.85), -0.2, true, 0.4, Color(0.7, 0.9, 1.0)],
	"desert": [Color(0.55, 0.38, 0.2), Color(0.7, 0.5, 0.28), Color(0.82, 0.66, 0.4), Color(0.6, 0.36, 0.22), -1.0, false, 0.15, Color(1.0, 0.75, 0.5)],
	"lava": [Color(1.0, 0.45, 0.08), Color(0.9, 0.2, 0.05), Color(0.16, 0.1, 0.1), Color(0.3, 0.2, 0.18), -0.18, false, 0.2, Color(1.0, 0.45, 0.25)],
	"dead": [Color(0.2, 0.2, 0.23), Color(0.3, 0.3, 0.33), Color(0.42, 0.41, 0.42), Color(0.58, 0.56, 0.55), -1.0, false, 0.0, Color(0.5, 0.55, 0.65)],
	"gas": [Color(0.75, 0.55, 0.35), Color(0.9, 0.75, 0.55), Color(0.6, 0.42, 0.3), Color(0.95, 0.85, 0.7), -1.0, false, 0.0, Color(1.0, 0.85, 0.65)],
	"city": [Color(0.05, 0.1, 0.22), Color(0.1, 0.2, 0.35), Color(0.35, 0.37, 0.42), Color(0.75, 0.7, 0.5), -0.15, true, 0.5, Color(0.6, 0.8, 1.0)],
	"crystal": [Color(0.3, 0.15, 0.5), Color(0.5, 0.35, 0.8), Color(0.55, 0.8, 0.9), Color(0.9, 0.75, 1.0), -0.1, false, 0.3, Color(0.8, 0.6, 1.0)],
	"toxic": [Color(0.15, 0.3, 0.05), Color(0.4, 0.6, 0.1), Color(0.25, 0.28, 0.12), Color(0.6, 0.65, 0.2), -0.05, false, 0.6, Color(0.6, 1.0, 0.3)],
	"machine": [Color(0.06, 0.07, 0.1), Color(0.12, 0.14, 0.2), Color(0.3, 0.32, 0.38), Color(0.2, 0.75, 0.85), -0.2, false, 0.1, Color(0.4, 0.9, 1.0)],
}

# Real planet maps (the "worlds" pack, assets/worlds/<map>.jpg, made from NASA's public maps by
# tools/planets/make_worlds.py). planet type: variants of [map, colour tint, saturation]; a planet picks one by its id.
const PLANET_MAPS := {
	"terran": [["earth", Color(1, 1, 1), 1.0]],
	"jungle": [["earth", Color(0.72, 1.1, 0.68), 1.0]],
	"ocean": [["earth", Color(0.6, 0.86, 1.25), 0.7]],
	"ice": [["europa", Color(0.82, 0.93, 1.1), 1.0], ["pluto", Color(0.82, 0.95, 1.12), 0.35]],
	"desert": [["mars", Color(1, 1, 1), 1.0], ["io", Color(1.0, 0.86, 0.68), 0.9]],
	"lava": [["venus", Color(1.15, 0.62, 0.42), 1.1]],
	"dead": [["charon", Color(1, 1, 1), 0.8], ["ganymede", Color(0.72, 0.72, 0.75), 1.0]],
	"gas": [["jupiter", Color(1, 1, 1), 1.0], ["saturn", Color(1, 1, 1), 1.0], ["neptune", Color(1, 1, 1), 1.0], ["titan", Color(1, 0.95, 0.9), 1.0]],
	"city": [["ganymede", Color(0.55, 0.63, 0.82), 1.0], ["earth", Color(0.72, 0.78, 0.95), 0.25]],
	"crystal": [["europa", Color(1.0, 0.7, 1.28), 1.0], ["pluto", Color(0.92, 0.7, 1.25), 0.6]],
	"toxic": [["io", Color(0.7, 1.12, 0.4), 1.0], ["venus", Color(0.5, 1.05, 0.35), 0.9]],
	"machine": [["ganymede", Color(0.4, 0.76, 0.86), 1.0], ["charon", Color(0.45, 0.72, 0.82), 0.6]],
}
const PLANET_SHADER := """shader_type spatial;
render_mode unshaded, cull_back;
// One real map, coloured for this world. The sun and the planet never move, so the day and night sides are fixed:
// a single dot product, no lights. The atmosphere glows INSIDE the edge of the disc, on the lit side.
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform float roll = 0.0;
uniform vec2 flip = vec2(0.0);      // 1 = mirror that way, so one map gives four different worlds
uniform vec3 sun_dir = vec3(0.0, 0.0, 1.0);
uniform vec3 air : source_color = vec3(0.45, 0.7, 1.0);
uniform float air_k = 1.0;
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec2 uv = mix(UV, vec2(1.0) - UV, flip);
	vec3 c = texture(map, vec2(uv.x + roll, uv.y)).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, sat) * tint;
	float day = smoothstep(-0.16, 0.3, dot(normalize(wn), sun_dir));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = c * (0.03 + 0.97 * day) + air * rim * air_k * (0.06 + 0.94 * day);
}"""
const CLOUD_SHADER := """shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform sampler2D map : repeat_enable, filter_linear_mipmap;
uniform float amount = 0.7;
uniform float roll = 0.0;
uniform vec3 sun_dir = vec3(0.0, 0.0, 1.0);
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float day = smoothstep(-0.16, 0.3, dot(normalize(wn), sun_dir));
	ALBEDO = vec3(0.04 + 0.96 * day);
	ALPHA = clamp(texture(map, vec2(UV.x + roll, UV.y)).r * 1.6, 0.0, 1.0) * amount;
}"""
const HALO_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
// a THIN haze just outside the planet's edge, lit side only (the old one was a thick shell: a glass ball)
uniform vec4 tint : source_color;
uniform vec3 sun_dir = vec3(0.0, 0.0, 1.0);
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	// brightest right at the planet's edge (where this shell's facing is about 0.26), fading to nothing outward
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = smoothstep(0.0, 0.26, ndv) * (1.0 - smoothstep(0.26, 0.5, ndv));
	float day = smoothstep(-0.25, 0.35, dot(normalize(wn), sun_dir));
	ALBEDO = tint.rgb * f * 0.8 * (0.06 + 0.94 * day);
	ALPHA = f;
}"""
var planet_clouds: MeshInstance3D
var planet_real := false      # the planet wears its real map (the "worlds" pack is in)
var dock_gate: Node3D         # the planet docking gate: the owner's ring with four arch pieces round it

## Which map, tint and saturation this planet wears.
func planet_map(d: Dictionary) -> Array:
	var v: Array = PLANET_MAPS.get(d["palette"], PLANET_MAPS["terran"])
	return v[absi(hash(d["id"])) % v.size()]

## The real-map material for one world: its type's map, tinted, rolled and mirrored by its id, lit from the sun's side.
func _world_material(d: Dictionary, at: Vector3) -> ShaderMaterial:
	var pm := planet_map(d)
	var look: Array = PLANET_LOOKS.get(d["palette"], PLANET_LOOKS["terran"])
	if _world_shader == null:
		_world_shader = Shader.new()
		_world_shader.code = PLANET_SHADER
	var m := ShaderMaterial.new()
	m.shader = _world_shader
	m.set_shader_parameter("map", load("res://assets/worlds/%s.jpg" % pm[0]))
	m.set_shader_parameter("tint", Vector3(pm[1].r, pm[1].g, pm[1].b))
	m.set_shader_parameter("sat", pm[2])
	m.set_shader_parameter("roll", float(absi(hash(str(d["id"]) + "roll")) % 1000) / 1000.0)
	var fh := absi(hash(str(d["id"]) + "flip"))
	m.set_shader_parameter("flip", Vector2(float(fh % 2), float((fh / 2) % 2)))
	m.set_shader_parameter("sun_dir", (sun_pos - at).normalized())
	m.set_shader_parameter("air", look[7])
	m.set_shader_parameter("air_k", 0.25 if d["palette"] in ["dead", "machine"] else 0.9)
	return m
var _world_shader: Shader

## Placeholder planets and stations: the rest of the system's catalog contents. You can see them, target them and fly
## to them; no docking or landing yet. Planets wear their type's real map (a flat temporary colour until the "worlds"
## pack is in); stations are a small code-made stand-in in the faction's colour.
var extras: Array = []          # Node3D, meta kind "landmark"
var hidden_extras: Array = []   # v11.54 (owner): hidden stations not found yet: off the map, the lists and the dock until you fly near
var platforms: Array = []       # v1.9b: the docking platforms floating over the other planets (dock there for its jobs)
var extra_worlds: Array = []    # [MeshInstance3D, data] waiting for / wearing the real map
func _build_extras() -> void:
	if surface_mode or not extras.is_empty() or not is_inside_tree(): return
	platforms = platforms.filter(func(x): return is_instance_valid(x))
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = Data.PH_SPHERE_SEGMENTS
	sphere.rings = Data.PH_SPHERE_SEGMENTS / 2
	for d: Dictionary in sys.get("more_planets", []):
		var n := Node3D.new()
		n.name = d["name"]
		n.position = d["pos"]
		n.set_meta("kind", "landmark")
		n.set_meta("info", d)
		n.set_meta("radius", float(d["radius"]))
		add_child(n)
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.scale = Vector3.ONE * float(d["radius"])
		var look: Array = PLANET_LOOKS.get(d["palette"], PLANET_LOOKS["terran"])
		var tm := StandardMaterial3D.new()      # temporary colouring
		tm.albedo_color = (look[2] as Color).lerp(look[1], 0.4)
		tm.roughness = 1.0
		mi.material_override = tm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		extras.append(n)
		extra_worlds.append([mi, d])
		_build_platform(n, d)   # v1.9b
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 12
	cyl.rings = 1
	for d: Dictionary in sys.get("more_stations", []):
		var n := Node3D.new()
		n.name = d["name"]
		n.position = d["pos"]
		n.set_meta("kind", "landmark")
		n.set_meta("info", d)
		n.set_meta("radius", Data.PH_STATION_RADIUS)
		add_child(n)
		var c: Color = d["color"]
		# v2.2 (owner: "remove this dumb station"): no more pole-and-ring stand-in; the real station model instead
		if ShipFactory.has_real_model("station"):
			var sm := ShipFactory.build("station")
			sm.name = "StationModel"
			sm.scale = Vector3.ONE * Data.PH_STATION_MODEL_K
			n.add_child(sm)
		_mesh(n, BoxMesh.new(), Vector3(0, 24, 0), Color(1.0, 0.85, 0.5), Vector3(2, 2, 2), Vector3.ZERO, true)
		var secret: bool = d.get("hidden", false) and not (str(d.get("id", "")) in GS.found_stations)   # v11.54: a hidden rival station
		if secret: hidden_extras.append(n)
		else: extras.append(n)
		if Data.is_st3d(d.get("model", "")):   # v1.9d: one of the owner's 3D stations: dockable, its own size
			n.set_meta("station3d", str(d["model"]))
			n.set_meta("radius", STATION_WIDTH * Data.st3d_scale(str(d["model"])) * Data.STATION3D_HIT)
			n.set_meta("dock", true)
			if not secret: docks3d.append(n)
	for r: Array in Data.STATION3D_ROAMERS.get(sys_id, []):   # v1.9d: roaming Cybermorph battleships
		var rn := Node3D.new()
		rn.name = str(r[1])
		rn.set_meta("kind", "landmark")
		rn.set_meta("info", {"id": "%s_%s" % [sys_id, r[0]], "name": str(r[1]), "kind": "landmark", "desc": "Roaming Cybermorph battleship. It patrols this system; it is not a dock."})
		rn.set_meta("station3d", str(r[0]))
		rn.set_meta("scale_k", Data.ROAMER_SCALE)
		rn.set_meta("radius", STATION_WIDTH * Data.ROAMER_SCALE * Data.STATION3D_HIT)
		rn.set_meta("roamer", true)
		rn.set_meta("angle", float(roamers.size()) * PI + float(absi(hash(sys_id)) % 628) / 100.0)
		rn.set_meta("centre", (sys["station"]["pos"] as Vector3))
		add_child(rn)
		_mesh(rn, cyl, Vector3.ZERO, Color(0.55, 0.2, 0.6), Vector3(20, 60, 20))   # (stand-in until its pack is in)
		roamers.append(rn)
		extras.append(rn)
	_fleet_guard()
	_update_roamers(0.0)
	_extras_st3d()
	_extra_worlds_real()

## v11.32 (owner: "put them in the game, where they need to go"): a faction's capital system has its fleet out: the
## battleship with its cruiser, frigate and two starfighters, looping round the main station (not hostile; scan them).
var fleet_guard: Array = []
## v13.535: the fleet packs this system shows (its own faction's, or the nearby faction a hidden ship comes from)
func _fleet_packs_here() -> Array:
	var out: Array = []
	var fac := str(sys.get("faction", ""))
	if Data.FACTION_FLEET.has(fac): out.append(FleetCatalog.pack_of(fac))
	elif SystemBuilder.is_unknown(sys):
		var nf := _near_fleet_faction()
		if nf != "": out.append(FleetCatalog.pack_of(nf))
	elif SystemBuilder.is_enemy_space(sys):
		var facs: Array = Data.FACTION_FLEET.keys()
		out.append(FleetCatalog.pack_of(facs[absi(hash(sys_id + "_hidden_ally")) % facs.size()]))
	return out

func _fleet_here_ready() -> bool:
	for pk in _fleet_packs_here():
		if not Packs.is_ready(pk): return false
	return true

func _on_fleet_pack(pk: String) -> void:
	if not (pk == "faction_fleet" or pk.begins_with("fleet_")) or not _fleet_here_ready() or surface_mode or not is_inside_tree(): return
	Packs.pack_ready.disconnect(_on_fleet_pack)
	_fleet_guard()
	_update_roamers(0.0)
	if fleet_patrols.is_empty(): _fleet_patrols()

## v11.99 (owner: "you may have something hidden, like an alliance battleship hidden in the asteroids or in the nebula
## clouds within enemy star systems"): in alien space one battleship of a human faction lies hidden in a cloud (or the
## asteroid field), barely moving. Peaceful to you unless you shoot it.
## v12.6: the fleet faction whose charted system is nearest this square on the galaxy board ("" = none).
func _near_fleet_faction() -> String:
	var rows: Array = GalaxyData.TILES + SystemBuilder.open_rows()
	var me := Vector2(-99, -99)
	for t in rows: if t[0] == sys_id: me = Vector2(float(t[3]), float(t[4]))
	var best := ""
	var bd := INF
	for t in rows:
		if not Data.SYSTEMS.has(t[0]): continue
		var f := str(Data.SYSTEMS[t[0]].get("faction", ""))
		if not Data.FACTION_FLEET.has(f): continue
		var d := me.distance_to(Vector2(float(t[3]), float(t[4])))
		if d < bd: bd = d; best = f
	return best

func _hidden_ally_ship(kind := "battleship", fac := "") -> void:
	var facs: Array = Data.FACTION_FLEET.keys()
	var fac2: String = fac if fac != "" else facs[absi(hash(sys_id + "_hidden_ally")) % facs.size()]
	var key := str(Data.FACTION_FLEET[fac2].get(kind, ""))
	if key == "" or not ShipFactory.has_real_model(key) or Boarding.sunk.has(sys_id): return
	var spots: Array = nebulae_of(sys_id, sys).filter(func(nb): return not bool(nb.get("main", false)) and not bool(nb.get("backdrop", false))).map(func(nb): return nb["center"])
	if kind != "battleship":   # v12.6 (owner: "a vessel hiding in the asteroid field"): a rock cloud or the main field
		spots = nebulae_of(sys_id, sys).filter(func(nb): return str(nb.get("weather", "")) == "rocks" and not bool(nb.get("backdrop", false))).map(func(nb): return nb["center"])
	if sys.has("asteroids") and float(sys["asteroids"].get("radius", 0.0)) > 1.0: spots.append(sys["asteroids"]["center"])
	if spots.is_empty(): return
	var home: Vector3 = spots[absi(hash(sys_id + "_hide")) % spots.size()]
	var e := spawn_unit(key, home + Vector3(400, 0, 0), home)
	e["faction"] = fac2
	e["fleet_patrol"] = true
	e["hidden_ally"] = true
	e["loop_r"] = 400.0
	e["orbit"] = 0.0
	e["aggro"] = false
	e["provoked"] = false
	(e["node"] as Node3D).name = "%s %s (hidden)" % [fac2, kind.capitalize()]
	_make_carrier(e)
	fleet_patrols.append(e)

## v11.38 (owner: "put battleships out in the star systems on patrol: if you attack it, or your reputation is bad
## (orange or red), it attacks you, 15 fighters launched at a time, 90 in all, or destroy the battleship; a cruiser on
## patrol launches 5 at a time, 30 in all"): every system of a faction with a fleet has its battleship and its cruiser
## out on a wide loop. They are real ships (scan, shoot, destroy); peaceful until provoked or your standing turns
## hostile, then their guns open up and their hangars launch.
var fleet_patrols: Array = []
var force_clash := false   # (tests: always bring the raider)
func _fleet_patrols() -> void:
	fleet_patrols = []
	if surface_mode: return
	var fac := str(sys.get("faction", ""))
	var fl: Dictionary = Data.FACTION_FLEET.get(fac, {})
	if fl.is_empty() and SystemBuilder.is_enemy_space(sys): fl = {"_hidden": true}   # v11.99: alien space: the hidden ally ship below
	if fl.is_empty() and SystemBuilder.is_unknown(sys): fl = {"_hidden_near": _near_fleet_faction()}   # v12.6: the uncharted areas
	if fl.is_empty() or str(fl.get("_hidden_near", "x")) == "": return
	if not _fleet_here_ready():
		if not Packs.pack_ready.is_connected(_on_fleet_pack): Packs.pack_ready.connect(_on_fleet_pack)
		return
	if fl.has("_hidden"):
		_hidden_ally_ship()
		return
	if fl.has("_hidden_near"):   # v12.6 (owner: "the factions that are close by ... one faction vessel, not a battleship, hiding in the asteroid field")
		_hidden_ally_ship(Data.UNKNOWN_ALLY_KIND, str(fl["_hidden_near"]))
		return
	var c0: Vector3 = sys["station"]["pos"]
	var a0 := float(absi(hash(sys_id + "_fleet")) % 628) / 100.0
	var k := 0
	var roles: Array = ["battleship", "cruiser"]
	if home_of(sys_id) == fac:   # v11.87 (owner): a faction's home system has 3 battleships on patrol, every other one 1
		for i in Data.HOME_BATTLESHIPS - 1: roles.append("battleship")
	var n_roles := roles.size()
	for role in roles:
		if role == "battleship" and Boarding.sunk.has(sys_id): continue   # v11.45: you blew its reactor (this session)
		var key := str(fl.get(role, ""))
		if key == "" or not ShipFactory.has_real_model(key): continue
		var ang := a0 + TAU * float(k) / float(n_roles)
		var home: Vector3 = c0 + Vector3(cos(ang), 0.0, sin(ang)) * float(Data.FLEET_PATROL_AT[role])
		var hy := absi(hash(sys_id + role + str(k)))   # v13.71 (owner): not every ship on the same horizon
		home.y += (1.0 if hy % 2 == 0 else -1.0) * lerpf(Data.FLEET_LIFT[0], Data.FLEET_LIFT[1], float(hy % 1000) / 1000.0)
		var e := spawn_unit(key, home + Vector3(float(Data.FLEET_PATROL_LOOP[role]), 0, 0), home)
		e["faction"] = fac
		e["fleet_patrol"] = true
		e["loop_r"] = float(Data.FLEET_PATROL_LOOP[role])
		e["orbit"] = 0.0
		e["aggro"] = false
		e["provoked"] = false
		var nm := "%s %s" % [fac, str(e["def"]["name"]).trim_prefix(fac + " ")]
		var same := fleet_patrols.filter(func(o): return str(o["def"]["name"]) == str(e["def"]["name"])).size()
		(e["node"] as Node3D).name = nm if same == 0 else "%s %d" % [nm, same + 1]   # (v11.87: Battleship, Battleship 2, 3)
		_make_carrier(e)
		fleet_patrols.append(e)
		if role == "battleship" and fac in Data.BOARDABLE: _boardable(e)   # v11.45
		k += 1
	_junction_guards(fac, fl)   # v13.318
	# v11.41: now and then the rival's battleship raids here (its loop passes within sight of the home battleship's)
	var rv := Factions.rival(fac)
	var rfl: Dictionary = Data.FACTION_FLEET.get(rv, {})
	if rfl.is_empty() or fleet_patrols.is_empty() or str(sys.get("role", "")) == "capital" or randf() >= Data.FLEET_CLASH_CHANCE and not force_clash: return
	var rkey := str(rfl.get("battleship", ""))
	if not ShipFactory.has_real_model(rkey): return
	var hb: Dictionary = fleet_patrols[0]
	var away: Vector3 = ((hb["home"] as Vector3) - c0).normalized().rotated(Vector3.UP, 0.9)
	var rhome: Vector3 = (hb["home"] as Vector3) + away * Data.FLEET_CLASH_APART
	rhome.y = c0.y - ((hb["home"] as Vector3).y - c0.y)   # v13.71: the raider on the other side of the plane
	var re := spawn_unit(rkey, rhome + Vector3(-float(Data.FLEET_PATROL_LOOP["battleship"]), 0, 0), rhome)
	re["faction"] = rv
	re["fleet_patrol"] = true
	re["raider"] = true
	re["loop_r"] = float(Data.FLEET_PATROL_LOOP["battleship"])
	re["orbit"] = PI
	re["aggro"] = false
	re["provoked"] = false
	(re["node"] as Node3D).name = "%s Battleship (raiding)" % rv
	_make_carrier(re)
	fleet_patrols.append(re)

## v13.318 (owner: "where the trade lanes come together, at that intersection, a battleship of the faction that controls
## the star system, or a capital ship, something big, to patrol that area"): one of the owner's capital ships on a slow
## loop over each choke point, lifted clear of the lanes (the system's battleship where its fleet has one to spare,
## else its cruiser). Peaceful until provoked, like the other patrols.
var junction_guards: Array = []
func _junction_guards(fac: String, fl: Dictionary) -> void:
	junction_guards = []
	var js: Dictionary = sys.get("junctions", {})
	var i := 0
	for jn in js:
		var role: String = Data.JUNCTION_GUARD_ROLES[i % Data.JUNCTION_GUARD_ROLES.size()]
		if role == "battleship" and Boarding.sunk.has(sys_id): role = "cruiser"
		var key := str(fl.get(role, fl.get("cruiser", "")))
		i += 1
		if key == "" or not ShipFactory.has_real_model(key): continue
		var c: Vector3 = js[jn]
		var hy := absi(hash(sys_id + str(jn)))
		var home := c + Vector3(0.0, (1.0 if hy % 2 == 0 else -1.0) * Data.JUNCTION_GUARD_LIFT, 0.0)
		var e := spawn_unit(key, home + Vector3(Data.JUNCTION_GUARD_LOOP, 0, 0), home)
		e["faction"] = fac
		e["fleet_patrol"] = true
		e["junction_guard"] = str(jn)
		e["loop_r"] = Data.JUNCTION_GUARD_LOOP
		e["orbit"] = float(hy % 628) / 100.0
		e["aggro"] = false
		e["provoked"] = false
		(e["node"] as Node3D).name = "%s %s (%s)" % [fac, str(e["def"]["name"]).trim_prefix(fac + " "), str(jn)]
		_make_carrier(e)
		fleet_patrols.append(e)
		junction_guards.append(e)

# ---------------------------------------------------------------- v11.45 BOARDING (owner: "go inside the battleship")
## Outside (v11.55 owner: "NO destructible top/front pieces on battleships: shield, then one hull"): a boardable
## battleship has one shield and one hull. Strip the SHIELD to 0 and its side hangar opens (green light); while the shield
## is above 0 a mech at the hangar is refused ("SHIELDS UP"). The shield comes back as usual (4 s after the last hit,
## then 2 %/s for capitals) and the hangar closes again the moment it is above 0.
var boarding := false        # this scene is the inside of a battleship
var board := {}              # the inside's state (phase, mechs, boss, bounty, core, escape timer)
var _board_asked := false
var _board_said_t := 0.0
var board_refused := 0       # (tests) "shields up" refusals shown
var _board_pending = null    # v11.60: BOARD pressed as a ship: the battleship to go into once the mech is out
func _boardable(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	if not n.has_meta("box_aabb") or not is_instance_valid(n.get_meta("box_holder", null)): return
	var hd: Node3D = n.get_meta("box_holder")
	var bb: AABB = n.get_meta("box_aabb")
	e["parts"] = []
	e["bay_local"] = bb.get_center() + bb.size * 0.5 * Data.BOARD_BAY_AT
	e["bay_holder"] = hd
	var bay := _part_mark("bay", 46.0)
	bay.name = "BayMark"
	bay.material_override = ShipFactory.mat(Color(0.3, 1.0, 0.45), true)
	hd.add_child(bay)
	bay.position = e["bay_local"]
	bay.visible = false   # (lit only while the shield is at 0)
	e["bay_node"] = bay
	e["boardable"] = true
	if Data.SHIELD_SHELLS and not is_instance_valid(e.get("shell", null)):   # v13.256: its shield, the shape of the ship
		e["shell"] = _shield_shell(hd, Data.SHELL_GROW_SHIP)

## v11.55: is this battleship's hangar open (its shield stripped to 0)?
static func board_open(e: Dictionary) -> bool:
	return e.get("boardable", false) and (float(e.get("sh", 1.0)) <= 0.0 or e.get("shield_broken", false))

## A glowing mark on a part, so you can see what to shoot (tower cyan, bridge orange, turrets red).
func _part_mark(role: String, r: float) -> Node3D:
	var col: Color = {"tower": Color(0.3, 0.9, 1.0), "bridge": Color(1.0, 0.6, 0.2)}.get(role, Color(1.0, 0.25, 0.2))
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r * 0.35
	sm.height = r * 0.7
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = ShipFactory.mat(col, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = r * 0.8
	hm.height = r * 1.6
	halo.mesh = hm
	halo.material_override = _glow_mat(col)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(halo)
	return mi

func _part_down(_pe: Dictionary) -> void:
	pass   # (v11.55: battleships have no shoot-off parts any more)

## The open side hangar: a mech that reaches it goes in (main loads the inside).
func _board_outside() -> void:
	if boarding or not is_instance_valid(player) or not controls: return
	_board_said_t = maxf(0.0, _board_said_t - get_process_delta_time())
	for e in enemies:
		if not e.get("boardable", false) or not is_instance_valid(e.get("bay_node", null)): continue
		if float(e.get("sh", 1.0)) <= 0.0 and e.get("boardable", false): e["shield_broken"] = true   # v11.60 (owner): once broken it stays down
		if not e.get("shield_broken", false) and float(e["hp"]) <= float(e["max"]) * Data.BOARD_HP_OPEN:   # v11.66 (owner): hull at half = the shield generator is gone
			e["shield_broken"] = true
			e["sh"] = 0.0
		var open := board_open(e)
		e["shield_down"] = open
		if open and is_instance_valid(e.get("shell", null)): _shell_break(e["shell"])   # v13.256: flicker, sparks, gone
		if (e["bay_node"] as Node3D).visible != open:
			(e["bay_node"] as Node3D).visible = open
			if open: message.emit("%s: SHIELD DESTROYED! It stays down: fly close and press BOARD." % str(e["node"].name))
		if not open and _near_ship(e) and _board_said_t <= 0.0:   # (refused while the shield is up)
			_board_said_t = 4.0
			board_refused += 1
			message.emit("SHIELDS UP: the hangar is sealed. Strip its shield to 0 to board.")
	if _board_pending != null and GS.form == "mech" and transform_t <= 0.0:   # (BOARD pressed as a ship: in once the mech is out)
		var bp: Dictionary = _board_pending
		_board_pending = null
		if enemies.has(bp) and not _board_asked:
			_board_asked = true
			board_request.emit(bp)

## v11.60 (owner: "fly next to the ship and it gives you the option"): close to a battleship whose shield is broken.
func _near_ship(e: Dictionary) -> bool:
	var n: Node3D = e["node"]
	return is_instance_valid(n) and n.global_position.distance_to(player.global_position) < float(e["def"].get("hit_r", 200.0)) + Data.BOARD_NEAR

func board_candidate() -> Dictionary:
	if boarding or not is_instance_valid(player): return {}
	for e in enemies:   # (v11.66: any boardable battleship, the mission ones too)
		if e.get("boardable", false) and board_open(e) and _near_ship(e): return e
	return {}

## BOARD pressed: the ship turns into its mech first if it has to, then in you go.
## v11.96: the facility you are close enough to go into (down on a world, not already inside), or {}.
func facility_candidate() -> Dictionary:
	if not surface_mode or boarding or not is_instance_valid(player): return {}
	for h: Node3D in planet_bases:
		# v13.255 (owner: "could not enter New Terra enemy base"): the reach counts from the base's edge, not its middle
		# (a big bunker compound is solid: from its centre you could never stand close enough), and the height from the
		# ground by it
		if not is_instance_valid(h) or not h.has_meta("facility"): continue
		var reach := maxf(Data.FACILITY_NEAR, float(h.get_meta("half", 80.0)) + Data.FACILITY_NEAR * 0.6)
		var gy := _ground(h.global_position.x, h.global_position.z)
		if is_instance_valid(h) and h.has_meta("facility") and Vector2(h.global_position.x - player.global_position.x, h.global_position.z - player.global_position.z).length() < reach \
				and player.global_position.y - maxf(gy, h.global_position.y) < Data.FACILITY_HIGH:   # v12.33 (owner): right by it, on the ground, not miles up in the air
			if h.has_meta("raid_e") and not bool((h.get_meta("raid_e") as Dictionary).get("shield_broken", false)):   # v13.241: its shield first
				if Time.get_ticks_msec() - _raid_hint_ms > 6000:
					_raid_hint_ms = Time.get_ticks_msec()
					message.emit("The base's shield is up: shoot the base till its shield generator goes down, then INFILTRATE.")
				continue
			_prefetch_facility(h.get_meta("facility"))
			return h.get_meta("facility")
	return {}

## v13.315 (owner: "a dock on top of each building ... you eject from the top and enter the building"): standing on a
## city megatower's roof, INFILTRATE goes into it (one of Data.TOWER_DECKS, picked by the tower). {} if not on one.
var _tower_roofs_key := ""
var _tower_roofs: Array = []   # [[AABB of the roof part, tower index]]
func tower_candidate() -> Dictionary:
	if not surface_mode or boarding or not is_instance_valid(player) or not Data.CITY_TOWERS or Data.TOWER_DECKS.is_empty(): return {}
	if not CityPlan.is_city_tile(planet_id, tile): return {}
	var tk := "%s|%d" % [planet_id, tile]
	if tk != _tower_roofs_key:
		_tower_roofs_key = tk
		_tower_roofs = []
		var cr := CityPlan.rect(planet_id, tile)
		var i := 0
		for rz in cr.size.y:
			for rx in cr.size.x:
				for tw in CityPlan.towers(planet_id, tile, cr.position + Vector2i(rx, rz)):
					if not bool(tw.get("main", false)): continue
					var top := AABB()
					for bx: AABB in CityTowers.solids(tw):
						if top.size == Vector3.ZERO or bx.end.y > top.end.y: top = bx
					_tower_roofs.append([top, i])
					i += 1
	var p := player.global_position
	for tr in _tower_roofs:
		var bx: AABB = tr[0]
		if p.x > bx.position.x - 20.0 and p.x < bx.end.x + 20.0 and p.z > bx.position.z - 20.0 and p.z < bx.end.z + 20.0 \
				and p.y > bx.end.y - 6.0 and p.y < bx.end.y + Data.TOWER_ROOF_HIGH:
			var site := {"name": "%s Tower %d" % [str(Surface.PLANETS.get(planet_id, {}).get("name", "City")), int(tr[1]) + 1], "tower": true,
				"planet": planet_id, "tile": tile, "difficulty": 1, "index": int(tr[1])}
			_prefetch_facility(site)
			return site
	return {}

var _raid_hint_ms := -100000
signal facility_request(site: Dictionary)
var _fac_pending := {}
func board_now() -> bool:
	# v12.29 (owner: "docking should just dock; when you're inside you transform"): no transforming out here
	# (it left you open, and you died mid-change). You go in as you are; inside you are the mech.
	var fs := facility_candidate()
	if fs.is_empty(): fs = tower_candidate()   # v13.315: a city tower's roof
	if not fs.is_empty():   # v11.96: ENTER the facility
		facility_request.emit(fs)
		return true
	var e := board_candidate()
	if e.is_empty() or _board_asked: return false
	_board_asked = true
	board_request.emit(e)
	return true

## Inside: the battleship's decks as a level (scripts/boarding.gd), the planet-surface code with a flat deck.
func setup_boarding(info: Dictionary) -> void:
	# v13.568 (owner: "I don't really think I see the loading circle moving"): with "stepped" the build hands a frame
	# back between its big steps, so the loading spinner keeps turning (await it; the world stays paused meanwhile)
	var stepped := bool(info.get("stepped", false))
	if stepped:
		set_process(false)
		set_physics_process(false)
	surface_mode = true
	boarding = true
	planet_id = ""
	sys_id = str(info["sys"])
	sys = Data.SYSTEMS[sys_id]
	_rng.seed = hash(sys_id + "_board")
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(Data.BOLT_CORE_W, Data.BOLT_CORE_W, Data.BOLT_LEN)
	_bolt_halo = BoxMesh.new()
	_bolt_halo.size = Vector3(Data.BOLT_HALO_W, Data.BOLT_HALO_W, Data.BOLT_LEN * 1.3)
	var fac := str(info["faction"])
	var tint: Color = Factions.def(fac).get("primary_color", Color(0.9, 0.7, 0.3))
	Boarding.PANEL_FACTION = fac if Data.FACTION_PANELS else ""   # v13.265: its own wall panels
	KitDress.FACTION = fac   # v13.406: its skin (Unity clean white and blue)
	_build_board_env(tint)
	var far := Vector3(0, -1000000, 0)
	planet = _placeholder(sys["planet"]["name"], "planet", far, sys["planet"])
	gate = _placeholder(sys["gate"]["name"], "gate", far, sys["gate"])
	gates = [gate]
	station = _placeholder("-", "none", far, {})
	nebula_center = far
	nebula_radius = 1.0
	belt_center = far
	belt_radius = 0.0
	_build_player()
	var root := Node3D.new()
	root.name = "BattleshipInside"
	add_child(root)
	var _t0 := Time.get_ticks_msec()
	_board_root = root
	_board_tint = tint
	_built_decks = {}
	var dy0 := INF
	var many_decks: bool = ((Boarding.INFO.get("fleet", {}) as Dictionary).get("decks", {}) as Dictionary).size() >= 4   # v13.414 (owner: "the deck that you're going to start on ... using the elevator as a loading screen, like Metal Gear Solid"): a big ship too
	if Boarding.STACKED and (bool(Boarding.INFO.get("station", false)) or many_decks):   # v13.227: a station builds the deck you start on; the others when you ride a lift to them
		dy0 = Boarding.deck_y(Boarding.START_AT)
		_built_decks[dy0] = true
	if stepped: await get_tree().process_frame
	var built: Dictionary = Boarding.build(root, tint, dy0)
	if stepped: await get_tree().process_frame
	if (Boarding.KIT or bool(Boarding.INFO.get("v2", false))) and env != null and env.environment != null:   # v13.399 (owner: "that purple don't look like no space station"): a clean white light aboard the kit decks, not the faction tint
		env.environment.ambient_light_color = Data.ODY_AMBIENT
		env.environment.ambient_light_energy = Data.ODY_AMBIENT_ENERGY
	var _t1 := Time.get_ticks_msec()
	merged_level = _merge_static(root, built)
	if OS.get_environment("HL_BTIME") != "": print("BTIME build %d merge %d" % [_t1 - _t0, Time.get_ticks_msec() - _t1])   # v12.44: the web build drew nothing past ~1000 pieces: one mesh per material
	if stepped: await get_tree().process_frame
	var _tr := Time.get_ticks_msec()
	_reshow(root)   # v12.34: on the web (phones) the freshly built level drew nothing until shown again
	if OS.get_environment("HL_BTIME") != "": print("BTIME reshow %d" % (Time.get_ticks_msec() - _tr))
	_level_lights = root.find_children("*", "OmniLight3D", true, false)   # v12.35: only the nearest few are on
	_cap_lights(true)
	surf_boxes = built["boxes"]
	board_segs = built.get("segs", [])   # v13.397
	board_doors = built["doors"]
	_board_alarm = built["alarm"]
	_board_path = built["path"]
	board_lifts = built.get("lifts", {})
	ground_mode = GS.form == "mech"   # v12.58: in the mothership you fly your ship
	player.global_position = Boarding.START_AT + Vector3(0, 6.0 if GS.form == "mech" else 30.0, 0)
	_face(Boarding.START_FACE)
	_stream_collect()   # v13.233: a station draws only the rooms round you
	vel = Vector3.ZERO
	board = {"phase": "fight", "faction": fac, "ship": str(info.get("name", "%s Battleship" % fac)), "guards": {}, "woke": {}, "escape": -1.0, "core": {}, "said": -1, "room": "lbay",
		"boss": {}, "bridge": {}, "bridge_drop": false, "hostage": null, "hostage_pay": false}
	var core := spawn_unit("ship_core", Boarding.CORE_AT + Vector3(0, 30, 0), Boarding.CORE_AT, "none")
	for c in (core["node"] as Node3D).get_children():
		if c is Node3D: (c as Node3D).visible = false
	(core["node"] as Node3D).add_child(_core_look(tint))
	(core["node"] as Node3D).name = "Reactor Core"
	core["locked"] = true
	core["board_core"] = true
	board["core"] = core
	var shield := MeshInstance3D.new()   # v11.71 (owner): the reactor sits in a shield until their boss is down
	var shm := SphereMesh.new()
	shm.radius = Boarding.CORE_SHIELD_R
	shm.height = Boarding.CORE_SHIELD_R * 2.0
	shield.mesh = shm
	shield.material_override = _glow_mat(Color(0.35, 0.75, 1.0))
	shield.position = Vector3(0, -30, 0)
	shield.name = "ReactorShield"
	(core["node"] as Node3D).add_child(shield)
	board["shield"] = shield
	if bool(info.get("escape", false)):   # v12.38: the breakout
		# v12.46 (owner: "Metal Gear ... guards walking around ... Freeze, you're under arrest ... only then you're
		# locked down"): it starts QUIET. The guards walk their rooms; keep out of their sight and walk to your ship.
		board["breakout"] = true
		board["phase"] = "sneak"
		board["escape"] = -1.0
		enemies.erase(core)   # (no reactor here: the middle room is the station's hub)
		(core["node"] as Node3D).queue_free()
		board["core"] = {}
		for d in board_doors:
			if Boarding.is_door(d, Boarding.ESCAPE_DOOR): d["locked"] = false
			for pr: Array in Boarding.INFO.get("blocked", []):   # v12.50: the sealed short cuts (red doors)
				if Boarding.is_door(d, pr):
					if Data.CUTTER_WRECKS:
						if not _wrecked_tunnels.has(str(pr[1])): _make_wreck(root, d)   # (one wreck per blocked passage; its other end is just open)
						_wrecked_tunnels[str(pr[1])] = true   # v13.73 (owner): the short cuts are blocked by wreckage the CUTTER cuts through (doors themselves can't be cut)
					else: d["sealed"] = true
		if is_instance_valid(_board_path): _board_path.visible = false   # v12.50 (owner: "too easy"): no lights to the hangar; the deck map shows where it is
		if not (bool(Boarding.INFO.get("tower", false)) and Data.TOWER_LAZY_GUARDS): _breakout_guards(fac)   # v13.345: a tower's guards come in floor by floor as its doors open (all ten floors' at once filled a phone's memory)
		if Data.BREAKOUT_SHELL_SHOWN: _breakout_shell(root)   # v12.49 (owner): the shell was the guide for the layout; it blocked the view: not drawn
		if Boarding.ROOMS.has("secure"):   # the lockdown console in the security office
			var sr: Array = Boarding.ROOMS["secure"]["r"]
			var cpos := Vector3((float(sr[0]) + float(sr[1])) * 0.5, Boarding.floor_of("secure", (float(sr[0]) + float(sr[1])) * 0.5, float(sr[2]) + 30.0), float(sr[2]) + 30.0)
			board["console"] = cpos
			var con := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(22, 12, 8)
			con.mesh = cbm
			con.material_override = _glow_mat(Color(1.0, 0.75, 0.2))
			con.name = "LockdownConsole"
			root.add_child(con)
			con.global_position = cpos + Vector3(0, 6, 0)
		if bool(info.get("calm", false)) and not Boarding.INFO.has("fleet"):   # v13.165 (owner: "one world, two rules"): the same deck, CALM
			board["phase"] = "calm"
			board["calm_deck"] = true
			_station_spots(root)
			_thin_guards(Data.STATION_VISIT_GUARDS)
			message.emit("Welcome aboard %s. Walk up to a sign for the BAR, the shops or the MISSION BOARD. Your ship waits in the HANGAR (east)." % str(info["name"]))
		elif Boarding.INFO.has("fleet"):
			if stepped: await get_tree().process_frame
			var _tf := Time.get_ticks_msec()
			_fleet_setup(root, info, fac)
			if OS.get_environment("HL_BTIME") != "": print("BTIME fleet_setup %d" % (Time.get_ticks_msec() - _tf))
		else: message.emit("You're in %s with a price on your head. Their guards are on patrol: keep out of their sight and find your way to YOUR SHIP in the hangar (MAP: the deck plan)." % str(info["name"]))
	else:
		message.emit("Inside the %s. Fight through toward the back of the ship and down into the belly: the REACTOR." % board["ship"])
	if stepped: await get_tree().process_frame
	life = StationLife.new()   # v12.48: tables / crates / consoles to break, marks on the walls, the crew
	life.name = "StationLife"
	root.add_child(life)
	var _tl := Time.get_ticks_msec()
	life.setup(self, fac, bool(info.get("escape", false)), tint)
	if OS.get_environment("HL_BTIME") != "": print("BTIME life %d" % (Time.get_ticks_msec() - _tl))
	if Boarding.STACKED and not _deck_nodes.is_empty(): _fleet_show_deck()   # v13.188
	_stream_collect()   # v13.233 (again, with the props and crew)
	_update_camera(1.0, true)
	if board.has("fleet") and stealth == "" and Data.BOARD_ARRIVAL_ALERT_R > 0.0: board["arrive_alert"] = Data.BOARD_ARRIVAL_DELAY   # v13.568
	if stepped:
		await get_tree().process_frame
		set_process(true)
		set_physics_process(true)

## v13.537 (owner: "tone down the graphics ... like Metal Gear Solid, lower graphics"): a retro look for inside ships.
## "ps2": the 3D drawn at a lower resolution and scaled up sharp, no glow, flat light, a little distance fog.
## "ps1": lower still, with heavier fog. "" = the normal look.
var _retro_tint: CanvasLayer
func set_retro(look: String) -> void:
	var vp := get_viewport()
	var e: Environment = env.environment if is_instance_valid(env) else null
	var cfg: Dictionary = Data.RETRO_LOOKS.get(look, {})
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = float(cfg.get("scale", 1.0))
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	if e != null:
		e.glow_enabled = cfg.is_empty()
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC if cfg.is_empty() else Environment.TONE_MAPPER_LINEAR
		e.fog_enabled = not cfg.is_empty()
		if not cfg.is_empty():
			e.fog_light_color = Color(0.05, 0.06, 0.08)
			e.fog_density = float(cfg.get("fog", 0.002))
		e.adjustment_enabled = cfg.has("sat")   # (a muted, cool grade, like the old Metal Gear games)
		if cfg.has("sat"):
			e.adjustment_saturation = float(cfg["sat"])
			e.adjustment_contrast = float(cfg.get("contrast", 1.0))
			e.ambient_light_energy = float(cfg.get("ambient", 0.6))
		if is_instance_valid(_retro_tint): _retro_tint.queue_free()
		if cfg.has("tint"):   # a colour wash over the 3D (the grade's tint)
			_retro_tint = CanvasLayer.new()
			_retro_tint.layer = -1
			var cr := ColorRect.new()
			cr.color = Color(cfg["tint"], 1.0)
			cr.set_anchors_preset(Control.PRESET_FULL_RECT)
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
			cr.material = mat
			_retro_tint.add_child(cr)
			add_child(_retro_tint)
	if is_instance_valid(cam) and not cfg.is_empty(): cam.far = float(cfg.get("far", 3000.0))
	elif is_instance_valid(cam): cam.far = 3000.0

func _build_board_env(tint: Color) -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.02, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.57, 0.62).lerp(tint, 0.15)
	e.ambient_light_energy = 0.6   # (v11.70: a dark ship, lit by its lamps; v12.32 (owner: "there should never be a situation where I'm in a pitch black area"): a floor of light everywhere)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	env.environment = e
	add_child(env)
	_sky = ProceduralSkyMaterial.new()   # (the surface code may touch it; not shown)
	var key := DirectionalLight3D.new()
	key.light_energy = 0.5
	key.rotation_degrees = Vector3(-70, 20, 0)
	add_child(key)
	cam = Camera3D.new()
	cam.far = 3000.0
	cam.near = 0.5
	cam.fov = 70.0
	cam.current = true
	cam.top_level = true
	add_child(cam)

## The reactor core: a glowing column in the middle of the hall.
## v13.571 (owner: "like a real spaceship door ... it should separate in the middle, apart, as it goes into the walls
## like an elevator ... it looks like you made it fold up like a garage door"): the two leaves part in the middle and
## slide sideways, whole, into the wall: the part of a leaf that has passed its jamb is simply not drawn (the leaf's
## own material, Boarding.door_leaf_mat), so nothing stands free beside the doorway (v13.568) and nothing is squashed.
func _door_leaf(mi: MeshInstance3D, o: float) -> void:
	var at: Vector3 = mi.get_meta("closed_at")
	var off: Vector3 = mi.get_meta("open_off")
	mi.position = at + off * o
	if not Data.DOOR_POCKET or not (mi.material_override is ShaderMaterial): return
	var dir := off.normalized()
	var wd := off.length()
	if not mi.has_meta("jamb_set") and mi.is_inside_tree():
		mi.set_meta("jamb_set", true)
		var pt: Transform3D = (mi.get_parent() as Node3D).global_transform
		(mi.material_override as ShaderMaterial).set_shader_parameter("jamb", pt * (at + dir * wd * 0.5))
		(mi.material_override as ShaderMaterial).set_shader_parameter("outw", (pt.basis * dir).normalized())
	var st := mi.get_node_or_null("Stripe") as Node3D   # the light bar goes into the wall with its leaf
	if st != null:
		var ln := maxf(wd - 2.0, 0.1)
		var end := minf(ln * 0.5, wd * 0.5 - o * wd)
		var vis := end + ln * 0.5
		st.visible = vis > 0.05
		if st.visible:
			var c := dir * ((end - ln * 0.5) * 0.5)
			st.position = Vector3(c.x, st.position.y, c.z)
			st.scale = Vector3(vis / ln if absf(dir.x) > 0.5 else 1.0, 1.0, vis / ln if absf(dir.z) > 0.5 else 1.0)

func _core_look(tint: Color) -> Node3D:
	var root := Node3D.new()
	var col := tint.lerp(Color(1, 1, 1), 0.3)
	for i in 3:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 9.0 - i * 2.0
		cm.bottom_radius = 9.0 - i * 2.0
		cm.height = 44.0 + i * 6.0
		cm.radial_segments = 24
		mi.mesh = cm
		mi.material_override = ShipFactory.mat(col, true) if i == 2 else _glow_mat(col)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var lamp := OmniLight3D.new()
	lamp.light_color = col
	lamp.light_energy = 3.0
	lamp.omni_range = 160.0
	root.add_child(lamp)
	return root

## Inside, every frame: deck, roof, walls; their mechs kept in; the fight's steps.
var board_arrival_alerted := -1   # (checks) guards set on you as you came aboard
var _board_prev := Vector3.INF   # v13.329: where you were at the end of the last boarding frame (walls push you back that side)
func _board_update(dt: float) -> void:
	var p := player.global_position
	# v13.568 (owner: "there's people on the floor, they're just walking around casually. They should be trying to
	# attack me"): you docked a mech in an enemy ship's hangar: the guards near where you came aboard fight at once
	# (a friendly visit, and the guards deeper in the ship, keep their Metal Gear rules)
	if float(board.get("arrive_alert", -1.0)) > 0.0:
		board["arrive_alert"] = float(board["arrive_alert"]) - dt
		if float(board["arrive_alert"]) <= 0.0:
			board_arrival_alerted = 0
			for e in enemies:
				if not bool(e.get("soldier", false)) or not is_instance_valid(e.get("node")): continue
				var en: Node3D = e["node"]
				if absf(en.global_position.y - p.y) < 40.0 and en.global_position.distance_to(p) < Data.BOARD_ARRIVAL_ALERT_R:
					e["alerted"] = true
					board_arrival_alerted += 1
			if board_arrival_alerted > 0:
				Sfx.play("alarm", -8.0)
				message.emit("INTRUDER ALERT! The hangar guards are on you.")
	if not board_lifts.is_empty(): _board_lifts(dt)   # v12.51: the lifts
	p = player.global_position
	var riding := Boarding.STACKED and board.has("fleet") and _fleet_elev(dt)   # v13.96: a lift car between decks
	p = player.global_position
	var floor_y := Boarding.floor_at(p) + 6.0   # v11.71: decks at different heights, ramps between them
	altitude = p.y - floor_y + 6.0
	if riding:
		grounded = ground_mode
	else:
		if ground_mode and grounded and vel.y <= 0.5 and p.y > floor_y and p.y - floor_y < Data.GROUND_STICK and sword_kind != "flip":
			player.global_position.y = floor_y
			vel.y = 0.0
		grounded = ground_mode and player.global_position.y <= floor_y + 0.6 and vel.y <= 0.5 and sword_kind != "flip"
		if player.global_position.y < floor_y:
			player.global_position.y = floor_y
			if vel.y < 0.0: vel.y = 0.0
		var roof := maxf(Boarding.roof_at(player.global_position) - 8.0, floor_y)   # (v13.128: a low pilot room never pushes you under its floor)
		if player.global_position.y > roof:
			player.global_position.y = roof
			if vel.y > 0.0: vel.y = 0.0
	# v12.15 (owner: "in a dungeon I transformed to the ship and could fly outside the walls"): inside, a ship is held to
	# a walking pace through the decks, and anything that ends up outside every room is put back in the nearest one
	var pulling := _grapple_tick(dt)   # v13.263
	var hv := Vector3(vel.x, 0, vel.z)
	var hv_cap: float = Data.BOARD_MAX_SPEED if not pulling else Data.GRAPPLE_SPEED
	if escape_pilot and sprint and speed_k >= 1.0: hv_cap = Data.FOOT_SPEED * Data.SPEED_BOOST_K * esc_h() / Data.FOOT_H   # (the speed boost)
	if hv.length() > hv_cap:
		hv = hv.normalized() * hv_cap
		vel = Vector3(hv.x, vel.y, hv.z)
	var leaving: bool = str(board.get("phase", "")) in ["escape", "out", "sneak", "calm"] and player.global_position.x > Boarding.EXIT_X - 40.0 and not board.has("fleet")   # (v13.92: a fleet ship's bay is closed: no open side to walk out of)
	if not leaving and not Boarding.inside(player.global_position):
		var q := Boarding.keep_in(player.global_position, 6.0)
		player.global_position = Vector3(q.x, player.global_position.y, q.z)
		vel = Vector3(0, vel.y, 0)
	if riding or (_board_prev != Vector3.INF and _board_prev.distance_to(player.global_position) > 40.0): _board_prev = Vector3.INF   # (a lift ride or a jump across the ship: not a step)
	for bx: Array in surf_boxes: _push_out_box(bx[0], bx[1], "ground", _board_prev)
	for sg: Array in board_segs: _push_out_seg(sg, _board_prev)   # v13.397: the angled walls
	_fleet_mech_bounds(dt)
	if life != null:
		var pq := life.push_out(player.global_position, 5.0, _step_prev())
		if Vector2(pq.x - player.global_position.x, pq.z - player.global_position.z).length() > 0.01:
			player.global_position = pq
			vel = Vector3(vel.x * 0.3, vel.y, vel.z * 0.3)
		life.update(dt)
	_board_doors(dt)
	_stream_update(dt)
	_hostage_tick(dt)
	if player.global_position.x < Boarding.ENTRY_X:   # (the port bay's open side: in only; out is the starboard bay)
		player.global_position.x = Boarding.ENTRY_X
		if vel.x < 0.0: vel.x = 0.0
	if not board.has("fleet") and player.global_position.x > Boarding.EXIT_X - 2.0 and not str(board.get("phase", "")) in ["escape", "out", "sneak"]:
		player.global_position.x = Boarding.EXIT_X - 2.0
	for e in enemies:
		if e.get("walker", false) and not e.get("dormant", false):
			var n: Node3D = e["node"]
			if Boarding.STACKED and e.has("home") and absf(n.global_position.y - float((e["home"] as Vector3).y)) > 60.0:   # v13.186: a guard stays on his own deck
				n.global_position.y = float((e["home"] as Vector3).y)
			var q := Boarding.keep_in(n.global_position, 0.5 if e.has("routine") else 12.0)   # (v13.262: crew are people: they fit the pilot doors)
			n.global_position = Vector3(q.x, Boarding.floor_at(q) + Data.WALKER_STAND * float(e.get("stand_k", Data.MECH_BOSS_SCALE if e.get("boss_mech", false) else 1.0)), q.z)
	_board_steps(dt)
	_board_prev = player.global_position

func _board_steps(dt: float) -> void:
	if not controls: return
	var fac := str(board["faction"])
	var here := Boarding.room_at(player.global_position)
	if here != "": board["room"] = here
	if here != "":   # v12.0 (owner: "a fog of war map as I travel through it"): the areas you have been in
		if not board.has("seen"): board["seen"] = {}
		board["seen"][here] = true
	# v12.2 (owner: "they need to spawn in the room before I get in there"): the guards of the rooms next to yours are
	# already standing in them, waiting; they come at you when you walk in (or see you close up). The forward hold's
	# only on the way out.
	if here != "":
		if not board.has("nbrs"): board["nbrs"] = {}
		if not (board["nbrs"] as Dictionary).has(here):
			var nb: Array = []
			for k2 in Boarding.ROOMS: if k2 != here and not Boarding.joint(here, k2).is_empty(): nb.append(k2)
			board["nbrs"][here] = nb
		for rk in [here] + (board["nbrs"][here] as Array):
			if (board["woke"] as Dictionary).has(rk) or int(Boarding.ROOMS[rk]["guards"]) <= 0: continue
			if rk == "fhold" and str(board["phase"]) != "escape": continue
			board["woke"][rk] = true
			var R2: Dictionary = Boarding.ROOMS[rk]
			var r2: Array = R2["r"]
			var waiting: Array = []
			for k in spawn_ground_mechs(Vector3((float(r2[0]) + float(r2[1])) * 0.5, 0, (float(r2[2]) + float(r2[3])) * 0.5), fac, int(R2["guards"]), -42, 0):
				k["aggro"] = rk == here
				k["provoked"] = true
				var q := Vector3(_rng.randf_range(float(r2[0]) + 20.0, float(r2[1]) - 20.0), 0, _rng.randf_range(float(r2[2]) + 20.0, float(r2[3]) - 20.0))
				(k["node"] as Node3D).global_position = Vector3(q.x, Boarding.floor_of(rk, q.x, q.z) + Data.WALKER_STAND, q.z)
				waiting.append(k)
			board["guards"][rk] = waiting
	if here != "" and not (board.get("alarm", {}) as Dictionary).has(here) and (here != "fhold" or str(board["phase"]) == "escape"):
		if not board.has("alarm"): board["alarm"] = {}
		board["alarm"][here] = true
		board["woke"][here] = true
		var kids: Array = (board["guards"].get(here, []) as Array).filter(func(k): return enemies.has(k) and is_instance_valid(k["node"]))
		for k in kids: k["aggro"] = true
		var R: Dictionary = Boarding.ROOMS[here]
		if here == "reactor" and not board.get("breakout", false): _board_boss(fac)
		if here == "bridge" and not board.get("breakout", false): _board_bridge(fac, kids)
		if not kids.is_empty() or here == "reactor": message.emit("%s: %d of their %s!" % [str(R["label"]), kids.size() + (1 if here == "reactor" else 0), "creatures" if Data.BOARD_BEASTS.has(fac) else "mechs"])
	if here == "bridge" or not (board.get("bridge", {}) as Dictionary).is_empty(): _bridge_tick()
	if board.has("fleet"): _fleet_tick(dt)
	match str(board["phase"]):
		"fight":   # the reactor's shield is up until their boss is down
			var core: Dictionary = board["core"]
			var bs: Dictionary = board.get("boss", {})
			if bool(core.get("locked", false)) and (board["woke"] as Dictionary).has("reactor") and not bs.is_empty() and not (enemies.has(bs) and is_instance_valid(bs["node"])):
				core["locked"] = false
				if is_instance_valid(board.get("shield")): (board["shield"] as Node3D).visible = false
				message.emit("Their boss is down: the REACTOR'S SHIELD IS DOWN. Blow it!")
		"calm":   # v13.165: walking the station as a guest: back to your ship to leave
			if _out_now():
				board["phase"] = "out"
				board_exit.emit(true)
		"sneak":   # v12.46: the breakout, unseen so far: walk out to your ship
			if _out_now():
				board["phase"] = "out"
				board_exit.emit(true)
		"escape":
			if board.get("breakout", false):   # v12.46: the alert: the console opens the hangar; no reactor clock
				var con: Vector3 = board.get("console", Vector3.INF)
				if con != Vector3.INF and Vector2(player.global_position.x - con.x, player.global_position.z - con.z).length() < 45.0:
					board.erase("console")
					for d in board_doors:
						if Boarding.is_door(d, Boarding.ESCAPE_DOOR): d["locked"] = false
					Sfx.play("button", -2.0, 0.8)
					message.emit("Lockdown override! The HANGAR is open: get to your ship!")
				if _out_now():
					board["phase"] = "out"
					board_exit.emit(true)
				return
			board["escape"] = float(board["escape"]) - dt
			var left := int(ceil(float(board["escape"]))) if float(board["escape"]) < 1.0e6 else 999999
			if left < 999999 and left != int(board["said"]) and ((left > 60 and left % 60 == 0) or (left <= 60 and left % 10 == 0) or left <= 5):   # (v13.136: every minute, then every 10 s)
				board["said"] = left
				message.emit("%d SECONDS!" % left)
			if _out_now():
				board["phase"] = "out"
				if board.get("hostage_pay", false): GS.credits += Data.BOARD_BOUNTY_PAY
				board_exit.emit(true)
			elif float(board["escape"]) <= 0.0:
				board["phase"] = "lost"
				message.emit("The reactor went up with you inside.")
				GS.hull = 0.0
				_explode(player.global_position)
				controls = false
				_die()

## v12.47 (owner: "Tripo space stations give you a good shell to build on"): the station's own model, stretched round
## the deck plan that was laid out from its silhouette (Boarding.footprint), both faces drawn so its hull is seen
## from inside: past the hangar's open side, the station's own hull.
var board_lifts := {}   # v12.51: lift passage -> its platform node
var _lift_state := {}    # lift -> {target, on_t}
var lift_rides := 0      # (tests)
## v12.51 (owner: "make real elevators"): step on a lift's platform and it carries you to the other deck; walk up to it
## from a deck it isn't at and it comes to you. You can't step off it (or onto it) where its edge stands above or
## below the deck.
func _board_lifts(dt: float) -> void:
	var p := player.global_position
	var here := Boarding.room_at(p)
	for k in board_lifts:
		var R: Dictionary = Boarding.ROOMS[k]
		var ax: bool = R["axis"] == "x"
		var ya: float = float(R["y"][0])
		var yb: float = float(R["y"][1])
		var m := Boarding.lift_mid(k)
		var cur: float = Boarding.LIFT_Y.get(k, minf(ya, yb))
		if not _lift_state.has(k): _lift_state[k] = {"target": cur, "on_t": 0.0, "rode": false}
		var st: Dictionary = _lift_state[k]
		var inside: bool = here == k
		var u := p.x if ax else p.z
		var on := inside and absf(u - m) <= Boarding.LIFT_HALF
		var at_end: bool = is_equal_approx(cur, ya) or is_equal_approx(cur, yb)
		if on:
			st["on_t"] = float(st["on_t"]) + dt
			if float(st["on_t"]) > 0.5 and at_end and is_equal_approx(float(st["target"]), cur) and not bool(st["rode"]):   # (one ride; step off to ride again)
				st["target"] = yb if is_equal_approx(cur, ya) else ya
				st["rode"] = true
				lift_rides += 1
				Sfx.play("lift_moving", -8.0)   # v13.522
		else:
			st["on_t"] = 0.0
			st["rode"] = false
			if inside and at_end:   # called from the deck you're on
				var mine := ya if u < m else yb
				if not is_equal_approx(cur, mine): st["target"] = mine
		var tgt: float = st["target"]
		cur = move_toward(cur, tgt, dt * Data.LIFT_SPEED)
		Boarding.LIFT_Y[k] = cur
		var plat: Node3D = board_lifts[k]
		if is_instance_valid(plat): plat.global_position.y = cur
		if not inside: continue
		var side_y := ya if u < m else yb
		var edge := m - Boarding.LIFT_HALF if u < m else m + Boarding.LIFT_HALF
		if on:
			player.global_position.y = cur + 6.0
			vel.y = 0.0
			# off the platform only onto the deck it's level with
			var want_u := u + (vel.x if ax else vel.z) * dt
			if absf(want_u - m) > Boarding.LIFT_HALF - 1.0:
				var exit_y := ya if want_u < m else yb
				if absf(cur - exit_y) > 0.5:
					var cl := clampf(u, m - Boarding.LIFT_HALF + 1.0, m + Boarding.LIFT_HALF - 1.0)
					if ax: player.global_position.x = cl
					else: player.global_position.z = cl
					vel = Vector3(0 if ax else vel.x, vel.y, vel.z if ax else 0)
		elif absf(cur - side_y) > 0.5 and absf(u - edge) < 6.0:   # the platform isn't here: the shaft's edge stops you
			var back := edge - 6.0 if u < m else edge + 6.0
			if ax: player.global_position.x = back
			else: player.global_position.z = back
			vel = Vector3(0 if ax else vel.x, vel.y, vel.z if ax else 0)

var breakout_shell: Node3D
var life: StationLife   # v12.48: props, wall marks, crew (inside a deck)
func _breakout_shell(root: Node3D) -> void:
	var path := str(Boarding.INFO.get("shell", ""))
	if path == "" or not ResourceLoader.exists(path): return
	var lo: Vector3 = Boarding.INFO["shell_lo"]
	var hi: Vector3 = Boarding.INFO["shell_hi"]
	var span := 5.0 * Boarding.CELL
	var grow := 1.3   # (a bit bigger than the plan, so the hull's curve stays clear of the rooms' ceilings)
	var kx := span * grow / maxf(0.001, hi.x - lo.x)
	var kz := span * grow / maxf(0.001, hi.z - lo.z)
	var ky := (kx + kz) * 0.5
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for si in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var m0 := mi.get_active_material(si)
			if m0 is BaseMaterial3D:
				var m1 := (m0 as BaseMaterial3D).duplicate() as BaseMaterial3D
				m1.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(si, m1)
	var holder := Node3D.new()
	holder.name = "StationShell"
	holder.scale = Vector3(kx, ky, kz)
	holder.position = Vector3(2.0 * Boarding.CELL - (lo.x + hi.x) * 0.5 * kx, 30.0 - (lo.y + hi.y) * 0.5 * ky, -(lo.z + hi.z) * 0.5 * kz)
	holder.add_child(inst)
	root.add_child(holder)
	breakout_shell = holder

## v12.46: the breakout's guards, all at their posts from the start (soldiers, walking a loop round their post).
func _breakout_guards(fac: String) -> void:
	for rk in Boarding.ROOMS:
		var R2: Dictionary = Boarding.ROOMS[rk]
		if int(R2["guards"]) <= 0: continue
		board["woke"][rk] = true
		var r2: Array = R2["r"]
		var waiting: Array = []
		for k in spawn_ground_mechs(Vector3((float(r2[0]) + float(r2[1])) * 0.5, 0, (float(r2[2]) + float(r2[3])) * 0.5), fac, int(R2["guards"]), -42, 0):
			var q := Vector3(_rng.randf_range(float(r2[0]) + 30.0, float(r2[1]) - 30.0), 0, _rng.randf_range(float(r2[2]) + 30.0, float(r2[3]) - 30.0))
			(k["node"] as Node3D).global_position = Vector3(q.x, Boarding.floor_of(rk, q.x, q.z) + Data.WALKER_STAND, q.z)
			k["home"] = (k["node"] as Node3D).global_position
			k["orbit"] = _rng.randf() * TAU
			k["aggro"] = false
			_soldierify(k, fac)
			waiting.append(k)
		board["guards"][rk] = waiting
	if not board.has("alarm"): board["alarm"] = {}
	for rk in Boarding.ROOMS: board["alarm"][rk] = true   # (no "N of their mechs!" on walking in)

# ---------------------------------------------------------------- v13.89 FLEET SHIPS (owner: "use the same gameplay from
## the regular board missions ... put the enemies in, soldiers GLB ... I need all my controls"): a fleet ship's traced deck
## (Boarding.fleet_layout) runs as the breakout does: the pilot on foot, the faction's soldiers on patrol (they arrest you
## on sight), the CUTTER's wreckage, the deck map. On top: key-card doors (YELLOW, ORANGE, RED; green is open), each card
## carried by one guard (beat him and it's yours), the job's target (the GENERATOR to blow, the CAPTAIN to take, the
## HOSTAGE to free) and the way out: back to the bay you came aboard by.
const FLEET_MISSION_TEXT := {"sabotage": "blow the GENERATOR", "capture": "take the CAPTAIN", "rescue": "free the HOSTAGE", "": "look round"}
func _fleet_setup(root: Node3D, info: Dictionary, fac: String) -> void:
	var F: Dictionary = Boarding.INFO["fleet"]
	var fl := {"cards": [true, false, false, false], "kind": str(info.get("mission", "")), "done": false}
	for c0 in F.get("cards", []):   # v13.239: a fourth card (PURPLE: a hard facility) gets its own slot
		while (fl["cards"] as Array).size() <= int(c0["key"]): (fl["cards"] as Array).append(false)
	board["fleet"] = fl
	for l in F.get("locks", []):
		for d in board_doors:
			if Boarding.is_door(d, l["rooms"]): d["key"] = int(l["key"])
	var cards_now: Array = F.get("cards", [])
	if F.has("levels"):   # v13.133 (owner: "the keyholders can be in different areas each time, never where you can't reach them")
		var rr := RandomNumberGenerator.new()
		rr.randomize()
		board["fleet_rng"] = rr
		var picked: Array = []
		cards_now = []
		for c in F.get("cards", []):
			var at0 := _fleet_room_pick(rr, int(c["key"]) - 1, picked, true)
			if at0 == Vector3.INF: cards_now.append(c)
			else: cards_now.append({"key": int(c["key"]), "room": Boarding.room_at(at0), "at": [at0.x, at0.y, at0.z]})
		if GS.cutter_level < 3 and rr.randf() < Data.CUTTER_FIND_CHANCE: _fleet_cutter_find(root, rr, picked)
	for c in cards_now:
		var at := Vector3(float(c["at"][0]), float(c["at"][1]) + 10.0, float(c["at"][2]))   # (v13.96: [1] = its deck)
		for k in spawn_ground_mechs(at, fac, 1, -42, 0):
			(k["node"] as Node3D).global_position = Vector3(at.x, Boarding.floor_at(at) + Data.WALKER_STAND, at.z)
			k["home"] = (k["node"] as Node3D).global_position
			k["orbit"] = _rng.randf() * TAU
			k["aggro"] = false
			var cw := crew_of(fac, int(c["key"]), str(info.get("ship_id", "")))   # v13.148: a named crew member carries it, where the faction has them
			if cw.is_empty(): _soldierify(k, fac)
			else: _standify(k, fac, cw)
			k["card"] = int(c["key"])
			var cm := MeshInstance3D.new()   # the card he carries, over his head in its colour
			var bm := BoxMesh.new()
			bm.size = Vector3(4.0, 2.6, 0.6)
			cm.mesh = bm
			cm.material_override = _glow_mat(ShipInterior.KEY_COL[int(c["key"])])
			cm.position = Vector3(0, guard_h() - Data.WALKER_STAND + 3.0, 0)
			cm.name = "Card"
			(k["node"] as Node3D).add_child(cm)
			(k["node"] as Node3D).name = "%s · %s card" % [str(cw["name"]) if not cw.is_empty() else "%s Guard" % fac, ShipInterior.KEY_NAME[int(c["key"])]]
			var rk := str(c["room"])
			if not (board["guards"] as Dictionary).has(rk): board["guards"][rk] = []
			board["guards"][rk].append(k)
	var kind := str(fl["kind"])
	var T: Dictionary = F.get("targets", {})
	if T.has(kind):
		var tp := Vector3(float(T[kind]["at"][0]), float(T[kind]["at"][1]) + 10.0, float(T[kind]["at"][2]))
		tp.y = Boarding.floor_at(tp)
		fl["target_at"] = tp
		fl["need"] = int(T[kind].get("key", 0))
		match kind:
			"sabotage":
				var core := spawn_unit("ship_core", tp + Vector3(0, 30, 0), tp, "none")
				for c2 in (core["node"] as Node3D).get_children():
					if c2 is Node3D: (c2 as Node3D).visible = false
				(core["node"] as Node3D).add_child(_core_look(Factions.def(fac).get("primary_color", Color(0.9, 0.7, 0.3))))
				(core["node"] as Node3D).name = "Generator"
				core["locked"] = false
				core["board_core"] = true
				board["core"] = core
			"capture":
				for k in spawn_ground_mechs(tp, fac, 1, -42, 0):
					(k["node"] as Node3D).global_position = Vector3(tp.x, tp.y + Data.WALKER_STAND, tp.z)
					k["home"] = (k["node"] as Node3D).global_position
					k["orbit"] = 0.0
					k["aggro"] = false
					var cap := crew_of(fac, -1, str(info.get("ship_id", "")))
					if cap.is_empty(): _soldierify(k, fac)
					else: _standify(k, fac, cap)
					for key in ["hp", "max"]: k[key] = Data.GUARD_HP * 3.0
					k["fleet_target"] = true
					(k["node"] as Node3D).name = "%s Captain" % fac if cap.is_empty() else "%s (Captain)" % str(cap["name"])
					fl["captain"] = k
			"rescue":
				var hn := Node3D.new()
				hn.name = "Hostage"
				root.add_child(hn)
				hn.global_position = tp
				if ResourceLoader.exists(GUARD_GLB):
					var inst: Node3D = (load(GUARD_GLB) as PackedScene).instantiate()
					var bb := PilotRig._aabb(inst)
					var sk := guard_h() / maxf(0.01, bb.size.y)
					inst.scale = Vector3.ONE * sk
					inst.position = Vector3(-bb.get_center().x * sk, -bb.position.y * sk, -bb.get_center().z * sk)
					hn.add_child(inst)
				var lb := Label3D.new()
				lb.text = "HOSTAGE"
				lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				lb.font_size = 64
				lb.pixel_size = 0.06
				lb.modulate = Color(0.5, 1.0, 0.6)
				lb.position.y = guard_h() + 4.0
				hn.add_child(lb)
				hn.visible = false   # v13.178 (owner: "the hostage appears when you get there and you tractor him"): hidden until you find them
				fl["hostage"] = hn
		var bc := MeshInstance3D.new()   # a column of light on the next place to go (the target, then the way out)
		var cy := CylinderMesh.new()
		cy.top_radius = 3.0
		cy.bottom_radius = 3.0
		cy.height = 30.0
		bc.mesh = cy
		bc.material_override = _glow_mat(Color(1.0, 0.85, 0.3))
		bc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bc.name = "Waypoint"
		root.add_child(bc)
		bc.global_position = tp + Vector3(0, 15.0, 0)
		fl["beacon"] = bc
		bc.visible = false   # v13.130 (owner: "the player has to figure it out"): shown only when Evee marks it
	var _t2 := Time.get_ticks_msec()
	if Boarding.STACKED:
		_fleet_decks(root)
		_fleet_show_deck()   # v13.187: only the deck you are on is drawn from the start (all five at once blacked out phones)
	if OS.get_environment("HL_BTIME") != "": print("BTIME decks %d" % (Time.get_ticks_msec() - _t2))
	if (bool(Boarding.INFO.get("station", false)) or bool(Boarding.INFO.get("facility", false))) and is_instance_valid(env):   # v13.187: no room lamps on a station (v13.239: or a facility): a brighter deck light
		env.environment.ambient_light_energy = 1.25
	var _t3 := Time.get_ticks_msec()
	_crew_walkers(fac, kind, str(info.get("ship_id", "")))   # v13.148
	var _t4 := Time.get_ticks_msec()
	_mech_guards(fac, str(info.get("ship_id", "")))   # v13.151
	var _t5 := Time.get_ticks_msec()
	_stealth_setup(root, kind == "visit")
	if OS.get_environment("HL_BTIME") != "": print("BTIME crew %d mechs %d stealth %d" % [_t4 - _t3, _t5 - _t4, Time.get_ticks_msec() - _t5])
	if kind == "visit":
		if bool(Boarding.INFO.get("station", false)) and not bool(info.get("alarm", false)):   # v13.527 (owner: "I got in ... there was a failure"; "building these stations"): the station's services are signs on the deck you dock on
			_station_spots(root)
			_thin_guards(Data.STATION_VISIT_GUARDS)
			message.emit("Welcome aboard %s. Walk up to a sign for the BAR, the shops or the MISSION BOARD. Your ship waits in the %s." % [str(info["name"]), str(Boarding.ROOMS["sbay"]["label"])])
			return
		message.emit("Aboard the %s as a guest. The crew is calm (NEUTRAL). Card doors: talk to the card carriers for the codes, or punch them in at the floor pads." % str(info["name"]))
		return
	var need_txt := "" if int(fl.get("need", 0)) <= 0 else " (behind the %s doors: find the guards carrying the cards)" % ShipInterior.KEY_NAME[int(fl["need"])]
	message.emit("Aboard the %s. Mission: %s%s, then back to the %s. Their guards are on patrol." % [str(info["name"]), FLEET_MISSION_TEXT.get(kind, "look round"), need_txt, str(Boarding.ROOMS["sbay"]["label"])])

## v13.96 (owner: "compose it, do top and bottom floor"): a ship with an upper / lower deck. Every part of the build
## goes into the holder of its deck (only the deck you are on is drawn: three decks of lamps would be too many for a
## phone); every lift gets its shaft walls and a car platform.
var _elev: Array = []
var _deck_nodes := {}
const ELEV_SPEED := 70.0   # u/s: a car runs a deck (80 u) in about a second
var _deck_root: Node3D
func _fleet_decks(root: Node3D) -> void:
	_deck_root = root
	var F: Dictionary = Boarding.INFO["fleet"]
	_deck_nodes = {}
	for dn in Boarding.deck_names():   # (v13.175: a station's five)
		var h := Node3D.new()
		h.name = dn
		root.add_child(h)
		_deck_nodes[dn] = h
	for c in root.get_children():
		if c in _deck_nodes.values() or not (c is Node3D) or str(c.name) in ["Waypoint", "Hostage"]: continue
		var y := (c as Node3D).global_position.y
		if c is MeshInstance3D: y = ((c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()).get_center().y
		elif not (c is Light3D or c is StaticBody3D or c is CSGShape3D): continue
		c.reparent(_deck_nodes[Boarding.deck_of_piece(y)], true)
	_elev = []
	var mat := Boarding.grey(Color(0.5, 0.48, 0.42))
	for e in F.get("elev", []):
		var stops: Array = []   # v13.175: a lift may stop at more than two decks (a station's main lift: five)
		for kk in e["rooms"]:
			if Boarding.ROOMS.has(kk): stops.append([str(kk), float(Boarding.ROOMS[kk]["y"][0])])
		if stops.size() < 2: continue
		stops.sort_custom(func(a, b): return float(a[1]) < float(b[1]))
		var lo: String = stops[0][0]
		var hi: String = stops[-1][0]
		var r: Array = Boarding.ROOMS[lo]["r"]
		var ylo := float(stops[0][1])
		var yhi := float(stops[-1][1])
		var x0 := float(r[0]); var x1 := float(r[1]); var z0 := float(r[2]); var z1 := float(r[3])
		for si in stops.size() - 1:   # the shaft between each deck and the next
			var top := float(stops[si][1]) + float(Boarding.ROOMS[str(stops[si][0])]["h"])
			var nxt := float(stops[si + 1][1])
			if nxt - top < 0.5: continue
			for wb in [[x0 - 2, x0, z0 - 2, z1 + 2], [x1, x1 + 2, z0 - 2, z1 + 2], [x0, x1, z0 - 2, z0], [x0, x1, z1, z1 + 2]]:
				var wm := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(float(wb[1]) - float(wb[0]), nxt - top, float(wb[3]) - float(wb[2]))
				wm.mesh = bm
				wm.material_override = mat
				root.add_child(wm)
				wm.global_position = Vector3((float(wb[0]) + float(wb[1])) * 0.5, (top + nxt) * 0.5, (float(wb[2]) + float(wb[3])) * 0.5)
		var pl := MeshInstance3D.new()   # the car's platform (it starts on the lowest deck)
		var pm := BoxMesh.new()
		pm.size = Vector3(x1 - x0 - 1.0, 2.0, z1 - z0 - 1.0)
		pl.mesh = pm
		pl.material_override = _glow_mat(Color(1.0, 0.75, 0.25))
		pl.name = "Lift car"
		root.add_child(pl)
		pl.global_position = Vector3((x0 + x1) * 0.5, ylo - 1.0, (z0 + z1) * 0.5)
		_elev.append({"lo": lo, "hi": hi, "ylo": ylo, "yhi": yhi, "y": ylo, "target": ylo, "ride": false, "t_on": 0.0, "rode": false, "stops": stops,
			"need": e.get("need", {}), "c": Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5), "half": minf(x1 - x0, z1 - z0) * 0.5, "node": pl, "label": str(e.get("label", "LIFT"))})
	_fleet_show_deck(true)

## v13.227: a station's decks are built one at a time: this one now (on a lift ride to it, or if you are on it)
var _built_decks := {}
var _board_root: Node3D
var _board_tint := Color.WHITE
var decks_built := 0   # (tests)
func _ensure_deck(y: float) -> void:
	if _built_decks.is_empty() or _built_decks.has(y) or not is_instance_valid(_board_root): return
	_built_decks[y] = true
	decks_built += 1
	var r2 := Node3D.new()
	r2.name = "Deck %d" % int(y)
	_board_root.add_child(r2)
	var built: Dictionary = Boarding.build(r2, _board_tint, y)
	_merge_static(r2, built)
	surf_boxes += built["boxes"]
	board_segs += built.get("segs", [])   # v13.397
	var F: Dictionary = Boarding.INFO.get("fleet", {})
	for d in built["doors"]:
		for l in F.get("locks", []):
			if Boarding.is_door(d, l["rooms"]): d["key"] = int(l["key"])
	board_doors += built["doors"]
	var dn := Boarding.deck_name(y)
	if _deck_nodes.has(dn): r2.reparent(_deck_nodes[dn], true)
	_stream_collect()

## v13.233 (owner: "only load as needed neighbouring rooms, like the example of the 5 rooms"; Liberty Hub black and laggy
## on the phone): a station draws only the room you are in and the rooms joined to it by doors, out to Data.STATION_STREAM_R
## from you; everything further is hidden (a phone draws nothing past ~1000 pieces). Each room's pieces are merged per room.
var _stream_nodes: Array = []
var _stream_adj := {}
var _stream_room := ""
var _stream_t := 0.0
var _stream_at := Vector3.INF
var stream_shown := 0
var _stream_life: Array = []
var stream_rooms := 0
func _streams() -> bool:
	return Boarding.STACKED and bool(Boarding.INFO.get("station", false))

func _stream_collect() -> void:
	_stream_nodes = []
	_stream_adj = {}
	_stream_room = ""
	if not _streams() or not is_instance_valid(_board_root): return
	for n in _board_root.find_children("*", "Node3D", true, false):
		if n.has_meta("room") or n.has_meta("rooms"): _stream_nodes.append(n)
	_stream_life = []
	if is_instance_valid(life):   # (the station's props stay in their room; the crew walk: shown by distance)
		for c in life.get_children():
			if not (c is Node3D): continue
			if c is MeshInstance3D:
				var rk := Boarding.room_at((c as Node3D).global_position)
				if rk != "":
					c.set_meta("room", rk)
					_stream_nodes.append(c)
					continue
			_stream_life.append(c)
	for d in Boarding.doors():
		var a := str(d["rooms"][0])
		var b := str(d["rooms"][1])
		if not _stream_adj.has(a): _stream_adj[a] = []
		if not _stream_adj.has(b): _stream_adj[b] = []
		(_stream_adj[a] as Array).append(b)
		(_stream_adj[b] as Array).append(a)
	_stream_update(0.0, true)

static func _box_dist(r: Array, p: Vector3) -> float:
	var dx := maxf(0.0, maxf(float(r[0]) - p.x, p.x - float(r[1])))
	var dz := maxf(0.0, maxf(float(r[2]) - p.z, p.z - float(r[3])))
	return sqrt(dx * dx + dz * dz)

var _stream_near := {}   # v13.539: the rooms drawn right now (the camera never goes into one that isn't)
var _deck_seen := ""   # v13.567: the deck last drawn for the player (see _stream_update)
func _stream_update(dt: float, now := false) -> void:
	if not Imp2Rooms.late_boxes.is_empty():   # v13.543: the room models' solid props
		surf_boxes += Imp2Rooms.late_boxes
		Imp2Rooms.late_boxes = []
	if _stream_nodes.is_empty() or not is_instance_valid(player): return
	_stream_t -= dt
	if not now and _stream_t > 0.0: return
	_stream_t = 0.5
	var p := player.global_position
	var here := Boarding.room_at(p)
	# v13.567 (owner: "once I pass the door it goes dark ... I still hear what's going on"): the deck that is drawn
	# follows the player. Only the lifts switched it, so reaching another deck any other way (a ramp, a drop, a door
	# between levels) left the old deck drawn and the one you stood on hidden: an empty dark screen.
	if here != "" and Boarding.STACKED and not _deck_nodes.is_empty():
		var dnow := Boarding.deck_name(Boarding.deck_y(p))
		if dnow != _deck_seen:
			_deck_seen = dnow
			_fleet_show_deck()
	if here == "": here = _stream_room
	_stream_room = here
	_stream_at = p
	var near := {}
	if here != "":   # (the rooms joined to yours by doors, out to the stream distance)
		# v13.537 (owner: "whatever you see is what renders ... even the panels behind walls"): steps through doors are
		# counted: your room (all its pieces), the doorways and the rooms one door away (Data.STREAM_DOOR_STEPS); a door
		# piece or another piece of the same room costs no step
		var cost := {here: 0}
		var last := {here: ShipMap3D.room_base(here)}   # the room you'd be coming from (a door piece keeps the one before it)
		var front: Array = [here]
		while not front.is_empty():
			var k: String = front.pop_front()
			var ck: int = int(cost[k])
			for j in _stream_adj.get(k, []):
				if not Boarding.ROOMS.has(j): continue
				if _box_dist(Boarding.ROOMS[j]["r"], p) > Data.STATION_STREAM_R: continue
				var Rj: Dictionary = Boarding.ROOMS[j]
				var is_conn := bool(Rj.get("conn", false))
				var free := is_conn or ShipMap3D.room_base(str(j)) == str(last[k])
				var cj := ck + (0 if free else 1)
				if cj <= Data.STREAM_DOOR_STEPS and (not cost.has(j) or int(cost[j]) > cj): last[j] = str(last[k]) if is_conn else ShipMap3D.room_base(str(j))
				if cj > Data.STREAM_DOOR_STEPS or (cost.has(j) and int(cost[j]) <= cj): continue
				cost[j] = cj
				if free: front.push_front(j)
				else: front.push_back(j)
		for k in cost: near[k] = true
		var grp := {}   # (every piece of a room that is in)
		for k in near: grp[ShipMap3D.room_base(str(k))] = true
		for k in Boarding.ROOMS:
			if grp.has(ShipMap3D.room_base(str(k))): near[k] = true
	else:   # (nowhere yet: everything close by)
		for k in Boarding.ROOMS:
			if _box_dist(Boarding.ROOMS[k]["r"], p) < Data.STATION_STREAM_R * 0.5: near[k] = true
	var shown := 0
	for n0 in _stream_nodes:
		if not is_instance_valid(n0): continue
		var n := n0 as Node3D
		var on: bool
		if n.has_meta("rooms"):
			var rr: Array = n.get_meta("rooms")
			on = near.has(str(rr[0])) or near.has(str(rr[1]))
		else: on = near.has(str(n.get_meta("room")))
		if bool(n.get_meta("deck_hid", false)): on = false
		if n.visible != on: n.visible = on
		if on: shown += 1
	for n0 in _stream_life:
		if not is_instance_valid(n0): continue
		var n := n0 as Node3D
		if bool(n.get_meta("deck_hid", false)): continue
		var on: bool = n.global_position.distance_to(p) < Data.STATION_STREAM_R
		if n.visible != on: n.visible = on
		if on: shown += 1
	stream_shown = shown
	stream_rooms = near.size()
	_stream_near = near

func _fleet_show_deck(both := false) -> void:
	var here := Boarding.deck_name(Boarding.deck_y(player.global_position))
	_ensure_deck(Boarding.deck_y(player.global_position))
	for dn in _deck_nodes: (_deck_nodes[dn] as Node3D).visible = both or dn == here
	# v13.188 (owner: Liberty Hub black on the phone: the web build draws nothing past ~1000 pieces): the pieces made after
	# the decks were sorted (doors' pads and posts, the crew and props) are hidden off your deck too
	var cands: Array = []
	if is_instance_valid(_deck_root): cands += _deck_root.get_children()
	if is_instance_valid(life): cands += life.get_children()
	for c in cands:
		if not (c is Node3D) or c in _deck_nodes.values() or str(c.name) in ["Waypoint", "Hostage", "ExitPath"]: continue
		var n3 := c as Node3D
		var on: bool = both or Boarding.deck_of_piece(n3.global_position.y) == here
		if not on and n3.visible:
			n3.visible = false
			n3.set_meta("deck_hid", true)
		elif on and bool(n3.get_meta("deck_hid", false)):
			n3.visible = true
			n3.remove_meta("deck_hid")

## The lift cars: stand in the middle of a car for half a second and it runs to its other deck (the platform comes to
## your deck first if it is away). Returns true while you ride (the deck floor / roof don't hold you then).
func _fleet_elev(dt: float) -> bool:
	var here := Boarding.room_at(player.global_position)
	var riding := false
	for e: Dictionary in _elev:
		var my_y := INF
		for st in e["stops"]: if here == str(st[0]): my_y = float(st[1])
		var in_car: bool = my_y != INF or bool(e["ride"])
		if bool(e["ride"]):
			e["y"] = move_toward(float(e["y"]), float(e["target"]), dt * ELEV_SPEED)
			player.global_position = Vector3(float(e["c"].x), float(e["y"]) + 6.0, float(e["c"].y))
			vel = Vector3.ZERO
			if is_equal_approx(float(e["y"]), float(e["target"])):
				e["ride"] = false
				e["rode"] = true
				lift_rides += 1
				_fleet_show_deck()
			riding = true
		elif in_car:
			var near := Vector2(player.global_position.x, player.global_position.z).distance_to(e["c"]) < float(e["half"]) * 0.6
			if not is_equal_approx(float(e["y"]), my_y):
				e["target"] = my_y   # (called to your deck)
			elif (e["stops"] as Array).size() == 2 and near and not bool(e["rode"]):   # a two-deck lift runs by itself
				e["t_on"] = float(e["t_on"]) + dt
				if float(e["t_on"]) > 0.5:
					var to_y: float = float(e["yhi"]) if is_equal_approx(my_y, float(e["ylo"])) else float(e["ylo"])
					var need := 0   # v13.248: a two-stop lift that needs a card (a facility's LIFT C, a station's command lift) waits for it
					for st in e["stops"]:
						if is_equal_approx(float(st[1]), to_y): need = int((e["need"] as Dictionary).get(str(st[0]), 0))
					if need > 0 and not _fleet_has(need):
						message.emit("%s: the %s needs the %s card" % [str(e["label"]), Boarding.deck_name(to_y).to_lower(), ShipInterior.KEY_NAME[need]])
						e["rode"] = true   # (said once: step off and back on to try again)
					else:
						_lift_start(e, to_y)
			elif not near:
				e["t_on"] = 0.0
				e["rode"] = false
		else:
			e["t_on"] = 0.0
			e["rode"] = false
		if not bool(e["ride"]): e["y"] = move_toward(float(e["y"]), float(e["target"]), dt * ELEV_SPEED)
		if is_instance_valid(e["node"]): (e["node"] as Node3D).global_position.y = float(e["y"]) - 1.0
	return riding

func _lift_start(e: Dictionary, to_y: float) -> void:
	_ensure_deck(to_y)   # v13.227
	e["ride"] = true
	e["target"] = to_y
	_fleet_show_deck(true)
	Sfx.play("lift_moving", -8.0)   # v13.522
	message.emit("%s: to the %s" % [str(e["label"]), Boarding.deck_name(to_y).to_lower()])

## v13.175: a lift with more than two stops: standing in its car (the car at your deck), the next deck up and down
## ({"e", "up": [room, y] or [], "down": ...}; {} = not in such a car). The HUD shows LIFT UP / LIFT DOWN.
func lift_choice() -> Dictionary:
	if not boarding or _elev.is_empty() or not is_instance_valid(player): return {}
	var here := Boarding.room_at(player.global_position)
	for e: Dictionary in _elev:
		if bool(e["ride"]) or (e["stops"] as Array).size() <= 2: continue
		var st: Array = e["stops"]
		for i in st.size():
			if str(st[i][0]) != here or not is_equal_approx(float(e["y"]), float(st[i][1])): continue
			return {"e": e, "up": st[i + 1] if i + 1 < st.size() else [], "down": st[i - 1] if i > 0 else []}
	return {}

## Ride the lift you stand in one deck up (dir 1) or down (-1). A deck may need a card (the station's COMMAND: RED).
func lift_go(dir: int) -> bool:
	var lc := lift_choice()
	if lc.is_empty(): return false
	var to: Array = lc["up"] if dir > 0 else lc["down"]
	if to.is_empty(): return false
	var need := int((lc["e"]["need"] as Dictionary).get(str(to[0]), 0))
	if need > 0 and not _fleet_has(need):
		message.emit("%s: the %s needs the %s card" % [str(lc["e"]["label"]), Boarding.deck_name(float(to[1])).to_lower(), ShipInterior.KEY_NAME[need]])
		return false
	_lift_start(lc["e"], float(to[1]))
	return true

func _fleet_has(k: int) -> bool:
	if not board.has("fleet"): return true
	var cs: Array = board["fleet"]["cards"]
	return k < cs.size() and bool(cs[k])

func _fleet_card(k: int, at: Vector3) -> void:
	if not board.has("fleet"): return
	var cs: Array = board["fleet"]["cards"]
	for i in range(1, k + 1): cs[i] = true   # (a higher card opens the lower doors too)
	Sfx.play("button", -2.0, 1.2)
	_popup(at + Vector3(0, 16, 0), "%s CARD" % ShipInterior.KEY_NAME[k], ShipInterior.KEY_COL[k])
	message.emit("%s CARD TAKEN: the %s doors open for you now." % [ShipInterior.KEY_NAME[k], ShipInterior.KEY_NAME[k].to_lower()])
	hail_face = "evee"
	var nxt := fleet_route()   # v13.185 (owner: "when you complete the task she gives a small reminder of what to do next")
	hail.emit("Evee", evee_card_line(k) + ((" Next: " + _evee_step_line(nxt[0])) if not nxt.is_empty() else ""), false)   # v13.169 (owner: "when you get the keys Evee could say good job")

## Evee when you get a card: "Good job! Now you've got the level 2 access key."
static func evee_card_line(k: int) -> String:
	return "Good job! Now you've got the level %d access key, the %s card. The %s doors open for you." % [k, ShipInterior.KEY_NAME[k].to_lower(), ShipInterior.KEY_NAME[k].to_lower()]

func _fleet_done() -> void:
	var fl: Dictionary = board.get("fleet", {})
	if fl.is_empty() or bool(fl["done"]): return
	fl["done"] = true
	var ek := fleet_exit_key()
	var clock := str(fl["kind"]) == "sabotage"   # v13.170 (owner): only blowing the generator starts a countdown; a rescue or a capture has none
	if ek != "sbay":   # v13.130 (owner's formula): the way you came in is blocked: find the other way out (the clock: sabotage only)
		board["phase"] = "escape"
		board["escape"] = Data.FLEET_ESCAPE if clock else INF
		board["breakout"] = false
		for d in board_doors:
			if (d["rooms"] as Array).has("sbay"): d["sealed"] = true
		for l: OmniLight3D in _board_alarm:
			if is_instance_valid(l): l.light_color = Color(1.0, 0.2, 0.12)
		hit_shake = 1.0
		fl["wp_on"] = false
		if is_instance_valid(fl.get("beacon")): (fl["beacon"] as Node3D).visible = false
		var what: String = {"sabotage": "GENERATOR DOWN!", "capture": "CAPTAIN TAKEN!", "rescue": "HOSTAGE FREED!"}.get(str(fl["kind"]), "DONE!")
		if clock: message.emit("%s The way you came in is BLOCKED. %d:%02d to find another way out!" % [what, int(Data.FLEET_ESCAPE / 60.0), int(Data.FLEET_ESCAPE) % 60])
		else: message.emit("%s The way you came in is BLOCKED: find another way out, then take %s to the station." % [what, "him" if str(fl["kind"]) == "capture" else "her"])
		return
	var ex: Array = Boarding.ROOMS["sbay"]["r"]
	var out := Vector3((float(ex[0]) + float(ex[1])) * 0.5, 0, (float(ex[2]) + float(ex[3])) * 0.5)
	if is_instance_valid(fl.get("beacon")): (fl["beacon"] as Node3D).global_position = out + Vector3(0, 15.0, 0)
	if str(fl["kind"]) == "capture": message.emit("CAPTAIN TAKEN! Get him back to the %s." % str(Boarding.ROOMS["sbay"]["label"]))
	if str(fl["kind"]) == "rescue": message.emit("HOSTAGE FREED! She's with you: back to the %s." % str(Boarding.ROOMS["sbay"]["label"]))

## The room you leave by: the formula's other way out (once the job is done), or the bay you came in by.
func fleet_exit_key() -> String:
	var F: Dictionary = Boarding.INFO.get("fleet", {})
	if F.has("exit") and Boarding.ROOMS.has(str(F["exit"]["room"])): return str(F["exit"]["room"])
	return "sbay"

## v13.380 (owner: "click a room and it should navigate you to that place"): the room you tapped on the ship map becomes
## your waypoint (the gold marker, the map's gold arrow, lifts first). Tapping the same room again clears it.
func fleet_pick(key: String) -> String:
	if not board.has("fleet") or not Boarding.ROOMS.has(key): return ""
	var fl: Dictionary = board["fleet"]
	if str(fl.get("pick", {}).get("key", "")) == key:
		fl.erase("pick")
		fl["wp_on"] = false
		if is_instance_valid(fl.get("beacon")): (fl["beacon"] as Node3D).visible = false
		return "Waypoint cleared."
	var R: Dictionary = Boarding.ROOMS[key]
	var r: Array = R["r"]
	var label := str(R.get("label", key))
	fl["pick"] = {"key": key, "label": label, "at": Vector3((float(r[0]) + float(r[1])) * 0.5, float(R["y"][0]), (float(r[2]) + float(r[3])) * 0.5)}
	fleet_waypoint()
	return "Waypoint: %s." % label.capitalize()

## v13.130 (owner: "if you don't know where you're going, call Evee: she sets a waypoint ... once you complete that one
## you call again and she directs you to the next"): the next step only, until you reach it.
func fleet_waypoint() -> String:
	if not board.has("fleet"): return ""
	var steps := fleet_route()
	if steps.is_empty(): return ""
	var fl: Dictionary = board["fleet"]
	fl["wp_on"] = true
	fl["wp_label"] = str(steps[0]["label"])
	var bc = fl.get("beacon")
	if bc != null and is_instance_valid(bc):
		(bc as Node3D).visible = true
		(bc as Node3D).global_position = (steps[0]["at"] as Vector3) + Vector3(0, 15.0, 0)
	var line: String = {"YELLOW CARD": "A guard's carrying the yellow card. I've marked him.", "ORANGE CARD": "The orange card's behind the yellow doors. Marked.",
		"RED CARD": "Red card's with a guard behind the orange doors. Marked.", "WAY OUT": "That way's your way out. Move!"}.get(str(steps[0]["label"]), "There. That's your target. Marked on your map.")
	return "Evee: \"%s\"" % _evee_step_line(steps[0])

## v13.185 (owner: "a simple guide to where to go ... who is the keyholder ... a small reminder of what to do next"):
## Evee's one line for a route step
func _evee_step_line(st: Dictionary) -> String:
	var lab := str(st["label"])
	if st.has("deck"): return "Take the lift %s to the %s. I've marked it." % ["up" if bool(st.get("up", true)) else "down", str(st["deck"])]
	if lab.ends_with(" CARD"):
		var who := str(st.get("who", "a guard")).get_slice(" · ", 0)
		var dn := Boarding.deck_name(Boarding.deck_y(st["at"] as Vector3)) if Boarding.STACKED else ""
		return "%s has the %s card%s. Marked." % [who, lab.trim_suffix(" CARD").to_lower(), (" on the " + dn) if dn != "" else ""]
	if lab == "WAY OUT": return "Way out's marked. Move!"
	return "%s: marked on your map." % lab.capitalize()

## Out of the ship this frame? The regular decks: past the open side of the starboard bay. A fleet ship (v13.92): back
## in the bay you came aboard by, once you have been out of it and the job is done.
func _out_now() -> bool:
	if not board.has("fleet"): return player.global_position.x > Boarding.EXIT_X
	var here := Boarding.room_at(player.global_position)
	if here != "sbay": board["fleet"]["left_bay"] = true
	var ek := fleet_exit_key()
	if ek != "sbay": return here == ek and _fleet_may_leave()
	return here == "sbay" and bool(board["fleet"].get("left_bay", false)) and _fleet_may_leave()

func _fleet_may_leave() -> bool:
	if not board.has("fleet"): return true
	return bool(board["fleet"]["done"]) or str(board["fleet"]["kind"]) in ["", "visit"]

func _fleet_tick(dt: float) -> void:
	board["card_msg"] = float(board.get("card_msg", 0.0)) - dt
	_stealth_tick(dt)   # v13.144
	var fl: Dictionary = board["fleet"]
	var pk: Dictionary = fl.get("pick", {})   # v13.380: there: the picked room's waypoint goes
	if not pk.is_empty() and Boarding.room_at(player.global_position) == str(pk["key"]):
		fl.erase("pick")
		message.emit("Arrived: %s." % str(pk["label"]).capitalize())
	if bool(fl.get("wp_on", false)):   # v13.130: Evee's waypoint goes when you have got there (call her for the next)
		var st := fleet_route()
		if st.is_empty() or str(st[0]["label"]) != str(fl.get("wp_label", "")):
			# v13.185 (owner): once she's guiding, she leads you on to the next point (the lift, the floor, the keyholder)
			if st.is_empty():
				fl["wp_on"] = false
				if is_instance_valid(fl.get("beacon")): (fl["beacon"] as Node3D).visible = false
			else: message.emit(fleet_waypoint())
	var cf: Dictionary = fl.get("cutter_find", {})
	if not cf.is_empty() and is_instance_valid(cf["node"]):
		var cp: Vector3 = (cf["node"] as Node3D).global_position
		(cf["node"] as Node3D).rotation.y += dt * 1.5
		if Vector2(player.global_position.x - cp.x, player.global_position.z - cp.z).length() < 30.0:
			GS.cutter_level = maxi(GS.cutter_level, int(cf["level"]))
			GS.has_cutter = true
			(cf["node"] as Node3D).queue_free()
			fl.erase("cutter_find")
			Sfx.play("button", -2.0, 0.7)
			GS.save_game()
			message.emit("CUTTER LV %d FOUND! Aim at a door up to %s and use CUTTER twice across it to cut it open (yours for good)." % [GS.cutter_level, ShipInterior.KEY_NAME[GS.cutter_level]])
	var here_k := Boarding.room_at(player.global_position)   # v13.129: the places you've been (the 3D map's fog of war)
	if here_k != "":
		if not fl.has("seen"): fl["seen"] = {}
		fl["seen"][here_k] = true
		fl["seen"][ShipMap3D.room_base(here_k)] = true   # v13.536: stepping into any piece of a room maps the whole room
	_map_room_tick(fl, here_k)
	var bc = fl.get("beacon")
	if bc != null and is_instance_valid(bc): (bc as Node3D).scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.006))

## v13.536 (owner: "fog of war ... or you can get the map data like Metroid"): each deck has a MAP ROOM (a green
## holo marker in the room); walk in and that deck's whole map downloads. Until then the map shows only where you've been.
func _map_room_tick(fl: Dictionary, here_k: String) -> void:
	if not Data.SHIP_MAP_FOG: return
	if not fl.has("map_rooms"):
		fl["map_rooms"] = Boarding.map_rooms()
		fl["mapped"] = {}
		for dn in fl["map_rooms"]:
			var R: Dictionary = Boarding.ROOMS[fl["map_rooms"][dn]]
			var r: Array = R["r"]
			var at := Vector3((float(r[0]) + float(r[1])) * 0.5, minf(float(R["y"][0]), float(R["y"][1])), (float(r[2]) + float(r[3])) * 0.5)
			var mk := Node3D.new()
			mk.name = "MapRoom"
			var lb := Label3D.new()
			lb.text = "MAP DATA"
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lb.font_size = 72
			lb.outline_size = 14
			lb.pixel_size = 0.06
			lb.modulate = Data.SHIP_MAP_ROOM_COL
			lb.position = Vector3(0, 26, 0)
			mk.add_child(lb)
			var li := OmniLight3D.new()
			li.light_color = Data.SHIP_MAP_ROOM_COL
			li.light_energy = 3.0
			li.omni_range = 40.0
			li.position = Vector3(0, 12, 0)
			mk.add_child(li)
			if is_instance_valid(_board_root): _board_root.add_child(mk)
			else: add_child(mk)
			mk.global_position = at
	if here_k == "": return
	var dn := Boarding.deck_name(Boarding.deck_y(player.global_position))
	var mr := str((fl["map_rooms"] as Dictionary).get(dn, ""))
	if mr == "" or (fl["mapped"] as Dictionary).has(dn): return
	if ShipMap3D.room_base(here_k) == ShipMap3D.room_base(mr):
		fl["mapped"][dn] = true
		Sfx.play("button", -2.0, 0.6)
		message.emit("MAP DATA DOWNLOADED: %s. The whole deck is on your map now." % dn)

## v13.129 (owner: "plot the movement: get to A, then B, then C, then D ... to the objective"): the steps of this job,
## in order: each card you still need (the guard who carries it), then the job's target, then the way out.
func fleet_route() -> Array:
	if not board.has("fleet"): return []
	var fl: Dictionary = board["fleet"]
	var out: Array = []
	if not bool(fl["done"]):
		for k in range(1, int(fl.get("need", 0)) + 1):
			if _fleet_has(k): continue
			for e in enemies:
				if int(e.get("card", 0)) == k and is_instance_valid(e.get("node")):
					out.append({"at": (e["node"] as Node3D).global_position, "label": "%s CARD" % ShipInterior.KEY_NAME[k], "col": ShipInterior.KEY_COL[k],
						"who": str((e["node"] as Node3D).name)})
					break
		if fl.has("target_at"):
			out.append({"at": fl["target_at"], "label": str(FLEET_MISSION_TEXT.get(str(fl["kind"]), "TARGET")).to_upper(), "col": Color(1.0, 0.82, 0.25)})
	var pk: Dictionary = fl.get("pick", {})   # v13.380: a room you tapped on the map goes first
	if not pk.is_empty(): out.push_front({"at": pk["at"], "label": str(pk["label"]), "col": Color(1.0, 0.82, 0.25), "pick": true})
	var sb: Array = Boarding.ROOMS[fleet_exit_key()]["r"]
	out.append({"at": Vector3((float(sb[0]) + float(sb[1])) * 0.5, float(Boarding.ROOMS[fleet_exit_key()]["y"][0]), (float(sb[2]) + float(sb[3])) * 0.5), "label": "WAY OUT", "col": Color(0.4, 1.0, 0.5)})
	# v13.185 (owner: "she directs you to the floor, and when you go up she directs you to the next point"): the next step
	# on another deck: first the lift on this deck
	if Boarding.STACKED and not out.is_empty() and is_instance_valid(player):
		var my_y := Boarding.deck_y(player.global_position)
		var to_y := Boarding.deck_y(out[0]["at"] as Vector3)
		if absf(to_y - my_y) > 40.0:
			for e: Dictionary in _elev:
				var here_st: Array = []
				var goes := false
				for st in e["stops"]:
					if absf(float(st[1]) - my_y) < 40.0: here_st = st
					if absf(float(st[1]) - to_y) < 40.0: goes = true
				if here_st.is_empty() or not goes: continue
				var lr: Array = Boarding.ROOMS[str(here_st[0])]["r"]
				out.push_front({"at": Vector3((float(lr[0]) + float(lr[1])) * 0.5, float(here_st[1]), (float(lr[2]) + float(lr[3])) * 0.5),
					"label": "LIFT TO %s" % Boarding.deck_name(to_y), "col": Color(1.0, 0.85, 0.2), "deck": Boarding.deck_name(to_y), "up": to_y > my_y})
				break
	return out

## A room that needs exactly `level` cards to reach (not the entry, the way out, the job's room or a lift; not one already
## used), its middle; INF if none. The far half from the entry is preferred (so you go looking).
func _fleet_room_pick(rr: RandomNumberGenerator, level: int, used: Array, card := false) -> Vector3:
	var F: Dictionary = Boarding.INFO["fleet"]
	var lv: Dictionary = F.get("levels", {})
	var avoid := ["sbay", fleet_exit_key()]
	for t in (F.get("targets", {}) as Dictionary).values(): avoid.append(str(t["room"]))
	var cand: Array = []
	for k in lv:
		if int(lv[k]) != level or avoid.has(k) or used.has(k) or not Boarding.ROOMS.has(k) or Boarding.ROOMS[k].has("lift"): continue
		cand.append(k)
	if cand.is_empty(): return Vector3.INF
	if Boarding.STACKED and card:   # v13.183 (owner: "the key's on a different floor: go up, get it, come back down"): each card on a deck no
		# earlier card is on, off the main deck where it can be
		var used_y: Array = board.get("fleet_card_ys", [])
		var fresh := cand.filter(func(k): return used_y.all(func(y): return absf(float(Boarding.ROOMS[k]["y"][0]) - float(y)) > 40.0))
		if not fresh.is_empty(): cand = fresh
		var off := cand.filter(func(k): return absf(float(Boarding.ROOMS[k]["y"][0])) > 40.0)
		if not off.is_empty(): cand = off
	var sb: Array = Boarding.ROOMS["sbay"]["r"]
	var s0 := Vector2((float(sb[0]) + float(sb[1])) * 0.5, (float(sb[2]) + float(sb[3])) * 0.5)
	var cen := func(k: String) -> Vector2:
		var r: Array = Boarding.ROOMS[k]["r"]
		return Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	cand.sort_custom(func(a, b): return (cen.call(a) as Vector2).distance_to(s0) > (cen.call(b) as Vector2).distance_to(s0))
	var k: String = cand[rr.randi_range(0, maxi(0, (cand.size() + 1) / 2 - 1))]
	used.append(k)
	if card:
		if not board.has("fleet_card_ys"): board["fleet_card_ys"] = []
		board["fleet_card_ys"].append(float(Boarding.ROOMS[k]["y"][0]))
	var c: Vector2 = cen.call(k)
	return Vector3(c.x, Boarding.floor_of(k, c.x, c.y), c.y)

## v13.133 (owner: "the cutter: a special item you find in the game and use throughout; it cuts level one doors, unless
## you get a level two cutter, or even a level three"): the next cutter, somewhere you need the cards below it to reach.
func _fleet_cutter_find(root: Node3D, rr: RandomNumberGenerator, used: Array) -> void:
	var nxt := GS.cutter_level + 1
	var at := _fleet_room_pick(rr, nxt - 1, used)
	if at == Vector3.INF: at = _fleet_room_pick(rr, 0, used)
	if at == Vector3.INF: return
	var n := Node3D.new()
	n.name = "CutterFind"
	root.add_child(n)
	n.global_position = at
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(10, 3, 3)
	mi.mesh = bm
	mi.material_override = _glow_mat(Color(1.0, 0.6, 0.2))
	mi.position = Vector3(0, 6, 0)
	n.add_child(mi)
	var lb := Label3D.new()
	lb.text = "CUTTER  LV %d" % nxt
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.font_size = 64
	lb.pixel_size = 0.05
	lb.outline_size = 12
	lb.modulate = Color(1.0, 0.75, 0.35)
	lb.position = Vector3(0, 13, 0)
	n.add_child(lb)
	board["fleet"]["cutter_find"] = {"node": n, "level": nxt}

func _fleet_line(where: String) -> String:
	var fl: Dictionary = board["fleet"]
	var cards := ""
	for k in range(1, (fl["cards"] as Array).size()):
		if _fleet_has(k): cards += "  ·  %s card" % ShipInterior.KEY_NAME[k]
	var kind := str(fl["kind"])
	var alert := "ALERT  ·  " if bool(board.get("alerted", false)) else ""
	if str(board.get("phase", "")) == "escape" and not bool(board.get("breakout", true)):
		if float(board["escape"]) > 1.0e6: return "GET OUT  ·  %s  ·  %s" % [where, "the way in is blocked: find another way out" if fleet_exit_key() != "sbay" else "back to the %s" % str(Boarding.ROOMS["sbay"]["label"])]   # v13.170: no clock (rescue / capture)
		if fleet_exit_key() != "sbay": return "ESCAPE: %d s  ·  %s  ·  the way in is blocked: find another way out" % [int(ceil(maxf(0.0, float(board["escape"])))), where]
		return "ESCAPE: %d s  ·  %s  ·  back to the %s" % [int(ceil(maxf(0.0, float(board["escape"])))), where, str(Boarding.ROOMS["sbay"]["label"])]
	if kind == "visit" and stealth == "alert" and bool(Boarding.INFO.get("station", false)): return "%s  ·  %s  ·  WANTED: get to your ship at the %s%s" % [stealth.to_upper(), where, str(Boarding.ROOMS["sbay"]["label"]), cards]   # v13.237: the station alarm
	if kind == "visit": return "%s  ·  %s  ·  a guest aboard: look round; the %s to leave%s" % [stealth.to_upper(), where, str(Boarding.ROOMS["sbay"]["label"]), cards]   # v13.144
	if bool(fl["done"]) or kind == "": return "%s%s  ·  back to the %s to leave%s" % [alert, where, str(Boarding.ROOMS["sbay"]["label"]), cards]
	var need := int(fl.get("need", 0))
	var ntxt := "" if need <= 0 or _fleet_has(need) else "  ·  needs the %s card" % ShipInterior.KEY_NAME[need]
	return "%s%s  ·  %s%s%s" % [alert, where, FLEET_MISSION_TEXT.get(kind, kind).to_upper(), ntxt, cards]

const GUARD_GLB := "res://assets/crowd3d/future_soldier.glb"
const GUARD_GLB_ORION := "res://assets/crowd3d_orion/HL_Orion_02_WhiteDragonSoldier_Rigged.glb"
## v12.46 (owner: "why am I fighting mechs, I'm a pilot ... they should be guards, the station faction's guards"): a
## ground mech made a soldier: the faction's GLB soldier at the pilot's size (its own Walk / Idle clips), a soldier's
## health, no chest cannon. (If the soldier pack isn't in, it stays a mech.)
func _soldierify(e: Dictionary, fac: String) -> void:
	var path := GUARD_GLB_ORION if fac.to_lower().begins_with("orion") and ResourceLoader.exists(GUARD_GLB_ORION) else GUARD_GLB
	if not ResourceLoader.exists(path): return
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var bb := PilotRig._aabb(inst)
	var k := guard_h() / maxf(0.01, bb.size.y)
	inst.scale = Vector3.ONE * k
	inst.position = Vector3(-bb.get_center().x * k, -bb.position.y * k - Data.WALKER_STAND, -bb.get_center().z * k)
	inst.rotation.y = PI / 2 if bb.size.z > bb.size.x * 1.3 else PI   # (the models face +Z: turned to look down -Z)
	var holder := Node3D.new()
	holder.name = "Soldier"
	(e["node"] as Node3D).add_child(holder)
	holder.add_child(inst)
	(e["model"] as Node3D).visible = false
	if Data.SOLDIER_DROP_MECH:   # v13.345 (owner: a tower went white on his phone): the hidden mech under each soldier (three
		# skinned parts, 128k vertices, its own skinning buffers) goes: 47 of them filled the phone's graphics memory
		var old: Node3D = e["model"]
		e["model"] = holder
		old.queue_free()
	e["soldier"] = true
	e["mech"] = false
	e["vis"] = {"l": [], "r": []}
	e["stand_k"] = 1.0
	e["hp"] = Data.GUARD_HP
	e["max"] = Data.GUARD_HP
	e["sh"] = 0.0
	e["sh_max"] = 0.0
	e["l"] = Data.GUARD_HP * Data.SECTION_SHARE
	e["r"] = Data.GUARD_HP * Data.SECTION_SHARE
	e["side_max"] = Data.GUARD_HP * Data.SECTION_SHARE
	e["anim"] = null
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		e["anim"] = ap
		for a in (ap as AnimationPlayer).get_animation_list(): (ap as AnimationPlayer).get_animation(a).loop_mode = Animation.LOOP_LINEAR
		break
	_soldier_clip(e, "Idle")
	(e["node"] as Node3D).name = "%s Guard %d" % [fac, _enemy_serial]

## v13.148 (owner): one of a faction's named crew as a STANDEE: his picture cut out on a board on a stand, a pilot's
## height, turning to face you. Guard rules as any soldier; TALK / his radio calls show his face.
## v13.150 (owner: "3 keyholders per ship, the captain of the ship for each one"): this ship's own crew from the
## faction's pool: [yellow card, orange card, red card, captain], the same every time you board that ship, different
## ship to ship (the capital's captain is the High Lord). {} where the faction has no crew art.
static func ship_crew(fac: String, ship_id: String) -> Array:
	var pool: Array = (Data.FACTION_CREW.get(fac, []) as Array).filter(func(c): return ResourceLoader.exists("res://assets/crew_standees/%s_%s.png" % [fac.to_lower(), str(c["id"])]))
	var cap_c: Array = pool.filter(func(c): return bool(c.get("capital", false)))
	var rest: Array = pool.filter(func(c): return not bool(c.get("capital", false)))
	if rest.size() < 4: return []
	var cls := FleetCatalog.CLASSES.find(str(FleetCatalog.get_entry(ship_id).get("class", "")))
	var i0 := maxi(0, cls) * 3   # (each class shifts the pool by 3: every ship a different set)
	var out: Array = []
	for k in 4: out.append(rest[(i0 + k) % rest.size()])
	if ship_id.ends_with("_capital") and not cap_c.is_empty(): out[3] = cap_c[0]
	return out
static func crew_of(fac: String, card: int, ship_id := "") -> Dictionary:
	var sc := ship_crew(fac, ship_id)
	if sc.is_empty(): return {}
	return sc[3] if card < 0 else (sc[card - 1] if card >= 1 and card <= 3 else {})

func _standify(e: Dictionary, fac: String, crew: Dictionary) -> void:
	_soldierify(e, fac)
	var n: Node3D = e["node"]
	if not Data.STANDEES:   # v13.540: a real 3D soldier who walks on real clips; his face still shows when he talks / calls
		e["crew"] = crew
		n.name = str(crew["name"])
		return
	var old := n.get_node_or_null("Soldier")
	if old != null: old.queue_free()
	var tex: Texture2D = load("res://assets/crew_standees/%s_%s.png" % [fac.to_lower(), str(crew["id"])])
	var holder := Node3D.new()
	holder.name = "Soldier"
	n.add_child(holder)
	var h := guard_h()
	var sp := Sprite3D.new()
	sp.name = "Standee"
	sp.texture = tex
	sp.pixel_size = h / float(tex.get_height())
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.double_sided = true
	sp.position = Vector3(0, h * 0.5 - Data.WALKER_STAND + h * 0.02, 0)
	holder.add_child(sp)
	var base := MeshInstance3D.new()   # the stand
	var cm := CylinderMesh.new()
	cm.top_radius = h * 0.16
	cm.bottom_radius = h * 0.19
	cm.height = h * 0.03
	base.mesh = cm
	base.material_override = ShipFactory.mat(Data.STANDEE_BASE, false)
	base.position = Vector3(0, -Data.WALKER_STAND + h * 0.015, 0)
	holder.add_child(base)
	e["anim"] = null
	e["crew"] = crew
	n.name = str(crew["name"])

func _soldier_clip(e: Dictionary, clip: String) -> void:
	var ap: AnimationPlayer = e.get("anim")
	if ap == null or not is_instance_valid(ap): return
	for a in ap.get_animation_list():
		if str(a).to_lower().ends_with(clip.to_lower()):
			if ap.current_animation != a: ap.play(a, 0.2)
			return

## v12.46: a guard saw you: "FREEZE! You're under arrest!" The alert is on: the hangar door locks until you get to
## the console in the security office; every guard that then catches sight of you (in your room) joins in.
func _arrest(e: Dictionary) -> void:
	if str(board.get("phase", "")) != "sneak": return
	board["phase"] = "escape"
	board["escape"] = INF
	board["alerted"] = true
	board["arrested_by"] = "%s at %s, you at %s (%s)" % [str((e["node"] as Node3D).name), str((e["node"] as Node3D).global_position.round()), str(player.global_position.round()), str(board.get("room", ""))]
	e["alerted"] = true
	for d in board_doors:
		if Boarding.is_door(d, Boarding.ESCAPE_DOOR) and board.has("console"): d["locked"] = true
	for l: OmniLight3D in _board_alarm:
		if is_instance_valid(l): l.light_color = Color(1.0, 0.25, 0.15)
	Sfx.play("alarm", -4.0)
	hail.emit(str((e["node"] as Node3D).name), "FREEZE! You're under arrest!", true)
	if board.has("fleet"):
		message.emit("ALERT! They know you're aboard: every guard is after you.")
		return
	message.emit("ALERT! LOCKDOWN: the hangar is sealed. Get to the console in the SECURITY OFFICE to open it, then to your ship!" if board.has("console") else "ALERT! Get to your ship!")

## v11.71 (owner): their BOSS MECH guards the reactor.
func _board_boss(fac: String) -> void:
	var b: Array = spawn_ground_mechs(Boarding.BOSS_AT, fac, 1, -42, 1)
	if b.is_empty(): return
	var bs: Dictionary = b[0]
	bs["aggro"] = true
	bs["provoked"] = true
	bs["boss_mech"] = true
	(bs["node"] as Node3D).global_position = Vector3(Boarding.BOSS_AT.x, Boarding.BOSS_AT.y + Data.WALKER_STAND * Data.MECH_BOSS_SCALE, Boarding.BOSS_AT.z)
	(bs["node"] as Node3D).name = "%s Reactor Guardian" % fac
	board["boss"] = bs

## v11.71 (owner): the BRIDGE: a mech holds it. On a bounty job it IS your bounty (it drops the pilot: tractor him in
## and take him back for the bounty, as usual); otherwise it holds a HOSTAGE (walk over to free them: paid on the way out).
func _board_bridge(fac: String, kids: Array) -> void:
	var b: Array = spawn_ground_mechs(Boarding.BRIDGE_MECH_AT, fac, 1, -42, 1)
	if b.is_empty(): return
	var bm: Dictionary = b[0]
	bm["aggro"] = true
	bm["provoked"] = true
	bm["boss_mech"] = true
	(bm["node"] as Node3D).global_position = Vector3(Boarding.BRIDGE_MECH_AT.x, Boarding.BRIDGE_MECH_AT.y + Data.WALKER_STAND * Data.MECH_BOSS_SCALE, Boarding.BRIDGE_MECH_AT.z)
	var m: Dictionary = GS.mission
	if str(m.get("kind", "")) == "bounty" and not GS.cargo.any(func(c): return str(c.get("id", "")) == str(m.get("id", ""))):
		var p: Dictionary = Data.roster_pilot(str(m["id"]))
		if not p.is_empty():
			assign_roster(bm, p)
			bm["bounty"] = str(m["id"])
			(bm["node"] as Node3D).name = "%s (bounty)" % str(p.get("name", "Bounty"))
			message.emit("The BRIDGE: %s is here, in a mech. Take it down and bring the pilot in!" % str(p.get("name", "your bounty")))
	if not bm.has("bounty"): (bm["node"] as Node3D).name = "%s Bridge Guard" % fac
	kids.append(bm)
	board["bridge"] = bm

func _bridge_tick() -> void:
	var bm: Dictionary = board.get("bridge", {})
	if bm.is_empty(): return
	if not bool(board["bridge_drop"]) and not (enemies.has(bm) and is_instance_valid(bm["node"])):
		board["bridge_drop"] = true
		if not bm.has("bounty"):   # (a bounty pilot drops by itself, as from any bounty ship)
			var pod := Node3D.new()
			pod.name = "Hostage"
			pod.add_child(_part_mark("bounty", 14.0))
			add_child(pod)
			var at := Boarding.BRIDGE_MECH_AT
			pod.global_position = Vector3(at.x, at.y + 5.0, at.z)
			board["hostage"] = pod
			message.emit("The bridge guard is down. Walk over and free the HOSTAGE.")
	var pod = board.get("hostage")
	if pod is Node3D and is_instance_valid(pod) and Vector2(pod.global_position.x - player.global_position.x, pod.global_position.z - player.global_position.z).length() < Data.BOARD_GRAB * 1.6:
		pod.queue_free()
		board["hostage"] = null
		board["hostage_pay"] = true
		message.emit("Hostage freed! (+%d cr when you get out)" % Data.BOARD_BOUNTY_PAY)

## How many of a room's guard mechs are still standing.
func room_guards_left(room: String) -> int:
	return (board["guards"].get(room, []) as Array).filter(func(k): return enemies.has(k) and is_instance_valid(k["node"])).size()

## v11.70: the sliding doors. A door opens as you walk up to it, unless it is locked (the way out, until the core blows)
## or sealed (the way you came, after); shut, it is a solid wall. Its stripe is green when it will open, red when not.
var board_doors: Array = []
## v13.73 (owner: "the cutter doesn't work. It should be a tool that lets you draw a line and it cuts through that object:
## two points, and it cuts through it, if the object is cuttable ... big objects in the way, not doors ... cut and pulled
## away to give you passage. An obstacle remover for checkpoints: if you have it, it can give a short cut."):
## the breakout's short cuts are blocked by WRECKAGE (orange, hazard-striped) in the doorway. CUTTER marks a point where
## the crosshair hits it; aim across it and CUTTER again: a line across most of it cuts it in two and the halves fall
## away, opening the way. A short line, or points on two different things, does nothing. Doors and walls can't be cut.
var wrecks: Array = []           # {node, box (world AABB), cut, door}
var _wrecked_tunnels := {}
var cut_a := Vector3.INF         # the first point of the cut (INF = none yet)
var _cut_wreck: Dictionary = {}
var _cut_beam: MeshInstance3D
func _make_wreck(root: Node3D, d: Dictionary) -> void:
	var w: float = float(d["hi"]) - float(d["lo"])
	var h: float = float(d["h"]) - 2.0
	var mid: float = (float(d["lo"]) + float(d["hi"])) * 0.5
	var base: float = d["base"]
	var th := 12.0
	var size := Vector3(th, h, w) if d["axis"] == "x" else Vector3(w, h, th)
	var c := Vector3(float(d["at"]), base + h * 0.5, mid) if d["axis"] == "x" else Vector3(mid, base + h * 0.5, float(d["at"]))
	var n := Node3D.new()
	n.name = "Wreckage"
	n.position = c
	root.add_child(n)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.32, 0.14)
	mat.roughness = 0.85
	mat.metallic = 0.4
	mi.material_override = mat
	n.add_child(mi)
	for k in 3:   # hazard stripes: cut here
		var st := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(th + 0.4, 1.6, w * 0.9) if d["axis"] == "x" else Vector3(w * 0.9, 1.6, th + 0.4)
		st.mesh = sb
		st.position = Vector3(0, h * (0.25 * float(k + 1) - 0.5), 0)
		st.material_override = ShipFactory.mat(Color(1.0, 0.75, 0.1), true)
		n.add_child(st)
	var lb := Label3D.new()
	lb.text = "WRECKAGE · CUTTABLE"
	lb.font_size = 64
	lb.pixel_size = 0.05
	lb.outline_size = 12
	lb.modulate = Color(1.0, 0.8, 0.3)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.position = Vector3(0, h * 0.5 + 3.0, 0)
	n.add_child(lb)
	var wk := {"node": n, "box": AABB(c - size * 0.5, size), "cut": false, "door": d, "axis": d["axis"], "size": size}
	d["wreck"] = wk
	d["locked"] = false
	d["sealed"] = false
	wrecks.append(wk)
## What the crosshair points at: {pos, wreck} (wreck empty when it is not on a wreck; pos INF when nothing in reach)
func cutter_aim() -> Dictionary:
	if not is_instance_valid(cam): return {"pos": Vector3.INF, "wreck": {}}
	var o := cam.global_position
	var dir := -cam.global_basis.z
	var best := INF
	var out := {"pos": Vector3.INF, "wreck": {}}
	for wk in wrecks:
		if bool(wk["cut"]): continue
		var hp = (wk["box"] as AABB).intersects_ray(o, dir)
		if hp != null and o.distance_to(hp) < best and o.distance_to(hp) < Data.CUTTER_RANGE:
			best = o.distance_to(hp)
			out = {"pos": hp, "wreck": wk}
	if board.has("fleet"):   # v13.133: a shut card door (its slab) can be cut too
		for d in board_doors:
			if int(d.get("key", 0)) <= 0 or float(d.get("open", 0.0)) > 0.5 or not d.has("box"): continue
			var dh: Node3D = d["box"][0]
			var db: AABB = (dh.global_transform if is_instance_valid(dh) and dh.is_inside_tree() else Transform3D.IDENTITY) * (d["box"][1] as AABB)
			var hp2 = db.intersects_ray(o, dir)
			if hp2 != null and o.distance_to(hp2) < best and o.distance_to(hp2) < Data.CUTTER_RANGE:
				best = o.distance_to(hp2)
				out = {"pos": hp2, "wreck": {"door_cut": d, "size": db.size, "axis": d["axis"]}}
	return out
## CUTTER: the first press marks a point on the wreckage, the second one cuts along the line to where you aim now.
func cutter_press() -> String:
	if not GS.has_cutter: return "none"
	var a := cutter_aim()
	if (a["wreck"] as Dictionary).is_empty():
		cut_a = Vector3.INF
		_cut_wreck = {}
		return "miss"
	if cut_a == Vector3.INF or _cut_wreck != a["wreck"]:
		cut_a = a["pos"]
		_cut_wreck = a["wreck"]
		Sfx.play("cutter", -6.0)   # v13.522
		return "first"
	var wk: Dictionary = _cut_wreck
	var line: Vector3 = (a["pos"] as Vector3) - cut_a
	var sz: Vector3 = wk["size"]
	var span := minf(sz.y, sz.z if wk["axis"] == "x" else sz.x)   # (across its short side is enough)
	cut_a = Vector3.INF
	_cut_wreck = {}
	if line.length() < span * Data.CUTTER_SPAN:
		Sfx.play("shield_block", -6.0)
		return "short"
	if wk.has("door_cut"):   # v13.133: a card door: only as high as your cutter's level
		var d: Dictionary = wk["door_cut"]
		var need := int(d.get("key", 0))
		if need > GS.cutter_level:
			Sfx.play("ui_error", -4.0)   # v13.522
			message.emit("%s door: your cutter is %s. Find a level %d cutter." % [ShipInterior.KEY_NAME[need], ("level %d" % GS.cutter_level) if GS.cutter_level > 0 else "only good for wreckage", need])
			return "short"
		d["key"] = 0
		for i in 14: _spark((a["pos"] - line).lerp(a["pos"], float(i) / 13.0), Color(1.0, 0.6, 0.2), 6.0, 0.5)
		Sfx.play("cutter", -2.0)   # v13.522
		Sfx.play("door_blast", -6.0)
		hit_shake = maxf(hit_shake, 0.5)
		message.emit("CUT THROUGH the %s door: it's open now." % ShipInterior.KEY_NAME[need])
		return "cut"
	Sfx.play("cutter", -4.0)   # v13.522
	_cut_through(wk, a["pos"] - line, a["pos"])
	return "cut"
func _cut_through(wk: Dictionary, a: Vector3, b: Vector3) -> void:
	wk["cut"] = true
	var n: Node3D = wk["node"]
	var sz: Vector3 = wk["size"]
	var line := b - a
	var vertical := absf(line.y) >= Vector2(line.x, line.z).length()   # a top-to-bottom cut splits it left / right
	for c in n.get_children(): c.queue_free()
	for sgn in [-1.0, 1.0]:
		var half := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var hs := sz
		var off := Vector3.ZERO
		if vertical:
			if wk["axis"] == "x":
				hs.z *= 0.5
				off.z = sgn * sz.z * 0.25
			else:
				hs.x *= 0.5
				off.x = sgn * sz.x * 0.25
		else:
			hs.y *= 0.5
			off.y = sgn * sz.y * 0.25
		bm.size = hs
		half.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.32, 0.14)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.45, 0.1)
		mat.emission_energy_multiplier = 0.6   # the cut edge still glowing
		half.material_override = mat
		half.position = off
		n.add_child(half)
		var tw := create_tween()
		var fall: Vector3 = off * 1.8 + Vector3(0, -sz.y * (0.6 if vertical else (1.1 if sgn > 0.0 else 0.2)), 0)
		tw.tween_property(half, "position", fall, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(half, "rotation", Vector3(sgn * 0.6, 0, sgn * (1.2 if vertical else 0.3)), 1.1)
		tw.tween_property(half, "scale", Vector3.ONE * 0.01, 0.6).set_delay(2.0)
	for i in 14:
		_spark(a.lerp(b, float(i) / 13.0), Color(1.0, 0.6, 0.2), 6.0, 0.5)
	Sfx.play("saber_hit", -2.0, 0.8)
	hit_shake = maxf(hit_shake, 0.5)
	message.emit("CUT THROUGH: the wreckage falls away. A short cut is open.")
## the cutter's beam: from the first point to where you aim (while a cut is started)
func _update_cutter(_dt: float) -> void:
	if cut_a == Vector3.INF:
		if _cut_beam != null and is_instance_valid(_cut_beam): _cut_beam.visible = false
		return
	if _cut_beam == null or not is_instance_valid(_cut_beam):
		_cut_beam = MeshInstance3D.new()
		_cut_beam.mesh = ImmediateMesh.new()
		_cut_beam.material_override = ShipFactory.mat(Color(1.0, 0.55, 0.15), true)
		add_child(_cut_beam)
	_cut_beam.visible = true
	var a := cutter_aim()
	var b: Vector3 = a["pos"] if a["pos"] != Vector3.INF else cut_a
	var im := _cut_beam.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var tc: Vector3 = (cam.global_position - cut_a).normalized() if is_instance_valid(cam) else Vector3.UP
	var p0 := cut_a + tc * 0.8   # (just off the surface, toward you: no flicker)
	var p1 := b + tc * 0.8
	var side := (p1 - p0).cross(tc).normalized() * 0.7 if (p1 - p0).length() > 0.1 else Vector3.RIGHT * 0.7
	for v in [p0 - side, p1 - side, p1 + side, p0 - side, p1 + side, p0 + side]: im.surface_add_vertex(v)
	_spark(p1, Color(1.0, 0.6, 0.2), 3.0, 0.15)
	im.surface_end()
var _board_alarm: Array = []
var _board_path: Node3D = null
## v13.416 (owner: "add a key card door scene for the pilot's room ... a camera view of your character moving into the
## door ... using a key card to get in"): on foot at a card door (and the first pilot door of a boarding) the camera
## cuts to the side, the pilot reaches out to the reader (the real "interact" clip), the door opens, you go on.
var card_scene := {}
var card_scenes := 0
func _card_scene_step(dt: float) -> void:
	if card_scene.is_empty(): return
	var d: Dictionary = card_scene["d"]
	card_scene["t"] = float(card_scene["t"]) + dt
	var t := float(card_scene["t"])
	var dur := float(card_scene["dur"])
	var to: Vector3 = (d["center"] as Vector3) - player.global_position
	to.y = 0.0
	if to.length() > 0.5: _face(to.normalized())
	vel = Vector3.ZERO
	if pilot_rig != null and is_instance_valid(pilot_rig.body): pilot_rig.act("interact", t / dur)
	if t >= dur * 0.5 and not bool(card_scene.get("said", false)):
		card_scene["said"] = true
		var need := int(card_scene["need"])
		message.emit("%s CARD ACCEPTED" % ShipInterior.KEY_NAME[need] if need > 0 else "ACCESS GRANTED")
		Sfx.play("button", -3.0, 1.6)
	if t >= dur:
		card_scene = {}
		controls = true

func _door_is_pilot(d: Dictionary) -> bool:
	for rk in d.get("rooms", []):
		if bool((Boarding.ROOMS.get(rk, {}) as Dictionary).get("pilot", false)): return true
	return false

var door_sounds := 0   # (tests)
func _board_doors(dt: float) -> void:
	var pp := player.global_position
	_card_scene_step(dt)
	_update_cutter(dt)
	for d in board_doors:
		if d.has("wreck"):   # v13.73: a doorway jammed open behind wreckage: the wreck is the wall until it's cut
			d["open"] = 1.0
			for mi: MeshInstance3D in d["panels"]: _door_leaf(mi, 1.0)
			var wk: Dictionary = d["wreck"]
			if not bool(wk["cut"]): _push_out_box(self, wk["box"], "ground")
			continue
		var need := int(d.get("key", 0))   # v13.89: a key-card door (fleet decks): shut until you carry that card
		var no_card: bool = need > 0 and not _fleet_has(need) and not bool(d.get("code_ok", false))   # v13.144: or its code was punched in
		var shut: bool = bool(d["locked"]) or bool(d["sealed"]) or no_card
		var near: bool = Vector2(pp.x - (d["center"] as Vector3).x, pp.z - (d["center"] as Vector3).z).length() < Boarding.DOOR_OPEN_AT
		if Time.get_ticks_msec() < int(d.get("civ_until", 0)): near = true   # v13.163: the crew walking through open it too
		if no_card and near and Vector2(pp.x - (d["center"] as Vector3).x, pp.z - (d["center"] as Vector3).z).length() < 60.0 and float(board.get("card_msg", 0.0)) <= 0.0:
			board["card_msg"] = 4.0
			message.emit("%s CARD NEEDED: a guard on this ship carries it%s." % [ShipInterior.KEY_NAME[need], " (or punch the code in at the floor pad)" if d.has("pads") else ""])
		var want := 0.0 if shut or not near else 1.0
		if card_scene.is_empty() and want > 0.0 and float(d["open"]) < 0.05 and not d.has("card_seen") and (escape_pilot or on_foot) and pilot_rig != null and controls \
				and Vector2(pp.x - (d["center"] as Vector3).x, pp.z - (d["center"] as Vector3).z).length() < Data.PILOT_H * 5.0 \
				and (need > 0 or (card_scenes == 0 and _door_is_pilot(d))):
			d["card_seen"] = true
			card_scenes += 1
			card_scene = {"d": d, "t": 0.0, "dur": Data.CARD_SCENE_T, "need": need}
			controls = false
		if not card_scene.is_empty() and is_same(card_scene["d"], d): want = 0.0 if float(card_scene["t"]) < float(card_scene["dur"]) * 0.55 else 1.0
		if want > 0.0 and float(d["open"]) <= 0.0:   # v13.522: the door starts to open: a card door is a heavy blast door
			Sfx.play("door_blast" if need > 0 else "door_sliding", -8.0 if need > 0 else -10.0)
			door_sounds += 1
		d["open"] = move_toward(float(d["open"]), want, dt * (Data.STATION_DOOR_SPEED if _streams() else 1.6))   # v13.233: station doors slide slower (time for the next rooms)
		# v13.177 (owner: "I didn't see the colour doors for the different access"): a card door's whole panel wears its
		# card's colour (yellow / orange / red) until you can go through; a locked / sealed one is red
		var pcol: Color = (ShipInterior.KEY_COL[need] if no_card and not bool(d["locked"]) and not bool(d["sealed"]) else Color(0.85, 0.18, 0.12)) if shut and (no_card or bool(d["locked"]) or bool(d["sealed"])) else Color(0, 0, 0, 0)
		for mi: MeshInstance3D in d["panels"]:
			_door_leaf(mi, float(d["open"]))
			if not mi.has_meta("pcol") or mi.get_meta("pcol") != pcol:
				mi.set_meta("pcol", pcol)
				if not mi.has_meta("base_mat"): mi.set_meta("base_mat", mi.material_override)
				var hside: int = int(mi.get_meta("hatch_side", -1))
				if hside < 0 and mi.get_meta("base_mat") is StandardMaterial3D and (mi.get_meta("base_mat") as StandardMaterial3D).albedo_texture != null: hside = 0 if (mi.get_meta("base_mat") as StandardMaterial3D).uv1_offset.x < 0.25 else 1
				mi.material_override = mi.get_meta("base_mat") if pcol.a <= 0.0 or hside >= 0 else _door_tint(pcol)   # v13.551 (owner: "we can't have a red door"): a door with a picture keeps it; its light bar shows the card colour
			var st := mi.get_node_or_null("Stripe") as MeshInstance3D
			if st != null:
				var want_col: Color = (ShipInterior.KEY_COL[need] if no_card and not bool(d["locked"]) and not bool(d["sealed"]) else Color(1.0, 0.2, 0.15)) if shut else Color(0.3, 1.0, 0.45)
				if not st.has_meta("col") or st.get_meta("col") != want_col:
					st.set_meta("col", want_col)
					st.material_override = ShipFactory.mat(want_col, true)
		if float(d["open"]) < 0.8:
			_door_no_tunnel(d)
			_push_out_box(d["box"][0], d["box"][1], "ground")
	_door_prev = player.global_position

## v13.185 (owner: "I was able to get through locked doors with a sword attack: block that"): a fast move (sword dash,
## speed run) that would carry you across a shut door in one frame stops on your side of it
var _door_prev := Vector3.INF
func _door_no_tunnel(d: Dictionary) -> void:
	if _door_prev == Vector3.INF or _door_prev.distance_to(player.global_position) > 60.0: return   # (a teleport, a lift: not a dash)
	var now := player.global_position
	var ax := str(d["axis"])
	var at := float(d["at"])
	var a0: float = _door_prev.x if ax == "x" else _door_prev.z
	var a1: float = now.x if ax == "x" else now.z
	if signf(a0 - at) == signf(a1 - at) or absf(a0 - at) < 0.01: return
	var t := (at - a0) / (a1 - a0)
	var cross := _door_prev.lerp(now, t)
	var lat: float = cross.z if ax == "x" else cross.x
	if lat < float(d["lo"]) - 2.0 or lat > float(d["hi"]) + 2.0: return
	var base := float(d["base"])
	if cross.y < base - 20.0 or cross.y > base + float(d["h"]): return
	var back := at + signf(a0 - at) * (Boarding.WALL * 0.5 + 3.0)
	player.global_position = Vector3(back, now.y, now.z) if ax == "x" else Vector3(now.x, now.y, back)
	vel = Vector3.ZERO

## v13.182 (owner: "make the hostage like the bounty: after you talk to them they turn into an object you tractor;
## blue, like the bounties are red"): hidden until you reach them; walk up and they talk and turn into a BLUE pod;
## TRACTOR pulls the pod into your hold (the job is done then)
func _hostage_tick(dt: float) -> void:
	if not board.has("fleet"): return
	var fl: Dictionary = board["fleet"]
	var hn = fl.get("hostage")
	if hn == null or not is_instance_valid(hn) or bool(fl.get("secured", false)): return
	var hp := (hn as Node3D).global_position
	var hd := Vector2(player.global_position.x - hp.x, player.global_position.z - hp.z).length()
	if not (hn as Node3D).visible:
		if hd < Data.HOSTAGE_SHOW_AT and absf(player.global_position.y - hp.y) < 60.0:
			(hn as Node3D).visible = true
			Sfx.play("button", -4.0, 1.2)
			message.emit("HOSTAGE FOUND! Walk up to them.")
		return
	if not bool(fl.get("pod", false)):
		if hd < Data.HOSTAGE_TALK_AT:
			fl["pod"] = true
			for c in (hn as Node3D).get_children(): (c as Node3D).visible = false
			var mi := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = guard_h() * 0.12
			cm.height = guard_h() * 0.5
			mi.mesh = cm
			mi.material_override = ShipFactory.mat(Color(0.8, 0.85, 0.95), false, 0.2)
			mi.position.y = guard_h() * 0.4
			hn.add_child(mi)
			var glow := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = guard_h() * 0.32
			gm.height = guard_h() * 0.64
			glow.mesh = gm
			glow.material_override = _glow_mat(Color(0.25, 0.55, 1.0))
			glow.position.y = guard_h() * 0.4
			hn.add_child(glow)
			Sfx.play("pickup", -6.0, 1.3)
			message.emit("Hostage: \"You came for me! Get me out of here.\" TRACTOR them in.")
		return
	if bool(fl.get("pulling", false)):   # the tractor pulls the pod in, like a bounty pilot
		var to := player.global_position + Vector3(0, esc_h() * 0.3, 0) - hp
		(hn as Node3D).global_position += to.normalized() * minf(to.length(), (80.0 + to.length() * 1.5) * dt)
		(hn as Node3D).rotate_y(dt * 2.0)
		if int(Time.get_ticks_msec() / 33) % 2 == 0: _spark_v(hp, Vector3.ZERO, Color(0.4, 0.7, 1.0), 2.0, 0.25)
		if to.length() < Data.HOSTAGE_STOW_AT:
			fl["secured"] = true
			(hn as Node3D).visible = false
			Sfx.play("pickup", -4.0)
			_popup(hp, "HOSTAGE SECURED", Color(0.4, 0.7, 1.0))
			_fleet_done()
	else: (hn as Node3D).rotate_y(dt * 0.8)

var _door_tints := {}
func _door_tint(c: Color) -> Material:
	var k := c.to_html()
	if not _door_tints.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c.darkened(0.25)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.45
		m.roughness = 0.5
		_door_tints[k] = m
	return _door_tints[k]

# ---------------------------------------------------------------- v13.144 (owner): Metal Gear states on a fleet ship
## NEUTRAL (a friendly ship you were let aboard: guards walk their beat, weapons down, they leave you be), CAUTION
## (something happened: they search where you were; seen now, it goes to ALERT; CAUTION ends after a while), ALERT
## (lockdown: every guard comes for you). "" = not in use (the hostile boarding jobs keep their old rules).
## Card doors also take a 4-digit code at a floor pad beside them: the card carriers tell you theirs if you talk to
## them (neutral / caution); the owner's own master codes (Data.DOOR_MASTER) always work and are written nowhere.
var stealth := ""
var hail_face := ""   # v13.148: the face for the next hail (a named crew member), read once by main
var stealth_t := 0.0
var stealth_seen := Vector3.INF
var door_codes := {}   # level -> this run's code (the carriers know it)
var keypad := {}       # the pad you stand on: {door, level} (the HUD shows the keypad)
var keypad_used := {}  # pads already answered (no popping up again while you stand there)
var keypad_posts: Array = []   # v13.169: the door computers (tap one or target it, then walk up: the keypad)
var keypad_wrong := 0          # (tests / HUD) wrong passwords typed
func set_stealth(st: String, why := "") -> void:
	if stealth == "" or stealth == st: return
	if stealth == "alert" and st != "alert": return   # (an alert stays: the ship is locked down)
	stealth = st
	stealth_t = Data.STEALTH_CAUTION_TIME if st == "caution" else 0.0
	if st == "caution":
		stealth_seen = player.global_position
		Sfx.play("alarm", -14.0, 1.4)
		message.emit("CAUTION: %s. They're searching." % why if why != "" else "CAUTION: they're searching.")
	elif st == "alert":
		Sfx.play("alarm", -4.0)
		for l: OmniLight3D in _board_alarm:
			if is_instance_valid(l): l.light_color = Color(1.0, 0.25, 0.15)
		for e in enemies: if e.get("soldier", false): e["alerted"] = true
		message.emit("ALERT! %s. The ship is locked down: every guard is after you." % why if why != "" else "ALERT! Every guard is after you.")
	elif st == "neutral": message.emit("NEUTRAL: they gave up the search.")

## v13.148 (owner: "populate the ship better, multiple characters instead of just soldiers"): the faction's crew who
## carry no card walk round the ship too (on a visit the captain as well), each in a random room you can reach.
func _crew_walkers(fac: String, kind: String, ship_id: String) -> void:
	var rr: RandomNumberGenerator = board.get("fleet_rng", null)
	if rr == null:
		rr = RandomNumberGenerator.new()
		rr.randomize()
	var sc := ship_crew(fac, ship_id)
	if sc.is_empty():   # v13.262: no crew pictures for this faction yet: its people in their own gear go about their work
		if not Data.CREW_ROUTINES: return
		var made := 0
		for i in Data.CREW_GENERIC * 4:   # (a room behind a card door gives no routine: try another)
			if made >= Data.CREW_GENERIC: break
			var at0 := _fleet_room_pick(rr, rr.randi_range(0, 2), [])
			if at0 == Vector3.INF: continue
			if not _crew_has_way(Boarding.room_at(at0)): continue
			made += 1
			for k in spawn_ground_mechs(at0, fac, 1, -42, 0):
				(k["node"] as Node3D).global_position = Vector3(at0.x, Boarding.floor_at(at0) + Data.WALKER_STAND, at0.z)
				k["home"] = (k["node"] as Node3D).global_position
				k["orbit"] = _rng.randf() * TAU
				k["aggro"] = false
				_soldierify(k, fac)
				k["armed_civ"] = rr.randf() < Data.CREW_ARMED   # (a few pull a gun when it kicks off)
				_crew_routine(k, Boarding.room_at(at0), rr)
				if k.has("job"): (k["node"] as Node3D).name = "%s %s" % [fac, str(k["job"]).to_lower()]
		return
	var walk: Array = []   # v13.150: the captain walks round on a visit (on a capture job he is the target); two more of the crew too
	if kind == "visit": walk.append(sc[3])
	var others: Array = (Data.FACTION_CREW.get(fac, []) as Array).filter(func(c): return not sc.has(c) and not bool(c.get("capital", false)))
	others.shuffle()
	walk += others.slice(0, Data.CREW_WALKERS)
	for c in walk:
		var at := _fleet_room_pick(rr, rr.randi_range(0, 2), [])
		if at == Vector3.INF: continue
		for k in spawn_ground_mechs(at, fac, 1, -42, 0):
			(k["node"] as Node3D).global_position = Vector3(at.x, Boarding.floor_at(at) + Data.WALKER_STAND, at.z)
			k["home"] = (k["node"] as Node3D).global_position
			k["orbit"] = _rng.randf() * TAU
			k["aggro"] = false
			_standify(k, fac, c)
			var rk := Boarding.room_at(at)
			if not (board["guards"] as Dictionary).has(rk): board["guards"][rk] = []
			board["guards"][rk].append(k)
			if Data.CREW_ROUTINES: _crew_routine(k, rk, rr)   # v13.262 (owner: "the Sims engine: they do their jobs")

## v13.262 (owner: "the Sims engine: NPCs live on the station doing job routines - mechanics, moving supplies,
## medical; when it's calm they walk and talk; when hostile civilians hide, crouch at the side of a hallway saying
## 'Please don't hurt me'"): a crew member's day: two or three work spots in rooms you can walk to through open doors
## on his deck; he walks there door by door, works a while, moves on. On an alarm he stops, crouches and pleads.
const CREW_JOBS := ["Mechanic", "Supply runner", "Medic", "Technician", "Cook", "Engineer", "Clerk", "Loader"]
const CREW_PLEAS := ["Please don't hurt me!", "I just work here!", "Don't shoot! I'm nobody!", "Take what you want, just go!"]
func _crew_adj() -> Dictionary:
	if board.has("crew_adj"): return board["crew_adj"]
	var adj := {}
	var locked := {}   # (a card door: the crew go round it)
	if Boarding.INFO.has("fleet"):
		for l in (Boarding.INFO["fleet"] as Dictionary).get("locks", []):
			if int(l.get("key", 0)) > 0: locked["%s|%s" % [l["rooms"][0], l["rooms"][1]]] = true
	for d in Boarding.doors():   # (every door of the decks: a station builds only the rooms round you)
		var rs: Array = d["rooms"]
		if locked.has("%s|%s" % [rs[0], rs[1]]) or locked.has("%s|%s" % [rs[1], rs[0]]): continue
		var mid: Vector3 = Vector3(float(d["at"]), 0.0, (float(d["lo"]) + float(d["hi"])) * 0.5) if str(d["axis"]) == "x" else Vector3((float(d["lo"]) + float(d["hi"])) * 0.5, 0.0, float(d["at"]))
		var ax: Vector3 = Vector3(1, 0, 0) if str(d["axis"]) == "x" else Vector3(0, 0, 1)   # (across the door)
		for i in 2:
			var a := str(rs[i])
			if not adj.has(a): adj[a] = []
			var ra: Array = Boarding.rect(a)
			var ca := Vector3((float(ra[0]) + float(ra[1])) * 0.5, 0.0, (float(ra[2]) + float(ra[3])) * 0.5)
			var into: Vector3 = ax * signf((mid - ca).dot(ax))   # from a's side through the door
			(adj[a] as Array).append([str(rs[1 - i]), mid, into])
	board["crew_adj"] = adj
	return adj

## The door-by-door way from room a to room b (door middles, then b's middle); [] if there is none.
func _crew_path(a: String, b: String) -> Array:
	var adj := _crew_adj()
	var prev := {a: null}
	var todo: Array = [a]
	while not todo.is_empty():
		var r: String = todo.pop_front()
		if r == b: break
		for nb in adj.get(r, []):
			if not prev.has(nb[0]):
				prev[nb[0]] = [r, nb[1], nb[2]]
				todo.append(nb[0])
	if not prev.has(b): return []
	var pts: Array = []
	var rb: Array = Boarding.rect(b)
	pts.append(Vector3((float(rb[0]) + float(rb[1])) * 0.5, 0.0, (float(rb[2]) + float(rb[3])) * 0.5))
	var cur := b
	while prev[cur] != null:   # each door: lined up in front of it, through it, out the far side
		var m: Vector3 = prev[cur][1]
		var into: Vector3 = prev[cur][2]
		pts.push_front(m + into * Data.CREW_DOOR_STEP)
		pts.push_front(m)
		pts.push_front(m - into * Data.CREW_DOOR_STEP)
		cur = prev[cur][0]
	return pts

func _crew_has_way(room: String) -> bool:
	var n := 0
	for nb in _crew_adj().get(room, []):
		n += 1
	return n > 0

func _crew_routine(k: Dictionary, home_room: String, rr: RandomNumberGenerator) -> void:
	var adj := _crew_adj()
	var seen := {home_room: 0}   # the rooms within a few doors of his own
	var front: Array = [home_room]
	for depth in Data.CREW_ROUTE_DEPTH * 3:   # (out to a few rooms; further if his corner has only halls)
		if depth >= Data.CREW_ROUTE_DEPTH and seen.keys().filter(func(r): return str(r).begins_with("r_") or str(r).contains("_r_")).size() >= 3: break
		var nx: Array = []
		for r in front:
			for nb in adj.get(r, []):
				if not seen.has(nb[0]) and Boarding.ROOMS.has(nb[0]) and not Boarding.ROOMS[nb[0]].has("lift"):
					seen[nb[0]] = depth + 1
					nx.append(nb[0])
		front = nx
	var is_room := func(r: String) -> bool: return r.begins_with("r_") or r.contains("_r_")   # (rooms, not halls or doorways)
	var pool: Array = seen.keys().filter(func(r): return r != home_room and int(seen[r]) >= 2 and is_room.call(r))
	if pool.is_empty(): pool = seen.keys().filter(func(r): return r != home_room and is_room.call(r))
	if pool.is_empty(): return
	var stops: Array = [home_room]
	for i in mini(rr.randi_range(1, 2), pool.size()):
		stops.append(pool[rr.randi() % pool.size()])
	k["routine"] = {"stops": stops, "i": 0, "path": [], "wait": rr.randf_range(1.0, 4.0), "room": home_room}
	k["job"] = CREW_JOBS[rr.randi() % CREW_JOBS.size()]

func _routine_goal(e: Dictionary, dt: float) -> Vector3:
	var n: Node3D = e["node"]
	var R: Dictionary = e["routine"]
	var here := n.global_position
	var alarm: bool = stealth == "alert" or str(board.get("phase", "")) in ["escape", "lost"]   # (on a calm deck or a visit they work)
	var hold: Node3D = n.get_node_or_null("Soldier")
	if alarm:   # cowering where he stands
		if hold != null: hold.scale = Vector3(1.0, Data.CREW_COWER_Y, 1.0)
		if not bool(e.get("pled", false)) and is_instance_valid(player) and here.distance_to(player.global_position) < Data.CREW_PLEA_R:
			e["pled"] = true
			message.emit("%s: \"%s\"" % [str(e.get("job", "Crew")), CREW_PLEAS[absi(hash(str(n.name))) % CREW_PLEAS.size()]])
		return here
	if hold != null and hold.scale.y < 0.99: hold.scale = Vector3.ONE
	if float(R["wait"]) > 0.0:   # at work
		R["wait"] = float(R["wait"]) - dt
		if float(R["wait"]) <= 0.0:
			var stops: Array = R["stops"]
			var nxt := (int(R["i"]) + 1) % stops.size()
			R["i"] = nxt
			R["path"] = _crew_path(str(R["room"]), str(stops[nxt]))
			if (R["path"] as Array).is_empty(): R["wait"] = Data.CREW_WORK[0]   # (no way there now: stays put)
		return here
	var path: Array = R["path"]
	if path.is_empty():
		R["room"] = str((R["stops"] as Array)[int(R["i"])])
		R["wait"] = randf_range(float(Data.CREW_WORK[0]), float(Data.CREW_WORK[1]))
		return here
	var wp: Vector3 = path[0]
	wp.y = here.y
	if Vector2(wp.x - here.x, wp.z - here.z).length() < Data.CREW_REACH:
		path.pop_front()
		e["home"] = here   # (his place, for anyone asking)
	return wp

## v13.151 (owner): the faction's mechs, as standees the size of the mech (the picture on a board, the mech's own hit
## box), guarding the big mech rooms: levels mixed, the bigger the ship the more and the higher.
static func mech_standee_levels(fac: String) -> Array:
	var out: Array = []
	for lv in range(1, 4):
		if ResourceLoader.exists("res://assets/crew_standees/mech_%s_l%d.png" % [fac.to_lower(), lv]): out.append(lv)
	return out
func _mech_guards(fac: String, ship_id: String) -> void:
	var lvs := mech_standee_levels(fac)
	if lvs.is_empty(): return
	var cls := str(FleetCatalog.get_entry(ship_id).get("class", "Frigate"))
	var mix: Array = (Data.FLEET_MECH_GUARDS.get(cls, [1, 1]) as Array).duplicate()
	var n := mix.size()
	var rr: RandomNumberGenerator = board.get("fleet_rng", null)
	if rr == null:
		rr = RandomNumberGenerator.new()
		rr.randomize()
	var rooms: Array = []
	for rk in Boarding.ROOMS:
		var R: Dictionary = Boarding.ROOMS[rk]
		if bool(R.get("pilot", false)) or bool(R.get("conn", false)) or bool(R.get("flow", false)) or str(rk) in ["sbay", fleet_exit_key()] or "lift" in str(rk).to_lower(): continue
		rooms.append(rk)
	for i in mini(n, rooms.size()):
		var rk: String = rooms.pop_at(rr.randi_range(0, rooms.size() - 1))
		var r: Array = Boarding.ROOMS[rk]["r"]
		var at := Vector3((float(r[0]) + float(r[1])) * 0.5, 0.0, (float(r[2]) + float(r[3])) * 0.5)
		at.y = Boarding.floor_of(rk, at.x, at.z)   # (v13.186: its own deck)
		var want := int(mix[i])   # the class's level; the nearest the faction has art for
		var lv: int = lvs[0]
		for l in lvs: if absi(int(l) - want) < absi(lv - want): lv = int(l)
		for k in spawn_ground_mechs(at, fac, 1, -42, 0):
			(k["node"] as Node3D).global_position = Vector3(at.x, at.y + Data.WALKER_STAND, at.z)
			k["home"] = (k["node"] as Node3D).global_position
			k["orbit"] = rr.randf() * TAU
			k["aggro"] = false
			_mech_standee(k, fac, lv)
			for key in ["hp", "max"]: k[key] = float(k[key]) * float(Data.MECH_LEVEL_HP[clampi(want, 1, 3) - 1])   # v13.154: higher level, tougher
			if not (board["guards"] as Dictionary).has(rk): board["guards"][rk] = []
			board["guards"][rk].append(k)

func _mech_standee(e: Dictionary, fac: String, lv: int) -> void:
	var n: Node3D = e["node"]
	var model: Node3D = e.get("model")
	var h := 40.0
	if model != null and is_instance_valid(model):
		var bb := ShipFactory._aabb(model, Transform3D.IDENTITY)
		if bb.size.y > 0.1: h = bb.size.y * model.scale.y
		model.visible = false
	h *= float(Data.MECH_STANDEE_K[clampi(lv, 1, 3) - 1])   # v13.153 (owner: "level 2s a little bigger, level 3s bigger")
	if not Data.STANDEES and model != null and is_instance_valid(model):
		# v13.540 (owner: "they weren't walking, they were just sliding"): the real 3D mech, walking on its real clips
		# (Sections.walk_mech), sized by level; no picture board
		var kk := float(Data.MECH_STANDEE_K[clampi(lv, 1, 3) - 1])
		model.visible = true
		model.scale *= kk
		e["stand_k"] = kk
		n.global_position.y += Data.WALKER_STAND * (kk - 1.0)
		e["home"] = n.global_position
		e["standee_mech"] = lv
		n.name = "%s Mech L%d" % [fac, lv]
		return
	var tex: Texture2D = load("res://assets/crew_standees/mech_%s_l%d.png" % [fac.to_lower(), lv])
	var sp := Sprite3D.new()
	sp.name = "Standee"
	sp.texture = tex
	sp.pixel_size = h / float(tex.get_height())
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.double_sided = true
	sp.position = Vector3(0, h * 0.5 - Data.WALKER_STAND, 0)
	n.add_child(sp)
	e["standee_mech"] = lv
	n.name = "%s Mech L%d" % [fac, lv]

func _stealth_setup(root: Node3D, visit: bool) -> void:
	stealth = "neutral" if visit else ""
	stealth_seen = Vector3.INF
	keypad = {}
	keypad_used = {}
	keypad_posts = []
	keypad_wrong = 0
	scanner_state = {}
	door_codes = {}
	var rr := RandomNumberGenerator.new()
	rr.randomize()
	for lv in range(1, 5): door_codes[lv] = "%04d" % rr.randi_range(0, 9999)   # (v13.239: + purple)
	for e in enemies:   # the carriers know their own level's code
		if e.has("card"): e["code"] = str(door_codes[int(e["card"])])
	for d in board_doors:   # a floor pad and a little panel by every card door, on both sides
		var lv := int(d.get("key", 0))
		if lv <= 0 or not d.has("center"): continue
		d["pads"] = []
		var c: Vector3 = d["center"]
		var thru := Vector3(1, 0, 0) if str(d.get("axis", "x")) == "x" else Vector3(0, 0, 1)   # (the way you walk through it)
		var along := Vector3(0, 0, 1) if str(d.get("axis", "x")) == "x" else Vector3(1, 0, 0)
		var half_w := (float(d.get("hi", 0.0)) - float(d.get("lo", 0.0))) * 0.5
		for sg: float in [-1.0, 1.0]:   # one on each side of the wall, just beside the doorway
			var at := c + thru * sg * Data.KEYPAD_SIDE + along * (half_w + Data.KEYPAD_OFF)
			at.y = Boarding.floor_at(at)
			var pad := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(Data.KEYPAD_R * 1.6, 0.6, Data.KEYPAD_R * 1.6)
			pad.mesh = pm
			pad.material_override = _glow_mat(ShipInterior.KEY_COL[lv])
			pad.name = "KeypadPad"
			root.add_child(pad)
			pad.global_position = at + Vector3(0, 0.3, 0)
			var post := MeshInstance3D.new()   # the little computer panel by the door
			var qm := BoxMesh.new()
			qm.size = Vector3(4.0, 9.0, 1.5)
			post.mesh = qm
			post.material_override = ShipFactory.mat(Color(0.18, 0.22, 0.28), false)
			var scr := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(3.2, 3.2, 0.3)
			scr.mesh = sm
			scr.material_override = _glow_mat(ShipInterior.KEY_COL[lv])
			scr.position = Vector3(0, 2.4, -0.8)
			post.add_child(scr)
			root.add_child(post)
			post.global_position = c + thru * sg * 3.0 + along * (half_w + Data.KEYPAD_OFF) + Vector3(0, at.y - c.y + 4.5, 0)
			post.look_at(post.global_position + thru * sg, Vector3.UP)
			post.name = "%s Door Computer" % ShipInterior.KEY_NAME[lv].capitalize()
			# v13.574 (owner: "I've got door scans ... when you have the right key card and you stand next to that little
			# computer it'll either be green or red, access denied or not ... an outline box displaying what colour key it
			# needs"): the owner's Tripo door device stands here (a standing unit by a mech door, a wall panel by a pilot
			# door), in a frame of the card's colour, a sign above it; the plain box stays until the props pack is here
			var big := half_w * 2.0 >= Data.SCANNER_MECH_DOOR_W
			var kinds: Array = Data.SCANNER_MODELS_MECH if big else Data.SCANNER_MODELS_PILOT
			var sh: float = Data.SCANNER_H * (Data.SCANNER_MECH_K if big else 1.0)
			var mdl := PropKit.make(str(kinds[absi(hash(c)) % kinds.size()]), sh)
			if mdl != null:
				post.mesh = null
				scr.visible = false
				mdl.rotation.y = PI   # (the post's -Z looks out from the wall: the screen faces the room)
				mdl.position = Vector3(0, -4.5, 0)
				post.add_child(mdl)
				var bb := ShipFactory._aabb(mdl, Transform3D.IDENTITY)
				var fr := PropKit.outline(bb.size + Vector3.ONE * Data.SCANNER_FRAME_GAP, ShipInterior.KEY_COL[lv], Data.SCANNER_FRAME_T * (Data.SCANNER_MECH_K if big else 1.0))
				fr.position = Vector3(0, -4.5 + sh * 0.5, 0)
				fr.name = "KeyFrame"
				post.add_child(fr)
				var sign := Label3D.new()
				sign.name = "Sign"
				sign.text = "%s CARD" % ShipInterior.KEY_NAME[lv]
				sign.modulate = ShipInterior.KEY_COL[lv]
				sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sign.no_depth_test = false
				sign.pixel_size = Data.SCANNER_SIGN_PX * (Data.SCANNER_MECH_K if big else 1.0)
				sign.font_size = 48
				sign.outline_size = 10
				sign.position = Vector3(0, -4.5 + sh + 1.8 * (Data.SCANNER_MECH_K if big else 1.0), -4.0 * (Data.SCANNER_MECH_K if big else 1.0))   # (out from the wall)
				post.add_child(sign)
				post.set_meta("scanner", true)
				post.set_meta("key_lv", lv)
			post.set_meta("kind", "keypad")
			post.set_meta("door_center", c)
			post.set_meta("radius", 6.0)
			keypad_posts.append(post)
			(d["pads"] as Array).append(at)

## v13.156 (owner: "the ship is so empty, fighters everywhere ... load them when you open the doors, to save memory"):
## a room's guards come in the first time a door into it opens (never the bay you came in by), so only the rooms you
## reach hold anybody. Pilot rooms get soldiers; mech rooms a soldier squad and, on bigger ships, a mech.
func _room_spawns() -> void:
	if not board.has("fleet"): return
	if not board.has("room_spawned"): board["room_spawned"] = {"sbay": true}
	var done: Dictionary = board["room_spawned"]
	var fac := str(board.get("faction", "Imperium"))
	for d in board_doors:
		if float(d.get("open", 0.0)) < 0.3: continue
		for rk in d.get("rooms", []):
			var k := str(rk)
			if done.has(k) or not Boarding.ROOMS.has(k): continue
			done[k] = true
			var R: Dictionary = Boarding.ROOMS[k]
			if bool(R.get("conn", false)) or bool(R.get("flow", false)) or "lift" in k.to_lower(): continue
			if enemies.size() >= (Data.TOWER_SPAWN_CAP if bool(Boarding.INFO.get("tower", false)) else Data.ROOM_SPAWN_CAP): continue   # (v13.345: a tower, ten floors of it in memory, holds fewer)
			var r: Array = R["r"]
			var area := absf((float(r[1]) - float(r[0])) * (float(r[3]) - float(r[2])))
			var n := clampi(int(area / Data.ROOM_SPAWN_AREA), 1, Data.ROOM_SPAWN_MAX)
			for i in n:
				var at := Vector3(lerpf(float(r[0]), float(r[1]), randf_range(0.25, 0.75)), 0.0, lerpf(float(r[2]), float(r[3]), randf_range(0.25, 0.75)))
				at.y = Boarding.floor_at(at)
				for g in spawn_ground_mechs(at, fac, 1, -42, 0):
					(g["node"] as Node3D).global_position = Vector3(at.x, at.y + Data.WALKER_STAND, at.z)
					g["home"] = (g["node"] as Node3D).global_position
					g["orbit"] = randf() * TAU
					g["aggro"] = false
					_soldierify(g, fac)
					if not (board["guards"] as Dictionary).has(k): board["guards"][k] = []
					board["guards"][k].append(g)

## The card door a door computer stands by ({} = none).
func _keypad_door(pst: Node3D) -> Dictionary:
	var c: Vector3 = pst.get_meta("door_center", Vector3.INF)
	for d in board_doors:
		if d.has("center") and (d["center"] as Vector3).distance_to(c) < 0.5: return d
	return {}

## v13.169 (owner: "tap the computer screen, or target it, or step on the pressure pad to enter the password ... moving
## off takes you off the menu"): the keypad comes up while you stand on a card door's floor pad, or while you have its
## door computer targeted (tap it, or TARGET / NEXT) and stand near it. Step off / walk away: it goes. Once answered
## or closed it stays down until you step off and come back.
## v13.574: a door device's sign and frame answer as you come up to it: green ACCESS GRANTED with the card (or the
## code), red ACCESS DENIED without; from further off it shows the card it wants, in that card's colour.
var _scan_t := 0.0
var scanner_state := {}   # (checks) post name + instance id -> "idle" / "ok" / "no"
func _scanner_tick(dt: float) -> void:
	_scan_t -= dt
	if _scan_t > 0.0 or keypad_posts.is_empty() or not is_instance_valid(player): return
	_scan_t = 0.25
	var p := player.global_position
	var mk: float = Data.KEYPAD_MECH_K if GS.form == "mech" and not on_foot else 1.0
	for pst in keypad_posts:
		if not is_instance_valid(pst) or not bool((pst as Node3D).get_meta("scanner", false)): continue
		var post := pst as Node3D
		var lv := int(post.get_meta("key_lv", 0))
		var dd := _keypad_door(post)
		var near := post.global_position.distance_to(p) < Data.SCANNER_NEAR * mk and absf(post.global_position.y - p.y) < 40.0
		var ok := _fleet_has(lv) or bool(dd.get("code_ok", false))
		var st := "idle" if not near else ("ok" if ok else "no")
		var sgn0 := post.get_node_or_null("Sign") as Label3D   # (only the device on your side of the wall shows its sign)
		if sgn0 != null: sgn0.visible = (p - post.global_position).dot(-post.global_transform.basis.z) > -2.0
		if str(scanner_state.get(post.get_instance_id(), "")) == st: continue
		scanner_state[post.get_instance_id()] = st
		var col: Color = ShipInterior.KEY_COL[lv] if st == "idle" else (Data.SCANNER_OK_COL if st == "ok" else Data.SCANNER_NO_COL)
		var sign := post.get_node_or_null("Sign") as Label3D
		if sign != null:
			sign.text = ("%s CARD" % ShipInterior.KEY_NAME[lv]) if st == "idle" else ("ACCESS GRANTED" if st == "ok" else "ACCESS DENIED")
			sign.modulate = col
		var fr := post.get_node_or_null("KeyFrame")
		if fr != null and fr.has_meta("mat"): (fr.get_meta("mat") as StandardMaterial3D).albedo_color = col

func _keypad_tick() -> void:
	_scanner_tick(get_process_delta_time())
	if not boarding or board_doors.is_empty() or not is_instance_valid(player): return
	var p := player.global_position
	var mk: float = Data.KEYPAD_MECH_K if GS.form == "mech" and not on_foot else 1.0
	var on := {}
	for d in board_doors:
		if not d.has("pads") or bool(d.get("code_ok", false)) or _fleet_has(int(d.get("key", 0))): continue
		for at: Vector3 in d["pads"]:
			if Vector2(p.x - at.x, p.z - at.z).length() < Data.KEYPAD_R * mk and absf(p.y - at.y) < 40.0:
				on = {"door": d, "level": int(d["key"]), "how": "pad"}
	if on.is_empty() and target != null and is_instance_valid(target) and str(target.get_meta("kind", "")) == "keypad":
		var dd := _keypad_door(target)
		if not dd.is_empty() and not bool(dd.get("code_ok", false)) and not _fleet_has(int(dd.get("key", 0))) and target.global_position.distance_to(p) < Data.KEYPAD_REACH * mk:
			on = {"door": dd, "level": int(dd["key"]), "how": "computer"}
	if on.is_empty():
		keypad = {}
		keypad_used = {}
		return
	if not keypad.is_empty() and (keypad["door"] as Dictionary) != (on["door"] as Dictionary): keypad = {}
	if keypad.is_empty() and not keypad_used.has(hash((on["door"] as Dictionary)["center"])):
		keypad = on
		message.emit("%s DOOR · PUNCH IN THE PASSWORD" % ShipInterior.KEY_NAME[int(on["level"])])

## (tests) why the targeted door computer does or doesn't bring up the keypad
func keypad_why() -> String:
	if target == null or not is_instance_valid(target): return "no target"
	var dd := _keypad_door(target)
	var mk: float = Data.KEYPAD_MECH_K if GS.form == "mech" and not on_foot else 1.0
	return "kind %s door %s ok %s has %s dist %.0f/%.0f boarding %s doors %d" % [str(target.get_meta("kind", "")), str(not dd.is_empty()), str(dd.get("code_ok", false)), str(_fleet_has(int(dd.get("key", 0)))), target.global_position.distance_to(player.global_position), Data.KEYPAD_REACH * mk, boarding, board_doors.size()]

## The code typed: ACCESS GRANTED opens the door for good. A wrong one says so and the keypad stays up to try again.
func keypad_enter(code: String) -> bool:
	if keypad.is_empty(): return false
	var d: Dictionary = keypad["door"]
	var lv := int(keypad["level"])
	if code == str(Data.DOOR_MASTER.get(lv, "")) or code == str(door_codes.get(lv, "")):
		keypad_used[hash(d["center"])] = true
		keypad = {}
		d["code_ok"] = true
		Sfx.play("pickup", -6.0)
		message.emit("ACCESS GRANTED")
		return true
	keypad_wrong += 1
	Sfx.play("ui_error", -4.0)   # v13.522
	message.emit("WRONG PASSWORD · ACCESS DENIED")
	return false
func keypad_close() -> void:
	if not keypad.is_empty(): keypad_used[hash((keypad["door"] as Dictionary)["center"])] = true
	keypad = {}

## A card carrier near you, not hostile: TALK gets his code.
func talk_candidate() -> Dictionary:
	if stealth == "" or stealth == "alert" or not boarding: return {}
	var best := {}
	var bd: float = Data.TALK_REACH * (2.0 if GS.form == "mech" and not on_foot else 1.0)
	for e in enemies:
		if not e.has("card") or not e.has("code") or bool(e.get("told", false)): continue
		var dd := (e["node"] as Node3D).global_position.distance_to(player.global_position)
		if dd < bd:
			bd = dd
			best = e
	return best
func talk_to_guard() -> String:
	var e := talk_candidate()
	if e.is_empty(): return ""
	e["told"] = true
	var lv := int(e["card"])
	hail_face = str((e.get("crew", {}) as Dictionary).get("face", ""))   # v13.148: his own face on the comms
	var cid := str((e.get("crew", {}) as Dictionary).get("id", ""))
	var opts: Array = Data.CREW_LINES.get(cid, Data.CREW_LINES[""])
	var line := str(opts[_rng.randi_range(0, opts.size() - 1)]).replace("{door}", ShipInterior.KEY_NAME[lv].capitalize()).replace("{code}", str(e["code"]))
	hail.emit(str((e["node"] as Node3D).name), line, false)
	return "%s door code: %s" % [ShipInterior.KEY_NAME[lv], str(e["code"])]

## Can this guard see you (in front of him and near enough, or right on him), and nothing in between?
func _guard_sees(e: Dictionary, dist: float) -> bool:
	if cloaked: return false
	var n: Node3D = e["node"]
	var to := player.global_position - n.global_position
	to.y = 0.0
	var looks: float = (-n.global_basis.z).dot(to.normalized()) if to.length() > 0.1 else 1.0
	if not (dist < Data.GUARD_NEAR or (dist < Data.GUARD_SEE and looks > Data.GUARD_SEE_COS)): return false
	return board_wall_t(n.global_position + Vector3(0, 10, 0), player.global_position + Vector3(0, 10, 0)) >= 1.0

## A guard is hit on a NEUTRAL / CAUTION ship. From behind and close: a sneak attack, nobody knows (true). Otherwise
## it goes to CAUTION and he gets on the radio: if he is still up when he gets through, ALERT.
func _stealth_hit(e: Dictionary) -> bool:
	var n: Node3D = e["node"]
	var to := player.global_position - n.global_position
	to.y = 0.0
	var behind: bool = (-n.global_basis.z).dot(to.normalized()) < -0.2 if to.length() > 0.1 else false
	if behind and to.length() < Data.STEALTH_SNEAK_DIST: return true
	set_stealth("caution", "%s was attacked" % n.name)
	if not e.has("radio_t"): e["radio_t"] = Data.STEALTH_RADIO_TIME
	return false

func _stealth_tick(dt: float) -> void:
	if not boarding: return
	_keypad_tick()   # v13.156 (owner: "I'm on the pad, there's no keypad"): on every fleet ship, a mission too
	_room_spawns()
	if stealth == "": return
	for e in enemies:
		if not e.has("radio_t"): continue
		e["radio_t"] = float(e["radio_t"]) - dt
		if float(e["radio_t"]) <= 0.0:
			e.erase("radio_t")
			if float(e.get("hp", 0.0)) > 0.0 and stealth != "alert":
				hail_face = str((e.get("crew", {}) as Dictionary).get("face", ""))
				hail.emit(str((e["node"] as Node3D).name), "Target has become hostile! Need reinforcements, now!", true)
				set_stealth("alert", "%s radioed it in" % (e["node"] as Node3D).name)
	if stealth == "caution":
		stealth_t -= dt
		if stealth_t <= 0.0: set_stealth("neutral")

## v12.46 (owner: "enemies are aware of me before I enter the room; they shouldn't be until they see me in the room;
## no targets until I'm in the same room"): inside, a guard knows you're there once you're in his room (in the
## breakout's quiet start, only once he SEES you: in front of him and near enough, or right on him; then he
## arrests you and the alert is on). Once he's seen you he stays on you.
func _board_aware(e: Dictionary, dist: float) -> bool:
	if e.has("routine") and not bool(e.get("armed_civ", false)): return false   # v13.262: the crew at work never fight (on an alarm they cower)
	if str(board.get("phase", "")) == "calm" and not e.get("alerted", false): return false   # v13.165: station security on its rounds, you're a guest
	if stealth != "":   # v13.144 (owner, Metal Gear): on a friendly ship the guards leave you be until it goes to ALERT
		if stealth == "alert": return true
		if stealth == "caution" and _guard_sees(e, dist):
			set_stealth("alert", "%s spotted you" % (e["node"] as Node3D).name)
			return true
		return false
	if e.get("alerted", false): return true
	var n: Node3D = e["node"]
	var here := str(board.get("room", ""))
	if here == "" or Boarding.room_at(n.global_position, 8.0) != here: return false
	if str(board.get("phase", "")) == "sneak":
		var to := player.global_position - n.global_position
		to.y = 0.0
		var looks: float = (-n.global_basis.z).dot(to.normalized()) if to.length() > 0.1 else 1.0
		if not (dist < Data.GUARD_NEAR or (dist < Data.GUARD_SEE and looks > Data.GUARD_SEE_COS)): return false
		_arrest(e)
	e["alerted"] = true
	return true

## Can you see / target this one? (Inside: only those in your room, or that have already seen you.)
func board_known(e: Dictionary) -> bool:
	if not boarding: return true
	if e.get("board_core", false): return true
	if e.get("alerted", false): return is_instance_valid(e["node"]) and board_los(e["node"])   # v13.169 (owner: "no targets behind the wall"): alerted, but only in sight
	var here := str(board.get("room", ""))
	return here != "" and is_instance_valid(e["node"]) and Boarding.room_at((e["node"] as Node3D).global_position, 8.0) == here

## v13.169 (owner: "there should be no targets behind the wall that I can lock onto, or they lock on me"): inside a ship,
## can you and this one see each other (no wall or shut door between, chest high)? Kept for a few frames per node.
var _los_cache := {}
func board_los(n: Node3D) -> bool:
	if not boarding or not is_instance_valid(n) or not is_instance_valid(player): return true
	var f := Engine.get_process_frames()
	var c: Array = _los_cache.get(n.get_instance_id(), [-99, true])
	if f - int(c[0]) < Data.BOARD_LOS_FRAMES: return bool(c[1])
	var ok := board_wall_t(player.global_position + Vector3(0, Data.BOARD_LOS_Y, 0), n.global_position + Vector3(0, Data.BOARD_LOS_Y, 0)) >= 1.0
	_los_cache[n.get_instance_id()] = [f, ok]
	return ok

## v12.46: the walls (and shut doors) a shot can't pass: the deck's boxes on a 64 m grid, built once.
const WALL_CELL := 64.0
var _wall_grid := {}
func _build_wall_grid() -> void:
	_wall_grid = {}
	for bx: Array in surf_boxes:
		var h: Node3D = bx[0]
		var bb: AABB = (h.global_transform if is_instance_valid(h) and h.is_inside_tree() else Transform3D.IDENTITY) * (bx[1] as AABB)
		for gx in range(int(floor(bb.position.x / WALL_CELL)), int(floor(bb.end.x / WALL_CELL)) + 1):
			for gz in range(int(floor(bb.position.z / WALL_CELL)), int(floor(bb.end.z / WALL_CELL)) + 1):
				var c := Vector2i(gx, gz)
				if not _wall_grid.has(c): _wall_grid[c] = []
				_wall_grid[c].append(bb)
	_wall_grid["_n"] = surf_boxes.size()

func board_wall_t(from: Vector3, to: Vector3) -> float:
	return float(board_wall_hit(from, to)[0])

static func _box_normal(bb: AABB, p: Vector3) -> Vector3:
	var d := [absf(p.x - bb.position.x), absf(p.x - bb.end.x), absf(p.y - bb.position.y), absf(p.y - bb.end.y), absf(p.z - bb.position.z), absf(p.z - bb.end.z)]
	var ns := [Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP, Vector3.FORWARD, Vector3.BACK]
	var bi := 0
	for i in 6: if d[i] < d[bi]: bi = i
	return ns[bi]

## [t, normal]: how far along from->to (0..1) the first wall or shut door is (1.0 = clear) and which way its face looks.
## Leaving every room counts as a wall.
func board_wall_hit(from: Vector3, to: Vector3) -> Array:
	if _wall_grid.is_empty() or int(_wall_grid.get("_n", -1)) != surf_boxes.size(): _build_wall_grid()
	var best := 1.0
	var bn := Vector3.ZERO
	var L := from.distance_to(to)
	if L < 0.001: return [1.0, bn]
	var seen := {}
	var steps := int(ceil(L / (WALL_CELL * 0.5))) + 1
	for i in steps + 1:
		var p := from.lerp(to, float(i) / float(steps))
		var c := Vector2i(int(floor(p.x / WALL_CELL)), int(floor(p.z / WALL_CELL)))
		if seen.has(c): continue
		seen[c] = true
		for bb: AABB in _wall_grid.get(c, []):
			var hp = bb.intersects_segment(from, to)
			if hp != null and from.distance_to(hp) / L < best:
				best = from.distance_to(hp) / L
				bn = _box_normal(bb, hp)
	for d in board_doors:
		if d.has("wreck") and not bool(d["wreck"]["cut"]):   # v13.73: the wreckage blocks sight too
			var hp3 = (d["wreck"]["box"] as AABB).intersects_segment(from, to)
			if hp3 != null and from.distance_to(hp3) / L < best:
				best = from.distance_to(hp3) / L
				bn = _box_normal(d["wreck"]["box"], hp3)
			continue
		if float(d["open"]) >= 0.8: continue
		var dh: Node3D = d["box"][0]
		var db: AABB = (dh.global_transform if is_instance_valid(dh) and dh.is_inside_tree() else Transform3D.IDENTITY) * (d["box"][1] as AABB)
		var hp2 = db.intersects_segment(from, to)
		if hp2 != null and from.distance_to(hp2) / L < best:
			best = from.distance_to(hp2) / L
			bn = _box_normal(db, hp2)
	if best >= 1.0 and Boarding.room_at(from) != "" and Boarding.room_at(to) == "":
		best = 0.999
		bn = -(to - from).normalized()
	return [best, bn]

# ---------------------------------------------------------------- v13.165 (owner: "one world, two rules", A Link to the
# Past): a station's deck is built once. CALM: you walk it as a guest; its services are signs you walk up to (each
# opens that page of the station: the bar, the shops, the mission board); security walks its rounds and leaves you be.
# Hit one of them or the crew and the SAME deck flips to the alarm: the crew run for cover, the hangar seals, the guards
# come, red lights, the services shut. Nothing new is loaded.
## v13.528 (owner: a black screen with a sad face walking the station: the phone ran out of memory with 83 guards on
## five decks): a visit keeps the `n` guards nearest where you come aboard (and every card carrier); the rest go.
func _thin_guards(n: int) -> void:
	var soldiers: Array = enemies.filter(func(e): return bool(e.get("soldier", false)) and not e.has("card") and is_instance_valid(e["node"]))
	if soldiers.size() <= n: return
	var at := Boarding.START_AT
	soldiers.sort_custom(func(a, b): return (a["node"] as Node3D).global_position.distance_squared_to(at) < (b["node"] as Node3D).global_position.distance_squared_to(at))
	for e in soldiers.slice(n):
		enemies.erase(e)
		for rk in (board.get("guards", {}) as Dictionary): ((board["guards"] as Dictionary)[rk] as Array).erase(e)
		(e["node"] as Node3D).queue_free()

const STATION_SPOTS := [["lounge", "BAR"], ["missions", "MISSION BOARD"], ["equipment", "EQUIPMENT"], ["ships", "SHIP DEALER"], ["repair", "MEDICAL BAY"], ["command", "COMMAND"], ["supplies", "SUPPLIES"], ["mechs", "MECH DEALER"]]
const SPOT_R := 34.0
var station_spots: Array = []   # {screen, label, pos, node}
func _station_spots(root: Node3D) -> void:
	station_spots = []
	var rooms: Array = []
	var fleet_deck := Boarding.INFO.has("fleet")   # v13.527: a station's own five-deck plan (walk the station)
	var start_y := Boarding.deck_y(Boarding.START_AT)
	for k in Boarding.ROOMS:
		var R: Dictionary = Boarding.ROOMS[k]
		if str(R.get("label", "")) == "CORRIDOR" or bool(R.get("hex", false)) or bool(R.get("conn", false)) or bool(R.get("flow", false)) or R.has("lift") or "lift" in str(k).to_lower(): continue
		var r: Array = R["r"]
		if fleet_deck:   # (on the deck you docked on, a room the mech walks into, not the bay itself)
			if str(k) == "sbay" or absf(minf(float(R["y"][0]), float(R["y"][1])) - start_y) > 1.0 or bool(R.get("pilot", false)): continue
			if (float(r[1]) - float(r[0])) < 60.0 or (float(r[3]) - float(r[2])) < 60.0: continue
		else:
			if Boarding.room_at(Boarding.START_AT, 4.0) == str(k) or float(r[1]) > Boarding.EXIT_X - 60.0: continue   # (not where you come in, not the hangar)
		if str(k) == "secure": continue   # (security's own office)
		rooms.append([str(k), absf((float(r[1]) - float(r[0])) * (float(r[3]) - float(r[2]))), str(R.get("label", "")).to_upper()])
	rooms.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var used := {}
	var si := 0
	var named := {"lounge": ["BAR", "LOUNGE", "CANTINA"], "missions": ["MISSION", "BRIEF", "OPERATIONS"], "equipment": ["ARMORY", "ARMOURY", "WEAPON", "EQUIP"], "ships": ["SHIPYARD", "SHIP DEAL", "DRY DOCK"], "repair": ["MEDICAL", "MED BAY", "INFIRM", "CLINIC"], "command": ["COMMAND", "BRIDGE", "CONTROL"], "supplies": ["SUPPL", "STORE", "CARGO", "MARKET"], "mechs": ["MECH"]}
	for sp in STATION_SPOTS:
		if rooms.is_empty(): break
		var rk: String = ""
		for rm in rooms:   # (v13.527: a room named for it first)
			for w in named.get(str(sp[0]), []):
				if str(rm[2]).contains(str(w)) and int(used.get(str(rm[0]), 0)) < 2:
					rk = str(rm[0])
					break
			if rk != "": break
		if rk == "":
			rk = rooms[si % rooms.size()][0]
			si += 1
		var R2: Dictionary = Boarding.ROOMS[rk]
		var r2: Array = R2["r"]
		var n_here := int(used.get(rk, 0))
		used[rk] = n_here + 1
		var sx := lerpf(float(r2[0]), float(r2[1]), 0.3 + 0.4 * float(n_here % 2))
		var fz := lerpf(float(r2[2]), float(r2[3]), 0.22 if n_here < 2 else 0.78)
		var q := Boarding.keep_in(Vector3(sx, 0, fz), 24.0)
		var at := Vector3(q.x, Boarding.floor_at(q), q.z)
		var node := Node3D.new()
		node.name = "Spot_%s" % str(sp[0])
		root.add_child(node)
		node.global_position = at
		var ring := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = SPOT_R * 0.6
		cm.bottom_radius = SPOT_R * 0.6
		cm.height = 0.6
		ring.mesh = cm
		ring.material_override = _glow_mat(Color(0.3, 1.0, 0.55))
		ring.position = Vector3(0, 0.4, 0)
		node.add_child(ring)
		var lb := Label3D.new()
		lb.text = str(sp[1])
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.font_size = 96
		lb.pixel_size = 0.09
		lb.outline_size = 18
		lb.modulate = Color(0.55, 1.0, 0.7)
		lb.position = Vector3(0, 26, 0)
		node.add_child(lb)
		station_spots.append({"screen": str(sp[0]), "label": str(sp[1]), "pos": at, "node": node, "ring": ring, "sign": lb})

## the service sign you're standing at ({} = none, or the station isn't calm)
## v13.174 (owner: "entering a hub room loads its 360"): on a station's own deck plan, a room that is a station service
## (its name) is a door into that 360 page: stand in it and ENTER comes up.
const STATION_ROOM_SCREENS := [["Main Hub", "hub", "MAIN HUB"], ["Concourse", "hub", "MAIN HUB"], ["Mission", "board", "MISSION BOARD"], ["Medical", "repair", "MEDICAL BAY"], ["Mech Dealer", "mechs", "MECH DEALER"],
	["Weapons", "equipment", "WEAPONS"], ["Supplies", "supplies", "SUPPLIES"], ["Market", "supplies", "MARKET"], ["Lounge", "lounge", "PILOTS' LOUNGE"],
	["Shipyard", "ships", "SHIPYARD"], ["Command", "faction", "COMMAND"], ["Quarters", "ship", "MY QUARTERS"]]
func spot_near() -> Dictionary:
	if boarding and bool(Boarding.INFO.get("station", false)) and stealth != "alert" and is_instance_valid(player):
		var rk := Boarding.room_at(player.global_position)
		if rk != "" and bool(Boarding.ROOMS[rk].get("conn", false)): rk = str(Boarding.ROOMS[rk].get("door_to", ""))   # (at its doorway counts: a mech can't go into a pilot room)
		if rk != "" and Boarding.ROOMS.has(rk) and bool(Boarding.ROOMS[rk].get("flow", false)) and Boarding.deck_name(Boarding.deck_y(player.global_position)) == "MAIN HUB DECK" \
				and Vector2(player.global_position.x, player.global_position.z).length() < Data.STATION_ATRIUM_R:   # v13.176: the hub's atrium is the 360 hub
			return {"screen": "hub", "label": "ENTER MAIN HUB", "pos": player.global_position}
		if rk != "" and Boarding.ROOMS.has(rk) and not bool(Boarding.ROOMS[rk].get("flow", false)):
			var lab := str(Boarding.ROOMS[rk].get("label", ""))
			for sv in STATION_ROOM_SCREENS:
				if lab.containsn(str(sv[0])) and not lab.containsn("Crew Room"): return {"screen": sv[1], "label": "ENTER %s" % sv[2], "pos": player.global_position}
		return {}
	if not boarding or str(board.get("phase", "")) != "calm" or not is_instance_valid(player): return {}
	for sp in station_spots:
		var d := Vector2(player.global_position.x - (sp["pos"] as Vector3).x, player.global_position.z - (sp["pos"] as Vector3).z).length()
		if d < SPOT_R: return sp
	return {}

## The flip (calm -> alarm), on the same deck: the nearest guard calls it (arrest: the hangar seals, red lights, every
## guard after you), the services close.
var station_alarms := 0   # (checks)
func station_alarm(e: Dictionary) -> void:
	if str(board.get("phase", "")) != "calm": return
	board["phase"] = "sneak"
	station_alarms += 1
	var g := e
	if g.is_empty() or not g.get("soldier", false):
		var bd := INF
		for o in enemies:
			if not bool(o.get("soldier", false)) or not is_instance_valid(o.get("node")): continue
			var d := (o["node"] as Node3D).global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				g = o
	for sp in station_spots:   # the services shut
		if is_instance_valid(sp["sign"]):
			(sp["sign"] as Label3D).text = "CLOSED"
			(sp["sign"] as Label3D).modulate = Color(1.0, 0.35, 0.3)
		if is_instance_valid(sp["ring"]): (sp["ring"] as MeshInstance3D).material_override = _glow_mat(Color(1.0, 0.25, 0.2))
	if not g.is_empty(): _arrest(g)
	else:
		board["phase"] = "escape"
		board["escape"] = INF
		board["alerted"] = true
		Sfx.play("alarm", -4.0)
		message.emit("ALERT! Get to your ship!")

## v12.48: someone screamed in room k (a crew member shot): in the quiet start, that room's guards come for you
func board_scream(k: String) -> void:
	if str(board.get("phase", "")) == "calm":   # v13.165: a crew member shot on a calm deck: the alarm
		station_alarm({})
		return
	if str(board.get("phase", "")) != "sneak": return
	for e in enemies:
		if bool(e.get("soldier", false)) and Boarding.room_at((e["node"] as Node3D).global_position, 8.0) == k:
			_arrest(e)
			return

## The core blew: the way you came seals, the far door opens, 90 s to the aft launch bay.
func _core_down() -> void:
	board["phase"] = "escape"
	board["escape"] = Data.FLEET_ESCAPE if board.has("fleet") else Data.BOARD_ESCAPE
	if board.has("fleet"):   # v13.89: the generator on a fleet ship: the clock runs, back to where you came aboard
		board["breakout"] = false
		_fleet_done()
		for l: OmniLight3D in _board_alarm:
			if is_instance_valid(l): l.light_color = Color(1.0, 0.2, 0.12)
		Sfx.play("explosion_big", 0.0)   # v13.522
		if fleet_exit_key() == "sbay": message.emit("GENERATOR DOWN! The ship is going up: %d seconds to get back to the %s!" % [int(Data.FLEET_ESCAPE), str(Boarding.ROOMS["sbay"]["label"])])
		return
	hit_shake = 1.2
	for d in board_doors:
		if Boarding.is_door(d, Boarding.SEAL_DOOR): d["sealed"] = true
		if Boarding.is_door(d, Boarding.ESCAPE_DOOR): d["locked"] = false
	for l: OmniLight3D in _board_alarm:
		if is_instance_valid(l): l.light_color = Color(1.0, 0.2, 0.12)   # red alarm light everywhere
	if is_instance_valid(_board_path): _board_path.visible = true
	Sfx.play("explosion_big", 0.0)   # v13.522
	message.emit("REACTOR BREACHED! The way you came is SEALED. %d seconds: follow the green lights up the belly and round to the STARBOARD LAUNCH BAY!" % int(Data.BOARD_ESCAPE))

## The objective line inside (the HUD shows it under the messages).
func board_line() -> String:
	var where: String = str((Boarding.ROOMS.get(str(board.get("room", "")), {}) as Dictionary).get("label", ""))
	if board.has("fleet"): return _fleet_line(where)
	match str(board.get("phase", "")):
		"fight":
			var core: Dictionary = board.get("core", {})
			if not bool(core.get("locked", true)): return "%s  ·  BLOW THE REACTOR" % where
			if str(board.get("room", "")) == "reactor": return "%s  ·  destroy their BOSS MECH to drop the reactor's shield" % where
			if str(board.get("room", "")) == "bridge": return "%s  ·  the bridge mech%s" % [where, " holds your BOUNTY" if (board.get("bridge", {}) as Dictionary).has("bounty") else " holds a hostage"]
			return "%s  ·  head aft and down into the belly: the REACTOR  ·  (side way up: the BRIDGE)" % where
		"escape":
			if bool(board.get("breakout", false)):   # v12.46
				if board.has("console"): return "ALERT  ·  %s  ·  HANGAR SEALED: get to the console in the SECURITY OFFICE" % where
				return "ALERT  ·  %s  ·  the hangar is open: get to YOUR SHIP" % where
			return "ESCAPE: %d s  ·  %s  ·  up the belly, round to the STARBOARD LAUNCH BAY" % [int(ceil(maxf(0.0, float(board["escape"])))), where]
		"calm":
			return "%s  ·  %s  ·  walk up to a sign (BAR, SHOPS, MISSIONS...)  ·  YOUR SHIP is in the HANGAR (east) to leave" % [str(board.get("ship", "")).to_upper(), where]
		"sneak":
			return "WANTED  ·  %s  ·  keep out of the guards' sight; find your way to YOUR SHIP in the HANGAR (east)" % where
			return "ESCAPE: %d s  ·  %s  ·  up the belly, round to the STARBOARD LAUNCH BAY" % [int(ceil(maxf(0.0, float(board["escape"])))), where]
	return "BOARDING"

# ---------------------------------------------------------------- v11.70: out of the ship, the wave waiting outside
## (owner: "I fly outside the ship, big explosion; 20 ships waiting; Command congratulates me; destroy all threats,
## receive payment"). The battleship goes up behind you; its faction's fighters close in; clear them all to be paid.
var post_wave: Dictionary = {}   # {faction, kids, pay, mission}
func start_post_wave(fac: String, ship_at: Vector3, pay: int, mission: bool) -> void:
	var pp := player.global_position
	for k in 5:   # the battleship blowing up: the big blast, and more going off across it
		blast_pending.append({"t": 0.25 * k, "at": ship_at + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.4), _rng.randfn(0, 1)) * 90.0, "size": 160.0})
	_explode(ship_at, 60.0)
	_burst_fx(ship_at, 300.0, 2.0)
	hit_shake = 1.0
	var fl: Dictionary = Data.FACTION_FLEET.get(fac, {})
	var kids: Array = []
	var lineup: Array = [str(fl.get("starfighter", "")), str(fl.get("fighter_l2", "")), str(fl.get("fighter_l3", ""))].filter(func(k): return k != "" and Data.ENEMIES.has(k))
	var c := {"fighter": lineup[0] if not lineup.is_empty() else "", "lineup": lineup, "mix": Data.FLEET_LAUNCH_MIX["battleship"]}
	for i in Data.BOARD_WAVE:
		var a := TAU * float(i) / float(Data.BOARD_WAVE)
		var at := pp + Vector3(cos(a), _rng.randf_range(-0.25, 0.25), sin(a)) * _rng.randf_range(Data.BOARD_WAVE_AT[0], Data.BOARD_WAVE_AT[1])
		var e: Dictionary = {}
		if not lineup.is_empty(): e = spawn_unit(launch_pick(c), at, pp)
		else:
			var g := spawn_mission_group(at, fac, 1, Data.PATROL_MAX_SLOT, "", -7)
			if not g.is_empty(): e = g[0]
		if e.is_empty(): continue
		e["aggro"] = true
		e["provoked"] = true
		if fac != "": e["faction"] = fac
		e["post_wave"] = true
		kids.append(e)
	post_wave = {"faction": fac, "kids": kids, "pay": pay, "mission": mission}

func _update_post_wave() -> void:
	if post_wave.is_empty(): return
	var left: int = (post_wave["kids"] as Array).filter(func(k): return enemies.has(k) and is_instance_valid(k["node"])).size()
	post_wave["left"] = left
	if left > 0: return
	var pay: int = int(post_wave["pay"])
	GS.credits += pay
	GS.kills += 1
	message.emit("COMMAND: All threats destroyed. Outstanding work, pilot. Payment sent: +%d cr." % pay)
	if bool(post_wave["mission"]) and not GS.mission.is_empty() and str(GS.mission.get("kind", "")) == "disturbance":
		Missions._pay(self, "COMMAND: the disturbance is over. %s pays %d cr." % [Missions.giver_name(GS.mission), int(GS.mission["pay"])])
	post_wave = {}

## v11.38: is this patrol ship still leaving you alone (not provoked, your standing not orange / red)?
func fleet_peaceful(e: Dictionary) -> bool:
	return e.get("fleet_patrol", false) and not e.get("provoked", false) and not Factions.hostile(str(e.get("faction", "")))

func _fleet_guard() -> void:
	for n in fleet_guard:
		if is_instance_valid(n):
			roamers.erase(n)
			extras.erase(n)
			n.queue_free()
	fleet_guard = []
	if not Data.FLEET_GUARD_ON: return   # v11.38: the real patrols (_fleet_patrols) took its place
	if not Packs.is_ready("faction_fleet"):
		if not Packs.pack_ready.is_connected(_on_fleet_pack): Packs.pack_ready.connect(_on_fleet_pack)
		return
	if surface_mode or str(sys.get("role", "")) != "capital": return
	var fl: Dictionary = Data.FACTION_FLEET.get(str(sys.get("faction", "")), {})
	if fl.is_empty(): return
	var ships: Array = [["battleship", fl["battleship"]], ["cruiser", fl["cruiser"]], ["frigate", fl["frigate"]], ["starfighter", fl.get("fighter_l2", fl["starfighter"])], ["starfighter", fl.get("fighter_l3", fl["starfighter"])]]   # (v11.68: its Level 2 and Level 3 fighters)
	var a0 := float(absi(hash(sys_id)) % 628) / 100.0
	for i in ships.size():
		var key: String = ships[i][1]
		if key == "" or not ShipFactory.has_real_model(key): continue
		var d: Dictionary = Data.ENEMIES[key]
		var n := Node3D.new()
		n.name = "%s%s" % [d["name"], "" if i < 4 else " 2"]
		n.set_meta("kind", "landmark")
		n.set_meta("info", {"id": "%s_fleet_%d" % [sys_id, i], "name": n.name, "kind": "landmark", "desc": "%s %s on patrol round the capital. Not a dock." % [str(sys.get("faction", "")), str(ships[i][0])]})
		n.set_meta("radius", float(d.get("radius", 10.0)))
		n.set_meta("roamer", true)
		n.set_meta("fleet", str(ships[i][0]))
		n.set_meta("orbit", Data.FLEET_GUARD_ORBIT)
		n.set_meta("speed", Data.FLEET_GUARD_SPEED)
		n.set_meta("side", float(Data.FLEET_GUARD_SIDE[i]))
		n.set_meta("angle", a0 - float(Data.FLEET_GUARD_GAP[i]))
		n.set_meta("centre", (sys["station"]["pos"] as Vector3))
		add_child(n)
		var m := ShipFactory.build(key)
		m.name = "FleetModel"
		n.add_child(m)
		if str(ships[i][0]) != "starfighter": _ship_box(n, m)   # v11.37: solid
		roamers.append(n)
		extras.append(n)
		fleet_guard.append(n)

func _extra_worlds_real() -> void:
	if surface_mode or not Packs.is_ready("worlds"): return
	for w in extra_worlds:
		if not is_instance_valid(w[0]) or (w[0] as MeshInstance3D).material_override is ShaderMaterial: continue
		if ResourceLoader.exists("res://assets/worlds/%s.jpg" % planet_map(w[1])[0]):
			(w[0] as MeshInstance3D).material_override = _world_material(w[1], (w[0] as MeshInstance3D).global_position)

## Swap the code-made planet texture for the real map with fixed day/night and clouds (once the pack is in).
func _planet_real() -> void:
	if planet_real or surface_mode or not is_instance_valid(planet) or not planet.has_meta("surface"): return
	var d: Dictionary = planet.get_meta("info")
	var pm := planet_map(d)
	var path := "res://assets/worlds/%s.jpg" % pm[0]
	if not (Packs.is_ready("worlds") and ResourceLoader.exists(path)): return
	var look: Array = PLANET_LOOKS.get(d["palette"], PLANET_LOOKS["terran"])
	var to_sun: Vector3 = (sun_pos - planet.global_position).normalized()
	var roll := float(absi(hash(str(d["id"]) + "roll")) % 1000) / 1000.0
	var m := _world_material(d, planet.global_position)
	(planet.get_meta("surface") as MeshInstance3D).material_override = m
	if planet.has_meta("halo"): ((planet.get_meta("halo") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("sun_dir", to_sun)
	if float(look[6]) >= 0.3 and ResourceLoader.exists("res://assets/worlds/clouds.jpg"):
		var r: float = planet.get_meta("radius")
		var cs := SphereMesh.new()
		cs.radius = r * 1.012
		cs.height = r * 2.024
		cs.radial_segments = 48
		cs.rings = 24
		planet_clouds = MeshInstance3D.new()
		planet_clouds.mesh = cs
		planet_clouds.visibility_range_end = Data.PLANET_SHELL_RANGE   # v1.9k (as the haze)
		var csh := Shader.new()
		csh.code = CLOUD_SHADER
		var cm := ShaderMaterial.new()
		cm.shader = csh
		cm.set_shader_parameter("map", load("res://assets/worlds/clouds.jpg"))
		cm.set_shader_parameter("amount", float(look[6]))
		cm.set_shader_parameter("roll", fmod(roll * 3.7, 1.0))
		cm.set_shader_parameter("sun_dir", to_sun)
		planet_clouds.material_override = cm
		planet_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		planet.add_child(planet_clouds)
	planet_real = true

## The planet docking gate: the owner's ring lying over the dock point with four arch pieces standing round it,
## feet toward the planet, so it sits on top of the atmosphere. Replaces the plain green beacon ring.
func _dock_gate() -> void:
	if dock_gate != null or surface_mode or not is_instance_valid(planet): return
	var beacon: Node3D = planet.get_node_or_null("LandingBeacon")
	if beacon == null or not rings_ready() or not ResourceLoader.exists("res://assets/structures/dock_arch.glb"): return
	var meshes: Array = []
	for path in [GATE_RING_PATH, "res://assets/structures/dock_arch.glb"]:
		var sc := (load(path) as PackedScene).instantiate()
		var found := sc.find_children("*", "MeshInstance3D", true, false)
		meshes.append((found[0] as MeshInstance3D).mesh if not found.is_empty() else null)
		sc.free()
	if meshes[0] == null or meshes[1] == null: return
	dock_gate = Node3D.new()
	dock_gate.name = "DockGate"
	beacon.add_child(dock_gate)      # the beacon faces the planet: -Z is down toward it
	var ring := MeshInstance3D.new()
	ring.mesh = meshes[0]
	ring.scale = Vector3.ONE * DOCK_RING_SCALE
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dock_gate.add_child(ring)
	for i in 4:
		var a := i * TAU / 4.0 + TAU / 8.0
		var out := Vector3(cos(a), sin(a), 0)
		var arch := MeshInstance3D.new()
		arch.mesh = meshes[1]
		arch.transform = Transform3D(Basis(Vector3(0, 0, 1).cross(out), Vector3(0, 0, 1), out).scaled(Vector3.ONE * DOCK_ARCH_SCALE), out * DOCK_ARCH_SCALE * 0.62 + Vector3(0, 0, -8))
		arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dock_gate.add_child(arch)

## v1.9b (owner: every planet gets a docking ring): a small floating platform: a round deck with a landing pad, a glowing
## rim and lamp posts, room left to build on later, and the docking ring floating over the pad. Its top faces +Y of
## `parent`.
func _platform_deck(parent: Node3D, with_ring := true) -> void:
	var deck := CylinderMesh.new()
	deck.top_radius = Data.PLATFORM_RADIUS
	deck.bottom_radius = Data.PLATFORM_RADIUS * 0.82
	deck.height = 8.0
	deck.radial_segments = 24
	deck.rings = 1
	_mesh(parent, deck, Vector3(0, -4, 0), Color(0.42, 0.45, 0.5))
	var under := CylinderMesh.new()
	under.top_radius = Data.PLATFORM_RADIUS * 0.5
	under.bottom_radius = 6.0
	under.height = 30.0
	under.radial_segments = 12
	under.rings = 1
	_mesh(parent, under, Vector3(0, -23, 0), Color(0.26, 0.28, 0.32))
	var pad := CylinderMesh.new()
	pad.top_radius = Data.PLATFORM_RADIUS * 0.45
	pad.bottom_radius = pad.top_radius
	pad.height = 0.6
	pad.radial_segments = 24
	pad.rings = 1
	_mesh(parent, pad, Vector3(0, 0.3, 0), Color(0.95, 0.75, 0.2), Vector3.ONE, Vector3.ZERO, true)
	var rim := TorusMesh.new()
	rim.inner_radius = Data.PLATFORM_RADIUS - 2.0
	rim.outer_radius = Data.PLATFORM_RADIUS + 1.0
	rim.rings = 32
	rim.ring_segments = 6
	_mesh(parent, rim, Vector3.ZERO, Color(0.3, 0.9, 1.0), Vector3.ONE, Vector3.ZERO, true)
	var post := BoxMesh.new()
	post.size = Vector3(2.5, 12.0, 2.5)
	for i in 6:
		var a := i * TAU / 6.0
		var at := Vector3(cos(a), 0, sin(a)) * (Data.PLATFORM_RADIUS - 6.0)
		_mesh(parent, post, at + Vector3(0, 6, 0), Color(0.3, 0.32, 0.36))
		_mesh(parent, SphereMesh.new(), at + Vector3(0, 13, 0), Color(0.3, 1.0, 0.6), Vector3.ONE * 2.0, Vector3.ZERO, true)
	if not with_ring: return
	var ring := TorusMesh.new()   # the docking ring standing over the pad: fly through it to dock
	ring.inner_radius = 24.0
	ring.outer_radius = 28.0
	ring.rings = 32
	ring.ring_segments = 6
	_mesh(parent, ring, Vector3(0, 40, 0), Color(0.3, 1.0, 0.6), Vector3.ONE, Vector3.ZERO, true)

## v1.9b: the planet with this id in this system (the main one or one of the others); null = not here.
func planet_node(pid: String) -> Node3D:
	if is_instance_valid(planet) and str((planet.get_meta("info", {}) as Dictionary).get("id", sys["planet"].get("id", ""))) == pid: return planet
	for x in extras:
		if is_instance_valid(x) and str((x.get_meta("info", {}) as Dictionary).get("id", "")) == pid: return x
	return planet if is_instance_valid(planet) and pid == str(sys["planet"].get("id", "")) else null

## v1.9b: a dockable platform over one of the other planets (d = its more_planets entry). Docking opens that planet's
## own board: jobs on that planet only.
func _build_platform(world: Node3D, d: Dictionary) -> void:
	var r := float(d["radius"])
	var toward: Vector3 = (station.global_position - world.global_position).normalized() if is_instance_valid(station) else Vector3.UP
	var pl := Node3D.new()
	pl.name = "%s Dock" % d["name"]
	world.add_child(pl)
	pl.global_position = world.global_position + toward * (r + Data.PLATFORM_ALT)
	pl.global_basis = Basis.IDENTITY   # the deck floats level: fly down through the ring onto the pad
	pl.set_meta("kind", "platform")
	pl.set_meta("radius", Data.PLATFORM_RADIUS)
	pl.set_meta("info", {"id": str(d["id"]), "name": pl.name, "kind": "planet", "planet": str(d["id"]),
		"desc": "Docking platform over %s. Jobs here are on %s." % [d["name"], d["name"]]})
	_platform_deck(pl)
	platforms.append(pl)

func _planet_texture(palette: String, seed_text := "") -> ImageTexture:
	var w := 512
	var h := 256
	var look: Array = PLANET_LOOKS.get(palette, PLANET_LOOKS["terran"])
	var key := palette if seed_text == "" else seed_text      # hand-made planets keep their old look
	var n := FastNoiseLite.new()
	n.seed = hash(key)
	n.frequency = 0.012
	n.fractal_octaves = 4
	var clouds := FastNoiseLite.new()
	clouds.seed = hash(key) + 7
	clouds.frequency = 0.03
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var deep: Color = look[0]
	var shallow: Color = look[1]
	var land: Color = look[2]
	var high: Color = look[3]
	var sea: float = look[4]
	var banded: bool = palette == "gas"
	for y in h:
		var lat := (float(y) / h - 0.5) * PI
		for x in w:
			var lon := float(x) / w * TAU
			var p := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon)) * 180.0
			var v := n.get_noise_3dv(p)
			var c: Color
			if banded:      # gas giant: colour bands by latitude, stirred a little
				var b := sin(lat * 9.0 + v * 2.5) * 0.5 + 0.5
				c = deep.lerp(shallow, b).lerp(high, clampf(v * 1.5, 0.0, 0.6))
			elif v < sea: c = deep.lerp(shallow, clampf((v + 0.5) / 0.45, 0.0, 1.0))
			else: c = land.lerp(high, clampf((v - maxf(sea, -0.3)) * 2.2, 0.0, 1.0))
			if look[5] and absf(lat) > 1.25: c = c.lerp(Color(0.92, 0.95, 1.0), 0.8)
			var cl := clouds.get_noise_3dv(p)
			if float(look[6]) > 0.0 and cl > 0.15: c = c.lerp(Color(1, 1, 1), clampf((cl - 0.15) * 2.2, 0.0, float(look[6])))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _build_planet(d: Dictionary) -> void:
	planet = Node3D.new()
	planet.name = d["name"]
	planet.position = d["pos"]
	planet.set_meta("kind", "planet")
	planet.set_meta("info", d)
	var r: float = d["radius"]
	planet.set_meta("radius", r)
	add_child(planet)
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 72
	sm.rings = 36
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _planet_texture(d["palette"], d["id"] if sys.get("generated", false) else "")
	m.roughness = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.add_child(mi)
	planet.set_meta("surface", mi)
	# atmosphere rim
	var atm := MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = r * 1.035   # a thin haze past the edge (it was 1.12: a glass ball)
	am.height = r * 2.07
	am.radial_segments = 48
	am.rings = 24
	atm.mesh = am
	var sh := Shader.new()
	sh.code = HALO_SHADER
	var sm2 := ShaderMaterial.new()
	sm2.shader = sh
	sm2.set_shader_parameter("tint", PLANET_LOOKS.get(d["palette"], PLANET_LOOKS["jungle"])[7])
	atm.material_override = sm2
	sm2.set_shader_parameter("sun_dir", (sun_pos - planet.global_position).normalized() if sun_pos != Vector3.INF else Vector3(0, 0, 1))
	atm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	atm.visibility_range_end = Data.PLANET_SHELL_RANGE   # v1.9k: thin shells fight the surface for depth far away (the flicker)
	planet.add_child(atm)
	planet.set_meta("halo", atm)
	# landing beacon ring at the dock point
	var beacon := Node3D.new()
	beacon.name = "LandingBeacon"
	planet.add_child(beacon)
	var tor := TorusMesh.new()
	tor.inner_radius = 26.0
	tor.outer_radius = 29.0
	tor.rings = 32
	tor.ring_segments = 6
	var bm := _mesh(beacon, tor, Vector3.ZERO, Color(0.3, 1.0, 0.6), Vector3.ONE, Vector3(90, 0, 0), true)
	bm.set_meta("blink", 0.0)
	var dp := dock_point(planet)
	beacon.global_position = dp
	beacon.look_at(planet.global_position, Vector3.UP)
	var deck := Node3D.new()   # v1.9b: the main planet's ring floats on a platform too
	deck.name = "DockPlatform"
	beacon.add_child(deck)
	deck.transform = Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3(0, 0, -30))   # deck top faces away from the planet, 30 m under the ring
	_platform_deck(deck, false)   # (the docking gate is its ring)
	_planet_real()
	_dock_gate()
	# placeholders are built a moment after arrival, so they never add to the load hitch of a jump
	get_tree().create_timer(Data.PH_BUILD_DELAY).timeout.connect(_build_extras)
	if not Packs.pack_ready.is_connected(_on_world_pack): Packs.pack_ready.connect(_on_world_pack)
	Packs.request("worlds")
	for rp in Data.RING_PACKS: Packs.request(rp)   # v1.9r: the jump gate ring and the dock arch come first (small), not last with the stations

func _on_world_pack(pk: String) -> void:
	if pk == "worlds":
		_planet_real()
		_extra_worlds_real()
	if pk == "structures" or pk in Data.RING_PACKS: _dock_gate()

func dock_point(n: Node3D) -> Vector3:
	if n.get_meta("kind", "") == "waypoint": return n.global_position
	if surface_mode and n == station: return station.global_position + Vector3(0, 90, 160)
	if n == planet:
		var toward: Vector3 = (station.global_position - planet.global_position).normalized()
		return planet.global_position + toward * (float(planet.get_meta("radius")) + 60.0)
	if n.get_meta("kind", "") == "platform": return n.global_position + n.global_basis.y * 40.0   # v1.9b: through its ring
	if n.has_meta("dock"): return n.global_position + Vector3(0, 0, float(n.get_meta("radius")) + 60.0)   # v1.9d: in front of its hull
	return n.global_position + Vector3(0, 0, maxf(150.0, _front_z(n) + 60.0))   # v10.6: in front of the (bigger) hull

## v10.6 (owner: stations twice the size): how far a station's model box reaches out of its front (+Z), cached.
func _front_z(n: Node3D) -> float:
	if not n.has_meta("box_aabb") or not n.has_meta("box_holder"): return 0.0
	var hd: Node3D = n.get_meta("box_holder")
	if not is_instance_valid(hd): return 0.0
	if n.has_meta("front_z"): return float(n.get_meta("front_z"))
	var bb: AABB = n.get_meta("box_aabb")
	var xf := n.global_transform.affine_inverse() * hd.global_transform
	var z := 0.0
	for i in 8: z = maxf(z, (xf * bb.get_endpoint(i)).z)
	n.set_meta("front_z", z)
	return z

func _build_gate(d: Dictionary) -> void:
	var g := Node3D.new()
	g.name = d["name"]
	g.position = d["pos"]
	g.set_meta("kind", "gate")
	g.set_meta("info", d)
	g.set_meta("radius", 55.0)
	add_child(g)
	gates.append(g)
	# face the gate toward the system centre so arrivals come out facing inward
	var inward: Vector3 = (Vector3(0, 0, -1200) - g.position)
	if inward.length() < 10.0: inward = Vector3(0, 0, -1)
	g.look_at(g.position - inward.normalized(), Vector3.UP)
	g.scale = Vector3.ONE * Data.GATE_GROW   # v11.89 (owner): every gate 2x (ring, hole or star, and all its parts)
	g.set_meta("radius", 55.0 * Data.GATE_GROW)
	var standin := Node3D.new()
	g.add_child(standin)
	g.set_meta("standin", standin)
	if str(d.get("gkind", "")) == "warp":   # v1.9z (owner): a warp gate is a Freelancer-style hole in space, no ring
		g.set_meta("hole", true)
		gate_portals.append(_warp_hole(g))
		return
	if str(d.get("gkind", "")) == "rift":   # v10.9: a six-pointed star; v12.83 (owner's picture): a swirling whirlpool
		gate_portals.append(_rift_whirlpool(g, d))
		return
	var ring := TorusMesh.new()
	ring.inner_radius = 44.0
	ring.outer_radius = 52.0
	ring.rings = 48
	ring.ring_segments = 8
	_mesh(standin, ring, Vector3.ZERO, Color(0.55, 0.6, 0.7), Vector3.ONE, Vector3(90, 0, 0))
	var box := BoxMesh.new()
	for i in 6:
		var a := i * TAU / 6.0
		_mesh(standin, box, Vector3(cos(a) * 56, sin(a) * 56, 0), Color(0.3, 0.33, 0.4), Vector3(10, 10, 16), Vector3(0, 0, rad_to_deg(a)))
		_mesh(standin, box, Vector3(cos(a) * 56, sin(a) * 56, 8.5), Color(0.3, 0.85, 1.0), Vector3(4, 4, 1), Vector3.ZERO, true)
	var portal := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 44.0
	disc.bottom_radius = 44.0
	disc.height = 0.5
	disc.radial_segments = 40
	portal.mesh = disc
	portal.rotation_degrees = Vector3(90, 0, 0)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# portal colour tells the gate type: the old cyan for hand-made gates, green jump, blue warp, purple rift
	var pc := Color(0.35, 0.8, 1.0)
	if (d["id"] as String).contains("_gate_"): pc = SystemBuilder.GATE_KINDS[d.get("gkind", "jump")][1]
	pm.albedo_texture = _radial_texture(pc, 0.0)
	pm.albedo_color = Color(1, 1, 1, 0.55)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	portal.material_override = pm
	g.add_child(portal)
	gate_portals.append(portal)

## v10.9 (owner: "the rift gate: a six-sided star; electricity lighting it up round the edge; inside it a real rip, a
## cut-out: when you look in through that window there's a whole other dimension, but from outside you see nothing of
## it; the electricity boils up between two points, bows out, breaks at the top of its middle, and another starts").
## A hexagram frame (its own shape, not a ring), a star-shaped window that shows another sky by the way you look into
## it (it moves like a real window, not a picture on a card), and bolts that grow, bow and snap between the points.
const RIFT_WINDOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_opaque;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 sky_a : source_color = vec3(0.05, 0.35, 0.32);
uniform vec3 sky_b : source_color = vec3(0.55, 1.0, 0.75);
uniform vec3 rim_col : source_color = vec3(0.85, 0.55, 1.0);
uniform float cloth = 5.0;   // v11.7 (owner: "just a sheet, moving like fabric"): how far the sheet ripples (m)
varying vec3 wpos;
varying float crest;
void vertex() {
	float t = TIME;
	vec2 q = VERTEX.xy;
	float r = UV.x;
	float w = sin(q.x * 0.07 + t * 1.3) * cos(q.y * 0.06 - t * 1.05) + 0.6 * sin((q.x + q.y) * 0.11 + t * 2.1)
		+ 0.35 * sin(length(q) * 0.16 - t * 2.7) + 0.25 * sin(q.y * 0.21 + t * 3.3);
	VERTEX.z += w * cloth * (0.3 + 0.7 * r);
	float ang = atan(q.y, q.x);
	VERTEX.xy *= 1.0 + r * r * (0.035 * sin(ang * 7.0 + t * 3.1) + 0.02 * sin(ang * 13.0 - t * 4.7));   // the loose edge flutters
	crest = w;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void fragment() {
	vec3 d = normalize(wpos - CAMERA_POSITION_WORLD);
	vec2 e = vec2(atan(d.z, d.x) / 6.2832 + 0.5, acos(clamp(d.y, -1.0, 1.0)) / 3.1416);
	float t = TIME;
	float n1 = texture(noise, e * vec2(2.0, 1.0) + vec2(t * 0.004, 0.0)).r;
	float n2 = texture(noise, e * vec2(5.0, 2.5) - vec2(t * 0.007, t * 0.003)).r;
	vec3 c = mix(sky_a * 0.35, sky_b, smoothstep(0.45, 0.85, n1 * 0.65 + n2 * 0.5));
	c += sky_b * pow(smoothstep(0.55, 1.0, n2), 4.0) * 0.8;
	vec3 cell = floor(d * 160.0);
	float st = step(0.985, hash(cell));
	c += vec3(0.9, 1.0, 0.95) * st * (0.6 + 0.4 * sin(t * 3.0 + hash(cell + 1.0) * 30.0));
	float rim = pow(clamp(UV.x, 0.0, 1.0), 6.0);   // UV.x: 0 at the middle, 1 at the star's edge
	float flick = 0.7 + 0.3 * sin(t * 13.0 + UV.y * 40.0) * sin(t * 7.0);
	c *= 0.82 + 0.22 * crest;   // the folds catch the light
	ALBEDO = mix(c, rim_col * 1.9, rim * flick);
}
"""
const RIFT_BOLT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 col : source_color = vec3(0.75, 0.6, 1.0);
uniform float offset = 0.0;
uniform float rate = 0.45;
void fragment() {
	float t = TIME * rate + offset;
	float ph = fract(t);
	float cyc = floor(t);
	float x = UV.x;
	float y = 1.0 - UV.y;                       // 0 on the chord between the two points, up = bowing out
	float bow = smoothstep(0.0, 0.75, ph) * 0.8; // it boils up ...
	float jag = (texture(noise, vec2(x * 3.0 + cyc * 0.37, TIME * 2.3)).r - 0.5) * 0.22 + (texture(noise, vec2(x * 11.0 - cyc, TIME * 5.0)).r - 0.5) * 0.08;
	float yb = bow * sin(3.1416 * x) + jag * sin(3.1416 * x) + 0.04;
	float dist = abs(y - yb);
	float core = exp(-pow(dist / 0.018, 2.0));
	float glow = exp(-dist / 0.09);
	float gap = smoothstep(0.78, 1.0, ph) * 0.5;   // ... and snaps at the top of its middle
	float open = smoothstep(gap - 0.02, gap + 0.02, abs(x - 0.5));
	float a = (core + glow * 0.45) * open * smoothstep(0.0, 0.05, ph) * (1.0 - smoothstep(0.96, 1.0, ph));
	a *= smoothstep(0.0, 0.04, x) * smoothstep(1.0, 0.96, x);
	ALBEDO = mix(col, vec3(1.0), core * 0.7) * a * 2.2;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
## v12.87 (owner: "the swirl looks so fast ... like a rip in the fabric of space and time; not just a tear in the sky, it
## has to slowly move and not just rotating; magical, a lot bigger; like Pacific Rim, red light shining through it"):
## a tall tear in space. Its lips flow slowly like something alive (two layers of noise drifting different ways, no
## turning), it breathes, red-orange light pours out of it in slow rays, cracks crawl out through space round it, and
## deep inside, past streams of light sliding slowly in, is the other world's sky.
const RIFT_POOL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D sky : source_color, filter_linear, repeat_enable;
uniform float has_sky = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.22, 0.06);
uniform vec3 blood : source_color = vec3(0.8, 0.05, 0.07);
uniform float depth = 300.0;
varying vec3 wpos;
float half_w(float y, float t) {   // half the tear's width at height y (-1 .. 1); it breathes slowly
	return 0.34 * pow(max(1.0 - y * y, 0.0), 0.8) * (1.0 + 0.06 * sin(t * 0.33) + 0.03 * sin(t * 0.71 + y * 3.0));
}
void vertex() {
	vec2 q = UV * 2.0 - 1.0;
	float s = abs(q.x) / max(half_w(q.y, TIME), 0.002);
	VERTEX.z -= depth * pow(clamp(1.0 - s, 0.0, 1.0), 0.55) * pow(max(1.0 - q.y * q.y, 0.0), 0.4);   // its throat sinks away
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float t = TIME;
	// slow, living flow: two noise layers drifting different ways bend the whole shape (nothing turns round)
	vec2 w1 = vec2(texture(noise, q * 0.55 + vec2(t * 0.006, -t * 0.004)).r, texture(noise, q * 0.55 + vec2(0.37 - t * 0.005, 0.11 + t * 0.007)).r) - 0.5;
	vec2 w2 = vec2(texture(noise, q * 1.6 + vec2(-t * 0.009, t * 0.006) + 0.5).r, texture(noise, q * 1.6 + vec2(t * 0.008, 0.73 - t * 0.005)).r) - 0.5;
	vec2 wq = q + w1 * 0.2 + w2 * 0.06;
	float W = half_w(wq.y, t);
	float s = abs(wq.x) / max(W, 0.002);   // 0 = the middle, 1 = the lips
	float lipn = texture(noise, vec2(wq.y * 1.3 + (wq.x > 0.0 ? 0.0 : 0.5), t * 0.008)).r;
	float lip = 1.0 + (lipn - 0.5) * 0.45;
	// the other world, seen in through the tear by the way you look in
	vec3 d = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 dl = normalize((inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz);
	vec2 e = vec2(atan(dl.x, -dl.z) / 6.2832 + 0.5, acos(clamp(dl.y, -1.0, 1.0)) / 3.1416);
	vec3 other = has_sky > 0.5 ? texture(sky, e).rgb * 1.1 : mix(vec3(0.03, 0.01, 0.02), blood, texture(noise, e * 3.0).r);
	// streams of light sliding slowly in toward the deep
	float f1 = texture(noise, vec2(s * 1.1 + t * 0.018, wq.y * 0.9 + t * 0.002)).r;
	float f2 = texture(noise, vec2(s * 2.6 + t * 0.03 + 0.4, wq.y * 2.2 - t * 0.003)).r;
	float stream = smoothstep(0.5, 0.85, f1 * 0.6 + f2 * 0.5);
	float beat = 0.85 + 0.15 * sin(t * 0.55);
	float sr = s / lip;
	vec3 inside = mix(other * vec3(1.15, 0.85, 0.8), hot * 1.5 * beat, smoothstep(0.55, 1.0, sr));
	inside += hot * stream * 0.8 * smoothstep(0.35, 0.95, sr) + vec3(1.0, 0.6, 0.4) * pow(stream, 3.0) * 0.4 * sr;
	// outside the lips: a white-hot rim, then torn space glowing red, cracks crawling out, and slow rays of light
	float o = max(s - lip, 0.0);
	float rim = exp(-o * 9.0);
	float cr1 = 1.0 - abs(texture(noise, wq * vec2(2.2, 1.4) + vec2(t * 0.004, -t * 0.003)).r * 2.0 - 1.0);
	float cr2 = 1.0 - abs(texture(noise, wq * vec2(5.0, 3.0) + vec2(0.3, t * 0.006)).r * 2.0 - 1.0);
	float cracks = (pow(smoothstep(0.9, 1.0, cr1), 2.0) + pow(smoothstep(0.93, 1.0, cr2), 2.0) * 0.6) * exp(-o * 0.7);
	float ang = atan(wq.y * 0.45, wq.x);
	float rays = pow(texture(noise, vec2(ang * 0.8, t * 0.006)).r, 3.5) * 2.2 * exp(-o * 0.6);
	float haze = exp(-o * 1.6);
	vec3 outc = mix(blood * 0.6, hot, haze) * (haze * 0.5 + rays * 0.6) + vec3(1.0, 0.55, 0.35) * rim * 1.2 + hot * cracks * 1.3;
	float oa = clamp(haze * 0.45 + rays * 0.35 + rim + cracks, 0.0, 1.0);
	float inner = 1.0 - smoothstep(lip - 0.05, lip, s);
	vec3 c = mix(outc, inside, inner);
	float a = mix(oa, 1.0, inner);
	a *= 1.0 - smoothstep(0.7, 1.0, max(abs(q.x), abs(q.y)));   // (the square it is drawn on never shows)
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
func _rift_whirlpool(g: Node3D, d: Dictionary) -> MeshInstance3D:
	var R: float = Data.RIFT_POOL_R
	if _rift_noise == null:
		var fn := FastNoiseLite.new(); fn.seed = 77; fn.frequency = 0.02; fn.fractal_octaves = 4
		_rift_noise = ImageTexture.create_from_image(fn.get_seamless_image(256, 256))
	var st := SurfaceTool.new()   # a fine sheet (UV 0..1 across and up) so its throat can sink back smoothly
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 96
	var NY := 72
	for j in NY:
		for i in NX:
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				var u: float = float(q[idx][0]) / NX
				var v: float = float(q[idx][1]) / NY
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3((u * 2.0 - 1.0) * R, (v * 2.0 - 1.0) * R * 1.1, 0.0))
	var mi := MeshInstance3D.new()
	mi.name = "RiftWhirlpool"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RIFT_POOL_SHADER
	sm.shader = sh
	sm.set_shader_parameter("noise", _rift_noise)
	sm.set_shader_parameter("depth", R * 0.6)
	var other_sys := str(d.get("to", ""))   # the other side's sky (its space panorama, when it is here)
	var sp := "res://assets/skies/%s.jpg" % other_sys
	if Data.CORE_SYSTEMS.has(other_sys): sp = "res://assets/sky/%s.jpg" % other_sys
	if ResourceLoader.exists(sp):
		sm.set_shader_parameter("sky", load(sp))
		sm.set_shader_parameter("has_sky", 1.0)
	mi.material_override = sm
	mi.extra_cull_margin = R
	g.add_child(mi)
	var mist := CPUParticles3D.new()   # embers drifting slowly out of the tear
	mist.name = "RiftEmbers"
	mist.amount = 120
	mist.lifetime = 14.0
	mist.preprocess = 14.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(R * 0.22, R * 0.9, R * 0.1)
	mist.direction = Vector3(0, 0, 1)
	mist.spread = 70.0
	mist.initial_velocity_min = R * 0.004
	mist.initial_velocity_max = R * 0.02
	mist.gravity = Vector3.ZERO
	mist.scale_amount_min = 0.4
	mist.scale_amount_max = 1.4
	var mq := QuadMesh.new(); mq.size = Vector2(R * 0.035, R * 0.035)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mmat.vertex_color_use_as_albedo = true
	mmat.albedo_texture = _cloud_texture(Color(1, 1, 1), 91)
	mmat.fog_enabled = false
	mq.material = mmat
	mist.mesh = mq
	var mr := Gradient.new()
	mr.set_color(0, Color(1.0, 0.7, 0.3, 0.0))
	mr.add_point(0.2, Color(1.0, 0.55, 0.2, 0.9))
	mr.set_color(mr.get_point_count() - 1, Color(0.7, 0.05, 0.05, 0.0))
	mist.color_ramp = mr
	g.add_child(mist)
	_rift_nebula(g, R)
	var lamp := OmniLight3D.new()   # its red light falls on everything round it, slowly brighter and dimmer
	lamp.name = "RiftGlow"
	lamp.light_color = Color(1.0, 0.35, 0.15)
	lamp.light_energy = 4.0
	lamp.omni_range = R * 4.0
	lamp.position = Vector3(0, 0, R * 0.3)
	g.add_child(lamp)
	var lt := lamp.create_tween().set_loops()
	lt.tween_property(lamp, "light_energy", 6.0, 4.0).set_trans(Tween.TRANS_SINE)
	lt.tween_property(lamp, "light_energy", 3.0, 5.0).set_trans(Tween.TRANS_SINE)
	g.set_meta("radius", R * Data.GATE_GROW)
	g.set_meta("rift_pool", true)
	return mi

## v12.86 (owner: "clouds, little cloud particles around it; a little nebula around it, so it's more mysterious to find,
## with lightning"): the whirlpool hides in its own small nebula: big soft purple-blue clouds all round it (you see the
## glow before the gate), little cloud wisps drifting through, and lightning flickering inside the clouds, with flashes
func _rift_nebula(g: Node3D, R: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(g.name) + "neb")
	var neb := Node3D.new()
	neb.name = "RiftNebula"
	g.add_child(neb)
	var tex := _cloud_texture(Color(1, 1, 1), 91)
	var cols := [Color(0.55, 0.06, 0.1), Color(0.75, 0.18, 0.08), Color(0.4, 0.05, 0.25), Color(0.85, 0.3, 0.12)]   # v12.87: the breach's blood red and ember
	for i in 48:   # the nebula: a shell of big soft clouds, thicker behind and to the sides
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var sz := rng.randf_range(1.1, 2.4) * R
		qm.size = Vector2(sz, sz)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = tex
		m.albedo_color = Color((cols[rng.randi() % cols.size()] as Color) * 1.25, rng.randf_range(0.3, 0.55))
		m.disable_receive_shadows = true
		m.fog_enabled = false
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dir := Vector3(rng.randfn(0, 1), rng.randfn(0, 1), rng.randfn(0, 0.6) - 0.35).normalized()
		q.position = dir * rng.randf_range(1.0, 2.3) * R
		neb.add_child(q)
	var wisps := CPUParticles3D.new()   # little clouds drifting round it
	wisps.name = "RiftWisps"
	wisps.amount = 90
	wisps.lifetime = 12.0
	wisps.preprocess = 12.0
	wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	wisps.emission_sphere_radius = R * 1.9
	wisps.spread = 180.0
	wisps.initial_velocity_min = R * 0.005
	wisps.initial_velocity_max = R * 0.03
	wisps.gravity = Vector3.ZERO
	wisps.orbit_velocity_min = 0.01
	wisps.orbit_velocity_max = 0.015
	wisps.scale_amount_min = 0.5
	wisps.scale_amount_max = 1.5
	var wq := QuadMesh.new(); wq.size = Vector2(R * 0.16, R * 0.16)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	wm.vertex_color_use_as_albedo = true
	wm.albedo_texture = tex
	wm.fog_enabled = false
	wq.material = wm
	wisps.mesh = wq
	var wr := Gradient.new()
	wr.set_color(0, Color(1.0, 0.5, 0.35, 0.0))
	wr.add_point(0.4, Color(0.9, 0.35, 0.3, 0.4))
	wr.set_color(wr.get_point_count() - 1, Color(0.5, 0.08, 0.12, 0.0))
	wisps.color_ramp = wr
	g.add_child(wisps)
	var bsh := Shader.new(); bsh.code = RIFT_BOLT_SHADER   # lightning inside the clouds
	for i in 10:
		var dir2 := Vector3(rng.randfn(0, 1), rng.randfn(0, 1), rng.randfn(0, 0.6) - 0.2).normalized()
		var bq := QuadMesh.new()
		bq.size = Vector2(rng.randf_range(0.5, 0.9) * R, rng.randf_range(0.18, 0.3) * R)
		var bm := MeshInstance3D.new()
		bm.name = "RiftCloudBolt%d" % i
		bm.mesh = bq
		var x := dir2.cross(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized()).normalized()
		bm.transform = Transform3D(Basis(x, dir2.cross(x), dir2), dir2 * rng.randf_range(1.0, 1.8) * R)
		var mm := ShaderMaterial.new(); mm.shader = bsh
		mm.set_shader_parameter("noise", _rift_noise)
		mm.set_shader_parameter("col", Color(1.0, 0.55, 0.3) if i % 2 == 0 else Color(1.0, 0.3, 0.35))
		mm.set_shader_parameter("offset", float(i) * 0.53)
		mm.set_shader_parameter("rate", 0.18 + 0.03 * float(i % 4))
		bm.material_override = mm
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		neb.add_child(bm)
	var flash := OmniLight3D.new()   # the clouds light up with the strikes
	flash.name = "RiftFlash"
	flash.light_color = Color(1.0, 0.5, 0.3)
	flash.light_energy = 0.0
	flash.omni_range = R * 4.5
	flash.position = Vector3(0, R * 0.6, -R * 0.4)
	neb.add_child(flash)
	var tw := flash.create_tween().set_loops()
	for k in 4:
		tw.tween_interval(rng.randf_range(0.6, 2.4))
		tw.tween_property(flash, "light_energy", rng.randf_range(4.0, 9.0), 0.05)
		tw.tween_property(flash, "light_energy", 0.0, rng.randf_range(0.15, 0.4))

static var _rift_noise: ImageTexture
func _rift_star(g: Node3D) -> MeshInstance3D:
	var R: float = Data.RIFT_STAR_R
	var ri: float = R / sqrt(3.0)
	var pts: Array = []   # the hexagram outline: 6 points, 6 inner corners
	for i in 12:
		var a := PI * 0.5 + i * TAU / 12.0
		var rr: float = R if i % 2 == 0 else ri
		pts.append(Vector3(cos(a) * rr, sin(a) * rr, 0.0))
	if _rift_noise == null:
		var fn := FastNoiseLite.new(); fn.seed = 77; fn.frequency = 0.02; fn.fractal_octaves = 4
		_rift_noise = ImageTexture.create_from_image(fn.get_seamless_image(256, 256))
	# the window: a star-shaped fan (UV.x = 0 middle .. 1 edge)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NR := 12   # v11.7: a fine grid, so the sheet can ripple like cloth
	var NM := 6
	for i in 12:
		var a: Vector3 = pts[i]; var b: Vector3 = pts[(i + 1) % 12]
		for ri2 in NR:
			for mj in NM:
				var quad: Array = []
				for c2 in [[ri2, mj], [ri2 + 1, mj], [ri2 + 1, mj + 1], [ri2, mj + 1]]:
					var rr2: float = float(c2[0]) / NR
					var mm2: float = float(c2[1]) / NM
					quad.append([a.lerp(b, mm2) * rr2, Vector2(rr2, (float(i) + mm2) / 12.0)])
				for tri in [[0, 1, 2], [0, 2, 3]]:
					for vi in tri:
						st.set_uv(quad[vi][1]); st.add_vertex(quad[vi][0])
	var win := MeshInstance3D.new()
	win.name = "RiftWindow"
	win.mesh = st.commit()
	var sh := Shader.new(); sh.code = RIFT_WINDOW_SHADER
	var wm := ShaderMaterial.new(); wm.shader = sh
	wm.set_shader_parameter("noise", _rift_noise)
	wm.set_shader_parameter("rim_col", Data.RIFT_STAR_GLOW)
	wm.set_shader_parameter("cloth", Data.RIFT_CLOTH)
	win.material_override = wm
	win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(win)
	# v11.7 (owner): no frame round it any more: just the sheet
	# the bolts: point to point round the star, each on its own clock (boil up, bow, snap, start again)
	var bsh := Shader.new(); bsh.code = RIFT_BOLT_SHADER
	for i in 12:
		var a: Vector3 = pts[i]; var b: Vector3 = pts[(i + 2) % 12] if i % 2 == 0 else pts[(i + 1) % 12]
		if i % 2 == 1: continue   # outer point to outer point (6 bolts round the outside)
		var L: float = a.distance_to(b)
		var mid: Vector3 = (a + b) * 0.5
		var outward: Vector3 = mid.normalized()
		var H: float = L * Data.RIFT_BOLT_BOW
		var q := QuadMesh.new(); q.size = Vector2(L, H)
		var bm := MeshInstance3D.new()
		bm.name = "RiftBolt%d" % (i / 2)
		bm.mesh = q
		var along: Vector3 = (b - a).normalized()
		bm.transform = Transform3D(Basis(along, outward, along.cross(outward)), mid + outward * H * 0.5)
		var mm := ShaderMaterial.new(); mm.shader = bsh
		mm.set_shader_parameter("noise", _rift_noise)
		mm.set_shader_parameter("col", Data.RIFT_STAR_GLOW)
		mm.set_shader_parameter("offset", float(i) * 0.37)
		mm.set_shader_parameter("rate", Data.RIFT_BOLT_RATE * (0.8 + 0.08 * float(i % 5)))
		bm.material_override = mm
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(bm)
	# v11.7 (owner: "more sparks"): a second set of arcs, bowing further out and faster, on their own clocks
	for i in 6:
		var a: Vector3 = pts[i * 2]; var b: Vector3 = pts[(i * 2 + 2) % 12]
		var L: float = a.distance_to(b)
		var mid: Vector3 = (a + b) * 0.5
		var outward: Vector3 = mid.normalized()
		var H: float = L * Data.RIFT_BOLT_BOW * 1.5
		var q := QuadMesh.new(); q.size = Vector2(L * 1.05, H)
		var bm := MeshInstance3D.new()
		bm.name = "RiftArc%d" % i
		bm.mesh = q
		var along: Vector3 = (b - a).normalized()
		bm.transform = Transform3D(Basis(along, outward, along.cross(outward)), mid + outward * H * 0.5 + Vector3(0, 0, 1.5))
		var mm := ShaderMaterial.new(); mm.shader = bsh
		mm.set_shader_parameter("noise", _rift_noise)
		mm.set_shader_parameter("col", Data.RIFT_STAR_GLOW.lerp(Color(0.6, 0.85, 1.0), 0.5))
		mm.set_shader_parameter("offset", float(i) * 0.61 + 0.5)
		mm.set_shader_parameter("rate", Data.RIFT_BOLT_RATE * 1.6)
		bm.material_override = mm
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(bm)
	# sparks thrown off the sheet's edge
	var edge := PackedVector3Array()
	for i in 12:
		for k in 5: edge.append((pts[i] as Vector3).lerp(pts[(i + 1) % 12], k / 5.0))
	var sp := CPUParticles3D.new()
	sp.name = "RiftSparks"
	sp.amount = Data.RIFT_SPARKS
	sp.lifetime = 0.9
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	sp.emission_points = edge
	sp.direction = Vector3(0, 0, 1)
	sp.spread = 180.0
	sp.initial_velocity_min = 6.0
	sp.initial_velocity_max = 28.0
	sp.gravity = Vector3.ZERO
	sp.damping_min = 4.0
	sp.damping_max = 10.0
	sp.scale_amount_min = 0.6
	sp.scale_amount_max = 1.6
	var sq := QuadMesh.new(); sq.size = Vector2(1.2, 1.2)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.albedo_texture = _radial_texture(Color(1, 1, 1), 0.6)
	sq.material = smat
	sp.mesh = sq
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 1.0, 1.0))
	ramp.set_color(1, Color(Data.RIFT_STAR_GLOW, 0.0))
	sp.color_ramp = ramp
	g.add_child(sp)
	# v11.7 (owner: "more cloud"): slow purple clouds boiling round it
	var mist := CPUParticles3D.new()
	mist.name = "RiftMist"
	mist.amount = Data.RIFT_MIST_PUFFS
	mist.lifetime = 9.0
	mist.preprocess = 9.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = R * 1.25
	mist.direction = Vector3(0, 0, 1)
	mist.spread = 180.0
	mist.initial_velocity_min = 1.0
	mist.initial_velocity_max = 5.0
	mist.gravity = Vector3.ZERO
	mist.angular_velocity_min = -8.0
	mist.angular_velocity_max = 8.0
	mist.scale_amount_min = 0.7
	mist.scale_amount_max = 1.6
	var mq := QuadMesh.new(); mq.size = Vector2(R * 0.9, R * 0.9)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mmat.vertex_color_use_as_albedo = true
	mmat.albedo_texture = _cloud_texture(Color(1, 1, 1), 91)
	mmat.disable_receive_shadows = true
	mq.material = mmat
	mist.mesh = mq
	var mr := Gradient.new()
	mr.set_color(0, Color(Data.RIFT_CLOUD, 0.0))
	mr.add_point(0.3, Color(Data.RIFT_CLOUD.lightened(0.2), 0.42))
	mr.add_point(0.75, Color(Data.RIFT_STAR_GLOW, 0.3))
	mr.set_color(mr.get_point_count() - 1, Color(Data.RIFT_CLOUD, 0.0))
	mist.color_ramp = mr
	g.add_child(mist)
	var lamp := OmniLight3D.new()
	lamp.light_color = Data.RIFT_STAR_GLOW
	lamp.light_energy = 3.0
	lamp.omni_range = R * 4.0
	g.add_child(lamp)
	g.set_meta("rift_star", true)
	return win

## v1.9z (owner: "make the warp gates like Freelancer's"): a hole in space, not a ring. A ragged, shifting opening
## (his red warp picture swirling inside it, see-through in the middle, a bright rim), sparks spiralling into it and a
## few wisps of cloud round it. Returns the opening (kept with the gate portals).
const WARP_HOLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 rim_col : source_color = vec3(1.0, 0.55, 0.8);
uniform float power = 1.5;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float t = TIME;
	float edge = 0.52 + 0.22 * texture(noise, vec2(a * 2.0 + t * 0.03, t * 0.05)).r + 0.14 * texture(noise, vec2(a * 7.0 - t * 0.07, 0.5 + t * 0.09)).r;
	vec2 tuv = vec2(r * 1.4 - t * 0.35, a + r * 0.7 + t * 0.06);   // the picture swirling into the hole
	vec3 c = texture(tex, tuv).rgb;
	float inside = smoothstep(edge, edge - 0.3, r);
	float rim = exp(-pow((r - edge) * 10.0, 2.0));
	float core = smoothstep(0.35, 0.0, r);
	ALBEDO = c * 1.4 + rim_col * rim * 1.2 + vec3(1.0, 0.85, 0.95) * core * 0.5;
	ALPHA = clamp((inside * (0.25 + 0.55 * smoothstep(0.0, edge, r)) + rim * 0.9 + core * 0.3) * power, 0.0, 1.0);
}
"""
static var _hole_noise: ImageTexture
func _warp_hole(g: Node3D) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var hole := MeshInstance3D.new()
	hole.name = "WarpHole"
	hole.mesh = q
	var sh := Shader.new()
	sh.code = WARP_HOLE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	if ResourceLoader.exists("res://assets/fx/warp_gate_tunnel.jpg"): m.set_shader_parameter("tex", load("res://assets/fx/warp_gate_tunnel.jpg"))
	if _hole_noise == null:
		var fn := FastNoiseLite.new()
		fn.seed = 31
		fn.frequency = 0.03
		fn.fractal_octaves = 3
		_hole_noise = ImageTexture.create_from_image(fn.get_seamless_image(128, 128))
	m.set_shader_parameter("noise", _hole_noise)
	m.set_shader_parameter("rim_col", Data.WARP_HOLE_RIM)
	hole.material_override = m
	hole.scale = Vector3.ONE * Data.WARP_HOLE_SIZE
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.extra_cull_margin = Data.WARP_HOLE_SIZE
	g.add_child(hole)
	# sparks spiralling in
	var sp := CPUParticles3D.new()
	sp.name = "WarpSparks"
	sp.amount = Data.WARP_HOLE_SPARKS
	sp.lifetime = 2.6
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	sp.local_coords = true   # v9.1: drawn with the system when it is shifted for drawing
	sp.emission_sphere_radius = Data.WARP_HOLE_SIZE * 0.7
	sp.gravity = Vector3.ZERO
	sp.direction = Vector3.ZERO
	sp.spread = 180.0
	sp.initial_velocity_min = 2.0
	sp.initial_velocity_max = 8.0
	sp.radial_accel_min = -42.0
	sp.radial_accel_max = -26.0
	sp.tangential_accel_min = 18.0
	sp.tangential_accel_max = 34.0
	sp.scale_amount_min = 1.2
	sp.scale_amount_max = 3.2
	var sq := QuadMesh.new()
	sq.size = Vector2(1, 1)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.disable_fog = true
	smat.albedo_texture = _radial_texture(Color.WHITE, 0.0)
	sq.material = smat
	sp.mesh = sq
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.9, 0.0))
	grad.add_point(0.25, Color(1.0, 0.6, 0.85, 1.0))
	grad.set_color(1, Color(Data.WARP_HOLE_RIM, 0.0))
	sp.color_ramp = grad
	g.add_child(sp)
	# wisps of cloud round it
	for i in 7:
		var w := MeshInstance3D.new()
		w.mesh = q
		var wm := _puff_mat(Data.WARP_HOLE_CLOUD, 0.55, Vector2(0.2, 0.7))
		w.material_override = wm
		var a := TAU * i / 7.0 + _rng.randf() * 0.5
		w.position = Vector3(cos(a), sin(a), _rng.randf_range(-0.3, 0.3)) * Data.WARP_HOLE_SIZE * _rng.randf_range(0.45, 0.75)
		w.scale = Vector3.ONE * Data.WARP_HOLE_SIZE * _rng.randf_range(0.5, 0.85)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(w)
	g.set_meta("radius", Data.WARP_HOLE_SIZE * 0.45 * Data.GATE_GROW)
	return hole

## v1.9r: the gate ring and dock arch models are in: their own small packs, or the whole structures pack.
func rings_ready() -> bool:
	if Packs.is_ready("structures"): return true
	for rp in Data.RING_PACKS:
		if not Packs.is_ready(rp): return false
	return true

## The owner's jump gate ring replaces the code-made ring once the "structures" pack is in.
func _gate_model() -> void:
	if gate_model != null or gates.is_empty() or not is_instance_valid(gate_standin): return
	if not (rings_ready() and ResourceLoader.exists(GATE_RING_PATH)): return
	var sc := (load(GATE_RING_PATH) as PackedScene).instantiate()
	var found := sc.find_children("*", "MeshInstance3D", true, false)
	if not found.is_empty():
		for g in gates:
			if g.get_meta("hole", false): continue   # (a warp gate has no ring)
			var mi := MeshInstance3D.new()
			mi.mesh = (found[0] as MeshInstance3D).mesh
			mi.scale = Vector3.ONE * GATE_RING_SCALE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(mi)
			(g.get_meta("standin") as Node3D).visible = false
			g.set_meta("radius", 2.9 * GATE_RING_SCALE * Data.GATE_GROW)
			if g == gate: gate_model = mi
	sc.free()

func _on_gate_pack(pk: String) -> void:
	if (pk == "structures" or pk in Data.RING_PACKS) and not surface_mode:
		_gate_model()
		_station_model()

## Jump rings: a short tunnel of glowing rings behind the gate that the ship flies through as it jumps.
## Cheap: one shared torus mesh and one unshaded additive material; they light up one after another.
func show_jump_rings(col: Color, reach: float, at: Node3D = null) -> void:
	if at == null: at = gate
	clear_jump_rings()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.9
	tor.outer_radius = 1.0
	tor.rings = 32
	tor.ring_segments = 6
	for i in JUMP_RINGS:
		var k := float(i + 1) / JUMP_RINGS
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(col.r, col.g, col.b, 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = tor
		mi.material_override = m
		mi.rotation_degrees = Vector3(90, 0, 0)
		mi.position = Vector3(0, 0, -reach * k)
		mi.scale = Vector3.ONE * lerpf(40.0, 16.0, k)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		at.add_child(mi)
		jump_rings.append(mi)
		var tw := mi.create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(m, "albedo_color:a", 0.9, 0.25)
		tw.parallel().tween_property(mi, "scale", mi.scale * 1.12, 0.25)

func clear_jump_rings() -> void:
	for r in jump_rings:
		if is_instance_valid(r): r.queue_free()
	jump_rings.clear()

func _rock_mesh(seed_v: int, ice: bool) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 1.3
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 7
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		verts[i] = v * (1.0 + n.get_noise_3dv(v * 1.7) * 0.45) * Vector3(1.0, 0.8, 1.15)
	# v13.260 (owner: "realistic asteroids, not blocky, without more topology"): the same few faces shaded smooth (shared
	# corners: the seam welded), with the rock skin's bumps and grain instead of flat facets
	var weld := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.72, 0.85, 0.95) if ice else Color(0.42, 0.37, 0.33)
	var ids := PackedInt32Array()
	var nv := 0
	for i in verts.size():
		var key := Vector3i((verts[i] * 1000.0).round())
		if not weld.has(key):
			weld[key] = nv
			st.set_color(col)
			st.add_vertex(verts[i])
			nv += 1
		ids.append(weld[key])
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx.size(): st.add_index(ids[idx[i]])
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, BlockAsteroid.rock_material(ice, 0.5))
	return m

func _build_belt(d: Dictionary) -> void:
	belt_center = d["center"]
	belt_radius = d["radius"]
	if Data.ASTEROIDS_BLOCK:
		_build_block_belt(d)
		return
	var variants := 3
	var per := int(d["count"]) / variants
	for v in variants:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(hash(sys_id) + v, d["ice"])
		mm.instance_count = per
		for i in per:
			var a := _rng.randf() * TAU
			var dist := sqrt(_rng.randf()) * belt_radius
			var p := belt_center + Vector3(cos(a) * dist, _rng.randfn(0.0, 30.0), sin(a) * dist * 0.8)
			var r := lerpf(3.0, 24.0, pow(_rng.randf(), 2.2))
			var b := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)).scaled(Vector3.ONE * r)
			mm.set_instance_transform(i, Transform3D(b, p))
			rocks.append([p, r * 1.05])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "Asteroids%d" % v
		add_child(mmi)

## v8.9 (owner, Freelancer fields): the field is a zone tens of km wide. Seen from anywhere it is a cloud of plain
## rocks (one batch per rock shape, a fixed count however big the field: cheap). The mineable block asteroids are few
## and are kept in a bubble round the ship while you are inside the zone (Freelancer's trick: rocks only near you).
var field_rocks: Array = []        # [centre, radius] of the scenery rocks (solid: you bump off them)
var _bubble_t := 0.0
func _build_field_rocks(d: Dictionary, holder: Node3D) -> void:
	field_rocks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sys_id) + 41
	var r: float = belt_radius
	var per: int = Data.FIELD_ROCKS / 3
	for v in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(hash(sys_id) + 90 + v, bool(d.get("ice", false)))
		mm.instance_count = per
		for i in per:
			var a := rng.randf() * TAU
			var dist := sqrt(rng.randf()) * r
			var p: Vector3 = belt_center + Vector3(cos(a) * dist, rng.randfn(0.0, r * Data.FIELD_THICK), sin(a) * dist * 0.85)
			var sz := lerpf(Data.FIELD_ROCK_SIZE[0], Data.FIELD_ROCK_SIZE[1], pow(rng.randf(), 2.4))
			var bs := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * sz)
			mm.set_instance_transform(i, Transform3D(bs, p))
			field_rocks.append([p, sz * 1.05])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "FieldRocks%d" % v
		holder.add_child(mmi)

## v8.9: inside the zone, mineable block asteroids that fell far behind are moved ahead of the ship (whole ones only).
func _asteroid_bubble(dt: float) -> void:
	_bubble_t -= dt
	if _bubble_t > 0.0 or asteroids.is_empty() or not is_instance_valid(player): return
	_bubble_t = 0.5
	var pp := player.global_position
	if pp.distance_to(belt_center) > belt_radius: return
	var R: float = Data.ASTEROID_BUBBLE
	var ahead: Vector3 = vel.normalized() if vel.length() > 5.0 else -player.global_basis.z
	for ast in asteroids:
		if not is_instance_valid(ast) or ast.has_meta("ring") or ast.vel != Vector3.ZERO or str(ast.name).begins_with("AsteroidPiece"): continue
		if ast.global_position.distance_to(pp) < R: continue
		for k in 8:
			var side := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.4), _rng.randfn(0, 1)) * R * 0.5
			var c: Vector3 = pp + ahead * _rng.randf_range(R * 0.4, R * 0.95) + side
			if c.distance_to(belt_center) > belt_radius: continue
			var clear := true
			for o in asteroids:
				if o != ast and is_instance_valid(o) and (o as Node3D).global_position.distance_to(c) < float(o.radius) + float(ast.radius) + 10.0: clear = false
			if c.distance_to(pp) < float(ast.radius) + 60.0: clear = false
			if not clear: continue
			ast.global_position = c
			if ast.has_meta("rock"): (ast.get_meta("rock") as Array)[0] = c
			bubble_moves += 1
			break
var bubble_moves := 0   # (checks)
var _fog_t := 0.0
var _cam_prev_ship := Vector3.ZERO

## v1.7x: the field as block asteroids: a few big ones and many small, spread through the field without overlapping.
func _build_block_belt(d: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Asteroids"
	add_child(holder)
	_build_field_rocks(d, holder)
	var big: int = int(Data.ASTEROID_BIG[0])
	for i in Data.ASTEROID_COUNT:
		var size: int = int(Data.ASTEROID_BIG[1]) if i < big else int(round(lerpf(float(Data.ASTEROID_SIZE[0]), float(Data.ASTEROID_SIZE[1]), pow(_rng.randf(), 1.8))))
		var r: float = size * Data.ASTEROID_CELL * 0.9
		var p := Vector3.INF
		for k in 12:
			var a := _rng.randf() * TAU
			var dist := sqrt(_rng.randf()) * minf(Data.ASTEROID_BUBBLE, maxf(10.0, belt_radius - r))   # v8.9: they start in a bubble at the field's heart
			var c: Vector3 = belt_center + Vector3(cos(a) * dist, _rng.randfn(0.0, 30.0), sin(a) * dist * 0.8)
			var clear := true
			for o in rocks:
				if (o[0] as Vector3).distance_to(c) < float(o[1]) + r + 6.0: clear = false
			if clear:
				p = c
				break
		if p == Vector3.INF: continue
		var ast = BlockAsteroid.new()
		ast.name = "Asteroid%d" % i
		ast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ast)
		ast.global_position = p
		ast.setup(hash(sys_id) * 31 + i, size, Data.ASTEROID_CELL, bool(d.get("ice", false)), Data.ASTEROID_TREASURE)
		ast.health = _piece_hp(ast)
		asteroids.append(ast)
		rocks.append([p, float(ast.radius)])
		ast.set_meta("rock", rocks[-1])

## Every frame: the asteroids tumble, broken pieces drift apart, and anything past the field's invisible sphere is gone.
func _update_asteroids(dt: float) -> void:
	if asteroids.is_empty(): return
	_asteroid_bubble(dt)
	var near: bool = is_instance_valid(player) and (player.global_position.distance_to(belt_center) < belt_radius + 3000.0 or in_ring(player.global_position, 3000.0))
	var bound: float = belt_radius * Data.ASTEROID_BOUND
	for k in range(asteroids.size() - 1, -1, -1):
		if k >= asteroids.size(): continue
		var a = asteroids[k]
		if not is_instance_valid(a):
			asteroids.remove_at(k)
			continue
		if near: a.tick(dt)
		if a.vel != Vector3.ZERO:
			a.global_position += a.vel * dt
			var out_of: bool = not in_ring(a.global_position, 150.0) if a.has_meta("ring") else a.global_position.distance_to(belt_center) > bound
			if out_of: _remove_asteroid(a)   # drifted out of its field / ring: gone
	for i in range(loot.size() - 1, -1, -1):   # mined gold / diamond that drifts out of the field is lost too
		var l: Dictionary = loot[i]
		var lp: Vector3 = (l["node"] as Node3D).global_position if l.get("zero_g", false) else Vector3.ZERO
		if l.get("zero_g", false) and ((l.get("ring", false) and not in_ring(lp, 150.0)) or (not l.get("ring", false) and lp.distance_to(belt_center) > bound)):
			(l["node"] as Node3D).queue_free()
			loot.remove_at(i)

## The block asteroid a segment meets first: [asteroid, cell, point] or [].
func ray_asteroids(a: Vector3, b: Vector3) -> Array:
	if asteroids.is_empty() or not (in_belt_region(a) or in_belt_region(b)): return []
	var best: Array = []
	var bd := INF
	for ast in asteroids:
		if not is_instance_valid(ast): continue
		if _seg_closest(a, b, ast.global_position).distance_to(ast.global_position) > float(ast.radius): continue
		var h: Array = ast.ray(a, b)
		if h.is_empty(): continue
		var d := a.distance_to(h[1])
		if d < bd:
			bd = d
			best = [ast, h[0], h[1]]
	return best

## v1.8d: how much damage a piece takes before it splits (its tier; obsidian makes it tougher).
func _piece_hp(ast) -> float:
	var tier: int = clampi(int(ast.tier), 0, Data.ASTEROID_TIER_HP.size() - 1)
	var obs := float(ast.count(2)) / maxf(1.0, float(ast.solid_count))
	return float(Data.ASTEROID_TIER_HP[tier]) * (1.0 + Data.ASTEROID_OBSIDIAN_TOUGH * obs)

## v1.8d: damage to a piece; worn down, it splits (or, at the last tier, is destroyed).
func damage_asteroid(ast, dmg: float, at: Vector3, weapon: String) -> void:
	if not is_instance_valid(ast) or not (ast in asteroids): return
	ast.health = float(ast.health) - dmg
	if float(ast.health) > 0.0:
		_spark(at, ast.color_of(1).lightened(0.3), 2.5, 0.2)
		return
	split_asteroid(ast, weapon)

var asteroid_splits := 0      # (tests)
var asteroid_destroyed := 0   # (tests)
## v13.534: a rock breaking up, louder the closer it is (quiet past ~1.5 km)
func _rock_sound(ast: Node3D, n: String) -> void:
	if not is_instance_valid(player) or not is_instance_valid(ast): return
	var d := ast.global_position.distance_to(player.global_position)
	if d < 1500.0: Sfx.play(n, -4.0 - d / 120.0, _rng.randf_range(0.92, 1.06))
func split_asteroid(ast, weapon: String) -> Array:
	var at: Vector3 = ast.global_position
	var tier: int = int(ast.tier)
	if tier >= Data.ASTEROID_SPLIT.size() or ast.solid_count <= 1 or asteroids.size() >= Data.ASTEROID_PIECES_MAX:
		# the smallest pieces are destroyed: a burst, and any gold / diamond in it comes out for the tractor
		_spark(at, Color(1.0, 0.75, 0.4), maxf(8.0, float(ast.radius) * 1.2), 0.35)
		var gems := 0
		for mid in [3, 4]:
			var c: int = mini(int(ast.count(mid)), 4 - gems)
			for k in c:
				var before := loot.size()
				_on_mined(at + Vector3(_rng.randfn(0, 2), _rng.randfn(0, 2), _rng.randfn(0, 2)), "gold" if mid == 3 else "diamond", weapon)
				for q in range(before, loot.size()):
					loot[q]["zero_g"] = true
					loot[q]["ring"] = ast.has_meta("ring")
					loot[q]["vel"] = ast.vel + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)).normalized() * 4.0
				gems += 1
		asteroid_destroyed += 1
		_rock_sound(ast, "hl2_asteroid_shockwave")   # v13.534 (owner: "when you shoot them and they blow up ... a little sound wave")
		_remove_asteroid(ast)
		return []
	var out: Array = []
	var holder: Node = ast.get_parent()
	_rock_sound(ast, "hl2_asteroid_shatter")   # v13.534: cracking apart into chunks
	for grp in ast.split_groups(int(Data.ASTEROID_SPLIT[tier])):
		var child = BlockAsteroid.new()
		child.name = "AsteroidPiece"
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(child)
		child.seed_n = int(ast.seed_n)   # v13.260: the piece keeps its rock's lumps
		var local: Vector3 = child.setup_from(grp, int(ast.n), float(ast.cell), bool(ast.ice), tier + 1)
		child.global_transform = Transform3D(ast.global_transform.basis, ast.global_transform * local)
		var away: Vector3 = child.global_position - at
		if away.length() < 0.1: away = Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1))
		child.vel = ast.vel + away.normalized() * _rng.randf_range(Data.ASTEROID_SPLIT_SPEED[0], Data.ASTEROID_SPLIT_SPEED[1])
		child.spin = Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)).normalized() * _rng.randf_range(0.1, 0.4)
		child.health = _piece_hp(child)
		if ast.has_meta("ring"): child.set_meta("ring", true)
		asteroids.append(child)
		rocks.append([child.global_position, float(child.radius)])
		child.set_meta("rock", rocks[-1])
		out.append(child)
	_spark(at, Color(1.0, 0.8, 0.5), maxf(10.0, float(ast.radius)), 0.3)
	asteroid_splits += 1
	_remove_asteroid(ast)
	return out

func _remove_asteroid(ast) -> void:
	var k := asteroids.find(ast)
	if k >= 0: asteroids.remove_at(k)
	if ast.has_meta("rock"): rocks.erase(ast.get_meta("rock"))
	ast.queue_free()

## A missile meets an asteroid: the piece it hit takes a big hit, and the blast hits every piece near it.
func blast_asteroid(ast, at: Vector3, kind: String) -> int:
	var spec: Array = Data.ASTEROID_MISSILE.get(kind, Data.ASTEROID_MISSILE["missile"])
	var hit := 0
	var others: Array = []
	for o in asteroids:
		if o != ast and is_instance_valid(o) and (o.global_position as Vector3).distance_to(at) < float(spec[1]) + float(o.radius): others.append(o)
	if is_instance_valid(ast):
		damage_asteroid(ast, float(spec[0]), at, kind)
		hit += 1
	for o in others:
		if not is_instance_valid(o) or not (o in asteroids): continue
		var d: float = maxf(0.0, (o.global_position as Vector3).distance_to(at) - float(o.radius) * 0.5)
		damage_asteroid(o, float(spec[2]) * clampf(1.0 - d / float(spec[1]), 0.2, 1.0), at, kind)
		hit += 1
	return hit

## v1.9s (owner: Freelancer-style nebulae). Every cloud in a system: the system's own nebula (grown Data.NEBULA_SIZE
## times) plus Data.NEBULA_EXTRA smaller unnamed clouds in other sizes and colours, placed clear of the station,
## planets, belt and gates. The same list every time for a system, so the nav map draws the same clouds.
static func nebulae_of(id: String, s: Dictionary) -> Array:
	var out: Array = []
	var n: Dictionary = s.get("nebula", {})
	if n.is_empty() or float(n.get("radius", 0.0)) <= 1.0: return out
	var lift_rng := RandomNumberGenerator.new()   # v13.71 (owner): the clouds sit at different heights (own seed: the layout below is unchanged)
	lift_rng.seed = hash(id + "_nebula_lift")
	var mr: float = float(n["radius"]) * Data.NEBULA_SIZE
	out.append({"name": str(n["name"]), "center": (n["center"] as Vector3) + Vector3(0, lift_rng.randf_range(-1.0, 1.0) * Data.NEBULA_LIFT * mr, 0), "radius": mr, "color": n["color"], "main": true})
	for lc in s.get("layout_clouds", []):   # v11.65: the layout's own clouds (a rock field, a storm); v13.71: at their own heights
		var lcd: Dictionary = (lc as Dictionary).duplicate()
		var lk: float = lift_rng.randf_range(-1.0, 1.0) * Data.NEBULA_LIFT * 0.6
		if str(lcd.get("weather", "")) == "rocks":   # v13.364: a rock field up or down well off the plane
			var rh := absi(hash(id + str(lcd.get("name", "")) + "|rock_y"))
			lk = (1.0 if rh % 2 == 0 else -1.0) * lerpf(Data.ROCK_LIFT.x, Data.ROCK_LIFT.y, float(rh % 997) / 997.0)
		lcd["center"] = (lcd["center"] as Vector3) + Vector3(0, lk * float(lcd.get("radius", 0.0)), 0)
		out.append(lcd)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "_nebulae")
	var o: Vector3 = s["station"]["pos"]
	var K: float = Data.NEBULA_AVOID_K   # v8.9: the old gaps, scaled up with the systems
	var avoid: Array = [[o, 1100.0 * K], [s["planet"]["pos"], float(s["planet"]["radius"]) + 700.0 * K]]
	var belt: Dictionary = s.get("asteroids", {})
	if not belt.is_empty(): avoid.append([belt["center"], float(belt["radius"]) + 300.0 * K])
	for g in s.get("gates", []): avoid.append([g["pos"], 600.0 * K])
	for x in s.get("more_planets", []): avoid.append([x["pos"], float(x.get("radius", 300.0)) + 600.0 * K])
	for x in s.get("more_stations", []): avoid.append([x["pos"], 700.0 * K])
	avoid.append([SystemBuilder.sun_pos_of(s), Data.SUN_RADIUS * Data.SUN_KEEP_OUT])
	var shifts := [0.11, -0.13, 0.33, -0.3, 0.5]
	# v1.9z (owner: "the warp gates are hidden inside the nebula clouds, wherever they are"): every WARP gate sits in
	# its own cloud, Freelancer jump-hole style; systems without one have no gate cloud
	var gs: Array = s.get("gates", []).filter(func(x): return str(x.get("gkind", "")) in ["warp", "rift"])   # v6.5 (owner): rift gates sit in clouds too
	for g in gs:
		var gp: Vector3 = g["pos"]
		var gr := minf(rng.randf_range(Data.NEBULA_GATE_RADIUS[0], Data.NEBULA_GATE_RADIUS[1]), gp.distance_to(o) - 1100.0 * K)
		if gr < Data.NEBULA_GATE_RADIUS[0] * 0.7: continue
		var c0 := gp + Vector3(rng.randfn(0, 1), rng.randfn(0, 0.4), rng.randfn(0, 1)).normalized() * gr * 0.2
		if c0.distance_to(out[0]["center"]) < gr + float(out[0]["radius"]) * 0.6: continue
		var gcol: Color = (Data.WARP_HOLE_CLOUD if str(g.get("gkind", "")) == "warp" else Data.RIFT_CLOUD).lerp(n["color"], 0.25)   # (the warp gate's red-purple, a touch of the system's)
		out.append({"name": "", "center": c0, "radius": gr, "color": gcol, "main": false, "gate": str(g.get("id", ""))})
	var tries := 0
	var gate_clouds := out.size() - 1
	while out.size() < 1 + gate_clouds + Data.NEBULA_EXTRA and tries < 240:
		tries += 1
		var r := rng.randf_range(Data.NEBULA_EXTRA_RADIUS[0], Data.NEBULA_EXTRA_RADIUS[1])
		var a := rng.randf() * TAU
		var dist := rng.randf_range(Data.NEBULA_EXTRA_DIST[0], Data.NEBULA_EXTRA_DIST[1])
		var c := o + Vector3(cos(a) * dist, rng.randf_range(-3500.0, 3500.0), sin(a) * dist)
		if absf(c.x) > Data.SPACE_EDGE * 0.72 or absf(c.z) > Data.SPACE_EDGE * 0.72: continue   # v8.9: inside the tile; v12.3: off the border squares (it may spill over)
		var ok := true
		for av in avoid:
			if c.distance_to(av[0]) < r + float(av[1]): ok = false
		for nd in out:
			if c.distance_to(nd["center"]) < r + float(nd["radius"]) + 500.0 * K: ok = false
		if not ok: continue
		var col: Color = (n["color"] as Color)
		col.h = fposmod(col.h + float(shifts[(out.size() - 1 + rng.randi_range(0, 1)) % shifts.size()]), 1.0)
		col.s = clampf(col.s * rng.randf_range(0.8, 1.15), 0.25, 0.9)
		col.v = clampf(col.v * rng.randf_range(0.85, 1.1), 0.55, 1.0)
		out.append({"name": "", "center": c + Vector3(0, lift_rng.randf_range(-1.0, 1.0) * Data.NEBULA_LIFT * r, 0), "radius": r, "color": col, "main": false})
	# v12.2 (owner: "some of them can be pushed back and scaled up like Freelancer ... make it big"): two or three huge
	# backdrop clouds out past the edge of the system, in the system's own colours, seen from anywhere in it
	for bi in Data.NEBULA_BACKDROPS:
		var ba := rng.randf() * TAU
		var bdist := Data.SPACE_EDGE * rng.randf_range(1.35, 1.7)
		var bcol: Color = (n["color"] as Color)
		bcol.h = fposmod(bcol.h + float(shifts[bi % shifts.size()]), 1.0)
		bcol.s = clampf(bcol.s * 1.2, 0.45, 0.95)
		out.append({"name": "", "center": Vector3(cos(ba) * bdist, rng.randf_range(-60000.0, 60000.0), sin(ba) * bdist), "radius": rng.randf_range(Data.NEBULA_BACKDROP_R[0], Data.NEBULA_BACKDROP_R[1]),
			"color": bcol, "main": false, "backdrop": true, "weather": "storm"})
	# v10.4 (owner: Freelancer clouds with things in them): a cloud sits over part of the asteroid field, so one side of
	# the field is lost in the haze (it keeps clear of the station and the other clouds; skipped if it can't)
	if not belt.is_empty() and float(belt.get("radius", 0.0)) > 1.0:
		var br: float = float(belt["radius"])
		for t in 8:
			var a2 := rng.randf() * TAU
			var bc: Vector3 = (belt["center"] as Vector3) + Vector3(cos(a2), 0.0, sin(a2)) * br * Data.BELT_CLOUD_OFF
			var bcr: float = br * Data.BELT_CLOUD_SIZE
			var ok2: bool = bc.distance_to(o) > bcr + Data.NEBULA_STATION_GAP and absf(bc.x) < Data.SPACE_EDGE * 0.9 and absf(bc.z) < Data.SPACE_EDGE * 0.9
			for nd in out:
				if bc.distance_to(nd["center"]) < bcr + float(nd["radius"]) * 0.8: ok2 = false
			if not ok2: continue
			var bcol: Color = (n["color"] as Color).lerp(Color(0.62, 0.55, 0.48), 0.45)   # dusty, rock-coloured
			out.append({"name": "", "center": bc, "radius": bcr, "color": bcol, "main": false, "belt": true})
			break
	if SystemBuilder.is_void(id, s): _void_clouds(id, s, out, avoid)
	for i in out.size():   # v1.9z: each cloud's own weather (the same every visit)
		if out[i].has("weather"): continue   # (v11.65: a layout cloud keeps its own)
		var wl: Array = Data.NEBULA_WEATHERS if not s.has("lane_plan") else Data.NEBULA_WEATHERS.filter(func(w): return w != "rocks")   # v11.69: in a hand-laid system only the planned rock field has rocks off the main cloud (the lanes keep clear of asteroids)
		out[i]["weather"] = wl[absi(hash(id + "_wx%d" % i)) % wl.size()]
	return out

## v13.361 (owner: the void systems need a lot more asteroid fields and nebula clouds, three times bigger): every cloud x3
## (the backdrops already huge), then Data.VOID_MORE_STORMS storms and VOID_MORE_ROCKS rock fields in the open. Rocks sit
## in clumps out to 0.6 of a cloud's radius, so a rock-carrying cloud is kept short of every station, world and gate.
static func _void_clouds(id: String, s: Dictionary, out: Array, avoid: Array) -> void:
	var places: Array = []   # [pos, keep-out] of what the rocks must never reach
	var home: Vector3 = s["station"]["pos"]
	for av in avoid:
		if (av[0] as Vector3).distance_to(SystemBuilder.sun_pos_of(s)) > 1.0: places.append(av)
	var rock_fit := func(c: Vector3, r: float) -> float:   # the biggest radius whose rocks (0.6 r) stay off every place
		var fit := r
		for av in places: fit = minf(fit, ((c.distance_to(av[0]) - float(av[1])) / 0.7))
		return fit
	for nd in out:
		if bool(nd.get("backdrop", false)): continue
		var r2: float = float(nd["radius"]) * Data.VOID_CLOUD_SCALE
		if str(nd.get("weather", "")) == "rocks" or bool(nd.get("main", false)): r2 = maxf(float(nd["radius"]), minf(r2, rock_fit.call(nd["center"], r2)))
		var st_d: float = Vector3(nd["center"].x, 0, nd["center"].z).distance_to(Vector3(home.x, 0, home.z)) - Data.NEBULA_STATION_GAP
		r2 = maxf(float(nd["radius"]), minf(r2, st_d))   # (the home station stays in the clear: you dock and leave in open space)
		nd["radius"] = r2
		nd["puff_k"] = Data.VOID_PUFF_K
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "_void_more")
	var sun: Vector3 = SystemBuilder.sun_pos_of(s)
	var nm := str(s.get("name", id))
	var want := {"storm": Data.VOID_MORE_STORMS, "rocks": Data.VOID_MORE_ROCKS}
	for kind in ["rocks", "storm"]:
		var made := 0
		for t in 900:
			if made >= int(want[kind]): break
			var rr: Array = Data.VOID_ROCK_R if kind == "rocks" else Data.VOID_STORM_R
			var r := rng.randf_range(float(rr[0]), float(rr[1]))
			var lim := Data.SPACE_EDGE * 0.8
			var c := Vector3(rng.randf_range(-lim, lim), 0.0, rng.randf_range(-lim, lim))
			if c.distance_to(sun) < Data.SUN_RADIUS * Data.SUN_KEEP_OUT + r: continue
			if c.distance_to(Vector3(home.x, 0, home.z)) < r + Data.NEBULA_STATION_GAP: continue
			if kind == "rocks":
				if rock_fit.call(c, r) < r: continue
			else:
				var clear := true
				for av in places: if c.distance_to(av[0]) < float(av[1]) + r * 0.35: clear = false   # (a storm may wrap round a place, not sit on it)
				if not clear: continue
			var apart := true
			for nd in out:
				if not bool(nd.get("backdrop", false)) and c.distance_to(nd["center"]) < (r + float(nd["radius"])) * 0.45: apart = false
			if not apart: continue
			c.y = rng.randf_range(-1.0, 1.0) * Data.NEBULA_LIFT * 0.6 * r
			var col: Color = SystemBuilder.CLOUD_COLS[rng.randi() % SystemBuilder.CLOUD_COLS.size()]
			if kind == "rocks": col = col.lerp(Color(0.62, 0.55, 0.48), 0.5)
			var label: String = "%s %s" % [nm, (SystemBuilder.ROCK_NAMES if kind == "rocks" else SystemBuilder.CLOUD_NAMES)[rng.randi() % 6]]
			out.append({"name": label, "center": c, "radius": r, "color": col, "main": false, "weather": kind, "void_more": true, "puff_k": Data.VOID_PUFF_K})
			made += 1

var nebulae: Array = []          # v1.9s: the clouds in this system (see nebulae_of), each with its puff batch and lightning
var nebula_now := -1             # the cloud you're deepest in (-1: none)
var nebula_tint := Color.WHITE   # the colour of the haze you're in
var nebula_flash := 0.0          # 0..1 lightning lighting up the cloud around you
var nebula_flashes := 0          # lightning flashes so far (checks)
var _neb_stream: MultiMeshInstance3D
var _neb_stream_mat: ShaderMaterial
## v13.259 (owner: "inside a cloud it looks like a sphere with a Photoshop cloud filter on it ... swirling wisps, flying
## towards the camera, see-through, feathered at the edges"): long soft streaks of mist kept round the ship inside a
## cloud. They stand still in the cloud (you fly past them, faster = they rush by), curl slowly on their own, and fade
## before they reach the camera; each fades out at its edges.
var _neb_wisps: MultiMeshInstance3D
var _neb_wisp_mat: ShaderMaterial
var _wisp_drift: Array = []
var _fog_noise: FastNoiseLite
const WISP_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.0;
uniform vec3 sdir = vec3(0.0, 0.0, -1.0);
uniform float stretch = 1.0;
uniform vec2 near_fade = vec2(45.0, 190.0);
uniform vec2 far_fade = vec2(700.0, 1100.0);
varying float v_a;
varying float v_seed;
void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	float len = length(MODEL_MATRIX[0].xyz) * stretch;
	float wid = length(MODEL_MATRIX[1].xyz);
	vec3 campos = INV_VIEW_MATRIX[3].xyz;
	vec3 tocam = normalize(campos - wpos);
	vec3 d = normalize(sdir + MODEL_MATRIX[2].xyz * 0.0001);
	vec3 side = cross(d, tocam);
	side = length(side) < 0.01 ? INV_VIEW_MATRIX[0].xyz : normalize(side);
	float bend = sin(VERTEX.x * 1.6 + COLOR.r * 12.0 + TIME * 0.35) * 0.35;   // a slow curl along its length
	vec3 world = wpos + d * VERTEX.x * len + side * (VERTEX.y + bend) * wid;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(tocam, 0.0)).xyz;
	float dist = distance(wpos, campos);
	v_a = smoothstep(near_fade.x, near_fade.y, dist) * (1.0 - smoothstep(far_fade.x, far_fade.y, dist)) * COLOR.a;
	v_seed = COLOR.r;
}
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float edge = 1.0 - smoothstep(0.0, 1.0, length(vec2(uv.x * 0.85, uv.y)));   // feathered all round
	float threads = 0.7 + 0.3 * sin(uv.y * 7.0 + uv.x * 2.0 + v_seed * 30.0 + TIME * 0.6);   // soft strands in it
	ALBEDO = tint.rgb;
	ALPHA = clamp(pow(edge, 1.7) * threads * alpha * v_a, 0.0, 1.0);
}
"""
var _neb_fog_on := false
static var _puff_tex: ImageTexture
static var _puff_sh: Shader
static var _puff_quad: QuadMesh

## One soft smoke puff picture (white, the shader tints it), made once and shared by every cloud.
static func puff_texture() -> ImageTexture:
	if _puff_tex != null: return _puff_tex
	var sz := 128
	var nz := FastNoiseLite.new()
	nz.seed = 1977
	nz.frequency = 0.035
	nz.fractal_octaves = 4
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var d := Vector2(x - sz / 2.0 + 0.5, y - sz / 2.0 + 0.5).length() / (sz / 2.0)
			var v := (nz.get_noise_2d(x, y) + 1.0) * 0.5
			var fall := clampf(1.0 - d, 0.0, 1.0)
			var a := pow(fall, 1.4) * clampf(v * 1.7 - 0.25, 0.0, 1.0)
			var b := 0.72 + 0.4 * v
			img.set_pixel(x, y, Color(b, b, b, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex

## The puff shader: each puff faces the camera, turned its own way, fades out as you get close (so you fly into the fog,
## not through a flat picture), and lights up white when lightning flashes near it.
static func puff_shader() -> Shader:
	if _puff_sh != null: return _puff_sh
	_puff_sh = Shader.new()
	_puff_sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.3;
uniform vec2 near_fade = vec2(0.3, 1.0);
uniform vec3 flash_pos = vec3(0.0);
uniform float flash_amt = 0.0;
uniform float flash_r = 600.0;
uniform vec4 clear_ships[4];   // v13.238: big ships (xyz, radius): puffs that would cut through their hull thin out
varying float v_fade;
varying float v_fl;
void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	float h = fract(sin(dot(wpos, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float an = h * 6.2831853;
	vec2 q = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * VERTEX.xy;
	VERTEX = vec3(q, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sc, INV_VIEW_MATRIX[1] * sc, INV_VIEW_MATRIX[2] * sc, vec4(wpos, 1.0));
	float d = distance(wpos, INV_VIEW_MATRIX[3].xyz);
	v_fade = smoothstep(sc * near_fade.x, sc * near_fade.y, d);
	for (int i = 0; i < 4; i++) {
		vec4 cs = clear_ships[i];
		if (cs.w > 0.0) v_fade *= smoothstep(cs.w * 0.9, cs.w * 1.5, distance(wpos, cs.xyz) - sc * 0.5);
	}
	v_fl = flash_amt * clamp(1.0 - distance(wpos, flash_pos) / flash_r, 0.0, 1.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = t.rgb * tint.rgb * min(COLOR.rgb, vec3(1.05));   // v12.2 (owner: "why is it always white?"): the cloud's own colour, never washed to white
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, 1.35);
	ALBEDO = c + tint.rgb * v_fl * 1.2;
	ALPHA = clamp(t.a * (alpha * COLOR.a * (1.0 + v_fl * 0.8)) * v_fade, 0.0, 1.0);
}
"""
	return _puff_sh

func _puff_mat(col: Color, a: float, near: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = puff_shader()
	m.set_shader_parameter("tex", puff_texture())
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("alpha", a)
	m.set_shader_parameter("near_fade", near)
	return m

func _build_nebula(d: Dictionary) -> void:
	nebulae = []
	nebula_now = -1
	nebula_flash = 0.0
	_neb_fog_on = false
	nebula_center = d["center"]
	nebula_color = d["color"]
	nebula_radius = 0.0
	var list := nebulae_of(sys_id, sys)
	if list.is_empty(): return
	nebula_radius = float(list[0]["radius"])
	if _puff_quad == null:
		_puff_quad = QuadMesh.new()
		_puff_quad.size = Vector2(1, 1)
	var holder := Node3D.new()
	holder.name = "Nebula"
	add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sys_id) + 7
	for nd: Dictionary in list:
		var r := float(nd["radius"])
		var count := int(Data.NEBULA_PUFFS * clampf(r / 1500.0, 0.45, 1.0) * float(nd.get("puff_k", 1.0)))   # v13.361: the void's 3x clouds use fewer, bigger puffs (same look, less overdraw on phones)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _puff_quad
		mm.instance_count = count
		var lobes: Array = []   # a lumpy cloud: puffs gather round a few lobes, not one ball
		for i in rng.randi_range(4, 7): lobes.append(Vector3(rng.randfn(0, 1), rng.randfn(0, 0.5), rng.randfn(0, 1)).normalized() * rng.randf_range(0.0, r * 0.5))
		var pts := PackedVector3Array()
		for i in count:
			var p: Vector3 = lobes[i % lobes.size()] + Vector3(rng.randfn(0, 1), rng.randfn(0, 0.6), rng.randfn(0, 1)) * r * 0.27
			if p.length() > r * 0.9: p = p.normalized() * r * rng.randf_range(0.55, 0.9)
			var k := p.length() / r
			var sc := r * rng.randf_range(0.13, 0.36) * (1.2 - 0.5 * k)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), p))
			var v := rng.randf_range(0.45, 1.3) if rng.randf() < 0.8 else rng.randf_range(0.2, 0.4)   # light and dark smoke
			var hue := Color(v, v * rng.randf_range(0.9, 1.08), v * rng.randf_range(0.92, 1.15), rng.randf_range(0.45, 1.0) * (1.0 - 0.35 * k))
			mm.set_instance_color(i, hue)
			pts.append(p)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Cloud" if nd["main"] else "Cloud%d" % nebulae.size()
		mmi.multimesh = mm
		mmi.position = nd["center"]
		mmi.custom_aabb = AABB(-Vector3.ONE * r * 1.6, Vector3.ONE * r * 3.2)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := _puff_mat(nd["color"], Data.NEBULA_PUFF_ALPHA, Data.NEBULA_PUFF_NEAR)   # v13.259: they fade well before you reach them (no flat edge up close)
		mat.set_shader_parameter("flash_r", r * 0.5)
		mmi.material_override = mat
		holder.add_child(mmi)
		nd["mmi"] = mmi
		nd["mat"] = mat
		nd["pts"] = pts
		nd["next_flash"] = rng.randf_range(0.5, Data.NEBULA_FLASH_EVERY[1])
		if nd["weather"] == "rocks" or nd["main"]: _nebula_rocks(holder, nd, rng)   # (v10.4: the main cloud always has rocks)
		nd["flash_t"] = -1.0
		nd["flash_at"] = nd["center"]
		nebulae.append(nd)
	# smoke streaming past the ship inside a cloud: a few small puffs kept round the player, shown only in the fog
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.use_colors = true
	sm.mesh = _puff_quad
	sm.instance_count = Data.NEBULA_STREAM
	for i in Data.NEBULA_STREAM:
		sm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(28.0, 70.0)), Vector3(0, -1e6, 0)))
		sm.set_instance_color(i, Color(1, 1, 1, rng.randf_range(0.5, 1.0)))
	_neb_stream = MultiMeshInstance3D.new()
	_neb_stream.name = "NebulaStream"
	_neb_stream.multimesh = sm
	_neb_stream.top_level = true
	_neb_stream.custom_aabb = AABB(-Vector3.ONE * 4e6, Vector3.ONE * 8e6)
	_neb_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_neb_stream_mat = _puff_mat(nebula_color, 0.0, Data.NEBULA_STREAM_NEAR)
	_neb_stream.material_override = _neb_stream_mat
	_neb_stream.visible = false
	holder.add_child(_neb_stream)
	# v13.259: the wisps
	var wq := QuadMesh.new()
	wq.size = Vector2(2.0, 2.0)
	var wmm := MultiMesh.new()
	wmm.transform_format = MultiMesh.TRANSFORM_3D
	wmm.use_colors = true
	wmm.mesh = wq
	wmm.instance_count = Data.NEBULA_WISPS
	_wisp_drift = []
	for i in Data.NEBULA_WISPS:
		var L := rng.randf_range(Data.NEBULA_WISP_LEN[0], Data.NEBULA_WISP_LEN[1])
		wmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(L, L * rng.randf_range(0.08, 0.2), 1.0)), Vector3(0, -1e6, 0)))
		wmm.set_instance_color(i, Color(rng.randf(), 0, 0, rng.randf_range(0.55, 1.0)))
		_wisp_drift.append(Vector3(rng.randfn(0, 1), rng.randfn(0, 0.5), rng.randfn(0, 1)).normalized() * rng.randf_range(4.0, 14.0))
	_neb_wisps = MultiMeshInstance3D.new()
	_neb_wisps.name = "NebulaWisps"
	_neb_wisps.multimesh = wmm
	_neb_wisps.top_level = true
	_neb_wisps.custom_aabb = AABB(-Vector3.ONE * 4e6, Vector3.ONE * 8e6)
	_neb_wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wsh := Shader.new()
	wsh.code = WISP_SHADER
	_neb_wisp_mat = ShaderMaterial.new()
	_neb_wisp_mat.shader = wsh
	_neb_wisps.material_override = _neb_wisp_mat
	_neb_wisps.visible = false
	holder.add_child(_neb_wisps)

## How deep you are in the deepest cloud (0..1), and which one.
func _nebula_depth(p: Vector3) -> void:
	var best := 0.0
	var idx := -1
	for i in nebulae.size():
		var nd: Dictionary = nebulae[i]
		var r: float = nd["radius"]
		var k := clampf((r - p.distance_to(nd["center"])) / (r * 0.35), 0.0, 1.0)
		if k > best:
			best = k
			idx = i
	in_nebula = best
	nebula_now = idx
	if idx >= 0: nebula_tint = nebulae[idx]["color"]

func nebula_name() -> String:
	if nebula_now < 0 or nebula_now >= nebulae.size(): return ""
	return str(nebulae[nebula_now]["name"])

## v1.9z: the cloud closing round you: a big shell in the haze's colour round the camera, opaque deep inside, so the
## sky, stars and far planets are gone (the phone renderer does not fog the sky itself). Nearer things show in front.
var _dome: MeshInstance3D
var dome_alpha := 0.0
const DOME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 col : source_color = vec4(1.0);
uniform float contrast = 1.0;
uniform float drift = 0.0;
uniform float scale = 2.2;        // v6.7: the nebula uses a big scale (no repeating pattern)
uniform float flash = 0.0;        // v6.7 (owner): lightning lights the cloud walls from inside
uniform vec3 flash_dir = vec3(0.0, 0.0, -1.0);
varying vec3 dir;
void vertex() { dir = VERTEX; }
// sampled by direction on all three axes (no seam, no pinch at the top and bottom like a wrapped picture)
float tri(vec3 p, vec3 w) { return texture(noise, p.yz).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z; }
void fragment() {
	vec3 n = normalize(dir);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = n * scale + vec3(drift, drift * 0.3, drift * 0.6);
	float v = tri(p, w) * 0.65 + tri(p * 2.7 + 0.37, w) * 0.35;
	v = clamp((v - 0.5) * 2.4 + 0.5, 0.0, 1.0);   // billows, not a flat wash
	vec3 c = col.rgb * mix(1.0, mix(0.4, 1.35, v), contrast);
	float lit = pow(max(dot(n, normalize(flash_dir)), 0.0), 3.0) * flash;   // the bolt's side of the cloud glows
	c += vec3(0.85, 0.92, 1.0) * (lit * (0.6 + 0.8 * v) + flash * 0.25);
	ALBEDO = c;
	ALPHA = col.a;
}
"""
## The shell round the camera: in a cloud (its colour, billowing) or deep in a planet's atmosphere (bright and even,
## the sky's colour), so space fades out and the next view fades in without a black gap.
func _cloud_dome(a: float, col: Color, contrast := 1.0) -> void:
	dome_alpha = a
	if a <= 0.01:
		if is_instance_valid(_dome): _dome.visible = false
		return
	if not is_instance_valid(_dome):
		_dome = MeshInstance3D.new()
		_dome.name = "CloudDome"
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 32
		sm.rings = 16
		_dome.mesh = sm
		var sh := Shader.new()
		sh.code = DOME_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.render_priority = -10
		var nt := NoiseTexture2D.new()   # billowing cloud walls, not a flat colour
		nt.width = 256
		nt.height = 256
		nt.seamless = true
		nt.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.012
		fn.fractal_octaves = 5
		nt.noise = fn
		m.set_shader_parameter("noise", nt)
		_dome.material_override = m
		_dome.top_level = true
		_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dome.extra_cull_margin = 16384.0
		add_child(_dome)
	_dome.visible = true
	_dome.global_position = cam.global_position if is_instance_valid(cam) else player.global_position
	_dome.scale = Vector3.ONE * minf(Data.NEBULA_DOME_R, cam.far * 0.9 if is_instance_valid(cam) else Data.NEBULA_DOME_R)
	var mat := _dome.material_override as ShaderMaterial
	mat.set_shader_parameter("col", Color(col.darkened(0.15 * contrast), a))
	mat.set_shader_parameter("contrast", contrast)
	mat.set_shader_parameter("drift", fmod(time * 0.01, 100.0))   # the walls drift slowly
	var neb: bool = in_nebula > 0.001
	mat.set_shader_parameter("scale", Data.NEBULA_DOME_SCALE if neb else 2.2)
	mat.set_shader_parameter("flash", nebula_flash if neb else 0.0)
	if neb and nebula_now >= 0 and nebula_now < nebulae.size(): mat.set_shader_parameter("flash_dir", (nebulae[nebula_now]["flash_at"] as Vector3) - _dome.global_position)

## The planet's daytime sky colour (from its surface biome), pale toward white; plain white when it has no surface.
func _sky_color_of(body: Node3D) -> Color:
	var pid: String = str(body.get_meta("info", {}).get("id", ""))
	if pid != "" and Surface.has_surface(pid):
		var b: Dictionary = Surface.biome(pid, 4 if Surface.grid(pid) == 3 else 0)
		return (b.get("sky", b.get("horizon", Color.WHITE)) as Color).lerp(Color.WHITE, 0.55)
	return Color(0.92, 0.95, 1.0)

## v1.9z (owner: "inside the atmosphere it should be white, not space"): the deeper you go into a planet's air, the
## more the sky's own colour closes round you, so the entry flows into the surface instead of through black space.
var atmo_color := Color.WHITE
func _update_atmo_dome() -> void:
	if surface_mode or in_nebula > 0.001: return
	if atmo_depth <= 0.0:
		if dome_alpha > 0.0 and not _neb_fog_on: _cloud_dome(0.0, Color.BLACK)
		return
	_cloud_dome(clampf(atmo_depth * 1.25, 0.0, 1.0), atmo_color, 0.35)

func nebula_weather() -> String:
	if nebula_now < 0 or nebula_now >= nebulae.size(): return ""
	return str(nebulae[nebula_now].get("weather", ""))

## v1.9z: a rock-field cloud: drifting rocks through its middle (they block you like the belt's), one batch.
func _nebula_rocks(holder: Node3D, nd: Dictionary, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rock_mesh(hash(sys_id) + 91, false)
	mm.instance_count = Data.NEBULA_ROCKS
	var r: float = nd["radius"]
	# v10.4 (owner: "they had asteroids in the clouds"): the rocks gather in a few drifting clumps (Freelancer style),
	# some of them along the buoy line, so flying through the murk you pass real rock fields, not one rock a km
	var clumps: Array = []
	for k in Data.NEBULA_ROCK_CLUMPS:
		clumps.append((nd["center"] as Vector3) + Vector3(rng.randfn(0, 1), rng.randfn(0, 0.35), rng.randfn(0, 1)).normalized() * rng.randf_range(r * 0.05, r * 0.6))
	var cr: float = minf(r * 0.12, Data.NEBULA_ROCK_CLUMP_R)
	for i in Data.NEBULA_ROCKS:
		var p: Vector3 = (clumps[i % clumps.size()] as Vector3) + Vector3(rng.randfn(0, 1), rng.randfn(0, 0.45), rng.randfn(0, 1)) * cr * 0.5
		var rr := lerpf(Data.NEBULA_ROCK_SIZE[0], Data.NEBULA_ROCK_SIZE[1], pow(rng.randf(), 2.0))
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * rr), p))
		rocks.append([p, rr * 1.05])
	var mi := MultiMeshInstance3D.new()
	mi.name = "NebulaRocks"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	nd["rocks_n"] = Data.NEBULA_ROCKS

## v1.9z: the weather round the ship inside a cloud: snow flakes drifting, rain streaks (longer the faster you fly),
## dust in a rock field. One batch; each flake is kept within NEBULA_WX_RANGE of the ship.
var _neb_wx: MultiMeshInstance3D
var _neb_wx_mat: ShaderMaterial
var _wx_kind := ""
static var _wx_sh: Shader
func _weather_shader() -> Shader:
	if _wx_sh != null: return _wx_sh
	_wx_sh = Shader.new()
	_wx_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 dir = vec3(0.0, -1.0, 0.0);
uniform float len = 4.0;
uniform float wid = 0.12;
uniform vec4 col : source_color = vec4(1.0);
uniform float alpha = 0.6;
void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 d = normalize(dir);
	vec3 side = normalize(cross(d, cam - w) + vec3(0.0001));
	vec3 p = w + d * VERTEX.y * len + side * VERTEX.x * wid;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float tail = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = col.rgb;
	ALPHA = clamp(alpha * edge * tail * 1.6, 0.0, 1.0);
}
"""
	return _wx_sh

func _update_weather(dt: float) -> void:
	var kind := nebula_weather() if in_nebula > 0.05 else ""
	if kind == "":
		if is_instance_valid(_neb_wx): _neb_wx.visible = false
		return
	if not is_instance_valid(_neb_wx):
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = Data.NEBULA_WX
		_neb_wx = MultiMeshInstance3D.new()
		_neb_wx.name = "NebulaWeather"
		_neb_wx.multimesh = mm
		_neb_wx.top_level = true
		_neb_wx.custom_aabb = AABB(-Vector3.ONE * 4e6, Vector3.ONE * 8e6)
		_neb_wx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_neb_wx_mat = ShaderMaterial.new()
		_neb_wx_mat.shader = _weather_shader()
		_neb_wx.material_override = _neb_wx_mat
		add_child(_neb_wx)
		_wx_kind = ""
	_neb_wx.visible = true
	var pp: Vector3 = player.global_position
	var R: float = Data.NEBULA_WX_RANGE
	var mm2 := _neb_wx.multimesh
	if kind != _wx_kind:   # scatter afresh round the ship
		_wx_kind = kind
		for i in mm2.instance_count:
			mm2.set_instance_transform(i, Transform3D(Basis(), pp + Vector3(_rng.randf_range(-R, R), _rng.randf_range(-R, R), _rng.randf_range(-R, R))))
	var fall := Vector3(0.6, -1.0, 0.25).normalized()
	var fv := Vector3.ZERO
	var col := Color(1, 1, 1)
	var alpha := 0.55
	var ln := 1.0
	var wd := 0.5
	match kind:
		"snow":
			fv = fall * 5.0
			col = Color(0.95, 0.97, 1.0)
			alpha = 0.9
			ln = 0.9
			wd = 0.9
		"rain", "storm":
			fv = fall * 70.0
			col = nebula_tint.lightened(0.7)
			alpha = 0.7
			wd = 0.16
		"rocks":
			fv = Vector3(1.5, -0.4, 0.8)
			col = Color(0.75, 0.7, 0.62)
			alpha = 0.6
			ln = 0.6
			wd = 0.6
	var rel := fv - vel   # what the eye sees: the weather's motion against the ship's
	if kind in ["rain", "storm"]: ln = clampf(rel.length() * 0.07, 2.5, 14.0)
	elif vel.length() > 40.0: ln = maxf(ln, minf(vel.length() * 0.03, 6.0))   # flakes stretch into streaks at speed
	_neb_wx_mat.set_shader_parameter("dir", rel.normalized() if rel.length() > 0.1 else Vector3.DOWN)
	_neb_wx_mat.set_shader_parameter("len", ln)
	_neb_wx_mat.set_shader_parameter("wid", wd)
	_neb_wx_mat.set_shader_parameter("col", col.lerp(Color(0.9, 0.95, 1.0), nebula_flash * 0.8))
	_neb_wx_mat.set_shader_parameter("alpha", alpha * clampf(in_nebula * 1.5, 0.0, 1.0) * (1.0 + nebula_flash))
	var ahead: Vector3 = vel.normalized() if vel.length() > 8.0 else -player.global_basis.z
	for i in mm2.instance_count:
		var t := mm2.get_instance_transform(i)
		t.origin += fv * dt
		var off := t.origin - pp
		if absf(off.x) > R or absf(off.y) > R or absf(off.z) > R:   # left behind: back in front of the ship
			t.origin = pp + ahead * _rng.randf_range(0.0, R * 0.9) + Vector3(_rng.randf_range(-R, R), _rng.randf_range(-R, R), _rng.randf_range(-R, R)) * 0.8
		mm2.set_instance_transform(i, t)

## Lightning, the fog and the streaming smoke, every frame.
## v13.234 (owner: "the ship that appeared in the cloud comes in as a white silhouette, make it more its true colour"):
## inside a cloud, a ship close to you (the boarding target, any ship) is drawn in its own colours, not the white haze;
## further off it still fades into the cloud (hidden ships stay hidden).
var _fogc_t := 0.0
var fog_clear_ships := 0
func _update_wisps(dt: float, pp: Vector3) -> void:
	if not is_instance_valid(_neb_wisps): return
	_neb_wisps.visible = Data.NEBULA_WISPS > 0 and in_nebula > 0.02
	if not _neb_wisps.visible: return
	var spd := vel.length()
	var ahead: Vector3 = vel / spd if spd > 8.0 else -player.global_basis.z
	_neb_wisp_mat.set_shader_parameter("tint", nebula_tint.lerp(Data.NEBULA_MIST, Data.NEBULA_MIST_MIX * 0.6))
	_neb_wisp_mat.set_shader_parameter("alpha", Data.NEBULA_WISP_ALPHA * clampf(in_nebula * 1.4, 0.0, 1.0))
	# along the way you fly (streaks rushing past); slow: they lie as they drift
	var sd: Vector3 = ahead if spd > 8.0 else Vector3(cos(time * 0.05), 0.15, sin(time * 0.05))
	_neb_wisp_mat.set_shader_parameter("sdir", sd)
	_neb_wisp_mat.set_shader_parameter("stretch", 1.0 + clampf(spd / 300.0, 0.0, 1.5))
	var cp: Vector3 = cam.global_position if is_instance_valid(cam) else pp
	var R: float = Data.NEBULA_WISP_RANGE
	var mm := _neb_wisps.multimesh
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		t.origin += (_wisp_drift[i] as Vector3) * dt   # curling slowly on its own
		var rel := t.origin - cp
		if rel.length() < R and rel.dot(ahead) > -R * 0.15: 
			mm.set_instance_transform(i, t)
			continue
		var side := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.6), _rng.randfn(0, 1))
		side -= ahead * side.dot(ahead)
		t.origin = pp + ahead * _rng.randf_range(R * 0.25, R * 0.9) + side.normalized() * _rng.randf_range(40.0, R * 0.45)
		mm.set_instance_transform(i, t)

func _fog_clear_ships(dt: float) -> void:
	# v13.236 (owner: "I would still like to see a little bit of the cloud fogginess around this big ship"): the
	# ship keeps the cloud's haze; the fog thins while a ship is near you, so its colours show through
	_fogc_t -= dt
	if _fogc_t <= 0.0 and is_instance_valid(player):
		_fogc_t = 0.5
		var near := INF
		for c in get_children():
			if c is Node3D and str(c.get_meta("kind", "")) == "board_target": near = minf(near, (c as Node3D).global_position.distance_to(player.global_position) - float(c.get_meta("radius", 0.0)))
		for en in enemies:
			if en is Dictionary and is_instance_valid((en as Dictionary).get("node", null)):
				var nn: Node3D = en["node"]
				if float((en as Dictionary).get("def", {}).get("hit_r", 0.0)) >= 120.0: near = minf(near, nn.global_position.distance_to(player.global_position))
		_puff_clear_ships()
		_ship_fog_want = 1.0 if near == INF else lerpf(Data.NEBULA_NEAR_SHIP_FOG, 1.0, clampf((near - Data.NEBULA_SHIP_CLEAR * 0.5) / (Data.NEBULA_SHIP_CLEAR * 0.5), 0.0, 1.0))
		if not esc_film.is_empty(): _ship_fog_want = Data.NEBULA_FILM_FOG   # v13.238 (owner: "on the final explosion the ship was hard to see"): the cloud thins right out for the film
		fog_clear_ships = 1 if _ship_fog_want < 0.99 else 0
	ship_fog_k = move_toward(ship_fog_k, _ship_fog_want, dt * 0.8)
var _ship_fog_want := 1.0
## v13.238 (owner: "something is clipping out part of the ship; from a distance it should be more transparent"): the
## cloud puffs are flat pictures; one standing across a big ship cut it with a hard line. Puffs inside or touching the
## nearest big ships thin out (Data.NEBULA_CLEAR_SHIPS of them); the cloud round them stays.
var puff_clear_n := 0   # (checks)
func _puff_clear_ships() -> void:
	if nebulae.is_empty(): return
	var cand: Array = []
	var pp := player.global_position
	for c in get_children():
		if c is Node3D and str(c.get_meta("kind", "")) == "board_target":
			cand.append([(c as Node3D).global_position, _ship_clear_r(c as Node3D)])
	for en in enemies:
		if en is Dictionary and is_instance_valid((en as Dictionary).get("node", null)) and float((en as Dictionary).get("def", {}).get("hit_r", 0.0)) >= 120.0:
			cand.append([(en["node"] as Node3D).global_position, _ship_clear_r(en["node"])])
	if not esc_film.is_empty():   # the ship going up in the film: the puffs clear well round it (the blast fills that space)
		cand.append([esc_film["at"], float(esc_film["r"]) * Data.NEBULA_FILM_CLEAR])
	cand.sort_custom(func(a, b): return (a[0] as Vector3).distance_to(pp) < (b[0] as Vector3).distance_to(pp))
	var arr: Array = []
	for i in Data.NEBULA_CLEAR_SHIPS:
		if i < cand.size(): arr.append(Vector4(cand[i][0].x, cand[i][0].y, cand[i][0].z, float(cand[i][1])))
		else: arr.append(Vector4.ZERO)
	puff_clear_n = mini(cand.size(), Data.NEBULA_CLEAR_SHIPS)
	for nd in nebulae:
		if nd.has("mat") and nd["mat"] is ShaderMaterial: (nd["mat"] as ShaderMaterial).set_shader_parameter("clear_ships", arr)

func _ship_clear_r(n: Node3D) -> float:   # how far a ship reaches (its hull box, else its radius)
	if n.has_meta("hit_half"): return (n.get_meta("hit_half") as Vector3).length()
	return float(n.get_meta("radius", 200.0))

var ship_fog_k := 1.0   # the cloud's fog x this (thinner while a big ship is near you)

func _update_nebulae(dt: float) -> void:
	if boarding:   # v13.541 (owner: "there was black area when I walk through generator"): the nebula's fog and cloud dome
		# were still on inside the ship, swallowing the big rooms' walls; no space weather indoors
		if _neb_fog_on and is_instance_valid(env):
			env.environment.fog_enabled = false
			_neb_fog_on = false
			_cloud_dome(0.0, Color.BLACK)
		return
	if nebulae.is_empty() or surface_mode: return
	var pp: Vector3 = player.global_position
	nebula_flash = 0.0
	for i in nebulae.size():
		var nd: Dictionary = nebulae[i]
		var r: float = nd["radius"]
		nd["next_flash"] = float(nd["next_flash"]) - dt
		if float(nd["next_flash"]) <= 0.0:
			var fe: Array = Data.NEBULA_STORM_FLASH if nd.get("weather", "") == "storm" else Data.NEBULA_FLASH_EVERY
			nd["next_flash"] = _rng.randf_range(fe[0], fe[1])
			var pts: PackedVector3Array = nd["pts"]
			nd["flash_at"] = (nd["center"] as Vector3) + pts[_rng.randi() % pts.size()]
			nd["flash_t"] = 0.0
			nebula_flashes += 1
			(nd["mat"] as ShaderMaterial).set_shader_parameter("flash_pos", nd["flash_at"])
			var far := pp.distance_to(nd["flash_at"])
			if far < r * 1.6: Sfx.play("thunder_lightning", -6.0 - 14.0 * clampf(far / (r * 1.6), 0.0, 1.0), _rng.randf_range(0.85, 1.05))   # thunder (v13.522: the real one)
		var ft: float = nd["flash_t"]
		if ft < 0.0: continue
		ft += dt
		nd["flash_t"] = ft
		var amt := 0.0   # flicker, flicker, then fade
		if ft < 0.07: amt = 1.0
		elif ft < 0.13: amt = 0.2
		elif ft < 0.21: amt = 0.85
		elif ft < 0.7: amt = 0.85 * (1.0 - (ft - 0.21) / 0.49)
		else: nd["flash_t"] = -1.0
		(nd["mat"] as ShaderMaterial).set_shader_parameter("flash_amt", amt)
		if i == nebula_now: nebula_flash = maxf(nebula_flash, amt * clampf(1.0 - pp.distance_to(nd["flash_at"]) / r, 0.0, 1.0))
	# real fog inside: thickens the deeper you go
	var e: Environment = env.environment if is_instance_valid(env) else null
	if e != null:
		if in_nebula > 0.001:
			var clear := 1.0 - Data.BEACON_HAZE_CLEAR * beacon_lit
			if not _neb_fog_on:
				e.fog_enabled = true
				e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
				e.fog_light_energy = 1.0
				_neb_fog_on = true
			if _fog_noise == null:
				_fog_noise = FastNoiseLite.new()
				_fog_noise.frequency = 1.0 / Data.NEBULA_FOG_PATCH
			var patch := 0.5 + 0.5 * _fog_noise.get_noise_3dv(pp)   # v13.259: thicker in some places, clearer in others
			e.fog_density = Data.NEBULA_FOG_DENSITY * Data.NEBULA_FOG_K * pow(in_nebula, 1.5) * clear * ship_fog_k * lerpf(Data.NEBULA_FOG_PATCHY[0], Data.NEBULA_FOG_PATCHY[1], patch)
			# v6.7 (owner, Freelancer): inside it is a white, misty, smoky cloud, tinted only a little by the cloud's colour
			e.fog_light_color = nebula_tint.lerp(Data.NEBULA_MIST, Data.NEBULA_MIST_MIX).lerp(Data.BEACON_LIGHT_COLOR, beacon_lit * 0.5).lerp(Color(0.92, 0.95, 1.0), nebula_flash * 0.7)
			e.fog_sky_affect = clampf(in_nebula * 1.6, 0.0, 1.0) * clear * Data.NEBULA_SKY_HIDE   # (v13.259: the stars still show faintly)
			_cloud_dome(clampf(in_nebula * 1.6, 0.0, 1.0) * clear * Data.NEBULA_DOME_K, e.fog_light_color, Data.NEBULA_DOME_CONTRAST)   # v13.259: the cloud-pattern ball round you, way down
		elif _neb_fog_on:
			e.fog_enabled = false
			_neb_fog_on = false
			_cloud_dome(0.0, Color.BLACK)
	_fog_clear_ships(dt)
	# smoke streaming past: puffs left behind are put back ahead of the ship
	if not is_instance_valid(_neb_stream): return
	_neb_stream.visible = in_nebula > 0.02
	_update_wisps(dt, pp)
	if not _neb_stream.visible:
		if is_instance_valid(_neb_wx): _neb_wx.visible = false
		return
	_neb_stream_mat.set_shader_parameter("tint", nebula_tint.lerp(Data.NEBULA_MIST, Data.NEBULA_MIST_MIX).lightened(0.1))
	_neb_stream_mat.set_shader_parameter("alpha", Data.NEBULA_STREAM_ALPHA * in_nebula)
	var mm := _neb_stream.multimesh
	var R: float = Data.NEBULA_STREAM_RANGE
	var ahead: Vector3 = vel.normalized() if vel.length() > 8.0 else -player.global_basis.z
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		if t.origin.distance_to(pp) < R: continue
		var side := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.7), _rng.randfn(0, 1)) * R * 0.45
		t.origin = pp + ahead * _rng.randf_range(R * 0.35, R * 0.95) + side
		mm.set_instance_transform(i, t)
	_update_weather(dt)

## v1.4r: the light beacon station, hidden in the nebula. Its lamp is a real light (it lights ships, rocks and the
## station itself) plus a bright halo that lights up the cloud around it; the cloud puffs nearest the lamp are brightened.
var beacon: Node3D
var beacon_light: OmniLight3D
var beacon_glow: MeshInstance3D
var beacon_core: MeshInstance3D
var beacon_model: MeshInstance3D
var beacon_puffs: Array = []
var beacon_lit := 0.0   # 0..1 how strongly the lamp lights where the ship is (clears the nebula haze, helps the sensors)
static func has_beacon(id: String, system: Dictionary) -> bool:
	return id in Data.BEACON_SYSTEMS or str(system.get("faction", "")) in Data.BEACON_FACTIONS

func _build_beacon() -> void:
	beacon = null
	beacon_light = null
	beacon_glow = null
	beacon_core = null
	beacon_model = null
	if surface_mode: return
	# v1.4v: a station that IS a beacon (Greywhistle, Hushmark) carries the lamp itself
	if is_instance_valid(station) and sys["station"].get("lamp", false):
		_lamp(station, Vector3(0, Data.BEACON_LAMP_Y * STATION_WIDTH * float(Data.STATION_MODEL_SCALE.get(str(sys["station"].get("model", "")), 1.0)), 0))
		return
	if not has_beacon(sys_id, sys) or nebula_radius <= 1.0: return
	beacon = Node3D.new()
	beacon.name = "Light Beacon"
	beacon.position = nebula_center
	beacon.set_meta("kind", "landmark")
	beacon.set_meta("radius", Data.BEACON_SIZE * 0.5)
	beacon.set_meta("info", {"id": sys_id + "_beacon", "name": "Light Beacon", "kind": "station", "pos": nebula_center, "color": Data.BEACON_LIGHT_COLOR,
		"desc": "A lighthouse station hidden in the cloud. Its lamp lights the way through."})
	add_child(beacon)
	var body := Node3D.new()
	body.name = "Body"
	beacon.add_child(body)
	# code-made tower until the structures pack is in
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 10
	cyl.rings = 1
	_mesh(body, cyl, Vector3.ZERO, Color(0.7, 0.74, 0.82), Vector3(7, Data.BEACON_SIZE * 0.6, 7))
	_mesh(body, BoxMesh.new(), Vector3.ZERO, Color(0.55, 0.6, 0.7), Vector3(Data.BEACON_SIZE, 3, 6))
	_mesh(body, BoxMesh.new(), Vector3.ZERO, Color(0.55, 0.6, 0.7), Vector3(6, 3, Data.BEACON_SIZE))
	beacon.set_meta("body", body)
	_lamp(beacon, Vector3(0, Data.BEACON_LAMP_Y * Data.BEACON_SIZE, 0))
	_beacon_model()
	if beacon_model == null and not Packs.pack_ready.is_connected(_on_beacon_pack): Packs.pack_ready.connect(_on_beacon_pack)

## The lamp: a real light, a bright star, a halo and lit cloud puffs, at `lamp` on `host` (a beacon or a station).
func _lamp(host: Node3D, lamp: Vector3) -> void:
	beacon_light = OmniLight3D.new()
	beacon_light.name = "Lamp"
	beacon_light.position = lamp
	beacon_light.light_color = Data.BEACON_LIGHT_COLOR
	beacon_light.light_energy = Data.BEACON_LIGHT_ENERGY
	beacon_light.omni_range = Data.BEACON_LIGHT_RANGE
	beacon_light.omni_attenuation = 0.6
	beacon_light.shadow_enabled = false
	host.add_child(beacon_light)
	beacon_glow = MeshInstance3D.new()
	beacon_glow.name = "Glow"
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	beacon_glow.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.billboard_keep_scale = true
	gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var gi := Image.create(96, 96, false, Image.FORMAT_RGBA8)   # soft round falloff, made here (no art file)
	for y in 96:
		for x in 96:
			var r := Vector2(x - 47.5, y - 47.5).length() / 48.0
			var a := clampf(1.0 - r, 0.0, 1.0)
			gi.set_pixel(x, y, Color(1, 1, 1, pow(a, 1.6) * 0.75 + pow(a, 6.0) * 0.25))
	var gt := ImageTexture.create_from_image(gi)
	gm.albedo_texture = gt
	gm.albedo_color = Color(Data.BEACON_LIGHT_COLOR, Data.BEACON_GLOW_ALPHA)
	beacon_glow.material_override = gm
	beacon_glow.position = lamp
	beacon_glow.scale = Vector3.ONE * Data.BEACON_GLOW_SIZE
	beacon_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(beacon_glow)
	beacon_core = MeshInstance3D.new()   # the lamp itself: a small, very bright star
	beacon_core.name = "Core"
	beacon_core.mesh = q
	var cm := gm.duplicate() as StandardMaterial3D
	cm.albedo_color = Color(1, 1, 1, 1)
	beacon_core.material_override = cm
	beacon_core.position = lamp
	beacon_core.scale = Vector3.ONE * Data.BEACON_CORE_SIZE
	beacon_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(beacon_core)
	# the cloud round the lamp, lit by it: a few big soft puffs in the lamp's colour
	var ctex := _cloud_texture(Data.BEACON_LIGHT_COLOR.lerp(nebula_color, 0.35), hash(sys_id) + 11)
	beacon_puffs = []
	for i in Data.BEACON_PUFFS:
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.billboard_keep_scale = true
		pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pm.albedo_texture = ctex
		pm.albedo_color = Color(1, 1, 1, Data.BEACON_PUFF_ALPHA)
		var puff := MeshInstance3D.new()
		puff.mesh = q
		puff.material_override = pm
		var dir := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.45), _rng.randfn(0, 1)).normalized()
		puff.position = lamp + dir * _rng.randf_range(Data.BEACON_SIZE * 0.9, Data.BEACON_GLOW_SIZE * 0.7)
		puff.scale = Vector3.ONE * _rng.randf_range(0.5, 0.9) * Data.BEACON_GLOW_SIZE
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(puff)
		beacon_puffs.append(puff)

func _on_beacon_pack(_name: String) -> void: _beacon_model()

## Swap the code-made tower for the owner's beacon model once the structures pack is in.
func _beacon_model() -> void:
	if beacon_model != null or not is_instance_valid(beacon): return
	var path := "res://assets/structures/light_beacon_station.glb"
	if not (Packs.is_ready("structures") and ResourceLoader.exists(path)): return
	var sc := (load(path) as PackedScene).instantiate()
	var found := sc.find_children("*", "MeshInstance3D", true, false)
	if not found.is_empty():
		var body: Node3D = beacon.get_meta("body")
		for ch in body.get_children(): (ch as Node3D).visible = false
		beacon_model = MeshInstance3D.new()
		beacon_model.mesh = (found[0] as MeshInstance3D).mesh
		beacon_model.scale = Vector3.ONE * Data.BEACON_SIZE
		beacon_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(beacon_model)
	sc.free()

## v10.4 (owner: "the satellite with a light beacon is good to have in those clouds, to show direction"): every cloud
## has a line of small beacon buoys running through it, from the side facing the main station to its gate (a gate
## cloud) or out the far side. Their lights shine through the fog and a pulse runs along the line toward the way out,
## so inside the murk you can always see which way to go. One batch of lights per cloud (the pulse is in the shader),
## plus the owner's beacon model, small, under each light once the structures pack is in.
var buoys: Array = []        # [{pos, cloud, i, n}] every buoy in the system (checks, the haze near a lamp)
var _buoy_holder: Node3D
static var _buoy_sh: Shader
static func buoy_shader() -> Shader:
	if _buoy_sh != null: return _buoy_sh
	_buoy_sh = Shader.new()
	_buoy_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rate = 0.5;
uniform float min_ang = 0.02;
varying float v_k;
void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	float d = distance(wpos, INV_VIEW_MATRIX[3].xyz);
	float sc = max(length(MODEL_MATRIX[0].xyz), d * min_ang);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sc, INV_VIEW_MATRIX[1] * sc, INV_VIEW_MATRIX[2] * sc, vec4(wpos, 1.0));
	float idx = INSTANCE_CUSTOM.x;
	float n = max(INSTANCE_CUSTOM.y, 1.0);
	float ph = fract(TIME * rate * 4.0 / n - idx / n);
	v_k = 0.35 + 0.65 * pow(1.0 - min(ph, 1.0 - ph) * 2.0, 6.0) + INSTANCE_CUSTOM.z;
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = tint.rgb * t.rgb * v_k;
	ALPHA = t.a * clamp(v_k, 0.0, 1.0);
}
"""
	return _buoy_sh

## Where a cloud's buoys go: from its edge facing the main station to its gate (or out the far side), evenly.
static func buoy_points(nd: Dictionary, station_pos: Vector3, gate_pos: Vector3, n: int) -> Array:
	var c: Vector3 = nd["center"]
	var r: float = float(nd["radius"])
	var to_st := station_pos - c
	to_st.y = 0.0
	var dir := to_st.normalized() if to_st.length() > 1.0 else Vector3(1, 0, 0)
	var a := c + dir * r * Data.BUOY_REACH
	var b := gate_pos if gate_pos != Vector3.INF else c - dir * r * Data.BUOY_REACH
	var side := dir.cross(Vector3.UP).normalized()
	var out: Array = []
	for i in n:
		var k := float(i) / float(maxi(n - 1, 1))
		var p := a.lerp(b, k) + side * sin(k * PI) * r * 0.12   # a gentle bend: a lane, not a ruler line
		out.append(p)
	return out

func _build_buoys() -> void:
	buoys.clear()
	if is_instance_valid(_buoy_holder): _buoy_holder.queue_free()
	_buoy_holder = null
	if surface_mode or nebulae.is_empty(): return
	_buoy_holder = Node3D.new()
	_buoy_holder.name = "Buoys"
	add_child(_buoy_holder)
	var st: Vector3 = sys["station"]["pos"]
	var mat := ShaderMaterial.new()
	mat.shader = buoy_shader()
	mat.set_shader_parameter("tex", _buoy_glow_tex())
	mat.set_shader_parameter("tint", Data.BEACON_LIGHT_COLOR)
	mat.set_shader_parameter("rate", Data.BUOY_PULSE_RATE)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	for ci in nebulae.size():
		var nd: Dictionary = nebulae[ci]
		var gp := Vector3.INF
		if str(nd.get("gate", "")) != "":
			for g in sys.get("gates", []):
				if str(g.get("id", "")) == str(nd["gate"]): gp = g["pos"]
		var n: int = Data.BUOYS_PER_CLOUD
		var pts := buoy_points(nd, st, gp, n)
		var c: Vector3 = nd["center"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = n * 2   # the soft halo and the bright star at each lamp
		for i in n:
			var lp: Vector3 = (pts[i] as Vector3) - c
			mm.set_instance_transform(i * 2, Transform3D(Basis().scaled(Vector3.ONE * Data.BUOY_GLOW), lp))
			mm.set_instance_custom_data(i * 2, Color(i, n, 0.0, 0.0))
			mm.set_instance_transform(i * 2 + 1, Transform3D(Basis().scaled(Vector3.ONE * Data.BUOY_GLOW * 0.22), lp))
			mm.set_instance_custom_data(i * 2 + 1, Color(i, n, 0.6, 0.0))
			buoys.append({"pos": pts[i], "cloud": ci, "i": i, "n": n})
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BuoyLights%d" % ci
		mmi.multimesh = mm
		mmi.position = c
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(-Vector3.ONE * float(nd["radius"]) * 2.0, Vector3.ONE * float(nd["radius"]) * 4.0)
		_buoy_holder.add_child(mmi)
	_buoy_models()
	if not Packs.is_ready("structures") and not Packs.pack_ready.is_connected(_on_buoy_pack): Packs.pack_ready.connect(_on_buoy_pack)

func _on_buoy_pack(pk: String) -> void:
	if pk == "structures" and is_inside_tree(): _buoy_models()

## The owner's beacon model, small, under each buoy light (one batch per cloud), once the structures pack is in.
func _buoy_models() -> void:
	if not is_instance_valid(_buoy_holder) or _buoy_holder.has_node("BuoyModels0"): return
	var path := "res://assets/structures/light_beacon_station.glb"
	if not (Packs.is_ready("structures") and ResourceLoader.exists(path)): return
	var sc := (load(path) as PackedScene).instantiate()
	var found := sc.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	sc.free()
	if mesh == null: return
	var low: Mesh = mesh   # v13.389 (owner: "fix the lag"): far off, a 1,500-triangle copy (the full 30,000 only near you)
	if ResourceLoader.exists(Data.BUOY_LOW_GLB):
		var lsc := (load(Data.BUOY_LOW_GLB) as PackedScene).instantiate()
		var lf := lsc.find_children("*", "MeshInstance3D", true, false)
		if not lf.is_empty(): low = (lf[0] as MeshInstance3D).mesh
		lsc.free()
	for ci in nebulae.size():
		var c: Vector3 = nebulae[ci]["center"]
		var mine := buoys.filter(func(b): return int(b["cloud"]) == ci)
		var xs: Array = []
		for k in mine.size():
			var lamp_up := Vector3(0, Data.BEACON_LAMP_Y * Data.BUOY_SIZE, 0)
			xs.append(Transform3D(Basis(Vector3.UP, float(k) * 0.9).scaled(Vector3.ONE * Data.BUOY_SIZE), (mine[k]["pos"] as Vector3) - c - lamp_up))
		var hold := Node3D.new()
		hold.name = "BuoyModels%d" % ci
		hold.position = c
		_buoy_holder.add_child(hold)
		_lod_set(hold, low, mesh, xs, Data.BUOY_NEAR, "Buoys")

## v13.389 (owner: "fix the lag"): a repeated prop (lane rings, cloud buoys) drawn as two batches: everything in a
## light copy, and the few within near_d of you swapped for the full model (checked a few times a second). Before,
## every ring and buoy in the system was drawn in full: 3.5 million triangles a frame with no enemy in sight.
var _lod_sets: Array = []
var _lodset_t := 0.0
func _lod_set(parent: Node3D, far_mesh: Mesh, near_mesh: Mesh, xfs: Array, near_d: float, nm: String) -> void:
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.mesh = far_mesh
	fm.instance_count = xfs.size()
	for i in xfs.size(): fm.set_instance_transform(i, xfs[i])
	var far := MultiMeshInstance3D.new()
	far.name = nm + "Far"
	far.multimesh = fm
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(far)
	var nmm := MultiMesh.new()
	nmm.transform_format = MultiMesh.TRANSFORM_3D
	nmm.mesh = near_mesh
	nmm.instance_count = 0
	var near := MultiMeshInstance3D.new()
	near.name = nm + "Near"
	near.multimesh = nmm
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(near)
	_lod_sets.append({"far": far, "near": near, "xfs": xfs, "d": near_d, "cur": []})
	_lodset_t = 0.0

func _update_lod_sets(dt: float) -> void:
	_lodset_t -= dt
	if _lodset_t > 0.0 or _lod_sets.is_empty() or not is_instance_valid(player): return
	_lodset_t = Data.LOD_SWAP_EVERY
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else player.global_position
	for st: Dictionary in _lod_sets:
		var far: MultiMeshInstance3D = st["far"]
		if not is_instance_valid(far): continue
		var p := far.global_transform.affine_inverse() * eye
		var xfs: Array = st["xfs"]
		var d2: float = float(st["d"]) * float(st["d"])
		var now: Array = []
		for i in xfs.size():
			if ((xfs[i] as Transform3D).origin - p).length_squared() < d2: now.append(i)
		if now == st["cur"]: continue
		for i in st["cur"]: far.multimesh.set_instance_transform(i, xfs[i])
		for i in now: far.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), (xfs[i] as Transform3D).origin))
		var nm: MultiMesh = (st["near"] as MultiMeshInstance3D).multimesh
		nm.instance_count = now.size()
		for k in now.size(): nm.set_instance_transform(k, xfs[now[k]])
		st["cur"] = now

static var _buoy_tex: ImageTexture
static func _buoy_glow_tex() -> ImageTexture:
	if _buoy_tex != null: return _buoy_tex
	var gi := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - r, 0.0, 1.0)
			gi.set_pixel(x, y, Color(1, 1, 1, pow(a, 1.8) * 0.7 + pow(a, 8.0) * 0.3))
	gi.generate_mipmaps()
	_buoy_tex = ImageTexture.create_from_image(gi)
	return _buoy_tex

## Near a buoy its light thins the haze a little, like the big beacon (the strongest wins).
var buoy_near := 0.0   # (checks) 0..1 how close the nearest buoy is
var _buoy_t := 0.0
func _update_buoys() -> void:
	# v13.568 (owner: "dotted line of light ... breaks the illusion"): a cloud's buoy lights show only while you are inside
	# that cloud (where they point the way out); from outside a cloud is just a cloud
	if Data.BUOY_LIGHTS_INSIDE_ONLY and is_instance_valid(_buoy_holder):
		for ch in _buoy_holder.get_children():
			if str(ch.name).begins_with("BuoyLights"): (ch as Node3D).visible = int(str(ch.name).trim_prefix("BuoyLights")) == nebula_now
	if buoys.is_empty() or not is_instance_valid(player) or nebula_now < 0: 
		buoy_near = 0.0
		return
	_buoy_t -= get_process_delta_time()
	if _buoy_t <= 0.0:
		_buoy_t = 0.25
		var pp := player.global_position
		var best := INF
		for b in buoys:
			if int(b["cloud"]) == nebula_now: best = minf(best, pp.distance_to(b["pos"]))
		buoy_near = clampf(1.0 - best / Data.BUOY_LIGHT_RANGE, 0.0, 1.0)
	beacon_lit = maxf(beacon_lit, buoy_near * Data.BUOY_HAZE)

## The lamp breathes.
func _update_beacon() -> void:
	beacon_lit = 0.0
	if not is_instance_valid(beacon_light): return
	if is_instance_valid(player): beacon_lit = clampf(1.0 - player.global_position.distance_to(beacon_light.global_position) / Data.BEACON_LIGHT_RANGE, 0.0, 1.0)
	var k := 1.0 - Data.BEACON_PULSE * (0.5 + 0.5 * sin(time * TAU * Data.BEACON_PULSE_RATE))
	beacon_light.light_energy = Data.BEACON_LIGHT_ENERGY * k
	(beacon_glow.material_override as StandardMaterial3D).albedo_color = Color(Data.BEACON_LIGHT_COLOR, Data.BEACON_GLOW_ALPHA * k)
	if is_instance_valid(beacon_core): (beacon_core.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, k)

func _build_player() -> void:
	player = Node3D.new()
	player.name = "Player"
	add_child(player)
	set_player_model()

## v10.8 (owner: "these are unknown areas ... battleships where a lot of ships keep coming out until you neutralize
## them; the bigger the ship the more come out: vessels 5, battleships 10, stations 15"): every unknown area holds a
## Kaijurai nest. Each carrier keeps up to its brood of fighters in the air, launching a new one every few seconds while
## you are near, until it is destroyed; then its launches stop (the ones already out fight on). The total in the air is
## capped so phones keep up.
var nests: Array = []   # [{ent, kind, brood, kids, cd, woke}]
var nest_launches := 0   # (checks)
func _spawn_kaiju_nests() -> void:
	nests.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sys_id + "_nests")
	var pts: Array = sys.get("patrols", [])
	var anchor: Vector3 = sys["planet"]["pos"]
	var plan: Array = ["vessel", "battleship"]
	if rng.randf() < Data.NEST_HIVE_CHANCE or bool(sys["station"].get("hidden_hub", false)): plan.append("station")   # (v12.3: a hive always holds the hub's place)
	for i in plan.size():
		var kind: String = plan[i]
		var nd: Dictionary = Data.KAIJU_NEST[kind]
		var base: Vector3 = (pts[i % pts.size()] as Vector3) if not pts.is_empty() else anchor
		if kind == "station": base = anchor + ((sys["station"]["pos"] as Vector3) - anchor).normalized() * (float(sys["planet"]["radius"]) * 2.2 + 6000.0)
		if kind == "station" and bool(sys["station"].get("hidden_hub", false)): base = sys["station"]["pos"]
		var pos := base + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.2), rng.randf_range(-1, 1)) * 1500.0
		var e := spawn_unit(str(nd["unit"]), pos, pos, "", float(nd.get("scale", 1.0)))
		e["nest"] = kind
		# v12.3 (owner: "take their shield down, or get their power down to 50%, and you can board their satellite,
		# their vessels, their battleships"): every Kaijurai nest can be boarded, and is tougher out here
		e["faction"] = "Kaijurai"
		if SystemBuilder.is_unknown(sys): _toughen(e, Data.UNKNOWN_KAIJU_MULT)
		_solid_box(e["node"])
		_boardable(e)
		(e["node"] as Node3D).set_meta("nest", kind)
		nests.append({"ent": e, "kind": kind, "brood": int(nd["brood"]), "kids": [], "cd": rng.randf_range(0.5, 2.0), "woke": false})

## v12.68 (owner's spec): an uncharted square's zone fills it: wildlife, pirates, rogue drones or derelicts (no faction),
## or a Kaijurai brood (the v10.8 carriers). Its Level 3 ship turns up only here, now and then (Data.ZONE_L3).
## v12.70: the Tripo L3 ships from the sheets (not already playing a named L3), shared out over the four zones in turn
static func zone_tripo_l3(zone: String) -> Array:
	var ids: Array = []
	for k in AssetRegistry.ITEMS:
		if str(AssetRegistry.ITEMS[k].get("kind", "")) == "ship_l3" and not (k in AssetRegistry.MODELS.values()): ids.append(str(k))
	ids.sort()
	var order := ["pirates", "drones", "derelict", "wildlife"]
	var out: Array = []
	for i in ids.size(): if order[i % order.size()] == zone: out.append(ids[i])
	return out

static func l3_name(id: String) -> String:   # HL_SHIP_L3_DarkFleet_02 -> "Dark Fleet 02 (L3)"
	var core := id.trim_prefix("HL_SHIP_L3_")
	var words := ""
	for i in core.length():
		var ch := core[i]
		if ch == "_": words += " "
		elif i > 0 and ch == ch.to_upper() and ch != ch.to_lower() and core[i - 1] != "_": words += " " + ch
		else: words += ch
	return words + " (L3)"

var zone_kind := ""
var zone_units: Array = []
var zone_l3: Array = []   # the L3 units in this system right now
static var force_l3 := false   # (tests: the rare roll always hits)
func _spawn_zone() -> void:
	zone_kind = SystemBuilder.zone_of(sys)
	zone_units.clear()
	zone_l3.clear()
	nests.clear()
	if zone_kind == "brood":
		_spawn_kaiju_nests()
		return
	var zd: Dictionary = Data.ZONE_TYPES[zone_kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sys_id + "_zone")   # (where they sit is the same each visit; the L3 roll is fresh each time)
	var pts: Array = sys.get("patrols", [])
	var anchor: Vector3 = sys["planet"]["pos"]
	var places: Array = []
	for g in int(zd["groups"]):
		var base: Vector3 = (pts[g % pts.size()] as Vector3) if not pts.is_empty() else anchor + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 6000.0
		places.append(base)
		var sz: Array = zd["size"]
		for i in rng.randi_range(int(sz[0]), int(sz[1])):
			var kind: String = zd["units"][rng.randi() % (zd["units"] as Array).size()]
			var pos := base + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.2), rng.randf_range(-1, 1)) * 400.0
			var e := spawn_unit(kind, pos, base, "", float(Data.ENEMIES[kind].get("scale", 1.0)))
			e["zone"] = zone_kind
			zone_units.append(e)
	for h in int(zd.get("hulks", 0)):   # the graveyard's dead ships: boardable, sometimes holding the L3 find
		var at: Vector3 = (places[h % places.size()] as Vector3) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)) * 900.0
		var hk := spawn_unit("derelict_hulk", at, at)
		hk["zone"] = zone_kind
		_boardable(hk)
		zone_units.append(hk)
	for tid in zone_tripo_l3(zone_kind):   # v12.70: the owner's other Tripo L3 ships, each rare, each in its own zone
		if not places.is_empty() and (force_l3 or _rng.randf() < Data.L3_TRIPO_CHANCE):
			var at3: Vector3 = (places[_rng.randi() % places.size()] as Vector3) + Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1)) * 700.0
			var t3 := spawn_unit("l3_tripo", at3, at3, tid)
			t3["zone"] = zone_kind
			t3["l3"] = true
			t3["l3_key"] = tid
			t3["l3_name"] = l3_name(tid)
			(t3["node"] as Node3D).name = "%s %d" % [t3["l3_name"], _enemy_serial]
			(t3["node"] as Node3D).set_meta("radius", float(ShipFactory.entry(tid)[1]) * 0.42)   # (its size: these are big)
			zone_units.append(t3)
			zone_l3.append(t3)
	for row in Data.ZONE_L3.get(zone_kind, []):   # the rare Level 3 ship
		if force_l3 or _rng.randf() < float(row[1]):
			var at2: Vector3 = (places[rng.randi() % places.size()] as Vector3) + Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)) * 700.0 if not places.is_empty() else anchor
			var l3 := spawn_unit(str(row[0]), at2, at2)
			l3["zone"] = zone_kind
			l3["l3"] = true
			if bool(Data.ENEMIES[str(row[0])].get("passive", false)): _boardable(l3)
			zone_units.append(l3)
			zone_l3.append(l3)

## v12.3: make a unit n times as tough and hard-hitting (hull, shield, damage).
func _toughen(e: Dictionary, k: float) -> void:
	e["hp"] = float(e["hp"]) * k
	e["max"] = float(e["max"]) * k
	e["sh"] = float(e["sh"]) * k
	e["sh_max"] = float(e["sh_max"]) * k
	var d: Dictionary = (e["def"] as Dictionary).duplicate()
	d["damage"] = float(d.get("damage", 6.0)) * minf(k, 2.0)
	e["def"] = d
	e["tough"] = k

func nest_alive(nt: Dictionary) -> bool:
	return enemies.has(nt["ent"]) and is_instance_valid(nt["ent"]["node"])

func nest_brood_out() -> int:
	var n := 0
	for nt in nests: n += (nt["kids"] as Array).size()
	return n

func _update_nests(dt: float) -> void:
	if nests.is_empty() or not is_instance_valid(player): return
	var pp := player.global_position
	for nt in nests:
		nt["kids"] = (nt["kids"] as Array).filter(func(k): return enemies.has(k) and is_instance_valid(k["node"]))
		if not nest_alive(nt): continue
		var cn: Node3D = nt["ent"]["node"]
		if cn.global_position.distance_to(pp) > Data.NEST_WAKE: continue
		if not nt["woke"]:
			nt["woke"] = true
			message.emit("%s launching fighters! Destroy it to stop them." % str(nt["ent"]["def"]["name"]))
		nt["cd"] = float(nt["cd"]) - dt
		if float(nt["cd"]) > 0.0 or (nt["kids"] as Array).size() >= int(nt["brood"]) or nest_brood_out() >= Data.NEST_MAX_OUT: continue
		nt["cd"] = Data.NEST_LAUNCH_EVERY
		var kk: String = Data.NEST_FIGHTERS[_rng.randi() % Data.NEST_FIGHTERS.size()]
		var out_dir := (pp - cn.global_position).normalized()
		var r: float = float(nt["ent"]["def"].get("radius", 30.0)) * float(Data.KAIJU_NEST[nt["kind"]].get("scale", 1.0))
		var at: Vector3 = cn.global_position + out_dir * (r + 25.0) + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.3), _rng.randfn(0, 1)) * 15.0
		var kid := spawn_unit(kk, at, cn.global_position)
		if SystemBuilder.is_unknown(sys): _toughen(kid, Data.UNKNOWN_KAIJU_MULT)   # v12.3: the uncharted areas' brood is Level 3 strength
		kid["aggro"] = true
		kid["vel"] = out_dir * 60.0
		(nt["kids"] as Array).append(kid)
		nest_launches += 1


## v11.33 (owner: "they carry 90 fighters, only 15 at a time to prevent lag; after those are gone, or the battleship
## is, no more come out; a cruiser holds 30"): a fleet battleship or cruiser launches its faction's starfighters from
## its hangar while you are near, keeping at most its "out" number flying, until its hangar is empty or it is destroyed.
var carriers: Array = []   # [{ent, left, out, kids, cd, woke, fighter}]
var carrier_launches := 0  # (checks)
func _make_carrier(e: Dictionary) -> void:
	var role := str(e["def"].get("carrier", ""))
	var cfg: Array = Data.FLEET_CARRIER.get(role, [0, 0])
	if int(cfg[0]) <= 0: return
	var fl: Dictionary = Data.FACTION_FLEET.get(str(e["def"].get("faction", "")), {})
	var fk := str(fl.get("starfighter", ""))
	if fk == "": return
	carriers.append({"ent": e, "left": int(cfg[0]), "out": int(cfg[1]), "kids": [], "cd": 1.0, "woke": false, "fighter": fk,
		"lineup": [fk, str(fl.get("fighter_l2", fk)), str(fl.get("fighter_l3", fk))], "mix": Data.FLEET_LAUNCH_MIX.get(role, [1.0, 0.0, 0.0])})   # v11.68: Level 2 and 3 come out too

## v11.68: which fighter a carrier sends out next: its faction's starfighter, Level 2 or Level 3 by the carrier's mix
## (a Level 2 / 3 only once its model pack is in).
func launch_pick(c: Dictionary) -> String:
	var line: Array = c.get("lineup", [c["fighter"]])
	var mix: Array = c.get("mix", [1.0])
	var r := _rng.randf()
	var acc := 0.0
	for i in mini(line.size(), mix.size()):
		acc += float(mix[i])
		if r <= acc:
			var k := str(line[i])
			return k if i == 0 or ShipFactory.has_real_model(k) else str(line[0])
	return str(line[0])

## How many fighters a carrier still has in its hangar (-1 = not a carrier).
func hangar_left(e: Dictionary) -> int:
	for c in carriers:
		if c["ent"] == e: return int(c["left"])
	return -1

func _update_carriers(dt: float) -> void:
	if carriers.is_empty() or not is_instance_valid(player): return
	var pp := player.global_position
	carriers = carriers.filter(func(c): return enemies.has(c["ent"]) and is_instance_valid(c["ent"]["node"]))   # destroyed: its launches stop
	for c in carriers:
		c["kids"] = (c["kids"] as Array).filter(func(k): return enemies.has(k) and is_instance_valid(k["node"]))
		var cn: Node3D = c["ent"]["node"]
		# v11.39 (owner: "when there's no more threat the fighters return into the big ship and disappear, for less lag"):
		# you are far away, cloaked, or it is at peace with you again: its fighters fly home and land (back in the hangar)
		var war_on: bool = not (c["ent"].get("war_foe", {}) as Dictionary).is_empty() and enemies.has(c["ent"]["war_foe"]) and clash_watched(c["ent"])   # v11.41
		var threat: bool = war_on or (not fleet_peaceful(c["ent"]) and not cloaked and cn.global_position.distance_to(pp) <= Data.FLEET_LAUNCH_WAKE)
		if not threat:
			_recall_kids(c, cn)
			continue
		for k in c["kids"]:
			k.erase("recall")
			if war_on: k["war"] = true
		if int(c["left"]) <= 0: continue
		if not c["woke"]:
			c["woke"] = true
			message.emit("%s is launching fighters (%d aboard)! Destroy it to stop them." % [str(c["ent"]["node"].name), int(c["left"])])
		c["cd"] = float(c["cd"]) - dt
		if float(c["cd"]) > 0.0 or (c["kids"] as Array).size() >= int(c["out"]): continue
		if c["ent"].get("invasion", false) and str(GS.mission.get("kind", "")) == "mothership" and invasion_units("fighter").size() >= int(Data.ARMADA["fighters_max"]): continue   # v12.89: 30 at once at most
		c["cd"] = Data.FLEET_LAUNCH_EVERY
		var out_dir := (pp - cn.global_position).normalized()
		if war_on: out_dir = ((c["ent"]["war_foe"]["node"] as Node3D).global_position - cn.global_position).normalized()
		var r: float = float(c["ent"]["def"].get("hit_r", 30.0))
		var at: Vector3 = cn.global_position + out_dir * (r + 40.0) + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.3), _rng.randfn(0, 1)) * 30.0
		var kid := spawn_unit(launch_pick(c), at, cn.global_position)
		kid["aggro"] = true
		kid["provoked"] = not war_on or not fleet_peaceful(c["ent"])   # (v11.41: launched for a fleet battle, it leaves you alone if its ship does)
		kid["war"] = war_on
		kid["vel"] = out_dir * 70.0
		if c["ent"].has("faction"): kid["faction"] = c["ent"]["faction"]
		if c["ent"].get("invasion", false):
			kid["invasion"] = true
			kid["inv_role"] = "fighter"
		(c["kids"] as Array).append(kid)
		c["left"] = int(c["left"]) - 1
		carrier_launches += 1

## v11.39: no threat left: the carrier's fighters turn for home; each one that reaches the hull lands (it is gone, and
## back in the hangar). With all of them in, a patrol you are on good terms with calms down again.
var carrier_landed := 0   # (checks)
func _recall_kids(c: Dictionary, cn: Node3D) -> void:
	var r: float = float(c["ent"]["def"].get("hit_r", 30.0))
	for k in (c["kids"] as Array).duplicate():
		var kn: Node3D = k["node"]
		k["recall"] = true
		k["aggro"] = false
		k["provoked"] = false
		k["home"] = cn.global_position
		if kn.global_position.distance_to(cn.global_position) < r + Data.FLEET_LAND_GAP:
			enemies.erase(k)
			kn.queue_free()
			(c["kids"] as Array).erase(k)
			c["left"] = int(c["left"]) + 1
			carrier_landed += 1
	if (c["kids"] as Array).is_empty():
		c["woke"] = false
		if c["ent"].get("fleet_patrol", false) and not Factions.hostile(str(c["ent"].get("faction", ""))) and cn.global_position.distance_to(player.global_position) > Data.FLEET_LAUNCH_WAKE:
			c["ent"]["provoked"] = false   # (out of sight, it goes back to its patrol)

## v11.41 (owner: "when two rival battleships see each other they fight; the ships swarm out; a little big battle by
## themselves. That only happens if you are in range to see it: that's how we prevent lag"): now and then a rival's
## battleship raids a fleet faction's system. When the two come within sight of each other AND you are near enough to
## watch, they close in and trade fire, and their hangars launch fighters that dogfight. Out of your sight it all holds
## still (no damage, no launches; the fighters fly home).
var clash_log: Array = []   # (checks) "seen", "down <name>"
func clash_watched(e: Dictionary) -> bool:
	return is_instance_valid(player) and e["node"].global_position.distance_to(player.global_position) < Data.FLEET_CLASH_WATCH

func _update_clash() -> void:
	for e in fleet_patrols:
		if not enemies.has(e) or not is_instance_valid(e["node"]) or str(e["def"].get("carrier", "")) != "battleship": continue
		var cur: Dictionary = e.get("war_foe", {})
		if not cur.is_empty() and enemies.has(cur) and is_instance_valid(cur["node"]): continue
		e["war_foe"] = {}
		for o in fleet_patrols:
			if o == e or not enemies.has(o) or str(o["def"].get("carrier", "")) != "battleship": continue
			if Factions.rival(str(e.get("faction", ""))) != str(o.get("faction", "")): continue
			if e["node"].global_position.distance_to(o["node"].global_position) > Data.FLEET_CLASH_SIGHT or not clash_watched(e): continue
			e["war_foe"] = o
			o["war_foe"] = e
			clash_log.append("seen")
			message.emit("%s and %s have spotted each other: battle stations!" % [e["node"].name, o["node"].name])

## A ship of the fleet battle the fighter belongs to: the nearest of the rival faction's ships in it.
func _war_foe(e: Dictionary, dt: float) -> Dictionary:
	e["foe_t"] = float(e.get("foe_t", 0.0)) - dt
	var cur = e.get("foe_npc", {})
	if float(e["foe_t"]) > 0.0 and cur is Dictionary and not cur.is_empty() and enemies.has(cur) and is_instance_valid(cur["node"]): return cur
	e["foe_t"] = _rng.randf_range(0.8, 1.4)
	var rv := Factions.rival(str(e.get("faction", "")))
	var p: Vector3 = e["node"].global_position
	var best: Dictionary = {}
	var bd := Data.FLEET_CLASH_SIGHT
	for o in enemies:
		if str(o.get("faction", "")) != rv or not (o.get("war", false) or o.has("war_foe")) or not is_instance_valid(o["node"]): continue
		var dd: float = p.distance_to(o["node"].global_position) * (1.0 if not o["def"].get("capital", false) else 1.6)   # (fighters first)
		if dd < bd:
			bd = dd
			best = o
	e["foe_npc"] = best
	return best

## Damage from one NPC to another (a fleet battle): shields, then hull. Not yours: no reward, no standing change.
var npc_kills := 0   # (checks)
func _npc_hit(e: Dictionary, dmg: float) -> void:
	if not enemies.has(e) or not is_instance_valid(e["node"]): return
	var sh := minf(float(e["sh"]), dmg)
	e["sh"] = float(e["sh"]) - sh
	e["hp"] = float(e["hp"]) - (dmg - sh)
	e["sh_cd"] = 4.0
	if float(e["hp"]) > 0.0: return
	var n: Node3D = e["node"]
	_explode(n.global_position, float(n.get_meta("radius", 7.0)))
	_spark(n.global_position, Color(1.0, 0.95, 0.85), 40.0, 0.35)
	enemies.erase(e)
	for pe in e.get("parts", []): enemies.erase(pe)
	if target == n: target = null
	npc_kills += 1
	if e["def"].get("capital", false):
		clash_log.append("down %s" % n.name)
		message.emit("%s is destroyed!" % n.name)
	n.set_meta("kind", "wreck")
	if e["def"].get("capital", false):   # v13.384: shot down by your side: the same finale
		_capital_film(n)
		return
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.6 if e["def"].get("capital", false) else 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)

## v11.33: is a fleet carrier in this fight (so the old endless top-ups stop: its hangar is the limit)?
func _fleet_carrying() -> bool:
	for c in carriers:
		if c["ent"].get("invasion", false): return true
	return false

## v11.33: one direct nuke hit on a fleet ship: its whole hull and shield over Data.FLEET_NUKES_TO_KILL.
func fleet_nuke_damage(e: Dictionary) -> float:
	return (float(e["max"]) + float(e.get("sh_max", 0.0))) / float(Data.FLEET_NUKES_TO_KILL[str(e["def"]["carrier"])]) + 0.01

## v11.33: the extra reach of a big ship: hits count on its hull, not only near its middle.
func _hull_r(e: Dictionary) -> float:
	var d: Dictionary = e.get("def", {})
	return float(d.get("hit_r", 0.0)) if d.has("carrier") else 0.0

## v1.9i: the player's mech, built from the fitted arms / core / legs. Until a part's pack is in, the Black-Gold frame
## stands in and the mech is rebuilt when the pack arrives.
## v12.39 (owner: "instead of transform ... eject: you're exiting your mech or ship, then you can enter it again when
## you're outside ... in the world you eject and you're in the world but smaller scale"): on a world, landed and still,
## EJECT puts you on foot at human size (the owner's pilot, his rifle); the mech / ship stays parked where it stood.
## Walk back to it and ENTER.
var on_foot := false
## v12.45 (owner: "WARP can be a speed run like Metroid, and GROUND is the gravity that grounds me, but if I turn it off
## I'll have a jetpack, with boost, and move like a mech"): on foot, WARP = SPEED RUN (keep running and the top speed
## builds up to a speed boost, with a blue glow); GROUND off = JETPACK (you fly like the mech, THRUST boosts).
var sprint := false
var speed_k := 0.0     # 0..1: how far the speed run has built up
var _boost_glow: OmniLight3D
func _foot_speed(dt: float) -> void:
	var fh := Vector3(vel.x, 0, vel.z)
	var scale_k := esc_h() / Data.FOOT_H if escape_pilot else 1.0   # (the breakout pilot is drawn at mech size)
	var run_cap: float = Data.CAR_DRIVE_SPEED if driving else Data.FOOT_SPEED   # v13.283: in a car you took
	if driving: ground_mode = true   # (cars stay low: no jetpack)
	# v12.46 (owner: "the speed run has to charge before it starts running fast, with shadow runners behind you"):
	# run with SPEED on and it CHARGES (a plain run, the glow building); full, it kicks in all at once: speed-booster pace,
	# shadow runners trailing. Stop or slow right down and it's lost.
	var walk_cap: float = Data.BOARD_MAX_SPEED if escape_pilot else Data.FOOT_SPEED
	var was_full := speed_k >= 1.0
	if sprint and ground_mode and fh.length() > walk_cap * 0.6: speed_k = minf(1.0, speed_k + dt / Data.SPEED_BUILD)
	elif speed_k < 1.0 or fh.length() < walk_cap * 0.4 or not sprint: speed_k = maxf(0.0, (0.0 if was_full else speed_k) - dt * 2.0)
	if speed_k >= 1.0 and not was_full:
		Sfx.play("whoosh", -3.0, 1.4)
		message.emit("SPEED BOOST!")
	if sprint and not driving: run_cap = Data.FOOT_SPEED * (Data.SPEED_BOOST_K if speed_k >= 1.0 else Data.SPRINT_K * Data.SPEED_CHARGE_K)
	var cap: float = (run_cap if ground_mode else (Data.JETPACK_SPEED * (Data.JETPACK_BOOST_K if boosting else 1.0))) * (scale_k if escape_pilot else 1.0)
	if escape_pilot and ground_mode: cap = maxf(cap, Data.BOARD_MAX_SPEED)
	if speed_k >= 1.0 and fh.length() > walk_cap * 0.6 and (move.length() > 0.3 or _test_run):
		_speed_ghosts(dt)
		# v12.51 (owner: "the speed run isn't working; if you hit something you stop"): it really runs at the boost
		# pace (the stick only asks for a run), and running into something ends it
		if _run_last > walk_cap * 0.8 and fh.length() < _run_last * 0.5:
			speed_k = 0.0
			fh = fh.normalized() * minf(fh.length(), walk_cap * 0.3)
			vel = Vector3(fh.x, vel.y, fh.z)
			hit_shake = maxf(hit_shake, 0.5)
			Sfx.play("hull_hit", -6.0, 0.8)
			message.emit("SPEED RUN: you hit something.")
		else:
			fh = fh.lerp(fh.normalized() * cap, minf(1.0, dt * 3.0))
			vel = Vector3(fh.x, vel.y, fh.z)
	_run_last = fh.length()
	if fh.length() > cap:
		fh = fh.normalized() * cap
		vel = Vector3(fh.x, vel.y, fh.z)
	if not is_instance_valid(_boost_glow):
		_boost_glow = OmniLight3D.new()
		_boost_glow.light_color = Color(0.4, 0.8, 1.0)
		_boost_glow.omni_range = 12.0 * scale_k
		player.add_child(_boost_glow)
	_boost_glow.visible = speed_k > 0.15
	_boost_glow.light_energy = (3.5 if speed_k >= 1.0 else 1.5 * speed_k * (0.5 + 0.5 * sin(time * (8.0 + 30.0 * speed_k)))) * (0.8 + 0.2 * sin(time * 30.0))   # (charging: it flickers faster and faster)
	_boost_glow.position = Vector3(0, -6.0 + Data.FOOT_H * 0.5 * scale_k, 0)

## v13.72 (owner: "when I push WARP in the player or mech mode ... speed run on the ground, or fly fast in the air like a
## regular warp: it charges and moves just like warp. In warp, if I hit an enemy it destroys it; if I hit a wall it stops
## and I don't move ... it should feel fast like the jumping attack, and in warp I can still do that jump attack to keep
## my momentum; only a solid wall stops me"): the RUSH. WARP charges it (RUSH_CHARGE s, the glow building), then you
## shoot forward at RUSH_SPEED: along the ground when GROUND is on (gravity still holds you), the way you face in the air.
## WARP again ends it. Enemies you run into are smashed (big ships stop you like a wall); a wall stops you dead.
var rush_state := "off"   # off | charging | on
var rush_t := 0.0
var rush_kills := 0       # (tests)
var _rush_prev := Vector3.INF
var _rush_want := 0.0
func rush_ok() -> bool:
	return (on_foot or escape_pilot or GS.form == "mech") and transform_t <= 0.0 and warp_state == "off"
func toggle_rush() -> String:
	if rush_state != "off":
		rush_state = "off"
		return "off"
	if not rush_ok(): return "no"
	rush_state = "charging"
	rush_t = 0.0
	Sfx.play("warp_spool", -6.0, 1.4)
	return "charging"
func rush_speed() -> float:
	return Data.RUSH_SPEED * (Data.RUSH_FOOT_K if on_foot else 1.0)
func _rush_vel(dt: float) -> void:
	if rush_state == "off" or not is_instance_valid(player): return
	if not rush_ok():
		rush_state = "off"
		return
	rush_t += dt
	if rush_state == "charging":
		_booster_particles(dt, clampf(rush_t / Data.RUSH_CHARGE, 0.0, 1.0) * 0.4)
		if rush_t >= Data.RUSH_CHARGE:
			rush_state = "on"
			rush_t = 0.0
			_rush_prev = Vector3.INF
			Sfx.play("warp_go", -4.0, 1.3)
			message.emit("RUSH! WARP again to stop. You smash what you hit; a wall stops you.")
		return
	# a wall: last frame you hardly moved although you were going full speed
	var p := player.global_position
	if _rush_prev != Vector3.INF and rush_t > 0.15 and _rush_want > 1.0 and sword_kind == "":
		var moved := Vector3(p.x - _rush_prev.x, (p.y - _rush_prev.y) if not ground_mode else 0.0, p.z - _rush_prev.z).length()
		if moved < _rush_want * 0.35:
			_rush_stop("wall")
			return
	_rush_prev = p
	if sword_kind == "flip" or sword_kind == "roll":   # the jump attack carries the rush's speed itself (v12.51 _flip_speed)
		_rush_want = 0.0
		return
	var fwd := -player.global_basis.z
	var sp := rush_speed()
	if ground_mode:
		var fh := Vector3(fwd.x, 0.0, fwd.z)
		fh = fh.normalized() if fh.length() > 0.01 else Vector3.FORWARD
		vel = Vector3(fh.x * sp, vel.y, fh.z * sp)
	else:
		vel = fwd * sp
	_rush_want = sp * dt
	if is_instance_valid(model) and model.visible: _speed_ghosts(dt)
	# what you run into
	for e in enemies.duplicate():
		var n: Node3D = e.get("node", null)
		if n == null or not is_instance_valid(n): continue
		var r: float = float((e["def"] as Dictionary).get("hit_r", 7.5)) + Data.RUSH_REACH * (0.25 if on_foot else 1.0)
		if n.global_position.distance_to(p) > r: continue
		if (e["def"] as Dictionary).get("capital", false) or (e["def"] as Dictionary).has("carrier"):
			_rush_stop("wall")
			return
		if GS.form == "mech" and not on_foot and not escape_pilot and not (laser_shield or ram_shield):   # v13.142 (owner): only with the SHIELD up do you smash through
			_rush_stop("unshielded")
			return
		_destroy_unit(e)
		rush_kills += 1
		hit_shake = maxf(hit_shake, 0.35)
func _rush_stop(why: String) -> void:
	rush_state = "off"
	vel = Vector3(0.0, vel.y if ground_mode else 0.0, 0.0)
	hit_shake = maxf(hit_shake, 0.6)
	Sfx.play("hull_hit", -4.0, 0.8)
	if why == "wall": message.emit("RUSH: you hit a wall.")
	elif why == "unshielded": message.emit("SPEED RUN: you hit it. Put the SHIELD up to smash through.")

## The shadow runners: every GHOST_EVERY s a see-through blue copy of you, frozen in that stride, left behind to fade.
var _ghost_cd := 0.0
var _run_last := 0.0
var _test_run := false   # (tests: the stick isn't held)
var _ghost_mat: StandardMaterial3D
var ghosts: Array = []   # [{node, life}] (tests count them)
func _speed_ghosts(dt: float) -> void:
	_ghost_cd -= dt
	if _ghost_cd > 0.0 or not is_instance_valid(model): return
	_ghost_cd = Data.GHOST_EVERY
	if _ghost_mat == null:
		_ghost_mat = StandardMaterial3D.new()
		_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mat.albedo_color = Color(0.35, 0.75, 1.0, 0.45)
		_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Node3D.new()   # v13.143 (owner: "wrap it around the character or the mech"): rides with you, a little bigger
	g.name = "SpeedGhost"
	player.add_child(g)
	for c in model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var copy := MeshInstance3D.new()
		var m: Mesh = mi.mesh
		if mi.skin != null and mi.has_method("bake_mesh_from_current_skeleton_pose"): m = mi.bake_mesh_from_current_skeleton_pose()   # (frozen mid-stride)
		copy.mesh = m
		copy.material_override = _ghost_mat.duplicate()
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(copy)
		copy.global_transform = mi.global_transform
	var mid := player.global_transform.affine_inverse() * model.global_transform.origin
	for c in g.get_children(): (c as Node3D).position -= mid   # (scaled round the body's middle)
	g.position = mid
	g.scale = Vector3.ONE * Data.GHOST_SCALE
	ghosts.append({"node": g, "life": Data.GHOST_LIFE, "mid": mid})

func _update_ghosts(dt: float) -> void:
	for gh in ghosts:
		gh["life"] = float(gh["life"]) - dt
		var g: Node3D = gh["node"]
		if not is_instance_valid(g): continue
		var a := clampf(float(gh["life"]) / Data.GHOST_LIFE, 0.0, 1.0) * 0.45
		g.position = (gh["mid"] as Vector3) + Vector3(0, 0, Data.GHOST_TRAIL * (1.0 - a / 0.45))   # (slips back as it fades)
		for c in g.get_children():
			var mat := (c as MeshInstance3D).material_override as StandardMaterial3D
			if mat != null: mat.albedo_color.a = a
		if float(gh["life"]) <= 0.0: g.queue_free()
	ghosts = ghosts.filter(func(gh): return float(gh["life"]) > 0.0)

var parked: Node3D
var parked_form := ""
# ---------------------------------------------------------------- v13.299 (owner: "on foot outside, a marker to show
# where my ship is so I can find it, and a way to call your ship so it flies to you, like an autopilot; same with the
# mech. And Evee tells me how far I've left it"): CALL SHIP / CALL MECH flies the parked ship or mech to you (up to a
# safe height, across, then down beside you), a beam stands over it while you're on foot (the HUD marks it too), and
# Evee says how far away it is as you walk off.
var recall := ""          # "" | "up" | "fly" | "down"
var parked_dy := 0.0      # its origin over the ground origin, as it was parked
var recalls_done := 0     # (tests)
var _park_beam: Node3D = null
var _park_told := 0       # how many of Data.PARK_TELL_AT Evee has said
var evee_park_lines: Array = []   # (tests)
func call_ok() -> bool:
	return on_foot and not driving and is_instance_valid(parked) and not fleet_mech() and not near_parked()
func parked_name() -> String: return "mech" if parked_form == "mech" else "ship"
func parked_distance() -> float:
	if not is_instance_valid(parked) or not is_instance_valid(player): return INF
	return player.global_position.distance_to(parked.global_position)
func call_vehicle() -> String:
	if not is_instance_valid(parked) or not on_foot: return ""
	if near_parked(): return "Your %s is right here. ENTER." % parked_name()
	if recall != "": return "Your %s is on its way (%s)." % [parked_name(), _dist_words(parked_distance())]
	recall = "up"
	Sfx.play("warp_spool", -10.0, 1.6)
	return "Calling your %s: it's flying to you on autopilot (%s away)." % [parked_name(), _dist_words(parked_distance())]
static func _dist_words(d: float) -> String:
	return ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % int(d))
func _ground_origin(x: float, z: float, y_hint: float) -> float:
	var bf := _block_field_at(x, z)
	return (bf.ground_for(x, y_hint, z) if bf != null else _ground(x, z)) + 6.0
## Each frame on foot: the beam over the parked ship / mech, Evee's distance calls, and the recall flight.
func _update_parked(dt: float) -> void:
	var show := on_foot and is_instance_valid(parked) and not fleet_mech()
	if not show:
		if is_instance_valid(_park_beam): _park_beam.queue_free()
		_park_beam = null
		recall = ""
		_park_told = 0
		return
	if not is_instance_valid(_park_beam):
		_park_beam = Node3D.new()
		_park_beam.name = "ParkedBeam"
		var bm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.6
		cm.bottom_radius = 1.6
		cm.height = Data.PARK_BEAM_H
		bm.mesh = cm
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(Data.PARK_BEAM_COLOR, 0.35)
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.material_override = bmat
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm.position.y = Data.PARK_BEAM_H * 0.5
		_park_beam.add_child(bm)
		_park_beam.top_level = true   # (its own size, whatever the tile is scaled by)
		parked.get_parent().add_child(_park_beam)
	_park_beam.global_position = parked.global_position
	_park_beam.visible = recall == "" and parked_distance() > Data.ENTER_REACH * 2.0
	# Evee: how far you've left it (each step further once; back by it and she starts over)
	var d := parked_distance()
	if d < Data.PARK_TELL_RESET: _park_told = 0
	elif _park_told < Data.PARK_TELL_AT.size() and d > float(Data.PARK_TELL_AT[_park_told]) and recall == "":
		var line := "Your %s is %s away now. Tap CALL %s and I'll fly it to you." % [parked_name(), _dist_words(float(Data.PARK_TELL_AT[_park_told])), parked_name().to_upper()]
		_park_told += 1
		evee_park_lines.append(line)
		hail.emit("Evee", line, false)
	if recall == "": return
	var pp := parked.global_position
	var me := player.global_position
	var side := player.global_basis.x
	side.y = 0.0
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var goal := me + side * Data.PARK_LAND_SIDE
	var to := Vector3(goal.x - pp.x, 0.0, goal.z - pp.z)
	var ground := _ground_origin(pp.x, pp.z, pp.y)
	var cruise := maxf(ground, _ground_origin(goal.x, goal.z, me.y)) + Data.RECALL_ALT
	if to.length() > 1.0:   # it turns to face the way it flies (models face -Z)
		var want := atan2(-to.x, -to.z)
		var r := parked.global_rotation
		parked.global_rotation = Vector3(r.x, lerp_angle(r.y, want, minf(1.0, dt * 3.0)), r.z)
	match recall:
		"up":
			pp.y = move_toward(pp.y, cruise, Data.RECALL_CLIMB * dt)
			if absf(pp.y - cruise) < 1.0 or to.length() < Data.PARK_LAND_SIDE: recall = "fly"
		"fly":
			var step := minf(to.length(), Data.RECALL_SPEED * dt)
			pp += to.normalized() * step
			pp.y = move_toward(pp.y, maxf(cruise, _ground_origin(pp.x, pp.z, pp.y) + Data.RECALL_ALT), Data.RECALL_CLIMB * dt)
			if to.length() < 3.0: recall = "down"
		"down":
			pp += to.limit_length(Data.RECALL_SPEED * dt)
			var land := _ground_origin(pp.x, pp.z, pp.y) + parked_dy
			pp.y = move_toward(pp.y, land, Data.RECALL_CLIMB * dt)
			if absf(pp.y - land) < 0.5:
				recall = ""
				recalls_done += 1
				_park_told = 0
				Sfx.play("pickup", -6.0, 0.7)
				hail.emit("Evee", "Your %s is here, pilot. Hop in: ENTER." % parked_name(), false)
	parked.global_position = pp
	if int(time * 20.0) % 3 == 0: _spark_v(pp - Vector3(0, 2.0, 0), Vector3(0, -12.0, 0), Color(0.5, 0.85, 1.0), 2.5, 0.3)   # (thrusters)

func can_eject() -> bool:
	if fleet_mech():
		return controls and not escape_pilot and GS.form == "mech" and transform_t <= 0.0 and is_instance_valid(model) and not is_instance_valid(parked)
	if not surface_mode or boarding or on_foot or sun_surface or not is_instance_valid(player) or not controls: return false
	if transform_t > 0.0 or warp_active() or vel.length() > Data.EJECT_MAX_SPEED: return false
	return altitude < Data.EJECT_MAX_ALT

func near_parked() -> bool:
	if fleet_mech():
		if not escape_pilot or not is_instance_valid(parked): return false
		var dm := player.global_position - parked.global_position
		return Vector2(dm.x, dm.z).length() < Data.SHIP_ENTER_REACH and absf(dm.y) < 40.0
	if on_foot and not is_instance_valid(parked): return true   # (its sector was unloaded: it comes to you)
	if not on_foot: return false
	var d := player.global_position - parked.global_position
	return Vector2(d.x, d.z).length() < Data.ENTER_REACH and absf(d.y) < 40.0   # (across the ground; it may stand lower or higher)

func eject() -> String:
	if driving: return exit_car()   # v13.283
	if not can_eject(): return ""
	if not PilotRig.ready(): return "loading"
	if fleet_mech(): return _fleet_eject()
	parked_form = GS.form
	var keep_at := model.global_transform
	model.get_parent().remove_child(model)
	var holder: Node = tile_root if is_instance_valid(tile_root) else self
	holder.add_child(model)
	model.global_transform = keep_at
	model.visible = true
	parked = model
	parked_dy = keep_at.origin.y - _ground_origin(keep_at.origin.x, keep_at.origin.z, keep_at.origin.y)   # v13.299: how it stood on the ground
	model = null
	on_foot = true
	GS.form = "mech"   # (walks the ground like the mech does)
	ground_mode = true
	vel = Vector3.ZERO
	set_player_model()
	var side := player.global_basis.x * Data.EJECT_STEP
	player.global_position += side
	_update_camera(1.0, true)
	message.emit("EJECTED. You're on foot. Walk back to your %s and ENTER." % ("mech" if parked_form == "mech" else "ship"))
	return "out"

func enter_vehicle() -> bool:
	if not near_parked(): return false
	if fleet_mech(): return _fleet_enter()
	var at := parked.global_transform if is_instance_valid(parked) else player.global_transform
	if is_instance_valid(parked): parked.queue_free()
	parked = null
	on_foot = false
	GS.form = parked_form
	player.global_position = at.origin
	set_player_model()
	vel = Vector3.ZERO
	_update_camera(1.0, true)
	message.emit("Back in your %s." % ("mech" if GS.form == "mech" else "ship"))
	return true

func _fleet_eject() -> String:
	parked_form = "mech"
	var keep_at := model.global_transform
	model.get_parent().remove_child(model)
	add_child(model)
	model.global_transform = keep_at
	model.visible = true
	model.name = "ParkedMech"
	parked = model
	model = null
	escape_pilot = true
	ground_mode = true
	vel = Vector3.ZERO
	set_player_model()
	player.global_position += player.global_basis.x * Data.SHIP_EJECT_STEP
	_update_camera(1.0, true)
	message.emit("EJECTED. On foot you fit the low PILOT rooms (blue on the map). Walk back to the mech and ENTER.")
	return "out"

func _fleet_enter() -> bool:
	var at := parked.global_transform
	parked.queue_free()
	parked = null
	escape_pilot = false
	GS.form = "mech"
	player.global_position = at.origin
	set_player_model()
	vel = Vector3.ZERO
	_mech_ok = player.global_position
	_update_camera(1.0, true)
	message.emit("Back in the mech.")
	return true

## The mech is kept out of the pilot rooms, halls and doors (it stops at the doorway).
func _fleet_mech_bounds(dt: float) -> void:
	_mech_said = maxf(0.0, _mech_said - dt)
	if escape_pilot or not fleet_mech(): return
	var k := Boarding.room_at(player.global_position, 4.0)
	if k != "" and bool(Boarding.ROOMS[k].get("pilot", false)):
		if _mech_ok != Vector3.ZERO: player.global_position = Vector3(_mech_ok.x, player.global_position.y, _mech_ok.z)
		vel = Vector3(0, vel.y, 0)
		if _mech_said <= 0.0:
			_mech_said = 4.0
			message.emit("Too low for the mech: a PILOT way. EJECT and go in on foot.")
	else: _mech_ok = player.global_position

var escape_pilot := false   # v12.38: in the station breakout you're the owner's pilot on foot, not a mech
## v13.128 (owner: "I'd rather play in there as a mech ... little rooms where you have to be a person: eject out of
## the mech to move around and open the door for the mech"): on a fleet ship you come aboard in the MECH; EJECT puts
## the pilot (smaller, Data.SHIP_PILOT_H) beside it, the mech stays parked; ENTER near it climbs back in. The mech can't
## go into the PILOT rooms, halls and doors (low ceilings, narrow doors: the deck json marks them).
func esc_h() -> float: return Data.SHIP_PILOT_H if fleet_mech() else Data.ESCAPE_PILOT_H
func guard_h() -> float: return Data.SHIP_PILOT_H if fleet_mech() else Data.GUARD_H
func fleet_mech() -> bool: return Data.FLEET_MECH and boarding and Boarding.INFO.has("fleet")
var _mech_ok := Vector3.ZERO      # the mech's last place outside the pilot areas
var _mech_said := 0.0
var pilot_rig: PilotRig
## v13.266: your ship, wearing the cockpit, body, wings and tail you fitted (all real models: else your own ship)
func _player_ship_model() -> Node3D:
	if Data.SHIP_PARTS and GS.ship_swapped():
		var keys := GS.ship_keys()
		if keys.values().all(func(k): return ShipFactory.has_real_model(str(k)) and (ShipFactory.pack_of(str(k)) == "" or Packs.is_ready(ShipFactory.pack_of(str(k))))):
			return ShipParts.build(keys)
		for k in keys.values():
			var pk := ShipFactory.pack_of(str(k))
			if pk != "" and not Packs.is_ready(pk): Packs.request(pk)
	return ShipFactory.build(Data.SHIPS[GS.ship_id]["model"])

func _player_mech_model() -> Node3D:
	if (escape_pilot or on_foot) and PilotRig.ready():
		pilot_rig = PilotRig.new()
		var gl: Array = Loadout.pilot_glbs() if loadout_on else ["", ""]   # v12.76: your head on your suit (the bench's choice)
		var pm := pilot_rig.build(Data.FOOT_H if on_foot else esc_h(), Data.PILOT_FEET_BELOW, str(gl[0]), str(gl[1]), Loadout.pilot_head_yaw() if loadout_on else INF)
		var pw := str(Loadout.active_set(Loadout.current("pilot")).get("R_Hand", ""))
		if fleet_mech(): pw = Data.SHIP_PILOT_GUN   # v13.134 (owner: "use the GLB mech weapon"): inside a fleet ship, the plain mech gun
		var alarm := escape_pilot and not fleet_mech() and not on_foot   # v13.162: the station alarm (breakout)
		if alarm: pw = ""   # v13.162 (owner: "on the station alarm I don't want that backpack and weapon"): his own pilot rifle
		if (loadout_on or fleet_mech()) and pw != "":   # v12.70 (owner): on foot he holds the gun fitted on the PILOT bench, grip in his palm
			var hgt: float = Data.FOOT_H if on_foot else esc_h()
			pilot_rig.hold(Loadout.weapon_mesh(pw, hgt * 0.9, "pilot"))
		if loadout_on:
			var plo: Dictionary = Loadout.current("pilot")
			if fleet_mech() or alarm:   # v13.130 (owner: "I don't like the backpack"): inside a fleet ship (v13.162: and the station alarm), no backpack
				plo = plo.duplicate(true)
				(plo["parts"] as Dictionary)["booster"] = ""
			PilotGear.apply(pm, plo)   # v12.75: his gear on his bones (it moves with him)
		return pm
	var k: Dictionary = GS.mech_keys()
	var waiting := false
	for p in ["arms", "core", "legs"]:
		var pk := ShipFactory.pack_of(str(k[p]))
		if pk != "" and not Packs.is_ready(pk):
			waiting = true
			if not Packs.pack_ready.is_connected(_on_mech_pack): Packs.pack_ready.connect(_on_mech_pack)
			Packs.request(pk)
	if waiting: return ShipFactory.build("mech_player")
	return ShipFactory.build_mech(str(k["core"]), str(k["arms"]), str(k["legs"]), str(k.get("head", "")))

func _on_mech_pack(pk: String) -> void:
	if not pk.begins_with("mf_") or not is_inside_tree() or GS.form != "mech" or transform_t > 0.0: return
	if is_instance_valid(model) and model.has_meta("mech_keys"): return   # already the fitted mech
	set_player_model()

## v1.9i: a faction's own mech, if its pack is in (asked for otherwise; the tan assault mech stands in meanwhile).
func faction_mech(faction: String) -> String:
	var key := Data.faction_mech_model(faction)
	var pk := ShipFactory.pack_of(key)
	if pk != "" and not Packs.is_ready(pk):
		Packs.request(pk)
		return "mech_tan"
	return key

func _on_ship_pack(pk: String) -> void:
	if not is_inside_tree() or GS.form != "ship" or transform_t > 0.0: return
	if pk != ShipFactory.pack_of(str(Data.SHIPS[GS.ship_id]["model"])): return
	if is_instance_valid(model) and not model.get_meta("placeholder", true): return
	set_player_model()

func set_player_model() -> void:
	if is_instance_valid(model): model.queue_free()
	_cloak_glass_on = false   # v13.315: a new body (eject, enter, transform) goes see-through too while you're cloaked
	if GS.form == "mech" and not Packs.is_ready("mechs") and not on_foot and not (escape_pilot and PilotRig.ready()): GS.form = "ship"
	var mech := GS.form == "mech"
	# v10.2 (owner, phone shots: "why does the game look like this"): a bought ship whose model comes in its own pack
	# (Ranger, Lancer, Hauler, Bulk) was only fetched on the ship dealer page, so flying straight out after loading the
	# game showed the stand-in box. Fetch it here too and swap the real ship in when it arrives.
	if not mech:
		var spk := ShipFactory.pack_of(str(Data.SHIPS[GS.ship_id]["model"]))
		if spk != "" and not Packs.is_ready(spk):
			if not Packs.pack_ready.is_connected(_on_ship_pack): Packs.pack_ready.connect(_on_ship_pack)
			Packs.request(spk)
	pilot_rig = null
	model = _player_mech_model() if mech else _player_ship_model()   # (v1.9i: the mech wears its fitted parts)
	player.add_child(model)
	model.visible = GS.view != "cockpit"
	# damage maps between forms: left wing = left arm, right wing = right arm, hull = core
	player_vis = Sections.setup(model, mech)
	Sections.set_side_visible(player_vis, "l", GS.wing_l > 0.0)
	Sections.set_side_visible(player_vis, "r", GS.wing_r > 0.0)
	_hw_cache.erase(str(GS.ship_id))
	if loadout_live(): lo_nodes = Loadout.dress(model, Loadout.current(GS.form))   # v12.67: the loadout's weapons on their mounts, the armor parts
	else: mount_visuals()

## v1.9g (owner): what each wing mount carries, on the wing: the shoulder gun on top near the core, the tip gun under
## the wing's end (hung upside down). Models come from the "wing_guns" pack; until it is in, nothing extra shows.
func mount_visuals() -> void:
	if not is_instance_valid(model): return
	var old := model.get_node_or_null("WingMounts")
	if old != null: old.free()
	if GS.form == "mech": return
	if not Packs.is_ready("wing_guns"):
		if not Packs.pack_ready.is_connected(_on_wing_guns): Packs.pack_ready.connect(_on_wing_guns)
		Packs.request("wing_guns")
		return
	var holder := Node3D.new()
	holder.name = "WingMounts"
	model.add_child(holder)
	var hw := _ship_half_width()
	var sc: float = maxf(model.scale.x, 0.001)
	var items: Array = GS.mount_items()
	for g in items.size():
		var it: String = items[g]
		var info: Dictionary = Data.WEAPONS.get(it, Data.MOUNT_PODS.get(it, {}))
		var key: String = str(info.get("model", ""))
		if key == "" or not ShipFactory.has_real_model(key): continue
		var side := GS.mount_side(g)
		var tip: bool = GS.is_tip(g)
		var gun := ShipFactory.build(key)
		gun.name = "Mount%d" % g
		var at: float = Data.MOUNT_TIP_AT if tip else (Data.MOUNT_MID_AT if g >= 4 else Data.MOUNT_SHOULDER_AT)
		gun.position = Vector3(side * hw * at, -Data.MOUNT_DROP if tip else Data.MOUNT_DROP, 0.0) / sc
		var mn := ShipFactory.mount_node(model, g)   # v8.8: the model's own mount, when it has one
		if mn != null: gun.position = model.global_transform.affine_inverse() * mn.global_position
		var share: float = float(info.get("share", Data.WING_POD_SHARE if Data.MOUNT_PODS.has(it) else Data.WING_GUN_SHARE))   # (v1.9h: heavy mounts carry their own)
		gun.scale = Vector3.ONE * (_ship_length() * share / Data.WING_GUN_LEN) / sc   # (sized by the ship)
		if tip: gun.rotation_degrees.z = 180.0   # hung under the wing
		gun.set_meta("mount", g)
		holder.add_child(gun)

# ---------------------------------------------------------------- v12.67: the loadout in flight (scripts/loadout.gd)
static var loadout_on: bool = Data.LOADOUT_ON   # (the older tests turn it off)
var lo_nodes := {}      # mount -> the weapon node on it (the active set)
var swap_t := 0.0       # > 0 while the weapons swap (no firing)
var _swap_moves: Array = []   # [node, from (model space), to, from scale, to scale, free at the end]
var swaps := 0          # (tests)
var _lo_tot := {}
var _lo_tot_t := -1.0
func lo_totals() -> Dictionary:   # (worked out a few times a second, not every frame)
	if time - _lo_tot_t > 0.5 or _lo_tot.is_empty():
		_lo_tot = Loadout.totals(Loadout.current(GS.form))
		_lo_tot_t = time
	return _lo_tot
func lo_boost() -> float: return float(lo_totals()["boost"]) if loadout_live() else 1.0
func loadout_live() -> bool:
	return loadout_on and not on_foot and not escape_pilot and is_instance_valid(model) and (GS.form == "ship" or GS.form == "mech")

## SWAP: the next weapon set (one with weapons on it) goes on the mounts. A mech's old guns go onto its back, a ship's
## pull into the hull; the new ones come out and lock on. Firing waits until it's done.
## v14.0 (owner: "not sure what that button does, it doesn't seem to do anything"): SWAP shows only when another,
## different weapon set is fitted (SET 2 in the garage); with one set it did nothing.
func loadout_can_swap() -> bool:
	if not Data.WEAPON_SET_2: return false   # v14.1 (owner: "get rid of the 2nd weapon set")
	if not loadout_live(): return false
	var lo := Loadout.current(GS.form)
	var sets: Array = lo["sets"]
	var a: Dictionary = sets[int(lo["active"])] if int(lo["active"]) < sets.size() else {}
	for i in sets.size():
		if i != int(lo["active"]) and not (sets[i] as Dictionary).is_empty() and sets[i] != a: return true
	return false

func loadout_swap() -> String:
	if not Data.WEAPON_SET_2: return "One weapon set."
	if not loadout_live(): return "No weapon sets here."
	if swap_t > 0.0: return "Swapping..."
	var lo := Loadout.current(GS.form)
	var n: int = (lo["sets"] as Array).size()
	var nxt := -1
	for k in range(1, n):
		var i := (int(lo["active"]) + k) % n
		if not (lo["sets"][i] as Dictionary).is_empty():
			nxt = i
			break
	if nxt < 0: return "Only one weapon set fitted: fit SET 2 in the hangar."
	var holder: Node3D = model.get_node("LoadoutRig")
	var stow: Node3D = holder.get_node_or_null("Back_Stow")
	var mounts := Loadout.rig(model, GS.form)
	var size: float = float(holder.get_meta("size", 6.0))
	_swap_moves.clear()
	for m in lo_nodes:   # the old set: to the back / into the hull
		var g: Node3D = lo_nodes[m]
		if not is_instance_valid(g): continue
		var p0 := model.to_local(g.global_position)
		var p1 := model.to_local(stow.global_position) if GS.form == "mech" and stow != null else model.to_local((mounts[m] as Node3D).global_position).lerp(Vector3.ZERO, 0.6)
		var keep_xf := g.global_transform
		g.get_parent().remove_child(g)
		model.add_child(g)
		g.global_transform = keep_xf
		_swap_moves.append([g, p0, p1, g.scale, g.scale * (0.6 if GS.form == "mech" else 0.001), true])
	var act: Dictionary = lo["sets"][nxt]
	for m in act:   # the new set: out from the back / the hull, onto its mount
		if not mounts.has(m): continue
		var g2 := Loadout.weapon_mesh(str(act[m]), size, GS.form)
		model.add_child(g2)
		if GS.form == "ship" and m in Loadout.HANG_MOUNTS: g2.rotation.z = PI   # v12.68: it comes out hanging, grip up
		var to := model.to_local((mounts[m] as Node3D).global_position)
		var fr: Vector3 = model.to_local(stow.global_position) if GS.form == "mech" and stow != null else to.lerp(Vector3.ZERO, 0.6)
		g2.position = fr
		_swap_moves.append([g2, fr, to, g2.scale * (0.6 if GS.form == "mech" else 0.001), g2.scale, true])
	for c in (stow.get_children() if stow != null else []): c.visible = false   # (what was on the back is now coming off it)
	lo["active"] = nxt
	swap_t = Data.LOADOUT_SWAP_TIME
	swaps += 1
	Sfx.play("transform", -10.0, 1.8)
	return "SET %d: %s" % [nxt + 1, ", ".join(act.values().map(func(w): return str(Loadout.weapon(str(w)).get("short", w))))]

func _update_swap(dt: float) -> void:
	if swap_t <= 0.0: return
	swap_t = maxf(0.0, swap_t - dt)
	var k := 1.0 - swap_t / Data.LOADOUT_SWAP_TIME
	var e := k * k * (3.0 - 2.0 * k)
	for mv in _swap_moves:
		var g: Node3D = mv[0]
		if not is_instance_valid(g): continue
		g.position = (mv[1] as Vector3).lerp(mv[2], e)
		g.scale = (mv[3] as Vector3).lerp(mv[4], e)
	if swap_t <= 0.0:   # done: lock everything in its place
		for mv in _swap_moves:
			if is_instance_valid(mv[0]): (mv[0] as Node3D).queue_free()
		_swap_moves.clear()
		if is_instance_valid(model): lo_nodes = Loadout.dress(model, Loadout.current(GS.form))
		Sfx.play("button", -8.0, 0.7)

## FIRE with a loadout: every weapon of the active set fires from its own mount, at its own rate, while it has ammo
## and isn't overheated; nothing fires mid-swap.
func _fire_loadout(aim_dir: Vector3) -> void:
	if swap_t > 0.0: return
	var lo := Loadout.current(GS.form)
	var act := Loadout.active_set(lo)
	var next_cd := 10.0
	var fired := false
	var mk := GS.mech_arm() if GS.form == "mech" else 1.0
	for m in act:
		var wid := str(act[m])
		var w := Loadout.weapon(wid)
		if w.is_empty() or not Loadout.can_fire(wid): continue
		var key: String = "lo_" + str(m)
		var ready_at: float = float(mount_next.get(key, 0.0))
		if time + 0.001 < ready_at:
			next_cd = minf(next_cd, ready_at - time)
			continue
		mount_next[key] = time + 1.0 / float(w["rate"])
		next_cd = minf(next_cd, 1.0 / float(w["rate"]))
		var g: Node3D = lo_nodes.get(m)
		var from: Vector3 = g.global_position - g.global_basis.z * 0.6 if g != null and is_instance_valid(g) else player.global_position + aim_dir * 5.0
		var big := str(w["class"]) in ["heavy", "missile"]
		_spawn_bolt(from, aim_dir * float(w["speed"]) + vel, float(w["damage"]) * mk * (1.6 if str(w["class"]) == "missile" else 1.0), w["color"], "player", float(w["range"]) / float(w["speed"]))
		if big and not bolts.is_empty(): (bolts[-1]["node"] as Node3D).scale *= 2.2   # (a shell / rocket: a bigger round)
		Loadout.shot(wid)
		fired = true
	gun_cd = minf(next_cd, 0.25)
	if fired and _laser_sfx_cd <= 0.0:
		Sfx.play("laser", -9.0)
		_laser_sfx_cd = 0.07

func _on_wing_guns(pk: String) -> void:
	if pk == "wing_guns" and is_inside_tree(): mount_visuals()

func is_mech_form() -> bool:
	return GS.form == "mech"

# ---------------------------------------------------------------- ship <-> mech transformation
var transform_t := 0.0      # > 0 while transforming (counts up to TRANSFORM_TIME)
var transform_to := ""
var _swapped := false
var _flash: MeshInstance3D
const TRANSFORM_TIME := 3.0
var last_transform_s := 0.0

## Start transforming to the other form. Returns a reason when it can't.
func start_transform() -> String:
	if transform_t > 0.0: return "busy"
	if warp_state != "off": return "warp"
	var to := "ship" if GS.form == "mech" else "mech"
	if to == "mech" and not Packs.is_ready("mechs"):
		Packs.request("mechs")
		return "loading"
	transform_to = to
	transform_t = 0.001
	var ge := _nearest_generic(1600.0)
	if not ge.is_empty(): _chatter(ge, "enemy_transforming", true)
	_swapped = false
	engine_kill = false
	Sfx.play("transform", -2.0)
	return to

## 3 s: the current form tucks/compresses (0-1.4 s), an energy flash covers the swap (1.4 s), the new form
## unfolds and locks (1.4-2.8 s), final lock at 3 s — timed to the clack / chunk / lock / thoom of the sound.
## v13.388 (owner: "real animation transformation, not just barrel roll ... wings folding inward, arms folding inwards
## and outwards before the GLB switches"): fighter -> mech: the wings sweep back and fold up over the body while the
## nose rears up; the mech appears standing where the nose pointed, folded (legs tucked, arms crossed), and opens out
## to the rifle. Mech -> fighter: the mech folds and lies forward, head first; the fighter appears with its wings
## folded and swings them out to lock.
func _update_transform(dt: float) -> void:
	if transform_t <= 0.0: return
	transform_t += dt
	var t := transform_t
	var fold := smoothstep(0.0, 1.3, t) if t < 1.4 else 1.0 - smoothstep(1.45, 2.75, t)
	if t >= 1.4 and not _swapped:
		_swapped = true
		GS.form = transform_to
		set_player_model()
		_spark(player.global_position, Color(0.75, 0.85, 1.0), 22.0, 0.35)
		_spark(player.global_position, Color(1, 1, 1), 12.0, 0.2)
	if is_instance_valid(model):
		var lean := deg_to_rad(Data.TRANSFORM_PITCH_DEG) * fold
		if GS.form == "mech":
			model.scale = Vector3.ONE * lerpf(1.0, 0.8, fold)
			model.rotation = Vector3(-lean if not _swapped else 0.0, 0.0, 0.0)   # (folding into a fighter: it lies forward)
			if not Sections.mech_fold(player_vis, dt, fold):
				Sections.pose_mech(player_vis, 10.0, 1.0, fold)
		else:
			model.scale = Vector3.ONE * lerpf(1.0, 0.88, fold)
			model.rotation = Vector3(lean if not _swapped else 0.0, 0.0, 0.0)   # (into a mech: the nose rears up)
			Sections.fold_wings(player_vis, model, fold)
	if t >= TRANSFORM_TIME:
		last_transform_s = t
		transform_t = 0.0
		if is_instance_valid(model):
			model.scale = Vector3.ONE
			model.rotation = Vector3.ZERO
			if GS.form != "mech": Sections.fold_wings(player_vis, model, 0.0)
		_spark(player.global_position, Color(0.8, 0.9, 1.0), 9.0, 0.25)
		message.emit("Transformation complete: %s form." % GS.form.to_upper())

# ---------------------------------------------------------------- mech movement (no warp, directional boost dashes)
var _boost_was := false
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector3.ZERO   # local direction of the current dash
var last_dash := ""            # e.g. "back-left" (for the HUD and tests)

## Stick direction -> one of 8 forgiving 45-degree sectors (centre stick = forward).
static func dash_sector(stick: Vector2) -> Vector2:
	if stick.length() < 0.3: return Vector2(0, 1)
	var a := snappedf(stick.angle(), PI / 4.0)
	return Vector2(cos(a), sin(a)).round().normalized()

## v1.4n: where a THRUST burst goes, in the craft's own axes. Stick centred = straight UP; otherwise the stick's
## 45-degree sector (x = strafe, y = forward/back). Same rule for the ship and the mech.
static func burst_dir(stick: Vector2) -> Vector3:
	if stick.length() < 0.3: return Vector3.UP
	var sec := dash_sector(stick)
	return Vector3(sec.x, 0, -sec.y).normalized()

static func burst_name(stick: Vector2) -> String:
	if stick.length() < 0.3: return "up"
	var sec := dash_sector(stick)
	return ("forward" if sec.y > 0.5 else ("back" if sec.y < -0.5 else "")) + ("-" if absf(sec.y) > 0.5 and absf(sec.x) > 0.5 else "") + ("right" if sec.x > 0.5 else ("left" if sec.x < -0.5 else ""))

# ---------------------------------------------------------------- v1.8r GROUND mode
var ground_mode := false   # gravity on: walking / landed (mech and ship)
var grounded := false      # standing on the ground right now

## The GROUND button. "on" / "off", or why not: "space" (no ground here), "warp".
func toggle_ground() -> String:
	if not surface_mode or sun_surface: return "space"
	if warp_state != "off": return "warp"
	ground_mode = not ground_mode
	engine_kill = false
	braking = false
	holding = false
	autopilot = null
	dash_t = 0.0
	if not ground_mode: grounded = false
	return "on" if ground_mode else "off"

## v13.263 (owner: "pilot movement like Titanfall, wall-running and grapple; the booster pack flies only a certain
## amount, so wall-running is the saving way to move"): a wall beside the pilot (its side, pointing at the wall).
var wallrun_t := 0.0
var wallrunning := false
var jet_fuel := 1.0
var grapple_at := Vector3.INF
var grapple_t := 0.0
var grapples := 0   # (tests)
func fleet_mech_driving() -> bool: return fleet_mech() and not escape_pilot
func _wall_side(yb: Basis) -> Vector3:
	var p := player.global_position
	for side in [yb.x, -yb.x]:
		if not Boarding.inside(p + (side as Vector3) * Data.WALLRUN_REACH): return side
	return Vector3.ZERO

## TRACTOR on foot inside, with nothing to pull: the GRAPPLE. A line fires the way you look; where it meets a wall or
## the ceiling (in reach) it pulls you there.
func grapple() -> String:
	if not (Data.PILOT_PARKOUR and boarding and escape_pilot and not fleet_mech_driving()) or not is_instance_valid(player): return ""
	var dir: Vector3 = -cam.global_basis.z if is_instance_valid(cam) else -player.global_basis.z
	var p := player.global_position + Vector3(0, Data.FOOT_H * 0.6, 0)
	var last := Vector3.INF
	var step := 3.0
	var d := step
	while d <= Data.GRAPPLE_RANGE:
		var q := p + dir * d
		if not Boarding.inside(q) or q.y > Boarding.roof_at(q) - 1.0 or q.y < Boarding.floor_at(q): break
		last = q
		d += step
	if last == Vector3.INF or d > Data.GRAPPLE_RANGE or p.distance_to(last) < 10.0: return "GRAPPLE: nothing in reach to hook."
	grapple_at = last
	grapple_t = Data.GRAPPLE_TIME
	grapples += 1
	Sfx.play("whoosh", -4.0, 0.9)
	return "GRAPPLE!"

func _grapple_tick(dt: float) -> bool:
	if grapple_at == Vector3.INF: return false
	grapple_t -= dt
	var to := grapple_at - player.global_position
	if to.length() < 6.0 or grapple_t <= 0.0 or not escape_pilot:
		grapple_at = Vector3.INF
		vel *= 0.4
		return false
	vel = to.normalized() * Data.GRAPPLE_SPEED
	grounded = false
	return true

func _ground_move(dt: float, thrust: Vector2, base_speed: float) -> void:
	if grapple_at != Vector3.INF and boarding: return   # v13.263: the grapple line is pulling you
	var yb := Basis.from_euler(Vector3(0, yaw, 0))   # it moves the way it faces on the flat, whatever the nose is doing
	var sp := base_speed * Data.GROUND_WALK
	dash_t = maxf(0.0, dash_t - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	boosting = false
	var boost_now := thrust_held and controls and transform_t <= 0.0
	var pilot_in := Data.PILOT_PARKOUR and boarding and escape_pilot and not fleet_mech_driving()   # v13.263: the pilot on foot inside
	var wall := _wall_side(yb) if pilot_in and not grounded else Vector3.ZERO
	if boost_now and not _boost_was and pilot_in and not grounded:
		if wall != Vector3.ZERO or wallrun_t > 0.0:   # v13.263: a wall jump: up and away from the wall
			var away: Vector3 = -wall if wall != Vector3.ZERO else Vector3.ZERO
			vel = Vector3(vel.x, 0.0, vel.z) + away * Data.WALLJUMP_PUSH + Vector3(0, Data.GROUND_JUMP, 0)
			wallrun_t = 0.0
			last_dash = "walljump"
			Sfx.play("whoosh", -6.0, 1.6)
		elif jet_fuel > Data.JET_BURST_COST:   # the booster pack: a short burst up, while it has fuel
			jet_fuel -= Data.JET_BURST_COST
			vel.y = maxf(vel.y, 0.0) + Data.JET_BURST
			last_dash = "jet"
			Sfx.play("whoosh", -6.0, 1.2)
			_spark_v(player.global_position - Vector3(0, 4.0, 0), Vector3(0, -16.0, 0), Color(0.5, 0.8, 1.0), 6.0, 0.3)
		else: message.emit("BOOSTER EMPTY: land or run a wall to refill it.")
		_boost_was = boost_now
	if boost_now and not _boost_was:
		if not grounded: last_dash = "air"   # in the air THRUST does nothing: gravity brings you down
		elif dash_cd <= 0.0 and GS.energy > Data.GROUND_THRUST_ENERGY:
			GS.energy -= Data.GROUND_THRUST_ENERGY
			dash_cd = Data.GROUND_THRUST_CD
			if thrust.length() < 0.3:   # stick centred: a jump
				vel.y = Data.GROUND_JUMP
				grounded = false
				last_dash = "jump"
			else:   # stick pushed: a burst that way, along the ground
				dash_dir = burst_dir(thrust)
				dash_t = Data.GROUND_DASH_TIME
				last_dash = burst_name(thrust)
			Sfx.play("mech_jets" if GS.form == "mech" and not on_foot and not escape_pilot else "whoosh", -6.0, 1.0 if GS.form == "mech" and not on_foot and not escape_pilot else 1.4)   # v13.522
			_spark_v(player.global_position - Vector3(0, 4.0, 0), Vector3(0, -12.0, 0), Color(0.7, 0.85, 1.0), 6.0, 0.3)
	_boost_was = boost_now
	var desired := -yb.z * sp * thrust.y + yb.x * sp * 0.9 * thrust.x
	var rate: float = Data.GROUND_GRIP if grounded else Data.GROUND_AIR_STEER
	if engine_kill and GS.form == "mech":   # v13.142: engine off on the ground: the mech slides on, slowly losing speed; BOOST restarts it
		if boost_now: engine_kill = false
		else:
			desired = Vector3.ZERO
			rate = Data.MECH_COAST_DRAG
	if dash_t > 0.0:
		desired = yb * dash_dir * sp * Data.GROUND_DASH_MULT
		rate = 9.0
		boosting = true
	var h := Vector3(vel.x, 0.0, vel.z).lerp(desired, minf(1.0, dt * rate))
	var grav := Data.GROUND_GRAVITY
	if pilot_in:   # v13.263 (owner: "pilot moves like Titanfall: wall-running ... the booster only a certain amount")
		if grounded: jet_fuel = minf(1.0, jet_fuel + dt / Data.JET_REFILL)
		if wall != Vector3.ZERO and h.length() > Data.WALLRUN_MIN and wallrun_t < Data.WALLRUN_TIME and grapple_at == Vector3.INF:
			if wallrun_t <= 0.0:
				message.emit("WALL RUN")
				vel.y = maxf(vel.y, 0.0)
			wallrun_t += dt
			grav = Data.GROUND_GRAVITY * Data.WALLRUN_GRAV   # it holds you up, sliding slowly
			h = h - wall * h.dot(wall)   # along the wall, not into it
			jet_fuel = minf(1.0, jet_fuel + dt / Data.JET_REFILL)   # running a wall refills the pack
			wallrunning = true
		else:
			if grounded: wallrun_t = 0.0
			wallrunning = false
	vel = Vector3(h.x, maxf(vel.y - grav * dt, -Data.GROUND_FALL_MAX), h.z)
	if GS.form == "mech" and is_instance_valid(model) and transform_t <= 0.0:   # upright, leaning a little into the walk, legs striding
		var k := clampf(h.length() / maxf(1.0, sp), 0.0, 2.0)
		model.rotation.x = lerpf(model.rotation.x, -deg_to_rad(6.0 * k), minf(1.0, dt * 4.0))
		model.rotation.z = lerpf(model.rotation.z, 0.0, minf(1.0, dt * 4.0))
		var hl := player.global_basis.inverse() * Vector3(h.x, 0.0, h.z)
		if Sections.mech_layers(player_vis, dt, h.length() if grounded else 0.0, hl.x, grounded, _mech_aim(), fire_held): pass   # v13.387: legs + aiming upper body, real clips
		elif not Sections.walk_mech(player_vis, dt, h.length() if grounded else 0.0):   # v13.373: real clips on the legs
			Sections.pose_mech(player_vis, 8.0, dt)
			if grounded: Sections.stride(player_vis, sin(time * Data.WALKER_STRIDE_RATE * 1.4) * Data.WALKER_STRIDE_DEG * minf(1.0, k))

## v13.387: where the player's mech aims, as (yaw, pitch) from its own front: the locked target when it is ahead,
## else the crosshair (the player's forward).
func _mech_aim() -> Vector2:
	var sk: Skeleton3D = player_vis.get("skel")
	var d = player_vis.get("walk_drv")
	if sk == null or not is_instance_valid(sk) or not (d is RefCounted) or not is_instance_valid(player): return Vector2.ZERO
	var to := -player.global_basis.z
	if target != null and is_instance_valid(target) and target is Node3D:
		var tv: Vector3 = (target as Node3D).global_position - player.global_position
		if tv.length() > 1.0 and tv.normalized().dot(to) > 0.2: to = tv.normalized()
	var c: Vector3 = d.Mi * (sk.global_basis.orthonormalized().inverse() * to)
	return Vector2(atan2(-c.z, c.x), atan2(c.y, Vector2(c.x, c.z).length()))

func _mech_move(dt: float, thrust: Vector2, base_speed: float) -> void:
	var fwd := -player.global_basis.z
	var right := player.global_basis.x
	var sp := base_speed * 0.85 * GS.mech_speed()   # v1.9i: the legs set the pace
	dash_t = maxf(0.0, dash_t - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	boosting = false
	var boost_now := thrust_held and controls and transform_t <= 0.0
	if boost_now and not _boost_was and dash_cd <= 0.0 and GS.energy > 18.0:
		dash_dir = burst_dir(thrust)   # thrust.x = strafe, thrust.y = forward(+)/back(-); centred = straight up (v1.4n)
		dash_t = 0.45
		dash_cd = 0.8
		GS.energy -= 18.0
		last_dash = burst_name(thrust)
		Sfx.play("mech_jets", -6.0)   # v13.522
		_spark_v(player.global_position - player.global_basis * dash_dir * 4.0, -(player.global_basis * dash_dir) * 20.0, Color(0.7, 0.85, 1.0), 6.0, 0.3)
	_boost_was = boost_now
	var desired := fwd * sp * thrust.y + right * sp * 0.9 * thrust.x
	var rate := 2.2
	if engine_kill:   # v13.142: engine off: keep drifting on the vector you had (turn and shoot freely); BOOST restarts it
		if boost_now:
			engine_kill = false
			message.emit("Engines restarted.")
		else:
			desired = vel
			rate = 0.0
	if dash_t > 0.0:
		desired = player.global_basis * dash_dir * sp * Data.MECH_BURST_MULT
		rate = 9.0
		boosting = true
	elif boost_now and GS.energy > 1.0 and dash_dir != Vector3.ZERO:
		desired = player.global_basis * dash_dir * sp * 1.7   # holding BOOST keeps pushing that way
		GS.energy = maxf(0.0, GS.energy - Data.THRUST_ENERGY * dt)
		boosting = true
		_booster_particles(dt, 0.2)
	if braking:
		desired = Vector3.ZERO
		if vel.length() < 0.6: braking = false
	vel = vel.lerp(desired, minf(1.0, dt * rate))
	# posture: lean into the motion, arms back when going forward fast
	if is_instance_valid(model) and transform_t <= 0.0:
		var lv := player.global_basis.inverse() * vel
		var fwd_k := clampf(-lv.z / sp, -1.5, 3.2)
		var side_k := clampf(lv.x / sp, -3.0, 3.0)
		model.rotation.x = lerpf(model.rotation.x, -deg_to_rad(clampf(fwd_k * 12.0, -18.0, 30.0)), minf(1.0, dt * 4.0))
		model.rotation.z = lerpf(model.rotation.z, -deg_to_rad(side_k * 10.0), minf(1.0, dt * 4.0))
		if special_state == "charging": model.rotation.z = special_roll   # v1.5o: the mech rolls too
		if not Sections.mech_layers(player_vis, dt, 0.0, lv.x, false, _mech_aim(), fire_held):   # v13.387: flying: the airborne legs, the rifle aimed
			Sections.pose_mech(player_vis, clampf(8.0 + fwd_k * 14.0, -15.0, 55.0), dt)

func _spawn_group(center: Vector3, count: int) -> Array:
	# a fight already going on nearby, or the player close: the new group announces itself as reinforcements
	var busy := enemies.any(func(o): return o["aggro"]) or (is_instance_valid(player) and player.global_position.distance_to(center) < 2500.0 and time > 1.0)
	_group_serial += 1
	var group: Array = []
	var leader := ""
	for i in count:
		# the last ship of a pair or bigger group is sometimes an assault mech
		var kind: String = sys["enemy"]
		# v1.4r / v1.4w: a faction whose own people fly its patrols (Savagers), or its guard wing / hunters
		var own: String = str(sys.get("faction", ""))
		var soldier: Dictionary = roster_pick(own, mini(_guard_slot, Data.PATROL_MAX_SLOT)) if (Factions.replaces_patrols(own) or _guard_spawn) else {}
		# v1.5k: the opening system: the rival nation's low ranks, always hostile (no raider leaders, no story bosses)
		var opening: Dictionary = opening_rule()
		if not opening.is_empty() and not _guard_spawn: soldier = roster_pick(str(opening["faction"]), int(opening["max_slot"]))
		# v1.4z: an enemy home system whose faction has a roster and ships (Phenom, Kaijurai): its own people fly the patrols
		if soldier.is_empty() and not _guard_spawn and str(sys.get("enemy_faction", "")) != "": soldier = roster_pick(str(sys["enemy_faction"]), Data.PATROL_MAX_SLOT)
		if soldier.is_empty() and _incursion != "" and not _guard_spawn:   # a rival's raiding party: common soldiers, now and then led by slot 02
			soldier = roster_pick(_incursion, 2 if (i == 0 and randf() < Data.INCURSION_NAMED_CHANCE) else 1)
			if i == count - 1 or count > Data.INCURSION_SIZE: _incursion_done = true
		if not soldier.is_empty(): kind = roster_fighter(soldier)
		# v1.4y: an enemy home system with its own ships (Kaijurai, Phenom) flies them, taken from its list in turn
		var fleet: Array = sys.get("enemy_ships", []) if soldier.is_empty() and not _guard_spawn else []
		if not fleet.is_empty(): kind = fleet[(_fleet_serial + i) % fleet.size()]
		var sfac := str(soldier.get("faction", "")) if not soldier.is_empty() else (own if _guard_spawn else "")
		var scout_k := "%s_scout" % sfac.to_lower()
		if Data.HOSTILE_FIGHTER_SCOUTS and sfac in FleetCatalog.HOSTILE_FACTIONS and sfac != "Kaijurai" and Data.ENEMIES.has(scout_k) and fleet.is_empty():
			kind = scout_k   # v13.389 (owner): an enemy faction's pilots fly its scout as their fighter (the Kaijurai keep their beasts)
		elif sfac != "" and fleet.is_empty():   # v11.87: the faction's own Level 1 / 2 / 3 fighter
			var tier := 2 if (int(soldier.get("slot", 1)) >= 2 or bool(soldier.get("named_unique", false)) or Factions.hunted(sfac)) else 1
			kind = tier_fighter(sfac, tier, kind)
			tier_log.append([sfac, tier, kind])
			if tier_log.size() > 30: tier_log.pop_front()
		if fleet.is_empty() and soldier.is_empty() and count >= 2 and i == count - 1 and _rng.randf() < 0.5 and Packs.is_ready("mechs"): kind = "mech"
		var mkey: String = faction_mech(str(sys.get("enemy_faction", own)) if own == "" else own) if kind == "mech" else ""   # v1.9i: the system's faction's own mech
		var e := spawn_unit(kind, center + Vector3(_rng.randf_range(-60, 60), _rng.randf_range(-20, 20), _rng.randf_range(-60, 60)), center, mkey)
		e["group"] = _group_serial
		if SystemBuilder.is_enemy_space(sys) and not _guard_spawn: enemy_space_power(e)
		# the first ship flies under a NAMED squad leader (Scar Jackal, Iron Revenant...); everyone else is a generic
		# pilot in that leader's wing
		if not soldier.is_empty():
			assign_roster(e, soldier)
			if not opening.is_empty(): e["provoked"] = true   # the rival's raiders fight you whatever the standing
		elif not fleet.is_empty(): _make_generic(e, str(e["def"].get("faction", "")))   # no named squad leader: they are not the raiders' or corsairs' people
		elif i == 0 and e["node"].has_meta("pilot"): leader = e["node"].get_meta("pilot")["name"]
		elif i > 0: _make_generic(e, leader)
		group.append(e)
	_fleet_serial += count
	if _incursion_done:
		_incursion = ""
		_incursion_done = false
	if busy and group.size() > 1 and not (_guard_spawn and not Factions.hostile(str(sys.get("faction", "")))): _chatter(group[-1], "reinforcements", true)   # (a peaceful guard wing does not announce itself as a threat)
	return group

## v1.5k: the opening-system rule for the system being flown ({} = none). Matched on the system's own data, so code
## that borrows another system's data (the tests do) gets that system's patrols.
func opening_rule() -> Dictionary:
	for k in Data.OPENING_SYSTEMS:
		if is_same(sys, Data.SYSTEMS.get(k, null)): return Data.OPENING_SYSTEMS[k]
	return {}

var _named_down := {}        # named characters you shot down on this visit: they have left the area
var _incursion := ""         # the rival faction raiding this system on this visit ("" = none)
var _incursion_done := false

## Who flies the next ship of a faction's roster: weighted by spawn_weight, slot 01 most often. A NAMED character is
## never out twice at once, and sits out while in custody, while being hunted as a bounty, or after you shot them down
## on this visit. max_slot limits how senior (raiding parties send low ranks). {} = that faction has no roster.
func roster_pick(faction: String, max_slot := 6) -> Dictionary:
	var pilots: Array = Data.ROSTERS.get(faction, {}).get("pilots", [])
	if pilots.is_empty(): return {}
	var open_list: Array = []
	var total := 0.0
	for p in pilots:
		if int(p["slot"]) > max_slot or not Data.ENEMIES.has(str(p["fighter_primary"])): continue   # (no fighter in the game yet: known, but not flying)
		if p["named_unique"]:
			var cid: String = p["character_id"]
			if _named_down.has(cid) or GS.cast_state(cid)["custody"] or not GS.cast_state(cid)["alive"]: continue
			if GS.bounty.get("id", "") == p["id"]: continue
			if enemies.any(func(o): return o.get("pilot", {}).get("character_id", "") == cid): continue
		open_list.append(p)
		total += float(p["spawn_weight"])
	if open_list.is_empty(): return {}
	var roll := randf() * total
	for p in open_list:
		roll -= float(p["spawn_weight"])
		if roll <= 0.0: return Data.roster_pilot(p["id"])
	return Data.roster_pilot(open_list[0]["id"])

## The fighter a character takes out: the primary one, now and then an alternate.
## v11.87 (owner): which level of a faction's own fighter flies. Level 1 (the battleship sheet's starfighter) for the
## regular soldiers, Level 2 for bounties and elite soldiers, Level 3 in the faction's home (capital) system.
## Returns the fighter for that level, or `fallback` when the faction has no fleet or the model isn't in.
static func home_of(sid: String) -> String:
	if Data.RETOPO_BUILDINGS.has(sid): return str(Data.RETOPO_BUILDINGS[sid])
	var st := str((Data.RETOPO_STATIONS.get(sid, {}) as Dictionary).get("*", ""))
	if st.find("_Capital_") >= 0: return st.get_slice("_", 2)
	return ""

func tier_fighter(fac: String, tier: int, fallback: String) -> String:
	var fl: Dictionary = Data.FACTION_FLEET.get(fac, {})
	if fl.is_empty(): return fallback
	if home_of(sys_id) == fac: tier = 3
	var key := str(fl.get(["starfighter", "fighter_l2", "fighter_l3"][clampi(tier, 1, 3) - 1], ""))
	for k in [key, str(fl.get("fighter_l2", "")), str(fl.get("starfighter", ""))]:   # (a missing level: the next one down)
		if k != "" and Data.ENEMIES.has(k) and ShipFactory.has_real_model(k): return k
	return fallback
var tier_log: Array = []   # (tests) [faction, tier asked, ship]

func roster_fighter(p: Dictionary) -> String:
	var alts: Array = p.get("fighter_alternates", [])
	if not alts.is_empty() and randf() < Data.ALT_FIGHTER_CHANCE: return alts[randi() % alts.size()]
	return p["fighter_primary"]

var _fleet_serial := 0        # v1.4y: where the next patrol starts in the system's own ship list
var _guard_spawn := false     # the group being spawned is the faction's own (guard wing or hunters), not a placeholder patrol

## v1.4w: a faction that has fighters keeps a small wing of its own people near its main station. They follow the
## reputation rules: peaceful (shown as a patrol, not a hostile) unless that faction is hostile to you or you shoot.
func spawn_guard() -> Array:
	var f: String = str(sys.get("faction", ""))
	if surface_mode or Factions.replaces_patrols(f) or not Factions.has_fighters(f) or not is_instance_valid(station): return []
	if roster_pick(f, Data.GUARD_MAX_SLOT).is_empty(): return []
	if not opening_rule().is_empty(): return []   # v1.5q: the opening system keeps the owner's test flow (only its opening enemies)
	_guard_spawn = true
	_guard_slot = Data.GUARD_MAX_SLOT
	var g: Array = _spawn_group(station.global_position + Vector3(Data.GUARD_DIST, 60, -Data.GUARD_DIST * 0.4), Data.GUARD_SIZE)
	_guard_spawn = false
	_guard_slot = 6
	for e in g: e["guard"] = true
	return g
var _guard_slot := 6

## RED standing: a hunter group meets you when you enter that faction's space.
func spawn_hunters() -> Array:
	var f: String = str(sys.get("faction", ""))
	if roster_pick(f).is_empty() or not Factions.hunted(f) or not is_instance_valid(player): return []
	_guard_spawn = true
	var at: Vector3 = player.global_position - player.global_basis.z * Data.REP_HUNTER_DIST + Vector3(0, 80, 0)
	var g: Array = _spawn_group(at, Data.REP_HUNTER_SIZE)
	_guard_spawn = false
	for e in g:
		e["aggro"] = true
		e["hunter"] = true
	_guard_spawn = false
	message.emit("%s hunters inbound. You are marked." % Factions.def(f)["display_name"])
	return g

## Put a roster pilot in a unit: their face (normal / damaged) on the radio, and the rank rule on the ship.
func assign_roster(e: Dictionary, p: Dictionary) -> void:
	var g: Dictionary = p.duplicate()
	g["generic"] = true
	e["pilot"] = g
	e["pstate"] = "normal"
	e["node"].set_meta("pilot", g)
	e["faction"] = p.get("faction", "")
	if p.get("named_unique", false):
		e["node"].name = p["name"]
		GS.cast_state(p["character_id"])["current_system"] = sys_id
	apply_rank(e, int(p["rank"]))

## v6.4 (owner): space whose patrols are Kaijurai: a pack of Data.KAIJU_PACK fighters and one kaiju (creature or
## destroyer) instead of the usual pairs.
func kaiju_space() -> bool:
	return (sys.get("enemy_ships", []) as Array).has("kaijurai_fang")

func _spawn_kaiju_patrols() -> void:
	var pts: Array = sys["patrols"]
	if pts.is_empty(): return
	_spawn_set(pts[0], Data.KAIJU_PACK_SHIPS)
	var big: String = Data.KAIJU_BIG[absi(hash(sys_id)) % Data.KAIJU_BIG.size()]
	_spawn_set(pts[1 % pts.size()], [big])

func _spawn_set(center: Vector3, kinds: Array) -> Array:
	_group_serial += 1
	var group: Array = []
	for k in kinds:
		var spread: float = 40.0 + float(Data.ENEMIES[k].get("radius", 7.0)) * 2.0
		var e := spawn_unit(k, center + Vector3(_rng.randf_range(-spread, spread) * 2.0, _rng.randf_range(-spread, spread) * 0.5, _rng.randf_range(-spread, spread) * 2.0), center)
		e["group"] = _group_serial
		if SystemBuilder.is_enemy_space(sys): enemy_space_power(e)
		_make_generic(e, str(e["def"].get("faction", "")))
		group.append(e)
	return group

## v6.4 (owner): a kaiju's tentacles. Inside its reach they stretch out toward you (Data.KAIJU_WINDUP to break away);
## if they get you, one thing is torn off: the shields, then the wings, then the ship.
func _kaiju_reach(e: Dictionary, ppos: Vector3, dt: float) -> void:
	var n: Node3D = e["node"]
	var reach: float = float(e["def"].get("radius", 20.0)) + Data.KAIJU_REACH
	var near: bool = controls and n.global_position.distance_to(ppos) < reach
	e["grab_cd"] = float(e.get("grab_cd", 0.0)) - dt
	e["reach"] = clampf(float(e.get("reach", 0.0)) + (dt if near and e["grab_cd"] <= 0.0 else -dt * 2.0), 0.0, Data.KAIJU_WINDUP)
	_tentacles(e, ppos, float(e["reach"]) / Data.KAIJU_WINDUP)
	if near and e["reach"] >= Data.KAIJU_WINDUP:
		e["reach"] = 0.0
		e["grab_cd"] = Data.KAIJU_GRAB_EVERY
		kaiju_grab(e)

## What one grab does. Returns what was torn off ("shields", "wings", "ship").
func kaiju_grab(e: Dictionary) -> String:
	hit_shake = 1.4
	Sfx.play("hull_hit", -2.0, 0.6)
	var what := ""
	if GS.god_mode: return "none"
	if GS.shield > 0.0:
		GS.shield = 0.0
		shield_delay = 6.0
		what = "shields"
		message.emit("%s tore your shields away! Break off!" % str(e["def"]["name"]))
	elif GS.wing_l > 0.0 or GS.wing_r > 0.0:
		for side in ["l", "r"]:
			if (GS.wing_l if side == "l" else GS.wing_r) <= 0.0: continue
			if side == "l": GS.wing_l = 0.0
			else: GS.wing_r = 0.0
			_blast(Sections.side_point(player_vis, side, model), Data.BLAST_WING, "wing_" + side)
			Sections.set_side_visible(player_vis, side, false)
		what = "wings"
		message.emit("%s ripped your wings off! Get clear!" % str(e["def"]["name"]))
	else:
		GS.hull = 0.0
		what = "ship"
	GS.changed.emit()
	if GS.hull <= 0.0 and controls:
		_explode(player.global_position)
		controls = false
		_die()
	return what

## The tentacles: a few glowing strands from the creature toward you, as long as k (0 = in, 1 = on you).
func _tentacles(e: Dictionary, ppos: Vector3, k: float) -> void:
	var n: Node3D = e["node"]
	var strands: Array = e.get("strands", [])
	if k <= 0.01:
		for s in strands: (s as Node3D).visible = false
		return
	if strands.is_empty():
		for i in 4:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.5
			cm.bottom_radius = 1.6
			cm.height = 1.0
			cm.radial_segments = 6
			cm.rings = 1
			mi.mesh = cm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.85, 0.1, 0.3)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.15, 0.35)
			mat.emission_energy_multiplier = 2.0
			mi.material_override = mat
			add_child(mi)
			strands.append(mi)
		e["strands"] = strands
	var from: Vector3 = n.global_position
	var to: Vector3 = ppos
	var full: float = from.distance_to(to)
	for i in strands.size():
		var s: MeshInstance3D = strands[i]
		var wob := Vector3(sin(time * 7.0 + i * 1.7), cos(time * 6.0 + i * 2.3), sin(time * 5.0 + i)) * 6.0 * (1.0 - k)
		var tip: Vector3 = from.lerp(to + wob, k)
		var len: float = maxf(from.distance_to(tip), 0.1)
		s.visible = true
		var dir: Vector3 = (tip - from) / len
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		var b := Basis.looking_at(dir, up).rotated(Basis.looking_at(dir, up).x, PI * 0.5)
		s.global_transform = Transform3D(b.scaled(Vector3(1.0, len, 1.0)), from.lerp(tip, 0.5))
	if full < 0.0: pass

## v6.2 (owner): in enemy space their ships are stronger (Data.ENEMY_SPACE_POWER).
func enemy_space_power(e: Dictionary) -> void:
	var k: float = Data.ENEMY_SPACE_POWER
	for key in ["hp", "max", "sh", "sh_max", "l", "r", "side_max"]: e[key] = float(e[key]) * k
	var d: Dictionary = (e["def"] as Dictionary).duplicate()
	d["damage"] = float(d["damage"]) * k
	d["reward"] = int(float(d["reward"]) * k)
	e["def"] = d
	e["enemy_space"] = true

## THE RULE: the higher the number, the stronger the ship (Data.RANK_*).
func apply_rank(e: Dictionary, rank: int) -> void:
	var k: float = Data.rank_mult(rank, Data.RANK_HULL_STEP)
	for key in ["hp", "max", "sh", "sh_max", "l", "r", "side_max"]: e[key] = float(e[key]) * k
	var d: Dictionary = (e["def"] as Dictionary).duplicate()
	d["damage"] = float(d["damage"]) * Data.rank_mult(rank, Data.RANK_DAMAGE_STEP)
	d["speed"] = float(d["speed"]) * Data.rank_mult(rank, Data.RANK_SPEED_STEP)
	d["reward"] = int(float(d["reward"]) * Data.rank_mult(rank, Data.RANK_REWARD_STEP))
	e["def"] = d
	e["rank"] = rank

## The bounty you carry hides in this system: put the target out by the first patrol point. {} = not here.
func spawn_bounty() -> Dictionary:
	if not GS.mission.is_empty(): return {}   # v1.5f: a bounty taken from the board turns up at the end of its waypoint chain
	if GS.bounty.get("state", "") != "hunt" or GS.bounty.get("sys", "") != sys_id: return {}
	for o in enemies:
		if o.get("bounty", "") == GS.bounty["id"]: return o
	var p: Dictionary = Data.roster_pilot(GS.bounty["id"])
	if p.is_empty(): return {}
	var at: Vector3 = (sys["patrols"][0] as Vector3) + Vector3(0, 70, 0)
	var fac := str(p.get("faction", ""))
	if Factions.DEFS.has(fac):   # v1.9b (owner): the target flies with at least six of its own (the boss first)
		var grp := spawn_mission_group(at, fac, 1 + Data.BOUNTY_HELPERS, mini(int(p.get("slot", 2)), 2), str(p["id"]), -1)
		if not grp.is_empty():
			for o in grp: o.erase("mission")
			return grp[0]
	var e := spawn_unit(tier_fighter(fac, 2, str(p["fighter_primary"])), at, at)
	assign_roster(e, p)
	e["bounty"] = p["id"]
	e["provoked"] = true   # v1.6g: a bounty target is hostile whatever your standing with its faction
	e["node"].name = "%s (bounty)" % p["name"]
	for i in Data.BOUNTY_HELPERS:   # (no faction defs: plain wingmen of the system's enemy kind)
		var h := spawn_unit(sys["enemy"], at + Vector3(_rng.randf_range(-70, 70), _rng.randf_range(-25, 25), _rng.randf_range(-70, 70)), at)
		h["provoked"] = true
	return e

## A bounty ship is gone: its pilot drifts out in a space suit (stand-in model) for the tractor beam.
func _drop_pilot(at: Vector3, id: String) -> void:
	var pod := Node3D.new()
	pod.name = "Pilot"
	if ShipFactory.has_real_model("pilot_pod"): pod.add_child(ShipFactory.build("pilot_pod"))
	else:
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.8
		cm.height = 3.6
		mi.mesh = cm
		mi.material_override = ShipFactory.mat(Color(0.8, 0.82, 0.86), false, 0.2)
		pod.add_child(mi)
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 3.2
	gm.height = 6.4
	glow.mesh = gm
	glow.material_override = _glow_mat(Color(1.0, 0.3, 0.25))
	pod.add_child(glow)
	add_child(pod)
	pod.global_position = at
	loot.append({"node": pod, "vel": Vector3(_rng.randfn(0, 1), 0.4, _rng.randfn(0, 1)).normalized() * 6.0, "value": 0, "life": Data.PILOT_POD_LIFE, "bounty": id})
	message.emit("%s bailed out. TRACTOR the pilot in." % Data.roster_pilot(id).get("name", "The pilot"))

## Give a unit a generic pilot (AX-01..06) flying under the named leader. Keeps NORMAL until its health falls to
## GENERIC_HURT, then DAMAGED for the rest of the encounter.
func _make_generic(e: Dictionary, leader: String) -> void:
	var g: Dictionary = Data.GENERIC_PILOTS[(_enemy_serial * 7 + _group_serial) % Data.GENERIC_PILOTS.size()].duplicate()
	g["generic"] = true
	g["leader"] = leader if leader != "" else ("Shade" if sys.get("enemy", "") == "raider" else "Hoard")
	e["pilot"] = g
	e["pstate"] = "normal"
	e["node"].set_meta("pilot", g)

## Total health share 0..1 (core + both sides), the number a generic pilot's portrait state follows.
static func unit_health(e: Dictionary) -> float:
	var tot := float(e["max"]) + 2.0 * float(e["side_max"])
	return clampf((maxf(0.0, float(e["hp"])) + maxf(0.0, float(e["l"])) + maxf(0.0, float(e["r"]))) / tot, 0.0, 1.0)

## Latch NORMAL -> DAMAGED at or below GENERIC_HURT. Never flips back, so the portrait cannot flicker around 50 %.
func _update_pilot_state(e: Dictionary) -> void:
	if e.get("pstate", "") == "normal" and unit_health(e) <= Data.GENERIC_HURT: e["pstate"] = "damaged"

## One short radio line from a generic pilot. Important events (force) skip the chatter cooldown.
func _chatter(e: Dictionary, ev: String, force := false) -> bool:
	var p: Dictionary = e.get("pilot", {})
	if p.is_empty() or not controls: return false
	if not force and chatter_cd > 0.0: return false
	chatter_cd = 3.5
	var lines: Array = Data.CHATTER[ev]
	var line: String = lines[_rng.randi() % lines.size()]
	if ev == "critical_damage" and e["pstate"] == "damaged" and _rng.randf() < 0.5: line = p["hurt"]
	last_chatter = {"pilot": p, "event": ev, "state": e["pstate"], "line": line}
	enemy_chatter.emit(p, "[%s]%s" % [e["pstate"], line])
	return true

## The nearest generic pilot that is in the fight (for events about the player: warp, transform).
func _nearest_generic(r: float) -> Dictionary:
	var best := {}
	var bd := r
	for e in enemies:
		if e.get("pilot", {}).is_empty() or not e["aggro"]: continue
		var d: float = (e["node"] as Node3D).global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = e
	return best

## Spawn one hostile ship or mech with three sections (left / core / right).
func spawn_unit(kind: String, pos: Vector3, home: Vector3, model_key := "", scale_k := 1.0) -> Dictionary:
	var e: Dictionary = Data.ENEMIES[kind]
	var is_mech: bool = e.get("mech", false)
	var mk: String = model_key if model_key != "" else str(e.get("model", "enemy"))   # (v1.9i: a faction's own mech)
	if not (ShipFactory.has_real_model(mk) or mk.begins_with("mech") or ShipFactory.is_procedural(mk)): mk = "enemy"   # (v12.68: + the zones' built beasts, drones and L3 stand-ins)
	var n := ShipFactory.build(mk)
	if scale_k != 1.0: n.scale *= scale_k   # v1.9i: a boss mech is bigger
	var node := Node3D.new()
	_enemy_serial += 1
	node.name = "%s %d" % [e["name"], _enemy_serial]
	node.add_child(n)
	node.position = pos
	node.set_meta("kind", "enemy")
	node.set_meta("radius", float(e.get("radius", 7.0)) * maxf(1.0, scale_k * 0.6))
	var pilots: Array = Data.PILOTS.get(sys["enemy"], [])
	if not pilots.is_empty() and not is_mech: node.set_meta("pilot", pilots[_enemy_serial % pilots.size()])
	add_child(node, true)
	var side_hp: float = float(e["hull"]) * Data.SECTION_SHARE
	var ent := {"node": node, "model": n, "hp": e["hull"], "max": e["hull"], "sh": e.get("shield", 0.0), "sh_max": e.get("shield", 0.0), "sh_cd": 0.0,
		"def": e, "vel": Vector3.ZERO, "home": home, "mech": is_mech,
		"l": side_hp, "r": side_hp, "side_max": side_hp, "vis": Sections.setup(n, is_mech) if not e.get("capital", false) else {"l": [], "r": []},   # (v1.9n: a capital ship is not split into wings: its meshes keep their LODs)
		"spark_l": 0.0, "spark_r": 0.0, "sparks": 0, "gun": 0, "core_cd": _rng.randf_range(1.5, 3.0),
		"cd": _rng.randf_range(0.5, 2.0), "orbit": _rng.randf() * TAU, "aggro": false, "strafe": _rng.randf_range(-1, 1), "prev_fwd": Vector3.FORWARD}
	if e.get("capital", false): _ship_box(node, n)   # v11.37 (owner: "I fly through it, it needs to be solid")
	if loadout_on and not e.get("capital", false):   # v12.67 (owner's spec: "AI enemies use the same system"): its loadout sets its hits, armor and speed
		var lfr := "mech" if is_mech else "ship"
		var el := Loadout.for_enemy(lfr, clampi(int(e.get("level", e.get("tier", 1))), 1, 5), "%s|%d" % [kind, _enemy_serial])
		ent["lo"] = el["lo"]
		ent["dmg_k"] = float(el["dmg_k"])
		ent["speed_k"] = float(el["speed_k"])
		ent["hp"] = float(ent["hp"]) * float(el["hp_k"])
		ent["max"] = ent["hp"]
		if is_mech: lo_dress_enemy(ent)
	enemies.append(ent)
	return ent

## v12.67: an enemy mech wears its loadout's weapons on its mounts (the ships' are small: their stats only)
func lo_dress_enemy(ent: Dictionary) -> void:
	if not is_instance_valid(ent.get("model")): return
	Loadout.dress(ent["model"], ent["lo"])

## Weapon mounts still working: "l"/"r" arm or wing guns, plus "core" for a mech's chest cannon.
func unit_guns(e: Dictionary) -> Array:
	var g: Array = []
	if float(e["l"]) > 0.0: g.append("l")
	if float(e["r"]) > 0.0: g.append("r")
	return g

func _build_traffic() -> void:
	for pair in sys["traffic"]:
		for k in Data.TRAFFIC_PER_RUN:      # a cargo hauler, a freighter and a liquid tanker (water, fuel) on each run (v1.8v: fewer)
			var mk: String = ["fleet", "fleet2", "fleet3"][k]
			if not ShipFactory.has_real_model(mk): mk = "fleet"
			var node := Node3D.new()
			node.name = ("Tanker %s-%d" if mk == "fleet3" else "Freighter %s-%d") % [sys["name"], k + 1]
			node.add_child(ShipFactory.build(mk))
			node.set_meta("kind", "traffic")
			node.set_meta("radius", 12.0)
			add_child(node)
			traffic.append({"node": node, "t": float(k) / float(Data.TRAFFIC_PER_RUN), "dir": 1.0 if k != 1 else -1.0})

## v1.4q: Savagers space flies the Savagers' own salvaged carrier; everyone else keeps the fleet carrier.
static func carrier_key(system: Dictionary) -> String:
	return "savager_carrier" if str(system.get("faction", "")) == "Savagers" and ShipFactory.has_real_model("savager_carrier") else "carrier"

func _build_carrier() -> void:
	carrier = Node3D.new()
	var savage: bool = carrier_key(sys) == "savager_carrier"
	carrier.name = "%s Carrier" % ("Savagers" if savage else ("Unity" if sys_id == "solara" else "Frontier"))
	carrier.set_meta("model_key", carrier_key(sys))
	carrier.add_child(ShipFactory.build(carrier_key(sys)))
	carrier.set_meta("kind", "traffic")
	carrier.set_meta("radius", 60.0)
	add_child(carrier)
	var st: Vector3 = station.global_position
	carrier.global_position = st + Vector3(-420, 60, -180)
	face(carrier, Vector3(1, 0, 0.3))
	# a big liquid tanker (water, fuel) holding station off the planet, on the station's side
	if ShipFactory.has_real_model("tanker") and is_instance_valid(planet):
		tanker = Node3D.new()
		tanker.name = "%s Fuel Tanker" % sys["name"]
		tanker.add_child(ShipFactory.build("tanker"))
		tanker.set_meta("kind", "traffic")
		tanker.set_meta("radius", 55.0)
		add_child(tanker)
		var out: Vector3 = (st - planet.global_position).normalized()
		tanker.global_position = planet.global_position + out * (float(planet.get_meta("radius")) + 520.0) + out.cross(Vector3.UP).normalized() * 380.0
		face(tanker, out.cross(Vector3.UP).normalized())

# ---------------------------------------------------------------- v11.63: lane freighters (owner's freighter block)
## The system's cargo faction: its own faction when it has a freighter, otherwise one picked from the system name.
## v11.89 (owner): a system's lanes carry its own faction's freighters, its ally's, and Unity's (Unity trades everywhere);
## never a rival's. Order: own, own, ally, Unity (a missing one is the system's own again).
static func cargo_factions(system: Dictionary, sid: String) -> Array:
	var own := cargo_faction(system)
	var ally := str(((Data.SYSTEM_ROLES.get(sid, {}) as Dictionary).get("ally", {}) as Dictionary).get("faction", ""))
	if not Data.CARGO_SHIPS.has(ally): ally = own
	return [own, own, ally, "Unity"]

static func cargo_faction(system: Dictionary) -> String:
	var f := str(system.get("faction", ""))
	if Data.CARGO_SHIPS.has(f): return f
	return Data.CARGO_FACTIONS[absi(hash(str(system.get("name", "")))) % Data.CARGO_FACTIONS.size()]

func _build_freighters() -> void:
	for f in freighters:
		if is_instance_valid(f["node"]): f["node"].queue_free()
	freighters.clear()
	_freighter_wait = 0.0
	if lanes.is_empty(): return
	if not Packs.is_ready("cargo_ships"):   # (v11.68: their pack is still coming: they start once it is in)
		if not Packs.pack_ready.is_connected(_on_cargo_pack): Packs.pack_ready.connect(_on_cargo_pack)
		return
	var facs := cargo_factions(sys, sys_id)
	for k in Data.FREIGHTERS_PER_SYSTEM: spawn_freighter(facs[k % facs.size()], 1 + k % 2, k)

func _on_cargo_pack(pk: String) -> void:
	if pk != "cargo_ships" or not is_inside_tree() or surface_mode: return
	if Packs.pack_ready.is_connected(_on_cargo_pack): Packs.pack_ready.disconnect(_on_cargo_pack)
	if freighters.is_empty(): _build_freighters()

## One freighter of `typ` (1 or 2) on lane k % lanes, running up or down it.
func spawn_freighter(fac: String, typ: int, k: int) -> Dictionary:
	if lanes.is_empty(): return {}
	var key: String = Data.CARGO_SHIPS[fac]["t%d" % typ]
	var node := Node3D.new()
	node.name = "%s Freighter %s-%d" % [fac, "I" if typ == 1 else "II", k + 1]
	var model := ShipFactory.build(key)
	model.name = "Model"
	node.add_child(model)
	node.set_meta("kind", "traffic")
	node.set_meta("freighter", true)
	var ln: float = Data.FREIGHTER_LEN[typ - 1]
	node.set_meta("radius", ln * 0.5)
	add_child(node)
	var hp: float = Data.FREIGHTER_HP[typ - 1]
	var bh: float = hp * Data.FREIGHTER_BOOSTER_SHARE
	var f := {"node": node, "key": key, "faction": fac, "type": typ, "lane": k % lanes.size(), "track": "up" if k % 2 == 0 else "down",
		"s": 0.0, "hp": hp, "max": hp, "boost_hp": bh, "boost_max": bh, "len": ln, "dead": false}
	f["s"] = _fr_len(f) * (0.25 + 0.5 * float(k % 2))
	freighters.append(f)
	_move_freighter(f, 0.0)
	return f

func _fr_path(f: Dictionary) -> Array:
	var ln: Dictionary = lanes[int(f["lane"]) % lanes.size()]
	var pts: Array = (ln["up"] as Array).duplicate() if f["track"] == "up" else (ln["down"] as Array).duplicate()
	if f["track"] == "down": pts.reverse()   # (the "up" rings run A -> B, the "down" rings B -> A)
	return pts

func _fr_len(f: Dictionary) -> float:
	var pts := _fr_path(f)
	var t := 0.0
	for i in pts.size() - 1: t += (pts[i] as Vector3).distance_to(pts[i + 1])
	return t

## The freighter's speed now: full, or a crawl once the booster is broken.
static func freighter_speed(f: Dictionary) -> float:
	return Data.FREIGHTER_SPEED * (Data.FREIGHTER_CRAWL if float(f["boost_hp"]) <= 0.0 else 1.0)

func _move_freighter(f: Dictionary, dt: float) -> void:
	var pts := _fr_path(f)
	if pts.size() < 2: return
	f["s"] = float(f["s"]) + freighter_speed(f) * dt
	var total := _fr_len(f)
	if float(f["s"]) >= total:   # end of the lane: back the other way on the other track
		f["track"] = "down" if f["track"] == "up" else "up"
		f["s"] = 0.0
		pts = _fr_path(f)
	var left := float(f["s"])
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := a.distance_to(b)
		if left <= d or i == pts.size() - 2:
			var n: Node3D = f["node"]
			n.global_position = a.lerp(b, clampf(left / maxf(d, 0.001), 0.0, 1.0))
			face(n, b - a)
			return
		left -= d

func _update_freighters(dt: float) -> void:
	for i in range(freighters.size() - 1, -1, -1):
		var f: Dictionary = freighters[i]
		if f["dead"] or not is_instance_valid(f["node"]):
			freighters.remove_at(i)
			continue
		_move_freighter(f, dt)
	if _freighter_wait > 0.0:
		_freighter_wait -= dt
		if _freighter_wait <= 0.0:
			var have := {1: 0, 2: 0}
			for f in freighters: have[int(f["type"])] += 1
			spawn_freighter(cargo_faction(sys), 1 if have[1] <= have[2] else 2, freighters.size())

## The freighter dictionary behind a node ({} = not a freighter).
func freighter_of(n: Node3D) -> Dictionary:
	for f in freighters:
		if f["node"] == n: return f
	return {}

## Which zone of the hull a point is in: "head" (front), "booster" (rear) or "body", by where it sits along the spine.
static func freighter_zone(f: Dictionary, p: Vector3) -> String:
	var n: Node3D = f["node"]
	var lz: float = (n.global_transform.affine_inverse() * p).z   # nose is -Z
	var u := clampf((lz + float(f["len"]) * 0.5) / float(f["len"]), 0.0, 1.0)   # 0 = nose, 1 = tail
	var z: Dictionary = Data.FREIGHTER_ZONES[int(f["type"]) - 1]
	if u < float(z["head"]): return "head"
	if u > 1.0 - float(z["booster"]): return "booster"
	return "body"

## A world point at the middle of a zone (tests, effects).
static func freighter_zone_point(f: Dictionary, zone: String) -> Vector3:
	var z: Dictionary = Data.FREIGHTER_ZONES[int(f["type"]) - 1]
	var L: float = f["len"]
	var u: float = {"head": float(z["head"]) * 0.5, "booster": 1.0 - float(z["booster"]) * 0.5}.get(zone, 0.5)
	var n: Node3D = f["node"]
	return n.global_transform * Vector3(0, 0, -L * 0.5 + u * L)

## The zone a shot from -> to hits ("" = a miss): the segment against the spine, within the hull's half-thickness.
func freighter_seg_zone(f: Dictionary, from: Vector3, to: Vector3) -> String:
	if f["dead"] or not is_instance_valid(f["node"]): return ""
	var n: Node3D = f["node"]
	var c := n.global_position
	var L: float = f["len"]
	if _seg_closest(from, to, c).distance_to(c) > L * 0.5 + 8.0: return ""
	var ax := -n.global_basis.z.normalized()
	var r: float = Data.FREIGHTER_HIT_R[int(f["type"]) - 1]
	var steps := 8
	for k in steps + 1:   # walk the spine from tail to nose, nearest point of the shot to each spot
		var q := c + ax * lerpf(-L * 0.5, L * 0.5, float(k) / float(steps))
		var sp := _seg_closest(from, to, q)
		if sp.distance_to(q) <= r: return freighter_zone(f, sp)
	return ""

## Damage to a freighter: every hit takes hull; hits on the booster also wear the booster, and once it breaks the
## freighter crawls. The ship is only destroyed when the whole hull is gone.
func hit_freighter(f: Dictionary, dmg: float, zone: String) -> void:
	if f["dead"]: return
	var n: Node3D = f["node"]
	if zone == "booster" and float(f["boost_hp"]) > 0.0:
		f["boost_hp"] = float(f["boost_hp"]) - dmg
		if float(f["boost_hp"]) <= 0.0:
			_explode(freighter_zone_point(f, "booster"), 6.0)
			message.emit("%s: booster destroyed, it's crawling." % n.name)
	f["hp"] = float(f["hp"]) - dmg
	_spark(freighter_zone_point(f, zone), Color(1, 0.8, 0.5), 3.0, 0.25)
	if float(f["hp"]) <= 0.0:
		f["dead"] = true
		_explode(n.global_position, float(f["len"]) * 0.4)
		message.emit("%s destroyed." % n.name)
		if target == n: target = null
		n.queue_free()
		_freighter_wait = Data.FREIGHTER_RESPAWN

# ---------------------------------------------------------------- per frame
var _mem_reported := false
## v11.54 (owner: "it shows on the map only once scanned / discovered"): fly within HIDDEN_FIND_RANGE of a hidden
## station (it sits in the nebula fog) and it is charted for good: on the map, in the lists, dockable.
func _find_hidden() -> void:
	for n: Node3D in hidden_extras.duplicate():
		if not is_instance_valid(n) or not is_instance_valid(player): continue
		if n.global_position.distance_to(player.global_position) > Data.HIDDEN_FIND_RANGE: continue
		reveal_hidden(n)

func reveal_hidden(n: Node3D) -> void:
	hidden_extras.erase(n)
	extras.append(n)
	if n.get_meta("dock", false): docks3d.append(n)
	var d: Dictionary = n.get_meta("info", {})
	if not (str(d.get("id", "")) in GS.found_stations): GS.found_stations.append(str(d.get("id", "")))
	message.emit("Hidden station found: %s. It is on your map now." % str(d.get("name", n.name)))
	Sfx.play("ui_ok", -4.0)

func _process(dt: float) -> void:
	time += dt
	if not hidden_extras.is_empty() and Engine.get_process_frames() % 20 == 0: _find_hidden()
	warp_flash = maxf(0.0, warp_flash - dt)
	_follow_mission(dt)
	if not _mem_reported and time > 3.0:
		_mem_reported = true
		if OS.has_feature("web") or OS.get_environment("HL_PROFILE") != "": print(memory_report())
	if not is_instance_valid(player): return
	_step_from = player.global_position   # v13.330: where this frame's step starts (walls everywhere push you back this side)
	_step_dt = dt
	_update_heat(dt)   # v13.284
	_update_player(dt)
	_update_nacelles(dt)   # v9.8
	_fog_t -= dt
	if _fog_t <= 0.0 and not surface_mode:   # v8.9 (owner, Freelancer): the map uncovers round you as you fly
		_fog_t = 1.0
		GS.explore(sys_id, player.global_position, Data.FOG_REVEAL)
	Missions.tick(self, dt)   # v1.5f
	_update_special(dt)   # v1.5o
	_update_nests(dt)   # v10.8
	_update_clash()   # v11.41
	_board_outside()   # v11.45
	_update_carriers(dt)   # v11.33
	_update_nav()   # v1.5i
	_update_beacon()
	_update_buoys()   # v10.4
	_update_lod_sets(dt)   # v13.389
	_update_nebulae(dt)   # v1.9s
	_update_atmo_dome()   # v1.9z
	_update_enemies(dt)
	_escort_tick()   # v13.526: a hired escort forms up once you are out flying
	if not allies.is_empty(): _update_allies(dt)   # v1.9n
	_update_traffic(dt)
	if not fleet_visitors.is_empty(): _update_fleet_visitors(dt)   # v12.97
	if not _pieces.is_empty(): _update_pieces(dt)   # v11.67: burning wreck pieces
	if not post_wave.is_empty(): _update_post_wave()   # v11.70
	if not freighters.is_empty() or _freighter_wait > 0.0: _update_freighters(dt)   # v11.63
	_update_bolts(dt)
	_update_missiles(dt)
	_update_nukes(dt)
	_update_nuke_fx(dt)
	_update_trails(dt)
	_update_blasts(dt)
	_update_mines(dt)
	_update_loot(dt)
	if Data.FLIGHT_SCANS: _scan_tick(dt)   # v13.270: patrols scan your hold for contraband
	_update_asteroids(dt)   # v1.7x
	_update_effects(dt)
	if not roamers.is_empty(): _update_roamers(dt)   # v1.9d
	_collisions(dt)
	if surface_mode: _surface_update(dt)
	_update_camera(dt, false)
	_hook_draw_shift()   # v9.1: the floating origin for drawing (hooks itself up once)
	_update_sun(dt)
	_ambient_anim(dt)
	if not is_instance_valid(target): target = null
	if target == null or target.get_meta("kind", "") != "enemy": _auto_target()
	# respawn hostiles once a system is cleared
	if enemies.is_empty() and not surface_mode:
		respawn_timer += dt
		if respawn_timer > 40.0:
			respawn_timer = 0.0
			for p in (sys["patrols"] as Array).slice(0, Data.PATROL_GROUPS):
				if p.distance_to(player.global_position) > 700.0: _spawn_group(p, 2)

## The sun: blooms the closer and the more head-on you look at it; warns inside the heat zone; the sphere destroys the ship.
func _update_sun(dt: float) -> void:
	if surface_mode and sun_surface:
		_sun_heat(dt)
		return
	if surface_mode or sun_pos == Vector3.INF or not is_instance_valid(cam):
		sun_flare = 0.0
		sun_hazard = 0
		return
	var to := sun_pos - cam.global_position
	var dist := to.length()
	var surf := maxf(dist - sun_radius, 0.0)
	var facing := clampf(((-cam.global_basis.z).dot(to / maxf(dist, 1.0)) - 0.82) / 0.18, 0.0, 1.0)
	var near := clampf(1.0 - surf / Data.SUN_BLOOM_RANGE, 0.0, 1.0)
	var want := facing * facing * (0.12 + 0.88 * near * near)
	sun_flare = lerpf(sun_flare, want, clampf(dt * 5.0, 0.0, 1.0))
	# The sun is real-sized and very far; its picture is drawn at most SUN_DRAW_MAX away, shrunk to look identical.
	var k := minf(dist, Data.SUN_DRAW_MAX) / maxf(dist, 1.0)
	var at := cam.global_position + to * k
	if is_instance_valid(sun_core):
		sun_core.global_position = at
		sun_core.scale = Vector3.ONE * k
	if is_instance_valid(sun_glow):
		sun_glow.global_position = at
		sun_glow.scale = Vector3.ONE * k * (1.0 + 0.9 * sun_flare + 0.06 * sin(time * 1.7))
	var pd := (sun_pos - player.global_position).length()
	var was := sun_hazard
	sun_hazard = 1 if pd < sun_radius * Data.SUN_WARN else 0
	if sun_hazard == 1 and was == 0: message.emit("Hull temperature rising — %s" % ("heat shield holding." if GS.has_heat_shield() else "turn away from the star!"))
	if pd < sun_radius and controls and not entering:
		if warp_state != "off":   # hitting it at warp is a crash, like a planet
			sun_hazard = 2
			message.emit("Warp impact with the star!")
			_explode(player.global_position)
			controls = false
			drop_warp()
			_die()
			return
		entering = true
		Packs.request("planets")
		atmosphere_entered.emit(sun_body)   # the star has a surface: same way in as a planet

## On a star's surface the heat eats the shields, then the hull, fast. A heat shield (GS.heat_shield) stops it.
func _sun_heat(dt: float) -> void:
	sun_flare = 0.0
	heat_shielded = GS.has_heat_shield()
	sun_hazard = 0 if heat_shielded else 1
	if heat_shielded or not controls: return
	if not _sun_burned:
		GS.shield = maxf(0.0, GS.shield - GS.max_shield() / Data.SUN_SHIELD_SECS * dt)
		if GS.shield <= 0.0: _sun_burned = true   # once the shields are gone they stay gone here
	else:
		GS.shield = 0.0
		GS.hull -= GS.max_hull() / Data.SUN_HULL_SECS * dt
	hit_shake = maxf(hit_shake, 0.12)
	if GS.hull <= 0.0:
		GS.hull = 0.0
		sun_hazard = 2
		message.emit("Burned up in the star.")
		_explode(player.global_position)
		controls = false
		_die()

## v8.6 (owner): a hit on your shield shows the force field: a see-through bubble round the ship that flashes, brightest
## where the shot landed, then fades back to nothing.
var shield_flash := 0.0
var _pshell: Node3D   # v13.362: the player's shield skin (shape of the ship), lit by hits
const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float k = 0.0;
uniform vec3 hit_dir = vec3(0.0, 0.0, -1.0);
varying vec3 ln;
void vertex() { ln = normalize(VERTEX); }
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float spot = pow(max(dot(ln, normalize(hit_dir)), 0.0), 6.0);
	float hexes = 0.5 + 0.5 * sin(ln.x * 40.0) * sin(ln.y * 40.0) * sin(ln.z * 40.0);
	ALBEDO = col.rgb;
	ALPHA = clamp((rim * 0.8 + spot * 1.4) * (0.6 + 0.4 * hexes) * k, 0.0, 1.0);
}
"""
func shield_hit(at: Vector3) -> void:
	if not is_instance_valid(player) or not is_instance_valid(model): return
	# v13.362 (owner: "all ships' shields should be with the silhouette, a little bit bigger ... not a sphere around it"):
	# a hit lights your shield as a skin the shape of your own ship (or mech), not a ball
	if not is_instance_valid(_pshell) or _pshell.get_parent() != model:
		if is_instance_valid(_pshell): _pshell.queue_free()
		_pshell = _shield_shell(model, Data.SHELL_GROW_PLAYER)
		_pshell.name = "PlayerShieldShell"
	shield_flash = 1.0

func _update_player(dt: float) -> void:
	if shield_flash > 0.0 and is_instance_valid(_pshell):
		shield_flash = maxf(0.0, shield_flash - dt * 2.2)
		_pshell.visible = shield_flash > 0.0
		_shell_k(_pshell, shield_flash)
	var s: Dictionary = GS.ship()
	var base_speed: float = s["speed"]
	var turn: float = float(s["turn"]) * (1.0 + GS.mod("turn"))   # (v1.9w: + Control Unit)
	if loadout_live():   # v12.67: the parts and the weight you carry set the speed; swaps and heat tick on
		base_speed *= float(lo_totals()["speed"])
		_update_swap(dt)
		Loadout.cool(dt)
	gun_cd = maxf(0.0, gun_cd - dt)
	shield_delay = maxf(0.0, shield_delay - dt)
	hit_shake = maxf(0.0, hit_shake - dt * 2.5)
	call_cd = maxf(0.0, call_cd - dt)
	chatter_cd = maxf(0.0, chatter_cd - dt)
	_tick_cloak(dt)   # v10.6: the crackle and the glass look
	if cloaked:   # v8.3 (owner): the cloak burns power; when it runs out you show again
		GS.energy = maxf(0.0, GS.energy - Data.CLOAK_DRAIN * dt)
		if GS.energy <= 0.0: set_cloak(false)
	else: GS.energy = minf(Data.ENERGY_MAX, GS.energy + Data.ENERGY_REGEN * (1.0 + GS.mod("energy_regen")) * dt)   # (v1.9w: + Power Cell)
	if GS.mod("repair") > 0.0 and shield_delay <= 0.0 and GS.hull < GS.max_hull(): GS.hull = minf(GS.max_hull(), GS.hull + GS.max_hull() * GS.mod("repair") * dt)   # v1.9w: Maintenance Port
	for k in ["shield_cd", "energy_cd", "repair_cd", "missile_cd", "mine_cd"]: set(k, maxf(0.0, float(get(k)) - dt))
	if GS.wing_l <= 0.0 or GS.wing_r <= 0.0:
		player_spark -= dt
		if player_spark <= 0.0 and model.visible:
			player_spark = _rng.randf_range(3.0, 5.0)
			var ps := Sections.side_point(player_vis, "l" if GS.wing_l <= 0.0 else "r", model)
			_spark_v(ps, Vector3(_rng.randfn(0, 5), _rng.randfn(0, 5), _rng.randfn(0, 5)), Color(1.0, 0.85, 0.5), 1.8, 0.15)
	if shield_delay <= 0.0 and GS.shield < GS.max_shield():
		GS.shield = minf(GS.max_shield(), GS.shield + GS.max_shield() * 0.12 * dt)
	if not lane.is_empty():   # v1.4l: riding a trade lane: the lane flies the ship
		_lane_update(dt)
		return
	if formation_on() and controls:   # v13.164: the lead ship flies you
		_formation_update(dt)
		return
	_update_transform(dt)
	if GS.form == "mech": turn *= 1.3   # mechs pivot faster
	var steer := aim if controls else Vector2.ZERO
	var thrust := move if controls else Vector2.ZERO
	if autopilot != null and is_instance_valid(autopilot) and controls:
		var ap := _autopilot_input()
		steer = ap[0]
		thrust = ap[1]
	if special_state == "turning": steer = Vector2.ZERO   # v1.9c: on release the special turns the ship itself (while you hold it you fly)
	if man_kind != "":   # v1.9l: a SPECIAL manoeuvre flies the ship for a moment
		steer = Vector2.ZERO
		_man_update(dt)
	if warp_state == "on": steer *= 0.35 # heavy steering at warp speed
	# full loops: pitch is not capped. Upside down, left/right steering is mirrored so it still turns the way the
	# stick points on screen (the camera rolls over with the ship).
	yaw -= steer.x * turn * dt * (1.0 if cos(pitch) >= 0.0 else -1.0)
	pitch = wrapf(pitch - steer.y * turn * 0.8 * dt, -PI, PI)
	player.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	# v1.5n THRUST ARC: while THRUST is on, the ship's nose rears up into an arc (more when you are climbing or pulling
	# up), and settles back to level when you let go. The model only: the flight itself does not change.
	var climb := 0.0
	if vel.length() > 5.0: climb = maxf(0.0, vel.normalized().dot(Vector3.UP))
	var arc_want := 0.0
	if boosting and warp_state == "off": arc_want = deg_to_rad(Data.THRUST_ARC_DEG) * clampf(Data.THRUST_ARC_BASE + maxf(0.0, -steer.y) + climb, 0.0, 1.0)
	thrust_arc = lerpf(thrust_arc, arc_want, minf(1.0, dt * (Data.THRUST_ARC_IN if arc_want > thrust_arc else Data.THRUST_ARC_OUT)))
	if is_instance_valid(model) and GS.form != "mech" and transform_t <= 0.0:
		model.rotation.z = lerpf(model.rotation.z, -steer.x * 0.55, minf(1.0, dt * 4.0))
		model.rotation.x = lerpf(model.rotation.x, -steer.y * 0.12 + thrust_arc, minf(1.0, dt * 6.0))
		if special_state == "charging": model.rotation.z = special_roll   # v1.5o: the barrel roll while the special charges
		if man_kind != "": model.rotation.z = man_roll   # v1.9l: the manoeuvre's barrel roll
	var fwd := -player.global_basis.z
	var right := player.global_basis.x
	_booster_flame(dt)
	boosting = false
	var rate := 1.8
	if warp_state == "charging":
		# the drive spools while you keep flying (escape run): energy builds behind the ship, weapons stay locked
		var wt0 := warp_t
		warp_t += dt
		# v13.534 (owner: "I need a better warping sound"): the new spool-and-jump starts so its whoom lands on the jump
		if wt0 < Data.WARP_CHARGE - Data.WARP_WHOOM_AT and warp_t >= Data.WARP_CHARGE - Data.WARP_WHOOM_AT: Sfx.play_take("hl2_warp_jump", 0, -3.0)
		_booster_particles(dt, clampf(warp_t / Data.WARP_CHARGE, 0.0, 1.0))
		_warp_bulge(clampf(warp_t / Data.WARP_CHARGE, 0.0, 1.0))
		if warp_t >= Data.WARP_CHARGE:
			warp_state = "on"
			warp_flash = 0.8
			engine_kill = false
			_warp_bulge(-1.0)
			vel = fwd * base_speed * Data.WARP_MULT   # the ship shoots forward
			_spark(player.global_position - fwd * 4.0, Color(0.8, 0.85, 1.0), 26.0, 0.4)
			if Sfx.streams.get("hl2_warp_jump") == null: Sfx.play("warp_go", -2.0)
			message.emit("Warp! Weapons locked until you drop out.")
	if ground_mode and surface_mode and warp_state == "off":   # v1.8r: gravity, walking / landed
		_ground_move(dt, thrust, base_speed)
	elif GS.form == "mech" and warp_state == "off":
		_mech_move(dt, thrust, base_speed)
	elif warp_state == "on":
		var wsp: float = base_speed * Data.WARP_MULT
		if ram_shield: wsp = minf(wsp, Data.RAM_WARP_SPEED)   # v13.77 (owner): with the ram shield up, half warp speed
		if autopilot != null and is_instance_valid(autopilot):   # v8.9: at ~3 km/s the autopilot eases off as it closes in (no overshoot)
			var ap_at: Vector3 = _ap_goal if _ap_goal != Vector3.INF else autopilot.global_position   # v13.238: where it is really heading (a planet's centre is far past its gate)
			wsp = minf(wsp, maxf(base_speed * 4.0, (ap_at.distance_to(player.global_position) - 400.0) / Data.WARP_EASE))
		vel = vel.lerp(fwd * wsp, minf(1.0, dt * 1.2))
		_booster_particles(dt, 0.5)
	elif engine_kill:
		if warp_drift: _booster_particles(dt, 0.35)   # v11.47 (owner, Freelancer): still flying at warp speed: the warp look stays while every weapon works
		# engines off: keep drifting on the current vector while the nose turns freely.
		# v11.64 (owner): drifting at warp speed, THRUST keeps the momentum: same speed, swung round to where the nose points
		if warp_drift and thrust_held and controls and GS.energy > 1.0:
			boosting = true
			GS.energy = maxf(0.0, GS.energy - Data.THRUST_ENERGY * dt)
			var keep_v := maxf(vel.length(), base_speed * Data.BURST_MULT * lo_boost())
			var vd := vel.normalized() if vel.length() > 0.1 else fwd
			vel = vd.slerp(fwd, minf(1.0, dt * Data.DRIFT_BOOST_RATE)).normalized() * keep_v   # (turn the vector, keep its length)
			_booster_particles(dt, 0.5)
		# v1.9u (owner): THRUST restarts the engines and puts you straight back at full thrust speed
		elif thrust_held and controls and GS.energy > 1.0:
			engine_kill = false
			warp_drift = false
			_boost_was = false
			message.emit("Engines restarted.")
	elif braking:
		vel = vel.lerp(Vector3.ZERO, minf(1.0, dt * 3.0))
		if vel.length() < 0.6:
			vel = Vector3.ZERO
			braking = false
			holding = true
			message.emit("Full stop.")
	else:
		# default cruise: centred stick holds Data.CRUISE, forward speeds up to full, pulling back slows to a stop
		var f := thrust.y if thrust.y >= 0.0 else thrust.y * 0.5
		if cruise_assist:
			if thrust.length() > 0.15 or thrust_held: holding = false
			if thrust.y < -0.9 and vel.length() < 2.0: holding = true   # pulled all the way back to a stop: stay there
			# v1.4n: holding the stick forward IS the throttle: it builds gradually to FORWARD_MULT x ship speed
			# (Cadet: 100 m/s) and settles back to cruise when you let go. The autopilot keeps its old, gentler top speed.
			var top: float = 1.0 if (autopilot != null and is_instance_valid(autopilot)) else Data.FORWARD_MULT
			f = Data.CRUISE + thrust.y * (top - Data.CRUISE) if thrust.y >= 0.0 else Data.CRUISE * (1.0 + thrust.y)
			if thrust.y > 0.15 and top > 1.0: rate = Data.FORWARD_RATE
			if holding: f = 0.0
		if cruise_max:   # v12.61 (owner): CRUISE: full speed without holding the stick forward; pull back (or STOP) ends it
			if thrust.y < -0.5 or holding or braking: cruise_max = false
			else:
				f = Data.FORWARD_MULT
				rate = Data.FORWARD_RATE
		var desired := fwd * base_speed * f + right * base_speed * 0.6 * thrust.x
		# v1.4n: THRUST = an instant burst at BURST_MULT x ship speed (Cadet: 120 m/s) the way the stick points,
		# straight up with the stick centred. Holding the button keeps you moving that way.
		var burst_now := thrust_held and controls and GS.energy > 1.0
		if burst_now and not _boost_was:
			dash_dir = burst_dir(thrust)
			last_dash = burst_name(thrust)
			vel = player.global_basis * dash_dir * base_speed * Data.BURST_MULT * lo_boost()
			Sfx.play("whoosh", -6.0, 1.3)
		_boost_was = burst_now
		if burst_now and dash_dir != Vector3.ZERO:
			boosting = true
			GS.energy = maxf(0.0, GS.energy - Data.THRUST_ENERGY * dt)
			desired = player.global_basis * dash_dir * base_speed * Data.BURST_MULT * lo_boost()
			rate = Data.BURST_RATE
			_booster_particles(dt, 0.25)
		vel = vel.lerp(desired, minf(1.0, dt * rate))
	_rush_vel(dt)   # v13.72: the pilot's / mech's WARP rush sets the speed last
	player.global_position += vel * dt
	speed_now = vel.length()
	if controls and warp_state == "off" and transform_t <= 0.0:
		var want := (fire_held or fire_lock) and not build_mode   # (v12.25: in BUILD, FIRE is PLACE)
		if GS.is_auto("guns") and _in_fire_cone(target) and not (boarding and str(board.get("phase", "")) in ["sneak", "calm"]): want = true   # v12.47: sneaking, you choose when to shoot (v13.165: or calm)
		var cost := Data.ENERGY_PER_GUN * float(GS.core_slots().size() + GS.mount_items().filter(func(x): return Data.WEAPONS.has(x)).size())   # (v1.9e: only fitted guns use gun energy; v1.9u: + the core gun)
		if want and gun_cd <= 0.0 and GS.energy >= cost:
			GS.energy -= cost
			_fire_guns()
		_auto_systems(dt)

# ---------------------------------------------------------------- engine controls
var cruise_max := false   # v12.61: CRUISE (tap the SPEED readout): full speed, hands off the stick
func toggle_cruise() -> bool:
	cruise_max = not cruise_max
	if cruise_max:
		holding = false
		braking = false
		engine_kill = false
	return cruise_max

func full_stop() -> void:
	cruise_max = false
	if rush_state != "off":   # v13.142 (owner: "STOP can stop the speed run"): the run ends, you brake
		rush_state = "off"
		_rush_want = 0.0
	if warp_state != "off": drop_warp("Dropping out of warp.")
	engine_kill = false
	braking = true
	autopilot = null

## v11.47: the warp look (wide view, camera pulled back, booster glow) stays while you drift at warp speed with the
## engines killed - weapons, missiles and specials all work then (Freelancer cruise-kill).
func warp_look() -> bool:
	return warp_state == "on" or (engine_kill and warp_drift and speed_now > float(GS.ship()["speed"]) * Data.WARP_MULT * 0.5)

func toggle_engine_kill() -> bool:
	var was := engine_kill
	var r := _toggle_engine_kill()
	if engine_kill and not was: Sfx.play("engine_kill", -6.0)   # v13.522: engines powering down
	return r

func _toggle_engine_kill() -> bool:
	if GS.form == "mech" and not on_foot and not escape_pilot:   # v13.142 (owner): the mech kills its engine too: in the speed run you coast on at run speed
		if rush_state == "on":
			rush_state = "off"
			engine_kill = true
			return true
		engine_kill = not engine_kill
		return engine_kill
	if GS.form == "mech": return false
	if warp_state == "on":   # v1.9u (owner): KILL at warp = engines off, still drifting at warp speed; turn and shoot freely
		warp_state = "off"
		warp_t = 0.0
		_warp_bulge(-1.0)
		engine_kill = true
		warp_drift = true
		braking = false
		autopilot = null   # v11.64 (owner: "engine kill doesn't neutralize the warp"): GO TO let go too, or it kept steering and re-armed the warp
		return true
	if warp_state == "charging": return false
	engine_kill = not engine_kill
	warp_drift = false
	braking = false
	return engine_kill

## Warp spools for WARP_CHARGE seconds while you keep flying (no stop needed). Weapons lock from the first second;
## nearby enemies see the charge and close in to stop you. Tap WARP again during the spool to cancel.
func request_warp() -> String:
	if cloaked and warp_state == "off": return "cloaked"   # v8.3 (owner): no warp while cloaked
	if warp_state == "on":
		drop_warp("Warp disengaged.")
		return "off"
	if warp_state == "charging":
		warp_state = "off"
		warp_t = 0.0
		_warp_bulge(-1.0)
		return "cancelled"
	if surface_mode: return "atmosphere"
	if GS.form == "mech": return "mech"
	if transform_t > 0.0: return "busy"
	braking = false
	warp_state = "charging"
	warp_t = 0.0
	Sfx.play("warp_spool", -4.0)
	return "charging"

var warp_flash := 0.0   # seconds of "WARP" banner after engaging
var _bulge: MeshInstance3D
## Bright energy bulge behind the ship while the warp drive spools (k 0..1), hidden with k < 0.
func _warp_bulge(k: float) -> void:
	# v13.533: the shaped booster flame (_booster_flame) is the warp charge's look now; the old plain glow ball that
	# whited out the chase view is retired
	if not Data.WARP_OLD_BULGE:
		if is_instance_valid(_bulge): _bulge.visible = false
		return
	if k < 0.0:
		if is_instance_valid(_bulge): _bulge.visible = false
		return
	if not is_instance_valid(_bulge):
		_bulge = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 16
		sm.rings = 8
		_bulge.mesh = sm
		var m := _glow_mat(Color(0.55, 0.7, 1.0)).duplicate() as StandardMaterial3D
		_bulge.material_override = m
		_bulge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.add_child(_bulge)
	_bulge.visible = true
	var pulse := 1.0 + 0.12 * sin(time * (8.0 + 22.0 * k))
	_bulge.position = Vector3(0, 0, 4.5 + k * 2.0)
	_bulge.scale = Vector3(1.2 + 2.6 * k, 1.0 + 2.0 * k, 1.6 + 4.0 * k) * pulse
	(_bulge.material_override as StandardMaterial3D).albedo_color = Color(0.55 + 0.4 * k, 0.7 + 0.25 * k, 1.0, 0.25 + 0.5 * k)

func drop_warp(why := "") -> void:
	if warp_state == "off": return
	warp_state = "off"
	warp_t = 0.0
	if is_instance_valid(player): _warp_bulge(-1.0)
	vel = vel.normalized() * GS.ship()["speed"]
	if why != "": message.emit(why)

func warp_active() -> bool:
	return warp_state != "off"

func _booster_particles(dt: float, k: float) -> void:
	_booster_want = maxf(_booster_want, maxf(k, 0.15))
	_particle_acc += dt * (8.0 + 40.0 * k)
	var back := player.global_basis.z
	while _particle_acc >= 1.0:
		_particle_acc -= 1.0
		var side := player.global_basis.x * _rng.randf_range(-1.2, 1.2) + player.global_basis.y * _rng.randf_range(-0.6, 0.6)
		var at := player.global_position + back * 4.5 + side
		var col := Color(0.4, 0.8, 1.0).lerp(Color(1.0, 1.0, 1.0), k)
		_spark_v(at, back * (6.0 + 16.0 * k) + side * 2.0 + vel, col, 0.6 + 1.2 * k, 0.25 + 0.15 * k)

## v13.533 (owner: "when it's in warp speed I need a booster in the back ... a cone or a sphere ... right now it's
## nothing, just particles"): a real flame behind the ship while the warp spools and runs: a shaped plume (wide at the
## nozzle, bulging, drawn to a long point), a white-hot inner core, a glowing ball at the nozzle and a blue light.
## It sits at the back of the ship's own model and grows with the warp charge; it flickers and fades out when the warp ends.
func _booster_flame(dt: float) -> void:
	var k := _booster_want
	_booster_want = 0.0
	if player == null or not is_instance_valid(player): return
	if _booster_fx == null or not is_instance_valid(_booster_fx):
		if k <= 0.0: return
		_booster_fx = _make_booster()
		player.add_child(_booster_fx)
	var cur: float = _booster_fx.get_meta("k", 0.0)
	cur = move_toward(cur, k, dt * (3.0 if k > cur else 1.6))
	_booster_fx.set_meta("k", cur)
	_booster_fx.visible = cur > 0.01
	if not _booster_fx.visible: return
	# the back of the ship's model, in the player's space (found once per model)
	if _booster_fx.get_meta("for", 0) != (model.get_instance_id() if is_instance_valid(model) else 0):
		_booster_fx.set_meta("for", model.get_instance_id() if is_instance_valid(model) else 0)
		var bb := AABB(Vector3(-2, -1, -4), Vector3(4, 2, 8))
		var first := true
		if is_instance_valid(model):
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				if not (mi as MeshInstance3D).visible or str(mi.name).to_lower().contains("flame"): continue
				var b2: AABB = (player.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
				bb = b2 if first else bb.merge(b2)
				first = false
		var w: float = clampf(minf(bb.size.x, bb.size.y) * 0.22, 0.4, 4.0)
		_booster_fx.position = Vector3(bb.get_center().x, bb.get_center().y, bb.end.z - w * 0.15)
		_booster_fx.set_meta("w", w)
	var wd: float = _booster_fx.get_meta("w", 1.5)
	var t := Time.get_ticks_msec() * 0.001
	var fl := 1.0 + 0.12 * sin(t * 37.0) + 0.07 * sin(t * 83.0 + 1.3)
	var plume: Node3D = _booster_fx.get_node("plume_flame")
	var core: Node3D = _booster_fx.get_node("core_flame")
	var ball: Node3D = _booster_fx.get_node("ball_glow")
	plume.scale = Vector3(wd * (0.55 + 0.25 * cur), wd * (0.55 + 0.25 * cur), wd * (1.4 + 3.2 * cur) * fl)
	core.scale = Vector3(wd * 0.3, wd * 0.3, wd * (0.9 + 2.2 * cur) * fl)
	ball.scale = Vector3.ONE * wd * (0.32 + 0.12 * cur) * (0.95 + 0.1 * sin(t * 53.0))
	for n in [plume, core, ball]:
		var m: StandardMaterial3D = (n as MeshInstance3D).material_override
		var c: Color = m.get_meta("base")
		m.albedo_color = Color(c.r, c.g, c.b, c.a * clampf(cur * 1.4, 0.0, 1.0))
	var lt: OmniLight3D = _booster_fx.get_node("light_glow")
	lt.light_energy = 1.6 * cur * fl
	lt.omni_range = wd * 8.0

func _make_booster() -> Node3D:
	var root := Node3D.new()
	root.name = "booster_flame"
	root.add_child(_flame_mesh("plume_flame", Color(0.25, 0.55, 1.0, 0.32), [[0.0, 0.85], [0.08, 1.0], [0.25, 0.9], [0.5, 0.6], [0.75, 0.32], [1.0, 0.0]]))
	root.add_child(_flame_mesh("core_flame", Color(0.7, 0.88, 1.0, 0.55), [[0.0, 0.7], [0.15, 0.75], [0.45, 0.45], [0.8, 0.15], [1.0, 0.0]]))
	root.add_child(_flame_mesh("ball_glow", Color(0.45, 0.75, 1.0, 0.4), [[-0.5, 0.0], [-0.42, 0.55], [-0.2, 0.92], [0.0, 1.0], [0.2, 0.92], [0.42, 0.55], [0.5, 0.0]]))
	var lt := OmniLight3D.new()
	lt.name = "light_glow"
	lt.light_color = Color(0.45, 0.75, 1.0)
	lt.shadow_enabled = false
	root.add_child(lt)
	return root

## a flame-shaped body turned round the Z axis from a profile [z (0..1 back), radius]: additive, unlit, both sides
func _flame_mesh(nm: String, col: Color, prof: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 18
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for j in seg:
			var t0 := TAU * j / seg
			var t1 := TAU * (j + 1) / seg
			var p00 := Vector3(cos(t0) * a[1], sin(t0) * a[1], a[0])
			var p01 := Vector3(cos(t1) * a[1], sin(t1) * a[1], a[0])
			var p10 := Vector3(cos(t0) * b[1], sin(t0) * b[1], b[0])
			var p11 := Vector3(cos(t1) * b[1], sin(t1) * b[1], b[0])
			for q in [p00, p10, p11, p00, p11, p01]: st.add_vertex(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = col
	m.set_meta("base", col)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

var last_arrived: Node3D = null
var ap_after_lane: Node3D = null   # v12.62: where the autopilot carries on to when the lane it took ends
var _ap_plan := {}
var _ap_plan_t := 0.0
var ap_lane_legs := 0   # (tests) lanes the autopilot has taken
var arrived_spot := {}
var _gas_warned := {}   # v12.66: gas giants already warned about this visit
var autodock_target: Node3D = null   # v12.62: a course you set: the autopilot docks when it gets there   # v12.62: the surface spot the autopilot just reached (main docks if it's a dock)
var _ap_final: Node3D = null   # v13.238: the planet whose approach point you have reached (now the slow final run to its gate)
var _ap_goal := Vector3.INF     # where the autopilot is actually heading this frame (the warp eases off on it)
var ap_via := false   # v13.238: heading for a point on the way, not the destination
func _autopilot_input() -> Array:
	var goal: Vector3 = autopilot.global_position
	var kind: String = autopilot.get_meta("kind", "")
	if kind == "planet" or kind == "station" or autopilot.has_meta("dock") or kind == "platform": goal = dock_point(autopilot)
	var final_run := false
	ap_via = false
	if kind == "planet" and not surface_mode:   # v13.238 (owner: "it should find the best waypoint there, a dock there, not boost and crash into it")
		var gate0 := goal
		goal = _ap_planet_goal(autopilot, goal)
		final_run = _ap_final == autopilot
		ap_via = goal != gate0   # (on the way: the approach point or round the planet: not there yet)
	if kind == "landmark" and not autopilot.has_meta("dock"):      # stop a little way off a placeholder planet or station
		var off: Vector3 = (player.global_position - autopilot.global_position).normalized()
		goal = autopilot.global_position + off * (float(autopilot.get_meta("radius")) + Data.PH_GOTO_STANDOFF)
	if kind == "gate": goal = autopilot.global_position + autopilot.global_basis.z * 120.0
	# v12.62 (owner: "GO TO a planet: the autopilot goes through the trade lanes, the fastest route"): when the lanes
	# are quicker, fly to the ring first, ride the lane, and carry on from its end (planned again every second)
	if not surface_mode and lane.is_empty() and not autopilot.has_meta("lane_mouth") and Data.AUTOPILOT_LANES:
		_ap_plan_t -= get_process_delta_time()
		if _ap_plan_t <= 0.0:
			_ap_plan_t = 1.0
			_ap_plan = plan_to(goal)
		if str(_ap_plan.get("via", "")) == "lane" and not bool(_ap_plan.get("riding", false)):
			var en: Vector3 = _ap_plan["entry"]
			if player.global_position.distance_to(en) < Data.LANE_DOCK_RANGE * 0.8:
				drop_warp()
				var keep_ap := autopilot
				if lane_enter(goal):
					ap_after_lane = keep_ap
					ap_lane_legs += 1
					_ap_plan = {}
					return [Vector2.ZERO, Vector2.ZERO]
			else:
				goal = en
				kind = "waypoint"
	goal = _detour(goal)   # v11.91: round a (4x) station in the way, not through it
	_ap_goal = goal
	var to := goal - player.global_position
	var local := player.global_basis.inverse() * to.normalized()
	var steer := Vector2(clampf(local.x * 3.0, -1, 1), clampf(-local.y * 3.0, -1, 1))
	var dist := to.length()
	if autopilot.has_meta("lane_mouth") and player.global_position.distance_to(autopilot.global_position) < Data.LANE_DOCK_RANGE * 0.8:
		autopilot = null   # v11.97 (owner): picked a trade lane on the map: at its ring, the lane takes you
		drop_warp()
		if not lane_enter(): message.emit("Autopilot: at the trade lane.")
		return [Vector2.ZERO, Vector2.ZERO]
	if dist < 170.0 and ap_via: pass   # v13.238: a point on the way is not arriving (it docked at the station next door)
	elif dist < 170.0:
		last_arrived = autopilot   # v1.9k: main sees where the autopilot got to (a job's GO TO carries on through gates)
		arrived_spot = surf_goal.duplicate() if autopilot == _surf_goal_node else {}
		autopilot = null
		drop_warp()
		if cruise_assist: braking = true   # stop at the destination instead of cruising past it
		message.emit("Autopilot: arrived.")
		return [Vector2.ZERO, Vector2.ZERO]
	var aligned := local.z < -0.97
	# long legs: spool the warp drive while flying on, warp, drop out near the destination (and before any atmosphere)
	var near_air := _ap_planet_close(goal)   # v13.238: no warp on a run that passes close to a planet (it warped into one going round it)
	if warp_state == "off" and aligned and dist > 1500.0 and planet_hazard == 0 and not near_air: request_warp()
	if warp_state != "off" and near_air: drop_warp("Autopilot: dropping out of warp near the planet.")
	var drop_d := 650.0
	if kind == "planet": drop_d = maxf(650.0, float(autopilot.get_meta("radius")) * (Data.ATMO_OUTER - 1.0) + 450.0)   # v8.9: out of warp before the air
	if warp_state == "on" and (dist < drop_d or planet_hazard > 0): drop_warp("Autopilot: dropping out of warp.")
	var th := 1.0 if local.z < -0.3 else 0.2
	if final_run or ((kind == "planet" or kind == "station" or autopilot.has_meta("dock")) and dist < Data.AP_SLOW_DIST):   # v13.238: come in slowly, never boost into it
		th = minf(th, _ap_throttle_for(clampf(dist * 0.35, Data.AP_DOCK_SPEED, _ap_bs())))
	return [steer, Vector2(0, th)]

func _ap_planet_close(goal: Vector3) -> bool:   # the run from here to goal passes too close to the planet's air for warp
	if not is_instance_valid(planet) or surface_mode: return false
	var outer := float(planet.get_meta("radius", 1000.0)) * Data.ATMO_OUTER
	return _seg_min_dist(player.global_position, goal, planet.global_position) < outer * Data.AP_PLANET_CLEAR

static func _seg_min_dist(a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b - a
	var L2 := ab.length_squared()
	if L2 < 0.01: return a.distance_to(c)
	return (a + ab * clampf((c - a).dot(ab) / L2, 0.0, 1.0)).distance_to(c)

func _ap_bs() -> float:   # (the ship's speed, as flight uses it)
	var bs := float(GS.ship()["speed"])
	if loadout_live(): bs *= float(lo_totals()["speed"])
	return bs

## v13.238: the throttle (the stick's forward axis) that settles the cruise at speed v (the cruise model: centred = CRUISE,
## forward builds to full, back eases toward a stop).
func _ap_throttle_for(v: float) -> float:
	var f := v / maxf(1.0, _ap_bs())
	if f >= Data.CRUISE: return clampf((f - Data.CRUISE) / maxf(0.01, 1.0 - Data.CRUISE), 0.0, 1.0)
	return clampf(f / maxf(0.01, Data.CRUISE) - 1.0, -1.0, 0.0)

## v13.238 (owner): GO TO a planet: first to a point out over its docking gate, clear of the air (round the planet if
## it is in the way), then straight down to the gate, slowly, and dock.
func _ap_planet_goal(pn: Node3D, gate: Vector3) -> Vector3:
	var c := pn.global_position
	var r := float(pn.get_meta("radius", 1000.0))
	var out := (gate - c).normalized()
	var above := c + out * (r * Data.ATMO_OUTER + Data.AP_PLANET_APPROACH)
	var p := player.global_position
	if _ap_final == pn and p.distance_to(c) > r * Data.ATMO_OUTER + Data.AP_PLANET_APPROACH * 2.0: _ap_final = null   # (flown off since: approach again)
	if _ap_final == pn: return gate
	if p.distance_to(above) < Data.AP_PLANET_APPROACH * 0.5:
		_ap_final = pn
		drop_warp()
		return gate
	var outer := r * Data.ATMO_OUTER
	var high := c + out * outer * Data.AP_PLANET_ROUND   # (over the gate, high: the run down from here is straight)
	var u := p - c
	var D := u.length()
	if D < 1.0: return above
	u /= D
	if u.dot(out) > cos(deg_to_rad(12.0)) or p.distance_to(high) < 1500.0: return above   # over the gate: straight down to the approach point
	if _seg_min_dist(p, high, c) >= outer * Data.AP_PLANET_CLEAR: return high   # a clear run to over the gate
	var rw := maxf(D, outer * Data.AP_PLANET_ROUND)
	if D < outer * Data.AP_PLANET_CLEAR * 1.05: return c + u * rw   # (too close: straight out first)
	var axis := u.cross(out)   # round the planet toward the gate side, a step at a time, at a safe height
	if axis.length() < 0.01: axis = u.cross(Vector3.UP)
	if axis.length() < 0.01: axis = u.cross(Vector3.RIGHT)
	return c + u.rotated(axis.normalized(), deg_to_rad(Data.AP_PLANET_STEP)) * rw


## v11.91: the stations are big now (4x): when the straight run to `goal` passes through a station that is not where
## you're going, head for a point beside it first (on your side), then on to the goal.
func _detour(goal: Vector3) -> Vector3:
	var p := player.global_position
	var seg := goal - p
	var L := seg.length()
	if L < 1.0: return goal
	var dir := seg / L
	var obs: Array = []
	if is_instance_valid(station) and autopilot != station: obs.append([station.global_position, maxf(_station_reach(), float(station.get_meta("radius", 0.0)))])
	for x: Node3D in extras:
		if is_instance_valid(x) and x != autopilot and float(x.get_meta("radius", 0.0)) > 300.0: obs.append([x.global_position, float(x.get_meta("radius"))])
	for o in obs:
		var c: Vector3 = o[0]
		var r: float = float(o[1]) + Data.DETOUR_PAD
		var t := clampf((c - p).dot(dir), 0.0, L)
		var near := p + dir * t
		if near.distance_to(c) >= r or c.distance_to(goal) < r or p.distance_to(c) < r * 0.9: continue
		var side := near - c
		if side.length() < 1.0: side = dir.cross(Vector3.UP)
		return c + side.normalized() * r * 1.15
	return goal

func _in_fire_cone(tv) -> bool:   # (untyped: a target freed this frame is just "no", not a script error)
	if tv == null or not is_instance_valid(tv): return false
	var t: Node3D = tv
	var bt: bool = t.get_meta("kind", "") == "board_target" and float(board_mission.get("power", 100.0)) > 50.0   # v13.10 (owner: couldn't take the ship's shield down)
	if t.get_meta("kind", "") != "enemy" and not bt: return false
	var to := t.global_position - player.global_position
	var w: Dictionary = GS.weapon()
	if to.length() - (float(t.get_meta("radius", 0.0)) if bt else 0.0) > float(w["range"]): return false
	if bt: return (-player.global_basis.z).dot(to.normalized()) > cos(deg_to_rad(20.0))
	return (-player.global_basis.z).dot(to.normalized()) > cos(deg_to_rad(8.0))

## Where to aim so the guns hit the target: its position plus how far it moves (relative to you) while the bolt flies.
func lead_point(t: Node3D) -> Vector3:
	var tv: Vector3 = _enemy_entry(t).get("vel", Vector3.ZERO)
	var d := t.global_position.distance_to(player.global_position)
	return t.global_position + (tv - vel) * (d / float(GS.weapon()["speed"]))

## v8.3 (owner): CLOAK: you go see-through and hostiles lose you. You can fly, thrust, kill the engine and stop; no
## weapons, no warp. It burns power (CLOAK_DRAIN) and drops when the power runs out.
var cloaked := false
func set_cloak(on: bool) -> bool:
	if on and warp_state != "off":   # v13.315 (owner: "it should work when I'm a mech or a human"): only not in warp
		message.emit("Can't cloak in warp.")
		return false
	if on and GS.energy < 10.0:
		message.emit("Not enough power to cloak.")
		return false
	cloaked = on
	if on:
		fire_lock = false
		boosting = false   # v10.6 (owner): you can't even thrust; just fly normal and look around
		for m in enemy_missiles: m["lost"] = true   # their missiles lose you
		for e in enemies:
			if not e.get("invasion", false): e["aggro"] = false
	_cloak_look(on)
	message.emit(("CLOAKED. Fly only: weapons, thrust and warp are locked. Power and radar draining." if GS.form != "mech" else "CLOAKED. Move only: weapons are locked. Power draining.") if on else "Cloak off.")
	Sfx.play("cloak_on" if on else "cloak_off", -4.0)   # v13.522
	return true

## v10.6 (owner: "cloak doesn't have an effect"): electricity crackles round the ship first (CLOAK_ZAP s), then the
## ship turns to see-through glass (a rim of light, the stars through it). Dropping the cloak crackles again, then the
## real paint comes back. (The old per-mesh transparency does nothing in the phone renderer.)
const CLOAK_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform float zap = 0.0;
uniform float glass = 0.0;
uniform vec4 tint : source_color = vec4(0.55, 0.82, 1.0, 1.0);
void fragment() {
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n1 = sin(wp.x * 1.7 + TIME * 23.0) * sin(wp.y * 2.3 - TIME * 17.0) * sin(wp.z * 1.9 + TIME * 29.0);
	float n2 = sin(wp.x * 3.1 - TIME * 31.0) * sin(wp.z * 2.7 + TIME * 19.0);
	float flick = step(0.35, fract(sin(floor(TIME * 24.0) * 12.9898) * 43758.5453));   // the bolts jump about
	float arc = smoothstep(0.55, 0.9, abs(n1)) * flick + 0.8 * smoothstep(0.7, 0.95, abs(n2)) * (1.0 - flick);
	float crackle = arc * (0.12 * glass + zap * 2.2);
	vec3 bolt = vec3(0.7, 0.88, 1.0) * crackle * 2.5;
	vec3 halo = vec3(0.35, 0.65, 1.0) * zap * (0.35 + fr * 1.6);   // the whole hull glows electric blue while it crackles
	ALBEDO = mix(vec3(0.0), tint.rgb * (0.18 + fr * 1.5), glass) + bolt + halo;
	ALPHA = clamp(glass * (0.07 + fr * 0.6) + crackle + zap * (0.25 + fr * 0.6), 0.0, 1.0);
}
"""
var _cloak_glass: ShaderMaterial = null
var _cloak_zapm: ShaderMaterial = null
var cloak_zap := 0.0          # seconds of crackle left
var _cloak_glass_on := false  # the glass look is on the model right now
func _cloak_mats() -> void:
	if _cloak_glass != null: return
	var sh := Shader.new()
	sh.code = CLOAK_SHADER
	_cloak_glass = ShaderMaterial.new()
	_cloak_glass.shader = sh
	_cloak_glass.set_shader_parameter("glass", 1.0)
	_cloak_zapm = ShaderMaterial.new()
	_cloak_zapm.shader = sh
	_cloak_zapm.set_shader_parameter("glass", 0.0)

func _cloak_look(on: bool) -> void:
	if not is_instance_valid(model): return
	_cloak_mats()
	cloak_zap = Data.CLOAK_ZAP
	for gi in model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_overlay = _cloak_zapm   # the crackle first, over the real paint
	Sfx.play("fx_static", -4.0, 1.4)

## Each frame: the crackle fades; when it is done the glass goes on (cloaked) or the real paint comes back.
func _tick_cloak(dt: float) -> void:
	if cloak_zap <= 0.0:
		if _cloak_glass_on != cloaked and is_instance_valid(model): _cloak_swap(cloaked)
		return
	cloak_zap = maxf(0.0, cloak_zap - dt)
	var k := cloak_zap / Data.CLOAK_ZAP
	var z := k * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.05))
	_cloak_zapm.set_shader_parameter("zap", z)
	_cloak_glass.set_shader_parameter("zap", z * 0.6)
	if cloaked and not _cloak_glass_on and k < 0.5: _cloak_swap(true)   # half way through the crackle the ship goes clear
	if cloak_zap <= 0.0:
		for gi in model.find_children("*", "GeometryInstance3D", true, false) if is_instance_valid(model) else []:
			(gi as GeometryInstance3D).material_overlay = null
		if not cloaked and _cloak_glass_on: _cloak_swap(false)

func _cloak_swap(glass: bool) -> void:
	_cloak_glass_on = glass
	if not is_instance_valid(model): return
	for gi in model.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if glass:
			if not g.has_meta("pre_cloak"): g.set_meta("pre_cloak", g.material_override)
			g.material_override = _cloak_glass
		elif g.has_meta("pre_cloak"):
			g.material_override = g.get_meta("pre_cloak")
			g.remove_meta("pre_cloak")
	if not glass: Sfx.play("fx_static", -10.0, 0.8)

## v8.3 (owner): TARGET: the hostile closest to you and most in front of you, so you can lock on at once.
func target_front() -> Node3D:
	var l := front_targets()
	return l[0] if not l.is_empty() else null

## v13.143 (owner: "select all the ships ... the closest object in front of me; NEXT goes to the next one in front"):
## every ship (hostile or not: fleet ships, traffic, freighters, the boarding ship) and the places you can target,
## best first: near and straight ahead first, hostiles a little ahead of the rest, things behind you last.
## v13.144: the friendly fleet ship that granted you boarding, when you are at its hull (null = none)
func granted_dock_near() -> Node3D:
	if boarding or surface_mode or not is_instance_valid(player): return null
	for v in fleet_visitors:
		var n: Node3D = v["node"]
		if not is_instance_valid(n) or not bool(n.get_meta("dock_granted", false)): continue
		var hh: Vector3 = n.get_meta("hit_half", Vector3.ONE * 100.0)
		var lp: Vector3 = n.global_transform.affine_inverse() * player.global_position
		if Vector3(maxf(absf(lp.x) - hh.x, 0.0), maxf(absf(lp.y) - hh.y, 0.0), maxf(absf(lp.z) - hh.z, 0.0)).length() < Data.FLEET_DOCK_REACH: return n
	return null

func ship_nodes() -> Array:
	var out: Array = []
	for e in enemies: out.append(e["node"])
	for lst in [traffic, freighters, fleet_patrols]:
		for f in lst: out.append(f.get("node", null) if f is Dictionary else f)
	for v in fleet_visitors: out.append(v["node"])
	for g in fleet_guard: out.append(g)
	if is_instance_valid(escort_node): out.append(escort_node)
	for c in get_children():
		if c is Node3D and str(c.get_meta("kind", "")) == "board_target": out.append(c)
	if boarding and is_instance_valid(player):   # v13.169: the door computers near you, in sight, while their door is still shut to you
		for pst in keypad_posts:
			if not is_instance_valid(pst): continue
			var dd := _keypad_door(pst)
			if dd.is_empty() or bool(dd.get("code_ok", false)) or _fleet_has(int(dd.get("key", 0))): continue
			if (pst as Node3D).global_position.distance_to(player.global_position) < Data.KEYPAD_SEE and board_los(pst): out.append(pst)
	return out.filter(func(n): return n != null and is_instance_valid(n) and (n as Node3D).visible)

func front_targets() -> Array:
	var pp := player.global_position
	var fwd := -player.global_basis.z
	var cand: Array = ship_nodes()
	for n in targetables(): if n != null and is_instance_valid(n) and not cand.has(n): cand.append(n)
	var sc: Array = []
	if boarding:   # v13.169: inside, only the ones you can see (and the job's own markers)
		var hidden := {}
		for e in enemies: if not board_known(e): hidden[e["node"]] = true
		cand = cand.filter(func(n): return not hidden.has(n))
	for n in cand:
		var to: Vector3 = (n as Node3D).global_position - pp
		var d := maxf(0.0, to.length() - float((n as Node3D).get_meta("radius", 0.0)) * 0.5)
		var front := fwd.dot(to.normalized()) if to.length() > 0.01 else 1.0
		var on_screen := not cam.is_position_behind((n as Node3D).global_position)
		var score := (d + 50.0) * (2.0 - front) * (1.0 if on_screen and front > 0.3 else 6.0)
		if str((n as Node3D).get_meta("kind", "")) == "enemy": score *= 0.5
		sc.append([score, n])
	sc.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	return sc.map(func(x): return x[1])

func _fire_guns() -> void:
	if cloaked: return
	if GS.form == "mech": shot_recent = Data.LSHIELD_AFTER_SHOT   # v12.15: the laser shield swings to the left while he shoots
	var w: Dictionary = GS.weapon()
	gun_cd = 1.0 / float(w["rate"])
	var guns: int = GS.ship()["guns"]
	var fwd := -player.global_basis.z
	var aim_dir := fwd
	# light aim assist toward the lead point of a target inside a small cone
	if target and is_instance_valid(target) and target.get_meta("kind", "") in ["enemy", "board_target"]:
		var to := target.global_position - player.global_position
		if fwd.dot(to.normalized()) > cos(deg_to_rad(20.0 if target.get_meta("kind", "") == "board_target" else 10.0)):
			aim_dir = (lead_point(target) - player.global_position).normalized()
	if loadout_live() and not mech_fpv():   # v12.67: the loadout's weapons fire from their mounts
		_fire_loadout(aim_dir)
		return
	if mech_fpv() and fpv != null:   # v1.7z: in the mech's first-person view the rifle fires (all guns' worth, one bolt) at the crosshair
		var muzzle: Vector3 = cam.global_position - cam.global_basis.z * 4.0 if zoomed else fpv.global_transform * fpv_muzzle
		var at: Vector3 = cam.global_position - cam.global_basis.z * float(w["range"])
		if aim_dir != fwd: at = lead_point(target)
		_spawn_bolt(muzzle, (at - muzzle).normalized() * float(w["speed"]) + vel, float(w["damage"]) * guns * (GS.mech_arm() if GS.form == "mech" else 1.0), w["color"], "player", float(w["range"]) / float(w["speed"]))
		fpv_shot()
		if _laser_sfx_cd <= 0.0:
			Sfx.play("laser", -9.0)
			_laser_sfx_cd = 0.07
		return
	# v1.9e (owner): each mount fires its own gun at its own rate; a mount with a missile pod does not fire bolts.
	# v1.9u (owner): the core gun fires from the nose too, so a core + 2 wing guns = 3 shots forward.
	var items: Array = GS.mount_items()
	var slots: Array = []
	for k in GS.core_slots(): slots.append("core%d" % k)   # v1.9w: 1-3 front guns by ship level
	for g in items.size(): slots.append(g)
	var next_cd := 10.0
	var sounds := {}
	var mk := GS.mech_arm() if GS.form == "mech" else 1.0
	for g in slots:
		var ck: int = int(str(g).substr(4)) if g is String else 0
		var gid: String = GS.core_item(ck) if g is String else str(items[g])
		if not Data.WEAPONS.has(gid): continue
		if GS.gun_off.has(str(g)): continue   # v6.7: switched off on the weapons list
		var wg: Dictionary = Data.WEAPONS[gid]
		var ready_at: float = float(mount_next.get(g, 0.0))
		if time + 0.001 < ready_at:
			next_cd = minf(next_cd, ready_at - time)
			continue
		mount_next[g] = time + 1.0 / float(wg["rate"])
		next_cd = minf(next_cd, 1.0 / float(wg["rate"]))
		var from: Vector3
		var mz: Vector3 = pilot_rig.muzzle_world() if pilot_rig != null and is_instance_valid(pilot_rig.body) else Vector3.INF
		if mz != Vector3.INF:   # v13.162 (owner: "fix the firing to match"): on foot every shot leaves his own gun's muzzle
			from = mz
		elif g is String:   # the core: straight out of the nose (level 2+: two side by side; level 3: and one under the belly)
			var off := Vector3.ZERO
			if GS.core_slots().size() > 1 and ck in [-1, -5]: off = player.global_basis.x * _ship_half_width() * (0.3 if ck == -5 else -0.3)   # v8.6 (owner: see every gun): wider apart
			if ck == -6: off = -player.global_basis.y * 1.2
			from = player.global_position + fwd * maxf(5.0, _ship_length() * 0.5) - player.global_basis.y * 0.3 + off
			var cmn := _mount_node(ck)   # v8.8: fire from the model's own gun mount when it has one
			if cmn != null: from = cmn.global_position + fwd * maxf(3.0, _ship_length() * 0.3)
		else:
			var side := GS.mount_side(g)
			if side < 0.0 and GS.wing_l <= 0.0: continue   # left wing gone: its guns are gone
			if side > 0.0 and GS.wing_r <= 0.0: continue
			var tip: bool = GS.is_tip(g)   # v1.9e (owner): shoulder = close to the core on top; tip = the wing's end underneath
			var hw := _ship_half_width()
			var at: float = Data.MOUNT_TIP_AT if tip else (Data.MOUNT_MID_AT if g >= 4 else Data.MOUNT_SHOULDER_AT)
			from = player.global_position + player.global_basis.x * side * hw * at \
				+ player.global_basis.y * (-Data.MOUNT_DROP if tip else Data.MOUNT_DROP) + fwd * 5.0
			var wmn := _mount_node(g)
			if wmn != null: from = wmn.global_position + fwd * 5.0
		# v8.6 (owner: one shot showing for many guns): each gun's bolt angles in from its own muzzle to meet at the aim point
		# v10.6 (owner: "why aren't my wing weapons shooting, like Freelancer?"): they always fired, but met only 250 m
		# out, so every stream merged into one dot. Now they meet at the target (or far out), each gun its own streak.
		var meet_d: float = clampf(float(wg["range"]) * Data.GUN_MEET_K, Data.GUN_MEET_MIN, Data.GUN_MEET_MAX)
		if aim_dir != fwd and target and is_instance_valid(target): meet_d = clampf(player.global_position.distance_to(target.global_position), 60.0, float(wg["range"]))
		var meet: Vector3 = player.global_position + aim_dir * meet_d
		var bdir: Vector3 = (meet - from).normalized()
		_spawn_bolt(from, bdir * float(wg["speed"]) + vel, GS.gun_damage(gid) * mk, wg["color"], "player", float(wg["range"]) / float(wg["speed"]), float(wg.get("shield", -1.0)))
		_spark(from + fwd * 1.5, (wg["color"] as Color).lightened(0.4), Data.GUN_FLASH_SIZE, 0.11)   # each gun's own muzzle flash
		_gun_beam(from, bdir, wg["color"])
		sounds[str(wg.get("sound", "laser"))] = true
	gun_cd = clampf(next_cd, 0.02, 1.0)
	if _laser_sfx_cd <= 0.0 and not sounds.is_empty():
		var k := 0
		for snd in sounds:   # v1.9u: each blaster colour has its own sound
			Sfx.play(snd if Sfx.streams.get(snd) != null else "laser", -9.0 - 2.0 * k)
			k += 1
			if k >= Data.GUN_SOUNDS_AT_ONCE: break   # v13.534 (owner: "multiple weapons fire at the same time ... different sounds combine")
		_laser_sfx_cd = 0.07

## v10.6 (owner: "why aren't all my weapons shooting, like Freelancer?"): every gun did fire, but its bolt is gone into
## the distance in a frame, so all you saw was one dot at the crosshair. Now each shot also throws a short bright beam
## from its own muzzle that fades in a blink: you see every gun on the ship firing, its own line toward the target.
static var _beam_box: BoxMesh
static var _beam_mats := {}
func _gun_beam(from: Vector3, dir: Vector3, col: Color) -> void:
	if _beam_box == null:
		_beam_box = BoxMesh.new(); _beam_box.size = Vector3(1, 1, 1)
	var k := col.to_html()
	if not _beam_mats.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(col.lightened(0.45), 0.85)
		_beam_mats[k] = m
	var b := MeshInstance3D.new()
	b.mesh = _beam_box
	b.material_override = _beam_mats[k]
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	var L: float = Data.GUN_BEAM_LEN
	b.global_position = from + dir * L * 0.5
	face(b, dir)
	b.scale = Vector3(Data.GUN_BEAM_W, Data.GUN_BEAM_W, L)
	gun_beams += 1
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(0.05, 0.05, L), Data.GUN_BEAM_TIME)
	tw.tween_callback(b.queue_free)
var gun_beams := 0   # (checks) beams thrown so far

## v9.8 (owner: Harrier-style engines): the Cadet's side engines turn with the way you move: nozzles back when you
## fly forward, down when you climb, forward when you back up, up when you dive. Pitch only (never sideways), eased.
var _nac: Array = []
var _nac_model_id := 0
var nacelle_deg := 0.0
func _update_nacelles(dt: float) -> void:
	if not is_instance_valid(model) or GS.form == "mech": return
	if model.get_instance_id() != _nac_model_id:
		_nac_model_id = model.get_instance_id()
		_nac = ShipFactory.nacelles(model)
		nacelle_deg = 0.0
	if _nac.is_empty(): return
	var lv: Vector3 = player.global_basis.inverse() * vel
	var fwd := -lv.z
	var up := lv.y
	var want := 0.0
	if Vector2(fwd, up).length() > Data.NACELLE_MIN_SPEED and warp_state == "off":
		want = rad_to_deg(atan2(up, fwd))   # 0 forward, 90 up, 180 back, -90 down
	var d := wrapf(want - nacelle_deg, -180.0, 180.0)
	nacelle_deg = wrapf(nacelle_deg + clampf(d, -Data.NACELLE_TURN_DEG_S * dt, Data.NACELLE_TURN_DEG_S * dt), -180.0, 180.0)
	ShipFactory.set_nacelle_tilt(_nac, nacelle_deg)

## v1.9g: the player ship's length (m), for sizing the wing guns.
func _ship_length() -> float:
	if not is_instance_valid(model): return 10.0
	var bb: AABB = ShipFactory._aabb(model, Transform3D.IDENTITY)
	return maxf(bb.size.z * model.scale.z, 2.0)

## v1.9e: half the player ship's wingspan (m), for where the wing mounts sit.
var _hw_cache := {}
var _mount_nodes := {}
func _mount_node(g: int) -> Node3D:   # v8.8: cached lookup of the player model's named mount (null = use the rule)
	if not is_instance_valid(model): return null
	var key := "%d:%d" % [model.get_instance_id(), g]
	if _mount_nodes.has(key):
		var n = _mount_nodes[key]
		return n if is_instance_valid(n) else null
	var found := ShipFactory.mount_node(model, g)
	_mount_nodes[key] = found
	return found

func _ship_half_width() -> float:
	var key := str(GS.ship_id)
	if _hw_cache.has(key): return _hw_cache[key]
	var hw := 3.0
	if is_instance_valid(model):
		var bb: AABB = ShipFactory._aabb(model, Transform3D.IDENTITY)
		if bb.size.x > 0.5: hw = bb.size.x * 0.5 * model.scale.x
	_hw_cache[key] = hw
	return hw

func _spawn_bolt(from: Vector3, v: Vector3, dmg: float, col: Color, owner: String, life: float, sf := -1.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _bolt_mesh
	mi.material_override = ShipFactory.mat(col, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = from
	face(mi, v)
	var halo := MeshInstance3D.new()
	halo.mesh = _bolt_halo
	halo.material_override = _glow_mat(col)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(halo)
	var head := MeshInstance3D.new()   # glowing head: keeps bolts readable when they fly straight away from the camera
	head.mesh = _bolt_head_mesh()
	head.material_override = _head_mat(col)
	head.position = Vector3(0, 0, -Data.BOLT_LEN * 0.45)   # (at the streak's front)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(head)
	var lit := false
	if owner == "player" and (boarding or surface_mode) and _bolt_lights < Data.LAMP_BOLT_LIGHTS:   # v12.32 (owner): your lasers light the way down the hall
		var bl := OmniLight3D.new()
		bl.light_color = col.lightened(0.2)
		bl.light_energy = Data.LAMP_BOLT_ENERGY
		bl.omni_range = Data.LAMP_BOLT_RANGE
		bl.shadow_enabled = false
		mi.add_child(bl)
		_bolt_lights += 1
		lit = true
	bolts.append({"node": mi, "vel": v, "life": life, "dmg": dmg, "owner": owner, "sf": sf, "lit": lit})   # sf: v1.9u shield share (-1 = normal)

static var _head_q: QuadMesh
static var _head_mats := {}
func _bolt_head_mesh() -> QuadMesh:
	if _head_q == null:
		_head_q = QuadMesh.new()
		_head_q.size = Vector2(Data.BOLT_HEAD, Data.BOLT_HEAD)   # (v10.6: 5.5 -> bigger, every gun reads)
	return _head_q
func _head_mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if _head_mats.has(k): return _head_mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _spark_tex()
	m.albedo_color = col.lightened(0.35)
	_head_mats[k] = m
	return m

static var _glow_mats := {}
func _glow_mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if _glow_mats.has(k): return _glow_mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col, 0.33)
	_glow_mats[k] = m
	return m

## Locks held right now for a slot item ("light_missile" / "heavy_missile"): one per LOCK_STEP seconds on target,
## up to what the rack holds and the ammo left.
func lock_count(item := "light_missile") -> int:
	var ammo := GS.heavy_missiles if item == "heavy_missile" else GS.missiles
	var step: float = (Data.HEAVY_LOCK_STEP if item == "heavy_missile" else Data.LOCK_STEP) * (1.0 - GS.mod("lock"))   # v1.5x: the super missile locks slowly (v1.9w: Processor Unit)
	return mini(mini(GS.max_locks(item), int(lock_time / step)), ammo)

## v1.9r (owner): the locks are SHARED: they build on the target (one per LOCK_STEP, the heavy missile's slower, one per
## HEAVY_LOCK_STEP) up to the rack's full count, and are spread over every hostile in view: the target first, then
## the nearest others in the wide lock cone, one each in turn. [[node, locks], ...]
func lock_spread(item := "light_missile") -> Array:
	var n := lock_count(item)
	if n <= 0: return []
	var cands := lock_candidates()
	if cands.is_empty(): return []
	var counts := {}
	for i in n:
		var c: Node3D = cands[i % cands.size()]
		counts[c] = int(counts.get(c, 0)) + 1
	var out: Array = []
	for c in cands:
		if counts.has(c): out.append([c, counts[c]])
	return out

## The hostiles the locks go to: the target, then the nearest others in view inside the wide lock cone.
func lock_candidates() -> Array:
	var out: Array = []
	var t: Node3D = target if is_instance_valid(target) and target.get_meta("kind", "") == "enemy" else null
	if t == null: return out
	out.append(t)
	var others: Array = []
	for e in enemies:
		var nd: Node3D = e["node"]
		if nd == t or not is_instance_valid(nd) or nd.get_meta("kind", "enemy") != "enemy": continue
		if _cone(nd, Data.LOCK_SPREAD_DEG, Data.LOCK_RANGE): others.append(nd)
	others.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	out.append_array(others.slice(0, maxi(0, Data.LOCK_SPREAD_MAX - 1)))
	return out

## Fire `count` missiles: the first now, the rest VOLLEY_GAP apart, fanned out; each one at the hostile its lock is on.
func fire_volley(heavy: bool, count: int) -> int:
	count = clampi(count, 1, GS.heavy_missiles if heavy else GS.missiles)
	var scale := 1.0 if heavy else float(Data.MISSILE_RACKS.get(GS.rack, Data.MISSILE_RACKS["triple"])["damage"])
	if count <= 1 and not heavy: scale = 1.0   # a single shot without locks is a full-strength missile
	var aims: Array = []   # v1.9r: one hostile per shot, from the shared locks
	for pr in lock_spread("heavy_missile" if heavy else "light_missile"):
		for k in int(pr[1]): aims.append(pr[0])
	if not fire_missile(heavy, 0, count, scale, aims[0] if not aims.is_empty() else null): return 0
	var t = missiles_live[-1]["target"]
	for k in range(1, count):
		var tk = aims[k] if k < aims.size() and is_instance_valid(aims[k]) else t
		volley_queue.append({"t": Data.VOLLEY_GAP * k, "heavy": heavy, "k": k, "n": count, "scale": scale, "target": tk})
	lock_time = 0.0
	return count

func fire_missile(heavy := false, k := 0, n := 1, scale := 1.0, forced: Node3D = null, straight := false) -> bool:
	if (GS.nukes if _firing_nuke else (GS.heavy_missiles if heavy else GS.missiles)) <= 0: return false
	var t := target if (target and is_instance_valid(target) and (target.get_meta("kind", "") == "enemy" or (target == board_target()))) else null   # v13.11: and the boarding target
	if forced != null and is_instance_valid(forced): t = forced
	if t == null and not straight: t = _nearest_enemy(900.0)
	if straight: t = null   # v1.9u: no lock: straight ahead
	var ground_shot := t == null and (straight or (surface_mode and _over_blocks()) or not surface_mode)   # no target: fire straight (v1.5t: to dig; v1.8b owner: in space too, it blows up on its fuse or on what it meets)
	if t == null and not ground_shot:
		message.emit("No hostile target for missile lock.")
		return false
	if _firing_nuke: GS.nukes -= 1   # v11.25
	elif heavy: GS.heavy_missiles -= 1
	else: GS.missiles -= 1
	var te := _enemy_entry(t) if t != null else {}
	if te.has("pilot"): _chatter(te, "missile_incoming", true)
	# v1.4m: a launch is noticed. The target and its wing turn on you.
	for ae in enemies:
		if t == null: break
		if ae["node"] == t or (ae["node"] as Node3D).global_position.distance_to(t.global_position) < Data.MISSILE_ALERT: ae["aggro"] = true
	GS.changed.emit()
	var mi := _missile_node(heavy)
	add_child(mi)
	mi.global_position = player.global_position - player.global_basis.y * 1.5
	var bay := _mount_node(-3 if heavy else -2)   # v9.8: out of the ship's own missile bay when it has one
	if bay != null: mi.global_position = bay.global_position - player.global_basis.y * 0.4
	var fan := Vector3.ZERO   # a volley fans out left/right and a little up
	if n > 1:
		var a := (float(k) / float(n - 1) - 0.5) * 2.0
		fan = (player.global_basis.x * a + player.global_basis.y * (1.0 - absf(a)) * 0.5) * Data.VOLLEY_SPREAD
	missiles_live.append({"node": mi, "vel": -player.global_basis.z * (Data.MISSILE_SPEED if ground_shot else 90.0) + vel + fan, "target": t, "life": Data.MISSILE_LIFE, "heavy": heavy, "scale": scale, "shaken": ground_shot,
		"wp": _rng.randf() * TAU, "wf": _rng.randf_range(Data.WEAVE_HZ[0], Data.WEAVE_HZ[1]), "wo": _rng.randf() * TAU, "special": _special_left > 0, "nuke": _firing_nuke})
	if _special_left > 0: _special_left -= 1
	_trail_new(mi)
	if _firing_nuke:   # v11.85 (owner): its own sound, and the 4 streams of light swirling round it
		_nuke_swirl(mi)
		Sfx.play("nuke_launch", 0.0)
	elif heavy: Sfx.play("super_missile", -3.0 if k == 0 else -9.0)   # v13.522: the heavy one has its own roar
	else: Sfx.play("missile", -4.0 if k == 0 else -9.0)
	return true

func _missile_node(heavy: bool) -> Node3D:
	var mi: Node3D
	if ShipFactory.has_real_model("missile"):
		mi = ShipFactory.build("missile")
		var flare := MeshInstance3D.new()   # engine glow at the tail (+Z)
		var fm := SphereMesh.new()
		fm.radius = 0.35
		fm.height = 0.7
		flare.mesh = fm
		flare.position = Vector3(0, 0, 1.8)
		flare.material_override = ShipFactory.mat(Data.HEAVY_LOCK_COLOR if heavy else Color(1.0, 0.85, 0.55), true)   # v1.9r: the heavy missile glows purple, like its lock counter
		mi.add_child(flare)
	else:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, 0.6, 2.6)
		box.mesh = bm
		box.material_override = ShipFactory.mat(Color(1.0, 0.8, 0.4), true)
		mi = box
	if heavy: mi.scale = Vector3.ONE * 1.5
	_add_missile_flame(mi)
	return mi

## Exhaust flame out of the missile's tail (+Z): a hot inner cone and a wider outer cone that flicker.
func _add_missile_flame(mi: Node3D) -> void:
	for layer in [[0.45, 4.5, Color(1.0, 0.95, 0.7), 0.95], [0.9, 7.5, Color(1.0, 0.5, 0.15), 0.6]]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = layer[0]
		cm.height = layer[1]
		cm.radial_segments = 10
		cm.rings = 1
		cone.mesh = cm
		var m := _glow_mat(layer[2]).duplicate() as StandardMaterial3D
		m.albedo_color = Color(layer[2], layer[3])
		cone.material_override = m
		cone.rotation_degrees = Vector3(90, 0, 0)            # cone tip points back along +Z
		cone.position = Vector3(0, 0, 1.7 + layer[1] * 0.5)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.name = "Flame"
		mi.add_child(cone)

func _update_bolts(dt: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		var n: MeshInstance3D = b["node"]
		var from := n.global_position
		var to: Vector3 = from + b["vel"] * dt
		n.global_position = to
		b["life"] -= dt
		var hit := false
		var walled := false
		var wall_n := Vector3.ZERO
		if boarding:   # v12.46 (owner: "shooting shouldn't go through walls"): a shot stops on a wall or a shut door
			var wh := board_wall_hit(from, to)
			var wt: float = wh[0]
			wall_n = wh[1]
			var fl := Boarding.floor_at(to)
			if to.y < fl and from.y >= fl:   # v12.48: or the deck
				var ft := (from.y - fl) / maxf(0.001, from.y - to.y)
				if ft < wt:
					wt = ft
					wall_n = Vector3.UP
			if life != null:   # v12.48: a person, or a table / crate / console, in the way (cover, both ways)
				var hc: Array = life.seg_civ(from, to)
				var hp: Array = life.seg_prop(from, to)
				if float(hc[0]) < wt and float(hc[0]) <= float(hp[0]):
					life.hit_civ(hc[1])
					_spark(from.lerp(to, float(hc[0])), Color(1.0, 0.3, 0.2), 2.5, 0.25)
					hit = true
				elif float(hp[0]) < wt:
					life.damage_prop(hp[1], float(b["dmg"]), from.lerp(to, float(hp[0])), b["vel"])
					hit = true
				elif wt < 1.0:
					life.noise(from.lerp(to, wt), 90.0)
			if not hit and wt < 1.0:
				to = from.lerp(to, wt)
				walled = true
		if hit: pass
		elif b["owner"] == "player" or b["owner"] == "ally":   # v1.9n: allied ships' shots hit the enemy too
			for e in enemies:
				if _seg_hit(from, to, e["node"].global_position, float(e["def"].get("hit_r", 7.5))):
					_damage_enemy(e, b["dmg"], _seg_closest(from, to, e["node"].global_position) if not e["def"].get("capital", false) else Vector3.INF, float(b.get("sf", -1.0)))
					hit = true
					break
			if not hit:   # v11.63: the lane freighters (head / body / booster)
				for f in freighters:
					var fz := freighter_seg_zone(f, from, to)
					if fz != "":
						hit_freighter(f, float(b["dmg"]), fz)
						hit = true
						break
		elif b["owner"] != "fx":
			if _seg_hit(from, to, player.global_position, 5.0):
				if lshield_blocks(b["vel"]): _lshield_block_fx(_seg_closest(from, to, player.global_position))   # v12.15: the mech's laser shield
				else: _player_hit(b["dmg"], _seg_closest(from, to, player.global_position))
				hit = true
			elif laser_shield and GS.form == "mech" and _lshield != null and lshield_blocks(b["vel"]) and _seg_hit(from, to, _lshield.global_position, Data.LSHIELD_SIZE.x * 0.5):   # caught on the shield's face
				_lshield_block_fx(_seg_closest(from, to, _lshield.global_position))
				hit = true
			else:
				for a in allies:   # v1.9n: enemy fire hits your allies as well
					if is_instance_valid(a["node"]) and _seg_hit(from, to, a["node"].global_position, float(a["hit_r"])):
						_damage_ally(a, float(b["dmg"]))
						hit = true
						break
		if walled and not hit:
			hit = true
			_spark(to, Color(1, 0.8, 0.5), 2.5, 0.2)
			if life != null: life.mark(to, wall_n, "hole")
		if not hit and surface_mode:   # EXPERIMENT (v1.5t): shots dig the block ground
			var rb := _ray_blocks(from, to)
			if rb[0] != null:
				var bfg: BlockField = rb[0]
				var at: Vector3 = rb[1]
				if true:
					hit = true
					if b["owner"] == "player" and Data.GUNS_DIG:   # (v13.355 owner: "lag; only missiles, mines and nukes change the terrain": guns don't)
						var res := _blast_blocks(at, "gun", bfg)
						_spark(at, bfg.tone(str(res["mat"])) if str(res["mat"]) != "" else Color(1, 0.85, 0.6), 4.5 if int(res["broken"]) > 0 else 2.5, 0.25)
					else:
						_spark(at, Color(1, 0.8, 0.5), 2.0 if b["owner"] != "player" else 3.0)
		if not hit and in_belt_region(to):
			if not asteroids.is_empty():   # v1.7x: shots chip the block asteroids (yours break blocks)
				var ah := ray_asteroids(from, to)
				if not ah.is_empty():
					hit = true
					var ast = ah[0]
					if b["owner"] == "player": damage_asteroid(ast, float(b["dmg"]), ah[2], "gun")   # v1.8d: wear the piece down until it splits
					else: _spark(ah[2], Color(1, 0.8, 0.5), 2.0)
			else:
				for r in rocks:
					if _seg_hit(from, to, r[0], r[1]):
						_spark(to, Color(1, 0.8, 0.5), 3.0)
						hit = true
						break
		if hit or b["life"] <= 0.0:
			if bool(b.get("lit", false)): _bolt_lights -= 1
			n.queue_free()
			bolts.remove_at(i)

func in_belt_region(p: Vector3) -> bool:
	return p.distance_to(belt_center) < belt_radius + 60.0 or in_ring(p)

# ---------------------------------------------------------------- v1.8f the ringed planet
var ring := {}                    # {centre, normal, inner, outer, thick} when this system's planet has a ring
var ring_band: MeshInstance3D = null

## Inside the ring's band of rock (near its plane, between its edges)?
func in_ring(p: Vector3, pad := 60.0) -> bool:
	if ring.is_empty(): return false
	var rel: Vector3 = p - (ring["centre"] as Vector3)
	var up: float = rel.dot(ring["normal"])
	if absf(up) > float(ring["thick"]) + pad: return false
	var flat := (rel - (ring["normal"] as Vector3) * up).length()
	return flat > float(ring["inner"]) - pad and flat < float(ring["outer"]) + pad

func _build_ring() -> void:
	var spec: Dictionary = Data.RINGED_PLANETS.get(sys_id, {})
	if spec.is_empty() or not is_instance_valid(planet): return
	var r: float = float(sys["planet"]["radius"])
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(float(spec["tilt_deg"])))
	ring = {"centre": planet.global_position, "normal": (tilt * Vector3.UP).normalized(), "inner": r * float(spec["inner"]), "outer": r * float(spec["outer"]), "thick": float(spec["thick"])}
	# the band: a flat see-through disc with lighter and darker rings, seen from far away
	var seg := 96
	var bands := 7
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var base: Color = spec["band"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sys_id) + 77
	var radii: Array = []
	var alphas: Array = []
	for b in bands + 1:
		radii.append(lerpf(float(ring["inner"]), float(ring["outer"]), float(b) / bands))
		alphas.append(0.0 if b == 0 or b == bands else rng.randf_range(0.35, 0.7))
	for b in bands + 1:
		for k in seg + 1:
			var a := TAU * k / seg
			verts.append(Vector3(cos(a), 0, sin(a)) * float(radii[b]))
			cols.append(Color(base.r, base.g, base.b, alphas[b]).darkened(0.15 if b % 2 == 0 else 0.0))
	for b in bands:
		for k in seg:
			var i0 := b * (seg + 1) + k
			var i1 := i0 + seg + 1
			idx.append_array([i0, i1, i0 + 1, i0 + 1, i1, i1 + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	am.surface_set_material(0, m)
	ring_band = MeshInstance3D.new()
	ring_band.name = "RingBand"
	ring_band.mesh = am
	ring_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_band)
	ring_band.global_transform = Transform3D(tilt, planet.global_position)
	# the rocks in it: block asteroids, mined like any field's
	var holder := Node3D.new()
	holder.name = "RingAsteroids"
	add_child(holder)
	for i in int(spec["count"]):
		var a := rng.randf() * TAU
		var d := rng.randf_range(float(ring["inner"]) * 1.03, float(ring["outer"]) * 0.97)
		var p: Vector3 = planet.global_position + tilt * (Vector3(cos(a), 0, sin(a)) * d + Vector3(0, rng.randf_range(-1.0, 1.0) * float(ring["thick"]) * 0.6, 0))
		var size := rng.randi_range(int(spec["size"][0]), int(spec["size"][1]))
		var ast = BlockAsteroid.new()
		ast.name = "RingRock%d" % i
		ast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ast)
		ast.global_position = p
		ast.setup(hash(sys_id) * 17 + i, size, Data.ASTEROID_CELL, false, spec["treasure"])
		ast.set_meta("ring", true)
		ast.health = _piece_hp(ast)
		asteroids.append(ast)
		rocks.append([p, float(ast.radius)])
		ast.set_meta("rock", rocks[-1])

func _seg_closest(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := 0.0
	if l2 > 0.0: t = clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t

func _seg_hit(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var t := 0.0
	var l2 := ab.length_squared()
	if l2 > 0.0: t = clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_to(c) < r

## Speed across the line from a missile to its target: what shakes a missile off.
func side_speed(v: Vector3, line: Vector3) -> float:
	if line.length() < 0.01: return 0.0
	var l := line.normalized()
	return (v - l * v.dot(l)).length()

func _missile_trail(n: Node3D) -> void:
	for c in n.get_children():
		if c.name.begins_with("Flame"): c.scale = Vector3(1.0, 0.8 + _rng.randf() * 0.45, 1.0)
	# v1.4l: the long trail is the white ribbon (_update_trails); only a small glow stays at the nozzle
	_spark_v(n.global_position + n.global_basis.z * 2.2, n.global_basis.z * 6.0, Color(1.0, 0.8, 0.5), 2.4, 0.18)

## The swing a missile adds to its path (Robotech style). It dies away near the target so the missile still hits.
func weave(m: Dictionary, v: Vector3, dist: float, dt: float) -> Vector3:
	if not m.has("wp") or v.length() < 1.0: return Vector3.ZERO
	m["wp"] = float(m["wp"]) + dt * TAU * float(m["wf"])
	var k := clampf((dist - Data.WEAVE_FADE * 0.3) / Data.WEAVE_FADE, 0.0, 1.0)
	var fw := v.normalized()
	var sx := fw.cross(Vector3.UP)
	if sx.length() < 0.05: sx = Vector3.RIGHT
	sx = sx.normalized()
	var sy := sx.cross(fw)
	return (sx * sin(float(m["wp"])) + sy * cos(float(m["wp"]) * 0.73 + float(m["wo"]))) * Data.WEAVE_AMP * k

# ---------------------------------------------------------------- Job O: missile ribbon trails
var trails: Array = []            # {"mi", "im", "src", "pts": [[pos, time]...] newest first, "t"}
var _trail_mat: StandardMaterial3D

## Start a ribbon behind a missile: a flat strip that always faces the camera, white at the missile, widening and
## fading toward the end. It outlives the missile by TRAIL_LIFE.
func _trail_new(src: Node3D) -> void:
	if _trail_mat == null:
		_trail_mat = StandardMaterial3D.new()
		_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_trail_mat.vertex_color_use_as_albedo = true
		_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	mi.mesh = im
	mi.material_override = _trail_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	trails.append({"mi": mi, "im": im, "src": src, "pts": [], "t": 0.0})

func _update_trails(dt: float) -> void:
	var cp: Vector3 = cam.global_position if is_instance_valid(cam) else Vector3.ZERO
	for i in range(trails.size() - 1, -1, -1):
		var tr: Dictionary = trails[i]
		var pts: Array = tr["pts"]
		var src = tr["src"]
		var alive: bool = is_instance_valid(src) and not (src as Node).is_queued_for_deletion()
		if alive:
			tr["t"] = float(tr["t"]) - dt
			if tr["t"] <= 0.0:
				tr["t"] = Data.TRAIL_STEP
				pts.push_front([(src as Node3D).global_position, time])
		while not pts.is_empty() and time - float(pts[-1][1]) > Data.TRAIL_LIFE: pts.pop_back()
		var im: ImmediateMesh = tr["im"]
		im.clear_surfaces()
		if pts.is_empty() and not alive:
			(tr["mi"] as Node).queue_free()
			trails.remove_at(i)
			continue
		var line: Array = pts.duplicate()
		if alive: line.push_front([(src as Node3D).global_position, time])
		if line.size() < 2: continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in line.size():
			var p: Vector3 = line[k][0]
			var a: Vector3 = line[maxi(k - 1, 0)][0]
			var b: Vector3 = line[mini(k + 1, line.size() - 1)][0]
			var side := (a - b).cross(cp - p)
			side = side.normalized() if side.length() > 0.0001 else Vector3.UP
			var age := clampf((time - float(line[k][1])) / Data.TRAIL_LIFE, 0.0, 1.0)
			var w := lerpf(Data.TRAIL_WIDTH0, Data.TRAIL_WIDTH1, age)
			im.surface_set_color(Color(Data.TRAIL_COLOR, pow(1.0 - age, 1.6)))
			im.surface_add_vertex(p + side * w)
			im.surface_set_color(Color(Data.TRAIL_COLOR, pow(1.0 - age, 1.6)))
			im.surface_add_vertex(p - side * w)
		im.surface_end()

# ---------------------------------------------------------------- Job O: trade lanes (Freelancer style)
## In-system highways. A lane is a row of four-bracket rings between two places; each place on the row has two
## rings, one above the other: the upper row runs A -> B, the lower row B -> A. Dock at a ring and the ship is locked
## and carried ring to ring. The warp look is an energy tunnel that rides ON THE SHIP (plus a glow and a splash at
## each ring): there is no tube between the rings. Jump gates still do the hops between systems.
var lanes: Array = []            # {"a": name, "b": name, "up": [Vector3...], "down": [Vector3...], "dir": unit A->B}
var lane := {}                   # the ride in progress: {"i": lane index, "fwd": bool, "k": next ring, "speed", "t"}
var lane_stats := {"docks": 0, "passes": 0, "exits": 0}
var lane_tunnel: MeshInstance3D
var lane_rings: Array = []     # v11.7: the rings of light that rush past in a lane
var lane_ring_t := 0.0
var _lane_mm: MultiMeshInstance3D
var _lane_lights: Array = []

const LANE_TUNNEL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.35, 0.85, 1.0);
uniform float power = 0.0;
void fragment() {
	float streak = pow(fract(sin(floor(UV.x * 240.0) * 91.7) * 43758.5), 5.0);   // v1.4u: finer streaks for the wider tunnel
	float flow = fract(UV.y * 2.0 + TIME * (1.6 + streak * 2.4) + streak * 7.0);
	float band = smoothstep(0.0, 0.25, flow) * smoothstep(1.0, 0.55, flow);
	float ends = smoothstep(0.0, 0.32, UV.y) * smoothstep(1.0, 0.68, UV.y);   // v12.89: a long soft fade at both ends (no hard rim when you look back)
	ALBEDO = mix(tint, vec3(1.0), streak * 0.6);
	ALPHA = (0.03 + streak * band * 0.6) * ends * power;
}
"""

## One ring: four metal brackets round a circle with a light strip on each (unit radius; scaled per ring).
## v13.305 (owner's reference): a dark mechanical ring, green to go on the +Z side, red on the -Z side, a block on the left.
## v13.342 (owner: "the rings have a lot of different objects and don't look great: make it like a tool that makes a
## cylinder, and by drawing in the curvature you make it like a fountain, just the way you shape the line; then one
## better object to connect to it; fewer pieces, still nice"): the ring is now ONE turned shape: a profile line
## (lips, a waist, a groove and a crest) spun round the lane's axis, smooth all the way round. The block on the left is
## one turned pod (a nacelle) sitting on the crest. The glow is turned too: the inner waist half green (+Z), half red
## (-Z), and a lit ring on each face. Unit radius across local Z (the lane runs along -Z); the same 3 surfaces.
func _lane_ring_mesh(segs: int = Data.LANE_RING_SEGS, pod_segs: int = Data.LANE_POD_SEGS) -> ArrayMesh:
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green := SurfaceTool.new()
	green.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := SurfaceTool.new()
	red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := _smooth_profile(Data.LANE_RING_PROFILE, Data.LANE_RING_SMOOTH, true)
	_lathe(metal, ring, Vector2.ZERO, segs, true, Vector2(1.07, 0.0))
	_lathe(green, PackedVector2Array([Vector2(0.848, 0.0), Vector2(0.856, 0.13)]), Vector2.ZERO, segs, false, Vector2(1.2, 0.06))
	_lathe(red, PackedVector2Array([Vector2(0.856, -0.13), Vector2(0.848, 0.0)]), Vector2.ZERO, segs, false, Vector2(1.2, -0.06))
	_lathe(green, PackedVector2Array([Vector2(1.08, 0.318), Vector2(0.99, 0.312)]), Vector2.ZERO, segs, false, Vector2(1.03, 0.0))
	_lathe(red, PackedVector2Array([Vector2(0.99, -0.312), Vector2(1.08, -0.318)]), Vector2.ZERO, segs, false, Vector2(1.03, 0.0))
	var pod := _smooth_profile(Data.LANE_POD_PROFILE, Data.LANE_RING_SMOOTH, false)   # the nacelle on the left (-X)
	_lathe(metal, pod, Vector2(-Data.LANE_POD_AT, 0.0), pod_segs, false, Vector2(-1.0, 0.0))
	var mesh: ArrayMesh = metal.commit()
	green.commit(mesh)
	red.commit(mesh)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Data.LANE_RING_METAL
	mm.metallic = 0.75
	mm.roughness = 0.35
	mesh.surface_set_material(0, mm)
	for si in [1, 2]:
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.cull_mode = BaseMaterial3D.CULL_DISABLED
		lm.albedo_color = Data.LANE_GO if si == 1 else Data.LANE_STOP
		mesh.surface_set_material(si, lm)
	return mesh

## A profile line made smooth (Catmull-Rom, sub points between each pair); closed: it wraps round.
static func _smooth_profile(pts: Array, sub: int, closed: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	var last := n if closed else n - 1
	for i in last:
		var p0: Vector2 = pts[(i - 1 + n) % n] if closed or i > 0 else pts[0]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n] if closed or i + 2 < n else pts[n - 1]
		for k in sub:
			var t := float(k) / sub
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed: out.append(pts[n - 1])
	return out

## Spin a profile (x = distance from the axis, y = along Z) round an axis parallel to Z through c (in X, Y), segs
## pieces round. Smooth normals from the line, turned to face away from "inside" (a point of the profile's plane:
## the middle of a closed profile, or for an open one any point on its inner side).
static func _lathe(st: SurfaceTool, prof: PackedVector2Array, c: Vector2, segs: int, closed: bool, inside: Vector2) -> void:
	var n := prof.size()
	var nrm := PackedVector2Array()
	for i in n:
		var a := prof[(i - 1 + n) % n] if closed or i > 0 else prof[i]
		var b := prof[(i + 1) % n] if closed or i < n - 1 else prof[i]
		var t := (b - a).normalized()
		var nn := Vector2(t.y, -t.x)
		if nn.dot(prof[i] - inside) < 0.0: nn = -nn
		nrm.append(nn)
	var rows := n if closed else n - 1
	for j in segs:
		var a0 := TAU * j / segs
		var a1 := TAU * (j + 1) / segs
		for i in rows:
			var i2 := (i + 1) % n
			var v := [[prof[i], nrm[i], a0], [prof[i2], nrm[i2], a0], [prof[i2], nrm[i2], a1], [prof[i], nrm[i], a1]]
			var P := []
			var N := []
			for q in v:
				var pr: Vector2 = q[0]
				var nr: Vector2 = q[1]
				var ang: float = q[2]
				P.append(Vector3(c.x + cos(ang) * pr.x, c.y + sin(ang) * pr.x, pr.y))
				N.append(Vector3(cos(ang) * nr.x, sin(ang) * nr.x, nr.y).normalized())
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var A: Vector3 = P[tri[0]]
				var Bv: Vector3 = P[tri[1]]
				var C: Vector3 = P[tri[2]]
				var face := (Bv - A).cross(C - A)
				var avg: Vector3 = N[tri[0]] + N[tri[1]] + N[tri[2]]
				var order: Array = tri if face.dot(avg) < 0.0 else [tri[0], tri[2], tri[1]]   # (front faces wind clockwise)
				for k in order:
					st.set_normal(N[k])
					st.add_vertex(P[k])

## Is the straight run a -> b clear of the sun, the planet and the station (other than its own two ends)?
func _lane_clear(a: Vector3, b: Vector3, skip: Array) -> bool:
	var bodies: Array = [[sun_pos, sun_radius + 400.0]] if sun_pos != Vector3.INF else []
	for n: Node3D in [station, planet]:
		if not (n in skip): bodies.append([n.global_position, float(n.get_meta("radius", 80.0)) + 250.0])
	for d: Dictionary in sys.get("more_planets", []) + sys.get("more_stations", []): bodies.append([d["pos"], float(d["radius"]) + 200.0])
	for q in bodies:
		if _seg_hit(a, b, q[0], q[1]): return false
	return true

## v13.364 (owner: "the trade lanes should avoid asteroid fields and planets, any kind of collision with the sun or a
## planet; they can go through nebula clouds; this applies to every allied and rival system"): what a lane must keep out
## of, as ellipsoids [centre, across, up/down, node or null]: the star, every world and station, the asteroid field and
## every cloud carrying rocks (its rock clumps reach out to 0.6 of its radius).
func lane_obstacles() -> Array:
	var G: float = Data.LANE_DETOUR_GAP
	var out: Array = []
	if sun_pos != Vector3.INF: out.append([sun_pos, sun_radius * 1.25 + G, sun_radius * 1.25 + G, null])
	if is_instance_valid(station): out.append([station.global_position, maxf(120.0, _station_reach()) + Data.LANE_STATION_EXTRA + 400.0, maxf(120.0, _station_reach()) + 400.0, station])
	if is_instance_valid(planet): out.append([planet.global_position, lane_planet_end(float(planet.get_meta("radius", 0.0))), lane_planet_end(float(planet.get_meta("radius", 0.0))), planet])
	for d: Dictionary in sys.get("more_planets", []): out.append([d["pos"], lane_planet_end(float(d.get("radius", 300.0))), lane_planet_end(float(d.get("radius", 300.0))), null])
	for d: Dictionary in sys.get("more_stations", []): out.append([d["pos"], float(d.get("radius", 300.0)) + 600.0, float(d.get("radius", 300.0)) + 600.0, null])
	var belt: Dictionary = sys.get("asteroids", {})
	if not belt.is_empty() and float(belt.get("radius", 0.0)) > 1.0:
		out.append([belt["center"], float(belt["radius"]) + G, float(belt["radius"]) * Data.FIELD_THICK + G, null])
	for nb in nebulae_of(sys_id, sys):
		if bool(nb.get("backdrop", false)) or not (str(nb.get("weather", "")) == "rocks" or bool(nb.get("main", false))): continue
		var r: float = float(nb["radius"])
		var cr: float = minf(r * 0.12, Data.NEBULA_ROCK_CLUMP_R)
		out.append([nb["center"], r * 0.6 + cr + G, r * 0.6 * 0.35 + cr + G, null])
	return out

## Does the segment a-b pass inside ellipsoid o? Returns how far along (0..1) it comes closest, or -1 when clear.
static func _lane_hits(a: Vector3, b: Vector3, o: Array) -> float:
	var c: Vector3 = o[0]
	var k: float = float(o[1]) / maxf(float(o[2]), 1.0)   # squash up/down so the ellipsoid is a ball
	var a2 := Vector3(a.x - c.x, (a.y - c.y) * k, a.z - c.z)
	var b2 := Vector3(b.x - c.x, (b.y - c.y) * k, b.z - c.z)
	var ab := b2 - a2
	var t := 0.0
	if ab.length_squared() > 0.0: t = clampf(-a2.dot(ab) / ab.length_squared(), 0.0, 1.0)
	return t if (a2 + ab * t).length() < float(o[1]) else -1.0

## The way from a to b round every obstacle in the way (bends out to the side of each, level), as points a .. b.
static func lane_route(obs: Array, a: Vector3, b: Vector3, depth := 0) -> Array:
	var best := -1
	var bt := 2.0
	for i in obs.size():
		var o: Array = obs[i]
		var c: Vector3 = o[0]
		if c.distance_to(a) < float(o[1]) or c.distance_to(b) < float(o[1]): continue   # (the lane's own end: it starts out of it)
		var t := _lane_hits(a, b, o)
		if t >= 0.0 and t < bt:
			bt = t
			best = i
	if best < 0 or depth >= 4: return [a, b]
	var ob: Array = obs[best]
	var c2: Vector3 = ob[0]
	var q := a.lerp(b, bt)
	var side := Vector3(q.x - c2.x, 0.0, q.z - c2.z)
	if side.length() < 1.0: side = Vector3(-(b - a).z, 0.0, (b - a).x)
	var w := Vector3(c2.x, q.y, c2.z) + side.normalized() * float(ob[1]) * 1.12
	var left := lane_route(obs, a, w, depth + 1)
	var right := lane_route(obs, w, b, depth + 1)
	return left + right.slice(1)

## The lane pairs with a bend (a plain turning point, no lights) wherever a straight lane would hit something.
var _bends: Array = []
func _detour_pairs(pairs: Array) -> Array:
	for bn in _bends:
		if is_instance_valid(bn): bn.queue_free()
	_bends.clear()
	var obs := lane_obstacles()
	var out: Array = []
	for pr in pairs:
		var a: Node3D = pr[0]
		var b: Node3D = pr[1]
		var pts := lane_route(obs, a.global_position, b.global_position)
		if pts.size() <= 2:
			out.append(pr)
			continue
		var prev: Node3D = a
		for i in range(1, pts.size() - 1):
			var bn := Node3D.new()
			bn.name = "Bypass %d" % (_bends.size() + 1)
			bn.position = pts[i]
			bn.set_meta("kind", "junction")
			bn.set_meta("radius", 0.0)
			bn.set_meta("label", "Bypass %d" % (_bends.size() + 1))
			bn.set_meta("info", {"name": bn.name, "kind": "junction", "desc": "A bend in the trade lane, round an asteroid field, a world or the star."})
			add_child(bn)
			_bends.append(bn)
			out.append([prev, bn])
			prev = bn
		out.append([prev, b])
	return out

## v11.65 (owner: "trade lanes with choke points, A to B, then C from B like a T"): the system's lane plan as node pairs.
## Choke points are made here: an empty marker with a ring of lights, where one lane ends and two others start.
var junctions: Array = []
func _layout_pairs() -> Array:
	for jn in junctions:
		if is_instance_valid(jn): jn.queue_free()
	junctions.clear()
	var by := {}
	for key in sys.get("junctions", {}):
		var jn := Node3D.new()
		jn.name = str(key)
		jn.position = sys["junctions"][key]
		jn.set_meta("kind", "junction")
		jn.set_meta("radius", 0.0)
		jn.set_meta("info", {"name": str(key), "kind": "junction", "desc": "A trade-lane choke point: lanes meet here and split."})
		add_child(jn)
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 14.0
		sm.height = 28.0
		lamp.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.7, 0.2)
		lamp.material_override = mat
		jn.add_child(lamp)
		junctions.append(jn)
		by[str(key)] = jn
	var find := func(key: String) -> Node3D:
		if key == "hub": return station
		if key == "planet": return planet
		if by.has(key): return by[key]
		if key.begins_with("gate:"):
			for g: Node3D in gates:
				if str((g.get_meta("info", {}) as Dictionary).get("to", "")) == key.substr(5): return g
			return null
		for x: Node3D in extras:
			if str(x.name) == key: return x
		# (the extra stations are built a moment later: the lane ends at a marker where the station will be)
		for d: Dictionary in sys.get("more_stations", []) + sys.get("more_planets", []):
			if str(d["name"]) != key: continue
			var an := Node3D.new()
			an.name = "LaneEnd " + key
			an.set_meta("label", key)
			an.position = d["pos"]
			var rr: float = float(d.get("radius", Data.PH_STATION_RADIUS))
			if Data.is_st3d(str(d.get("model", ""))): rr = STATION_WIDTH * Data.st3d_scale(str(d["model"])) * Data.STATION3D_HIT
			an.set_meta("radius", rr)
			if d in sys.get("more_planets", []): an.set_meta("planet_end", true)
			add_child(an)
			junctions.append(an)
			by[key] = an
			return an
		return null
	var out: Array = []
	var orphans := {}   # v13.364: a place the plan names that isn't in the system any more -> the places its lanes led to
	for e in sys["lane_plan"]:
		var a: Node3D = find.call(str(e[0]))
		var b: Node3D = find.call(str(e[1]))
		if a != null and b != null: out.append([a, b])
		elif a != null or b != null:
			var gone := str(e[1]) if a != null else str(e[0])
			if not orphans.has(gone): orphans[gone] = []
			orphans[gone].append(a if a != null else b)
	# (its neighbours are joined to each other instead, nearest first, so no place is cut off the network)
	for gone in orphans:
		var nb: Array = orphans[gone]
		var left: Array = nb.slice(1)
		var cur: Node3D = nb[0]
		while not left.is_empty():
			left.sort_custom(func(x, y): return (x as Node3D).global_position.distance_to(cur.global_position) < (y as Node3D).global_position.distance_to(cur.global_position))
			var nx: Node3D = left.pop_front()
			if nx != cur and not out.any(func(pr): return (pr[0] == cur and pr[1] == nx) or (pr[0] == nx and pr[1] == cur)): out.append([cur, nx])
			cur = nx
	return out

## v11.99: the level sideways direction of a lane (to the right as you face along dir).
static func _lane_side(dir: Vector3) -> Vector3:
	var sd := dir.cross(Vector3.UP)
	if sd.length() < 0.1: sd = Vector3.RIGHT
	return sd.normalized()

## v11.99: the lane traffic lights, three MultiMeshes (green blinks, yellow and red glow steady).
const LANE_LIGHT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
uniform float blink = 0.0;
void fragment() {
	float on = blink > 0.0 ? step(0.5, fract(TIME * blink)) * 0.85 + 0.15 : 1.0;
	ALBEDO = col.rgb * on;
}
"""
func _lane_light_mm(sets: Array) -> void:
	var cols := [Color(0.25, 1.0, 0.4), Color(1.0, 0.8, 0.15), Color(1.0, 0.2, 0.15)]
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	for i in 3:
		var xs: Array = sets[i]
		if xs.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sm
		mm.instance_count = xs.size()
		for k in xs.size(): mm.set_instance_transform(k, xs[k])
		var mi := MultiMeshInstance3D.new()
		mi.name = ["LaneGreen", "LaneYellow", "LaneRed"][i]
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := Shader.new()
		sh.code = LANE_LIGHT_SHADER
		var mt := ShaderMaterial.new()
		mt.shader = sh
		mt.set_shader_parameter("col", cols[i])
		mt.set_shader_parameter("blink", 1.2 if i == 0 else 0.0)
		mi.material_override = mt
		add_child(mi)
		_lane_lights.append(mi)

## v10.10: would a pair of lane rings at c (stacked along up) sit inside rings already placed?
func _ring_crowded(c: Vector3, up: Vector3, placed: Array) -> bool:
	var need: float = Data.LANE_RING_RADIUS * 2.4
	for q: Vector3 in placed:
		if (c + up * Data.LANE_STACK * 0.5).distance_to(q) < need or (c - up * Data.LANE_STACK * 0.5).distance_to(q) < need: return true
	return false

## v10.10: how far the main station's hull reaches out from its middle (its model's box; 0 with no box).
func _station_reach() -> float:
	if not is_instance_valid(station) or not station.has_meta("box_aabb") or not is_instance_valid(station.get_meta("box_holder", null)): return 0.0
	var hd: Node3D = station.get_meta("box_holder")
	var bb: AABB = station.get_meta("box_aabb")
	var sc: Vector3 = hd.global_transform.basis.get_scale()
	var e: Vector3 = bb.size * 0.5 * sc
	return Vector2(e.x, e.z).length()

func _build_lanes() -> void:
	lanes.clear()
	lane = {}
	if surface_mode or SystemBuilder.is_enemy_space(sys) or sys.get("open", false): return   # v6.2 (owner): spaceways only in faction space
	# v11.10 (owner: "like waypoints"): a lane network, not every lane out of the station (SystemBuilder.lane_tree)
	var nodes: Array = [station, planet] + gates
	var pairs: Array = []
	if sys.has("lane_plan"): pairs = _layout_pairs()   # v11.65 (owner): the hand-made network with its choke points
	else:
		for e in SystemBuilder.lane_tree(nodes.map(func(n): return (n as Node3D).global_position)): pairs.append([nodes[e[0]], nodes[e[1]]])
	if Data.LANE_DETOURS: pairs = _detour_pairs(pairs)   # v13.364: round the fields, worlds and the star
	var xfs: Array = []
	_ring_pts = []
	var lights_g: Array = []
	var lights_y: Array = []
	var lights_r: Array = []
	var placed: Array = []   # v10.10: every ring drawn so far (lanes keep apart)
	for pr in pairs:
		var a: Node3D = pr[0]
		var b: Node3D = pr[1]
		var dir := (b.global_position - a.global_position).normalized()
		var ra: float = (float(a.get_meta("radius", 80.0)) if a != station else maxf(120.0, _station_reach()) + Data.LANE_STATION_EXTRA) + Data.LANE_STANDOFF   # v11.43 (owner: rings too close to the station): further out; v10.10: clear of the (twice as big) station
		var rb: float = (float(b.get_meta("radius", 0.0)) if b == planet else 60.0) + Data.LANE_STANDOFF
		if sys.has("lane_plan"):   # v11.65: either end can be anything (a choke point has no size)
			rb = (float(b.get_meta("radius", 0.0)) if b != station else maxf(120.0, _station_reach()) + Data.LANE_STATION_EXTRA) + Data.LANE_STANDOFF
		# v11.73 (owner: "the trade lane is too close to the planet"): a lane into a planet stops well out of its air
		if _is_planet_end(a): ra = lane_planet_end(float(a.get_meta("radius", 0.0)))
		if _is_planet_end(b): rb = lane_planet_end(float(b.get_meta("radius", 0.0)))
		var p0 := a.global_position + dir * ra
		var p1 := b.global_position - dir * rb
		# v10.10 (owner: "the close trade lanes ... pull together at the entrance, not good"): a lane whose mouth would sit
		# in another lane's rings starts further out, so the mouths round a station never tangle
		var side0 := _lane_side(dir)
		for tries in 30:
			if not _ring_crowded(p0, side0, placed): break
			p0 += dir * Data.LANE_RING_RADIUS * 1.5
		var length := p0.distance_to(p1)
		if length < Data.LANE_MIN_LEN or (p1 - p0).dot(dir) <= 0.0 or not _lane_clear(p0, p1, [a, b]): continue
		var n := clampi(int(ceil(length / Data.LANE_RING_GAP)) + 1, 2, Data.LANE_MAX_RINGS)
		var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		up = (up - dir * up.dot(dir)).normalized()
		# v11.99 (owner: "turn the lanes sideways"): the two rows run side by side, like a freeway: the row on your right
		# as you face B carries you to B, the left row back to A
		var side := _lane_side(dir)
		var ln := {"a": str(a.get_meta("label", a.name)), "b": str(b.get_meta("label", b.name)), "up": [], "down": [], "dir": dir, "side": side}
		var basis := Basis.looking_at(dir, up).scaled(Vector3.ONE * Data.LANE_RING_RADIUS)
		var basis_back := Basis.looking_at(-dir, up).scaled(Vector3.ONE * Data.LANE_RING_RADIUS)
		var mine: Array = []
		for k in n:
			var c := p0.lerp(p1, float(k) / float(n - 1))
			ln["up"].append(c + side * Data.LANE_STACK * 0.5)
			ln["down"].append(c - side * Data.LANE_STACK * 0.5)
			if k > 0 and k < n - 1 and _ring_crowded(c, side, placed): continue   # (no ring drawn through another lane's ring)
			xfs.append(Transform3D(basis, ln["up"][k]))
			xfs.append(Transform3D(basis_back, ln["down"][k]))   # v13.305: each row faces the way it runs (green toward you, on your right)
			_ring_pts.append([ln["up"][k], dir])
			_ring_pts.append([ln["down"][k], dir])
			mine.append(ln["up"][k]); mine.append(ln["down"][k])
			# v11.99 (owner): a traffic light on every ring, on its outer side: blinking green on top, yellow, red below
			for row in [[ln["up"][k], side], [ln["down"][k], -side]]:
				var o: Vector3 = (row[0] as Vector3) + (row[1] as Vector3) * (Data.LANE_RING_RADIUS + 16.0)
				lights_g.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 6.0), o + up * 15.0))
				lights_y.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 6.0), o))
				lights_r.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 6.0), o - up * 15.0))
		placed.append_array(mine)
		lanes.append(ln)
	if Data.LANE_RING_LIGHTS: _lane_light_mm([lights_g, lights_y, lights_r])   # (v13.305: the rings light green / red themselves)
	if xfs.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _lane_ring_mesh()
	mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	_lane_mm = MultiMeshInstance3D.new()
	_lane_mm.multimesh = mm
	_lane_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lane_mm)
	_lane_mm.visible = false   # v13.389: drawn through the near / far pair below (this one keeps the list)
	_lod_set(self, _lane_ring_mesh(Data.LANE_RING_FAR_SEGS, 4), mm.mesh, xfs, Data.LANE_RING_NEAR, "LaneRings")
	# the energy tunnel that rides on the ship (hidden until a lane is in use)
	lane_tunnel = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = Data.LANE_TUNNEL_RADIUS
	cyl.bottom_radius = Data.LANE_TUNNEL_RADIUS * 1.35   # the end behind the ship flares out (v12.89: more, and it fades away)
	cyl.height = Data.LANE_TUNNEL_LEN
	cyl.radial_segments = 48
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	lane_tunnel.mesh = cyl
	var sh := Shader.new()
	sh.code = LANE_TUNNEL_SHADER
	var tm := ShaderMaterial.new()
	tm.shader = sh
	tm.set_shader_parameter("tint", Data.LANE_TINT)
	lane_tunnel.material_override = tm
	lane_tunnel.rotation_degrees = Vector3(-90, 0, 0)      # the cylinder's length runs along the ship's nose line
	lane_tunnel.position = Vector3(0, 0, -Data.LANE_TUNNEL_LEN * (0.5 - Data.LANE_TUNNEL_BACK))   # pulled back: part of it trails behind the camera
	lane_tunnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lane_tunnel.visible = false
	player.add_child(lane_tunnel)
	# v11.7 (owner: "the trade lanes need little tunnels: rings of light you pass through"): rings of light rush past
	lane_rings = []
	for i in Data.LANE_LIGHT_RINGS:
		var rm := MeshInstance3D.new()
		rm.name = "LaneLightRing%d" % i
		var band := CylinderMesh.new()   # v11.10 (owner: "faded, stretched and transparent, not solid white"): a soft band of light
		band.top_radius = Data.LANE_TUNNEL_RADIUS * 0.96
		band.bottom_radius = Data.LANE_TUNNEL_RADIUS * 0.96
		band.height = Data.LANE_RING_STRETCH
		band.radial_segments = 48
		band.rings = 1
		band.cap_top = false
		band.cap_bottom = false
		rm.mesh = band
		var lsh := Shader.new()
		lsh.code = LANE_LIGHT_RING_SHADER
		var lm := ShaderMaterial.new()
		lm.shader = lsh
		lm.set_shader_parameter("tint", Data.LANE_TINT.lerp(Color.WHITE, 0.3))
		lm.set_shader_parameter("alpha", 0.0)
		lm.set_shader_parameter("glow", Data.LANE_RING_GLOW)
		rm.material_override = lm
		rm.rotation_degrees = Vector3(90, 0, 0)   # (a torus lies flat: stand it up across the lane)
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rm.visible = false
		player.add_child(rm)
		lane_rings.append(rm)

## The ring you could dock right now: nearest live ring inside LANE_DOCK_RANGE (one with a ring after it).
## Returns {} or {"i": lane, "fwd": bool, "k": ring index, "to": destination name, "pos": Vector3}.
func lane_candidate(toward := Vector3.INF) -> Dictionary:
	if surface_mode or not lane.is_empty() or not controls or warp_state != "off" or GS.form == "mech": return {}
	var best := {}
	var bd: float = Data.LANE_DOCK_RANGE
	if toward != Vector3.INF:   # v12.62: the autopilot's lane: of the rings in reach, the way that ends nearest where it's going
		var bt := INF
		for i in lanes.size():
			var ln0: Dictionary = lanes[i]
			var n0: int = ln0["up"].size()
			for k in n0:
				for fwd in [true, false]:
					if (fwd and k >= n0 - 1) or (not fwd and k <= 0): continue
					var row0: Array = ln0["up"] if fwd else ln0["down"]
					var pos0: Vector3 = row0[k]
					if player.global_position.distance_to(pos0) >= bd: continue
					var endp: Vector3 = row0[-1] if fwd else row0[0]
					var sc := endp.distance_to(toward)
					if sc < bt:
						bt = sc
						best = {"i": i, "fwd": fwd, "k": k, "to": ln0["b"] if fwd else ln0["a"], "pos": pos0}
		if not best.is_empty(): return best
	for i in lanes.size():
		var ln: Dictionary = lanes[i]
		var n: int = ln["up"].size()
		for k in n:
			for fwd in [true, false]:
				if (fwd and k >= n - 1) or (not fwd and k <= 0): continue   # the last ring of a row is the way off
				var pos: Vector3 = (ln["up"] if fwd else ln["down"])[k]
				var d := player.global_position.distance_to(pos)
				if d < bd:
					bd = d
					best = {"i": i, "fwd": fwd, "k": k, "to": ln["b"] if fwd else ln["a"], "pos": pos}
	return best

## Dock the ring in range: controls lock and the lane takes the ship.
func lane_enter(toward := Vector3.INF) -> bool:
	var c := lane_candidate(toward)
	if c.is_empty(): return false
	lane = {"i": c["i"], "fwd": c["fwd"], "k": c["k"], "speed": maxf(vel.length(), 20.0), "t": 0.0, "to": c["to"]}
	ap_after_lane = autopilot if toward != Vector3.INF else null   # v12.62: the autopilot flies on when the lane ends
	autopilot = null
	engine_kill = false
	braking = false
	holding = false
	lane_stats["docks"] += 1
	Sfx.play("warp_spool", -8.0, 1.4)
	message.emit("Trade lane to %s. Right stick: look around." % c["to"])
	return true

## Leave the lane where you are (the button again, or the ship was destroyed).
func lane_abort() -> void:
	if lane.is_empty(): return
	lane = {}
	ap_after_lane = null
	vel = -player.global_basis.z * Data.LANE_EXIT_SPEED
	if is_instance_valid(lane_tunnel): lane_tunnel.visible = false
	_lane_rings(0.0, -1.0)

func _lane_update(dt: float) -> void:
	var ln: Dictionary = lanes[lane["i"]]
	var row: Array = ln["up"] if lane["fwd"] else ln["down"]
	var step_k := 1 if lane["fwd"] else -1
	var last: int = row.size() - 1 if lane["fwd"] else 0
	lane["t"] = float(lane["t"]) + dt
	var sp: float = minf(Data.LANE_SPEED, float(lane["speed"]) + Data.LANE_SPEED / Data.LANE_RAMP * dt)
	var to_end := player.global_position.distance_to(row[last])
	if to_end < Data.LANE_SLOW_DIST: sp = minf(sp, maxf(Data.LANE_EXIT_SPEED, Data.LANE_SPEED * to_end / Data.LANE_SLOW_DIST))
	lane["speed"] = sp
	var left := sp * dt
	while left > 0.0 and not lane.is_empty():
		var target_pos: Vector3 = row[lane["k"]]
		var to := target_pos - player.global_position
		if to.length() > left:
			player.global_position += to.normalized() * left
			_face(to)
			vel = to.normalized() * sp
			left = 0.0
		else:
			left -= to.length()
			player.global_position = target_pos
			_lane_pass(target_pos, ln["dir"])
			if lane["k"] == last:
				lane_stats["exits"] += 1
				var out_dir: Vector3 = (ln["dir"] as Vector3) * (1.0 if lane["fwd"] else -1.0)
				_face(out_dir)
				vel = out_dir * Data.LANE_EXIT_SPEED
				message.emit("Lane exit: %s." % lane["to"])
				lane = {}
				if ap_after_lane != null and is_instance_valid(ap_after_lane):   # v12.62: on to where the autopilot was going
					autopilot = ap_after_lane
					_ap_plan_t = 0.0
				ap_after_lane = null
			else:
				lane["k"] = int(lane["k"]) + step_k
	speed_now = vel.length()
	boosting = false
	if is_instance_valid(lane_tunnel):
		lane_tunnel.visible = not lane.is_empty()
		(lane_tunnel.material_override as ShaderMaterial).set_shader_parameter("power", clampf(sp / Data.LANE_SPEED, 0.0, 1.0))
	_lane_rings(dt, clampf(sp / Data.LANE_SPEED, 0.0, 1.0) if not lane.is_empty() else -1.0)
	if is_instance_valid(model): model.rotation = model.rotation.lerp(Vector3.ZERO, minf(1.0, dt * 4.0))

const LANE_LIGHT_RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.5, 0.9, 1.0);
uniform float alpha = 0.0;
uniform float glow = 0.45;
void fragment() {
	float band = pow(sin(UV.y * 3.14159), 3.0);   // brightest in the middle of the band, fading to nothing at both ends
	float shimmer = 0.85 + 0.15 * sin(UV.x * 6.2832 * 6.0 + TIME * 3.0);
	ALBEDO = tint;
	ALPHA = clamp(band * shimmer * alpha * glow, 0.0, 1.0);
}
"""
## v11.7: the rings of light in a lane: they come from far ahead and rush past round you (power < 0 = off).
func _lane_rings(dt: float, power: float) -> void:
	var on := power >= 0.0
	lane_ring_t += dt * lerpf(Data.LANE_RING_PACE[0], Data.LANE_RING_PACE[1], maxf(power, 0.0))
	var n := lane_rings.size()
	var far: float = Data.LANE_TUNNEL_LEN * 0.95
	for i in n:
		var rm: MeshInstance3D = lane_rings[i]
		if not is_instance_valid(rm): continue
		rm.visible = on
		if not on: continue
		var f := fposmod(lane_ring_t / float(n) + float(i) / float(n), 1.0)
		var z := -far + f * (far + 120.0)   # far ahead -> past the camera
		rm.position = Vector3(0, 0, z)
		# fades in far ahead, out as it passes; and the whole set fades away as the ship slows at the lane's end
		var a := smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(0.7, 0.95, f)) * smoothstep(0.2, 0.7, power)
		(rm.material_override as ShaderMaterial).set_shader_parameter("alpha", a)
		rm.visible = a > 0.003

## Passing a ring: it lights up and throws a splash.
func _lane_pass(at: Vector3, dir: Vector3) -> void:
	lane_stats["passes"] += 1
	_ring_fx(at, Color(Data.LANE_TINT, 0.9), Data.LANE_RING_RADIUS * 0.9, Data.LANE_SPLASH, 1.5)
	_spark(at, Color(Data.LANE_TINT.lerp(Color.WHITE, 0.5), 0.8), Data.LANE_RING_RADIUS * 1.2, 0.22)
	for k in 8:
		var a := TAU * k / 8.0
		var side := (cam.global_basis.x * cos(a) + cam.global_basis.y * sin(a)) * Data.LANE_RING_RADIUS
		_spark_v(at + side, side.normalized() * 30.0 + dir * 40.0, Data.LANE_TINT, 4.0, 0.4)
	Sfx.play("whoosh", -7.0, 1.3)

# ---------------------------------------------------------------- Job O: explosions
var blast_pending: Array = []
var blasts := 0                  # how many big blasts have gone off (tests)
var last_blast := {}

func _ring_fx(at: Vector3, col: Color, size: float, life: float, grow: float) -> void:
	var mi := _hex_node(col, size)
	mi.mesh = _ring_mesh()
	add_child(mi)
	mi.global_position = at
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size * grow, life).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)

var _ring_m: ArrayMesh
func _ring_mesh() -> ArrayMesh:
	if _ring_m != null: return _ring_m
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 28:
		var a0 := TAU * i / 28.0
		var a1 := TAU * (i + 1) / 28.0
		var o0 := Vector3(cos(a0), sin(a0), 0)
		var o1 := Vector3(cos(a1), sin(a1), 0)
		for v in [o0, o1, o1 * 0.94, o0, o1 * 0.94, o0 * 0.94]: st.add_vertex(v)
	_ring_m = st.commit()
	return _ring_m

## A proper explosion: white flash, a fireball cloud, a shock ring, flying debris, then a few later pops around it.
## spec = [flash size, fireballs, debris bits, later pops, seconds between pops] (Data.BLAST_*).
func _blast(at: Vector3, spec: Array, kind := "") -> void:
	var size: float = spec[0]
	blasts += 1
	last_blast = {"at": at, "kind": kind, "size": size}
	var nk := kind == "nuke"   # v11.85 (owner): the nuke's light is light blue and purple, not fire
	_spark(at, Color(0.92, 0.97, 1.0) if nk else Color(1.0, 1.0, 0.95), size, 0.14)
	_spark(at, Color(0.5, 0.8, 1.0) if nk else Color(1.0, 0.72, 0.3), size * 0.75, 0.7)
	_spark(at, Color(0.6, 0.35, 1.0) if nk else Color(1.0, 0.38, 0.12), size * 0.5, 1.1)
	_ring_fx(at, Color(0.6, 0.8, 1.0, 0.6) if nk else Color(1.0, 0.85, 0.6, 0.6), size * 0.12, 0.5, 3.5)
	if nk:   # (the nuke's own blast shape brings its bursts)
		return
	_burst_fx(at, size)   # v11.66 (owner: "sparks, particles, amazing effects when ships explode")
	if boarding: smoke().ship_blast(at, size * Data.SMOKE_SHIP_K)   # v13.576: indoors, fire inside white and grey smoke that widens and thins out
	for i in int(spec[1]):
		var d := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)).normalized()
		_spark_v(at + d * size * 0.08, d * _rng.randf_range(4.0, 16.0) * size * 0.06, Color(1.0, _rng.randf_range(0.45, 0.85), 0.2), _rng.randf_range(0.2, 0.42) * size, _rng.randf_range(0.6, 1.3))
	for i in int(spec[2]):
		var d2 := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)).normalized()
		_spark_v(at, d2 * _rng.randf_range(14.0, 40.0), Color(0.5, 0.5, 0.54), _rng.randf_range(0.6, 1.4), _rng.randf_range(0.8, 1.5))
	for k in int(spec[3]):
		blast_pending.append({"t": float(spec[4]) * (k + 1), "at": at + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)) * size * 0.14, "size": size * _rng.randf_range(0.3, 0.55)})

func _update_blasts(dt: float) -> void:
	if not cap_films.is_empty(): _tick_capital_films(dt)   # v13.384
	for i in range(blast_pending.size() - 1, -1, -1):
		var q: Dictionary = blast_pending[i]
		q["t"] -= dt
		if q["t"] > 0.0: continue
		blast_pending.remove_at(i)
		var at: Vector3 = q["at"]
		if bool(q.get("full", false)):   # v13.236: a full fire blast (the fighters' own explosion), for the big finale
			_blast(at, [float(q["size"]), 6, 0, 0, 0.0], "film")
			continue
		_spark(at, Color(1.0, 0.95, 0.8) if not bool(q.get("fire", false)) else Color(1.0, 0.8, 0.4), float(q["size"]), 0.12)
		_spark(at, Color(1.0, 0.55, 0.2), float(q["size"]) * 0.7, 0.6)
		if bool(q.get("fire", false)): _spark(at, Color(1.0, 0.3, 0.08), float(q["size"]) * 0.5, 1.0)
		var dd := at.distance_to(player.global_position)
		if dd < 1200.0: Sfx.play("explosion", -8.0 - dd / 90.0, _rng.randf_range(1.1, 1.5))

## The player's ship blows up: both sides and the core go, then the wreck is gone.
func _die() -> void:
	GS.heat = 0.0   # v13.284: dead, you're off their list
	GS.heat_fac = ""
	GS.heat_follow = 0
	if driving:   # v13.283: the car you took goes up with you
		if is_instance_valid(car): car.queue_free()
		car = null
		driving = false
	var p := player.global_position
	for side in ["l", "r"]: _blast(Sections.side_point(player_vis, side, model) if is_instance_valid(model) else p, Data.BLAST_WING, "wing_" + side)
	_blast(p, Data.BLAST_DEATH, "death")
	Sfx.play("explosion_big", 0.0)   # v13.522
	hit_shake = 1.6
	player.visible = false
	lane_abort()
	fire_lock = false
	if Data.CARGO_LOST_ON_DEATH:   # v13.266 (owner): the hold goes down with the ship
		var lost := GS.lose_cargo()
		if lost > 0: message.emit("Your cargo hold went down with the ship (%d lost)." % lost)
	player_destroyed.emit()

## v11.97: is this a Level 3 fighter (a faction's fighter_l3)?
static var _l3_models := {}
static func is_l3(d: Dictionary) -> bool:
	if _l3_models.is_empty():
		for f in Data.FACTION_FLEET:
			var k := str(Data.FACTION_FLEET[f].get("fighter_l3", ""))
			if k != "" and Data.ENEMIES.has(k): _l3_models[str(Data.ENEMIES[k].get("model", k))] = true
		_l3_models["_"] = true
	return _l3_models.has(str(d.get("model", "")))

## v11.97 (owner): a Level 3 ship's super missile: the enemy missile, bigger, purple, and it hits much harder.
func enemy_fire_super(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	var mi := _missile_node(true)
	mi.scale *= 1.6
	add_child(mi)
	mi.global_position = n.global_position - n.global_basis.y * 1.5 - n.global_basis.z * 4.0
	enemy_missiles.append({"node": mi, "vel": -n.global_basis.z * 80.0 + (e["vel"] as Vector3), "life": Data.ENEMY_MISSILE_LIFE, "lost": false, "super": true,
		"wp": _rng.randf() * TAU, "wf": _rng.randf_range(Data.WEAVE_HZ[0], Data.WEAVE_HZ[1]), "wo": _rng.randf() * TAU})
	_trail_new(mi)
	enemy_supers += 1
	if n.global_position.distance_to(player.global_position) < 900.0: Sfx.play("super_missile", -2.0)   # v13.522
	message.emit("SUPER MISSILE incoming — boost sideways!")
var enemy_supers := 0   # (tests)

## v11.97 (owner): a Level 3 ship drops a mine behind it. Only you set it off (never its own side).
var enemy_mines: Array = []
func enemy_drop_mine(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	var mn := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.0
	sm.height = 6.0
	mn.mesh = sm
	mn.material_override = ShipFactory.mat(Color(1.0, 0.25, 0.2), true)
	add_child(mn)
	mn.global_position = n.global_position + n.global_basis.z * 8.0
	enemy_mines.append({"node": mn, "life": Data.ENEMY_MINE_LIFE})
	if n.global_position.distance_to(player.global_position) < 600.0: Sfx.play("mine_drop", -10.0)   # v13.522

func _update_enemy_mines(dt: float) -> void:
	for i in range(enemy_mines.size() - 1, -1, -1):
		var m: Dictionary = enemy_mines[i]
		var n: Node3D = m["node"]
		m["life"] = float(m["life"]) - dt
		var boom := false
		if is_instance_valid(n) and is_instance_valid(player) and controls and n.global_position.distance_to(player.global_position) < Data.ENEMY_MINE_R:
			_player_hit(Data.ENEMY_MINE_DAMAGE, n.global_position)
			_spark(n.global_position, Color(1, 0.4, 0.2), 12.0)
			Sfx.play("explosion", -6.0, 1.0)
			boom = true
		if is_instance_valid(n): (n as MeshInstance3D).transparency = 0.0 if fmod(m["life"], 1.0) > 0.5 else 0.5   # (blinks)
		if boom or m["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n): n.queue_free()
			enemy_mines.remove_at(i)

## An enemy launches a homing missile at the player.
func enemy_fire_missile(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	var sig_id: String = e.get("def", {}).get("signature", "")
	if Data.SIGNATURES.has(sig_id):
		_fire_signature(e, sig_id)
		return
	var mi := _missile_node(false)
	add_child(mi)
	mi.global_position = n.global_position - n.global_basis.y * 1.5 - n.global_basis.z * 4.0
	enemy_missiles.append({"node": mi, "vel": -n.global_basis.z * 80.0 + (e["vel"] as Vector3), "life": Data.ENEMY_MISSILE_LIFE, "lost": false,
		"wp": _rng.randf() * TAU, "wf": _rng.randf_range(Data.WEAVE_HZ[0], Data.WEAVE_HZ[1]), "wo": _rng.randf() * TAU})
	_trail_new(mi)
	if n.global_position.distance_to(player.global_position) < 700.0: Sfx.play("missile", -8.0, 0.8)
	message.emit("Missile incoming — boost sideways!")

# ---------------------------------------------------------------- Job N: signature attacks (Data.SIGNATURES)
## A flat hexagon ring (unit radius), shared by every hex spark, shard ring and lock-brand.
func _hex_ring() -> ArrayMesh:
	if _hex_mesh != null: return _hex_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a0 := TAU * i / 6.0
		var a1 := TAU * (i + 1) / 6.0
		var o0 := Vector3(cos(a0), sin(a0), 0)
		var o1 := Vector3(cos(a1), sin(a1), 0)
		for v in [o0, o1, o1 * 0.84, o0, o1 * 0.84, o0 * 0.84]: st.add_vertex(v)
	_hex_mesh = st.commit()
	return _hex_mesh

func _hex_node(col: Color, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _hex_ring()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = col
	mi.material_override = m
	mi.scale = Vector3.ONE * size
	return mi

## A hex outline that grows and fades (trail dots, the shard ring).
func _hex_fx(at: Vector3, col: Color, size: float, life: float, grow := 1.0) -> void:
	var mi := _hex_node(col, size)
	add_child(mi)
	mi.global_position = at
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size * grow, life)
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)

func _fire_signature(e: Dictionary, sig_id: String) -> void:
	var sig: Dictionary = Data.SIGNATURES[sig_id]
	var n: Node3D = e["node"]
	var count: int = sig["volley"]
	for k in count:
		var dart := Node3D.new()
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sig["dart_size"]
		body.mesh = bm
		body.material_override = ShipFactory.mat(sig["dart"])
		dart.add_child(body)
		var slit := MeshInstance3D.new()   # the crimson optic slit across the nose
		var sm := BoxMesh.new()
		sm.size = Vector3((sig["dart_size"] as Vector3).x * 1.08, (sig["dart_size"] as Vector3).y * 0.22, (sig["dart_size"] as Vector3).z * 0.3)
		slit.mesh = sm
		slit.position = Vector3(0, 0, -(sig["dart_size"] as Vector3).z * 0.3)
		slit.material_override = ShipFactory.mat(sig["slit"], true)
		dart.add_child(slit)
		add_child(dart)
		dart.global_position = n.global_position - n.global_basis.z * 5.0
		var a := (float(k) / float(maxi(1, count - 1)) - 0.5) * 2.0 if count > 1 else 0.0
		var fan: Vector3 = (n.global_basis.x * a + n.global_basis.y * (1.0 - absf(a)) * 0.5) * float(sig["fan"])
		enemy_missiles.append({"node": dart, "vel": -n.global_basis.z * 90.0 + (e["vel"] as Vector3) + fan, "life": float(sig["life"]), "lost": false,
			"sig": sig_id, "hex_t": 0.0, "kinked": false})
		sig_stats["darts"] += 1
	if n.global_position.distance_to(player.global_position) < 700.0: Sfx.play("missile", -6.0, 1.5)
	message.emit("%s has you locked — boost sideways!" % e["def"]["name"])

## Trail of a signature dart: a razor-red needle with dotted hex sparks; one kink when the lock hardens.
func _sig_trail(m: Dictionary, dt: float, dist: float) -> void:
	var sig: Dictionary = Data.SIGNATURES[m["sig"]]
	var n: Node3D = m["node"]
	var tail := n.global_position + n.global_basis.z * 1.6
	_spark_v(tail, n.global_basis.z * 4.0, sig["trail"], float(sig["trail_size"]), float(sig["trail_life"]))
	m["hex_t"] = float(m["hex_t"]) - dt
	if m["hex_t"] <= 0.0:
		m["hex_t"] = float(sig["hex_every"])
		_hex_fx(tail, sig["trail"], float(sig["hex_size"]), float(sig["hex_life"]), 1.6)
	if not m["kinked"] and not m["lost"] and dist < Data.DODGE_RANGE:
		m["kinked"] = true
		sig_stats["kinks"] += 1
		var side := (m["vel"] as Vector3).cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		m["vel"] = (m["vel"] as Vector3) + side * float(sig["kink"])
		_hex_fx(n.global_position, sig["trail"], float(sig["hex_size"]) * 2.2, float(sig["hex_life"]), 2.0)

## Impact: the punch now; the cyan-white bloom, red hex-shard ring and the lock-brand a moment later. No blood: grey debris.
func _sig_impact(at: Vector3, sig_id: String) -> void:
	var sig: Dictionary = Data.SIGNATURES[sig_id]
	sig_stats["impacts"] += 1
	at = player.global_position + (at - player.global_position).limit_length(float(sig["hull_reach"]))
	_spark(at, Color.WHITE, float(sig["punch_size"]), float(sig["punch_delay"]) + 0.05)
	Sfx.play("hull_hit", -4.0, 0.7)
	sig_pending.append({"t": float(sig["punch_delay"]), "sig": sig_id, "off": at - player.global_position})

func _update_signatures(dt: float) -> void:
	for i in range(sig_pending.size() - 1, -1, -1):
		var q: Dictionary = sig_pending[i]
		q["t"] -= dt
		if q["t"] > 0.0: continue
		sig_pending.remove_at(i)
		var sig: Dictionary = Data.SIGNATURES[q["sig"]]
		var at: Vector3 = player.global_position + (q["off"] as Vector3)
		sig_stats["blooms"] += 1
		_spark(at, sig["bloom"], float(sig["bloom_size"]), float(sig["bloom_life"]))
		_hex_fx(at, sig["ring"], float(sig["ring_size"]), float(sig["ring_life"]), float(sig["ring_grow"]))
		for k in int(sig["shards"]):
			var a := TAU * k / float(sig["shards"])
			var dir: Vector3 = cam.global_basis.x * cos(a) + cam.global_basis.y * sin(a)
			_spark_v(at + dir * 1.0, dir * float(sig["shard_speed"]), sig["ring"], 1.2, float(sig["ring_life"]))
		for k in int(sig["debris_count"]):
			_spark_v(at, Vector3(_rng.randfn(0, 9), _rng.randfn(0, 9), _rng.randfn(0, 9)), sig["debris"], 0.9, 0.9)
		Sfx.play("explosion", -7.0, 1.6)
		var brand := _hex_node(sig["ring"], float(sig["brand_size"]))   # rides on the hull where it hit
		player.add_child(brand)
		brand.global_position = at
		sig_brands.append({"node": brand, "life": float(sig["brand_life"]), "max": float(sig["brand_life"]), "sig": q["sig"]})
		sig_stats["brands"] += 1
	for i in range(sig_brands.size() - 1, -1, -1):
		var b: Dictionary = sig_brands[i]
		b["life"] -= dt
		var bn: MeshInstance3D = b["node"]
		if b["life"] <= 0.0 or not is_instance_valid(bn):
			if is_instance_valid(bn): bn.queue_free()
			sig_brands.remove_at(i)
			continue
		var sg: Dictionary = Data.SIGNATURES[b["sig"]]
		var k: float = float(b["life"]) / float(b["max"])
		var pulse := 0.5 + 0.5 * sin(time * TAU * float(sg["brand_pulse"]))
		bn.scale = Vector3.ONE * float(sg["brand_size"]) * (0.85 + 0.25 * pulse)
		(bn.material_override as StandardMaterial3D).albedo_color.a = k * (0.35 + 0.65 * pulse)

## Missiles homing on the player. Inside DODGE_RANGE a fast sideways move (a boost across its path, or an
## engine-kill slide after one) breaks the lock and the missile flies on straight.
func _update_enemy_missiles(dt: float) -> void:
	missile_warn = -1.0
	_update_signatures(dt)
	for i in range(enemy_missiles.size() - 1, -1, -1):
		var m: Dictionary = enemy_missiles[i]
		var n: Node3D = m["node"]
		var v: Vector3 = m["vel"]
		var rel := player.global_position - n.global_position
		var dist := rel.length()
		var done := false
		if not m["lost"] and controls:
			var sg: Dictionary = Data.SIGNATURES.get(m.get("sig", ""), {})
			v = v.lerp(rel.normalized() * float(sg.get("speed", Data.ENEMY_MISSILE_SPEED)), minf(1.0, dt * float(sg.get("turn", Data.ENEMY_MISSILE_TURN))))
			if dist < Data.DODGE_RANGE and side_speed(vel, rel) > Data.DODGE_SIDE_FRAC * float(GS.ship()["speed"]):
				m["lost"] = true
				missiles_evaded += 1
				message.emit("Missile evaded!")
			else:
				if missile_warn < 0.0 or dist < missile_warn: missile_warn = dist
				if dist < Data.ENEMY_MISSILE_HIT:
					if sg.is_empty():
						_player_hit(Data.ENEMY_SUPER_DAMAGE if m.get("super", false) else Data.ENEMY_MISSILE_DAMAGE, n.global_position)
						_spark(n.global_position, Color(1, 0.6, 0.2), 8.0)
						Sfx.play("explosion", -8.0, 1.3)
					else:
						_player_hit(float(sg["damage"]), n.global_position)
						_sig_impact(n.global_position, m["sig"])
					done = true
		m["vel"] = v
		var wv := Vector3.ZERO if m["lost"] else weave(m, v, dist, dt)
		n.global_position += (v + wv) * dt
		if v.length() > 0.1: face(n, v + wv)
		m["life"] -= dt
		if m.has("sig"):
			m["vel"] = v
			_sig_trail(m, dt, dist)
		else: _missile_trail(n)
		if not done:   # v1.5o DECOY: one of your mines in its path: it detonates on the mine (the mine goes too)
			for mn in mines_live:
				if is_instance_valid(mn["node"]) and (mn["node"] as Node3D).global_position.distance_to(n.global_position) < Data.DECOY_RADIUS:
					_explode((mn["node"] as Node3D).global_position)
					(mn["node"] as Node3D).queue_free()
					mines_live.erase(mn)
					decoyed += 1
					_popup(n.global_position, "DECOYED", Color(0.6, 0.9, 1.0))
					done = true
					break
		if not done and m["life"] <= 0.0 and Data.MISSILE_EXPIRE_BLAST: _expire_burst(n.global_position)
		if done or m["life"] <= 0.0:
			n.queue_free()
			enemy_missiles.remove_at(i)

func _update_missiles(dt: float) -> void:
	_update_enemy_missiles(dt)
	_update_enemy_mines(dt)
	for i in range(volley_queue.size() - 1, -1, -1):
		var q: Dictionary = volley_queue[i]
		q["t"] -= dt
		if q["t"] <= 0.0:
			volley_queue.remove_at(i)
			var qt = q["target"]
			if controls and is_instance_valid(qt): fire_missile(q["heavy"], q["k"], q["n"], q["scale"], qt)
	for i in range(missiles_live.size() - 1, -1, -1):
		var m: Dictionary = missiles_live[i]
		var n: Node3D = m["node"]
		var tv = m["target"]
		var t: Node3D = tv if is_instance_valid(tv) else null
		if t != null and t.get_meta("kind", "") != "enemy" and t != board_target(): t = null   # (a wreck is no target; v13.11: the boarding ship is)
		if t == null and not m.get("shaken", false):
			# v1.4m: its target is gone: the missile goes after the nearest hostile it can reach
			var nb: Node3D = null
			var nd: float = Data.MISSILE_RETARGET
			for oe in enemies:
				var od: float = (oe["node"] as Node3D).global_position.distance_to((m["node"] as Node3D).global_position)
				if od < nd:
					nd = od
					nb = oe["node"]
			if nb != null:
				t = nb
				m["target"] = nb
				retargets += 1
		var v: Vector3 = m["vel"]
		if is_instance_valid(t):
			var rel := t.global_position - n.global_position
			v = v.lerp(rel.normalized() * Data.MISSILE_SPEED, minf(1.0, dt * Data.MISSILE_TURN * (Data.SPECIAL_SWARM_TURN if m.get("special", false) else 1.0)))
			var te := _enemy_entry(t)
			if not te.is_empty():
				# the enemy may try a side-boost as the missile closes in; moving sideways fast enough shakes it off
				if rel.length() < Data.DODGE_RANGE and not m.get("rolled", false):
					m["rolled"] = true
					if float(te.get("dodge_t", 0.0)) <= 0.0 and _rng.randf() < enemy_dodge_chance * (Data.SPECIAL_SWARM_DODGE if m.get("special", false) else 1.0):
						var sd := v.cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
						te["dodge_t"] = Data.ENEMY_DODGE_TIME
						te["dodge_dir"] = sd if sd.length() > 0.5 else Vector3.RIGHT
				# v1.7u (owner): no shaking it off; a swerve can still make it overshoot, and the fuse decides
		m["vel"] = v
		var wv2 := weave(m, v, n.global_position.distance_to(t.global_position), dt) if is_instance_valid(t) else Vector3.ZERO
		n.global_position += (v + wv2) * dt
		if v.length() > 0.1: face(n, v + wv2)
		m["life"] -= dt
		_missile_trail(n)
		var done: bool = m["life"] <= 0.0
		var rbm := _ray_blocks(n.global_position - (v + wv2) * dt, n.global_position) if surface_mode else [null, Vector3.INF]
		var bfm: BlockField = rbm[0]
		var dig: Vector3 = rbm[1]
		if not is_instance_valid(t):   # v1.8b: a free-fired missile goes off on any enemy it passes close to
			for oe in enemies:
				if (oe["node"] as Node3D).global_position.distance_to(n.global_position) < (Data.HEAVY_MISSILE_HIT_RADIUS if m.get("heavy", false) else Data.MISSILE_HIT_RADIUS):
					t = oe["node"]
					break
		var ahm: Array = ray_asteroids(n.global_position - (v + wv2) * dt, n.global_position) if not surface_mode and dig == Vector3.INF else []
		var twa: Vector3 = tower_break.ray(n.global_position - (v + wv2) * dt, n.global_position) if surface_mode and is_instance_valid(tower_break) else Vector3.INF
		if not ahm.is_empty():   # v1.7x: a missile that meets an asteroid blows a hole in it
			blast_asteroid(ahm[0], ahm[2], "heavy" if m.get("heavy", false) else "missile")
			missile_blast(ahm[2], m, null)
			_spark(ahm[2], Color(1, 0.6, 0.2), 10.0)
			done = true
		elif twa != Vector3.INF and (dig == Vector3.INF or twa.distance_to(n.global_position - (v + wv2) * dt) < dig.distance_to(n.global_position - (v + wv2) * dt)):   # v13.471: a missile meets a city tower
			tower_break.hit(twa, "heavy" if m.get("heavy", false) else "missile")
			_blast(twa, Data.BLAST_ENEMY if m.get("heavy", false) else Data.BLAST_WING, "ground")
			done = true
		elif dig != Vector3.INF:   # EXPERIMENT (v1.5t): a missile that meets the block ground blows a crater
			_blast_blocks(dig, "heavy" if m.get("heavy", false) else "missile", bfm)
			_blast(dig, Data.BLAST_ENEMY if m.get("heavy", false) else Data.BLAST_WING, "ground")
			done = true
		elif boarding and _missile_wall(m, n.global_position - (v + wv2) * dt, n.global_position):   # v12.48: a missile meets a wall / prop: blows a hole
			done = true
		elif board_target() != null and board_hull_dist(n.global_position) < (Data.HEAVY_MISSILE_HIT_RADIUS if m.get("heavy", false) else Data.MISSILE_HIT_RADIUS):   # v13.11: it meets the boarding ship's hull
			if m.get("nuke", false): _blast(n.global_position, Data.BLAST_NUKE, "nuke")
			elif m.get("heavy", false): _blast(n.global_position, Data.BLAST_HEAVY_MISSILE, "heavy_missile")
			else: _blast(n.global_position, Data.BLAST_WING, "board_hit")
			missile_blast(n.global_position, m, null)
			done = true
		elif is_instance_valid(t) and not _enemy_entry(t).is_empty() and n.global_position.distance_to(t.global_position) < (Data.HEAVY_MISSILE_HIT_RADIUS if m.get("heavy", false) else Data.MISSILE_HIT_RADIUS) + _hull_r(_enemy_entry(t)) * 0.8:
			var e := _enemy_entry(t)
			if not e.is_empty():
				if m.get("nuke", false) and e["def"].has("carrier"):   # v11.33 (owner: "35 nukes to blow up one of those battleships")
					_damage_enemy(e, fleet_nuke_damage(e))
				else: _damage_enemy(e, missile_damage(e, m.get("heavy", false), float(m.get("scale", 1.0))) * (Data.NUKE_MULT if m.get("nuke", false) else 1.0))
			if m.get("nuke", false): _blast(n.global_position, Data.BLAST_NUKE, "nuke")   # v11.25: the nuke's blast (the second one follows)
			elif m.get("heavy", false): _blast(n.global_position, Data.BLAST_HEAVY_MISSILE, "heavy_missile")   # v1.5w: the super missile's big explosion
			else: _spark(n.global_position, Color(1, 0.6, 0.2), 8.0)
			missile_blast(n.global_position, m, t)
			done = true
		elif done and Data.MISSILE_EXPIRE_BLAST:   # v1.5o: out of life: it self-destructs in a round burst (the missile-trail sky)
			_expire_burst(n.global_position)
			missile_blast(n.global_position, m, null)   # v1.7u: the fuse ran out: it blows where it is
			missiles_expired += 1
		if done:
			n.queue_free()
			missiles_live.remove_at(i)

## Heavy: hits hard (at least HEAVY_MISSILE_HULL_FRAC of the hull). Light: MISSILE_DAMAGE or 30 % of the hull,
## times the rack's damage share (a swarm missile is lighter).
func missile_damage(e: Dictionary, heavy: bool, scale := 1.0) -> float:
	if (e.get("def", {}) as Dictionary).get("capital", false): return Data.CAPITAL_MISSILE_DAMAGE * (Data.HEAVY_MISSILE_MULT if heavy else scale)   # v1.9n: set damage on a capital ship
	var full := maxf(Data.MISSILE_DAMAGE, float(e["max"]) * Data.LIGHT_MISSILE_HULL_FRAC)
	if heavy: return maxf(maxf(Data.HEAVY_MISSILE_DAMAGE, float(e["max"]) * Data.HEAVY_MISSILE_HULL_FRAC), full * Data.HEAVY_MISSILE_MULT)   # v1.5x: = 3.5 regular missiles
	return full * scale

func _enemy_entry(n: Node3D) -> Dictionary:
	for e in enemies:
		if e["node"] == n: return e
	return {}

## Shields soak damage first. What gets through hits the section under the hit point: a wing/arm if the shot
## landed on that side (and it is still there), otherwise the core. Missiles and mines (no hit point) hit the core.
func _damage_enemy(e: Dictionary, dmg: float, hit := Vector3.INF, sf := -1.0) -> void:
	if e.get("mothership", false) and (e.get("locked", false) or e.get("outside_proof", false)):   # v12.58: only from the inside
		if _rng.randf() < 0.05: message.emit("The mothership's shield holds: %s" % ("destroy its battleships first." if e.get("locked", false) else "board it and destroy it from the inside."))
		return
	if e.get("locked", false):   # v11.45: the reactor core can't be hurt yet (grab the bounty first)
		if _rng.randf() < 0.1: message.emit("The reactor's shield is up until their BOSS MECH is down.")
		return
	if e["node"].get_meta("kind", "enemy") == "enemy": GS.super_charge = minf(1.0, GS.super_charge + dmg / Data.SUPER_FROM_DEALT)   # v7.5
	e["aggro"] = true
	e["provoked"] = true
	if e.get("patrol", false) and not _patrol_called: _patrol_backup(e)   # v12.54
	if boarding and stealth != "" and (e.get("soldier", false) or e.has("standee_mech")) and stealth != "alert":   # v13.144: a friendly ship's guard is hit
		if _stealth_hit(e): pass   # (a sneak attack from behind: nobody knows)
		else: e["alerted"] = true
	elif boarding and not e.get("alerted", false):   # (shot: he knows now)
		if str(board.get("phase", "")) == "calm": station_alarm(e)   # v13.165: you hit their security: the same deck flips to the alarm
		if str(board.get("phase", "")) == "sneak": _arrest(e)
		e["alerted"] = true
	e["sh_cd"] = Data.BOARD_SHIELD_DELAY if e.get("boardable", false) else 4.0   # v11.66 (owner): a battleship's shield takes a while to come back
	var at: Vector3 = e["node"].global_position if hit == Vector3.INF else hit
	var had_shield := float(e["sh"]) > 0.0
	var to_shield := minf(dmg, float(e["sh"]))
	var to_hull := dmg - to_shield
	if sf >= 0.0:   # v1.9u: a Nexus blaster: its shield share hits the shield (lost once it is down), the rest goes straight to the hull
		to_shield = minf(dmg * sf, float(e["sh"]))
		to_hull = dmg * (1.0 - sf)
	e["sh"] = float(e["sh"]) - to_shield
	if e.has("pilot"): _generic_hit(e, had_shield, to_hull)
	if to_shield > 0.0:
		_spark(at, Color(0.4, 0.8, 1.0), 9.0, 0.22)   # shield flare
		_popup(at, "-%d" % roundi(to_shield), Color(0.45, 0.85, 1.0))
		Sfx.play("shield_hit", -14.0, 1.2)
	if to_hull <= 0.0: return
	var side := "core"
	if hit != Vector3.INF: side = Sections.side_of_hit(e["vis"], e["node"], hit, 7.5)
	if side != "core" and float(e[side]) > 0.0:
		e[side] = float(e[side]) - to_hull
		_spark(at, Color(1.0, 0.6, 0.25), 3.5, 0.3)
		_popup(at + Vector3(0, 2, 0), "-%d" % roundi(to_hull), Color(1.0, 0.75, 0.3))
		Sfx.play("hull_hit", -12.0, 1.3)
		if float(e[side]) <= 0.0: _break_section(e, side)
		return
	e["hp"] -= to_hull
	_spark(at, Color(1.0, 0.6, 0.25), 3.5, 0.3)
	_popup(at + Vector3(0, 2, 0), "-%d" % roundi(to_hull), Color(1.0, 0.62, 0.3))
	Sfx.play("hull_hit", -12.0, 1.3)
	if e.get("raid_base", false):   # v13.241: a raid base can't be destroyed from outside: at half its shield generator goes
		e["hp"] = maxf(float(e["hp"]), float(e["max"]) * 0.3)
		if not e.get("shield_broken", false) and float(e["hp"]) <= float(e["max"]) * Data.BOARD_HP_OPEN: _raid_open(e)
		return
	if e["hp"] <= 0.0: _destroy_unit(e)

## Generic pilot reactions to being hit. Hull effects (state latch, critical, retreat) are checked once this hit
## has been applied (deferred to the end of the frame).
func _generic_hit(e: Dictionary, had_shield: bool, to_hull: float) -> void:
	if not e.get("hit_said", false):
		e["hit_said"] = true
		_chatter(e, "taking_fire")
	elif had_shield and float(e["sh"]) <= 0.0 and float(e["sh_max"]) > 0.0 and not e.get("sh_said", false):
		e["sh_said"] = true
		_chatter(e, "shields_failing")
	if to_hull > 0.0: _after_hull_hit.call_deferred(e)

func _after_hull_hit(e: Dictionary) -> void:
	if not enemies.has(e): return
	_update_pilot_state(e)
	if unit_health(e) <= 0.25 and not e.get("crit_said", false):
		e["crit_said"] = true
		# alone and badly hurt: falls back for a few seconds; otherwise just calls it in
		if not enemies.any(func(o): return o != e and o.get("group", -1) == e.get("group", -2)):
			e["retreat"] = 6.0
			_chatter(e, "retreat", true)
		else: _chatter(e, "critical_damage", true)

## A wing or arm reaches zero: one sharp explosion at that side, the part vanishes, its weapon stops.
func _break_section(e: Dictionary, side: String) -> void:
	e[side] = 0.0
	if e.has("pilot"):
		_update_pilot_state(e)
		_chatter(e, "arm_damaged" if e["mech"] else "wing_damaged", true)
	var model: Node3D = e["model"]
	var p := Sections.side_point(e["vis"], side, model)
	var dd := p.distance_to(player.global_position)
	if dd < 1500.0: Sfx.play("explosion", -6.0 - dd / 90.0, 1.35)
	_spark(p, Color(1.0, 0.95, 0.8), 16.0, 0.25)       # flash
	_spark(p, Color(1.0, 0.55, 0.2), 11.0, 0.6)        # fireball
	_spark_v(p, Vector3(_rng.randfn(0, 3), 4, _rng.randfn(0, 3)), Color(0.45, 0.45, 0.5), 9.0, 1.0)  # smoke puff
	Sections.set_side_visible(e["vis"], side, false)
	e["spark_" + side] = _rng.randf_range(3.0, 5.0)
	var part := ("LEFT " if side == "l" else "RIGHT ") + ("ARM" if e["mech"] else "WING")
	_popup(p + Vector3(0, 4, 0), part + " DOWN", Color(1.0, 0.85, 0.3))
	if e["node"] == target: message.emit("%s %s destroyed — that weapon is offline." % [e["node"].name, part.to_lower()])

## Core reaches zero: a much bigger blast, then the unit shrinks away inside the flash and is removed.
func _destroy_unit(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	if e.has("part_role"): _part_down(e)   # v11.45: a battleship part shot off
	for pe in e.get("parts", []): enemies.erase(pe)   # (its parts go with it)
	if e.get("board_core", false): _core_down()
	if e.has("card") and boarding: _fleet_card(int(e["card"]), n.global_position)   # v13.89: he dropped his key card
	if e.get("fleet_target", false) and boarding: _fleet_done()
	_explode(n.global_position, float(n.get_meta("radius", 7.0)))
	_spark(n.global_position, Color(1.0, 0.95, 0.85), 40.0, 0.35)
	enemies.erase(e)
	if bool(e.get("police", false)): crime("cop_kill", Data.HEAT_COP_KILL)   # v13.284 (you downed it)
	if str(e.get("gang", "")) != "": _gang_adjust(str(e["gang"]), -Data.GANG_KILL_REP)   # v13.287
	for st in e.get("strands", []): (st as Node3D).queue_free()   # v6.4: its tentacles go with it
	# the wing reacts: the leader went down, or a wingmate did
	var mates: Array = enemies.filter(func(o): return o.get("group", -1) == e.get("group", -2) and o.has("pilot"))
	if not mates.is_empty():
		_chatter(mates[0], "regroup" if e.has("pilot") else "leader_down", not e.has("pilot"))
	var reward: int = e["def"]["reward"]
	if e.get("l3", false):   # v12.68: a Level 3 ship downed (or a relic hull cracked open): it is yours to find again in the hangar
		var lk: String = str(e.get("l3_key", e["def"].get("model", "")))
		if not GS.l3_found.has(lk): GS.l3_found.append(lk)
		message.emit("LEVEL 3 FIND: %s. Its blueprint is logged (%d found)." % [str(e.get("l3_name", e["def"]["name"])), GS.l3_found.size()])
	_drop_loot(n.global_position, reward, str(e["def"].get("zone", "")) == "pirates" or str(e["def"].get("class", "")) == "pirate" or str(e.get("faction", "")) == "Savagers")
	if str(e["def"].get("class", "")) in Data.CAPITAL_BOOM_CLASSES and not e.has("part_role"): _capital_down(n.global_position, maxf(float(n.get_meta("radius", 60.0)), ShipFactory._aabb(n, Transform3D.IDENTITY).get_longest_axis_size() * n.scale.x * 0.5), reward)
	if Data.WEAPON_DROPS and not e.has("part_role"):   # (a battleship part shot off drops none; the ship itself does)
		for wid in weapon_drops(reward, _rng): _drop_weapon(n.global_position, str(wid))
	enemy_killed.emit(reward, n.name)
	if e.has("faction"):   # v1.4r: their faction remembers; its rival approves
		Factions.adjust(e["faction"], -Data.REP_KILL * float(e.get("rank", 1)))
		var pl: Dictionary = e.get("pilot", {})
		if pl.get("named_unique", false) and not e.has("bounty"):
			_named_down[pl["character_id"]] = true   # a named pilot is not gone for good: they break off and turn up again later
			GS.cast_state(pl["character_id"])["current_system"] = ""
			message.emit("%s's fighter is finished. %s got away." % [pl["name"], {"female": "She", "male": "He"}.get(str(pl["sex"]), "It")])   # (v1.4z: a machine is "it")
	if e.has("bounty") and not Missions.wants_dead(e["bounty"]): _drop_pilot(n.global_position, e["bounty"])   # (after the kill line, so "TRACTOR the pilot in" is what stays on screen; v1.5f: wanted dead = no pod)
	Missions.on_kill(self, e)   # v1.5f: a bounty wanted dead is paid here
	if target == n: target = null
	n.set_meta("kind", "wreck")
	if str(e["def"].get("class", "")) in Data.CAPITAL_BOOM_CLASSES and not e.has("part_role"):   # v13.384: the hull stays while it goes up
		_capital_film(n)
		return
	if _breakup(e):   # v11.67 (owner, Freelancer: "really good explosions for the fighters"): the ship breaks into burning pieces
		n.visible = false
		n.queue_free()
		return
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)

func _popup(at: Vector3, txt: String, col: Color) -> void:
	popups.append({"pos": at + Vector3(_rng.randf_range(-2, 2), 4, 0), "text": txt, "col": col, "life": 0.9})
	if popups.size() > 24: popups.pop_front()

var deflected := 0   # v8.3: shots knocked away by a barrel roll
func _player_hit(dmg: float, hit := Vector3.INF) -> void:
	if dodge_t > 0.0:   # v12.55: rolling clear
		_spark(hit if hit != Vector3.INF else player.global_position, Color(0.8, 0.95, 1.0), 3.0, 0.2)
		return
	if ram_shield:   # v13.75 (owner): nothing gets through the swirling shield
		_spark(hit if hit != Vector3.INF else player.global_position, Color(0.5, 0.85, 1.0), 4.0, 0.2)
		return
	if Data.ROLL_DEFLECT and man_kind != "" and GS.form != "mech":   # v8.3 (owner, Star Fox): rolling knocks the fire away
		deflected += 1
		_spark(hit if hit != Vector3.INF else player.global_position, Color(0.7, 0.95, 1.0), 4.0, 0.25)
		Sfx.play("shield_hit", -12.0, 1.6)
		return
	if GS.form == "mech": dmg *= 1.0 - GS.mech_armor()   # v1.9i: the core's armour
	var stg := 0.0
	if loadout_live():   # v12.67: the armor parts soak some of it; heavier builds stagger less
		var lt := lo_totals()
		dmg /= 1.0 + float(lt["armor"]) / Data.LOADOUT_ARMOR_K
		stg = float(lt["stagger"])
	if GS.shield > 0.0: shield_hit(hit)   # v8.6 (owner): the shield lights up round the ship like a force field
	GS.super_charge = minf(1.0, GS.super_charge + dmg / Data.SUPER_FROM_TAKEN)   # v7.5 (owner): the super meter builds in a fight
	Sfx.play("shield_hit" if GS.shield > 0.0 else "hull_hit", -6.0)
	shield_delay = 3.0
	hit_shake = 1.0 - stg
	var side := "core"
	if hit != Vector3.INF: side = Sections.side_of_hit(player_vis, player, hit, 5.0)
	var broke := GS.damage(dmg, side)
	if broke != "":
		var p := Sections.side_point(player_vis, broke, model)
		Sfx.play("explosion", -2.0, 1.2)
		_blast(p, Data.BLAST_WING, "wing_" + broke)   # v1.4l: the wing goes up properly
		Sections.set_side_visible(player_vis, broke, false)
		message.emit("%s wing destroyed — its guns are offline. Dock for repairs." % ("Left" if broke == "l" else "Right"))
	if warp_state != "off": drop_warp("Warp drive disrupted by weapons fire!")
	if GS.hull <= 0.0 and controls:
		_explode(player.global_position)
		controls = false
		_die()

## v13.295 (owner: "when you pushed the alarm it was super laggy"): a station on alert holds dozens of guards on five
## decks. Only the ones near you (on your deck, within GUARD_WAKE_R) think, walk, animate and draw; the rest wait frozen
## and hidden where they stand (behind the walls you can't see them anyway), and wake as you come near. Checked a few
## times a second.
var _lod_t := 0.0
var guards_awake := 0   # (tests)
func _guard_lod(dt: float) -> void:
	_lod_t -= dt
	if _lod_t > 0.0: return
	_lod_t = Data.GUARD_LOD_EVERY
	if not boarding or not is_instance_valid(player):
		for e in enemies:
			if e.get("dormant", false): _set_dormant(e, false)
		return
	var p := player.global_position
	var awake := 0
	for e in enemies:
		if not e.get("walker", false) or e.get("fleet_target", false) or e.get("boss_mech", false):
			continue
		var n: Node3D = e.get("node")
		if not is_instance_valid(n): continue
		var dp := n.global_position - p
		var far: bool = Vector2(dp.x, dp.z).length() > Data.GUARD_WAKE_R * (1.25 if not e.get("dormant", false) else 1.0) or absf(dp.y) > Data.GUARD_DECK_DY
		if far != bool(e.get("dormant", false)): _set_dormant(e, far)
		if not far: awake += 1
	guards_awake = awake

func _set_dormant(e: Dictionary, on: bool) -> void:
	e["dormant"] = on
	var n: Node3D = e.get("node")
	if not is_instance_valid(n): return
	n.visible = not on
	n.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if on: e["vel"] = Vector3.ZERO

func _update_enemies(dt: float) -> void:
	var ppos := player.global_position
	if warp_state != "charging": _warp_spotted = false
	_laser_sfx_cd -= dt
	for pu in popups:
		pu["life"] -= dt
		pu["pos"] += Vector3(0, 9.0 * dt, 0)
	popups = popups.filter(func(pu): return pu["life"] > 0.0)
	_guard_lod(dt)   # v13.295
	for e in enemies:
		if e.get("dormant", false): continue   # v13.295 (owner: "the alarm room was super laggy"): a guard far away (or on another deck) waits, frozen
		var n: Node3D = e["node"]
		var d: Dictionary = e["def"]
		e["sh_cd"] = float(e["sh_cd"]) - dt
		if e["sh_cd"] <= 0.0 and not e.get("shield_broken", false): e["sh"] = minf(float(e["sh_max"]), float(e["sh"]) + float(e["sh_max"]) * (0.15 if not d.get("capital", false) else (Data.BOARD_SHIELD_REGEN if e.get("boardable", false) else 0.02)) * dt)
		if d.get("capital", false):   # v1.9n: a capital ship: slow, turrets all round
			_update_capital(e, dt)
			continue
		if float(e.get("stun", 0.0)) > 0.0:   # v6.9: shocked by the lightning: frozen, shields down, sparking
			e["stun"] = float(e["stun"]) - dt
			e["vel"] = Vector3.ZERO
			e["sh"] = 0.0
			if _rng.randf() < dt * 8.0: _lightning_arc(n.global_position + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)) * 6.0, n.global_position)
			continue
		if d.get("passive", false):   # v12.68: a derelict hulk only drifts and turns slowly (crack it or board it)
			e["vel"] = Vector3.ZERO
			n.rotate_object_local(Vector3(0.3, 1.0, 0.2).normalized(), dt * 0.03)
			continue
		if d.get("kaiju", false): _kaiju_reach(e, ppos, dt)   # v6.4: the tentacles
		var tpos := ppos   # v1.9n: who it is fighting: you, or one of your allies when one is nearer
		var tvel := vel
		var fa: Dictionary = _enemy_foe(e, dt)
		if not fa.is_empty():
			tpos = fa["node"].global_position
			tvel = fa["vel"]
		var to := tpos - n.global_position
		var dist := to.length()
		var was: bool = e["aggro"]
		var spotting := warp_state == "charging" and dist < 1600.0   # they see the warp charge and come to stop you
		# v1.4r: a faction you are on speaking terms with (yellow or better) leaves you alone until you shoot at it
		var peaceful: bool = (e.has("faction") and not e.get("provoked", false) and not Factions.hostile(e["faction"])) or e.get("recall", false)   # (v11.39: a fighter flying home to its carrier)
		if e.has("faction"): n.set_meta("kind", "patrol" if peaceful else "enemy")   # v1.4w: a peaceful faction ship is not a hostile contact
		if e.get("war", false) and not fa.is_empty() and fa.has("def"): e["aggro"] = true   # v11.41: fighting the rival's ships (its target is the foe, not you)
		elif peaceful or (cloaked and not e.get("invasion", false)): e["aggro"] = false   # (v8.3: cloaked, they can't see you) (v11.50: one chain again - v11.41 split it, so a peaceful ship near you turned on you)
		elif dist < 650.0 or e["aggro"] or spotting: e["aggro"] = dist < (1600.0 if spotting else 1400.0)
		if e.get("invasion", false): e["aggro"] = not cloaked or not fa.is_empty()   # v1.9n: an invasion fights whoever is there (v11.25: not you while cloaked)
		if cloaked and fa.is_empty(): e["aggro"] = false   # v11.25 (owner: "they stop shooting me, cause I disappeared")
		if boarding and not e.get("board_core", false): e["aggro"] = _board_aware(e, dist) and not cloaked   # v12.46: only once they've seen you
		if e.has("pilot"):
			# generic pilots chatter instead of hailing; named leaders keep the full hail below
			if e["aggro"] and not was and warp_state != "on": _chatter(e, "target_acquired")
			if spotting and not _warp_spotted and _chatter(e, "enemy_warp", true): _warp_spotted = true
			e["retreat"] = maxf(0.0, float(e.get("retreat", 0.0)) - dt)
		elif e["aggro"] and not was and call_cd <= 0.0 and controls and warp_state != "on":
			call_cd = 30.0
			if n.has_meta("pilot"): enemy_hail.emit(n.get_meta("pilot"))
			else: hail.emit("%s pilot" % d["name"], TAUNTS[_rng.randi() % TAUNTS.size()], true)
		var goal: Vector3
		if float(e.get("retreat", 0.0)) > 0.0:
			goal = n.global_position - to.normalized() * 400.0 + Vector3(0, 60, 0)   # falling back
		elif e["aggro"] and controls:
			# attack run: approach, then peel off to the side and come back around
			var side: Vector3 = player.global_basis.x * float(e["strafe"]) * 90.0
			goal = tpos + side if dist > 140.0 else n.global_position - to.normalized() * 200.0 + side
		elif e.get("recall", false): goal = e["home"]   # v11.39: straight back to its carrier
		elif e.has("routine"): goal = _routine_goal(e, dt)   # v13.262: crew at work (or, on an alarm, cowering)
		else:
			e["orbit"] += dt * 0.25
			goal = e["home"] + Vector3(cos(e["orbit"]) * 120.0, sin(e["orbit"] * 0.7) * 25.0, sin(e["orbit"]) * 120.0)
			if e.get("soldier", false): goal = e["home"] + Vector3(cos(e["orbit"]), 0, sin(e["orbit"])) * Data.GUARD_PATROL   # v12.46: a guard walks his beat
			if e.get("soldier", false) and stealth == "caution" and stealth_seen != Vector3.INF and (e["node"] as Node3D).global_position.distance_to(stealth_seen) < Data.STEALTH_SEARCH_R:
				goal = stealth_seen + Vector3(cos(e["orbit"] * 1.7), 0, sin(e["orbit"] * 1.7)) * Data.GUARD_PATROL * 0.6   # v13.144: CAUTION: searching where you were
		var walker: bool = e.get("walker", false)   # v1.8n: a mech on foot: it stays on the ground and only turns left / right
		if walker:
			goal = (ppos if e["aggro"] and controls and dist > Data.WALKER_HOLD else (n.global_position if e["aggro"] else goal))
			goal.y = n.global_position.y
		var fwd := -n.global_basis.z
		var want := (goal - n.global_position).normalized()
		if walker and want.length() < 0.5: want = Vector3(to.x, 0, to.z).normalized()   # holding its ground: it keeps facing you
		var new_fwd := fwd.slerp(want, minf(1.0, dt * float(d["turn"]))) if want.length() > 0.5 else fwd
		if walker: new_fwd.y = 0.0
		if new_fwd.length() > 0.01:
			face(n, new_fwd)
		var sp: float = d["speed"] * (1.0 if e["aggro"] or e.get("recall", false) else 0.5) * (1.4 if warp_state == "charging" else 1.0)
		if walker: sp = float(d["speed"]) * Data.WALKER_SPEED * (0.0 if e["aggro"] and dist <= Data.WALKER_HOLD else 1.0) * clampf((-n.global_basis.z).dot(want) * 2.0 - 0.6, 0.0, 1.0)   # it turns on the spot first, then walks the way it faces
		e["vel"] = (e["vel"] as Vector3).lerp(-n.global_basis.z * sp, minf(1.0, dt * 1.5))
		if float(e.get("dodge_t", 0.0)) > 0.0:   # Job M: side-boost out of a missile's path
			e["dodge_t"] = float(e["dodge_t"]) - dt
			e["vel"] = (e["dodge_dir"] as Vector3) * float(d["speed"]) * Data.ENEMY_DODGE_BOOST
		if float(e.get("stuck_t", 0.0)) > 0.0:   # v1.5x: a magnetic mine has it: dragged in to the blast point and held there
			e["stuck_t"] = float(e["stuck_t"]) - dt
			e["vel"] = ((e["stuck_at"] as Vector3) - n.global_position) * Data.MAG_MINE_PULL
		if walker and _sea_at(n.global_position.x + e["vel"].x * dt * 8.0, n.global_position.z + e["vel"].z * dt * 8.0) and not _sea_at(n.global_position.x, n.global_position.z): e["vel"] = Vector3.ZERO   # it does not walk into the sea
		n.global_position += e["vel"] * dt
		if walker and surface_mode: n.global_position.y = _ground(n.global_position.x, n.global_position.z) + Data.WALKER_STAND * float(e.get("stand_k", 1.0))   # (v1.9i: a boss stands taller)
		if surface_mode and e.get("planet_invader", false):   # v13.384 (owner: "they're way too low ... above the city"): it holds its height over the ground
			n.global_position.y = maxf(n.global_position.y, _ground(n.global_position.x, n.global_position.z) + Data.PLANET_BS_ALT * 0.85)
		var sees := not boarding or board_los(n)   # v13.169: inside, nobody locks on or fires at you through a wall
		if d.get("missiles", false) and e["aggro"] and sees and controls and warp_state != "on" and dist < Data.ENEMY_MISSILE_RANGE:
			if not e.has("mcd"): e["mcd"] = _rng.randf_range(Data.ENEMY_MISSILE_EVERY[0], Data.ENEMY_MISSILE_EVERY[1]) * 0.5
			e["mcd"] = float(e["mcd"]) - dt
			if e["mcd"] <= 0.0 and (-n.global_basis.z).dot(to.normalized()) > 0.5:
				e["mcd"] = _rng.randf_range(Data.ENEMY_MISSILE_EVERY[0], Data.ENEMY_MISSILE_EVERY[1])
				enemy_fire_missile(e)
		if is_l3(d) and e["aggro"] and sees and controls and warp_state != "on":   # v11.97 (owner): Level 3 ships fire super missiles and drop mines
			if not e.has("scd"): e["scd"] = _rng.randf_range(Data.ENEMY_SUPER_EVERY[0], Data.ENEMY_SUPER_EVERY[1]) * 0.5
			if not e.has("mncd"): e["mncd"] = _rng.randf_range(Data.ENEMY_MINE_EVERY[0], Data.ENEMY_MINE_EVERY[1]) * 0.5
			e["scd"] = float(e["scd"]) - dt
			e["mncd"] = float(e["mncd"]) - dt
			if e["scd"] <= 0.0 and dist < Data.ENEMY_MISSILE_RANGE * 1.5:
				e["scd"] = _rng.randf_range(Data.ENEMY_SUPER_EVERY[0], Data.ENEMY_SUPER_EVERY[1])
				enemy_fire_super(e)
			if e["mncd"] <= 0.0 and dist < 900.0:
				e["mncd"] = _rng.randf_range(Data.ENEMY_MINE_EVERY[0], Data.ENEMY_MINE_EVERY[1])
				enemy_drop_mine(e)
		# shooting
		e["cd"] -= dt
		e["core_cd"] -= dt
		var facing: bool = (-n.global_basis.z).dot(to.normalized()) > cos(deg_to_rad(12.0))
		if walker: facing = (-n.global_basis.z).dot(Vector3(to.x, 0, to.z).normalized()) > cos(deg_to_rad(14.0))   # it aims its guns up; only the body has to face you
		if e["aggro"] and sees and controls and dist < 420.0 and facing:
			var lead := tpos + tvel * (dist / 300.0)
			var guns := unit_guns(e)
			if e["cd"] <= 0.0 and not guns.is_empty():
				# alternate between the arm/wing guns that are still attached
				e["cd"] = 1.0 / float(d["rate"]) * (2.0 / guns.size())
				e["gun"] = (int(e["gun"]) + 1) % guns.size()
				var sx := -1.0 if guns[e["gun"]] == "l" else 1.0
				var from: Vector3 = n.global_position + n.global_basis.x * sx * 3.0 - n.global_basis.z * 5.0
				var jitter := Vector3(_rng.randfn(0, 4), _rng.randfn(0, 4), _rng.randfn(0, 4))
				var at_npc: bool = fa.has("def")   # v11.41: shooting at a rival's ship (not at you): the shot only hits that ship
				_spawn_bolt(from, (lead + jitter - from).normalized() * 300.0, float(d["damage"]) * float(e.get("dmg_k", 1.0)), Color(1.0, 0.35, 0.25), "fx" if at_npc else "enemy", 1.6)
				if at_npc and _rng.randf() < Data.FLEET_NPC_HIT: _npc_hit(fa, float(d["damage"]))
				if dist < 450.0: Sfx.play("laser_enemy", -12.0 - dist / 60.0)
			if e["mech"] and e["core_cd"] <= 0.0:
				# chest cannon: slower, heavier, keeps working when both arms are gone
				e["core_cd"] = 2.6
				var cf: Vector3 = n.global_position + n.global_basis.y * 2.0 - n.global_basis.z * 5.0
				_spawn_bolt(cf, (lead - cf).normalized() * 260.0, float(d["damage"]) * 1.8, Color(1.0, 0.6, 0.2), "enemy", 1.8)
				if dist < 450.0: Sfx.play("laser_enemy", -9.0 - dist / 60.0, 0.7)
		_unit_fx(e, dt, dist)

## Cheap after-effects: a destroyed side gives one tiny spark (and a wisp of smoke) every 3–5 s, only near the
## player. Mechs lean into their flight and swing their arms back with speed.
func _unit_fx(e: Dictionary, dt: float, dist: float) -> void:
	if dist > 1400.0: return
	var n: Node3D = e["node"]
	for side in ["l", "r"]:
		if float(e[side]) > 0.0: continue
		e["spark_" + side] = float(e["spark_" + side]) - dt
		if e["spark_" + side] <= 0.0:
			e["spark_" + side] = _rng.randf_range(3.0, 5.0)
			e["sparks"] = int(e["sparks"]) + 1
			var p := Sections.side_point(e["vis"], side, e["model"])
			_spark_v(p, Vector3(_rng.randfn(0, 6), _rng.randfn(0, 6), _rng.randfn(0, 6)), Color(1.0, 0.85, 0.5), 2.2, 0.16)
			if _rng.randf() < 0.5: _spark_v(p, Vector3(0, 2.5, 0), Color(0.4, 0.4, 0.45), 3.5, 0.6)
	if e.get("soldier", false):   # v12.46: a guard: its own walk / idle
		_soldier_clip(e, "Walk" if (e["vel"] as Vector3).length() > 3.0 else "Idle")
		return
	if e["mech"]:
		var model: Node3D = e["model"]
		var sp: float = (e["vel"] as Vector3).length() / maxf(1.0, float(e["def"]["speed"]))
		if e.get("beast", false):   # v12.5: a creature on foot: it bobs as it prowls
			model.position.y = float(e.get("beast_y", 0.0)) + sin(time * 3.0 + float(e["node"].get_instance_id() % 7)) * 0.4 * clampf(sp / Data.WALKER_SPEED, 0.3, 1.0)
			return
		if e.get("walker", false):   # v1.8n: on foot: upright, arms up to fire, legs striding with its speed
			model.rotation.x = lerpf(model.rotation.x, 0.0, minf(1.0, dt * 2.0))
			model.rotation.z = lerpf(model.rotation.z, 0.0, minf(1.0, dt * 2.0))
			if Sections.walk_mech(e["vis"], dt, (e["vel"] as Vector3).length()):   # v13.373: real clips; arms up to fire when it fights
				if e["aggro"]: Sections.pose_mech(e["vis"], -35.0, dt, 0.0, true)
			else:
				Sections.pose_mech(e["vis"], -35.0 if e["aggro"] else 0.0, dt)
				Sections.stride(e["vis"], sin(time * Data.WALKER_STRIDE_RATE) * Data.WALKER_STRIDE_DEG * clampf(sp / Data.WALKER_SPEED, 0.0, 1.0))
			return
		# forward flight posture + arms back with speed; lean into turns
		var fwd := -n.global_basis.z
		var turn: float = (e["prev_fwd"] as Vector3).cross(fwd).y / maxf(dt, 0.001)
		e["prev_fwd"] = fwd
		model.rotation.x = lerpf(model.rotation.x, -deg_to_rad(10.0 + 12.0 * sp), minf(1.0, dt * 2.0))
		model.rotation.z = lerpf(model.rotation.z, clampf(-turn * 0.6, -0.35, 0.35), minf(1.0, dt * 2.0))
		Sections.pose_mech(e["vis"], 10.0 + 25.0 * sp, dt)

func _update_traffic(dt: float) -> void:
	var a := dock_point(station)
	var b := dock_point(planet)
	for t in traffic:
		t["t"] += dt * 0.012 * t["dir"]
		if t["t"] > 1.0 or t["t"] < 0.0:
			t["dir"] *= -1.0
			t["t"] = clampf(t["t"], 0.0, 1.0)
		var n: Node3D = t["node"]
		var p := a.lerp(b, t["t"]) + Vector3(0, 40.0 + 30.0 * t["dir"], 0)
		var dir: Vector3 = (b - a).normalized() * float(t["dir"])
		n.global_position = p
		face(n, dir)

# ---------------------------------------------------------------- Job L: collision damage
var collide_grace := 0.0        # s left in the grace window after a damaging hit
var last_collision := {}        # {kind, impact, dmg, k} of the latest damaging hit (HUD / tests)
const COLLIDE_MSG := {"asteroid": "Collision alert: asteroid impact.", "ground": "Terrain impact! Pull up.",
	"building": "Collision: structure impact!", "station": "Collision: station hull impact!", "ship": "Collision: ship hull impact!"}

## The ship hit something solid (asteroid, ground, building, station) at `impact` m/s into its surface.
## Below the threshold, or inside the grace window, nothing happens. Otherwise hull damage scaled by speed, hit
## feedback scaled by how hard, and the normal destruction flow at zero hull. Returns the hull taken.
func collision_damage(kind: String, impact: float, at := Vector3.INF) -> float:
	if kind == "ground" and surface_mode and _over_blocks():   # EXPERIMENT (v1.5u): bumping the block ground
		if GS.form == "mech" or braking or impact <= Data.BLOCK_SAFE_BUMP: return 0.0
		impact -= Data.BLOCK_SAFE_BUMP - Data.COLLIDE_THRESHOLD   # only the speed past cruise counts
	if ram_shield and kind != "ground":   # v13.75 (owner: "if I hit a big ship it stops me, but it won't destroy me with my shield on")
		if warp_state != "off": cancel_warp_for_ram()
		vel = vel * 0.1
		hit_shake = maxf(hit_shake, 0.7)
		Sfx.play("shield_block", -4.0, 0.8)
		return 0.0
	if impact <= Data.COLLIDE_THRESHOLD or not controls or collide_grace > 0.0: return 0.0
	var dmg := (impact - Data.COLLIDE_THRESHOLD) * Data.COLLIDE_MULT
	collide_grace = Data.COLLIDE_GRACE
	var dealt := GS.collide(dmg)
	var k := clampf(dmg / maxf(GS.max_hull() * Data.COLLIDE_FX_FULL, 1.0), 0.0, 1.0)
	hit_shake = maxf(hit_shake, lerpf(Data.COLLIDE_SHAKE_MIN, 1.0, k))
	Sfx.play("hull_hit", lerpf(Data.COLLIDE_SFX_DB_SOFT, Data.COLLIDE_SFX_DB_HARD, k))
	_spark(at if at != Vector3.INF else player.global_position, Color(1, 0.8, 0.5), 3.0 + 6.0 * k)
	last_collision = {"kind": kind, "impact": impact, "dmg": dmg, "k": k}
	collided.emit(kind, dmg, k)
	message.emit(COLLIDE_MSG.get(kind, "Collision!"))
	if warp_state != "off": drop_warp("Collision — warp drive disrupted!")
	if GS.hull <= 0.0 and controls:
		GS.hull = 0.0
		_explode(player.global_position)
		controls = false
		_die()
	return dealt

## v12.2 (owner: "a button so I can sidestep"): a quick dash to the side (the way the move stick leans, else right),
## in a ship or the mech, on a short cooldown.
var sidestep_t := 0.0
var sidestep_cd := 0.0
func sidestep(lean: float) -> void:
	if not controls or sidestep_cd > 0.0 or not lane.is_empty() or warp_state == "on": return
	var side := player.global_basis.x * (-1.0 if lean < -0.2 else 1.0)
	side.y = 0.0
	vel += side.normalized() * Data.SIDESTEP_SPEED
	sidestep_t = 0.35
	sidestep_cd = Data.SIDESTEP_CD
	Sfx.play("whoosh", -8.0, 1.4)

## v12.15 (owner: "turn that spare button into a shield button for the mech ... a laser shield, blue glow, transparent;
## it holds it in front, and every time he shoots the shield moves to his left side; it stops bullets and lasers; only
## the mech"). LASER SHIELD (the spare button by NEXT) toggles it.
var laser_shield := false
var shield_blocks := 0          # shots stopped (for the tests)
var shot_recent := 0.0          # > 0 just after the mech fired: the shield swings to the left side
var _lshield: Node3D = null
var _lshield_side := 0.0        # 0 = in front, 1 = on the left

## v13.75 (owner: "I wanna warp, and then if I use the shield it's gonna have a swirling effect. As a ship it lets me
## destroy enemy fighters when I fly through them and I don't take any damage. If I hit a big ship it stops me, but it
## won't destroy me if I have my shield on"): the ship's SHIELD is the RAM SHIELD: a swirl of light round the ship; no
## hit gets through, fighters you fly into are smashed, a big ship stops you dead (out of warp) without harm. It drains
## energy (RAM_SHIELD_DRAIN a second) and drops when the energy runs out.
var ram_shield := false
var ram_kills := 0   # (tests)
var _ram_fx: Node3D
func toggle_ram_shield() -> String:
	if transform_t > 0.0: return "busy"
	if not ram_shield and GS.energy < Data.RAM_SHIELD_MIN: return "energy"
	ram_shield = not ram_shield
	Sfx.play("saber_on" if ram_shield else "saber_off", -4.0, 0.7)
	return "on" if ram_shield else "off"
func cancel_warp_for_ram() -> void:
	warp_state = "off"
	warp_t = 0.0
	message.emit("RAM SHIELD: you hit something big. Out of warp, no harm done.")
func _update_ram_shield(dt: float) -> void:
	if ram_shield and (GS.form == "mech" or on_foot or escape_pilot or not is_instance_valid(player)): ram_shield = false
	if ram_shield:
		GS.energy = maxf(0.0, GS.energy - Data.RAM_SHIELD_DRAIN * dt)
		if GS.energy <= 0.0:
			ram_shield = false
			message.emit("RAM SHIELD down: out of energy.")
	if not ram_shield:
		if _ram_fx != null and is_instance_valid(_ram_fx): _ram_fx.visible = false
		return
	if _ram_fx == null or not is_instance_valid(_ram_fx) or _ram_fx.get_meta("ship", "") != str(GS.ship_id):
		if _ram_fx != null and is_instance_valid(_ram_fx): _ram_fx.queue_free()
		_ram_fx = _heat_shield()
		player.add_child(_ram_fx)
	_ram_fx.visible = true
	_swirl_tick(dt)
	# smash the fighters you fly into; big ships just stop you (the solid hull push does that, see collision_damage)
	var p := player.global_position
	var rr: float = float(_ram_fx.get_meta("r"))
	for e in enemies.duplicate():
		var n: Node3D = e.get("node", null)
		if n == null or not is_instance_valid(n): continue
		var d: Dictionary = e["def"]
		if d.get("capital", false) or d.has("carrier") or bool(e.get("board_core", false)): continue
		var reach: float = rr + float(d.get("hit_r", 7.5)) + vel.length() * dt   # (at warp speed: what you passed this frame)
		if n.global_position.distance_to(p) > reach and Geometry3D.get_closest_point_to_segment(n.global_position, p - vel * dt, p).distance_to(n.global_position) > rr + float(d.get("hit_r", 7.5)): continue
		_destroy_unit(e)
		ram_kills += 1
		hit_shake = maxf(hit_shake, 0.3)

## v13.147 (owner: "the blue shield and the rings look cheap and generic; I want a heat shield: only the front of the
## ship, a golden-orange see-through force field ... and two lines of particles swirling round the ship, slowly, like
## Star Fox's barrel roll"): a copy of the ship's own front half in a gold glow that fades out toward the tail, and two
## strands of sparks curling round the ship (faster in a barrel roll).
const HEAT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(1.0, 0.62, 0.18, 1.0);
uniform vec3 nose_pt;
uniform vec3 nose_dir;
uniform float len = 10.0;
uniform float cover = 0.55;
uniform float t = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = dot(nose_pt - wpos, nose_dir) / len;          // 0 at the nose .. 1 at the tail
	float front = 1.0 - smoothstep(cover * 0.6, cover, d);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float wave = 0.75 + 0.25 * sin(d * 30.0 - t * 6.0);
	ALBEDO = col.rgb;
	ALPHA = front * (0.12 + 0.55 * rim) * wave;
}
"""
var _heat_mat: ShaderMaterial
var _swirl: MultiMeshInstance3D
var _swirl_phase := 0.0
func _heat_shield() -> Node3D:
	var fx := Node3D.new()
	fx.name = "RamShield"
	fx.set_meta("ship", str(GS.ship_id))
	var L: float = maxf(_ship_length(), 6.0)
	var w: float = maxf(_ship_half_width(), L * 0.2)
	if _heat_mat == null:
		var sh := Shader.new()
		sh.code = HEAT_SHADER
		_heat_mat = ShaderMaterial.new()
		_heat_mat.shader = sh
	_heat_mat.set_shader_parameter("len", L)
	_heat_mat.set_shader_parameter("cover", Data.HEAT_COVER)
	if is_instance_valid(model):   # the ship's own shape, a little bigger
		var hold := Node3D.new()
		hold.name = "Shell"
		fx.add_child(hold)
		for c in model.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.visibility_range_begin > 0.0: continue
			var cp := MeshInstance3D.new()
			cp.mesh = mi.mesh
			cp.material_override = _heat_mat
			cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hold.add_child(cp)
			cp.transform = player.global_transform.affine_inverse() * mi.global_transform
		var mid := player.global_transform.affine_inverse() * model.global_transform.origin
		for cp in hold.get_children(): (cp as Node3D).position -= mid
		hold.position = mid
		hold.scale = Vector3.ONE * Data.HEAT_SCALE
	# the swirl: two strands of sparks round the ship (one MultiMesh, moved each frame)
	_swirl = MultiMeshInstance3D.new()
	_swirl.name = "Swirl"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sp := SphereMesh.new()
	sp.radius = maxf(0.12, L * 0.012)
	sp.height = sp.radius * 2.0
	sp.radial_segments = 6
	sp.rings = 3
	mm.mesh = sp
	mm.instance_count = Data.SWIRL_POINTS * 2
	_swirl.multimesh = mm
	_swirl.material_override = _glow_mat(Color(1.0, 0.75, 0.3))
	_swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swirl.set_meta("L", L)
	_swirl.set_meta("r", w * 1.25)
	fx.add_child(_swirl)
	fx.set_meta("r", maxf(L * 0.55, w))
	return fx

func _swirl_tick(dt: float) -> void:
	var rolling: bool = man_kind != "" or absf(man_roll) > 0.01
	_swirl_phase += dt * (Data.SWIRL_SPEED * (4.0 if rolling else 1.0))
	if _heat_mat != null and is_instance_valid(model):
		var fwd := -player.global_basis.z
		var L: float = float(_swirl.get_meta("L", 10.0)) if is_instance_valid(_swirl) else 10.0
		_heat_mat.set_shader_parameter("nose_dir", fwd)
		_heat_mat.set_shader_parameter("nose_pt", model.global_position + fwd * L * 0.5 * Data.HEAT_SCALE)
		_heat_mat.set_shader_parameter("t", _swirl_phase)
	if not is_instance_valid(_swirl): return
	var L2: float = float(_swirl.get_meta("L"))
	var r: float = float(_swirl.get_meta("r"))
	var n: int = Data.SWIRL_POINTS
	for strand in 2:
		for i in n:
			var f := float(i) / float(n - 1)   # 0 at the nose .. 1 behind the tail
			var z := -L2 * 0.6 + f * L2 * 1.4
			var a := _swirl_phase + f * TAU * Data.SWIRL_TURNS + PI * float(strand)
			var rr := r * (0.55 + 0.45 * sin(f * PI))   # tight at the nose, wide round the middle, closing behind
			var sc := 1.0 - f * 0.7
			_swirl.multimesh.set_instance_transform(strand * n + i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3(cos(a) * rr, sin(a) * rr, z)))

func toggle_laser_shield() -> String:
	if GS.form != "mech" or transform_t > 0.0: return "ship"
	laser_shield = not laser_shield
	Sfx.play("saber_on" if laser_shield else "saber_off", -6.0)
	return "on" if laser_shield else "off"

## v13.143: the shield's plates in one flat mesh (unit radius, facing -Z): a middle hexagon and a ring of plates
## round it, each plate a trapezoid with a gap to its neighbours.
static func _plate_shield_mesh() -> ArrayMesh:
	var n: int = Data.LSHIELD_SIDES
	var g: float = Data.LSHIELD_GAP
	var v := PackedVector3Array()
	var corner := func(i: int, r: float) -> Vector3:
		var a := TAU * float(i) / float(n) + PI / float(n)
		return Vector3(cos(a) * r, sin(a) * r, 0.0)
	var inner := 0.42
	for i in n:   # the middle plate (a fan)
		v.append_array(PackedVector3Array([Vector3.ZERO, corner.call(i, inner - g * 0.5), corner.call(i + 1, inner - g * 0.5)]))
	for i in n:   # the ring plates, each pulled in a little at both sides
		var a0: Vector3 = corner.call(i, inner + g * 0.5)
		var a1: Vector3 = corner.call(i + 1, inner + g * 0.5)
		var b0: Vector3 = corner.call(i, 1.0)
		var b1: Vector3 = corner.call(i + 1, 1.0)
		var sh0 := (a1 - a0).normalized() * g * 0.5
		var sh1 := (b1 - b0).normalized() * g * 0.5
		a0 += sh0; a1 -= sh0; b0 += sh1; b1 -= sh1
		v.append_array(PackedVector3Array([a0, b0, b1, a0, b1, a1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _lshield_angle() -> float:
	return _lshield_side * PI * 0.5   # 0 = facing forward, PI/2 = facing left

## World direction the shield faces (out from the mech).
func lshield_dir() -> Vector3:
	var a := _lshield_angle()
	var d := player.global_basis * Vector3(-sin(a), 0.0, -cos(a))
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else -player.global_basis.z

## Does the shield stop a shot travelling with velocity v?
func lshield_blocks(v: Vector3) -> bool:
	if not laser_shield or GS.form != "mech" or v.length() < 0.01: return false
	var from := -v
	from.y = 0.0
	if from.length() < 0.01: return false
	return from.normalized().dot(lshield_dir()) > Data.LSHIELD_COVER

func _update_laser_shield(dt: float) -> void:
	shot_recent = maxf(0.0, shot_recent - dt)
	if laser_shield and (GS.form != "mech" or not is_instance_valid(player)): laser_shield = false
	_lshield_side = move_toward(_lshield_side, 1.0 if shot_recent > 0.0 else 0.0, dt * Data.LSHIELD_SWING)
	if not laser_shield:
		if _lshield != null and is_instance_valid(_lshield): _lshield.visible = false
		return
	if _lshield == null or not is_instance_valid(_lshield):
		_lshield = Node3D.new()
		_lshield.name = "LaserShield"
		var face := MeshInstance3D.new()   # v13.143 (owner): gold, low-poly, 6 plates round a middle plate with gaps between (one mesh)
		face.mesh = _plate_shield_mesh()
		face.scale = Vector3(Data.LSHIELD_SIZE.x * 0.5, Data.LSHIELD_SIZE.y * 0.5, 1.0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Data.LSHIELD_COLOR
		face.material_override = m
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.name = "Face"
		_lshield.add_child(face)
		player.add_child(_lshield)
	_lshield.visible = true
	var a := _lshield_angle()
	# v13.169 (owner: "the pilot has a shield above his head ... it should be scaled to him"): out of the mech it is his size, at his chest
	var pk: float = (esc_h() if escape_pilot else Data.FOOT_H) / Data.LSHIELD_MECH_H if (escape_pilot or on_foot) else 1.0
	_lshield.scale = Vector3.ONE * pk
	_lshield.position = Vector3(-sin(a), 0.0, -cos(a)) * Data.LSHIELD_DIST * pk + Vector3(0, Data.LSHIELD_Y if pk >= 1.0 else (esc_h() if escape_pilot else Data.FOOT_H) * Data.LSHIELD_PILOT_Y - Data.PILOT_FEET_BELOW, 0)
	_lshield.rotation = Vector3(0, a, 0)
	var face2 := _lshield.get_node("Face") as MeshInstance3D
	(face2.material_override as StandardMaterial3D).albedo_color = Color(Data.LSHIELD_COLOR, Data.LSHIELD_COLOR.a * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.008)))

func _lshield_block_fx(at: Vector3) -> void:
	shield_blocks += 1
	_spark(at, Color(0.45, 0.85, 1.0), 6.0, 0.25)
	_spark(at, Color(0.9, 0.97, 1.0), 2.5, 0.12)
	Sfx.play("shield_block", -8.0, randf_range(0.9, 1.15))

## v12.15 (owner): in the mech, SIDESTEP is the SWORD. Tap: a quick dash forward with a 4-hit slash combo (stick
## forward or centred), or a side slash as he slides that way (stick left / right). Hold: lock on (the longer you hold,
## the more locks, on the targets ahead; the same target can be locked again for more hits); let go and he dashes at
## each lock in turn with a spinning slash. Held with nothing to lock: a spin attack where he stands. Each hit does a
## light missile's damage and cuts through shields. A ship keeps the plain sidestep.
var sword_held := false
var _sword_prev := false
var _sword_hold := 0.0
var _sword_lock_t := 0.0
var sword_locks: Array = []     # enemy entries, in order (repeats = more hits on it)
var sword_kind := ""            # "" | "dash" | "side" | "spin" | "seek"
var sword_t := 0.0
var sword_hits := 0             # hits landed (for the tests)
var _sword_dir := Vector3.ZERO
var _sword_next := 0.0          # time to the next slash of this attack
var _sword_left := 0            # slashes left in this attack
var _blade: Node3D = null
var _blade_spin := 0.0

func sword_ready() -> bool:
	return transform_t <= 0.0 and controls and (GS.form == "mech" or (lane.is_empty() and warp_state != "on" and not cloaked))

func _sword_targets(dir: Vector3, reach: float, cone: float) -> Array:
	var out: Array = []
	var p := player.global_position
	for e in enemies:
		if not is_instance_valid(e["node"]) or not board_known(e): continue
		var to: Vector3 = (e["node"] as Node3D).global_position - p
		var r := float((e["def"] as Dictionary).get("hit_r", 7.5))
		if to.length() > reach + r: continue
		var flat := Vector3(to.x, 0, to.z)
		if cone > -1.0 and flat.length() > 1.0 and flat.normalized().dot(dir) < cone: continue
		out.append(e)
	return out

func _sword_hit(e: Dictionary) -> void:
	lamp_flash = 1.8   # v12.32: a bright flicker on the hit
	if not enemies.has(e): return
	var at: Vector3 = (e["node"] as Node3D).global_position
	sword_hits += 1
	_damage_enemy(e, missile_damage(e, false) * Data.SWORD_DMG_MULT, Vector3.INF, 0.0)   # sf 0: straight through the shield, into the core
	_spark(at, Color(0.55, 0.95, 1.0), 10.0, 0.25)
	_spark(at, Color(1.0, 1.0, 1.0), 4.0, 0.12)
	Sfx.play("saber_hit", -4.0, randf_range(0.9, 1.1))

func _sword_slash_fx(dir: Vector3, reach: float) -> void:
	var p := player.global_position + Vector3(0, 2.0, 0)
	var side := dir.cross(Vector3.UP).normalized()
	for k in 7:   # an arc of light across the front
		var a := (k / 6.0 - 0.5) * PI * 0.9
		_spark(p + (dir * cos(a) + side * sin(a)) * reach * 0.8, Color(0.5, 0.9, 1.0), 4.0, 0.18)
	# v13.534 (owner: "light saber sounds ... swing 3 combos"): the combo's three swings each have their own sound
	var swing: String = ["hl2_saber_swing", "hl2_saber_swing_backhand", "hl2_saber_swing_finisher"][clampi(_combo_i, 0, 2)] if sword_kind == "combo" else "hl2_saber_swing"
	Sfx.play(swing if Sfx.streams.get(swing) != null else "saber_swing", -5.0, randf_range(0.97, 1.05))
	lamp_flash = maxf(lamp_flash, 1.0)   # v12.32 (owner): the blade throws light as it swings
	if boarding and life != null:   # v12.48: the blade cuts the wall in front and smashes what's in reach
		var wh := board_wall_hit(p, p + dir * reach * 1.1)
		if float(wh[0]) < 1.0: life.mark(p.lerp(p + dir * reach * 1.1, float(wh[0])) + Vector3(0, 4.0, 0), wh[1], "cut", side)
		for pr in life.props:
			if pr["broken"]: continue
			var pc: Vector3 = (pr["aabb"] as AABB).get_center()
			var to := pc - p
			to.y = 0.0
			if to.length() < reach + 8.0 and to.normalized().dot(dir) > 0.2:
				if str(pr["kind"]) in StationLife.CHIP_KINDS:   # v12.68: the blade slices off what's past its line
					var cut_n: Vector3 = dir.cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0) + dir * 0.4
					life.slice_prop(pr, pc, cut_n.normalized())
				else: life.damage_prop(pr, 99.0, pc, dir)
		var hc: Array = life.seg_civ(p, p + dir * reach)
		if hc[1] != null: life.hit_civ(hc[1])
	_sword_harvest(dir, reach)

## v12.25 (owner): the blade cuts the block ground in front: trees come down without catching fire, stone and harder
## rock break, and the building materials go into the mech's slots (leaves and vines are just cut; dirt and sand it
## doesn't cut). Kept as changes to the ground, like blast damage.
var harvested := 0   # (tests)
func _sword_harvest(dir: Vector3, reach: float) -> void:
	if not surface_mode or boarding or not is_instance_valid(player): return
	var base := player.global_position
	var side := dir.cross(Vector3.UP).normalized()
	var taken := 0
	var got := {}
	var step: float = Data.BLOCK_MIN
	for dist in [step * 0.8, step * 1.6, step * 2.4, reach * 0.8]:
		for lat in [0.0, -step, step]:
			for up in [step * 0.5, step * 1.5, step * 2.5]:
				if taken >= Data.SWORD_HARVEST_MAX: break
				var p: Vector3 = base + dir * dist + side * lat + Vector3(0, up, 0)
				var f := _block_field_at(p.x, p.z)
				if f == null or not f.is_solid(p.x, p.y, p.z): continue
				var m := f.mat_point(p.x, p.y, p.z)
				if not (m in Data.SWORD_CUTS): continue
				f._edit_layer(p, "", true)
				taken += 1
				if Data.BUILD_ON and m in Data.BUILD_MATS:
					GS.build_mats[m] = GS.build_count(m) + 1
					got[m] = int(got.get(m, 0)) + 1
	harvested += taken
	for m in got: _popup(base + dir * step * 2.0 + Vector3(0, step * 2.0, 0), "+%d %s" % [got[m], m.to_upper()], Data.BUILD_MAT_COLOR.get(m, Color.WHITE))

# ---------------------------------------------------------------- v12.25 BUILD mode (the mech on a planet)
var build_mode := false
var build_slot := 0
var build_target := Vector3.INF   # the cell centre a block would go (INF: none in reach)
var builds := 0                   # (tests)
var _build_ghost: MeshInstance3D

func build_ok() -> bool:
	if not Data.BUILD_ON: return false   # v12.31: building is out
	return GS.form == "mech" and surface_mode and not boarding and not sun_surface

func build_mat() -> String:
	return str(Data.BUILD_MATS[build_slot]) if build_slot < Data.BUILD_MATS.size() else ""

func toggle_build() -> String:
	if not build_mode and not build_ok(): return "BUILD works in the mech, on a planet."
	build_mode = not build_mode
	fire_lock = false
	return "BUILD: pick a material, aim, PLACE. The sword cuts wood and stone into your slots." if build_mode else "BUILD off."

## Where the crosshair meets the blocks: the air cell just before the hit.
func _build_aim() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(player): return Vector3.INF
	var dir := -cam.global_basis.z
	var o := cam.global_position
	var prev := Vector3.INF
	var t := 0.0
	while t < Data.BUILD_REACH + o.distance_to(player.global_position):
		var p := o + dir * t
		t += 1.0
		if p.distance_to(player.global_position) < 6.0: continue
		var f := _block_field_at(p.x, p.z)
		if f == null: continue
		if f.is_solid(p.x, p.y, p.z):
			if prev == Vector3.INF: return Vector3.INF
			var pf := _block_field_at(prev.x, prev.z)
			return pf.cell_centre(prev) if pf != null else Vector3.INF
		prev = p
	return Vector3.INF

func _update_build(_dt: float) -> void:
	if build_mode and not build_ok(): build_mode = false
	if not build_mode:
		build_target = Vector3.INF
		if _build_ghost != null and is_instance_valid(_build_ghost): _build_ghost.visible = false
		return
	build_target = _build_aim()
	if _build_ghost == null or not is_instance_valid(_build_ghost):
		_build_ghost = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * Data.BLOCK_MIN * 1.01
		_build_ghost.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_build_ghost.material_override = mat
		_build_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_build_ghost)
	_build_ghost.visible = build_target != Vector3.INF
	if _build_ghost.visible:
		_build_ghost.global_position = build_target
		var m := build_mat()
		var col: Color = Data.BUILD_MAT_COLOR.get(m, Color.WHITE) if GS.build_count(m) > 0 else Color(1.0, 0.3, 0.25)
		(_build_ghost.material_override as StandardMaterial3D).albedo_color = Color(col, 0.45 + 0.15 * sin(Time.get_ticks_msec() * 0.006))

## PLACE: one block of the picked material at the target. Returns what to say.
func place_block() -> String:
	if not Data.BUILD_ON: return ""
	if not build_mode: return ""
	var m := build_mat()
	if m == "": return "That slot is empty."
	if GS.build_count(m) <= 0: return "No %s left. Cut some with the sword." % m
	if build_target == Vector3.INF: build_target = _build_aim()
	if build_target == Vector3.INF: return "Aim at the ground or a block (within %d m)." % int(Data.BUILD_REACH)
	var f := _block_field_at(build_target.x, build_target.z)
	if f == null or f.is_solid(build_target.x, build_target.y, build_target.z): return "Can't build there."
	f._edit_layer(build_target, m, true)
	GS.build_mats[m] = GS.build_count(m) - 1
	builds += 1
	Sfx.play("button", -4.0, 0.7)
	return ""

## The sword carries the mech itself (the stick can't hold it back); the walls still stop it.
func _sword_move(v: Vector3, dt: float) -> void:
	if GS.form != "mech":   # (v12.55: the ship moves in 3D)
		player.global_position += v * dt
		vel = v * 0.25
		return
	player.global_position += Vector3(v.x, 0, v.z) * dt
	vel = Vector3(v.x * 0.25, vel.y, v.z * 0.25)

var dodge_t := 0.0     # v12.55: > 0: rolling clear (shots miss you)
var boomers: Array = []   # v12.55: thrown swords in flight: {node, targets, at, hit, back, life}
var boomer_hits := 0      # (tests)

## v12.55: missiles locked on you lose you
func _shake_locks() -> void:
	for m in enemy_missiles: m["lost"] = true

## v12.55 (owner: "in the ship the side move dodges: a barrel roll, it flashes and disappears and reappears; it evades
## damage and lock-ons")
func _ship_evade(dir: float) -> void:
	_man_start("right" if dir > 0.0 else "left")
	dodge_t = Data.DODGE_TIME + 0.1
	_shake_locks()
	screen_flash = maxf(screen_flash, 0.25)
	_spark(player.global_position, Color(0.8, 0.95, 1.0), 14.0, 0.25)
	if is_instance_valid(model):
		var m := model
		get_tree().create_timer(0.08).timeout.connect(func(): if is_instance_valid(m): m.visible = false)
		get_tree().create_timer(0.08 + Data.EVADE_HIDE).timeout.connect(func():
			if is_instance_valid(m): m.visible = true
			if is_instance_valid(player): _spark(player.global_position, Color(0.8, 0.95, 1.0), 14.0, 0.25))
	Sfx.play("warp_go", -6.0, 1.5)

## v12.55 (owner: "the forward attack with a ship: a thrust forward with light that bursts through and attacks
## anything in front")
func _ship_burst(fwd: Vector3) -> void:
	_sword_start("burst", fwd, 1)
	sword_locks.clear()
	screen_flash = maxf(screen_flash, 0.2)
	Sfx.play("warp_go", -4.0, 1.2)
	message.emit("LIGHT BURST!")

## v12.55: throw the sword: through each locked target in turn (or straight out if none), then back to you
func _throw_boomer(fwd: Vector3, targets: Array) -> void:
	var nd := Node3D.new()
	nd.name = "ThrownSword"
	add_child(nd)
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var L := Data.SWORD_BLADE_LEN * (1.6 if GS.form != "mech" else 1.0) * (esc_h() / 13.0)
	bm.size = Vector3(L, 0.6, 0.6)
	core.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 0.97, 1.0)
	core.material_override = m
	nd.add_child(core)
	var glow := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(L * 1.1, 2.0, 2.0)
	glow.mesh = gb
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.albedo_color = Color(0.3, 0.75, 1.0, 0.45)
	glow.material_override = gm
	nd.add_child(glow)
	nd.global_position = player.global_position + fwd * 6.0
	var straight := player.global_position + fwd * Data.BOOMER_REACH
	boomers.append({"node": nd, "targets": targets.filter(func(e): return enemies.has(e)), "at": straight, "hit": [], "back": false, "life": Data.BOOMER_LIFE})
	Sfx.play("saber_spin", -3.0, 0.9)
	message.emit("SWORD THROWN%s" % (" at %d targets!" % targets.size() if not targets.is_empty() else "!"))

func _update_boomers(dt: float) -> void:
	for b in boomers:
		var nd: Node3D = b["node"]
		if not is_instance_valid(nd): continue
		b["life"] = float(b["life"]) - dt
		nd.rotate_y(dt * 22.0)
		var goal: Vector3
		var tl: Array = b["targets"]
		while not tl.is_empty() and not enemies.has(tl[0]): tl.pop_front()
		if b["back"] or float(b["life"]) < Data.BOOMER_LIFE * 0.35: goal = player.global_position
		elif not tl.is_empty(): goal = (tl[0]["node"] as Node3D).global_position
		else: goal = b["at"]
		var to := goal - nd.global_position
		var step := Data.BOOMER_SPEED * dt
		if to.length() <= step + 4.0:
			if b["back"] or float(b["life"]) < Data.BOOMER_LIFE * 0.35:
				b["life"] = 0.0
				Sfx.play("saber_on", -8.0, 1.3)
			elif not tl.is_empty():
				var e: Dictionary = tl.pop_front()
				_sword_hit(e)
				_sword_hit(e)
				boomer_hits += 1
				_spark(nd.global_position, Color(0.6, 0.95, 1.0), 10.0, 0.3)
			else: b["back"] = true
			if tl.is_empty() and not b["back"] and (b["targets"] as Array).is_empty() == false: b["back"] = true
		else:
			nd.global_position += to.normalized() * step
		for e in enemies:   # anything it passes through on the way
			if (b["hit"] as Array).has(e) or not is_instance_valid(e["node"]): continue
			if (e["node"] as Node3D).global_position.distance_to(nd.global_position) < float(e["def"].get("hit_r", 7.5)) + 5.0:
				(b["hit"] as Array).append(e)
				_sword_hit(e)
		if float(b["life"]) <= 0.0: nd.queue_free()
	boomers = boomers.filter(func(b): return float(b["life"]) > 0.0 and is_instance_valid(b["node"]))

var _sword_engaged := false
var _flip_speed := 0.0
var _flip_y0 := 0.0
func _sword_start(kind: String, dir: Vector3, slashes: int) -> void:
	_sword_engaged = false
	sword_kind = kind
	_sword_dir = dir
	_sword_left = slashes
	_sword_next = 0.0
	sword_t = Data.DODGE_TIME if kind == "roll" else Data.SHIP_BURST_TIME if kind == "burst" else Data.SWORD_FLIP_TIME if kind == "flip" else Data.SWORD_DASH_TIME if kind == "dash" else (Data.SWORD_SIDE_TIME if kind == "side" else (Data.SWORD_SPIN_TIME if kind == "spin" else Data.SWORD_SEEK_MAX))
	Sfx.play("saber_on", -7.0, 1.2)

## v13.158: the tap combo, one swing at a time (tap again during a swing for the next; the third is the finisher)
var _combo_i := 0
var _combo_len := 0.4
var _combo_hit := false
var _combo_queued := false
var _combo_lunge := false
var _move_f := 0.0
func _combo_start(dir: Vector3, i: int) -> void:
	_sword_start("combo", dir, 1)
	_combo_i = i
	_combo_len = Data.SWORD_COMBO_TIMES[clampi(i, 0, 2)]
	sword_t = _combo_len
	_combo_hit = false
	_combo_queued = false
	_move_f = 0.0
	# a target ahead but out of the blade's reach: lunge to it in the wind-up
	_combo_lunge = _sword_targets(dir, Data.SWORD_REACH, Data.SWORD_CONE).is_empty() and not _sword_targets(dir, Data.SWORD_REACH * Data.SWORD_LUNGE_MULT, Data.SWORD_CONE).is_empty()

## v13.158: the mech's saber in its right hand while a move plays: [hand, direction] in world space, or []
func _mech_blade() -> Array:
	if _move_kind() == "" or not (_mech_drv is RefCounted) or not _mech_last.has("blade") or not is_instance_valid(_mech_skel): return []
	var i: int = _mech_drv.idx.get("R_Hand", -1)
	if i < 0 or not _mech_skel.is_inside_tree(): return []
	var gx := _mech_skel.global_transform
	return [gx * _mech_skel.get_bone_global_pose(i).origin, (gx.basis * (_mech_drv.M * (_mech_last["blade"] as Vector3))).normalized()]

## v13.158: the moves played on the body with real clips (AnimLib): the pilot's own rig, or the mech's skeleton
var _mech_drv = null
var _mech_skel: Skeleton3D
var _mech_yaw0 := INF
var _mech_last := {}
func _move_kind() -> String:
	match sword_kind:
		"combo": return "combo%d" % _combo_i
		"flip", "backflip", "roll": return sword_kind
	return ""
func _animate_moves(dt: float) -> void:
	var k := _move_kind()
	if pilot_rig != null and is_instance_valid(pilot_rig.body):
		if k != "":
			if k == "roll":   # roll toward the side he dodges to
				var ld := player.global_basis.inverse() * _sword_dir
				pilot_rig.body.rotation.y = atan2(-ld.x, -ld.z)
			else: pilot_rig.body.rotation.y = 0.0
			pilot_rig.act(k, _move_f)
		elif pilot_rig.body.rotation.y != 0.0: pilot_rig.body.rotation.y = 0.0
		return
	if GS.form != "mech" or player_vis.is_empty() or not player_vis.get("mech", false): return
	var sk: Skeleton3D = player_vis.get("skel")
	if sk == null or not is_instance_valid(sk) or not is_instance_valid(model): return
	if k == "":
		if player_vis.get("anim_hold", false):   # back to the flight posture
			player_vis["anim_hold"] = false
			sk.reset_bone_poses()
			model.rotation.x = 0.0
			if _mech_yaw0 != INF: model.rotation.y = _mech_yaw0
			_mech_yaw0 = INF
		return
	if _mech_skel != sk or _mech_drv == null:
		_mech_skel = sk
		_mech_drv = AnimLib.Driver.new()
		if not _mech_drv.setup(sk): _mech_drv = false
	if not (_mech_drv is RefCounted): return
	player_vis["anim_hold"] = true
	var mp: Array = AnimLib.move_pose(k, _move_f)
	_mech_drv.apply(mp[0], dt, 30.0)
	_mech_last = mp[0]
	model.rotation.x = float(mp[1])
	if _mech_yaw0 == INF: _mech_yaw0 = model.rotation.y
	if k == "roll":
		var ld := player.global_basis.inverse() * _sword_dir
		model.rotation.y = _mech_yaw0 + atan2(-ld.x, -ld.z)
	else: model.rotation.y = _mech_yaw0

func _update_sword(dt: float) -> void:
	if not boomers.is_empty(): _update_boomers(dt)
	dodge_t = maxf(0.0, dodge_t - dt)
	if not is_instance_valid(player) or transform_t > 0.0 or (GS.form != "mech" and (not lane.is_empty() or warp_state == "on")):
		sword_held = false
		sword_locks.clear()
		sword_kind = ""
		_sword_prev = false
		if _blade != null and is_instance_valid(_blade): _blade.visible = false
		return
	var fwd := -player.global_basis.z
	if GS.form == "mech": fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	if sword_held and not _sword_prev:
		_sword_hold = 0.0
		_sword_lock_t = 0.0
		sword_locks.clear()
	if sword_held and sword_ready():
		_sword_hold += dt
		if _sword_hold >= Data.SWORD_HOLD:
			_sword_lock_t -= dt
			if _sword_lock_t <= 0.0 and sword_locks.size() < Data.SWORD_MAX_LOCKS:
				_sword_lock_t = Data.SWORD_LOCK_EVERY
				var cands := _sword_targets(fwd, Data.SWORD_LOCK_RANGE, Data.SWORD_LOCK_CONE)
				cands.sort_custom(func(a, b): return player.global_position.distance_to(a["node"].global_position) < player.global_position.distance_to(b["node"].global_position))
				if not cands.is_empty():
					var least: Dictionary = cands[0]   # spread the locks: the target locked the fewest times
					for c in cands:
						if sword_locks.count(c) < sword_locks.count(least): least = c
					sword_locks.append(least)
					Sfx.play("button", -6.0, 1.6 + 0.08 * sword_locks.size())
	if not sword_held and _sword_prev and sword_kind == "combo" and _sword_hold < Data.SWORD_HOLD:
		_combo_queued = true   # v13.158: a tap during a swing chains the next one
		_sword_prev = sword_held
		if sword_kind != "": _sword_step(dt, fwd)
		_animate_moves(dt)
		_update_blade(dt)
		return
	if not sword_held and _sword_prev and sword_ready():   # let go
		var right := player.global_basis.x
		right.y = 0.0
		right = right.normalized()
		var sidev := absf(move.x) > 0.45 and absf(move.x) >= absf(move.y)
		if _sword_hold >= Data.SWORD_HOLD:
			# v12.55 (owner: "hold and charge your sword and throw it out like a boomerang; lock on 3 targets; it hits all
			# 3 and comes back ... the mech and the ship too"): the locked targets in turn, then back to you
			_throw_boomer(fwd, sword_locks.duplicate())
			sword_locks.clear()
		elif GS.form != "mech":
			if sidev: _ship_evade(signf(move.x))   # v12.55 (owner): the ship rolls aside, flashes out and back: it shakes off fire and locks
			else: _ship_burst(fwd)                  # (owner): a thrust forward wrapped in light that bursts through what's in front
		elif sidev:
			_sword_start("roll", right * signf(move.x), 0)   # v12.55 (owner): a dodging roll to that side
			dodge_t = Data.DODGE_TIME
			_shake_locks()
		elif move.y >= 0.45 or _test_run or rush_state == "on" or (speed_k >= 1.0 and Vector2(vel.x, vel.z).length() > 20.0):   # (v13.72: and in the rush)
			# v12.51 (owner: "the sword attack is fast and goes too far; it should be a somersault jump attack, and you
			# can do it in the speed run"): holding forward, a forward flip over a short hop, the blade landing at the end
			_sword_start("flip", fwd, 1)
			_flip_speed = maxf(Data.SWORD_FLIP_DIST / Data.SWORD_FLIP_TIME, Vector2(vel.x, vel.z).length())
			_flip_y0 = player.global_position.y
			Sfx.play("whoosh", -6.0, 1.3)
		elif move.y <= -0.45:
			# v13.158 (owner: "hold back and sword: a back flip attack"): a backflip away, the blade sweeping the front
			_sword_start("backflip", fwd, 1)
			_flip_speed = Data.SWORD_BACKFLIP_DIST / Data.SWORD_FLIP_TIME
			_flip_y0 = player.global_position.y
			Sfx.play("whoosh", -6.0, 1.15)
		else:
			_combo_start(fwd, 0)   # v13.158 (owner: "a combo attack when you tap sword, like in Chronicle Clash")
	_sword_prev = sword_held
	if sword_kind != "": _sword_step(dt, fwd)
	_animate_moves(dt)
	if not sword_kind in ["flip", "roll", "backflip", "combo"]:   # v13.69 (owner: "my character is upside down ... when I did a flip it got stuck in that pose"): a flip or roll cut short (another move, a wall, a room change) never leaves the body turned
		var up_body: Node3D = pilot_rig.body if pilot_rig != null and is_instance_valid(pilot_rig.body) else null
		if up_body != null and (up_body.rotation.x != 0.0 or up_body.rotation.z != 0.0 or up_body.rotation.y != 0.0):
			up_body.rotation.x = 0.0
			up_body.rotation.y = 0.0
			up_body.rotation.z = 0.0
	_update_blade(dt)

func _sword_step(dt: float, fwd: Vector3) -> void:
	sword_t -= dt
	_sword_next -= dt
	match sword_kind:
		"dash":   # dash until something is in reach ahead, then stop on it and land the combo
			var near := _sword_targets(_sword_dir, Data.SWORD_REACH, Data.SWORD_CONE)
			if not _sword_engaged and not near.is_empty():
				_sword_engaged = true
				_sword_next = 0.0
				sword_t = Data.SWORD_COMBO * Data.SWORD_COMBO_GAP + 0.1
			if not _sword_engaged:
				_sword_move(_sword_dir * Data.SWORD_DASH_SPEED, dt)
				if _sword_next <= 0.0:   # the blade swinging as he charges
					_sword_next = 0.15
					_sword_slash_fx(_sword_dir, Data.SWORD_REACH * 0.7)
			elif _sword_next <= 0.0 and _sword_left > 0:
				vel = Vector3(0, vel.y, 0)
				_sword_left -= 1
				_sword_next = Data.SWORD_COMBO_GAP
				_sword_slash_fx(_sword_dir, Data.SWORD_REACH)
				for e in near: _sword_hit(e)
		"flip":
			var f := clampf(1.0 - sword_t / Data.SWORD_FLIP_TIME, 0.0, 1.0)
			_sword_move(_sword_dir * _flip_speed, dt)
			var base_y := _flip_y0
			if boarding: base_y = Boarding.floor_at(player.global_position) + 6.0
			player.global_position.y = base_y + 4.0 * Data.SWORD_FLIP_HEIGHT * f * (1.0 - f)
			vel.y = 0.0
			var spin: Node3D = pilot_rig.body if pilot_rig != null and is_instance_valid(pilot_rig.body) else model
			_move_f = f   # v13.158: a real tucked somersault (_animate_moves), the pilot's and the mech's
			if _sword_next <= 0.0 and f > 0.45 and _sword_left > 0:   # the blade over the top
				_sword_left -= 1
				_sword_next = 99.0
				_sword_slash_fx(_sword_dir, Data.SWORD_REACH)
			if sword_t <= 0.0:   # landing: the heavy slash
				if is_instance_valid(spin): spin.rotation.x = 0.0
				player.global_position.y = base_y
				_sword_slash_fx(_sword_dir, Data.SWORD_REACH * 1.2)
				Sfx.play("saber_hit", -4.0, 0.9)
				hit_shake = maxf(hit_shake, 0.4)
				for e in _sword_targets(_sword_dir, Data.SWORD_REACH * 1.4, -0.2):
					_sword_hit(e)
					_sword_hit(e)
				vel = Vector3(_sword_dir.x * _flip_speed * 0.3, 0, _sword_dir.z * _flip_speed * 0.3)
		"backflip":   # v13.158: back over a short hop, the blade sweeping in front as he lands
			var fb := clampf(1.0 - sword_t / Data.SWORD_FLIP_TIME, 0.0, 1.0)
			_move_f = fb
			_sword_move(-_sword_dir * _flip_speed, dt)
			var by := _flip_y0
			if boarding: by = Boarding.floor_at(player.global_position) + 6.0
			player.global_position.y = by + 4.0 * Data.SWORD_FLIP_HEIGHT * 0.8 * fb * (1.0 - fb)
			vel.y = 0.0
			if sword_t <= 0.0:
				player.global_position.y = by
				_sword_slash_fx(_sword_dir, Data.SWORD_REACH * 1.2)
				Sfx.play("saber_hit", -4.0, 1.0)
				for e in _sword_targets(_sword_dir, Data.SWORD_REACH * 1.5, -0.2):
					_sword_hit(e)
					_sword_hit(e)
				vel = Vector3(0, 0, 0)
		"combo":   # v13.158: one swing of the tap combo (the third is the finisher); the hit lands half way through
			var fc := clampf(1.0 - sword_t / maxf(0.01, _combo_len), 0.0, 1.0)
			_move_f = fc
			if _combo_lunge and fc < 0.5:   # closing in on a target just out of reach
				if _sword_targets(_sword_dir, Data.SWORD_REACH * 0.8, Data.SWORD_CONE).is_empty(): _sword_move(_sword_dir * Data.SWORD_DASH_SPEED, dt)
				else: _combo_lunge = false
			else:
				vel = Vector3(0, vel.y, 0)
			if not _combo_hit and fc >= 0.5:
				_combo_hit = true
				var fin := _combo_i == 2
				_sword_slash_fx(_sword_dir, Data.SWORD_REACH * (1.25 if fin else 1.0))
				for e in _sword_targets(_sword_dir, Data.SWORD_REACH * (1.35 if fin else 1.0), Data.SWORD_CONE if not fin else -0.2):
					_sword_hit(e)
					if fin: _sword_hit(e)
				if fin: hit_shake = maxf(hit_shake, 0.3)
			if sword_t <= 0.0 and _combo_queued and _combo_i < 2:
				_combo_start(_sword_dir, _combo_i + 1)
		"roll":   # v12.55: the dodging roll (no blade: you can't be hit while it lasts)
			var fr := clampf(1.0 - sword_t / Data.DODGE_TIME, 0.0, 1.0)
			_sword_move(_sword_dir * (Data.DODGE_DIST / Data.DODGE_TIME) * (1.4 - fr * 0.8), dt)
			var spin2: Node3D = pilot_rig.body if pilot_rig != null and is_instance_valid(pilot_rig.body) else model
			_move_f = fr   # v13.157/158: a real dive-roll toward the side (pilot and mech: _animate_moves)
		"burst":   # v12.55: the ship's light thrust: it bursts through what's in front
			_sword_move(_sword_dir * Data.SHIP_BURST_SPEED, dt)
			if _rng.randf() < 0.8: _spark(player.global_position - _sword_dir * 6.0 + Vector3(_rng.randfn(0, 2), _rng.randfn(0, 2), _rng.randfn(0, 2)), Color(0.75, 0.95, 1.0), 4.5, 0.3)
			for e in _sword_targets(_sword_dir, Data.SWORD_REACH * 1.8, 0.3):
				if not sword_locks.has(e):   # (each one once)
					sword_locks.append(e)
					_sword_hit(e)
					_sword_hit(e)
			if sword_t <= 0.0: sword_locks.clear()
		"side":
			_sword_move(_sword_dir * Data.SWORD_SIDE_SPEED, dt)
			if _sword_next <= 0.0 and _sword_left > 0:
				_sword_left -= 1
				_sword_next = 99.0
				_sword_slash_fx(_sword_dir, Data.SWORD_REACH)
				for e in _sword_targets(_sword_dir, Data.SWORD_REACH, 0.0): _sword_hit(e)
		"spin":
			vel = vel * maxf(0.0, 1.0 - dt * 6.0)
			if _sword_next <= 0.0 and _sword_left > 0:
				_sword_left -= 1
				_sword_next = Data.SWORD_SPIN_TIME / float(Data.SWORD_SPIN_HITS)
				_sword_slash_fx(fwd, Data.SWORD_REACH)
				Sfx.play("saber_spin", -6.0)
				for e in _sword_targets(fwd, Data.SWORD_REACH * 1.2, -2.0): _sword_hit(e)
		"seek":
			while not sword_locks.is_empty() and not enemies.has(sword_locks[0]): sword_locks.pop_front()
			if sword_locks.is_empty() or sword_t <= 0.0:
				sword_locks.clear()
				sword_t = 0.0
			elif _sword_next <= 0.0:
				var e: Dictionary = sword_locks[0]
				var to: Vector3 = (e["node"] as Node3D).global_position - player.global_position
				var r := float((e["def"] as Dictionary).get("hit_r", 7.5))
				if to.length() <= Data.SWORD_REACH + r:
					vel = Vector3(0, vel.y, 0)
					Sfx.play("saber_spin", -5.0, randf_range(0.95, 1.1))
					_sword_slash_fx(Vector3(to.x, 0, to.z).normalized() if Vector3(to.x, 0, to.z).length() > 0.1 else fwd, Data.SWORD_REACH)
					_sword_hit(e)
					sword_locks.pop_front()
					_sword_next = Data.SWORD_SEEK_GAP
				else:
					_sword_dir = Vector3(to.x, 0, to.z).normalized()
					_sword_move(_sword_dir * Data.SWORD_DASH_SPEED, dt)
					_face(_sword_dir)
	if sword_t <= 0.0:
		sword_kind = ""
		sword_locks.clear()
		vel *= 0.35

## The saber: a glowing blade in the mech's right hand while it is used (or while you hold the button), swung round.
func _update_blade(dt: float) -> void:
	var on := GS.form == "mech" and (sword_kind != "" and sword_kind != "roll" or sword_held)
	if not on:
		if _blade != null and is_instance_valid(_blade): _blade.visible = false
		return
	if _blade == null or not is_instance_valid(_blade):
		_blade = Node3D.new()
		_blade.name = "Saber"
		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.26
		cm.height = Data.SWORD_BLADE_LEN
		core.mesh = cm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.92, 0.98, 1.0)
		core.material_override = m
		core.rotation = Vector3(-PI * 0.5, 0, 0)
		core.position = Vector3(0, 0, -Data.SWORD_BLADE_LEN * 0.5 - 1.0)
		_blade.add_child(core)
		var glow := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 0.6
		gm.bottom_radius = 0.7
		gm.height = Data.SWORD_BLADE_LEN + 0.6
		glow.mesh = gm
		var g := StandardMaterial3D.new()
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		g.albedo_color = Color(0.3, 0.75, 1.0, 0.45)
		glow.material_override = g
		glow.rotation = core.rotation
		glow.position = core.position
		_blade.add_child(glow)
		for c in _blade.get_children(): (c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.add_child(_blade)
	_blade.visible = true
	_blade.position = Vector3(Data.SWORD_HAND.x, Data.SWORD_HAND.y, Data.SWORD_HAND.z)
	var bw: Array = pilot_rig.blade_world() if pilot_rig != null else _mech_blade()
	if bw.size() == 2 and (bw[1] as Vector3).length() > 0.5:   # v13.158: in his hand, pointing where the swing points
		var d: Vector3 = bw[1]
		var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		_blade.global_transform = Transform3D(Basis.looking_at(d, up), (bw[0] as Vector3) + d * 1.0)
		return
	match sword_kind:
		"spin", "seek": _blade_spin += dt * 22.0
		"dash": _blade_spin = sin(Time.get_ticks_msec() * 0.03) * 1.3
		"side": _blade_spin = (PI * 0.5 if move.x < 0 else -PI * 0.5) * 0.9
		_: _blade_spin = lerpf(_blade_spin, 0.35, dt * 8.0)   # held: blade out, ready
	_blade.rotation = Vector3(-0.15, _blade_spin, 0)

## v12.34 (owner: boarding levels "all black" on the phone): in the web build the level built in one go drew nothing at
## all (not even your ship) until its parts were hidden and shown again; so after building, every part is switched off
## and back on over the next frames.
## v12.44 (owner: "after I push ALARM it's black"): found by bisecting the level in a real web build: WebGL drew NOTHING
## at all once the scene held about 1,000 separate pieces (a battleship / station deck has ~1,300 boxes; a facility
## ~780 drew fine). So the level's still boxes are merged into one mesh per material (the doors that slide, the exit
## lights and anything not a plain box stay separate). Phones also draw it far faster.
var merged_level := 0
func _merge_static(root: Node3D, built: Dictionary) -> int:
	var keep := {}
	for d in built.get("doors", []):
		for pn in (d as Dictionary).get("panels", []): keep[pn] = true
	var path: Node = built.get("path")
	var groups := {}   # material -> [MeshInstance3D]
	for c in root.get_children():
		if not (c is MeshInstance3D) or keep.has(c) or c == path or c.get_child_count() > 0: continue
		var mi := c as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.material_override == null: continue
		if mi.is_queued_for_deletion(): continue   # v13.548: a piece the build already dropped (the v2 rooms' bare walls: their stair-stepped slabs came back merged, the owner's "ripples")
		var key = mi.material_override
		if Boarding.STACKED:   # v13.188: one merged mesh per material PER DECK (a ship / station with floors draws only your deck)
			key = [mi.material_override, Boarding.deck_of_piece((mi.global_transform * mi.get_aabb()).get_center().y if mi.is_inside_tree() else mi.position.y)]
			if _streams() and mi.has_meta("room"): key.append(str(mi.get_meta("room")))   # v13.233: a station merges per ROOM (drawn only near you)
		if not groups.has(key): groups[key] = []
		groups[key].append(mi)
	var gone := 0
	for mat in groups:
		var list: Array = groups[mat]
		if list.size() < 2: continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var one := MeshInstance3D.new()
		one.name = "Merged"
		one.mesh = st.commit()
		one.material_override = mat[0] if mat is Array else mat
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mat is Array and (mat as Array).size() > 2: one.set_meta("room", mat[2])
		root.add_child(one)
		for mi: MeshInstance3D in list:
			root.remove_child(mi)
			mi.queue_free()
			gone += 1
	return gone

## v12.35 (owner: still black on the phone): a level has ~120 ceiling lamps; on the web (WebGL) that many lights at once
## stopped the whole 3D view drawing. Only the Data.LEVEL_LIGHTS nearest you are switched on (re-picked twice a second);
## the rest of the room is lit by the ambient floor of light and your own lamp.
var _level_lights: Array = []
var _cap_t := 0.0
func _cap_lights(now := false) -> void:
	if _level_lights.is_empty() or not is_instance_valid(player): return
	if not now:
		_cap_t -= get_process_delta_time()
		if _cap_t > 0.0: return
	_cap_t = 0.5
	var p := player.global_position
	var ls: Array = _level_lights.filter(func(l): return is_instance_valid(l))
	ls.sort_custom(func(a, b): return (a as Node3D).global_position.distance_squared_to(p) < (b as Node3D).global_position.distance_squared_to(p))
	for i in ls.size(): (ls[i] as Light3D).visible = i < Data.LEVEL_LIGHTS
	lights_on = mini(ls.size(), Data.LEVEL_LIGHTS)
var lights_on := 0

func _reshow(root: Node3D) -> void:
	await get_tree().process_frame
	if not is_instance_valid(root): return
	var ms: Array = root.find_children("*", "GeometryInstance3D", true, false).filter(func(m): return (m as VisualInstance3D).visible)   # (v13.131: what was hidden stays hidden, e.g. Evee's waypoint)
	for m in ms: (m as VisualInstance3D).visible = false
	await get_tree().process_frame
	if not is_instance_valid(root): return
	for m in ms: if is_instance_valid(m): (m as VisualInstance3D).visible = true
	reshown += 1
var reshown := 0

## v12.32 (owner: "if I'm in a dark area, activating my shield can light up the area around me ... my sword is also a
## source of light ... if things catch on fire I could light those areas ... never a situation where I'm in a pitch black
## area"): a lamp on you (always a little light inside a ship or on a world; bright and blue with the shield up; a flash
## when the sword swings or hits), lights on your own laser bolts, and lights on the fires nearest you.
var lamp_flash := 0.0
var lamp: OmniLight3D
var _bolt_lights := 0
var _fire_lights: Array = []
var _fire_t := 0.0
func lamp_energy() -> float:
	return lamp.light_energy if is_instance_valid(lamp) else 0.0

func _update_lamp(dt: float) -> void:
	if not is_instance_valid(player): return
	if not is_instance_valid(lamp):
		lamp = OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.shadow_enabled = false
		player.add_child(lamp)
	lamp_flash = maxf(0.0, lamp_flash - dt * 3.5)
	var dark := boarding or surface_mode
	var shield_on := laser_shield or shield_cd > Data.SHIELD_BOOST_COOLDOWN - 1.5
	var base: float = (Data.LAMP_BOARD if boarding else Data.LAMP_SURFACE) if dark else 0.0
	var e: float = base + (Data.LAMP_SHIELD if shield_on and dark else 0.0) + lamp_flash * Data.LAMP_FLASH * (1.0 if dark else 0.4)
	var col := Color(1.0, 0.92, 0.8)
	if shield_on: col = Color(0.55, 0.8, 1.0)
	if lamp_flash > 0.05: col = col.lerp(Color(0.5, 0.95, 1.0), clampf(lamp_flash, 0.0, 1.0) * (0.7 + 0.3 * randf()))
	lamp.light_color = col
	lamp.light_energy = e
	lamp.omni_range = Data.LAMP_RANGE * (1.4 if shield_on else 1.0)
	lamp.position = Vector3(0, Data.LAMP_UP, 0)
	lamp.visible = e > 0.01
	# fires: lights on the burning blocks nearest you (a few, moved every 0.3 s)
	_fire_t -= dt
	if _fire_t > 0.0: return
	_fire_t = 0.3
	var spots: Array = []
	var f := _block_field_at(player.global_position.x, player.global_position.z) if surface_mode else null
	if f != null and not f.burning.is_empty():
		var pp := player.global_position
		for key in f.burning:
			var c: int = (key as Vector2i).x
			var k: int = (key as Vector2i).y
			var p := f.to_global(Vector3(f.x0 + (c % f.n + 0.5) * Data.BLOCK_MIN, f._ly(k) - Data.BLOCK_MIN * 0.5, f.z0 + (c / f.n + 0.5) * Data.BLOCK_MIN))
			spots.append([p.distance_squared_to(pp), p])
		spots.sort_custom(func(a, b): return a[0] < b[0])
	for i in Data.LAMP_FIRES:
		if i >= _fire_lights.size():
			var fl := OmniLight3D.new()
			fl.light_color = Color(1.0, 0.55, 0.2)
			fl.omni_range = Data.LAMP_FIRE_RANGE
			fl.shadow_enabled = false
			add_child(fl)
			_fire_lights.append(fl)
		var l: OmniLight3D = _fire_lights[i]
		if not is_instance_valid(l): continue
		l.visible = i < spots.size()
		if l.visible:
			l.global_position = spots[i][1]
			l.light_energy = Data.LAMP_FIRE_ENERGY * randf_range(0.75, 1.15)

func _collisions(dt: float) -> void:
	sidestep_t = maxf(0.0, sidestep_t - dt)
	_update_laser_shield(dt)
	_update_ram_shield(dt)   # v13.75
	_update_lamp(dt)
	if on_foot or escape_pilot: _foot_speed(dt)
	if not ghosts.is_empty(): _update_ghosts(dt)
	if boarding: _cap_lights()
	if pilot_rig != null and is_instance_valid(model): pilot_rig.pose(dt, Vector2(vel.x, vel.z).length(), Data.BOARD_MAX_SPEED)
	_update_sword(dt)
	_update_build(dt)
	sidestep_cd = maxf(0.0, sidestep_cd - dt)
	if not lane.is_empty() or formation_on(): return   # nothing is solid while the lane carries you (v13.164: or you fly in formation)
	collide_grace = maxf(0.0, collide_grace - dt)
	var p := player.global_position
	in_belt = in_belt_region(p)
	if in_belt and not asteroids.is_empty():   # v1.7x: bump off the blocks themselves
		for ast in asteroids:
			if p.distance_to(ast.global_position) > float(ast.radius) + 4.0: continue
			var push: Vector3 = ast.push_out(p, 3.5)
			if push == Vector3.ZERO: continue
			var nrm := push.normalized()
			player.global_position += push
			collision_damage("asteroid", vel.dot(-nrm), player.global_position - nrm * 3.5)
			vel = vel - nrm * vel.dot(nrm) * 1.6
			p = player.global_position
	if in_belt and not field_rocks.is_empty():   # v8.9: the field's scenery rocks are solid too
		for fr in field_rocks:
			var fd: float = p.distance_to(fr[0])
			var frr: float = float(fr[1]) * 0.8 + 3.5
			if fd < frr:
				var fn: Vector3 = (p - (fr[0] as Vector3)).normalized()
				player.global_position = (fr[0] as Vector3) + fn * frr
				collision_damage("asteroid", vel.dot(-fn), player.global_position - fn * 3.5)
				vel = vel - fn * vel.dot(fn) * 1.6
				p = player.global_position
	if in_belt and asteroids.is_empty():
		for r in rocks:
			var d: float = p.distance_to(r[0])
			var rr: float = r[1] + 3.5
			if d < rr:
				var n: Vector3 = (p - r[0]).normalized()
				player.global_position = r[0] + n * rr
				collision_damage("asteroid", vel.dot(-n), player.global_position - n * 3.5)   # Job L
				vel = vel - n * vel.dot(n) * 1.6
	var solid: Array = [station, planet]
	solid.append_array(extras)        # placeholder planets and stations are solid too
	for body: Node3D in solid:
		if surface_mode: break
		if body == station and not station.visible: continue   # (v12.3: a hidden hub is not there)
		var rad: float = body.get_meta("radius")
		var hitr := rad + (6.0 if body == planet else 10.0)
		var d2 := player.global_position.distance_to(body.global_position)
		if body == planet:
			# warp near a planet is deadly: warn inside 1.8x the outer atmosphere, destroy at the atmosphere line
			var outer := rad * Data.ATMO_OUTER
			planet_hazard = 0
			if warp_state == "on" and d2 < outer * 1.8 and (autopilot == null or d2 < outer * 1.05):   # (v8.9: the autopilot brakes and drops out itself)
				planet_hazard = 1
				if d2 < outer and controls:
					planet_hazard = 2
					message.emit("Warp impact with planetary mass!")
					_explode(player.global_position)
					_spark(player.global_position, Color(1, 1, 1), 60.0, 0.6)
					controls = false
					drop_warp()
					_die()
					continue
		if body != planet and body != station and bool((body.get_meta("info", {}) as Dictionary).get("gas_giant", false)) and d2 < rad * 1.6:   # v12.66: no way down through a gas giant
			if not _gas_warned.has(body):
				_gas_warned[body] = true
				var gi: Dictionary = body.get_meta("info")
				message.emit("%s is a gas giant: no landing, its atmosphere would crush the ship. Dock on its moon, %s." % [body.name, str(gi.get("moon_name", "its moon"))])
		if body != planet and body != station and Surface.has_surface(str(body.get_meta("info").get("id", ""))):
			# v1.4l: every catalog planet has a surface too. Fly into it (not at warp) to go down.
			if d2 < rad * Data.ATMO_INNER + 10.0 and controls and not entering and warp_state == "off":
				entering = true
				message.emit("Entering the atmosphere of %s." % body.name)
				atmosphere_entered.emit(body)
			continue
		if body == planet and Surface.has_surface(planet.get_meta("info")["id"]):
			# planets with a surface are not solid. Outer atmosphere: haze, glow, rumble and the planet pack starts
			# coming. Inner entry sphere (forgiving, any direction): commits to the surface.
			var outer2 := rad * Data.ATMO_OUTER
			var inner := rad * Data.ATMO_INNER
			atmo_depth = clampf((outer2 - d2) / (outer2 - inner), 0.0, 1.0) if warp_state == "off" else 0.0
			if atmo_depth > 0.0: atmo_color = _sky_color_of(body)
			if atmo_depth > 0.0:
				Packs.request("planets")
				if not _atmo_rumbled:
					_atmo_rumbled = true
					Sfx.play("atmo", -10.0, 0.8)
					message.emit("Entering upper atmosphere of %s." % planet.name)
				hit_shake = maxf(hit_shake, atmo_depth * 0.18)
			elif d2 > outer2 * 1.1: _atmo_rumbled = false
			if d2 < inner and controls and not entering and warp_state == "off":
				entering = true
				atmosphere_entered.emit(planet)
			continue
		if body.has_meta("box_aabb") and is_instance_valid(body.get_meta("box_holder", null)):   # v1.9q: the model's own box
			_bump_box(body)
			continue
		if d2 < hitr:
			var n2 := (player.global_position - body.global_position).normalized()
			player.global_position = body.global_position + n2 * hitr
			collision_damage("station" if (body == station or not body.get_meta("info", {}).has("palette")) else "ground", -vel.dot(n2))   # Job L (a planet without a surface is ground)
			vel = vel - n2 * vel.dot(n2) * 1.5
	_bump_ships()   # v11.37
	_nebula_depth(p)   # v1.9s: every cloud in the system

var lane_look := Vector2.ZERO   # v12.62: the chase camera swung round the ship in a lane (yaw, pitch)
var look := Vector2.ZERO   # cockpit free-look (-1..1): the pilot's head turns toward where you steer
const LOOK_YAW := 0.5      # radians at full look left/right
const LOOK_PITCH := 0.22   # radians at full look up/down (less: you shouldn't see past the canopy art)

var cam_sway := Vector2.ZERO   # v10.4: (side, up) the chase camera trails the ship's sliding moves by (m, ship axes)
## v13.220 (owner: "I blow up the generator and I leave, I want to see a cutscene of that ship blowing up, and my ship
## flying out ... it's just going to be a camera because people are going to have different ships"): the escape film is
## the game camera on the real scene: the ship you sabotaged going up in a chain of blasts and one big one, and your own
## ship (whatever you fly) blasting clear of it.
var esc_film := {}   # {t, ship, at, r, away, side}
signal escape_film_done
func start_escape_film(ship: Node3D) -> void:
	var at: Vector3 = ship.global_position
	var r := float(ship.get_meta("radius", 200.0))
	var yaw := ship.rotation.y
	var away := Vector3(sin(yaw + 1.2), 0.12, cos(yaw + 1.2)).normalized()
	var side := away.cross(Vector3.UP).normalized()
	esc_film = {"t": 0.0, "ship": ship, "at": at, "r": r, "away": away, "side": side, "boom": false}
	_ship_fog_want = Data.NEBULA_FILM_FOG   # v13.238: thin the cloud at once (not over a second)
	ship_fog_k = Data.NEBULA_FILM_FOG
	_fogc_t = 0.0
	player.global_position = at + away * r * 0.55
	SpaceSystem.face(player, away)
	yaw = player.rotation.y
	pitch = player.rotation.x
	vel = Vector3.ZERO
	controls = false
	var nb := Data.ESCAPE_FILM_BLASTS
	for k in nb:   # the chain of blasts running across the hull, faster and bigger toward the end
		var f := float(k) / float(nb - 1)
		var o := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)) * r * 0.55
		blast_pending.append({"t": 0.3 + (Data.ESCAPE_FILM_RAYS_AT - 0.4) * pow(f, 0.8), "at": at + o, "size": r * lerpf(0.3, 0.75, f)})

## v13.241 (owner: "a different explosion, like a mushroom cloud explosion when you destroy the base; use similar
## effects"): the base you blew goes up as a mushroom cloud: the flash and the fireball on the ground, a column of fire
## rising, the cap rolling out at the top, a shock ring racing out over the ground and a ring round the cap; the camera
## holds well back and tilts up with it. The same pieces as the ship finale (_blast, _film_fx, the blast queue).
var nuke_film := {}   # {t, at, r, view, flash, rings}
signal nuke_film_done
var nuke_films := 0   # (checks)
func start_nuke_film(at: Vector3, r: float) -> void:
	var d := Vector3(player.global_position.x - at.x, 0, player.global_position.z - at.z)
	d = d.normalized() if d.length() > 1.0 else Vector3(0, 0, 1)
	var view := at + d * r * Data.NUKE_FILM_BACK + Vector3.UP * r * 1.2
	nuke_film = {"t": 0.0, "at": at, "r": r, "view": view, "d": d, "boom": false, "puffs": []}
	nuke_films += 1
	player.global_position = view
	player.visible = false   # (the camera is where your ship is)
	SpaceSystem.face(player, at - view)
	yaw = player.rotation.y
	pitch = player.rotation.x
	vel = Vector3.ZERO
	controls = false
	var H := r * Data.NUKE_FILM_HEIGHT
	var S := Data.NUKE_FILM_S
	# the cloud itself: solid puffs (fire turning to smoke) - the glow sparks wash out against a day sky
	var ball := QuadMesh.new()   # (soft smoke puffs facing the camera: the clouds' own puff picture, not balls)
	ball.size = Vector2(2.4, 2.4)
	var mk := func(born: float, from: Vector3, to: Vector3, rad: float, life: float) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true   # (a facing quad drops its scale without this)
		m.albedo_texture = SpaceSystem.puff_texture()
		m.albedo_color = Color(1.0, 0.6, 0.2, 0.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		(nuke_film["puffs"] as Array).append({"n": mi, "born": born, "from": from, "to": to, "rad": rad, "life": life, "ph": _rng.randf() * TAU})
	var Hc := r * Data.NUKE_FILM_HEIGHT
	var Sc := Data.NUKE_FILM_S
	for i in 22:   # the stem: puffs rising one over another, a little ragged
		var f := float(i) / 21.0
		var o := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1, 1)) * r * 0.18
		mk.call(0.2 + f * Sc * 0.3, at + o, at + Vector3(0, Hc * f, 0) + o, r * lerpf(0.65, 0.5, f) * _rng.randf_range(0.85, 1.15), Sc)
	for i in 28:   # the cap: a ring rolling out at the top, two layers
		var a := TAU * float(i) / 14.0 + (0.22 if i >= 14 else 0.0)
		var cr := r * (1.55 if i < 14 else 1.0) * _rng.randf_range(0.9, 1.1)
		var cy := Hc + (r * 0.1 if i < 14 else r * 0.55) + r * 0.15 * sin(a * 3.0)
		mk.call(Sc * 0.28 + float(i % 5) * 0.1, at + Vector3(0, Hc * 0.85, 0), at + Vector3(cos(a) * cr, cy, sin(a) * cr), r * 0.8 * _rng.randf_range(0.85, 1.15), Sc)
	for i in 8:   # its dome
		var o2 := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1), _rng.randf_range(-1, 1)) * r * 0.55
		mk.call(Sc * 0.3 + i * 0.08, at + Vector3(0, Hc * 0.8, 0), at + Vector3(0, Hc + r * 0.7, 0) + o2, r * 1.0, Sc)
	for i in 12:   # the dust skirt round its foot, low and wide
		var a2 := TAU * float(i) / 12.0
		mk.call(0.1 + _rng.randf() * 0.4, at, at + Vector3(cos(a2) * r * 1.6, r * 0.12, sin(a2) * r * 1.6), r * 0.5, Sc)
	for k in 14:   # the skirt: fire and dust rolling out along the ground
		var a := TAU * float(k) / 14.0
		for st in 3:
			var f := float(st) / 2.0
			blast_pending.append({"t": 0.15 + f * 0.9, "at": at + Vector3(cos(a), 0.05, sin(a)) * r * lerpf(0.6, 2.4, f), "size": r * lerpf(0.55, 0.3, f), "fire": true, "full": st == 0 and k % 3 == 0})
	var nst := 16
	for st in nst:   # the column: fire rising, faster at first
		var f := float(st) / float(nst - 1)
		var y := H * (1.0 - pow(1.0 - f, 1.6))
		for j in 3:
			var o := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * r * 0.35
			blast_pending.append({"t": 0.3 + f * S * 0.4, "at": at + Vector3(0, y, 0) + o, "size": r * lerpf(0.75, 0.5, f), "fire": true, "full": j == 0 and st % 4 == 0})
	for st in 5:   # the cap: a ring of fire rolling out and over at the top
		var f := float(st) / 4.0
		var cr := r * lerpf(0.9, 2.4, f)
		var na := 10 + st * 3
		for k in na:
			var a := TAU * (float(k) + 0.5 * float(st % 2)) / float(na)
			var roll := sin(a * 3.0 + f * 4.0) * r * 0.35
			blast_pending.append({"t": S * 0.32 + f * S * 0.3, "at": at + Vector3(cos(a) * cr, H + r * 0.5 * f + roll, sin(a) * cr), "size": r * lerpf(0.8, 0.55, f), "fire": true, "full": k % 5 == 0 and st < 3})
		blast_pending.append({"t": S * 0.32 + f * S * 0.3, "at": at + Vector3(0, H + r * 0.4, 0), "size": r * 1.1, "fire": true, "full": true})

func _nuke_film(dt: float) -> void:
	var F := nuke_film
	F["t"] = float(F["t"]) + dt
	var t := float(F["t"])
	var at: Vector3 = F["at"]
	var r := float(F["r"])
	var H := r * Data.NUKE_FILM_HEIGHT
	var S := Data.NUKE_FILM_S
	if not bool(F["boom"]):
		F["boom"] = true
		_blast(at, [r * 2.4, 40, 60, 8, 0.2])
		_burst_fx(at, r * 2.2, 3.0)
		hit_shake = 1.5
		Sfx.play("explosion", 3.0, 0.4)
		Sfx.play("explosion", 0.0, 0.6)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		F["flash"] = _film_fx(ball, Color(1.0, 0.6, 0.22), 0)
		(F["flash"] as Node3D).global_position = at
		var disc := PlaneMesh.new()
		disc.size = Vector2(2.0, 2.0)
		var g := _film_fx(disc, Color(1.0, 0.55, 0.2), 2, 0.12)   # the shock ring over the ground
		g.global_position = at + Vector3(0, 2.0, 0)
		var c := _film_fx(disc, Color(1.0, 0.85, 0.6), 2, 0.08)   # the ring round the cap
		c.global_position = at + Vector3(0, H, 0)
		F["rings"] = [g, c]
	var fl = F.get("flash", null)
	if is_instance_valid(fl):
		var q := clampf(t / 1.6, 0.0, 1.0)
		(fl as Node3D).scale = Vector3.ONE * r * lerpf(0.4, 2.2, sqrt(q))
		(fl as Node3D).global_position = at + Vector3(0, r * 0.6 * q, 0)
		((fl as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - q)
		if q >= 1.0: (fl as Node).queue_free()
	var rings: Array = F.get("rings", [])
	for i in rings.size():
		var rg = rings[i]
		if not is_instance_valid(rg): continue
		var t0 := 0.2 if i == 0 else S * 0.35
		var life := 3.6 if i == 0 else 3.0
		var q2 := clampf((t - t0) / life, 0.0, 1.0)
		var rad := r * (lerpf(1.0, Data.NUKE_FILM_RING, 1.0 - pow(1.0 - q2, 2.2)) if i == 0 else lerpf(1.5, 5.0, 1.0 - pow(1.0 - q2, 2.0)))
		(rg as Node3D).global_basis = Basis.from_scale(Vector3(rad, 1.0, rad))
		if i == 1: (rg as Node3D).global_position = at + Vector3(0, H + r * 0.3 * q2, 0)
		((rg as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade", (1.0 - q2) * (1.0 if t >= t0 else 0.0))
		if q2 >= 1.0: (rg as Node).queue_free()
	if t > 1.0 and fmod(t, 0.25) < dt and t < S * 0.85:   # smoke boiling up the column and off the cap
		var hy := minf(H, H * t / (S * 0.4))
		_spark_v(at + Vector3(_rng.randf_range(-1, 1) * r * 0.4, hy * _rng.randf(), _rng.randf_range(-1, 1) * r * 0.4), Vector3(0, r * 0.15, 0), Color(0.32, 0.28, 0.26), r * 0.9, 3.0)
	for pf in F.get("puffs", []):   # the cloud: each puff swells and drifts to its place, fire turning to smoke
		var n2: MeshInstance3D = pf["n"]
		if not is_instance_valid(n2): continue
		var a0 := t - float(pf["born"])
		if a0 < 0.0: continue
		n2.visible = true
		var q3 := clampf(a0 / 2.2, 0.0, 1.0)
		var e3 := 1.0 - pow(1.0 - q3, 3.0)
		var wob := sin(t * 1.3 + float(pf["ph"])) * float(pf["rad"]) * 0.06
		n2.global_position = (pf["from"] as Vector3).lerp(pf["to"], e3) + Vector3(wob, 0, -wob)
		n2.scale = Vector3.ONE * float(pf["rad"]) * lerpf(0.3, 1.0, e3) * (1.0 + 0.15 * clampf(a0 / 6.0, 0.0, 1.0))
		var heat := clampf(1.0 - a0 / 3.5, 0.0, 1.0)   # (bright fire, to dark orange, to grey smoke)
		var col := Color(0.32, 0.29, 0.27).lerp(Color(1.0, 0.45, 0.12), heat).lerp(Color(1.0, 0.85, 0.45), clampf(1.0 - a0 / 0.8, 0.0, 1.0))
		col.a = clampf(a0 / 0.3, 0.0, 1.0) * clampf((S - t) / 1.5, 0.0, 1.0) * 0.92
		(n2.material_override as StandardMaterial3D).albedo_color = col
	# the camera: well back, tilting up as it rises
	var view: Vector3 = F["view"]
	var look := at + Vector3(0, H * clampf(t / (S * 0.5), 0.15, 0.85), 0)
	var rel := view - player.global_position
	if hit_shake > 0.0: rel += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * r * 0.02
	_set_cam(rel, look - player.global_position, Vector3.UP)
	cam.fov = 70.0
	if t >= S:
		for rg in F.get("rings", []): if is_instance_valid(rg): (rg as Node).queue_free()
		for pf in F.get("puffs", []): if is_instance_valid(pf["n"]): (pf["n"] as Node).queue_free()
		nuke_film = {}
		player.visible = true
		controls = true
		nuke_film_done.emit()

func _escape_film(dt: float) -> void:
	var F := esc_film
	F["t"] = float(F["t"]) + dt
	var t := float(F["t"])
	var at: Vector3 = F["at"]
	var r := float(F["r"])
	var away: Vector3 = F["away"]
	# your ship: out of the hangar slowly, then the engines light and it's gone
	var sp := lerpf(r * 0.08, r * 0.5, clampf((t - 0.6) / 3.0, 0.0, 1.0))
	player.global_position += away * sp * dt
	_film_finale(F, t, at, r)
	# the camera: first wide, off the ship's side, the chain of blasts running over it; then it rides out with your
	# ship, ahead of it and looking back, so the ship goes up behind you
	var side: Vector3 = F["side"]
	var wide := at + side * r * 2.2 + Vector3.UP * r * 0.55 + away * r * 0.3
	var D := Data.ESCAPE_FILM_CAM
	var ride := player.global_position + away * D + side * D * 0.55 + Vector3.UP * D * 0.22
	var k := 0.0 if t < 2.4 else 1.0   # (a cut, not a sweep through the hull)
	var cam_at := wide.lerp(ride, k)
	var look := at.lerp(player.global_position, k)
	var rel := cam_at - player.global_position
	if hit_shake > 0.0: rel += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * r * 0.01
	_set_cam(rel, look - player.global_position, Vector3.UP)
	cam.fov = 60.0
	if t >= Data.ESCAPE_FILM_S:
		for kk in ["glow", "flash"]: if is_instance_valid(F.get(kk, null)): (F[kk] as Node).queue_free()
		for arr in [F.get("rays", []), F.get("rings", [])]:
			for n in arr: if is_instance_valid(n): (n as Node).queue_free()
		esc_film = {}
		escape_film_done.emit()

## v13.234 (owner: "like the Star Wars explosion when they blow up the Death Star: a huge explosion with a huge Saturn
## ring that waves out, multiple little explosions first, light rays coming out of it before it finally explodes"):
## after the chain of blasts, beams of light break out through the hull and a glow swells inside; then the white
## flash, the fireball, and two flat shock rings racing out far past your ship, with sparks thrown everywhere.
const _FILM_FX_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0);
uniform float fade = 1.0;
uniform int kind = 0;   // 0 glow ball, 1 ray, 2 ring
uniform float width = 0.14;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float a = 1.0;
	if (kind == 0) {
		float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		a = pow(f, 1.5);
	} else if (kind == 1) {
		float along = clamp(lp.y + 0.5, 0.0, 1.0);   // 0 at the ship, 1 at the tip
		a = (1.0 - along) * (1.0 - along);
	} else {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		float band = smoothstep(1.0 - width, 1.0 - width * 0.35, d) * (1.0 - smoothstep(0.97, 1.0, d));
		float haze = smoothstep(0.2, 1.0, d) * 0.18 * (1.0 - smoothstep(0.9, 1.0, d));
		a = band + haze;
	}
	ALBEDO = col.rgb;
	ALPHA = clamp(a * fade * col.a, 0.0, 1.0);
}
"""
var _film_fx_sh: Shader
func _film_fx(mesh: Mesh, col: Color, kind: int, width := 0.14) -> MeshInstance3D:
	if _film_fx_sh == null:
		_film_fx_sh = Shader.new()
		_film_fx_sh.code = _FILM_FX_SHADER
	var m := ShaderMaterial.new()
	m.shader = _film_fx_sh
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("width", width)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	return mi

var film_fx_seen := {}   # (tests) which parts of the finale played: rays, flash, rings
func _film_finale(F: Dictionary, t: float, at: Vector3, r: float, rel := false) -> void:
	var t0 := 0.0 if rel else t   # (v13.384: the blast queue counts down from now; the escape film keeps its own timing)
	var t_rays := Data.ESCAPE_FILM_RAYS_AT
	var t_boom := Data.ESCAPE_FILM_BOOM_AT
	# the light rays and the glow inside, growing until the reactor goes
	if t >= t_rays and not F.has("rays"):
		var rays: Array = []
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.0
		cone.height = 1.0
		cone.radial_segments = 8
		cone.rings = 1
		for i in Data.ESCAPE_FILM_RAYS:
			var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.6), _rng.randf_range(-1, 1)).normalized()
			var ray := _film_fx(cone, Color(1.0, 0.92, 0.7, 0.9), 1)
			ray.global_position = at
			ray.set_meta("dir", dir)
			ray.set_meta("w", _rng.randf_range(0.03, 0.07))
			ray.set_meta("ph", _rng.randf() * TAU)
			rays.append(ray)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		var glow := _film_fx(ball, Color(1.0, 0.85, 0.55), 0)
		glow.global_position = at
		F["rays"] = rays
		F["glow"] = glow
		film_fx_seen["rays"] = true
		Sfx.play("alarm" if Sfx.streams.get("alarm") != null else "explosion", -12.0, 0.5)
	if F.has("rays") and not bool(F.get("boom", false)):
		var k := clampf((t - t_rays) / maxf(0.1, t_boom - t_rays), 0.0, 1.0)
		for ray0 in F["rays"]:
			if not is_instance_valid(ray0): continue
			var ray := ray0 as MeshInstance3D
			var dir: Vector3 = ray.get_meta("dir")
			var ln := r * lerpf(0.4, 3.2, k)
			var w := r * float(ray.get_meta("w")) * lerpf(0.6, 1.4, k)
			ray.global_basis = _basis_along(dir) * Basis.from_scale(Vector3(w, ln, w))
			ray.global_position = at + dir * ln * 0.5
			(ray.material_override as ShaderMaterial).set_shader_parameter("fade", lerpf(0.35, 1.0, k) * (0.75 + 0.25 * sin(t * 30.0 + float(ray.get_meta("ph")))))
		var glow := F["glow"] as MeshInstance3D if is_instance_valid(F["glow"]) else null
		if glow != null:
			glow.scale = Vector3.ONE * r * lerpf(0.25, 0.9, k * k)
			(glow.material_override as ShaderMaterial).set_shader_parameter("fade", lerpf(0.3, 1.0, k))
		hit_shake = maxf(hit_shake, 0.25 * k)
	# the reactor goes: flash, fireball, rings
	if t >= t_boom and not bool(F.get("boom", false)):
		F["boom"] = true
		F["t_boom"] = t
		for ray in F.get("rays", []): if is_instance_valid(ray): (ray as Node).queue_free()
		if is_instance_valid(F.get("glow", null)): (F["glow"] as Node).queue_free()
		_blast(at, [r * 2.2, 40, 60, 8, 0.2])
		_burst_fx(at, r * 2.0, 3.0)
		# v13.236 (owner: "not a white vague: the Death Star explosion that scatters outward, then the ring that blew up in
		# fire ... like a fighter blowing up but more massive"): fire flung out in every direction ...
		for k3 in Data.ESCAPE_FILM_SCATTER:
			var dir3 := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized()
			var sp3 := _rng.randf_range(0.7, 1.0)
			for st3 in 4:   # (each one a fireball travelling out: four blasts further and further along its line)
				var f3 := float(st3) / 3.0
				blast_pending.append({"t": t0 + 0.1 + f3 * 1.3 / sp3, "at": at + dir3 * r * lerpf(0.8, 5.5, f3) * sp3, "size": r * lerpf(0.5, 0.25, f3), "full": st3 == 0, "fire": true})
		# ... and the ring of fire racing out flat (in the shock ring's own plane)
		var tilt0 := _film_ring_basis(at)
		var na := Data.ESCAPE_FILM_FIRE_RING
		for st4 in 6:
			var f4 := float(st4) / 5.0
			for a4 in na:
				var ang := TAU * (float(a4) + 0.5 * float(st4 % 2)) / float(na)
				var pos4 := at + tilt0 * Vector3(cos(ang), 0.0, sin(ang)) * r * lerpf(1.3, Data.ESCAPE_FILM_RING_R * 0.85, f4)
				blast_pending.append({"t": t0 + 0.2 + f4 * Data.ESCAPE_FILM_RING_S * 0.55, "at": pos4, "size": r * lerpf(0.55, 0.3, f4), "full": a4 % 4 == 0 and st4 < 3, "fire": true})
		hit_shake = 1.4
		Sfx.play("explosion", 3.0, 0.45)
		Sfx.play("explosion", 0.0, 0.7)
		var sh: Node3D = F["ship"]
		if is_instance_valid(sh): sh.visible = false
		var ball2 := SphereMesh.new()
		ball2.radius = 1.0
		ball2.height = 2.0
		var flash := _film_fx(ball2, Color(1.0, 0.62, 0.25), 0)
		flash.global_position = at
		var disc := PlaneMesh.new()
		disc.size = Vector2(2.0, 2.0)
		var tilt := _film_ring_basis(at)   # (the fire ring runs in the same plane)
		var ring1 := _film_fx(disc, Color(1.0, 0.42, 0.1), 2, 0.16)
		ring1.global_position = at
		ring1.set_meta("tilt", tilt)
		var ring2 := _film_fx(disc, Color(1.0, 0.75, 0.3), 2, 0.08)
		ring2.global_position = at
		ring2.set_meta("tilt", tilt)
		F["flash"] = flash
		F["rings"] = [ring1, ring2]
		film_fx_seen["flash"] = true
		film_fx_seen["rings"] = true
		for k2 in 6:   # the last fires bursting round the fireball
			var o := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-1, 1)).normalized() * r * _rng.randf_range(0.6, 1.4)
			blast_pending.append({"t": t0 + 0.15 + 0.12 * k2, "at": at + o, "size": r * 0.6})
	if bool(F.get("boom", false)):
		var e := t - float(F["t_boom"])
		var flash0 = F.get("flash")
		if is_instance_valid(flash0):
			var flash := flash0 as MeshInstance3D
			flash.scale = Vector3.ONE * r * lerpf(0.5, 1.8, clampf(e / 0.3, 0.0, 1.0))
			var ff := clampf(1.0 - (e - 0.1) / 0.45, 0.0, 1.0) * 0.8
			(flash.material_override as ShaderMaterial).set_shader_parameter("fade", ff)
			if ff <= 0.0: flash.queue_free()
		var rings: Array = F.get("rings", [])
		for i in rings.size():
			if not is_instance_valid(rings[i]): continue
			var rg := rings[i] as MeshInstance3D
			var life := Data.ESCAPE_FILM_RING_S * (1.0 if i == 0 else 0.8)
			var q := clampf(e / life, 0.0, 1.0)
			var rad := r * lerpf(1.0, Data.ESCAPE_FILM_RING_R * (1.0 if i == 0 else 0.7), 1.0 - pow(1.0 - q, 2.2))
			rg.global_basis = (rg.get_meta("tilt") as Basis) * Basis.from_scale(Vector3(rad, 1.0, rad))
			(rg.material_override as ShaderMaterial).set_shader_parameter("fade", (1.0 - q) * minf(1.0, e * 8.0))
			if q >= 1.0: rg.queue_free()

# v13.236: the rings lean toward the camera (Data.ESCAPE_FILM_RING_TILT off face-on), so they read as a wide ring of fire,
# not a thin line seen edge-on.
func _film_ring_basis(at: Vector3) -> Basis:
	var cam := get_viewport().get_camera_3d()
	var to_cam := Vector3.UP if cam == null else (cam.global_position - at).normalized()
	if to_cam.length() < 0.5: to_cam = Vector3.UP
	var side := to_cam.cross(Vector3.UP)
	if side.length() < 0.1: side = Vector3.RIGHT
	var up := to_cam.rotated(side.normalized(), deg_to_rad(Data.ESCAPE_FILM_RING_TILT))
	var x := side.normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up.normalized(), z)


static func _basis_along(dir: Vector3) -> Basis:   # a basis whose y axis is dir
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

var cine_t := -1.0   # v12.52: the landing film (>= 0: the camera flies round your ship on its own)
## v13.333 (owner: "a camera cutscene hides the loading"): the door film: going in, the camera leaves the ship and
## sweeps in to the door (focus); coming out, it starts by the door and pulls back up and away to your ship.
## v13.391 (owner: "when we dock, we should have some kind of a good cut scene so that that already loads"): two shots.
## A: a camera waiting beside the docking lane, the station behind; your ship comes past it toward the bay.
## B: behind your ship, following it in through the bay doors. The room you're docking into loads meanwhile.
var dock_film := {}
func start_dock_film(n: Node3D, approach: Vector3, inside: Vector3, dur: float) -> void:
	var c: Vector3 = n.global_position
	var p0: Vector3 = player.global_position if is_instance_valid(player) else approach + Vector3(0, 0, 400)
	var lane := approach - p0
	if lane.length() < 50.0: lane = approach - c
	var dir := lane.normalized() if lane.length() > 1.0 else Vector3(0, 0, -1)
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
	# (a camera waiting beside the docking door, watching you come in)
	var a := approach - dir * Data.DOCK_FILM_ALONG + side * Data.DOCK_FILM_SIDE + Vector3.UP * Data.DOCK_FILM_UP
	dock_film = {"t0": Time.get_ticks_msec(), "d": maxf(0.5, dur), "a": a, "c": c, "door": approach, "in": inside, "L": maxf((approach - c).length(), 120.0), "fov0": cam.fov if is_instance_valid(cam) else 70.0, "vis0": model.visible if is_instance_valid(model) else true}
	if is_instance_valid(model): model.visible = true   # (the film shows your ship, cockpit view or not)
func _dock_film(dt: float) -> void:
	if is_instance_valid(model): model.visible = true
	var k := clampf(float(Time.get_ticks_msec() - int(dock_film["t0"])) / 1000.0 / float(dock_film["d"]), 0.0, 1.0)   # (clock time, as the fly-in tween)
	var p: Vector3 = player.global_position if is_instance_valid(player) else dock_film["door"]
	var L: float = dock_film["L"]
	if k < Data.DOCK_FILM_CUT:
		var ka := k / Data.DOCK_FILM_CUT
		var a: Vector3 = dock_film["a"]
		cam.global_position = a + Vector3.UP * 6.0 * ka   # (a slight rise as you pass)
		var look: Vector3 = p.lerp(dock_film["door"], Data.DOCK_FILM_LOOK)
		if cam.global_position.distance_to(look) > 0.5: cam.look_at(look, Vector3.UP)
		cam.fov = lerpf(Data.DOCK_FILM_FOV_A, Data.DOCK_FILM_FOV_A + 15.0, ka)   # (long lens on you far out, widening as you come close)
	else:
		var kb := (k - Data.DOCK_FILM_CUT) / (1.0 - Data.DOCK_FILM_CUT)
		var dir: Vector3 = ((dock_film["in"] as Vector3) - (dock_film["door"] as Vector3))
		dir = dir.normalized() if dir.length() > 0.5 else -player.global_basis.z
		var back := lerpf(Data.DOCK_FILM_BACK, Data.DOCK_FILM_BACK * 0.55, smoothstep(0.0, 1.0, kb))
		cam.global_position = p - dir * back + Vector3.UP * back * 0.3
		var look2: Vector3 = p + dir * 40.0
		if cam.global_position.distance_to(look2) > 0.5: cam.look_at(look2, Vector3.UP)
		cam.fov = Data.DOCK_FILM_FOV
	if k >= 1.0: dock_film["done"] = true

var door_film := {}
func start_door_film(focus: Vector3, dur: float, inward: bool) -> void:
	var from: Vector3 = cam.global_position if is_instance_valid(cam) else focus + Vector3(0, 60, 200)
	door_film = {"a": from, "f": focus, "t": 0.0, "d": maxf(0.1, dur), "in": inward}
func _door_film(dt: float) -> void:
	door_film["t"] = float(door_film["t"]) + dt
	var k := smoothstep(0.0, 1.0, clampf(float(door_film["t"]) / float(door_film["d"]), 0.0, 1.0))
	var f: Vector3 = door_film["f"]
	var a: Vector3 = door_film["a"]
	var away := Vector3(a.x - f.x, 0.0, a.z - f.z)
	away = away.normalized() if away.length() > 1.0 else Vector3(0, 0, 1)
	var pos: Vector3
	if bool(door_film["in"]):
		var stop := f + away * Data.DOOR_FILM_STOP + Vector3(0, Data.DOOR_FILM_STOP * 0.25, 0)
		pos = a.lerp(stop, k)
	else:
		var p0 := f + away * Data.DOOR_FILM_STOP + Vector3(0, Data.DOOR_FILM_STOP * 0.25, 0)
		var p1: Vector3 = player.global_position + (player.global_basis.z * 60.0) + Vector3(0, 25.0, 0) if is_instance_valid(player) else p0 + Vector3(0, 120, 0)
		pos = p0.lerp(p1, k)
		f = f.lerp(player.global_position if is_instance_valid(player) else f, k)
	cam.global_position = pos
	if pos.distance_to(f) > 0.5: cam.look_at(f, Vector3.UP)

## The ships of a base you broke into, after you as you come out (a group near you, angry). Returns how many.
func facility_chase(fac: String) -> int:
	if not is_instance_valid(player): return 0
	if not Factions.has(fac): fac = "Savagers"
	var p := player.global_position
	var at := p - player.global_basis.z * 700.0 + Vector3(0, 80.0, 0)
	if surface_mode: at.y = maxf(at.y, _ground(at.x, at.z) + 120.0)
	var g: Array = spawn_mission_group(at, fac, Data.FACILITY_CHASERS, 2, "", -8)
	for e in g:
		e["aggro"] = true
		e["provoked"] = true
	return g.size()

func _update_camera(dt: float, snap: bool) -> void:
	if is_instance_valid(player): _cam_prev_ship = player.global_position
	if not door_film.is_empty() and is_instance_valid(cam):   # v13.333
		_door_film(dt)
		return
	if not card_scene.is_empty() and is_instance_valid(cam) and is_instance_valid(player):   # v13.416: the key-card scene: over the shoulder, from the side
		var cc: Vector3 = (card_scene["d"] as Dictionary)["center"]
		var p0 := player.global_position
		var fw := Vector3(cc.x - p0.x, 0.0, cc.z - p0.z)
		fw = fw.normalized() if fw.length() > 0.5 else Vector3(0, 0, -1)
		var rt := fw.cross(Vector3.UP)
		var hh: float = esc_h()
		var feet := p0 - Vector3(0, Data.PILOT_FEET_BELOW, 0)   # (the pilot's body stands this far under the player point)
		var cpos := feet - fw * hh * 1.7 + rt * hh * 1.1 + Vector3(0, hh * 0.95, 0)
		cam.global_position = cam.global_position.lerp(cpos, clampf(dt * 7.0, 0.0, 1.0))
		var look := feet + fw * hh * 0.9 + Vector3(0, hh * 0.7, 0)
		if cam.global_position.distance_to(look) > 0.5: cam.look_at(look, Vector3.UP)
		return
	if not dock_film.is_empty() and is_instance_valid(cam):   # v13.391
		_dock_film(dt)
		return
	if not esc_film.is_empty() and is_instance_valid(player):   # v13.220
		_escape_film(dt)
		return
	if not nuke_film.is_empty() and is_instance_valid(player):   # v13.241
		_nuke_film(dt)
		return
	if cine_t >= 0.0 and is_instance_valid(player):
		# v12.52 (owner: "a camera lock sequence ... going through clouds coming into the atmosphere ... then back to the
		# chase view"): a slow sweep from in front of the ship round its side to behind it, a little above
		cine_t += dt
		var mb2 := player.global_basis
		var a := lerpf(-2.6, -0.35, clampf(cine_t / 9.0, 0.0, 1.0)) + sin(cine_t * 0.7) * 0.08
		var dist := lerpf(46.0, 70.0, clampf(cine_t / 9.0, 0.0, 1.0))
		var rel := mb2 * Vector3(sin(a) * dist, 9.0 + 5.0 * sin(cine_t * 0.45), cos(a) * dist)
		if hit_shake > 0.0: rel += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * 0.6
		_set_cam(rel, Vector3(0, 2.0, 0), Vector3.UP)
		cam.fov = 58.0
		return
	_sync_fpv(dt)
	_sync_hand_gun()
	# v9.1 (owner: 1,000 km systems): the camera is worked out as an offset from the ship (rel), never from its own far-out
	# world position, so it stays exact when the frame is drawn with the world shifted near zero (see _pre_draw)
	if on_foot and GS.view == "cockpit" and is_instance_valid(player):   # v13.68 (owner: "pushing the cockpit button puts them at a first person view, like Call of Duty"): out of the pilot's eyes
		var fb0 := player.global_basis
		var eye := fb0 * Vector3(0.0, -6.0 + Data.FOOT_H * 0.93, -0.25)
		_cam_off = Vector3.ZERO
		_set_cam(eye, fb0 * Vector3(0.0, -6.0 + Data.FOOT_H * 0.9, -30.0), fb0.y)
		cam.fov = lerpf(cam.fov, 22.0 if zoomed else 74.0, minf(1.0, dt * 6.0) if not snap else 1.0)
		return
	if GS.view == "cockpit" and GS.form == "mech" and is_instance_valid(player):   # v1.7z: out of the mech's head, rifle in hand
		var mb := player.global_basis
		var rel0: Vector3 = mb * Data.FPV_EYE
		var ahead2 := rel0 - mb.z * 80.0
		if hit_shake > 0.0: ahead2 += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * 1.2
		_set_cam(rel0, ahead2, mb.y)
		cam.fov = lerpf(cam.fov, Data.FPV_ZOOM_FOV if zoomed else Data.FPV_FOV, minf(1.0, dt * 8.0) if not snap else 1.0)
		return
	if GS.view == "cockpit":
		# pilot's eye: fixed to the hull, tiny lag-free shake on hits. The head turns with the aim stick (free-look),
		# so you can look out of the side and top glass; the crosshair shows where the nose really points.
		look = look.lerp(aim if controls else Vector2.ZERO, minf(1.0, dt * 3.0))
		var b := player.global_basis
		var rel1: Vector3 = b * Vector3(0, 0.9, -1.2)
		var ly: float = LOOK_YAW if lane.is_empty() else Data.LANE_LOOK_YAW   # v12.62: in a lane the head turns right round
		var lp: float = LOOK_PITCH if lane.is_empty() else Data.LANE_LOOK_PITCH
		var dir: Vector3 = (Basis(b.y, -look.x * ly) * Basis(b.x, -look.y * lp)) * -b.z
		var ahead := rel1 + dir * 60.0
		if hit_shake > 0.0: ahead += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * 1.2
		_set_cam(rel1, ahead, b.y)
		cam.fov = lerpf(cam.fov, 92.0 if warp_look() else (82.0 if boosting else 76.0), minf(1.0, dt * 2.0))
		return
	if not ride.is_empty() and is_instance_valid(player) and is_instance_valid(ride.get("node")):   # v13.350: behind and over the bus you ride
		var rb := (ride["node"] as Node3D).global_basis.orthonormalized()
		var bl: float = (Data.TRAFFIC_SIZE["bus"] as Vector3).z
		var want_r := rb * Vector3(0.0, bl * 0.8 + 6.0, bl * 0.9 + 20.0)
		var roff: Vector3 = want_r if snap or _cam_off.length() > 140.0 else _cam_off.lerp(want_r, minf(1.0, dt * 5.0))
		_cam_off = roff
		_set_cam(_cam_clip(roff), rb * Vector3(0.0, 0.0, -bl - 10.0), Vector3.UP)
		cam.fov = lerpf(cam.fov, 70.0, minf(1.0, dt * 4.0) if not snap else 1.0)
		return
	if driving and is_instance_valid(player) and is_instance_valid(car):   # v13.283: behind and over the car you took
		var cb := player.global_basis
		var ln: float = (Data.TRAFFIC_SIZE.get(str(car.get_meta("kind", "car")), Vector3(4, 3, 10)) as Vector3).z
		var want_c := cb * Vector3(0.0, -Data.PILOT_FEET_BELOW + Data.TRAFFIC_HOVER + ln * 0.9 + 9.0, ln * 0.9 + 18.0)
		var coff: Vector3 = want_c if snap or _cam_off.length() > 120.0 else _cam_off.lerp(want_c, minf(1.0, dt * 6.0))
		_cam_off = coff
		_set_cam(_cam_clip(coff), cb * Vector3(0.0, -Data.PILOT_FEET_BELOW - 2.0, -ln * 0.5 - 6.0), Vector3.UP)
		cam.fov = lerpf(cam.fov, 70.0, minf(1.0, dt * 4.0) if not snap else 1.0)
		return
	if on_foot and is_instance_valid(player):   # v12.39: close over the pilot's right shoulder (he stands 6 m under the frame's middle)
		var fb := player.global_basis
		var head := -6.0 + Data.FOOT_H * 0.9
		# v13.400 (owner: like Metal Gear Solid 4/5): moving, the camera floats back, up and a little right so you see the room;
		# aiming, it tucks in tight over the right shoulder
		if fire_held or foot_aim: _foot_aim_t = Data.FOOT_CAM_AIM_HOLD   # (firing or holding aim: in over the shoulder, and it stays a moment after)
		_foot_aim_t = maxf(0.0, _foot_aim_t - dt)
		var aiming: bool = _foot_aim_t > 0.0
		var c: Array = Data.FOOT_CAM_AIM if aiming else Data.FOOT_CAM_RUN
		var want := fb * Vector3(float(c[0]) * Data.FOOT_CAM_K, head + float(c[1]) * Data.FOOT_CAM_K, float(c[2]) * Data.FOOT_CAM_K)
		var foff: Vector3 = want if snap or _cam_off.length() > 60.0 else _cam_off.lerp(want, minf(1.0, dt * Data.FOOT_CAM_EASE))
		_cam_off = foff
		_set_cam(_cam_clip(foff), fb * Vector3(0.3, head + float(c[3]) * Data.FOOT_CAM_K, -30.0), fb.y)
		cam.fov = lerpf(cam.fov, Data.FOOT_CAM_AIM_FOV if aiming else 66.0, minf(1.0, dt * 6.0) if not snap else 1.0)
		return
	if escape_pilot and is_instance_valid(player):   # v13.69 (owner: "my character more to the left and bigger, only upper body and head ... 75% of the screen"): close over his right shoulder
		var eb := player.global_basis
		var H := esc_h()
		var want_e := eb * Vector3(Data.ESCAPE_CAM[0] * H, -6.0 + Data.ESCAPE_CAM[1] * H, Data.ESCAPE_CAM[2] * H)
		var eoff: Vector3 = want_e if snap or _cam_off.length() > H * 4.0 else _cam_off.lerp(want_e, minf(1.0, dt * 10.0))
		_cam_off = eoff
		var look_e := eb * Vector3(0.0, -6.0 + 0.8 * H, -Data.ESCAPE_CAM[3] * H)
		if hit_shake > 0.0: look_e += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * 0.8
		_set_cam(_cam_clip(eoff), look_e, eb.y)
		cam.fov = lerpf(cam.fov, 22.0 if zoomed else 66.0, minf(1.0, dt * 6.0) if not snap else 1.0)
		return
	var back := 15.0 + (4.0 if warp_look() else (1.5 if boosting else 0.0))
	var up := Data.CAM_UP   # v10.6: a little higher, so every gun's stream shows above the ship (not hidden behind it)
	if GS.form == "mech":   # the mech stands taller: sit the camera higher and further back so it doesn't block the reticle
		back = Data.MECH_CAM_BACK + (3.0 if boosting else 0.0)   # v13.392 (owner: "closer to camera, full body, feet at the bottom of the screen")
		up = Data.MECH_CAM_UP
	# v10.4 (owner: "when it goes up, the ship should rise above the target level"): the camera lags behind sliding
	# moves, so climbing lifts the ship up the screen (diving drops it, sliding sideways moves it across), then it
	# settles back when you level off. Only the camera's place moves, not where it looks along, so the aim stays true.
	var lv: Vector3 = player.global_basis.inverse() * vel
	var sway_want := Vector2.ZERO
	if warp_state == "off" and not snap:
		sway_want = Vector2(clampf(-lv.x * Data.CAM_SWAY_K, -Data.CAM_SWAY_SIDE, Data.CAM_SWAY_SIDE),
			clampf(-lv.y * Data.CAM_SWAY_K, -Data.CAM_SWAY_UP, Data.CAM_SWAY_UP))
	cam_sway = sway_want if snap else cam_sway.lerp(sway_want, minf(1.0, dt * Data.CAM_SWAY_EASE))
	var side := Data.MECH_SHOULDER if GS.form == "mech" else 0.0   # v13.68 (owner): over the mech's shoulder
	var want_rel: Vector3 = player.global_basis * Vector3(cam_sway.x + side, up + cam_sway.y, back)
	# v12.62 (owner: "in a trade lane you can use the right stick to look all around you"): the camera swings round
	# the ship with the aim stick while the lane flies it, and settles back behind when you let go
	lane_look = lane_look.lerp(Vector2(aim.x * PI, aim.y * 1.2) if not lane.is_empty() else Vector2.ZERO, minf(1.0, dt * 3.0))
	if lane_look.length() > 0.01:
		var lb := player.global_basis
		want_rel = (Basis(lb.y, -lane_look.x) * Basis(lb.x, -lane_look.y)) * want_rel
	var off: Vector3 = want_rel
	if not snap:   # v8.9: the lag is on the offset from the ship, not on the world position (at warp / lane speed the camera kept falling km behind)
		off = _cam_off
		if off.length() > 400.0 or off == Vector3.ZERO: off = want_rel   # (a jump: start fresh)
		off = off.lerp(want_rel, minf(1.0, dt * 6.0))
	_cam_off = off
	var rel := _cam_clip(off)
	var look_rel := -player.global_basis.z * 30.0 + player.global_basis.y * (Data.MECH_CAM_LOOK_UP if GS.form == "mech" else 2.6) + player.global_basis * Vector3(cam_sway.x, cam_sway.y, 0.0)
	if lane_look.length() > 0.3: look_rel = player.global_basis.y * 2.6   # (looking round: at the ship)
	if hit_shake > 0.0: look_rel += Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), 0) * hit_shake * 0.8
	_set_cam(rel, look_rel, player.global_basis.y)
	cam.fov = lerpf(cam.fov, 88.0 if warp_look() else (76.0 if boosting else 70.0), minf(1.0, dt * 2.0))

## v9.1: turns a node to face along dir (like look_at(position + dir), but exact far from the centre, where a small
## step added to a big position rounds away and look_at fails)
static func face(n: Node3D, dir: Vector3, up := Vector3.UP) -> void:
	if dir.length_squared() < 1e-12: return
	var dn := dir.normalized()
	if absf(dn.dot(up.normalized())) > 0.9999: return
	var s0 := n.scale
	n.global_transform = Transform3D(Basis.looking_at(dn, up), n.global_position)
	n.scale = s0

## v9.1: puts the camera at the ship + rel, looking at the ship + look_rel (both offsets from the ship)
func _set_cam(rel: Vector3, look_rel: Vector3, up_v: Vector3) -> void:
	var fwd := look_rel - rel
	var bas := cam.global_basis
	if fwd.length() > 0.0001 and absf(fwd.normalized().dot(up_v.normalized())) < 0.9999: bas = Basis.looking_at(fwd, up_v)
	_cam_rel = rel
	_cam_basis = bas
	_cam_frame = Engine.get_process_frames()
	cam.global_transform = Transform3D(bas, player.global_position + rel)

## v1.9p (owner: "the camera pushes into the ground ... it should stop at the solid and move in, down to first
## person"): the chase camera never goes inside the ground, a cliff, a block wall or an asteroid. It slides in along
## the line from the ship to where it wants to be, and right up close the ship itself is hidden (you see from it).
## v9.1: takes and returns the camera's offset from the ship.
var _cam_hid := false
var cam_clipped := 0.0   # (tests) how far the camera was pulled in this frame (0 = not at all)
func _cam_clip(rel: Vector3) -> Vector3:
	cam_clipped = 0.0
	var P: Vector3 = player.global_position
	var pivot_rel: Vector3 = player.global_basis.y * (Data.CAM_PIVOT_UP_MECH if GS.form == "mech" else Data.CAM_PIVOT_UP)
	var pivot: Vector3 = P + pivot_rel
	var c: Vector3 = P + rel
	var seg := rel - pivot_rel
	var full := seg.length()
	if full < 0.01: return rel
	var f := 1.0
	if surface_mode:
		var n := int(Data.CAM_CLIP_STEPS)
		for i in range(1, n + 1):   # the ground and the blocks along the way
			var k := float(i) / float(n)
			var p := pivot + seg * k
			if p.y < _ground(p.x, p.z) + Data.CAM_CLEAR:
				f = maxf(0.0, k - 1.0 / float(n))
				break
		var rb := _ray_blocks(pivot, c)
		if rb[0] != null: f = minf(f, pivot.distance_to(rb[1]) / full)
		# v13.510 (owner, Dec 14: the whole screen went white for a moment): the camera swung into a white city
		# tower. It stops in front of tower walls too (not inside a blown hole, not in the tower you are inside).
		var tbk: Node = tower_break if is_instance_valid(tower_break) else null
		for bx: AABB in tower_solids:
			if not bx.grow(full + 2.0).has_point(pivot) or bx.has_point(pivot): continue
			var hp = bx.grow(Data.CAM_CLEAR).intersects_segment(pivot, c)
			if hp == null: continue
			if tbk != null and not tbk.cuts.is_empty() and tbk.passable(hp): continue
			f = minf(f, pivot.distance_to(hp) / full)
	if boarding:   # v12.0 (owner: "the camera goes outside the wall"): inside, the camera stops at the walls, roof and deck
		var nb := 20
		for i in range(1, nb + 1):
			var kb := float(i) / float(nb)
			var pb := pivot + seg * kb
			# v13.539 (owner: the screen went empty, only the buttons): the camera slid through a wall into a room that
			# isn't drawn. It now stops before any room that isn't drawn, the same as at the hull.
			var kr := Boarding.room_at(pb, 2.0)
			if kr == "" or (not _stream_near.is_empty() and not _stream_near.has(kr)) or pb.y > Boarding.roof_at(pb) - 2.0 or pb.y < Boarding.floor_at(pb) + 1.0:
				f = minf(f, maxf(0.0, kb - 1.0 / float(nb)))
				break
	elif in_belt_region(c) or in_belt_region(pivot):
		var ah := ray_asteroids(pivot, c)
		if not ah.is_empty(): f = minf(f, pivot.distance_to(ah[2]) / full)
	var hide := false
	var out := rel
	if f < 1.0:
		var d: float = maxf(0.0, full * f - Data.CAM_CLEAR)
		out = pivot_rel + seg.normalized() * d
		cam_clipped = full - d
		hide = d < Data.CAM_FPV_DIST
	if is_instance_valid(model) and hide != _cam_hid:   # (only what this hid is shown again)
		model.visible = not hide
		_cam_hid = hide
	return out

## v9.1 (owner: 1,000 km systems without the shaking): a floating origin for drawing only. Far from the centre a 32-bit
## position is only good to a few cm, so the ship and camera jitter against each other. Just before each frame is drawn,
## every visible thing in the system is handed to the renderer moved by -A (A = the ship's position rounded to
## ORIGIN_GRID, so it changes rarely), and the camera at its exact offset from the ship. Only the renderer's copy moves:
## the nodes, game logic, timers, saves and the maps never see the shift.
var _cam_rel := Vector3.ZERO
var _cam_off := Vector3.ZERO
var _cam_basis := Basis()
var _cam_frame := -1
var draw_shift := Vector3.ZERO   # (tests) the shift used for the last frame drawn
var drawn_cam := Transform3D()   # (tests) the camera as the renderer got it
var shift_frames := 0            # (tests) frames drawn shifted
var _shift_hooked := false
var _vis: Array = []
var _vis_dirty := true
func _hook_draw_shift() -> void:
	if _shift_hooked: return
	_shift_hooked = true
	RenderingServer.frame_pre_draw.connect(_pre_draw)
	get_tree().node_added.connect(_vis_changed)
	get_tree().node_removed.connect(_vis_changed)
func _vis_changed(n: Node) -> void:
	if n is VisualInstance3D and is_ancestor_of(n): _vis_dirty = true
func _exit_tree() -> void:
	if _shift_hooked:
		_shift_hooked = false
		if RenderingServer.frame_pre_draw.is_connected(_pre_draw): RenderingServer.frame_pre_draw.disconnect(_pre_draw)
		if get_tree().node_added.is_connected(_vis_changed): get_tree().node_added.disconnect(_vis_changed)
		if get_tree().node_removed.is_connected(_vis_changed): get_tree().node_removed.disconnect(_vis_changed)
func _collect_vis(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D and c != cam: _vis.append(c)
		_collect_vis(c)

func _pre_draw() -> void:
	if not is_inside_tree() or not is_instance_valid(player) or not is_instance_valid(cam): return
	if get_viewport().get_camera_3d() != cam: return
	var P: Vector3 = player.global_position
	var g: float = Data.ORIGIN_GRID
	var A := Vector3(roundf(P.x / g) * g, roundf(P.y / g) * g, roundf(P.z / g) * g)
	var last := draw_shift
	draw_shift = A
	if A == Vector3.ZERO and last == Vector3.ZERO:
		drawn_cam = cam.global_transform
		return
	if _vis_dirty:
		_vis.clear()
		_collect_vis(self)
		_vis_dirty = false
	var RS := RenderingServer
	for v in _vis:
		if not is_instance_valid(v) or not (v as Node).is_inside_tree(): continue
		var gt: Transform3D = (v as Node3D).global_transform
		gt.origin -= A
		RS.instance_set_transform((v as VisualInstance3D).get_instance(), gt)
	if _cam_frame == Engine.get_process_frames(): drawn_cam = Transform3D(_cam_basis, (P - A) + _cam_rel)
	else: drawn_cam = Transform3D(cam.global_basis, cam.global_position - A)   # (the camera was placed some other way this frame)
	RS.camera_set_transform(cam.get_camera_rid(), drawn_cam)
	if A != Vector3.ZERO: shift_frames += 1

func _ambient_anim(dt: float) -> void:
	if is_instance_valid(planet_clouds): planet_clouds.rotate_y(dt * 0.006)
	for gp in gate_portals:
		if not is_instance_valid(gp): continue
		if gp.material_override is ShaderMaterial: continue   # (a warp hole animates in its shader)
		gp.rotate_object_local(Vector3.UP, dt * 0.8)
		var pm := gp.material_override as StandardMaterial3D
		pm.albedo_color.a = 0.4 + 0.15 * sin(time * 2.0)

# ---------------------------------------------------------------- effects
var _spark_pool: Array = []
static var _unit_quad: QuadMesh

## Short-lived glow sprite. Sprites are pooled (hidden and reused), so big fights don't allocate every frame.
func _spark(at: Vector3, col: Color, size: float, life := 0.3) -> void:
	var mi: MeshInstance3D
	if not _spark_pool.is_empty():
		mi = _spark_pool.pop_back()
		mi.visible = true
	else:
		if _unit_quad == null:
			_unit_quad = QuadMesh.new()
			_unit_quad.size = Vector2.ONE
		mi = MeshInstance3D.new()
		mi.mesh = _unit_quad
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = _spark_tex()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# v13.508 (owner, Dec 14: the screen went all white when a tower top landed near him): a flash right on top of the
	# camera is a camera-sized white card over the whole view. Close to the camera it is drawn smaller and dimmer, so you
	# see the blast round you, not a white screen.
	var cam3 := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam3 != null:
		var dcam := cam3.global_position.distance_to(at)
		if dcam < size * Data.FLASH_NEAR:
			var k := clampf(dcam / (size * Data.FLASH_NEAR), 0.08, 1.0)
			size *= k
			col = Color(col.r * k, col.g * k, col.b * k, col.a)
	(mi.material_override as StandardMaterial3D).albedo_color = col
	mi.global_position = at
	mi.scale = Vector3.ONE * size
	effects.append({"node": mi, "life": life, "max": life, "size": size})

func _spark_v(at: Vector3, v: Vector3, col: Color, size: float, life: float) -> void:
	_spark(at, col, size, life)
	effects[effects.size() - 1]["vel"] = v

static var _spark_texture: ImageTexture
func _spark_tex() -> ImageTexture:
	if _spark_texture == null: _spark_texture = _radial_texture(Color.WHITE, 0.08)
	return _spark_texture

var _smoke: SmokeFx   # v13.576
func smoke() -> SmokeFx:
	if not is_instance_valid(_smoke):
		_smoke = SmokeFx.new()
		_smoke.name = "SmokeFx"
		add_child(_smoke)
	return _smoke

var screen_flash := 0.0   # v6.7: read by the HUD (a close blast whites out the view for a moment)
func _explode(at: Vector3, radius := 7.0) -> void:
	var dd := at.distance_to(player.global_position)
	if dd < 1500.0: Sfx.play("explosion_big" if radius >= 30.0 else "explosion", -2.0 - dd / 90.0)   # v13.522: big hulls, the big blast
	var k: float = 1.0 + Data.BLAST_SIZE_PER_RADIUS * maxf(radius - 7.0, 0.0)
	var spec: Array = Data.BLAST_ENEMY.duplicate()
	spec[0] = float(spec[0]) * k
	spec[3] = int(spec[3]) + int(k)
	_blast(at, spec, "unit")
	if dd < Data.BLAST_FLASH_RANGE * k: screen_flash = maxf(screen_flash, Data.BLAST_SCREEN_FLASH * (1.0 - dd / (Data.BLAST_FLASH_RANGE * k)))

func _update_effects(dt: float) -> void:
	screen_flash = maxf(0.0, screen_flash - dt * 1.8)
	for i in range(effects.size() - 1, -1, -1):
		var f: Dictionary = effects[i]
		f["life"] -= dt
		var n: MeshInstance3D = f["node"]
		if f.has("vel"): n.global_position += (f["vel"] as Vector3) * dt
		var k: float = clampf(f["life"] / f["max"], 0.0, 1.0)
		n.scale = Vector3.ONE * float(f.get("size", 1.0)) * (1.0 + (1.0 - k) * 1.5)
		(n.material_override as StandardMaterial3D).albedo_color.a = k
		if f["life"] <= 0.0:
			effects.remove_at(i)
			if f.has("size") and _spark_pool.size() < 160:
				n.visible = false
				f.erase("vel")
				_spark_pool.append(n)
			else:
				n.queue_free()

# ---------------------------------------------------------------- cockpit systems (AUTO / MANUAL)
## Manually trigger one of the six systems. Returns false when it could not run.
func trigger_system(id: String) -> bool:
	if transform_t > 0.0 and id in ["guns", "missile", "light_missile", "heavy_missile", "mine", "nuke"]:
		return _say(id, "Weapons are locked while transforming.")
	if not lane.is_empty() and id in ["guns", "missile", "light_missile", "heavy_missile", "mine", "nuke"]:
		return _say(id, "Weapons are locked in the trade lane.")
	if cloaked and id in ["guns", "missile", "light_missile", "heavy_missile", "mine", "nuke"]:
		return _say(id, "Weapons are offline while cloaked.")
	if warp_state != "off" and id in ["guns", "missile", "light_missile", "heavy_missile", "mine", "nuke"]:
		return _say(id, "Weapons are locked while the warp drive is active.")
	if sun_surface and not GS.has_heat_shield() and id in ["shield", "hull"]:
		return _say(id, "Too hot — shields and repairs cannot hold here. Climb out!")
	match id:
		"shield":
			if shield_cd > 0.0: return false
			if GS.shield_charges <= 0: return _say(id, "No shield charges left — dock to recharge.")
			if GS.shield >= GS.max_shield() - 0.5: return _say(id, "Shields already full.")
			GS.shield_charges -= 1
			GS.shield = minf(GS.max_shield(), GS.shield + GS.max_shield() * 0.5)
			shield_cd = Data.SHIELD_BOOST_COOLDOWN
			GS.changed.emit()
			system_used.emit(id, "Shield recharge: +50%%. %d charge%s left." % [GS.shield_charges, "" if GS.shield_charges == 1 else "s"])
			return true
		"hull":
			if repair_cd > 0.0: return false
			if GS.repairs <= 0: return _say(id, "No repair kits left — dock to restock.")
			if not GS.use_repair(): return _say(id, "Hull is intact.")
			repair_cd = 1.5
			system_used.emit(id, "Hull repair: +40%%. %d kit%s left." % [GS.repairs, "" if GS.repairs == 1 else "s"])
			return true
		"energy":
			if energy_cd > 0.0: return false
			if GS.energy_cells <= 0: return _say(id, "No energy cells left — dock to recharge.")
			if GS.energy >= Data.ENERGY_MAX - 1.0: return _say(id, "Energy already full.")
			GS.energy_cells -= 1
			GS.energy = Data.ENERGY_MAX
			energy_cd = Data.ENERGY_BOOST_COOLDOWN
			GS.changed.emit()
			system_used.emit(id, "Energy cell used. %d left." % GS.energy_cells)
			return true
		"missile", "light_missile", "heavy_missile":
			if missile_cd > 0.0: return false
			var heavy := id == "heavy_missile"
			if (GS.heavy_missiles if heavy else GS.missiles) <= 0:
				return _say(id, "No %s missiles left — buy more at Equipment." % ("heavy" if heavy else "light"))
			var locks := lock_count("heavy_missile" if heavy else "light_missile")
			if locks < 1:   # v1.9u (owner): no lock = the missile flies straight ahead (light and super alike); a lock = it chases
				if fire_missile(heavy, 0, 1, 1.0, null, true):
					missile_cd = 1.2
					system_used.emit(id, "%s missile fired straight — no lock." % ("Super" if heavy else "Light"))
					return true
				return false
			var shots := fire_volley(heavy, locks)
			if shots > 0:
				missile_cd = 1.2
				system_used.emit(id, "%s missile away." % ("Heavy" if heavy else "Light") if shots == 1 else "%d missiles away." % shots)
				return true
			return false
		"mine":
			return deploy_mine()
		"nuke":   # v11.25 (owner): one nuke; v12.29 (owner: "the nuke isn't heat-seeking"): it homes like a missile
			if missile_cd > 0.0: return false
			if GS.nukes <= 0: return _say(id, "No nukes left — restock at a station.")
			var tgt: Node3D = nuke_target()
			_firing_nuke = true
			var ok := fire_missile(true, 0, 1, 1.0, tgt, tgt == null)
			_firing_nuke = false
			if ok:
				missile_cd = 1.6
				lock_time = 0.0
				system_used.emit(id, "NUKE away. %d left." % GS.nukes)
			return ok
	return false

## v12.29 (owner): what a nuke grabs: your target if it is a ship (enemy, patrol, battleship part), else the
## nearest one ahead of you (inside Data.NUKE_SEEK_CONE) within Data.NUKE_SEEK; none = straight ahead.
func nuke_target() -> Node3D:
	if target != null and is_instance_valid(target) and not _enemy_entry(target).is_empty(): return target
	if target != null and target == board_target(): return target   # v13.11: nuke the boarding ship
	var best: Node3D = null
	var bd: float = Data.NUKE_SEEK
	var fwd := -player.global_basis.z
	for e in enemies:
		var n: Node3D = e["node"]
		if not is_instance_valid(n): continue
		var to: Vector3 = n.global_position - player.global_position
		var d: float = to.length() - _hull_r(e)
		if d < bd and fwd.dot(to.normalized()) > Data.NUKE_SEEK_CONE:
			bd = d
			best = n
	return best

func _say(id: String, t: String) -> bool:
	Sfx.play("ui_error", -8.0)   # v13.522: a refusal buzz
	system_used.emit(id, t)
	return false

func _auto_systems(_dt: float) -> void:
	if not is_instance_valid(target): target = null
	if GS.is_auto("shield") and GS.shield <= 0.5 and GS.shield_charges > 0 and shield_cd <= 0.0 and shield_delay > 0.0: trigger_system("shield")
	if GS.is_auto("hull") and GS.hull < GS.max_hull() * 0.35 and GS.repairs > 0 and repair_cd <= 0.0: trigger_system("hull")
	if GS.is_auto("energy") and GS.energy < Data.ENERGY_MAX * 0.15 and GS.energy_cells > 0 and energy_cd <= 0.0: trigger_system("energy")
	# missiles: after holding a hostile in the reticle for 1.5 s
	if _in_fire_cone(target) or (target and target.get_meta("kind", "") == "enemy" and _cone(target, Data.LOCK_CONE_DEG, Data.LOCK_RANGE)):
		lock_time += _dt
	else:
		lock_time = 0.0
	var quiet: bool = boarding and str(board.get("phase", "")) in ["sneak", "calm"]   # v12.47: sneaking, nothing fires by itself
	if GS.is_auto("missile") and not quiet and lock_time > 1.5 and lock_count() >= mini(GS.max_locks("light_missile"), GS.missiles) and GS.missiles > 0 and missile_cd <= 0.0:
		if trigger_system("missile"): missile_cd = 5.0
	# mines: drop one when a hostile is chasing close behind
	if GS.is_auto("mine") and not quiet and GS.mines > 0 and mine_cd <= 0.0:
		for e in enemies:
			var to: Vector3 = e["node"].global_position - player.global_position
			if to.length() < 160.0 and (-player.global_basis.z).dot(to.normalized()) < -0.5:
				deploy_mine()
				break

func _cone(t: Node3D, deg: float, rng: float) -> bool:
	if t == null or not is_instance_valid(t): return false
	var to := t.global_position - player.global_position
	return to.length() < rng and (-player.global_basis.z).dot(to.normalized()) > cos(deg_to_rad(deg))

func deploy_mine() -> bool:
	if mine_cd > 0.0: return false
	if GS.mines <= 0: return _say("mine", "No mines left — buy more at a dealer.")
	GS.mines -= 1
	GS.changed.emit()
	mine_cd = 2.5
	var mi: Node3D
	if ShipFactory.has_real_model("mine"):
		mi = ShipFactory.build("mine")
	else:
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.4
		sm.height = 2.8
		sm.radial_segments = 10
		sm.rings = 5
		ball.mesh = sm
		ball.material_override = ShipFactory.mat(Color(0.25, 0.27, 0.3), false, 0.7)
		mi = ball
	var light := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.5, 0.5, 0.5)
	light.mesh = lb
	light.position = Vector3(0, 1.5, 0)
	light.material_override = ShipFactory.mat(Color(1.0, 0.3, 0.2), true)
	mi.add_child(light)
	add_child(mi)
	mi.global_position = player.global_position + player.global_basis.z * 10.0
	var mbay := _mount_node(-4)   # v9.8: dropped from the ship's own mine bay, then pushed out behind
	if mbay != null: mi.global_position = mbay.global_position + player.global_basis.z * 8.0 - player.global_basis.y * 1.0
	var magnetic := GS.mine_kind == "magnetic"
	if magnetic: light.material_override = ShipFactory.mat(Color(0.3, 0.6, 1.0), true)   # a blue light: the magnetic one
	mines_live.append({"node": mi, "arm": 1.0, "life": 60.0, "vel": vel * 0.2, "magnetic": magnetic})
	Sfx.play("mine_drop", -4.0)   # v13.522
	system_used.emit("mine", "%s mine deployed. %d left." % ["Magnetic" if magnetic else "Blast", GS.mines])
	return true

## v1.5x: a mine hits as hard as a super missile (the owner's rule), falling off over its blast radius.
var mines_detonated := 0
func mine_damage(e: Dictionary) -> float:
	return maxf(Data.MINE_DAMAGE, missile_damage(e, true))

func _update_mines(dt: float) -> void:
	for i in range(mines_live.size() - 1, -1, -1):
		var m: Dictionary = mines_live[i]
		var n: Node3D = m["node"]
		m["arm"] -= dt
		m["life"] -= dt
		m["vel"] = (m["vel"] as Vector3) * (1.0 - minf(1.0, dt * 0.8))
		n.global_position += m["vel"] * dt
		n.rotate_y(dt * 1.5)
		var boom: bool = m["life"] <= 0.0
		if m["arm"] <= 0.0:
			# sits quietly until a hostile comes close, then wakes up and chases it
			var prey: Node3D = null
			var pd := 170.0
			for e in enemies:
				var d0: float = maxf(0.0, e["node"].global_position.distance_to(n.global_position) - _hull_r(e) * 0.8)   # (v11.33: to a big ship's hull)
				if d0 < pd:
					pd = d0
					prey = e["node"]
			var bt := board_target()   # v13.11: a mine goes for the boarding ship's hull too
			if bt != null and board_hull_dist(n.global_position) < pd:
				pd = board_hull_dist(n.global_position)
				var bl: Vector3 = bt.global_transform.affine_inverse() * n.global_position
				var hh: Vector3 = bt.get_meta("hit_half", Vector3.ONE)
				prey = bt
				m["aim"] = bt.global_transform * Vector3(clampf(bl.x, -hh.x, hh.x), clampf(bl.y, -hh.y, hh.y), clampf(bl.z, -hh.z, hh.z))
			else: m.erase("aim")
			if prey != null:
				if not m.get("awake", false):
					m["awake"] = true
					Sfx.play("mine_wake", -8.0)
				var aim_at: Vector3 = m["aim"] if m.has("aim") else prey.global_position
				var want := (aim_at - n.global_position).normalized() * 95.0
				m["vel"] = (m["vel"] as Vector3).lerp(want, minf(1.0, dt * 3.0))
				n.rotate_y(dt * 8.0)
				if pd < 12.0: boom = true
		if boom:
			_explode(n.global_position)
			_ground_dig(n.global_position, "heavy")   # v13.355 (owner): a mine changes the ground
			_board_blast(n.global_position, Data.MINE_RADIUS, BOARD_MINE)   # v13.11
			for e in enemies.duplicate():
				var d: float = maxf(0.0, e["node"].global_position.distance_to(n.global_position) - _hull_r(e) * 0.8)
				if d < Data.MINE_RADIUS:
					if m.get("magnetic", false):   # v1.5x: caught: pulled in and held stuck for a few seconds
						e["stuck_t"] = Data.MAG_MINE_HOLD
						e["stuck_at"] = n.global_position
					_damage_enemy(e, mine_damage(e) * (1.0 - d / Data.MINE_RADIUS * 0.5))
			mines_detonated += 1
			n.queue_free()
			mines_live.remove_at(i)

## Weapon slot button i: fires whatever is fitted there (light missile, heavy missile, mine).
func fire_slot(i: int) -> bool:
	if i < 0 or i >= GS.slots.size(): return false
	var item: String = GS.slots[i]
	if item == "mine": return trigger_system("mine")
	return trigger_system(item)

# ---------------------------------------------------------------- loot pods + tractor beam
## v13.327 (owner: "I blew up a huge fleet ship ... the explosion was not good. There should have been a huge explosion
## as well as multiple drops"): a capital ship (battleship, cruiser, fleet ship) goes up like the mission battleship:
## a chain of big blasts across the hull, the fire burst, the screen flash and shake, then a spread of loot.
var capital_booms := 0   # (tests)
## v13.384 (owner, Dec 2: "the explosion wasn't good ... the light rays coming out ... you should still see the ship there
## while all the explosions are happening; only when the explosions and particles dissipate does the main ship disappear"):
## a capital ship shot down in a fight goes up like the boarding escape's Death Star finale, without taking the camera:
## blasts chain over the hull (the ship still there), the light rays break out and the glow swells, then the reactor:
## flash, fire flung out, the fire ring and shock rings. The hull is hidden only in the final blast and freed when the
## effects have faded.
var cap_films: Array = []   # {ship, t, at, r}
var cap_films_done := 0     # (checks)
func _capital_film(n: Node3D) -> void:
	var at := n.global_position
	var r := clampf(maxf(float(n.get_meta("radius", 60.0)), ShipFactory._aabb(n, Transform3D.IDENTITY).get_longest_axis_size() * n.scale.x * 0.5), 40.0, 900.0)
	var nb := Data.CAPITAL_FILM_BLASTS
	for k in nb:   # the chain of blasts over the hull, faster and bigger toward the end
		var f := float(k) / float(nb - 1)
		var o := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)) * r * 0.55
		blast_pending.append({"t": 0.2 + (Data.ESCAPE_FILM_RAYS_AT - 0.4) * pow(f, 0.8), "at": at + o, "size": r * lerpf(0.25, 0.6, f), "full": k % 3 == 0})
	cap_films.append({"ship": n, "t": 0.0, "at": at, "r": r})

func _tick_capital_films(dt: float) -> void:
	for i in range(cap_films.size() - 1, -1, -1):
		var F: Dictionary = cap_films[i]
		F["t"] = float(F["t"]) + dt
		var t := float(F["t"])
		var sh = F.get("ship")
		if is_instance_valid(sh) and not bool(F.get("boom", false)):   # (the burning hull drifts and lists a little)
			(sh as Node3D).global_position.y -= dt * float(F["r"]) * 0.02
			(sh as Node3D).rotate_object_local(Vector3(0, 0, 1), dt * 0.03)
		_film_finale(F, t, F["at"], float(F["r"]), true)
		if t >= Data.ESCAPE_FILM_S:
			for kk in ["glow", "flash"]: if is_instance_valid(F.get(kk, null)): (F[kk] as Node).queue_free()
			for arr in [F.get("rays", []), F.get("rings", [])]:
				for nn in arr: if is_instance_valid(nn): (nn as Node).queue_free()
			if is_instance_valid(sh): (sh as Node).queue_free()
			cap_films.remove_at(i)
			cap_films_done += 1

func _capital_down(at: Vector3, radius: float, reward: int) -> void:
	capital_booms += 1
	Sfx.play("battleship_destroyed", 0.0)   # v13.522
	var r := clampf(radius, 40.0, 400.0)
	# v13.384: the blasts, rays and the reactor are the capital film's now (_capital_film): the first hits only here
	_explode(at, maxf(radius * 0.4, 40.0))
	hit_shake = 0.5
	for i in Data.CAPITAL_LOOT:
		var p := at + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.3), _rng.randfn(0, 1)) * r * 0.5
		_drop_loot(p, maxi(200, reward / 3), false)
	for g in Data.CAPITAL_GEMS:
		_drop_gem(at + Vector3(_rng.randfn(0, 1), 0, _rng.randfn(0, 1)) * r * 0.4, ["gold", "silver", "orb"][g % 3])

func _drop_loot(at: Vector3, reward: int, outlaw := false) -> void:
	var n := 1 + _rng.randi() % 2
	for i in n:
		var r := _rng.randf()   # v13.268 (owner): a crate can be a valuable (silver, gold, an energy orb) or, from outlaws, contraband
		if r < Data.LOOT_VALUABLE_CHANCE:
			var orb_k := clampf(float(reward) / 3000.0, 0.05, 0.4)
			var q := _rng.randf()
			_drop_gem(at, "orb" if q < orb_k else ("gold" if q < orb_k + 0.3 else "silver"))
			continue
		if outlaw and r < Data.LOOT_VALUABLE_CHANCE + Data.LOOT_CONTRABAND_CHANCE:
			_drop_goods(at, Data.CONTRABAND.keys()[_rng.randi() % Data.CONTRABAND.size()])
			continue
		var pod := MeshInstance3D.new()
		var ck: String = ["crate_a", "crate_b", "crate_c"][_rng.randi() % 3]
		if ShipFactory.has_real_model(ck):      # the owner's cargo containers
			pod.add_child(ShipFactory.build(ck))
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(2.2, 1.6, 3.0)
			pod.mesh = bm
			pod.material_override = ShipFactory.mat(Color(0.95, 0.75, 0.25), false, 0.4)
		var glow := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 2.6
		gm.height = 5.2
		glow.mesh = gm
		glow.material_override = _glow_mat(Color(1.0, 0.8, 0.3))
		pod.add_child(glow)
		pod.name = "Loot"
		add_child(pod)
		pod.global_position = at
		var dir := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized()
		loot.append({"node": pod, "vel": dir * _rng.randf_range(8.0, 16.0), "value": maxi(10, int(reward * 0.4)), "life": 120.0})

# ---------------------------------------------------------------- v13.270 (owner: "contraband: patrols scan you")
## Fly near the system's own patrol (its battleship or cruiser) with contraband in the hold, in a lawful system, and
## it hails you and scans: stay within SCAN_BREAK_RANGE for SCAN_TIME and, if the scan finds it (SCAN_DETECT), it's
## confiscated and you're fined (as at the dock). Fly out of range and you slip the scan. One scan per SCAN_COOLDOWN.
var scan := {}                 # the scan running now: {by (patrol dict), t}
var scan_cool := 0.0
var scans_done := {"caught": 0, "clean": 0, "slipped": 0}   # (tests)
static var scan_force := -1.0  # (tests: the detection roll; -1 = random)
func _scan_patrol() -> Dictionary:
	var fac := str(sys.get("faction", ""))
	var best := {}
	var bd := Data.PATROL_SCAN_RANGE
	for e in fleet_patrols:
		if str(e.get("faction", "")) != fac or e.get("raider", false) or e.get("aggro", false) or e.get("provoked", false): continue
		if not is_instance_valid(e.get("node")): continue
		var d := player.global_position.distance_to((e["node"] as Node3D).global_position)
		if d < bd: bd = d; best = e
	return best

func _scan_tick(dt: float) -> void:
	scan_cool = maxf(0.0, scan_cool - dt)
	if boarding or surface_mode or not controls or not is_instance_valid(player) or GS.shady(sys_id) or GS.contraband_worth() <= 0:
		scan = {}
		return
	if scan.is_empty():
		if scan_cool > 0.0: return
		var e := _scan_patrol()
		if e.is_empty(): return
		scan = {"by": e, "t": Data.PATROL_SCAN_TIME}
		hail.emit(str((e["node"] as Node3D).name), "This is the %s patrol. Hold your course, pilot: we're scanning your hold." % str(e["faction"]), false)
		message.emit("PATROL SCAN: stay close %d s, or fly out of range to slip it." % int(Data.PATROL_SCAN_TIME))
		return
	var by: Dictionary = scan["by"]
	if not is_instance_valid(by.get("node")):
		scan = {}
		return
	var d := player.global_position.distance_to((by["node"] as Node3D).global_position)
	var who := str((by["node"] as Node3D).name)
	if d > Data.PATROL_SCAN_BREAK_RANGE:   # you ran
		scan = {}
		scan_cool = Data.PATROL_SCAN_COOLDOWN
		scans_done["slipped"] += 1
		message.emit("You slipped out of the patrol's scan range.")
		_scan_slipped(by)
		return
	scan["t"] = float(scan["t"]) - dt
	if float(scan["t"]) > 0.0: return
	scan = {}
	scan_cool = Data.PATROL_SCAN_COOLDOWN
	var roll: float = scan_force if scan_force >= 0.0 else randf()
	if roll < Data.PATROL_SCAN_DETECT:
		var said := GS.customs_scan(sys_id, 0.0, str(by.get("faction", "")))
		scans_done["caught"] += 1
		hail.emit(who, "Contraband in your hold. It's confiscated, and you're fined.", true)
		message.emit(said.replace("CUSTOMS SCAN", "PATROL SCAN"))
		_scan_caught(by)
	else:
		scans_done["clean"] += 1
		hail.emit(who, "Scan's clean. Move along, pilot.", false)

## v13.271 (owner: "getting caught: the patrol turns hostile and your standing drops"): caught, you pay and your
## standing with them drops (in customs_scan). Run from the scan and the patrol comes after you (guns, its hangar's
## fighters) and your standing drops a little too.
func _scan_caught(_by: Dictionary) -> void: pass
func _scan_slipped(by: Dictionary) -> void:
	if not Data.SCAN_RUN_HOSTILE: return
	by["provoked"] = true
	by["aggro"] = true
	var fac := str(by.get("faction", ""))
	if fac != "": Factions.adjust(fac, -Data.REP_SCAN_RUN)
	hail.emit(str((by["node"] as Node3D).name), "You're running from a lawful scan. All ships: weapons free on that pilot!", true)
	message.emit("You ran from the %s patrol: it's coming after you%s." % [fac, (", and your standing with %s drops" % fac) if Factions.normal(fac) else ""])

## v13.268: one valuable piece floating free (looted): the tractor pulls it into the hold like mined ore.
func _drop_gem(at: Vector3, mat: String) -> void:
	var col: Color = Data.VALUABLE_COLOR.get(mat, Color.WHITE)
	var gem := MeshInstance3D.new()
	var pm: PrimitiveMesh = SphereMesh.new() if mat == "orb" else (PrismMesh.new() if mat == "diamond" else BoxMesh.new())
	if pm is SphereMesh:
		(pm as SphereMesh).radius = 1.0
		(pm as SphereMesh).height = 2.0
	elif pm is PrismMesh: (pm as PrismMesh).size = Vector3(1.6, 2.2, 1.6)
	else: (pm as BoxMesh).size = Vector3(1.8, 1.0, 1.2)
	gem.mesh = pm
	gem.material_override = ShipFactory.mat(col, true)
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 2.2
	gm.height = 4.4
	glow.mesh = gm
	glow.material_override = _glow_mat(col)
	gem.add_child(glow)
	gem.name = "Gem"
	add_child(gem)
	gem.global_position = at
	var dir := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized()
	loot.append({"node": gem, "vel": dir * _rng.randf_range(6.0, 12.0), "value": int(Data.MINE_VALUE.get(mat, 20)), "life": 150.0, "gem": mat})

## v13.268: a crate of contraband (from outlaws): into the hold, sold only at a smugglers' base.
func _drop_goods(at: Vector3, id: String) -> void:
	var pod := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 1.4, 2.0)
	pod.mesh = bm
	pod.material_override = ShipFactory.mat(Color(0.35, 0.12, 0.12), false, 0.5)
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 2.6
	gm.height = 5.2
	glow.mesh = gm
	glow.material_override = _glow_mat(Color(1.0, 0.3, 0.3))   # red: contraband
	pod.add_child(glow)
	pod.name = "Contraband"
	add_child(pod)
	pod.global_position = at
	var dir := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized()
	loot.append({"node": pod, "vel": dir * _rng.randf_range(6.0, 12.0), "value": 0, "life": 150.0, "goods": id})

## v13.267 (owner: "enemies drop weapons you tractor in; better enemies drop more"): what one kill drops. The chance
## and the count go up with the kill's reward, and a better enemy drops a better gun (up to its reward x a share).
static func weapon_drops(reward: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var cap := Data.WEAPON_DROP_PRICE_BASE + reward * Data.WEAPON_DROP_PRICE_K
	var pool: Array = []
	for w in Data.WEAPON_ORDER:
		var pr := int(Data.WEAPONS.get(w, {}).get("price", 0))
		if pr > 0 and pr <= cap: pool.append(w)
	if pool.is_empty(): return out
	pool.sort_custom(func(a, b): return int(Data.WEAPONS[a]["price"]) < int(Data.WEAPONS[b]["price"]))
	var chance := clampf(float(reward) / Data.WEAPON_DROP_REWARD, Data.WEAPON_DROP_MIN, Data.WEAPON_DROP_MAX)
	for k in Data.WEAPON_DROP_MOST:
		if rng.randf() >= chance: break
		out.append(pool[maxi(0, pool.size() - 1 - rng.randi() % mini(3, pool.size()))])   # one of the best three it can carry
		chance *= Data.WEAPON_DROP_NEXT_K
	return out

func _drop_weapon(at: Vector3, wid: String) -> void:
	var pod := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 1.0, 3.6)   # a long gun case
	pod.mesh = bm
	pod.material_override = ShipFactory.mat(Color(0.25, 0.3, 0.38), false, 0.5)
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 2.8
	gm.height = 5.6
	glow.mesh = gm
	glow.material_override = _glow_mat(Color(0.4, 0.85, 1.0))   # cyan: a weapon (gold crates are credits)
	pod.add_child(glow)
	pod.name = "WeaponDrop"
	add_child(pod)
	pod.global_position = at
	var dir := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized()
	loot.append({"node": pod, "vel": dir * _rng.randf_range(6.0, 12.0), "value": 0, "life": Data.WEAPON_DROP_LIFE, "weapon": wid})
	weapon_drops_made += 1
	_popup(at + Vector3(0, 6, 0), "WEAPON: " + str(Data.WEAPONS[wid].get("short", Data.WEAPONS[wid]["name"])).to_upper(), Color(0.5, 0.9, 1.0))
var weapon_drops_made := 0   # (tests)

## v1.6c mining: a gold or diamond layer broke. It drops pickup pieces (its own break count), but the blast destroys
## the rest: a careful light gun keeps 3 in 4, a missile half, the SPECIAL very little. The tractor beam pulls them in.
var mined_pieces := 0   # (tests)
func _on_mined(at: Vector3, mat: String, weapon: String) -> void:
	var pieces: int = Data.BLOCK_BREAK_PIECES.get(mat, 3)
	var keep: float = float(Data.MINING_KEEP.get(weapon, 0.5)) * pieces
	var n := int(keep) + (1 if _rng.randf() < keep - int(keep) else 0)
	var col: Color = Data.VALUABLE_COLOR.get(mat, Color.WHITE)
	for i in n:
		var gem := MeshInstance3D.new()
		var pm: PrimitiveMesh = PrismMesh.new() if mat == "diamond" else BoxMesh.new()
		if pm is PrismMesh: (pm as PrismMesh).size = Vector3(1.6, 2.2, 1.6)
		else: (pm as BoxMesh).size = Vector3(1.8, 1.0, 1.2)
		gem.mesh = pm
		gem.material_override = ShipFactory.mat(col, true)
		var glow := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 2.2
		gm.height = 4.4
		glow.mesh = gm
		glow.material_override = _glow_mat(col)
		gem.add_child(glow)
		gem.name = "Gem"
		add_child(gem)
		gem.global_position = at + Vector3(0, 2.0, 0)
		var dir := Vector3(_rng.randfn(0, 1), absf(_rng.randfn(0, 0.6)) + 0.3, _rng.randfn(0, 1)).normalized()
		loot.append({"node": gem, "vel": dir * _rng.randf_range(5.0, 10.0), "value": int(Data.MINE_VALUE.get(mat, 20)), "life": 180.0, "gem": mat})
		mined_pieces += 1
	if n > 0: _popup(at, "%s x%d" % [mat.to_upper(), n], col)
	else: _popup(at, "%s lost in the blast" % mat.capitalize(), col)

## v13.295: throw something out of the hold: a dull crate tumbles out behind you and drifts off. The tractor beam
## and flying through it leave it alone, so it never comes back in by mistake.
func jettison(c: Dictionary) -> void:
	if c.is_empty() or not is_instance_valid(player): return
	var pod := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 1.4, 2.6)
	pod.mesh = bm
	pod.material_override = ShipFactory.mat(Data.JETTISON_COLOR, false, 0.6)
	pod.name = "Jettisoned"
	add_child(pod)
	var back: Vector3 = player.global_basis.z
	pod.global_position = player.global_position + back * Data.JETTISON_BACK
	loot.append({"node": pod, "vel": vel * 0.5 + (back + Vector3(_rng.randfn(0, 0.3), 0.2, _rng.randfn(0, 0.3))).normalized() * Data.JETTISON_SPEED, "value": 0, "life": Data.JETTISON_LIFE, "dumped": true, "item": c})
	Sfx.play("pickup", -10.0)

## Switch the tractor beam on for a few seconds: every pod in range flies to you.
func tractor() -> String:
	if Data.PILOT_PARKOUR and boarding and escape_pilot and not fleet_mech_driving() and loot.is_empty() and not (board.has("fleet") and (board["fleet"] as Dictionary).get("hostage") != null and bool((board["fleet"] as Dictionary).get("pod", false))):
		var g := grapple()   # v13.263: on foot inside, TRACTOR is the grapple
		if g != "": return g
	if boarding and board.has("fleet"):   # v13.182 (owner): the hostage's blue pod comes in on the tractor beam
		var fl: Dictionary = board["fleet"]
		var hn = fl.get("hostage")
		if hn != null and is_instance_valid(hn) and bool(fl.get("pod", false)) and not bool(fl.get("secured", false)):
			if bool(fl.get("pulling", false)): return "Tractor beam: pulling the hostage in."
			if player.global_position.distance_to((hn as Node3D).global_position) < Data.HOSTAGE_TRACTOR_REACH:
				fl["pulling"] = true
				tractor_t = Data.TRACTOR_TIME
				return "Tractor beam on: pulling the hostage in."
			return "Tractor beam: get closer to the hostage."
	var inrange := 0
	for l in loot:
		if l.get("dumped", false): continue   # v13.295: what you threw out stays out
		if (l["node"] as Node3D).global_position.distance_to(player.global_position) < Data.LOOT_RANGE: inrange += 1
	if inrange == 0: return "Tractor beam: nothing in range."
	tractor_t = Data.TRACTOR_TIME
	return "Tractor beam on — pulling in %d pod%s." % [inrange, "" if inrange == 1 else "s"]

func _update_loot(dt: float) -> void:
	tractor_t = maxf(0.0, tractor_t - dt)
	var pp := player.global_position
	for i in range(loot.size() - 1, -1, -1):
		var l: Dictionary = loot[i]
		var n: Node3D = l["node"]
		l["life"] -= dt
		var to := pp - n.global_position
		var d := to.length()
		if l.get("dumped", false):   # v13.295 (owner: "when I discard it, the tractor beam shouldn't pull it back"): it drifts off
			l["vel"] = (l["vel"] as Vector3) * (1.0 - minf(1.0, dt * 0.3))
			n.global_position += l["vel"] * dt
			n.rotate_y(dt * 0.9)
			if l["life"] <= 0.0:
				n.queue_free()
				loot.remove_at(i)
			continue
		if tractor_t > 0.0 and d < Data.LOOT_RANGE:
			l["vel"] = (l["vel"] as Vector3).lerp(to.normalized() * (60.0 + d * 0.6) + vel, minf(1.0, dt * 4.0))
			if int(time * 30.0) % 2 == 0: _spark_v(n.global_position, Vector3.ZERO, Color(0.5, 0.9, 1.0), 2.0, 0.25)
		else:
			l["vel"] = (l["vel"] as Vector3) * (1.0 - minf(1.0, dt * 0.3))
		n.global_position += l["vel"] * dt
		n.rotate_y(dt * 0.9)
		n.rotate_x(dt * 0.5)
		if d < 14.0 and l.has("bounty"):
			if GS.capture_bounty(l["bounty"]):
				if not GS.mission.is_empty():   # v13.267 (owner: "there should have been a good job"): the giver calls it in
					hail.emit("%s dispatch" % Missions.giver_name(GS.mission), "Good work, pilot! %s is in your hold. Bring them back to %s for your pay." % [str(Data.roster_pilot(str(l["bounty"])).get("name", "The pilot")), Missions.giver_name(GS.mission)], false)
				_popup(n.global_position, "PILOT CAPTURED", Color(1.0, 0.5, 0.4))
				var who: Dictionary = Data.roster_pilot(l["bounty"])
				GS.cargo.append({"kind": "pilot", "id": l["bounty"], "name": str(who.get("name", "Pilot")), "note": "bounty prisoner"})   # v1.5f: in the hold
				var m0: Dictionary = GS.mission
				if m0.get("kind", "") == "bounty": message.emit("%s is in your hold. Tap the MISSION line, then GO TO: back to %s for the %d cr bounty." % [who.get("name", "The pilot"), Missions.giver_name(m0), Data.bounty_reward(l["bounty"])])
				else: message.emit("%s is in your hold. Dock at any station for the %d cr bounty." % [who.get("name", "The pilot"), Data.bounty_reward(l["bounty"])])
			Sfx.play("pickup", -6.0)
			n.queue_free()
			loot.remove_at(i)
		elif d < 14.0:
			if l.has("goods"):   # v13.268: a contraband crate into the hold
				if not GS.add_goods(str(l["goods"]), sys_id, 1):
					if l.get("full_said", false) == false: message.emit("Cargo hold full (%s). Tap HOLD to drop something, or sell at a base." % GS.hold_text())
					l["full_said"] = true
					continue
				_popup(n.global_position, "%s IN HOLD" % str(GS.goods_def(str(l["goods"]))["name"]).to_upper(), Color(1.0, 0.4, 0.35))
				message.emit("CONTRABAND: %s is in your hold. Only a smugglers' base (Shroud) buys it, and patrols scan you as you dock elsewhere." % GS.goods_def(str(l["goods"]))["name"])
			elif l.has("weapon"):   # v13.267: a dropped weapon goes into the hold
				if GS.hold_free() < 1:
					if l.get("full_said", false) == false: message.emit("Cargo hold full (%s). Tap HOLD to drop something, or sell at a base." % GS.hold_text())
					l["full_said"] = true
					continue
				var wd: Dictionary = Data.WEAPONS[str(l["weapon"])]
				GS.cargo.append({"kind": "weapon", "id": str(l["weapon"]), "name": str(wd["name"]), "note": "salvaged weapon"})
				GS.changed.emit()
				_popup(n.global_position, "%s IN HOLD" % str(wd.get("short", wd["name"])).to_upper(), Color(0.5, 0.9, 1.0))
				message.emit("%s is in your hold. Keep it or sell it at a base, under YOUR SHIP." % wd["name"])
			elif l.has("gem"):   # v1.8l: ore goes into the hold; a base buys it
				var have := GS.add_ore(str(l["gem"]))
				if have == 0:   # v13.266: the hold is full: it stays out there
					if l.get("full_said", false) == false: message.emit("Cargo hold full (%s). Tap HOLD to drop something, or sell at a base." % GS.hold_text())
					l["full_said"] = true
					continue
				_popup(n.global_position, "%s x%d IN HOLD" % [str(l["gem"]).to_upper(), have], Color(1.0, 0.85, 0.35))
				if have == 1: message.emit("%s is in your hold. Sell it at any station or planet base, under YOUR SHIP." % Data.ORE_NAME.get(l["gem"], "Ore"))
			else:
				GS.add_credits(int(l["value"]))
				_popup(n.global_position, "+%d cr" % int(l["value"]), Color(1.0, 0.85, 0.35))
			Sfx.play("pickup", -6.0)
			n.queue_free()
			loot.remove_at(i)
		elif l["life"] <= 0.0:
			n.queue_free()
			loot.remove_at(i)

# ---------------------------------------------------------------- v1.7z mech first-person view
var fpv: Node3D = null            # the mech's own arms and rifle, held in front of the camera
var fpv_skel: Skeleton3D = null
var fpv_gun: Node3D = null
var fpv_muzzle := Vector3.ZERO    # (in fpv space)
var zoomed := false               # looking down the scope
var _fpv_base := Vector3.ZERO
var _fpv_sway := Vector2.ZERO
var _fpv_kick := 0.0
var _fpv_walk := 0.0

## v1.8h (owner): the mech carries the same gun in its right hand when seen from outside, pointing where it flies.
var hand_gun: Node3D = null
var _hand_model: Node3D = null
func _sync_hand_gun() -> void:
	var want: bool = GS.form == "mech" and is_instance_valid(model) and model.visible and player_vis.get("mech", false)
	# v13.523 (owner: "my weapon is floating in front of me ... it's not holding the weapon"): when the clip-driven arms
	# hold the rifle (Sections.hold_rifle), this older second gun and its arm pull are left out: they fought the clip,
	# moving the arms off the rifle and drawing a second gun in front of the mech
	var clip_rifle = player_vis.get("rifle")
	if clip_rifle != null and is_instance_valid(clip_rifle): want = false
	if want and (hand_gun == null or _hand_model != model):
		if is_instance_valid(hand_gun): hand_gun.queue_free()
		hand_gun = _fpv_gun_model()
		hand_gun.name = "HandGun"
		_hand_model = model
		model.add_child(hand_gun)
		var k: float = Data.HAND_GUN_LENGTH / maxf(0.01, float(hand_gun.get_meta("length", 5.0)))
		hand_gun.set_meta("k", k)
	if not want:
		if is_instance_valid(hand_gun):
			hand_gun.queue_free()
		hand_gun = null
		return
	var sk: Skeleton3D = player_vis.get("skel")
	if not is_instance_valid(sk) or player_vis.get("gone_r", false):
		hand_gun.visible = false
		return
	var hb := sk.find_bone("RightHand")
	if hb < 0: return
	hand_gun.visible = transform_t <= 0.0   # (folded away while transforming)
	if transform_t > 0.0: return
	# v1.8h (owner: "hold the gun correctly with both hands"): both arms come up and forward every frame, the right
	# hand on the grip, the left reaching under the barrel (same pose as the first-person arms)
	for pair in [["RightUpperArm", "RightLowerArm"], ["RightLowerArm", "RightHand"], ["LeftUpperArm", "LeftLowerArm"], ["LeftLowerArm", "LeftHand"]]:
		if str(pair[0]).begins_with("Left") and player_vis.get("gone_l", false): continue
		_point_bone(sk, sk.find_bone(pair[0]), sk.find_bone(pair[1]), Data.HAND_GUN_ARM_DIRS[pair[0]])
	var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(hb).origin
	var lb := sk.find_bone("LeftHand")
	var lp: Vector3 = sk.global_transform * sk.get_bone_global_pose(lb).origin if lb >= 0 and not player_vis.get("gone_l", false) else hp - player.global_basis.z * 3.0
	var fwd := -player.global_basis.z
	var along := lp - hp   # the barrel runs from the right hand past the left one
	var dir := (fwd * 2.0 + along.normalized()).normalized() if along.length() > 0.3 else fwd
	var k2: float = hand_gun.get_meta("k", 1.0)
	var mid := hp + dir * (Data.HAND_GUN_LENGTH * 0.18) + player.global_basis.y * Data.HAND_GUN_LIFT
	hand_gun.global_transform = Transform3D(Basis.looking_at(dir, player.global_basis.y).scaled(Vector3.ONE * k2), mid)

func mech_fpv() -> bool:
	return GS.view == "cockpit" and GS.form == "mech" and transform_t <= 0.0 and is_instance_valid(player) and is_instance_valid(cam)

func toggle_zoom() -> bool:
	zoomed = mech_fpv() and not zoomed
	return zoomed

## Keep the arms there only while looking out of the mech; sway them with the sticks, bob them while walking, kick on shots.
func _sync_fpv(dt: float) -> void:
	var want := mech_fpv()
	if want and fpv == null: _build_fpv()
	if not want:
		zoomed = false
		if fpv != null:
			fpv.queue_free()
			fpv = null
		return
	if fpv == null: return
	fpv.visible = not zoomed
	var stick: Vector2 = aim if controls else Vector2.ZERO
	_fpv_sway = _fpv_sway.lerp(stick, minf(1.0, dt * 5.0))
	var walking: float = clampf(vel.length() / 30.0, 0.0, 1.0)
	_fpv_walk += dt * (4.0 + 6.0 * walking)
	var bob: float = sin(_fpv_walk) * Data.FPV_BOB * walking
	_fpv_kick = maxf(0.0, _fpv_kick - dt * 6.0)
	fpv.position = _fpv_base + Vector3(-_fpv_sway.x * Data.FPV_SWAY.x, -_fpv_sway.y * Data.FPV_SWAY.y + bob, _fpv_kick * Data.FPV_KICK)
	fpv.rotation = Vector3(_fpv_sway.y * 0.08 + _fpv_kick * 0.06, -_fpv_sway.x * 0.1, _fpv_sway.x * 0.06)

## A shot from the rifle: it kicks back and flashes at the muzzle.
func fpv_shot() -> void:
	if fpv == null or not fpv.visible: return
	_fpv_kick = 1.0
	_spark(fpv.global_transform * fpv_muzzle, Color(0.55, 0.9, 1.0), 2.6, 0.08)

func _build_fpv() -> void:
	fpv = Node3D.new()
	fpv.name = "MechFPV"
	cam.add_child(fpv)
	var body := _player_mech_model()   # v1.9i: the fitted arms show in first person too
	fpv.add_child(body)
	_shadows_off(body)
	fpv_skel = Sections._find_skeleton(body)
	var hand_r := Vector3(0.6, -1.4, -2.0)
	var hand_l := Vector3(-0.3, -1.3, -3.4)
	if fpv_skel != null:
		var sk := fpv_skel
		for bn in ["Head", "Neck", "LeftUpperLeg", "RightUpperLeg"]:
			var bi := sk.find_bone(bn)
			if bi >= 0: sk.set_bone_pose_scale(bi, Vector3.ONE * 0.0001)
		for pair in [["RightUpperArm", "RightLowerArm"], ["RightLowerArm", "RightHand"], ["LeftUpperArm", "LeftLowerArm"], ["LeftLowerArm", "LeftHand"]]:
			_point_bone(sk, sk.find_bone(pair[0]), sk.find_bone(pair[1]), Data.FPV_ARM_DIRS[pair[0]])
		# the eye sits where the neck was: move the whole body so its neck is just behind the camera
		var neck := sk.find_bone("Neck")
		if neck >= 0:
			var nw: Vector3 = sk.global_transform * sk.get_bone_global_pose(neck).origin
			body.position -= fpv.to_local(nw) - Vector3(0, -0.35, 0.5)
		var hr := sk.find_bone("RightHand")
		var hl := sk.find_bone("LeftHand")
		if hr >= 0: hand_r = fpv.to_local(sk.global_transform * sk.get_bone_global_pose(hr).origin)
		if hl >= 0: hand_l = fpv.to_local(sk.global_transform * sk.get_bone_global_pose(hl).origin)
	fpv_gun = _fpv_gun_model()
	fpv.add_child(fpv_gun)
	# the rifle sits in the right hand and runs forward past the left one
	var along := (hand_l - hand_r)
	along.x *= 0.4
	var gdir := Vector3(-0.06, 0.03, -1.0).normalized()
	if fpv_gun.has_meta("real"):   # v1.8h: the owner's gun, sized to FPV_GUN_LENGTH, its middle just ahead of the right hand
		var k: float = Data.FPV_GUN_LENGTH / maxf(0.01, float(fpv_gun.get_meta("length")))
		fpv_gun.transform = Transform3D(Basis.looking_at(gdir, Vector3.UP).scaled(Vector3.ONE * k), hand_r + Data.FPV_GUN_GRIP)
		fpv_muzzle = fpv_gun.transform * (fpv_gun.get_meta("muzzle") as Vector3)
	else:
		fpv_gun.transform = Transform3D(Basis.looking_at(gdir, Vector3.UP).scaled(Vector3.ONE * Data.FPV_GUN_SCALE), hand_r + Vector3(-0.15, 0.2, 0.1))
		fpv_muzzle = fpv_gun.transform * Vector3(0, 0.1, -4.6)
	_fpv_base = Vector3.ZERO

## Point a bone (and so its whole limb) along a direction in the model's own axes.
func _point_bone(sk: Skeleton3D, b: int, child: int, dir: Vector3) -> void:
	if b < 0 or child < 0: return
	var gp := sk.get_bone_global_pose(b)
	var cp := sk.get_bone_global_pose(child)
	var cur := (cp.origin - gp.origin).normalized()
	var to := dir.normalized()
	if cur.length() < 0.5 or cur.is_equal_approx(to): return
	var q := Quaternion(cur, to)
	sk.set_bone_global_pose(b, Transform3D(Basis(q) * gp.basis, gp.origin))

func _shadows_off(n: Node) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _shadows_off(c)

## v1.8h: the owner's gun model when it is here (mechs pack), else the code-made rifle. Meta: real, length, muzzle.
func _fpv_gun_model() -> Node3D:
	if not ResourceLoader.exists(Data.FPV_GUN_MODEL): return _fpv_rifle()
	var ps := load(Data.FPV_GUN_MODEL) as PackedScene
	if ps == null: return _fpv_rifle()
	var g := Node3D.new()
	g.name = "Rifle"
	var inst: Node3D = ps.instantiate()
	g.add_child(inst)
	_shadows_off(inst)
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	inst.rotation.y = deg_to_rad(Data.FPV_GUN_YAW)   # (the model's barrel points +Z: turned so it fires along -Z)
	inst.position = -(Basis(Vector3.UP, deg_to_rad(Data.FPV_GUN_YAW)) * box.get_center())
	g.set_meta("real", true)
	g.set_meta("length", box.size.z)
	g.set_meta("muzzle", Vector3(0, box.size.y * 0.1, -box.size.z * 0.5))
	return g

## The rifle: blocky, white plates over black, cyan glow strips and a scope (concept art). Its muzzle is at -Z.
func _fpv_rifle() -> Node3D:
	var g := Node3D.new()
	g.name = "Rifle"
	var col: Dictionary = Data.FPV_GUN_COLORS
	var parts := [   # [size, centre, colour key]
		[Vector3(0.55, 0.6, 2.2), Vector3(0, 0.1, -0.9), "body"],      # receiver
		[Vector3(0.62, 0.22, 1.6), Vector3(0, 0.48, -0.8), "dark"],     # top rail
		[Vector3(0.3, 0.3, 2.2), Vector3(0, 0.12, -3.0), "dark"],       # barrel
		[Vector3(0.44, 0.44, 0.5), Vector3(0, 0.12, -4.2), "body"],     # muzzle brake
		[Vector3(0.3, 0.8, 0.35), Vector3(0, -0.45, -0.2), "dark"],     # grip
		[Vector3(0.45, 0.7, 0.4), Vector3(0, -0.35, -1.2), "body"],     # magazine
		[Vector3(0.5, 0.55, 0.9), Vector3(0, 0.05, 0.55), "dark"],      # stock
		[Vector3(0.42, 0.42, 0.9), Vector3(0, 0.85, -0.6), "dark"],     # scope body
		[Vector3(0.6, 0.14, 0.12), Vector3(0.0, 0.12, -1.4), "glow"],   # glow strip
		[Vector3(0.06, 0.08, 1.4), Vector3(0.29, 0.1, -0.9), "glow"],   # side glow
		[Vector3(0.06, 0.08, 1.4), Vector3(-0.29, 0.1, -0.9), "glow"],
		[Vector3(0.34, 0.34, 0.05), Vector3(0, 0.85, -1.06), "glow"],   # scope lens
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pt[0]
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = col[pt[2]]
		m.roughness = 0.5 if pt[2] != "glow" else 0.2
		if pt[2] == "glow":
			m.emission_enabled = true
			m.emission = col["glow"]
			m.emission_energy_multiplier = 2.5
		mi.material_override = m
		mi.position = pt[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
	return g

## Chase camera or first-person cockpit.
func set_view(v: String) -> void:
	GS.view = v
	if is_instance_valid(model): model.visible = v != "cockpit"
	_update_camera(1.0, true)

# ---------------------------------------------------------------- targeting / queries
func _nearest_enemy(max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for e in enemies:
		if not board_known(e): continue
		var d: float = e["node"].global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = e["node"]
	return best

func _auto_target() -> void:
	# keep a manually chosen non-enemy target while nothing is coming at you; otherwise pick the nearest hostile ahead.
	# v1.6g: a waypoint, GPS stop or mission marker is never "chosen": when hostiles are near, they get targeted, so a
	# job's enemies get the red brackets, the aim box and missile lock like any others.
	if target != null and is_instance_valid(target) and target.get_meta("kind", "") != "enemy":
		var soft: bool = target.get_meta("kind", "") == "waypoint" or target == nav_dest or target == _mission_marker or target == waypoint
		if not soft and not _hostiles_on_you(): return
	var best: Node3D = null
	var score := -1.0
	for e in enemies:
		var n: Node3D = e["node"]
		if not board_known(e): continue
		var to := n.global_position - player.global_position
		var d := to.length()
		if d > 1100.0: continue
		var s := (-player.global_basis.z).dot(to.normalized()) + 600.0 / maxf(d, 1.0)
		if s > score:
			score = s
			best = n
	if best == null:   # v1.8c (owner): the job's gold-marked enemy is your target even from far off (red box, lead box, locks)
		var mw := mission_waypoint()
		if not mw.is_empty() and is_instance_valid(mw.get("node")) and (mw["node"] as Node3D).get_meta("kind", "") == "enemy": best = mw["node"]
	if best != null or target == null or not is_instance_valid(target) or target.get_meta("kind", "") == "enemy": target = best

## Any hostile (red contact) within 1100 m that has turned on you?
func _hostiles_on_you() -> bool:
	for e in enemies:
		var n: Node3D = e["node"]
		if n.get_meta("kind", "") == "enemy" and e.get("aggro", false) and n.global_position.distance_to(player.global_position) < 1100.0: return true
	return false

func targetables() -> Array:
	var out: Array = []
	var list := enemies.duplicate()
	list.sort_custom(func(a, b): return a["node"].global_position.distance_to(player.global_position) < b["node"].global_position.distance_to(player.global_position))
	for e in list: if board_known(e): out.append(e["node"])
	out.append(station)
	out.append(planet)
	for g in gates: out.append(g)
	for x in extras: out.append(x)
	if is_instance_valid(beacon): out.append(beacon)
	return out

## Job J (Freelancer "target closest enemy"): the nearest hostile; with none around, the nearest thing you can target.
func target_closest() -> Node3D:
	var best := _nearest_enemy(INF)
	if best == null:
		var bd := INF
		for n in targetables():
			if n == null or not is_instance_valid(n): continue
			var d: float = n.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = n
	if best != null:
		target = best
		message.emit("Target: %s" % best.name)
	return best

## v1.8u (owner: every enemy can be picked): choose this ship as your target (a tap on its box, or TARGET).
func pick_target(n: Node3D) -> void:
	target = n
	message.emit("Target: %s" % n.name)

func cycle_target() -> void:
	var list := front_targets()   # v13.143: the next one in front of you
	if list.is_empty(): return
	var i := list.find(target)
	target = list[(i + 1) % list.size()]
	message.emit("Target: %s" % target.name)

func dock_candidate() -> Node3D:
	if not surface_mode and sys["station"].get("nodock", false): return null
	if not surface_mode and SystemBuilder.is_enemy_space(sys) and GS.form != "mech": return null   # v6.2 (owner): you cannot dock in enemy space (v12.3: a mech docks to infiltrate)
	var p := player.global_position
	if p.distance_to(station.global_position) < DOCK_RANGE_STATION: return station
	if p.distance_to(dock_point(station)) < DOCK_RANGE_STATION: return station
	if hull_distance(station) < DOCK_RANGE_STATION: return station   # v10.10 (owner: "I can't dock at the station"): the stations are twice the size now, so close to ANY side of the hull counts
	var surf := p.distance_to(planet.global_position) - float(planet.get_meta("radius"))
	if surf < DOCK_RANGE_PLANET: return planet
	for pl in platforms:   # v1.9b: the other planets' docking platforms
		if is_instance_valid(pl) and minf(p.distance_to(pl.global_position), p.distance_to(dock_point(pl))) < DOCK_RANGE_STATION: return pl
	for ds in docks3d:   # v1.9d: the system's other stations that wear the owner's 3D model
		if not is_instance_valid(ds): continue
		if minf(p.distance_to(ds.global_position) - float(ds.get_meta("radius")), p.distance_to(dock_point(ds))) < DOCK_RANGE_STATION + Data.DOCK3D_PAD: return ds
		if hull_distance(ds) < DOCK_RANGE_STATION: return ds   # v12.6 (owner: "I can't even dock at that station"): the hull stopped you short from some sides
	return null

## v1.4u: which ONE prompt the ship gets: "dock", "jump", "lane" or "". When a station (or planet) and a trade-lane
## ring are both in reach, the NEARER one wins, so the two no longer fight: fly at the ring for the lane, fly in
## close for the dock.
func prompt() -> String:
	var dc := dock_candidate()
	var lc: Dictionary = lane_candidate() if lane.is_empty() else {}
	if not lane.is_empty(): return "lane"
	if formation_on(): return "form_break"   # v13.164
	var lch := lift_choice()   # v13.175: in a station's lift: up / down
	if not lch.is_empty(): return "lift_up" if not (lch["up"] as Array).is_empty() else "lift_down"
	if not spot_near().is_empty(): return "spot"   # v13.165: a station service you walked up to
	if board_ready: return "board"   # v13.69 (owner): at the boarding ship with its shield down, BOARD comes first
	if not talk_candidate().is_empty(): return "guard_talk"   # v13.144: a card carrier on a friendly ship
	if granted_dock_near() != null: return "board"   # v13.144: a friendly fleet ship that let you aboard
	if dc != null:
		if not lc.is_empty() and player.global_position.distance_to(lc["pos"]) < dock_distance(dc): return "lane"
		return "dock"
	if gate_in_range(): return "jump"
	if driving and at_garage(): return "store_car"   # v13.285
	if not ride.is_empty(): return "get_off"   # v13.350: on the bus
	if driving: return "eject"   # v13.283: get out of the car you took
	if at_safehouse(): return "rest"   # v13.285
	if on_foot and at_garage() and not GS.garage.is_empty(): return "take_car"
	if on_foot and not bus_candidate().is_empty() and not near_parked(): return "ride"   # v13.350: a bus: ride it
	if on_foot and not car_candidate().is_empty() and not near_parked(): return "steal"
	if on_foot or (fleet_mech() and escape_pilot and is_instance_valid(parked)): return "enter" if near_parked() else ""   # v12.39
	if not board_candidate().is_empty() or not facility_candidate().is_empty() or not tower_candidate().is_empty(): return "board"   # v11.60 (owner); v11.96: ENTER a facility
	if can_eject(): return "eject"
	return "lane" if not lc.is_empty() else ""

## How far the ship is from being docked with this station or planet (station: its body or docking mouth; planet: its surface).
func dock_distance(n: Node3D) -> float:
	var p := player.global_position
	if n == planet: return p.distance_to(planet.global_position) - float(planet.get_meta("radius"))
	return minf(minf(p.distance_to(n.global_position), p.distance_to(dock_point(n))), hull_distance(n))

## v10.10: how far the ship is from a station's hull (its model's box), INF when it has no box.
func hull_distance(n: Node3D) -> float:
	if not is_instance_valid(n) or not n.has_meta("box_aabb") or not is_instance_valid(n.get_meta("box_holder", null)): return INF
	var hd: Node3D = n.get_meta("box_holder")
	var bb: AABB = n.get_meta("box_aabb")
	var lp: Vector3 = hd.global_transform.affine_inverse() * player.global_position
	var q := Vector3(clampf(lp.x, bb.position.x, bb.end.x), clampf(lp.y, bb.position.y, bb.end.y), clampf(lp.z, bb.position.z, bb.end.z))
	return (hd.global_transform * q).distance_to(player.global_position)

func gate_in_range() -> bool:
	return player.global_position.distance_to(near_gate().global_position) < GATE_RANGE

## The gate closest to the ship: the one the JUMP button uses.
func near_gate() -> Node3D:
	var best: Node3D = gate
	var bd := INF
	for g in gates:
		var d := player.global_position.distance_to(g.global_position)
		if d < bd:
			bd = d
			best = g
	return best

func distance_to(n: Node3D) -> float:
	if n == planet: return maxf(0.0, player.global_position.distance_to(planet.global_position) - float(planet.get_meta("radius")))
	return player.global_position.distance_to(n.global_position)

func target_shield() -> float:
	if target == null: return -1.0
	var e := _enemy_entry(target)
	if e.is_empty() or float(e["sh_max"]) <= 0.0: return -1.0
	return float(e["sh"]) / float(e["sh_max"])

func target_health() -> float:
	if target == null: return -1.0
	var e := _enemy_entry(target)
	if e.is_empty(): return -1.0
	return float(e["hp"]) / float(e["max"])

## Hostiles that are actually on you (they have seen you and are within fighting range): drives the battle music.
func hostiles_engaged(r := 1500.0) -> int:
	var c := 0
	for e in enemies:
		if e.get("aggro", false) and is_instance_valid(e["node"]) and e["node"].global_position.distance_to(player.global_position) < r: c += 1
	return c

## v1.9k: how dangerous the fight is: 2 = a boss, a named leader or a rank 4+ pilot is on you, 1 = an ordinary fight.
func engaged_tier(r := 1500.0) -> int:
	var t := 0
	for e in enemies:
		if not (e.get("aggro", false) and is_instance_valid(e["node"]) and e["node"].global_position.distance_to(player.global_position) < r): continue
		t = maxi(t, 2 if (e.get("boss_mech", false) or e["def"].get("capital", false) or e.has("bounty") or int(e.get("rank", 0)) >= Data.EPIC_RANK) else 1)
	return t

func hostiles_near(r: float) -> int:
	var c := 0
	for e in enemies:
		if e["node"].global_position.distance_to(player.global_position) < r: c += 1
	return c

# ---------------------------------------------------------------- planet surface mode
## Build one planet tile as the play area. Reuses all of the flight, combat, HUD and docking code; only the world
## around the player is different. planet/gate become hidden placeholders; the tile's town pad is the dockable "station".
func setup_surface(pid: String, t: int) -> void:
	Packs.request(PilotRig.PACK)   # v12.44: your pilot, ready for EJECT
	surface_mode = true
	planet_id = pid
	sun_surface = Surface.is_sun(pid)
	if sun_surface: Sfx.play("star_jump", 0.0)   # v13.522: diving into the corona
	sys_id = Surface.PLANETS[pid]["system"]
	sys = Data.SYSTEMS[sys_id]
	_rng.seed = hash(pid)
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(Data.BOLT_CORE_W, Data.BOLT_CORE_W, Data.BOLT_LEN)
	_bolt_halo = BoxMesh.new()
	_bolt_halo.size = Vector3(Data.BOLT_HALO_W, Data.BOLT_HALO_W, Data.BOLT_LEN * 1.3)
	_build_surface_env()
	var far := Vector3(0, -1000000, 0)
	planet = _placeholder(sys["planet"]["name"], "planet", far, sys["planet"])
	gate = _placeholder(sys["gate"]["name"], "gate", far, sys["gate"])
	gates = [gate]
	station = _placeholder("-", "none", far, {})
	nebula_center = far
	nebula_radius = 1.0
	belt_center = far
	belt_radius = 0.0
	_build_player()
	load_tile(t)
	_planet_rift()
	place_player("port")

## v6.5 (owner): a planet can hold a RIFT gate inside a cloud on its surface; it leads to another planet's surface
## (most of them in the unknown areas). Only the main planet of a system has one (SystemBuilder.planet_rift).
var planet_rift_gate: Node3D = null
func _planet_rift() -> void:
	var to_pid: String = SystemBuilder.planet_rift(planet_id)
	if to_pid == "" or not Surface.PLANETS.has(to_pid): return
	var to_sys: String = str(Surface.PLANETS[to_pid]["system"])
	var p: Vector3 = Data.PLANET_RIFT_POS
	var R: float = Data.RIFT_POOL_R * Data.GATE_GROW
	# v12.83 (owner: "found on the planet's surface, even underwater, or on the side of a wall, or on the ceiling"): where
	# this planet's rift opens, the same every visit: in the ground (facing the sky), on the sea bed, on a cliff wall, or
	# under a rock roof (facing down)
	var spots: Array = ["ground", "wall", "ceiling"]
	if _water and _ground(p.x, p.z) < -R * 0.15: spots = ["underwater", "underwater", "wall"]
	var how: String = spots[hash(planet_id + ":rift") % spots.size()]
	if force_rift_spot != "": how = force_rift_spot   # (tests)
	rift_spot = how
	var gy: float = _ground(p.x, p.z)
	var top := gy   # (the highest ground under its whole disc: it lies on top of the hills, never inside them)
	for i in 24:
		var aa := TAU * i / 24.0
		for rr in [0.35, 0.7, 1.0]: top = maxf(top, _ground(p.x + cos(aa) * R * rr, p.z + sin(aa) * R * rr))
	var face := Vector3.UP
	match how:
		"ground": p.y = top + Data.RIFT_POOL_R * 0.75   # (its funnel sinks R x 0.7: kept clear of the hills)
		"underwater": p.y = top + Data.RIFT_POOL_R * 0.75
		"wall":
			p.y = gy + R * 0.95
			face = Vector3(-1, 0, 1).normalized()
		"ceiling":
			p.y = gy + R * 0.75 + 80.0   # (v12.87: the bigger tear's roof stays under the sky ceiling)
			face = Vector3.DOWN
	_build_gate({"id": planet_id + "_gate_rift", "name": "%s Rift" % Surface.PLANETS[to_pid]["name"], "pos": p, "to": to_sys,
		"gkind": "rift", "planet_to": to_pid})
	planet_rift_gate = gates[gates.size() - 1]
	planet_rift_gate.look_at(p - face, Vector3.FORWARD if absf(face.y) > 0.9 else Vector3.UP)   # (its open side, +Z, faces out)
	gates = [planet_rift_gate]
	gate = planet_rift_gate
	_rift_rock(planet_rift_gate, how, R)

static var force_rift_spot := ""
var rift_spot := ""   # v12.83: where this planet's rift opens (ground / underwater / wall / ceiling)
## v12.83: the rock it opens in: a cliff behind a wall rift, a great overhang (on two pillars) over a ceiling rift, a ring
## of broken ground round one in the ground
func _rift_rock(g: Node3D, how: String, R: float) -> void:
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.3, 0.28, 0.27)
	rock.roughness = 0.95
	var fn := FastNoiseLite.new()
	fn.seed = hash(planet_id) % 1000
	fn.frequency = 1.6
	fn.fractal_octaves = 4
	# a lump of rock: a sphere pushed in and out by noise (craggy, never a box), stretched to size
	var lump := func(size: Vector3, at: Vector3, flat: bool) -> void:
		var sm := SphereMesh.new()
		sm.radial_segments = 40
		sm.rings = 20
		var mdt := MeshDataTool.new()
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.get_mesh_arrays())
		mdt.create_from_surface(am, 0)
		for i in mdt.get_vertex_count():
			var v := mdt.get_vertex(i)
			var n := fn.get_noise_3dv(v * 1.0 + at * 0.001)
			var k := 1.0 + n * 0.45 + 0.15 * fn.get_noise_3dv(v * 4.0)
			if flat and v.z > 0.25: k *= 0.6   # (the face toward the whirlpool is cut flatter)
			mdt.set_vertex(i, v * k)
		var out := ArrayMesh.new()
		mdt.commit_to_surface(out)
		var st := SurfaceTool.new()
		st.create_from(out, 0)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = rock
		mi.scale = size
		mi.position = at
		g.add_child(mi)
	match how:
		"wall":   # a cliff behind it (gate space: +Z out of the cliff)
			lump.call(Vector3(R * 2.0, R * 1.7, R * 0.7), Vector3(0, R * 0.1, -R * 0.75), true)
			lump.call(Vector3(R * 0.9, R * 0.8, R * 0.6), Vector3(R * 1.4, -R * 0.5, -R * 0.4), false)
			lump.call(Vector3(R * 0.8, R * 0.7, R * 0.5), Vector3(-R * 1.3, R * 0.7, -R * 0.4), false)
		"ceiling":   # the rock roof above (behind the gate: -Z) on two craggy pillars down to the ground (+Z is down)
			lump.call(Vector3(R * 2.2, R * 1.9, R * 0.35), Vector3(0, 0, -R * 0.65), true)
			for sx in [-1.0, 1.0]: lump.call(Vector3(R * 0.35, R * 0.35, (R * 0.75 + 80.0) * 0.55), Vector3(sx * R * 1.45, sx * R * 0.2, R * 0.6), false)

## Arriving through a planet rift: come out of this planet's own rift gate.
func place_at_rift() -> void:
	if planet_rift_gate == null: return
	player.global_position = planet_rift_gate.global_position + planet_rift_gate.global_basis.z * maxf(150.0, float(planet_rift_gate.get_meta("radius", 150.0)) * 0.35)   # (v12.83: clear of the huge whirlpool)
	_face(planet_rift_gate.global_basis.z)
	vel = -player.global_basis.z * 30.0
	_update_camera(1.0, true)

func _placeholder(nm: String, kind: String, at: Vector3, info: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.visible = false
	n.set_meta("kind", kind)
	n.set_meta("radius", 1.0)
	n.set_meta("info", info)
	add_child(n)
	n.global_position = at
	return n

## v13.366: a Breath of the Wild test world: soft blue haze from a few hundred metres out (aerial perspective, so far
## hills fade into the sky), softer shadows, and the wind grass round you (BotwGrass).
var botw_grass: Node3D
var botw_flora: Node3D   # v13.367: trees, rocks, flowers' neighbours, campfires, wind leaves (BotwFlora)
func _botw_setup() -> void:
	if not surface_mode or not Surface.botw(planet_id):
		if is_instance_valid(botw_grass): botw_grass.queue_free()
		if is_instance_valid(botw_flora): botw_flora.queue_free()
		return
	if is_instance_valid(env) and env.environment:
		var e := env.environment
		e.fog_enabled = true
		e.fog_mode = Environment.FOG_MODE_DEPTH
		e.fog_depth_begin = Data.BOTW_FOG.x
		e.fog_depth_end = Data.BOTW_FOG.y
		e.fog_depth_curve = 1.0   # (v13.376: 0.8 and the sky in the haze whited out the whole view in phone browsers)
		if Surface.green_land(planet_id, tile) > 0.0: e.fog_light_color = Data.BOTW_HAZE   # (v13.375: other worlds keep their own air colour)
		e.fog_aerial_perspective = 0.0
		e.fog_sky_affect = 0.0
		e.ambient_light_energy = 1.0
		# v13.372 (owner: "here looks cheap", C): Breath of the Wild light on PC: a filmic tone, soft bloom round the
		# bright sky and sunlit leaves, a little more colour. Phones keep the plain light (they still run smooth).
		var phone_like := DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
		if Data.BOTW_PC_LIGHT and not phone_like and not OS.has_feature("web"):   # (v13.376: in phone browsers it whited the whole view)
			e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			e.tonemap_exposure = Data.BOTW_EXPOSURE
			e.glow_enabled = true
			e.glow_intensity = Data.BOTW_GLOW.x
			e.glow_bloom = Data.BOTW_GLOW.y
			e.glow_hdr_threshold = 0.85
			e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
			e.adjustment_enabled = true
			e.adjustment_saturation = Data.BOTW_SATURATION
			e.adjustment_contrast = 1.04
	if not is_instance_valid(botw_grass):
		botw_grass = BotwGrass.new()
		botw_grass.name = "BotwGrass"
		add_child(botw_grass)
	(botw_grass as BotwGrass).setup(self)
	if not is_instance_valid(botw_flora):
		botw_flora = BotwFlora.new()
		botw_flora.name = "BotwFlora"
		add_child(botw_flora)
	(botw_flora as BotwFlora).setup(self)

func _build_surface_env() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky = ProceduralSkyMaterial.new()
	sky.sky_material = _sky
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# depth fog: clear up close, thick toward the tile edge so the end of the terrain is never seen
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_density = 1.0
	e.fog_depth_begin = 1300.0
	e.fog_depth_end = 4300.0
	e.fog_depth_curve = 1.6
	e.fog_sky_affect = 0.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)
	cam = Camera3D.new()
	cam.far = 9000.0
	cam.near = 0.5
	cam.fov = 70.0
	cam.current = true
	cam.top_level = true   # v9.1 (see _pre_draw)
	add_child(cam)

## Swap the loaded tile: frees the old tile, its enemies and effects, builds the new one. The player is untouched.
## keep: offset to carry things near the player into the new tile (seamless border crossing); Vector3.INF = free all.
func load_tile(t: int, keep := Vector3.INF) -> void:
	tile = t
	_botw_setup()
	var pp := player.global_position if is_instance_valid(player) else Vector3.ZERO
	for arr in [enemies, loot, missiles_live, enemy_missiles, mines_live, bolts, enemy_mines]:
		for i in range(arr.size() - 1, -1, -1):
			var d: Dictionary = arr[i]
			var nd: Node3D = d["node"]
			if keep != Vector3.INF and is_instance_valid(nd) and nd.global_position.distance_to(pp) < 1800.0:
				nd.global_position -= keep   # comes along across the border
				if d.has("home"): d["home"] = (d["home"] as Vector3) - keep
				continue
			if is_instance_valid(nd): nd.queue_free()
			arr.remove_at(i)
	if keep == Vector3.INF or (target != null and not is_instance_valid(target)): target = null
	autopilot = null
	var carried := {}   # v1.7d: crossing a border, the block regions round you come along (no rebuild, no gap)
	if keep != Vector3.INF:
		var sh := Vector2i(roundi(keep.x / Surface.TILE), roundi(keep.z / Surface.TILE))
		for k in _regions:
			var f: BlockField = _regions[k]
			if not is_instance_valid(f): continue
			var nk := Vector4i(k.x - sh.x, k.y - sh.y, k.z, k.w)
			if absi(nk.x) > 1 or absi(nk.y) > 1: continue
			f.get_parent().remove_child(f)
			f.reframe(Vector2(-keep.x, -keep.z))
			carried[nk] = f
	if is_instance_valid(tile_root): tile_root.queue_free()
	_regions = {}   # (v1.7a: the rest went with the old tile)
	_smooth = {}   # (v13.366: the fine smooth ground too; rebuilt round you in the new tile)
	if _smooth_building != null:
		_smooth_building.queue_free()
		_smooth_building = null
	if _building != null:
		_building.cancel = true
		_building = null
	tile_root = Surface.build_tile(planet_id, t)
	for k in carried:
		tile_root.add_child(carried[k])
		_regions[k] = carried[k]
	var bfm := tile_root.get_node_or_null("BlockField") as BlockField
	if bfm: bfm.mined.connect(_on_mined)   # v1.6c: gold and diamond pieces to pull in
	_water = Surface.has_water(planet_id, t)
	_edge_warned = false
	add_child(tile_root)
	if Data.TOWER_BREAK:   # v13.471: the city's towers: solid until hit, then blocks, debris, and a top that comes down
		tower_break = TowerBreakScript.new()
		tower_break.name = "TowerBreak"
		tile_root.add_child(tower_break)
		_tower_tile = ""   # (the solids are read afresh for this tile)
		tower_break.setup(self, planet_id, t)
	_faction_buildings()   # v1.9q
	_planet_bases()   # v11.91
	GS.see_sector(planet_id, t)   # v12.61: the planet map's fog lifts over the sectors you fly
	if keep == Vector3.INF or true: _tile_patrols()   # v12.54
	if patrols_on and Data.PLANET_PATROLS: _tile_wild_capital()   # v12.58
	var b := Surface.biome(planet_id, t)
	var cols := {"sky": b["sky"], "horizon": b["horizon"], "fog": b["fog"]}
	if keep == Vector3.INF: _apply_sky(cols, 1.0)
	else:
		# seamless crossing: the sky and fog drift to the new biome's colours over a few seconds
		var from := {"sky": _sky.sky_top_color, "horizon": _sky.sky_horizon_color, "fog": env.environment.fog_light_color}
		var tw := create_tween()
		tw.tween_method(func(k: float): _apply_sky({"sky": (from["sky"] as Color).lerp(cols["sky"], k), "horizon": (from["horizon"] as Color).lerp(cols["horizon"], k), "fog": (from["fog"] as Color).lerp(cols["fog"], k)}, 1.0), 0.0, 1.0, 3.0)
	if is_instance_valid(station) and station.get_meta("kind", "") == "station": station.queue_free()
	var locs := Surface.locations_in(planet_id, t)
	if locs.is_empty():
		station = _placeholder("-", "none", Vector3(0, -1000000, 0), {})
	else:
		var l: Dictionary = locs[0]
		station = Node3D.new()
		station.name = l["name"]
		station.set_meta("kind", "station")
		station.set_meta("info", l)
		station.set_meta("radius", 40.0)
		add_child(station)
		station.global_position = Vector3(l["pos"].x, Surface.pad_top(planet_id, t) + 20.0, l["pos"].y)
	# a patrol over this tile (ships, sometimes a mech)
	var prng := RandomNumberGenerator.new()
	prng.seed = hash("%s%d" % [planet_id, t])
	var c := Vector3(prng.randf_range(-1400, 1400), 0, prng.randf_range(-1400, 1400))
	c.y = _ground(c.x, c.z) + 260.0
	if enemies.size() < 4: _spawn_rival_patrol(c, 2)   # v1.8o (owner): a planet has only its owner's rival over it
	if keep == Vector3.INF: _update_camera(1.0, true)
	_corners = Surface.wrap_corners(planet_id, t)
	_prepared.clear()

func _apply_sky(c: Dictionary, _k: float) -> void:
	_sky.sky_top_color = c["sky"]
	_sky.sky_horizon_color = c["horizon"]
	_sky.ground_horizon_color = c["fog"]      # below the horizon the sky matches the fog, so the far edge melts away
	_sky.ground_bottom_color = c["fog"]
	env.environment.fog_light_color = c["fog"]
	env.environment.ambient_light_color = c["horizon"]

var _corners: Array = []
var _prepared := {}
## v1.5a MISSION WAYPOINT: where the mission you carry wants you to go next, as a thing in THIS system.
## {} = no mission. Otherwise {"node", "title" (short name for the marker), "line" (what to do), "hops" (gate jumps left)}.
## A bounty: in another system -> the gate that starts the shortest way there; in its system -> the ship; once the
## ship is down -> the drifting pilot; once the pilot is in your hold -> the station (dock anywhere to be paid).
func mission_waypoint() -> Dictionary:
	if not GS.mission.is_empty(): return Missions.waypoint(self)   # v1.5f: a job from the board (bounties included)
	if not board_mission.is_empty(): return _board_waypoint()   # v13.10: a boarding job is a mission like the others
	var b: Dictionary = GS.bounty
	if b.is_empty() or surface_mode or not is_instance_valid(player): return {}
	var p: Dictionary = Data.roster_pilot(str(b.get("id", "")))
	var who: String = str(p.get("name", "the pilot"))
	if b.get("state", "") == "captured":
		if not is_instance_valid(station): return {}
		return {"node": station, "title": station.name, "line": "Dock at %s to hand %s over for the bounty" % [station.name, who], "hops": 0}
	if b.get("state", "") != "hunt": return {}
	if str(b.get("sys", "")) != sys_id:
		var route: Array = Data.gate_route(sys_id, str(b["sys"]))
		if route.size() < 2: return {}
		for g in gates:
			if is_instance_valid(g) and str((g.get_meta("info", {}) as Dictionary).get("to", "")) == str(route[1]):
				var hops: int = route.size() - 1
				return {"node": g, "title": g.name, "line": "Bounty on %s: %d jump%s to %s. Take the %s" % [who, hops, "" if hops == 1 else "s", Data.SYSTEMS[b["sys"]]["name"], g.name], "hops": hops}
		return {}
	for l in loot:
		if l.get("bounty", "") == b["id"] and is_instance_valid(l["node"]):
			return {"node": l["node"], "title": "%s (pilot)" % who, "line": "TRACTOR %s in" % who, "hops": 0}
	for o in enemies:
		if o.get("bounty", "") == b["id"] and is_instance_valid(o["node"]):
			return {"node": o["node"], "title": who, "line": "Bounty on %s: destroy the ship, then TRACTOR the pilot in" % who, "hops": 0}
	return {}

## v13.10 (owner: "when I accept a boarding mission, it should be in the GPS map on the top like the other ones, with the
## destination in gold"): main keeps this set while you hold a boarding job: {"sys", "title", "node" (the target ship
## once it is out), "power"}. The waypoint is the gate toward its system, then the ship itself.
var board_mission: Dictionary = {}
var board_ready := false   # v13.69 (owner: "there should be a button like on the regular missions so that I can board it"): main sets it when the shield is down and you are at the hull
var board_hits := 0.0   # v13.11: damage your missiles, nukes and mines did to the boarding target (main takes it)
## The boarding target while its shield is up (null otherwise): what your missiles, nukes and mines can damage.
func board_target() -> Node3D:
	var n = board_mission.get("node")
	if n == null or not is_instance_valid(n) or float(board_mission.get("power", 100.0)) <= 50.0: return null
	return n
## How far a point is from the boarding target's hull box (0 = on or in it; INF = no target).
## v13.236: only test the real hull when you're inside (or just round) its box
func board_ship_hull_near(bs: Node3D) -> bool:
	var hh: Vector3 = bs.get_meta("hit_half", Vector3.ONE * float(bs.get_meta("radius", 200.0)) * 0.6)
	var lp: Vector3 = bs.global_transform.affine_inverse() * player.global_position
	var m := float(Data.RETOPO_BOX_PAD) + 40.0
	return absf(lp.x) < hh.x + m and absf(lp.y) < hh.y + m and absf(lp.z) < hh.z + m
func board_hull_dist(p: Vector3) -> float:
	var n = board_mission.get("node")
	if n == null or not is_instance_valid(n): return INF
	var bs: Node3D = n
	var hh: Vector3 = bs.get_meta("hit_half", Vector3.ONE * float(bs.get_meta("radius", 200.0)) * 0.6)
	var lp: Vector3 = bs.global_transform.affine_inverse() * p
	return Vector3(maxf(absf(lp.x) - hh.x, 0.0), maxf(absf(lp.y) - hh.y, 0.0), maxf(absf(lp.z) - hh.z, 0.0)).length()
## A blast of `full` damage at `at` with radius r: the boarding target takes it (less the farther off its hull).
func _board_blast(at: Vector3, r: float, full: float) -> void:
	if board_target() == null: return
	var d := board_hull_dist(at)
	if d < r: board_hits += full * (1.0 - 0.5 * d / maxf(r, 1.0))
func _board_waypoint() -> Dictionary:
	if surface_mode or not is_instance_valid(player): return {}
	var bm := board_mission
	var title := str(bm.get("title", "Boarding job"))
	if str(bm.get("sys", "")) != sys_id:
		var route: Array = Data.gate_route(sys_id, str(bm.get("sys", "")))
		if route.size() < 2: return {}
		for g in gates:
			if is_instance_valid(g) and str((g.get_meta("info", {}) as Dictionary).get("to", "")) == str(route[1]):
				var hops: int = route.size() - 1
				return {"node": g, "title": g.name, "line": "%s: %d jump%s to %s. Take the %s" % [title, hops, "" if hops == 1 else "s", Data.SYSTEMS[bm["sys"]]["name"], g.name], "hops": hops}
		return {}
	var n = bm.get("node")
	if n == null or not is_instance_valid(n): return {}
	if title.begins_with("Deliver"): return {"node": n, "title": (n as Node3D).name, "line": "%s: dock at %s to hand them over and get paid" % [title, (n as Node3D).name], "hops": 0}   # v13.170
	var pw := float(bm.get("power", 100.0))
	var line := ("%s: shoot the ship down to 50%% power (now %d%%), then fly to the hull" % [title, int(ceil(pw))]) if pw > 50.0 else "%s: shield down. Fly to the hull to board" % title
	return {"node": n, "title": (n as Node3D).name, "line": line, "hops": 0}

var escort_node: Node3D = null   # v1.5f: the freighter of an escort mission (null = none out)

## v1.7o (owner: "the GPS doesn't work there"): with a job on, the GPS destination follows the mission waypoint (the
## gate toward it, the target, the next point...) until you pick your own destination on the map.
var gps_mission := false
var _gps_chk := 0.0
func _follow_mission(dt: float) -> void:
	if not gps_mission: return
	_gps_chk -= dt
	if _gps_chk > 0.0: return
	_gps_chk = 0.5
	if GS.mission.is_empty() and GS.bounty.is_empty() and board_mission.is_empty():
		gps_mission = false
		return
	var mw := mission_waypoint()
	if mw.is_empty() or not is_instance_valid(mw.get("node")): return
	if nav_dest != mw["node"] and nav_route.size() <= 1: set_destination(mw["node"])

# ---------------------------------------------------------------- v1.5i GPS: the active destination (point B)
var nav_dest: Node3D = null      # what the GPS is guiding you to NOW = nav_route[0] (stays set when you take the stick)
var nav_start := 0.0             # the distance when this leg started (the GPS bar's full length)
var nav_route: Array = []        # v1.5i stage 2: the stops in order, at most Data.GPS_MAX_STOPS (the last = final destination)
var nav_go := false              # v1.5m: GO: the autopilot flies the whole route, stop after stop (steering cancels it)

## One destination: the route becomes just this stop.
func set_destination(n: Node3D) -> void:
	_drop_markers(nav_route.filter(func(x): return x != n))
	nav_route = [n] if n != null and is_instance_valid(n) else []
	_route_changed()

## ADD WAYPOINT: one more stop at the end (up to GPS_MAX_STOPS; a place already in the route is not added twice).
func add_stop(n: Node3D) -> String:
	if n == null or not is_instance_valid(n): return "Nothing to add."
	if n in nav_route: return "%s is already on your route." % n.name
	if nav_route.size() >= Data.GPS_MAX_STOPS: return "The route holds %d stops. Remove one first." % Data.GPS_MAX_STOPS
	nav_route.append(n)
	_route_changed()
	return "Stop %d: %s." % [nav_route.size(), n.name]

func remove_stop(i: int) -> void:
	if i < 0 or i >= nav_route.size(): return
	_drop_markers([nav_route[i]])
	nav_route.remove_at(i)
	_route_changed()

## Move stop i one place earlier (d = -1) or later (d = 1).
func move_stop(i: int, d: int) -> void:
	var j := i + d
	if i < 0 or j < 0 or i >= nav_route.size() or j >= nav_route.size(): return
	var tmp = nav_route[i]
	nav_route[i] = nav_route[j]
	nav_route[j] = tmp
	_route_changed()

func replace_stop(i: int, n: Node3D) -> void:
	if i < 0 or i >= nav_route.size() or n == null or not is_instance_valid(n): return
	if n in nav_route and nav_route.find(n) != i: return
	_drop_markers([nav_route[i]])
	nav_route[i] = n
	_route_changed()

func clear_route() -> void:
	_drop_markers(nav_route)
	nav_route = []
	_route_changed()

func _route_changed() -> void:
	nav_route = nav_route.filter(func(x): return x != null and is_instance_valid(x))
	var first: Node3D = nav_route[0] if not nav_route.is_empty() else null
	if first != nav_dest: nav_start = distance_to(first) if first != null else 0.0
	nav_dest = first

## A GPS-only marker for a place with no node of its own (a zone's middle, a point): one node per stop.
func nav_marker(p: Vector3, label: String) -> Node3D:
	var m := Node3D.new()
	m.name = label.validate_node_name()
	m.set_meta("kind", "waypoint")
	m.set_meta("radius", 30.0)
	m.set_meta("gps_marker", true)
	add_child(m)
	m.global_position = p
	return m

func _drop_markers(list: Array) -> void:
	for x in list:
		if x != null and is_instance_valid(x) and x.get_meta("gps_marker", false):
			if x == autopilot: autopilot = null
			if x == target: target = null
			x.queue_free()

## Whole route: [distance to the next stop, distance to the end through every stop in order].
func route_lengths() -> Array:
	if nav_route.is_empty() or not is_instance_valid(player): return [0.0, 0.0]
	var first: float = distance_to(nav_route[0])
	var total := first
	for i in range(1, nav_route.size()):
		total += (nav_route[i - 1] as Node3D).global_position.distance_to((nav_route[i] as Node3D).global_position)
	return [first, total]

## The speed the GPS counts on: the lane's while in a trade lane, warp speed at warp, otherwise what you are flying
## now (never less than cruise, so a ship sitting still still gets an honest ETA).
func eff_speed() -> float:
	if not lane.is_empty(): return Data.LANE_SPEED
	if warp_state == "on": return float(GS.ship()["speed"]) * Data.WARP_MULT
	return maxf(speed_now, float(GS.ship()["speed"]) * Data.CRUISE)

func nav_eta() -> float:
	if nav_dest == null or not is_instance_valid(nav_dest): return -1.0
	var pl := nav_plan()
	if pl.get("via", "") == "lane": return float(pl["t"])
	return trip_time(distance_to(nav_dest))

## v11.53 (owner: "ETA 189:59 for 288 km at 9 m/s"): how long a trip of d metres really takes: at warp or in a lane at
## that speed, otherwise the way GO TO flies it (full forward speed, or warp for a long way) - never crawling cruise.
func trip_time(d: float) -> float:
	if not lane.is_empty() or warp_state == "on": return d / maxf(eff_speed(), 1.0)
	return minf(_leg_time(d), d / maxf(speed_now, 1.0))

## v1.5m FASTEST ROUTE to the GPS destination: straight there, or by a trade lane (fly to its mouth, ride it, fly
## on). {via: "direct" | "lane", t, entry, exit, lane_name} with times in seconds; a lane is chosen when it beats
## flying direct by GPS_LANE_GAIN. In a lane already, the rest of the ride is the plan.
func _leg_time(d: float) -> float:
	var sp: float = float(GS.ship()["speed"])
	if d < Data.GPS_WARP_FROM: return d / maxf(sp * Data.FORWARD_MULT, 1.0)
	return Data.WARP_CHARGE + d / maxf(sp * Data.WARP_MULT, 1.0)

func nav_plan() -> Dictionary:
	if nav_dest == null or not is_instance_valid(nav_dest) or not is_instance_valid(player): return {}
	return plan_to(nav_dest.global_position)

## v12.62: the fastest way to a point: straight there, or by the trade lanes (fly to a ring, ride, fly on)
func plan_to(goal: Vector3) -> Dictionary:
	if not is_instance_valid(player): return {}
	var p := player.global_position
	var direct := {"via": "direct", "t": _leg_time(p.distance_to(goal)), "entry": goal, "exit": goal, "lane_name": ""}
	if surface_mode: return direct
	if not lane.is_empty():
		return {"via": "lane", "t": 0.0, "entry": p, "exit": p, "lane_name": "%s - %s" % [lane.get("a", ""), lane.get("b", "")], "riding": true}
	var best := direct
	# v11.11: the lanes are a waypoint network, so the way may take several lanes in a row (lane, short hop, lane).
	# The plan names the FIRST lane (entry / exit); at its end the plan is made again from there.
	var legs := []
	for ln in lanes:
		for way in [["up", 0], ["down", -1]]:
			var rings: Array = ln[way[0]]
			if rings.size() < 2: continue
			var en: Vector3 = rings[0] if way[1] == 0 else rings[-1]
			var ex: Vector3 = rings[-1] if way[1] == 0 else rings[0]
			legs.append([en, ex, en.distance_to(ex) / Data.LANE_SPEED + Data.LANE_RAMP * 2.0, "%s - %s" % [ln["a"], ln["b"]]])
	var tt := []
	var first := []
	for i in legs.size():
		tt.append(_leg_time(p.distance_to(legs[i][0])) + float(legs[i][2]))
		first.append(i)
	for _k in 3:
		for i in legs.size():
			for j in legs.size():
				if i == j: continue
				var c: float = float(tt[i]) + _leg_time((legs[i][1] as Vector3).distance_to(legs[j][0])) + float(legs[j][2])
				if c < float(tt[j]):
					tt[j] = c
					first[j] = first[i]
	for i in legs.size():
		var t: float = float(tt[i]) + _leg_time((legs[i][1] as Vector3).distance_to(goal))
		if t < float(best["t"]) * (Data.GPS_LANE_GAIN if best["via"] == "direct" else 1.0):
			var f: Array = legs[first[i]]
			best = {"via": "lane", "t": t, "entry": f[0], "exit": f[1], "lane_name": f[3], "last_exit": legs[i][1]}
	return best

## v1.5m GO: the autopilot flies the route, every stop in turn.
func route_go() -> String:
	if nav_dest == null or not is_instance_valid(nav_dest): return "No route to fly."
	nav_go = true
	autopilot = nav_dest
	target = nav_dest
	autodock_target = nav_route[-1] if not nav_route.is_empty() else nav_dest   # v12.62: the last stop is docked at
	return "Flying the route: %d stop%s. Steer to take over." % [nav_route.size(), "" if nav_route.size() == 1 else "s"]

func _update_nav() -> void:
	if nav_go and autopilot == null and lane.is_empty() and ap_after_lane == null and not (nav_dest != null and is_instance_valid(nav_dest) and distance_to(nav_dest) < Data.GPS_ARRIVE): nav_go = false   # you took the stick (not: the autopilot just arrived)
	if nav_dest == null and nav_route.is_empty(): return
	if nav_dest == null or not is_instance_valid(nav_dest):
		_route_changed()
		return
	if distance_to(nav_dest) < Data.GPS_ARRIVE:   # this stop reached: on to the next one by itself
		var here: String = str(nav_dest.name)
		_drop_markers([nav_dest])
		nav_route.pop_front()
		_route_changed()
		if nav_dest != null:
			message.emit("GPS: %s reached. Next stop: %s (%d to go)." % [here, nav_dest.name, nav_route.size()])
			if nav_go:   # on to the next stop by itself
				autopilot = nav_dest
				target = nav_dest
		else:
			message.emit("GPS: arrived at %s." % here)
			if nav_go:
				nav_go = false
				autopilot = null
var _mission_marker: Node3D = null

## v1.5f: the marker a mission point is flown to (one at a time, moved to the stage's point).
func mission_point(p: Vector3) -> Node3D:
	if not is_instance_valid(_mission_marker):
		_mission_marker = Node3D.new()
		_mission_marker.name = "Mission point"
		_mission_marker.set_meta("kind", "waypoint")
		_mission_marker.set_meta("radius", 30.0)
		add_child(_mission_marker)
	_mission_marker.global_position = p
	return _mission_marker

## v1.5f: a mission wave: `count` ships of `faction` at `at`, soldiers up to `max_slot`, always hostile to you; with a
## `boss_id` the first ship is that named bounty pilot. Tagged with the stage, so the mission knows when it is gone.
func spawn_mission_group(at: Vector3, faction: String, count: int, max_slot: int, boss_id: String, stage: int, one_rank := false, tier := 2, boss_tier := -1) -> Array:   # v1.8x: one_rank = every ship of that slot; v11.97: fighter level (boss_tier for the target)
	_group_serial += 1
	var out: Array = []
	var pool: Array = Factions.DEFS.get(faction, {}).get("fighter_pool", [])
	for i in count:
		var soldier: Dictionary = {}
		if i == 0 and boss_id != "": soldier = Data.roster_pilot(boss_id)
		else: soldier = _pick_senior(faction, max_slot, max_slot if (i == 0 or one_rank) else mini(max_slot, 2))
		var kind := ""
		if not soldier.is_empty() and Data.ENEMIES.has(str(soldier.get("fighter_primary", ""))): kind = str(soldier["fighter_primary"])
		elif not pool.is_empty(): kind = pool[mini(i, pool.size() - 1)]
		else: kind = sys["enemy"]
		var tr: int = boss_tier if (i == 0 and boss_id != "" and boss_tier > 0) else tier
		kind = tier_fighter(faction, tr, kind)   # v11.87 (owner): bounties and mission elites fly Level 2 (Level 3 at their home); v11.97: per wave
		tier_log.append([faction, tr, kind])
		var e := spawn_unit(kind, at + Vector3(_rng.randf_range(-70, 70), _rng.randf_range(-25, 25), _rng.randf_range(-70, 70)), at)
		e["group"] = _group_serial
		e["mission"] = stage
		e["provoked"] = true   # a mission's targets fight you whatever your standing with their faction
		if not soldier.is_empty(): assign_roster(e, soldier)
		else: _make_generic(e, faction)
		if i == 0 and boss_id != "":
			e["bounty"] = boss_id
			e["node"].name = "%s (bounty)" % soldier["name"]
		out.append(e)
	return out

## v1.8n (owner: enemy mechs): `count` Assault Mechs on foot at a ground job's point. They walk the ground (never fly),
## turn to face you and fire their arm guns and chest cannon up at you; part of the wave (tagged with its stage).
## v1.8o (owner): the patrol over a planet sector: soldiers of the rival of the planet's owner (the same enemy its jobs
## are against), always hostile. A rival with nobody to send leaves the old patrol.
func _spawn_rival_patrol(center: Vector3, count: int) -> Array:
	var f := Missions.enemy_of(sys_id)
	var pool: Array = Factions.DEFS.get(f, {}).get("fighter_pool", [])
	if f == "" or (pool.is_empty() and roster_pick(f, Data.SURFACE_PATROL_SLOT).is_empty()): return _spawn_group(center, count)
	_group_serial += 1
	var out: Array = []
	for i in count:
		var soldier := roster_pick(f, Data.SURFACE_PATROL_SLOT)
		var kind: String = roster_fighter(soldier) if not soldier.is_empty() else str(pool[mini(i, pool.size() - 1)])
		var e := spawn_unit(kind, center + Vector3(_rng.randf_range(-60, 60), _rng.randf_range(-20, 20), _rng.randf_range(-60, 60)), center)
		e["group"] = _group_serial
		e["provoked"] = true
		if not soldier.is_empty(): assign_roster(e, soldier)
		else: _make_generic(e, f)
		out.append(e)
	return out

# ---------------------------------------------------------------- v1.8y planet map and bases
## Metres from this sector's centre to sector t's centre, the short way round the planet.
func surface_offset(t: int) -> Vector3:
	if not surface_mode or boarding: return Vector3.ZERO
	var g := Surface.grid(planet_id)
	var dx := t % g - tile % g
	var dz := t / g - tile / g
	if dx * 2 > g: dx -= g
	elif dx * 2 < -g: dx += g
	if dz * 2 > g: dz -= g
	elif dz * 2 < -g: dz += g
	return Vector3(dx * Surface.TILE, 0.0, dz * Surface.TILE)

## Every base on this planet, where it is from here: [{name, id, tile, x, z, pos}].
func base_spots() -> Array:
	var out: Array = []
	if not surface_mode or boarding: return out
	for l in Surface.PLANETS[planet_id].get("locations", []):
		var t := int(l["tile"])
		var lp: Vector2 = l["pos"]
		out.append({"name": str(l["name"]), "id": str(l.get("id", "")), "tile": t, "x": lp.x, "z": lp.y, "faction": str(l.get("faction", "")),
			"pos": surface_offset(t) + Vector3(lp.x, Surface.pad_top(planet_id, t) + 40.0, lp.y)})
	return out

## v12.0: this planet's facilities, in base_spots' form (they stand in sector 0 at their spot).
func facility_spots() -> Array:
	var out: Array = []
	if not surface_mode or boarding: return out
	for st in Surface.facility_sites(planet_id):
		var sp: Vector2 = st["spot"]
		var ft := int(st.get("tile", 0))
		out.append({"name": str(st["name"]), "id": "", "tile": ft, "x": sp.x, "z": sp.y, "difficulty": int(st.get("difficulty", 1)), "side": _fac_side(st), "faction": str(st.get("faction", "")),
			"pos": surface_offset(ft) + Vector3(sp.x, Surface.pad_top(planet_id, ft) + 40.0, sp.y)})
	return out

## GO TO / the planet map: fly to a base anywhere on the planet (the marker is kept where the base is as you cross sectors).
var surf_goal := {}
var _surf_goal_node: Node3D = null
func set_surface_goal(spot: Dictionary, fly := true) -> Node3D:
	surf_goal = spot.duplicate()
	if not is_instance_valid(_surf_goal_node):
		_surf_goal_node = Node3D.new()
		_surf_goal_node.set_meta("kind", "waypoint")
		_surf_goal_node.set_meta("radius", 30.0)
		add_child(_surf_goal_node)
	_surf_goal_node.name = str(spot.get("name", "Base")).validate_node_name()
	if fly: autopilot = _surf_goal_node
	_place_surface_goal(true)
	return _surf_goal_node

func _place_surface_goal(now := false) -> void:
	if surf_goal.is_empty() or not is_instance_valid(_surf_goal_node): return
	if not now and autopilot != _surf_goal_node and nav_dest != _surf_goal_node:   # arrived, or you took the stick (and it isn't the GPS course): forget it
		surf_goal = {}
		return
	var t := int(surf_goal["tile"])
	_surf_goal_node.global_position = surface_offset(t) + Vector3(float(surf_goal["x"]), Surface.pad_top(planet_id, t) + 60.0, float(surf_goal["z"]))

func nearest_base() -> Dictionary:
	var best := {}
	var bd := INF
	for b in base_spots():
		var d: float = (b["pos"] as Vector3).distance_to(player.global_position)
		if d < bd:
			bd = d
			best = b
	return best

func _sea_at(x: float, z: float) -> bool:
	return surface_mode and _water and _ground(x, z) <= 0.05

func spawn_ground_mechs(at: Vector3, faction: String, count: int, stage: int, bosses := 0) -> Array:
	var out: Array = []
	var mkey := faction_mech(faction)   # v1.9i: the faction's own mech; the first `bosses` of them are its boss
	var beasts: Array = Data.BOARD_BEASTS.get(faction, [])   # v12.5 (owner): the Kaijurai fight with creatures, not mechs
	for i in count:
		var a := TAU * float(i) / float(maxi(1, count)) + _rng.randf() * 0.8
		var p := at + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(60.0, 130.0)
		for k in (8 if surface_mode else 0):   # on dry land when there is some near
			if not _sea_at(p.x, p.z): break
			p = at + Vector3(cos(a + k * 0.8), 0, sin(a + k * 0.8)) * (130.0 + 60.0 * k)
		p.y = (_ground(p.x, p.z) if surface_mode else at.y) + Data.WALKER_STAND   # (v1.9i: in space they stand on nothing)
		var boss: bool = i < bosses
		if boss: p.y += Data.WALKER_STAND * (Data.MECH_BOSS_SCALE - 1.0)
		var bk := ""
		if not beasts.is_empty():
			var pool: Array = beasts[1] if boss else beasts[0]
			bk = str(pool[_rng.randi() % pool.size()])
			var bpk := ShipFactory.pack_of(bk)
			if bpk != "" and not Packs.is_ready(bpk):
				Packs.request(bpk)
				bk = ""
		var e := spawn_unit("mech_boss" if boss else "mech", p, p, bk if bk != "" else mkey, 1.0 if bk != "" else (Data.MECH_BOSS_SCALE if boss else 1.0))
		e["walker"] = true
		if boss:
			e["stand_k"] = Data.MECH_BOSS_SCALE
			e["boss_mech"] = true
		if bk != "": _beastify(e, boss)
		e["group"] = _group_serial
		e["mission"] = stage
		e["provoked"] = true
		_make_generic(e, faction)
		e["node"].name = ("%s Boss Mech %d" if boss else "%s Ground Mech %d") % [faction, _enemy_serial]
		if e.get("beast", false): e["node"].name = ("%s Alpha Beast %d" if boss else "%s Brood Beast %d") % [faction, _enemy_serial]
		out.append(e)
	return out

## v12.5 (owner: "I was fighting mechs in there when I should have been fighting creatures"): a Kaijurai creature on
## foot: its own model sized to Data.BEAST_LEN (an alpha BEAST_BOSS_LEN), standing on its belly line, no mech arms or
## legs to pose; its tail still waves (SHIP_FLOW).
func _beastify(e: Dictionary, boss: bool) -> void:
	var m: Node3D = e["model"]
	var bb: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)
	var L := maxf(0.01, maxf(bb.size.x, bb.size.z))
	var k := (Data.BEAST_BOSS_LEN if boss else Data.BEAST_LEN) / L
	m.scale *= k
	e["beast"] = true
	e["vis"] = {"l": [], "r": []}
	var bb2: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)   # (in the unit's own space, after the resize)
	e["stand_k"] = maxf(0.2, -bb2.position.y / Data.WALKER_STAND)   # its belly on the deck
	e["beast_y"] = m.position.y

## v1.5f: the most senior pick a few draws give (roster_pick leans to slot 01; a senior job wants the slot asked for).
func _pick_senior(faction: String, max_slot: int, want: int) -> Dictionary:
	if want >= 5:   # the elite soldier (slot 05 is a rank, not one person: always there to send)
		for p in Data.ROSTERS.get(faction, {}).get("pilots", []):
			if int(p.get("slot", 0)) == want and not p.get("named_unique", false) and Data.ENEMIES.has(str(p.get("fighter_primary", ""))): return p
	var best: Dictionary = {}
	for k in 14:
		var p := roster_pick(faction, max_slot)
		if p.is_empty(): break
		if best.is_empty() or int(p.get("slot", 0)) > int(best.get("slot", 0)): best = p
		if int(best.get("slot", 0)) >= want: break
	if int(best.get("slot", 0)) < want:   # v1.7v: the draws came up short: an elite job still sends seniors, as its card says
		for sl in range(max_slot, want - 1, -1):
			for p in Data.ROSTERS.get(faction, {}).get("pilots", []):
				if int(p.get("slot", 0)) == sl and not p.get("named_unique", false) and Data.ENEMIES.has(str(p.get("fighter_primary", ""))): return p
	return best

## v1.5g SHIP SCAN: what a scan of this ship shows: {title, sub, lines: [[label, text]], hostile}. {} = not a ship.
## Cargo is made up from the ship's name (the same every scan) from Data.SCAN_GOODS / SCAN_ENEMY_GOODS; a bounty target
## shows its price, a mission ship its job.
# ---------------------------------------------------------------- v13.164 (owner: "like Freelancer, link up with a ship,
# escort it, fly in formation ... when they go into trade lanes you go too; not with enemies"): FORMATION. You fly in a
# slot off the lead ship's wing; it flies you (you can still shoot). BREAK OFF (or STOP) and you have the stick again.
var formation: Node3D = null
var form_slot := Vector3.ZERO   # in the lead's frame (+x right, +z behind)
var _form_prev := Vector3.INF
func formation_on() -> bool:
	if formation == null: return false
	if not is_instance_valid(formation) or not formation.is_inside_tree() or not formation.visible:
		formation = null
		message.emit("Formation broken: the lead ship is gone.")
		return false
	return true

## "" = flying with them now; else why not
func set_formation(n: Node3D) -> String:
	if n == null or not is_instance_valid(n): return "Nothing to fly with."
	var si := scan_info(n)
	if si.is_empty() or not bool(si.get("formation", false)): return "%s won't take you on its wing." % n.name
	if GS.form == "mech" or surface_mode or boarding: return "Formation is for the ship in space."
	if not lane.is_empty(): return "Leave the lane first."
	var r := float(n.get_meta("radius", 120.0))
	if n.has_meta("hit_half"): r = maxf(r, (n.get_meta("hit_half") as Vector3).x * 1.2)
	elif n.has_meta("box_aabb"): r = maxf(r, _box_reach(n) - 300.0)
	form_slot = Vector3(r + 70.0, 25.0, r * 0.35 + 90.0)
	formation = n
	autopilot = null
	_form_prev = n.global_position
	if warp_state != "off": drop_warp()
	Sfx.play("pickup", -8.0, 0.9)
	message.emit("FORMATION: flying on %s's wing. Where it goes, you go. BREAK OFF to fly on your own." % n.name)
	return ""

func break_formation(why := "") -> void:
	if formation == null: return
	formation = null
	message.emit(why if why != "" else "You broke formation.")

func _formation_update(dt: float) -> void:
	var L := formation
	var lp := L.global_position
	var lv := (lp - _form_prev) / maxf(dt, 0.0001) if _form_prev != Vector3.INF else Vector3.ZERO
	_form_prev = lp
	var slot: Vector3 = L.global_transform.orthonormalized() * form_slot
	var d := slot - player.global_position
	var catch := lv.length() + 260.0
	if d.length() < 6.0: player.global_position = slot
	else: player.global_position += d.normalized() * minf(d.length(), catch * dt + d.length() * minf(1.0, dt * 1.5))
	vel = lv
	var fwd := -L.global_basis.z.normalized()
	if d.length() > 200.0: fwd = fwd.lerp(d.normalized(), 0.6).normalized()   # (still catching up: nose toward the slot)
	var ty := atan2(-fwd.x, -fwd.z)
	var tp := asin(clampf(fwd.y, -1.0, 1.0))
	yaw = lerp_angle(yaw, ty, minf(1.0, dt * 3.0))
	pitch = lerp_angle(pitch, tp, minf(1.0, dt * 3.0))
	player.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	if Factions.has(str(scan_info(L).get("faction", ""))) and Factions.hostile(str(scan_info(L).get("faction", ""))): break_formation("Formation broken: they've turned on you.")

func scan_info(n: Node3D) -> Dictionary:
	if n == null or not is_instance_valid(n): return {}
	var h := absi(hash(n.name))
	var e := _enemy_entry(n)
	if not e.is_empty():
		var d: Dictionary = e["def"]
		var pl: Dictionary = e.get("pilot", {})
		var who := "Unknown pilot"
		if pl.has("character_id"): who = "%s — %s (slot %02d)" % [pl["name"], pl.get("type", ""), int(pl.get("slot", 1))]
		elif not pl.is_empty(): who = "%s — %s, %s's wing" % [pl.get("unit", "?"), pl.get("type", "pilot"), pl.get("leader", "?")]
		var guns: Array = []
		if float(e["l"]) > 0.0: guns.append("left %s gun" % ("arm" if e["mech"] else "wing"))
		else: guns.append("left %s DESTROYED" % ("arm" if e["mech"] else "wing"))
		if float(e["r"]) > 0.0: guns.append("right %s gun" % ("arm" if e["mech"] else "wing"))
		else: guns.append("right %s DESTROYED" % ("arm" if e["mech"] else "wing"))
		if e["mech"]: guns.append("chest cannon")
		if d.get("missiles", false): guns.append("missile rack")
		var fac := str(e.get("faction", d.get("faction", "")))
		var goods: Array = Data.SCAN_ENEMY_GOODS.get(fac, ["Scrap metal", "Munitions"])
		var cargo: Array = ["%s %d t" % [goods[h % goods.size()], 2 + h % 9]]
		if h % 3 == 0: cargo.append("%s %d t" % [Data.SCAN_GOODS[(h / 3) % Data.SCAN_GOODS.size()], 1 + (h / 7) % 6])
		cargo.append("credits on board ~%d cr" % maxi(10, int(float(d.get("reward", 100)) * 0.4)))
		var lines: Array = [["PILOT", who], ["SHIP", "%s (%s)" % [d.get("name", n.name), d.get("class", "fighter")]],
			["HULL", "%d / %d   shield %d / %d" % [int(e["hp"]), int(e["max"]), int(e["sh"]), int(e["sh_max"])]],
			["WEAPONS", ", ".join(guns)], ["CARGO", ", ".join(cargo)]]
		if e.has("bounty"): lines.append(["WANTED", "%d cr bounty" % Data.bounty_reward(str(e["bounty"]))])
		if e.has("mission"): lines.append(["JOB", "a target of your mission"])
		var hostile: bool = n.get_meta("kind", "") == "enemy"
		return {"title": n.name.to_upper(), "sub": "%s  ·  %s" % [fac if fac != "" else "Unaligned", "HOSTILE" if hostile else "not hostile"], "lines": lines, "hostile": hostile, "faction": fac}
	var is_traffic: bool = n.get_meta("kind", "") == "traffic"
	if is_traffic:
		var cargo2: Array = []
		for k in 2 + h % 2: cargo2.append("%s %d t" % [Data.SCAN_GOODS[(h / (k + 1) + k * 3) % Data.SCAN_GOODS.size()], 10 + (h / (k + 2)) % 60])
		var lines2: Array = [["SHIP", "Civilian hauler"], ["WEAPONS", "none"], ["CARGO", ", ".join(cargo2)]]
		var fr := freighter_of(n)   # v11.63
		if not fr.is_empty():
			lines2[0] = ["SHIP", "%s freighter, type %s" % [fr["faction"], "I" if int(fr["type"]) == 1 else "II"]]
			lines2.append(["HULL", "%d / %d   booster %d%%" % [int(fr["hp"]), int(fr["max"]), int(100.0 * maxf(0.0, float(fr["boost_hp"])) / float(fr["boost_max"]))]])
		if n == escort_node: lines2.append(["JOB", "escort this ship (hull %d%%)" % int(100.0 * float(GS.mission.get("escort_hp", 0.0)) / Data.ESCORT_HULL)])
		lines2.append(["FLY WITH", "FORMATION: fly on their wing (lanes too)"])
		return {"title": n.name.to_upper(), "sub": "%s  ·  civilian" % str(sys.get("faction", "")), "lines": lines2, "hostile": false,
			"faction": str(fr.get("faction", sys.get("faction", ""))), "formation": true}
	# v13.143 (owner): the faction fleet ships scan, and the big ones take a REQUEST BOARDING call
	if n.has_meta("fleet_id"):
		var fe: Dictionary = FleetCatalog.get_entry(str(n.get_meta("fleet_id")))
		if not fe.is_empty():
			var hostile_f: bool = str(n.get_meta("kind", "")) == "board_target" or Factions.hostile(str(fe["faction"]))   # v13.164: your standing with them decides
			var cls := str(fe["class"])
			var lines4: Array = [["CLASS", "%s  ·  %s" % [str(FleetCatalog.CLASS_NAME.get(cls, cls)), str(fe["role"])]],
				["HANGAR", "%d fighters aboard" % int(n.get_meta("hangar", Data.FLEET_HANGAR.get(cls, 0)))]]
			if hostile_f: lines4.append(["POWER", "%d%%  ·  shield %s" % [int(n.get_meta("power", 100.0)), "UP" if float(n.get_meta("power", 100.0)) > 50.0 else "DOWN"]])
			if Data.FLEET_BOARDABLE.has(cls): lines4.append(["DOCK", "they won't let you aboard: ask and they launch fighters" if hostile_f else "REQUEST BOARDING to come aboard as a guest"])
			if not hostile_f: lines4.append(["FLY WITH", "FORMATION: fly on their wing"])
			return {"title": n.name.to_upper(), "sub": "%s  ·  %s" % [str(fe["faction"]), "HOSTILE" if hostile_f else "friendly"], "lines": lines4,
				"hostile": hostile_f, "structure": true, "far": true, "board": Data.FLEET_BOARDABLE.has(cls), "faction": str(fe["faction"]), "formation": not hostile_f}
	# v11.28 (owner: "anything you scan: ships, stations, buildings"): stations, landmarks, gates and beacons scan too
	if n == planet: return {}
	var info: Dictionary = n.get_meta("info", {}) if n.get_meta("info", {}) is Dictionary else {}
	var kind := str(n.get_meta("kind", info.get("kind", "")))
	if n == station or n in extras or n in gates or n == beacon:
		var what := "Station" if (n == station or n.has_meta("dock")) else ("Battleship" if n.has_meta("roamer") else ("Jump gate" if n in gates else (kind.capitalize() if kind != "" else "Structure")))
		var lines3: Array = [["TYPE", what]]
		if info.has("desc"): lines3.append(["INFO", str(info["desc"])])
		lines3.append(["3D", "tap 3D VIEW to turn it round"])
		return {"title": n.name.to_upper(), "sub": "%s  ·  %s" % [str(sys.get("faction", "Unaligned")), what.to_lower()], "lines": lines3, "hostile": false, "structure": true}
	return {}

## v11.28: the station model key behind a scanned thing ("" = none): the system's own station, a 3D dock, a roamer.
func scan_model_key(n: Node3D) -> String:
	if n == null or not is_instance_valid(n): return ""
	if n.has_meta("station3d"): return str(n.get_meta("station3d"))
	if n == station:
		var d: Dictionary = station.get_meta("info", {})
		if Data.is_st3d(str(d.get("model", ""))): return str(d["model"])
	return ""

## v1.5g: the ship drawn nearest a screen point (enemies, traffic), within SHIP_TAP_RADIUS. null = none.
func ship_at_screen(p: Vector2, radius := -1.0) -> Node3D:
	var best: Node3D = null
	var best_d: float = Data.SHIP_TAP_RADIUS if radius < 0.0 else radius
	var nodes: Array = ship_nodes()   # v13.143: every ship, the fleet ships too
	for n in nodes:
		if not is_instance_valid(n) or cam.is_position_behind(n.global_position): continue
		var d := cam.unproject_position(n.global_position).distance_to(p)
		var rad := float(n.get_meta("radius", 0.0))
		if rad > 30.0:   # a big hull: a tap anywhere on it counts (its size on screen)
			var edge := cam.unproject_position(n.global_position + cam.global_basis.x * rad)
			d = maxf(0.0, d - edge.distance_to(cam.unproject_position(n.global_position)) * 0.8)
		if d < best_d:
			best_d = d
			best = n
	return best

## v1.5f: the escort mission's freighter, at the station's dock point, heading for the planet.
func make_escort(from := Vector3.INF, goal := Vector3.INF) -> void:   # v1.7w: the cargo run gives its own ends
	if is_instance_valid(escort_node) or not is_instance_valid(station) or not is_instance_valid(planet): return
	var node := Node3D.new()
	node.name = "Freighter %s (escort)" % sys["name"]
	node.add_child(ShipFactory.build("escort_freighter" if ShipFactory.has_real_model("escort_freighter") else "enemy"))
	node.set_meta("kind", "traffic")
	node.set_meta("radius", Data.ESCORT_FREIGHTER_LEN * 0.4)
	add_child(node)
	var a := dock_point(station) + Vector3(0, 60, 0) if from == Vector3.INF else from
	var b := planet_dock_point() if goal == Vector3.INF else goal
	node.global_position = a
	node.set_meta("goal", b)
	node.set_meta("trip", a.distance_to(b))
	escort_node = node

func planet_dock_point() -> Vector3:
	return dock_point(planet) + Vector3(0, 60, 0)

# ---------------------------------------------------------------- v1.5o SPECIAL lock-on super move (docs/SPECIAL_MOVE.md)
var special_held := false       # the SPECIAL button is held (the HUD sets it)
var special_state := "idle"     # idle | charging | cutin | beam
var special_t := 0.0            # time in the current state
var special_target: Node3D = null
var special_roll := 0.0         # the model's roll angle during the charge
var special_which := ""         # which earned special this is: "half" | "crit"
var special_log: Array = []     # what happened, in order (tests)
var _special_left := 0          # missiles of the special swarm still to launch (they steer harder)
var _special_break_t := 0.0
var special_locks := 0          # v1.9b: missile locks the special has built (the swarm = locks x launchers)
var _special_lock_t := 0.0
var _special_was_held := false
var _special_was_held_prev := false
var missiles_expired := 0       # player missiles that ran out of life and burst (tests)
var decoyed := 0                # enemy missiles that hit one of your mines (tests)
var _beam: MeshInstance3D = null

## Which earned special is ready ("half" / "crit" / ""): hull at or under half (then critical), not yet spent.
func special_ready() -> String:
	# v7.5 (owner): no more waiting to lose hull: the super meter fills as you fight (hits you land, hits you take)
	return "meter" if GS.super_charge >= 1.0 else ""

func _special_locked_on(t: Node3D) -> bool:
	return t != null and is_instance_valid(t) and t.get_meta("kind", "") == "enemy" and _cone(t, Data.SPECIAL_CONE_DEG, Data.SPECIAL_RANGE)

## v1.5p: this ship's own special move (Data.SHIP_SPECIAL_MOVE by model key): "wings_out" or "roll".
func special_move() -> String:
	if GS.form == "mech": return "roll"
	return str(Data.SHIP_SPECIAL_MOVE.get(str(GS.ship().get("model", "")), "roll"))

var special_power := 1.0   # v1.9c: how charged the special was when let go (0..1): scales the beam's hull damage

## v1.9c: a full charge = a full rack of light-missile locks (at least one).
func special_full() -> int:
	return maxi(1, mini(GS.max_locks("light_missile"), maxi(GS.missiles, 1)))

## v1.9c: how charged the special is now (0..1).
func special_charge() -> float:
	if special_state == "charging": return float(special_locks) / float(special_full())
	return special_power if special_state != "idle" else 0.0

## v1.9c: the beam's strength from the charge: SPECIAL_MIN_POWER on a quick tap, 1.0 fully charged.
func special_factor() -> float:
	return lerpf(Data.SPECIAL_MIN_POWER, 1.0, special_power)

## v1.9c: what the special will hit: your target if it is a hostile in range, else the nearest hostile in range.
func _special_pick() -> Node3D:
	if target != null and is_instance_valid(target) and target.get_meta("kind", "") == "enemy" and target.global_position.distance_to(player.global_position) <= Data.SPECIAL_RANGE: return target
	return _nearest_enemy(Data.SPECIAL_RANGE)

## v1.9c: turn the ship (or the mech, on its feet) to look along `dir`.
func _special_face(dir: Vector3) -> void:
	if GS.form == "mech":
		yaw = atan2(-dir.x, -dir.z)
		player.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	else: _face(dir)

func _update_special(dt: float) -> void:
	special_t += dt
	var was := _special_was_held
	_special_was_held = special_held
	_special_was_held_prev = was
	if is_instance_valid(model) and ShipFactory.wings_open(model) >= 0.0:   # v10.5 (owner): the arms stay out, and swing in for warp
		var want := 0.0 if warp_state != "off" else 1.0
		var k := ShipFactory.wings_open(model)
		if not is_equal_approx(k, want): ShipFactory.set_wings(model, move_toward(k, want, dt * Data.WINGS_OPEN_RATE))
	match special_state:
		"idle":
			var pressed := special_held and not _special_was_held_prev
			if pressed and controls and warp_state == "off" and special_ready() != "":
				lightning_special()   # v6.9 (owner): the electric storm replaces the old charge-and-beam special
			elif false:
				var t := _special_pick()
				if t == null:
					message.emit("SPECIAL: no hostile in range.")
				else:
					special_state = "charging"
					special_t = 0.0
					special_target = t
					target = t
					special_locks = 0
					_special_lock_t = 0.0
					special_which = special_ready()
					special_log.append("charge")
					message.emit("SPECIAL CHARGING: hold for more missiles, let go to fire")
					Sfx.play("warp_spool", -6.0)
			elif pressed and controls and warp_state == "off" and special_ready() == "": _man_press()   # v1.9l (owner): locked = evasive moves
		"charging":
			# v1.9c (owner): HOLD to charge: the ship does NOT turn while you hold, you fly it yourself. The charge builds
			# a missile lock every LOCK_STEP (no aiming needed) up to a full rack: the longer you hold, the more missiles
			# and the harder the beam. LET GO: the ship turns itself to face the target and fires; the beam always hits.
			special_roll += dt * TAU / Data.SPECIAL_ROLL_TIME
			if special_target == null or not is_instance_valid(special_target) or not (special_target in enemies.map(func(o): return o["node"])):
				special_target = _special_pick()   # (the target died: the next one in range)
				if special_target != null: target = special_target
			var full := special_full()
			_special_lock_t += dt
			if _special_lock_t >= Data.LOCK_STEP and special_locks < full:
				_special_lock_t = 0.0
				special_locks += 1
				Sfx.play("button", -8.0)   # a lock tick
				if special_locks >= full: Sfx.play("missile_lock_beep", -6.0)   # v13.522: all locked
			var k := special_charge()
			_booster_particles(dt, k)   # energy building round the weapons
			if int(time * 20.0) % 2 == 0: _spark(player.global_position + player.global_basis.x * (2.5 if randf() < 0.5 else -2.5) - player.global_basis.z * 2.0, Color(0.5, 0.85, 1.0).lerp(Color(1, 1, 1), k), 2.0 + 4.0 * k, 0.2)
			if not special_held:
				if special_target == null:
					_special_end("SPECIAL: no hostile in range. The special is still ready.")
					special_log.append("no_target")
					return
				special_locks = maxi(special_locks, 1)   # (a quick tap still fires: one lock)
				special_power = float(special_locks) / float(full)
				special_state = "turning"
				special_t = 0.0
				special_roll = 0.0
				target = special_target
				special_log.append("turn")
		"turning":   # v1.9c: on release the ship swings round to face the target by itself, then fires
			if not is_instance_valid(special_target):
				_special_end("SPECIAL: the target is gone. The special is still ready.")
				special_log.append("no_target")
				return
			var want := special_target.global_position - player.global_position
			if GS.form == "mech": want.y = 0.0   # (a mech turns on its feet)
			if want.length() < 0.1:
				_special_fire()
				return
			want = want.normalized()
			var cur := -player.global_basis.z
			if GS.form == "mech": cur = Vector3(cur.x, 0.0, cur.z).normalized()
			if cur.angle_to(want) <= deg_to_rad(Data.SPECIAL_FACE_DEG) or special_t >= Data.SPECIAL_TURN_TIME:
				_special_face(want)
				_special_fire()
			else:
				_special_face(cur.slerp(want, clampf(dt * Data.SPECIAL_TURN_RATE, 0.0, 1.0)).normalized())
		"cutin":
			if special_t >= Data.SPECIAL_CUTIN_TIME: _special_beam()
		"beam":
			if is_instance_valid(_beam):
				var mat := _beam.material_override as StandardMaterial3D
				var fade := clampf(1.0 - special_t / Data.SPECIAL_BEAM_TIME, 0.0, 1.0)
				var nc := _super_cols.size()
				if nc > 0:   # the colours run through the beam, the glow a step behind
					var ph := special_t * Data.SUPER_CYCLE_HZ * float(nc)
					var c0: Color = _super_cols[int(ph) % nc].lerp(_super_cols[(int(ph) + 1) % nc], fmod(ph, 1.0))
					mat.albedo_color = Color(c0, fade)
					if is_instance_valid(_beam_glow):
						var c1: Color = _super_cols[(int(ph) + 1) % nc].lerp(_super_cols[(int(ph) + 2) % nc], fmod(ph, 1.0))
						(_beam_glow.material_override as StandardMaterial3D).albedo_color = Color(c1, 0.4 * fade * (0.75 + 0.25 * sin(special_t * 30.0)))
				else: mat.albedo_color.a = fade
				if is_instance_valid(special_target): _aim_beam(special_target.global_position)
			if special_t >= Data.SPECIAL_BEAM_TIME: _special_swarm()

# ---------------------------------------------------------------- v1.9l: SPECIAL manoeuvres (while the special is locked)
## Owner: "special doesn't do anything until you're in danger": until it arms, a tap of SPECIAL is an evasive move,
## picked by the stick: none or up = climb with a barrel roll (nose up, then level out); forward (left stick) =
## a forward burst with a roll; left / right = a barrel roll to that side; down = a dive with a roll. Tap again
## during a climb or a dive = a U-turn: the ship swings round and the chase camera swings with it.
var man_kind := ""      # "" | climb | dive | fwd | left | right | uturn
var man_t := 0.0
var man_roll := 0.0
var man_dir := 1.0
var man_yaw0 := 0.0
var man_log: Array = []
func man_pick() -> String:
	var a := aim
	var m := move
	if absf(a.x) > 0.5 and absf(a.x) >= absf(a.y): return "left" if a.x < 0.0 else "right"
	if absf(m.x) > 0.5 and absf(m.x) >= absf(m.y) and a.length() < 0.3: return "left" if m.x < 0.0 else "right"
	if a.y > 0.5: return "dive"
	if a.y < -0.5: return "climb"
	if m.y > 0.4: return "fwd"
	if m.y < -0.4: return "dive"
	return "climb"
func _man_press() -> void:
	if GS.form == "mech" or transform_t > 0.0 or not lane.is_empty(): return
	if man_kind == "climb" or man_kind == "dive":
		_man_start("uturn")
		return
	if man_kind != "" and man_kind != "uturn" and man_t < Data.MAN_TIME * 0.5: return
	_man_start(man_pick())
func _man_start(k: String) -> void:
	man_kind = k
	man_t = 0.0
	man_dir = -1.0 if k == "left" else 1.0
	man_yaw0 = yaw
	autopilot = null   # (your hands are on it)
	man_log.append(k)
	Sfx.play("warp_go", -10.0)
	message.emit({"climb": "CLIMB!", "dive": "DIVE!", "fwd": "BURST!", "left": "ROLL LEFT!", "right": "ROLL RIGHT!", "uturn": "U-TURN!"}[k])
func _man_update(dt: float) -> void:
	man_t += dt
	var d: float = Data.MAN_UTURN_TIME if man_kind == "uturn" else Data.MAN_TIME
	var k := clampf(man_t / d, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var b := player.global_basis
	var acc: float = Data.MAN_BOOST / d * 2.0 * (1.0 - k)   # (a burst that fades out)
	match man_kind:
		"climb", "dive":
			var sgn := 1.0 if man_kind == "climb" else -1.0
			if k < 0.55: pitch = clampf(pitch + sgn * deg_to_rad(Data.MAN_PITCH_DEG) / (0.55 * d) * dt, -PI * 0.45, PI * 0.45)
			else: pitch = lerp_angle(pitch, 0.0, minf(1.0, dt * Data.MAN_SETTLE))   # then it levels out, facing forward
			vel += Vector3.UP * sgn * acc * dt
		"fwd": vel += -b.z * acc * dt
		"left", "right": vel += b.x * man_dir * acc * dt
		"uturn":
			yaw = man_yaw0 + PI * e   # (exactly half a turn)
			pitch = lerp_angle(pitch, 0.0, minf(1.0, dt * Data.MAN_SETTLE))
			vel = vel.lerp(-player.global_basis.z * vel.length(), minf(1.0, dt * 4.0))
	man_roll = -man_dir * TAU * e
	if man_kind != "uturn":   # v8.3 (owner): two swirls wind round the ship as it rolls
		var bb := player.global_basis
		for j in 2:
			var ang := man_t * TAU * 2.2 + PI * j
			var rr := 7.0 + 2.0 * sin(man_t * 9.0)
			_spark(player.global_position + (bb.x * cos(ang) + bb.y * sin(ang)) * rr - bb.z * (2.0 - 8.0 * k), Color(0.55, 0.9, 1.0) if j == 0 else Color(0.85, 0.95, 1.0), 2.2, 0.35)
	if k >= 1.0:
		man_kind = ""
		man_roll = 0.0

## v6.9 (owner): the electric storm. Returns how many hostiles it caught.
var lightning_log: Array = []
func lightning_range() -> float: return Data.LOOT_RANGE * Data.LIGHTNING_RANGE_MULT
func lightning_special() -> int:
	if cloaked:
		message.emit("SPECIAL: weapons are offline while cloaked.")
		return 0
	var which := special_ready()
	var R := lightning_range()
	var pp := player.global_position
	var hit := 0
	# v12.56 (owner: "a full colour spectrum with an outer glow, it zaps out everything, like electricity; one target,
	# one line; three, three lines in the three primary colours; six, six lines; more, and those six connect on to the
	# others"): a bolt per target (red, blue, yellow, then purple, green, orange), each with its glow, flickering; past
	# six, every other target is struck from the nearest one already hit
	var caught: Array = []
	for e in enemies:
		var n: Node3D = e["node"]
		if not is_instance_valid(n) or n.global_position.distance_to(pp) > R + float(n.get_meta("radius", 7.0)): continue
		if n.get_meta("kind", "enemy") != "enemy": continue
		caught.append(e)
	caught.sort_custom(func(a, b): return (a["node"] as Node3D).global_position.distance_to(pp) < (b["node"] as Node3D).global_position.distance_to(pp))
	var cols: Array = Data.SUPER_PRIMARY + Data.SUPER_SECONDARY
	var struck: Array = []   # [position, colour]
	for e in caught:
		var n: Node3D = e["node"]
		var tp := n.global_position
		var src := pp
		var col: Color = cols[hit % cols.size()]
		if hit >= 6:   # from the nearest one already struck, in its colour
			var bd := INF
			for q in struck:
				var dq := (q[0] as Vector3).distance_to(tp)
				if dq < bd:
					bd = dq
					src = q[0]
					col = q[1]
		e["stun"] = Data.LIGHTNING_STUN
		e["sh"] = 0.0
		e["sh_cd"] = Data.LIGHTNING_STUN + 2.0
		e["vel"] = Vector3.ZERO
		_zap(src, tp, col)
		struck.append([tp, col])
		_damage_enemy(e, Data.LIGHTNING_DAMAGE)
		hit += 1
	if hit == 0:
		message.emit("SPECIAL: no hostile in tractor range. The special is still ready.")
		return 0
	if which != "": GS.super_charge = 0.0   # v7.5: the meter is spent
	lightning_log.append(hit)
	special_log.append("lightning")
	hit_shake = maxf(hit_shake, 0.6)
	screen_flash = maxf(screen_flash, 0.35)
	_spark(pp, Data.LIGHTNING_COLOR, 30.0, 0.4)
	Sfx.play("ability_flash", 0.0)   # v13.522
	message.emit("LIGHTNING STORM! %d stunned." % hit)
	return hit

## v12.56: a coloured bolt with its glow, re-struck a few times so it crackles
func _zap(a: Vector3, b: Vector3, col: Color) -> void:
	for i in 4:
		get_tree().create_timer(i * 0.11).timeout.connect(func():
			if is_inside_tree():
				_lightning_arc(a, b, col, 2.2)
				_lightning_arc(a, b, col.lerp(Color(1, 1, 1), 0.45), 0.7))
	_spark(b, col, 9.0, 0.4)

## A jagged bolt from a to b: short-lived glowing segments.
func _lightning_arc(a: Vector3, b: Vector3, col := Data.LIGHTNING_COLOR, width := 1.0) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col if width <= 1.0 else Color(col.r * 0.4, col.g * 0.4, col.b * 0.4)   # (the wide one is the glow round it)
	var box := BoxMesh.new()
	for strand in (2 if width <= 1.0 else 1):
		var pts: Array = [a]
		var segs := 9
		var side := (b - a).cross(Vector3.UP).normalized()
		if side.length() < 0.1: side = Vector3.RIGHT
		var up := side.cross(b - a).normalized()
		for i in range(1, segs):
			var k := float(i) / segs
			var j: float = a.distance_to(b) * 0.06
			pts.append(a.lerp(b, k) + side * _rng.randf_range(-j, j) + up * _rng.randf_range(-j, j))
		pts.append(b)
		for i in pts.size() - 1:
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[i + 1]
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
			var d := p1 - p0
			var l := maxf(d.length(), 0.01)
			var bz := d / l
			var bx := bz.cross(Vector3.UP if absf(bz.y) < 0.95 else Vector3.RIGHT).normalized()
			var by := bz.cross(bx)
			mi.global_transform = Transform3D(Basis(bx * 0.9 * width, by * 0.9 * width, bz * l), (p0 + p1) * 0.5)
	get_tree().create_timer(0.14 if width != 1.0 else 0.35).timeout.connect(holder.queue_free)

func _special_end(said: String) -> void:
	special_state = "idle"
	special_t = 0.0
	special_roll = 0.0
	_special_lock_t = 0.0
	if said != "": message.emit(said)

## Lock complete and released: the special is spent; the cut-in plays (the game keeps running under it).
func _special_fire() -> void:
	GS.special_used[special_which] = true
	special_state = "cutin"
	special_t = 0.0
	special_roll = 0.0
	special_log.append("cutin")
	Sfx.play("warp_go", -3.0)

## The energy blast: unavoidable once the lock is complete. Shields stripped, overflow into the hull; a hard side
## hit takes that wing off.
func _special_beam() -> void:
	special_state = "beam"
	special_t = 0.0
	special_log.append("beam")
	if not is_instance_valid(special_target):
		return
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = Data.SPECIAL_BEAM_WIDTH
	cm.bottom_radius = Data.SPECIAL_BEAM_WIDTH * 0.6
	cm.height = 1.0
	_beam.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# v12.2 (owner: "the super should feel more amazing: an outer glow, more colours ... primary colours if there's not
	# many enemies, primary and secondary if there's a lot ... a bass sound and a sound wave")
	_super_cols = Data.SUPER_PRIMARY if hostiles_engaged(2500.0) < Data.SUPER_MANY else Data.SUPER_PRIMARY + Data.SUPER_SECONDARY
	mat.albedo_color = _super_cols[0]
	_beam.material_override = mat
	add_child(_beam)
	_beam_glow = MeshInstance3D.new()   # the outer glow round the beam
	var gm := CylinderMesh.new()
	gm.top_radius = Data.SPECIAL_BEAM_WIDTH * 3.2
	gm.bottom_radius = Data.SPECIAL_BEAM_WIDTH * 2.2
	gm.height = 1.0
	_beam_glow.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.albedo_color = Color(_super_cols[1 % _super_cols.size()], 0.35)
	_beam_glow.material_override = gmat
	_beam.add_child(_beam_glow)
	_aim_beam(special_target.global_position)
	Sfx.play("super_wave", 2.0)
	Sfx.play("explosion", -6.0, 0.6)
	_super_waves(player.global_position, special_target.global_position)
	super_fx_log.append(_super_cols.size())
	var rbs := _ray_blocks(player.global_position, special_target.global_position) if surface_mode else [null, Vector3.INF]
	var bfs: BlockField = rbs[0]
	var dig: Vector3 = rbs[1]
	if dig != Vector3.INF:   # EXPERIMENT (v1.5t): a beam through the block ground blows a crater you can fly into
		if Data.SUPER_DIGS: _blast_blocks(dig, "special", bfs)   # (v13.355: not any more: only missiles, mines and nukes)
		_blast(dig, Data.BLAST_DEATH, "ground")
	var e := _enemy_entry(special_target)
	if e.is_empty(): return
	var dir := (special_target.global_position - player.global_position).normalized()
	var side_dot := dir.dot(special_target.global_basis.x)
	var hit_side := ""
	if absf(side_dot) > Data.SPECIAL_SIDE_HIT: hit_side = "l" if side_dot > 0.0 else "r"   # struck from the right = the beam lands on its right... (it enters the side facing you)
	var dmg: float = float(e["sh"]) + float(e["max"]) * Data.SPECIAL_BEAM_OVERFLOW * special_factor()   # v1.9c: shields always go; the hull damage grows with the charge
	if e["def"].get("capital", false): dmg = float(e["sh"]) + Data.CAPITAL_SPECIAL_DAMAGE * special_factor()   # v1.9n: a set amount on a capital ship
	e["sh_cd"] = 6.0   # the shield stays down for a while
	_damage_enemy(e, dmg)
	if hit_side != "" and e in enemies and float(e[hit_side]) > 0.0:
		_break_section(e, hit_side)
		special_log.append("wing_" + hit_side)
	_spark(special_target.global_position, Color(0.7, 0.95, 1.0), 40.0, 0.5)

var _beam_glow: MeshInstance3D = null
var _super_cols: Array = []
var super_fx_log: Array = []   # (tests) how many colours each super used
## v12.2: the super's shock waves: coloured rings that burst out round you and the target, one colour each, and
## rings spiralling along the beam.
func _super_waves(from: Vector3, to: Vector3) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	var nc := maxi(_super_cols.size(), 1)
	for i in nc + 2:
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var col: Color = _super_cols[i % nc] if not _super_cols.is_empty() else Color(0.6, 0.9, 1.0)
		m.albedo_color = Color(col, 0.9)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var at: Vector3 = to if i % 2 == 0 else from
		var along: bool = i >= nc   # the last rings stand along the beam
		var dir := (to - from).normalized()
		if along:
			at = from.lerp(to, 0.3 + 0.4 * float(i - nc))
			var bx := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
			mi.global_transform = Transform3D(Basis(bx, dir, bx.cross(dir)), at)   # (the ring's axis along the beam)
		else:
			mi.global_position = at
			mi.rotation = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6))
		mi.scale = Vector3.ONE * 4.0
		var tw := create_tween()
		var delay := 0.08 * float(i)
		var grow: float = Data.SUPER_WAVE_R * (0.6 if along else 1.0) * (1.0 + 0.25 * float(i % nc))
		tw.tween_property(mi, "scale", Vector3.ONE * grow, 0.9).set_delay(delay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.9).set_delay(delay)
		tw.tween_callback(mi.queue_free)
	screen_flash = maxf(screen_flash, 0.5)
	hit_shake = maxf(hit_shake, 0.9)

## v1.9b: stick input that swings the nose onto the special's target (full rate until close, then eases in).
func _aim_beam(to: Vector3) -> void:
	if not is_instance_valid(_beam): return
	var from := player.global_position - player.global_basis.z * 6.0
	var mid := (from + to) * 0.5
	var len := from.distance_to(to)
	var up := (to - from).normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	_beam.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3(1.0, len, 1.0)), mid)

## The swarm right after the beam: your real light missiles, locks x identical launchers (the twin-launcher rule).
func _special_swarm() -> void:
	if is_instance_valid(_beam): _beam.queue_free()
	_beam = null
	special_log.append("swarm")
	var n: int = mini(maxi(special_locks, 1) * Data.SPECIAL_LAUNCHERS, GS.missiles)   # v1.9b: the locks you built
	if n > 0 and is_instance_valid(special_target) and special_target in enemies.map(func(o): return o["node"]):
		var keep_t := target
		target = special_target
		_special_left = n
		fire_volley(false, n)
		target = keep_t if is_instance_valid(keep_t) else special_target
		message.emit("SPECIAL: beam hit, %d missiles away." % n)
	elif n <= 0: message.emit("SPECIAL: beam hit. No missiles left for the swarm.")
	_special_end("")

## A missile out of life bursts into a round explosion zone.
## v1.7u (owner): a missile's blast: its radius shows as a white see-through shape (sphere; six-pointed star for the
## super missile), and every enemy inside takes splash, falling off to the edge (the one it hit already took full).
var blast_shapes := 0   # (tests) blast shapes shown
var blast_log: Array = []   # (tests) [radius, star, enemies splashed]
var _firing_nuke := false
var nuke_later: Array = []   # v11.25: the nukes' second blasts still to come {at, t}
var nuke_log: Array = []     # (tests) [first / second, radius, enemies hit]
## v12.48: inside, a missile that meets a wall or a prop goes off there (a blown-out patch on the wall)
func _missile_wall(m: Dictionary, from: Vector3, to: Vector3) -> bool:
	var wh := board_wall_hit(from, to)
	var hp: Array = life.seg_prop(from, to) if life != null else [1.0, null]
	if float(wh[0]) >= 1.0 and float(hp[0]) >= 1.0: return false
	var at := from.lerp(to, minf(float(wh[0]), float(hp[0])))
	if float(wh[0]) <= float(hp[0]) and life != null: life.mark(at, wh[1], "blast")
	_blast(at, Data.BLAST_ENEMY if m.get("heavy", false) else Data.BLAST_WING, "ground")
	missile_blast(at, m, null)
	return true

const BOARD_MISSILE := 120.0   # v13.11: what a hit does to a boarding target's power (its SHIELD_HP takes it 100% -> 50%)
const BOARD_HEAVY := 420.0
const BOARD_NUKE := 900.0
const BOARD_MINE := 420.0
func missile_blast(at: Vector3, m: Dictionary, hit: Node3D) -> void:
	if boarding and life != null: life.explosion(at, 55.0 if m.get("heavy", false) else 35.0)
	var heavy: bool = m.get("heavy", false)
	var r: float = Data.HEAVY_MISSILE_BLAST_RADIUS if heavy else Data.MISSILE_BLAST_RADIUS
	# v13.11 (owner: "missiles, nukes, anything hitting the ship should damage it")
	_board_blast(at, r * (Data.NUKE_BLAST_K if m.get("nuke", false) else 1.0), BOARD_NUKE if m.get("nuke", false) else (BOARD_HEAVY if heavy else BOARD_MISSILE * float(m.get("scale", 1.0))))
	if m.get("nuke", false):   # v11.25 (owner): twice the blast at 3x the damage, then a second, bigger one
		_ground_dig(at, "special")   # v13.355 (owner): a nuke changes the ground (a big crater)
		r *= Data.NUKE_BLAST_K
		nuke_later.append({"at": at, "t": float(Data.NUKE_SECOND[0])})
		_nuke_splash(at, r, Data.NUKE_MULT, hit, "first")
		return
	_blast_shape(at, r, heavy)
	var n := 0
	for e in enemies.duplicate():
		var en: Node3D = e["node"]
		if en == hit or not is_instance_valid(en): continue
		var d := en.global_position.distance_to(at)
		if d >= r: continue
		_damage_enemy(e, missile_damage(e, heavy, float(m.get("scale", 1.0))) * Data.MISSILE_SPLASH * (1.0 - d / r))
		n += 1
	blast_log.append([r, heavy, n])
	if blast_log.size() > 20: blast_log.pop_front()

## v11.25: a nuke's splash: everyone inside r takes damage falling off to the edge.
func _nuke_splash(at: Vector3, r: float, k: float, hit: Node3D, which: String) -> void:
	if which == "first": _nuke_fx(at, r, Data.HEAVY_MISSILE_BLAST_RADIUS * float(Data.NUKE_SECOND[1]))   # v11.66: the spiked star (it grows again for the second blast)
	else: blast_shapes += 1
	var n := 0
	for e in enemies.duplicate():
		var en: Node3D = e["node"]
		if en == hit or not is_instance_valid(en): continue
		var d := en.global_position.distance_to(at)
		if d >= r: continue
		if e["def"].has("carrier"):   # v13.313 (owner: "the splash still damages the fleet too; their hull and shield are much stronger, they live through it")
			_damage_enemy(e, fleet_nuke_damage(e) * float(Data.NUKE_FLEET_SPLASH[0 if which == "first" else 1]))
			n += 1
			continue
		# v13.312 (owner: "it should do a lot of damage to whoever is inside; only high-level Level 3 ships with upgraded
		# shields and armor withstand it, and fleet ships; most fighters and bombers are destroyed")
		if nuke_tough(e): _damage_enemy(e, missile_damage(e, true, 1.0) * k * Data.MISSILE_SPLASH * (1.0 - d / r))   # (a capital ship or a boss: its usual heavy hit)
		else: _damage_enemy(e, float(e["hp"]) + float(e.get("sh", 0.0)) + float(e["max"]) + float(e.get("sh_max", 0.0)) + 1.0)
		n += 1
	nuke_log.append([which, r, n])
	if nuke_log.size() > 10: nuke_log.pop_front()

## v13.313 (owner: "I don't think they should live, the nuke is pretty strong"): every fighter, bomber and mech in the
## blast dies, Level 3 too. Only the big ones live through it: a capital ship or a boss (its usual heavy hit; a mission
## boss is never wiped out by one splash), and the fleet ships (their own share above).
static func nuke_tough(e: Dictionary) -> bool:
	var d: Dictionary = e.get("def", {})
	return d.get("capital", false) or d.get("boss", false) or e.get("boss", false)

func _update_nukes(dt: float) -> void:
	for b in nuke_later: b["t"] = float(b["t"]) - dt
	for b in nuke_later.filter(func(o): return float(o["t"]) <= 0.0):
		_blast(b["at"], Data.BLAST_NUKE_2, "nuke")
		Sfx.play("explosion", 0.0, 0.6)
		hit_shake = maxf(hit_shake, 0.6)
		_nuke_splash(b["at"], Data.HEAVY_MISSILE_BLAST_RADIUS * float(Data.NUKE_SECOND[1]), float(Data.NUKE_SECOND[2]), null, "second")
		_board_blast(b["at"], Data.HEAVY_MISSILE_BLAST_RADIUS * float(Data.NUKE_SECOND[1]), BOARD_NUKE * 0.5)   # v13.11
	nuke_later = nuke_later.filter(func(o): return float(o["t"]) > 0.0)

var _blast_mat: StandardMaterial3D = null
func _blast_shape(at: Vector3, r: float, star: bool) -> void:
	if _blast_mat == null:
		_blast_mat = StandardMaterial3D.new()
		_blast_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blast_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blast_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_blast_mat.no_depth_test = false
		_blast_mat.albedo_color = Data.BLAST_SHAPE_COLOR
	var root := Node3D.new()
	root.name = "BlastShape"
	var mat := _blast_mat.duplicate() as StandardMaterial3D   # (each fades on its own)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0 if not star else 0.55
	sm.height = sm.radius * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	core.mesh = sm
	core.material_override = mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	if star:   # six spikes, one each way along three axes, the whole burst turned at random
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.38
		cone.height = 0.75
		cone.radial_segments = 12
		var dirs := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
		for k in mini(Data.BLAST_STAR_POINTS, dirs.size()):
			var sp := MeshInstance3D.new()
			sp.mesh = cone
			sp.material_override = mat
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dv: Vector3 = dirs[k]
			var b := Basis.looking_at(dv, Vector3.FORWARD if absf(dv.y) > 0.9 else Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5)
			sp.transform = Transform3D(b, dv * (0.55 + 0.75 * 0.5 - 0.05))
			root.add_child(sp)
		root.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
	add_child(root)
	root.global_position = at
	root.scale = Vector3.ONE * r * 0.15
	blast_shapes += 1
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * r * (0.8 if star else 1.0), Data.BLAST_SHAPE_TIME * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, Data.BLAST_SHAPE_TIME).set_delay(Data.BLAST_SHAPE_TIME * 0.25)
	tw.tween_callback(root.queue_free)

func _expire_burst(at: Vector3) -> void:
	_spark(at, Color(1.0, 0.7, 0.3), 22.0, 0.45)
	_spark(at, Color(1.0, 0.95, 0.8), 10.0, 0.25)

# ---------------------------------------------------------------- v11.66 (owner: "better explosions: sparks, particles")
## A burst of real particles on top of the fireball: white-hot streaking sparks, glowing embers that drift and fade,
## smoke that swells, and tumbling hull debris. Sized by the blast; a few at a time (phones), only near you.
var fx_bursts := 0      # (tests) bursts started
var _fx_live := 0
var _fx_res := {}
func _fx_mat(kind: String) -> StandardMaterial3D:
	if _fx_res.has(kind): return _fx_res[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind in ["spark", "ember", "nuke", "fire"]: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if kind in ["smoke", "fire", "trail_fire", "trail_smoke"]:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_texture = _fire_puff_tex()
	if kind == "trail_fire": m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_fx_res[kind] = m
	return m

func _fx_grad(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / float(cols.size() - 1)))
	g.colors = PackedColorArray(cols)
	return g

func _fx_parts(amount: int, life: float, v0: float, v1: float, damp: float, mesh: Mesh, mat: Material, ramp: Gradient) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, amount)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.randomness = 0.6
	p.direction = Vector3(0, 0, 1)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.damping_min = damp * 0.6
	p.damping_max = damp
	p.mesh = mesh
	p.material_override = mat
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	return p

func _burst_fx(at: Vector3, size: float, scale_k := 1.0, nuke := false) -> void:   # (v11.85: nuke = light blue and purple, not fire)
	if not is_instance_valid(player) or _fx_live >= Data.FX_BURST_MAX: return
	var k: float = clampf(size / 52.0, 0.3, 4.0) * scale_k
	if at.distance_to(player.global_position) > Data.FX_BURST_RANGE * maxf(1.0, k): return
	fx_bursts += 1
	_fx_live += 1
	var root := Node3D.new()
	root.name = "BurstFX"
	add_child(root)
	root.global_position = at
	var q: float = clampf(k, 0.5, 2.5)   # (how many: grows slower than the size)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.22, 3.2, 0.22) * clampf(k, 0.6, 3.5)
	var sp := _fx_parts(int(Data.FX_SPARKS * q), 0.9, 70.0 * k, 210.0 * k, 3.0, spark, _fx_mat("spark"),
		_fx_grad([Color(0.9, 0.97, 1.0, 1), Color(0.5, 0.85, 1.0, 1), Color(0.55, 0.4, 1.0, 0.8), Color(0.4, 0.15, 0.7, 0)] if nuke else [Color(1.0, 0.95, 0.7, 1), Color(1.0, 0.7, 0.25, 1), Color(1.0, 0.4, 0.08, 0.8), Color(0.8, 0.15, 0.05, 0)]))
	sp.particle_flag_align_y = true   # (each spark a streak along its flight)
	sp.scale_amount_min = 0.5
	root.add_child(sp)
	var ember := SphereMesh.new()
	ember.radius = 0.55 * clampf(k, 0.6, 3.5)
	ember.height = ember.radius * 2.0
	ember.radial_segments = 6
	ember.rings = 3
	root.add_child(_fx_parts(int(Data.FX_EMBERS * q), 2.4, 12.0 * k, 75.0 * k, 1.2, ember, _fx_mat("ember"),
		_fx_grad([Color(0.9, 0.97, 1.0, 1), Color(0.45, 0.75, 1.0, 1), Color(0.55, 0.25, 0.9, 0.7), Color(0.2, 0.05, 0.35, 0)] if nuke else [Color(1.0, 0.95, 0.7, 1), Color(1.0, 0.55, 0.15, 1), Color(0.9, 0.2, 0.05, 0.7), Color(0.3, 0.05, 0.0, 0)])))
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 16.0 * k
	var sm := _fx_parts(int(Data.FX_SMOKE * minf(q, 1.6)), 3.2, 3.0 * k, 16.0 * k, 0.6, puff, _fx_mat("smoke"),
		_fx_grad([Color(0.4, 0.25, 0.6, 0.0), Color(0.4, 0.25, 0.65, 0.5), Color(0.28, 0.2, 0.5, 0.3), Color(0.2, 0.15, 0.35, 0)] if nuke else [Color(0.35, 0.3, 0.28, 0.0), Color(0.3, 0.27, 0.26, 0.55), Color(0.2, 0.2, 0.22, 0.35), Color(0.15, 0.15, 0.17, 0)]))
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.8))
	sm.scale_amount_curve = grow
	sm.angle_max = 360.0
	root.add_child(sm)
	var chunk := BoxMesh.new()
	chunk.size = Vector3(1.4, 0.7, 1.0) * clampf(k, 0.6, 3.5)
	var db := _fx_parts(int(Data.FX_DEBRIS * q), 3.0, 18.0 * k, 65.0 * k, 0.4, chunk, _fx_mat("debris"),
		_fx_grad([Color(1.0, 0.6, 0.3, 1), Color(0.32, 0.3, 0.32, 1), Color(0.25, 0.24, 0.26, 1), Color(0.2, 0.2, 0.22, 0)]))
	db.angular_velocity_min = -280.0
	db.angular_velocity_max = 280.0
	db.scale_amount_min = 0.35
	db.scale_amount_max = 1.3
	root.add_child(db)
	# v11.67 (owner, Freelancer): a billowing fireball of soft fire puffs (white-hot -> orange -> red -> smoke), and a
	# quick light that lights up the ships and rocks round it
	var fq := QuadMesh.new()
	fq.size = Vector2.ONE * 21.0 * k
	var fb := _fx_parts(int(Data.FX_FIRE * q), 1.2, 6.0 * k, 34.0 * k, 2.0, fq, _fx_mat("fire"),
		_fx_grad([Color(0.95, 1.0, 1.0, 1), Color(0.55, 0.85, 1.0, 1), Color(0.45, 0.45, 1.0, 0.9), Color(0.45, 0.15, 0.75, 0.6), Color(0.15, 0.08, 0.25, 0)] if nuke else [Color(1.0, 1.0, 0.9, 1), Color(1.0, 0.8, 0.35, 1), Color(1.0, 0.45, 0.1, 0.9), Color(0.6, 0.12, 0.04, 0.6), Color(0.15, 0.1, 0.1, 0)]))
	var fgrow := Curve.new()
	fgrow.add_point(Vector2(0, 0.25))
	fgrow.add_point(Vector2(0.3, 1.0))
	fgrow.add_point(Vector2(1, 1.5))
	fb.scale_amount_curve = fgrow
	fb.angle_max = 360.0
	fb.angular_velocity_min = -60.0
	fb.angular_velocity_max = 60.0
	root.add_child(fb)
	if _fx_lights < Data.FX_LIGHTS:
		_fx_lights += 1
		var lt := OmniLight3D.new()
		lt.light_color = Color(0.55, 0.75, 1.0) if nuke else Color(1.0, 0.72, 0.38)
		lt.light_energy = 7.0
		lt.omni_range = 60.0 * k + 40.0
		lt.shadow_enabled = false
		root.add_child(lt)
		var ltw := lt.create_tween()
		ltw.tween_property(lt, "light_energy", 0.0, 0.5).set_ease(Tween.EASE_OUT)
		ltw.tween_callback(func():
			_fx_lights -= 1
			lt.queue_free())
	get_tree().create_timer(3.4).timeout.connect(func():
		_fx_live -= 1
		if is_instance_valid(root): root.queue_free())

## v11.66 (owner: "the nuke is just a sphere: a pointed sphere with lots of spikes, a slow spin, a double growth"):
## a glowing core with spikes all round, white-hot inside an orange shell. It grows to the first blast, holds, then
## grows again (to the second, bigger blast) while it turns slowly, and fades. Sparks and embers burst at each step.
var nuke_fx_log: Array = []   # (tests) [spikes, r1, r2]
## v11.85 (owner): the nuke blast is a lumpy ball of hard square tiles, each rising to a small pyramid point (not
## big cone spikes), light blue going purple, with purple smoke and 6 streams of electricity twisting round inside.
## It grows the whole time (to the first blast, then on to the second) while turning slowly, half a turn start to end,
## and everything fades together at the end.
const NUKE_TILE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 c1 : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform vec4 c2 : source_color = vec4(0.62, 0.32, 1.0, 1.0);
uniform float fade = 1.0;
uniform float strength = 1.0;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);          // flat tiles: each facet its own shade
	vec3 c = mix(c2.rgb, c1.rgb, f) * (0.12 + 0.42 * f) + vec3(0.7, 0.85, 1.0) * pow(f, 14.0) * 0.35;
	ALBEDO = c * fade * strength;
}
"""
const NUKE_ARC_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float fade = 1.0;
void fragment() { ALBEDO = COLOR.rgb * fade * 2.2; }
"""
static var _nuke_tiles: ArrayMesh
var nuke_fx_live: Array = []   # {root, arcs, mats, smoke, t, total, fade_at, seeds}
func _nuke_tile_mesh() -> ArrayMesh:
	if _nuke_tiles != null: return _nuke_tiles
	var r := RandomNumberGenerator.new()
	r.seed = 85
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # flat: hard tiles
	var G: int = Data.NUKE_TILES
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := n.cross(u)
		for i in G:
			for j in G:
				var a0 := -1.0 + 2.0 * i / G
				var a1 := -1.0 + 2.0 * (i + 1) / G
				var b0 := -1.0 + 2.0 * j / G
				var b1 := -1.0 + 2.0 * (j + 1) / G
				var rad := r.randf_range(0.86, 1.0)   # not an exact sphere
				var cs: Array = []
				for ab in [[a0, b0], [a1, b0], [a1, b1], [a0, b1]]:
					cs.append((n + u * float(ab[0]) + v * float(ab[1])).normalized())
				var mid: Vector3 = ((cs[0] + cs[1] + cs[2] + cs[3]) as Vector3).normalized()
				for k in 4: cs[k] = (mid.lerp(cs[k], 0.9)).normalized() * rad   # (a thin gap between tiles)
				var apex := mid * (rad + r.randf_range(0.07, 0.24))   # the pyramid point
				for k in 4:
					st.add_vertex(cs[k])
					st.add_vertex(cs[(k + 1) % 4])
					st.add_vertex(apex)
	st.generate_normals()
	_nuke_tiles = st.commit()
	return _nuke_tiles

func _nuke_fx(at: Vector3, r1: float, r2: float) -> void:
	blast_shapes += 1
	var root := Node3D.new()
	root.name = "NukeFX"
	add_child(root)
	root.global_position = at
	var mats: Array = []
	var tile_m := ShaderMaterial.new()
	tile_m.shader = Shader.new()
	tile_m.shader.code = NUKE_TILE_SHADER
	mats.append(tile_m)
	var shell := MeshInstance3D.new()
	shell.mesh = _nuke_tile_mesh()
	shell.material_override = tile_m
	root.add_child(shell)
	var core_m := ShaderMaterial.new()   # a bright inner glow seen through the gaps
	core_m.shader = tile_m.shader
	core_m.set_shader_parameter("c1", Color(0.85, 0.95, 1.0))
	core_m.set_shader_parameter("c2", Color(0.4, 0.55, 1.0))
	core_m.set_shader_parameter("strength", 0.45)
	mats.append(core_m)
	var core := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.32
	cs.height = 0.64
	cs.radial_segments = 16
	cs.rings = 8
	core.mesh = cs
	core.material_override = core_m
	root.add_child(core)
	var smoke: Array = []   # purple smoke drifting inside
	for i in Data.NUKE_SMOKE:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * _rng.randf_range(0.5, 0.9)
		q.mesh = qm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.albedo_texture = _fire_puff_tex()
		sm.albedo_color = Color(0.5, 0.22, 0.85, 0.75).lerp(Color(0.3, 0.45, 1.0, 0.65), _rng.randf() * 0.5)
		sm.no_depth_test = false
		q.material_override = sm
		q.position = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(0.1, 0.5)
		root.add_child(q)
		smoke.append({"node": q, "mat": sm, "a": sm.albedo_color.a, "ph": _rng.randf() * TAU})
	var arc_m := ShaderMaterial.new()   # the electricity
	arc_m.shader = Shader.new()
	arc_m.shader.code = NUKE_ARC_SHADER
	mats.append(arc_m)
	var arcs := MeshInstance3D.new()
	arcs.mesh = ImmediateMesh.new()
	arcs.material_override = arc_m
	root.add_child(arcs)
	var seeds: Array = []
	for i in Data.NUKE_ARCS:
		var ax := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		seeds.append({"axis": ax, "ph": _rng.randf() * TAU, "w": _rng.randf_range(1.6, 3.2) * (1.0 if i % 2 == 0 else -1.0), "rad": _rng.randf_range(0.5, 0.8),
			"col": Color(0.6, 0.9, 1.0) if i % 2 == 0 else Color(0.8, 0.55, 1.0)})
	for c in root.get_children(): (c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0)
	root.scale = Vector3.ONE * r1 * 0.05
	nuke_fx_log.append([Data.NUKE_TILES * Data.NUKE_TILES * 6, r1, r2])
	if nuke_fx_log.size() > 10: nuke_fx_log.pop_front()
	var T: Array = Data.NUKE_FX_TIMES   # [first grow, second grow, fade (still growing)]
	var total: float = float(T[0]) + float(T[1]) + float(T[2])
	var tw := root.create_tween()   # it never stops growing: to the first blast, on to the second, a little more as it fades
	tw.tween_property(root, "scale", Vector3.ONE * r1 * 0.75 * Data.NUKE_FX_SIZE, float(T[0])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector3.ONE * r2 * 0.75 * Data.NUKE_FX_SIZE, float(T[1])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func(): _burst_fx(at, Data.BLAST_NUKE_2[0], 1.6, true))
	tw.tween_property(root, "scale", Vector3.ONE * r2 * 0.85 * Data.NUKE_FX_SIZE, float(T[2])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _nuke_fx_end(root))
	var spin := root.create_tween()   # the slow turn: Data.NUKE_TURN over the whole blast
	spin.tween_property(root, "rotation:y", root.rotation.y + Data.NUKE_TURN, total)
	nuke_fx_live.append({"root": root, "arcs": arcs, "mats": mats, "smoke": smoke, "t": 0.0, "total": total, "fade_at": float(T[0]) + float(T[1]), "seeds": seeds})
	_burst_fx(at, Data.BLAST_NUKE[0], 1.3, true)
	var dd := player.global_position.distance_to(at) if is_instance_valid(player) else 0.0
	Sfx.play("nuke_blast", clampf(2.0 - dd / 120.0, -24.0, 2.0))

func _nuke_fx_end(root: Node3D) -> void:
	nuke_fx_live = nuke_fx_live.filter(func(f): return f["root"] != root)
	root.queue_free()

## Every frame: the arcs crackle round inside, the smoke churns, and at the end it all fades out together.
func _update_nuke_fx(dt: float) -> void:
	for f in nuke_fx_live:
		if not is_instance_valid(f["root"]): continue
		f["t"] = float(f["t"]) + dt
		var t: float = f["t"]
		var fade := 1.0 - clampf((t - float(f["fade_at"])) / maxf(0.01, float(f["total"]) - float(f["fade_at"])), 0.0, 1.0)
		for m: ShaderMaterial in f["mats"]: m.set_shader_parameter("fade", fade)
		for sm in f["smoke"]:
			var q: MeshInstance3D = sm["node"]
			(sm["mat"] as StandardMaterial3D).albedo_color.a = float(sm["a"]) * fade
			q.position = q.position.rotated(Vector3.UP, dt * 0.6) * (1.0 + 0.04 * sin(t * 3.0 + float(sm["ph"])) * dt)
		var im: ImmediateMesh = (f["arcs"] as MeshInstance3D).mesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for sd in f["seeds"]:
			var ax: Vector3 = sd["axis"]
			var e1 := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
			var e2 := ax.cross(e1)
			var a0: float = float(sd["ph"]) + t * float(sd["w"])
			var pts: Array = []
			var N := 18
			for k in N + 1:   # an arc of ~200 degrees round its own axis, jagged like lightning
				var a := a0 + k * (3.5 / N)
				var rr: float = float(sd["rad"]) * (1.0 + 0.12 * sin(t * 9.0 + k))
				var p := (e1 * cos(a) + e2 * sin(a)) * rr + ax * 0.25 * sin(a * 2.0 + t * 4.0)
				if k > 0 and k < N: p += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.06
				pts.append(p)
			var c: Color = sd["col"]
			for k in N:
				var p0: Vector3 = pts[k]
				var p1: Vector3 = pts[k + 1]
				var side := (p1 - p0).cross(p0).normalized() * 0.03
				for v in [p0 - side, p0 + side, p1 + side, p0 - side, p1 + side, p1 - side]:
					im.surface_set_color(c)
					im.surface_add_vertex(v)
		im.surface_end()

## v11.85 (owner): firing a nuke: 4 streams of light swirl round it as it shoots out.
func _nuke_swirl(mi: Node3D) -> void:
	var sw := Node3D.new()
	sw.name = "NukeSwirl"
	mi.add_child(sw)
	# v12.56 (owner: "just 3 lines that swirl from it ... like its tail, they disappear; primary colours, red, blue and
	# yellow ... take out the balls of light"): three thin corkscrew streaks behind it (a dense run of tiny glows)
	var cols3 := [Color(1.0, 0.18, 0.15), Color(0.2, 0.45, 1.0), Color(1.0, 0.88, 0.15)]
	for i in 3:
		var em := Node3D.new()
		em.position = Vector3(cos(i * TAU / 3.0), sin(i * TAU / 3.0), 0.0) * Data.NUKE_SWIRL_R
		sw.add_child(em)
		var ps := CPUParticles3D.new()
		ps.local_coords = false   # (the trail stays behind in space: a corkscrew of light)
		ps.amount = 220
		ps.lifetime = 0.55
		ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
		ps.gravity = Vector3.ZERO
		ps.initial_velocity_min = 0.0
		ps.initial_velocity_max = 0.0
		ps.scale_amount_min = 0.9
		ps.scale_amount_max = 1.2
		var cv := Curve.new()
		cv.add_point(Vector2(0, 1))
		cv.add_point(Vector2(1, 0))
		ps.scale_amount_curve = cv
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * 0.9
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mm.albedo_texture = _fire_puff_tex()
		mm.vertex_color_use_as_albedo = true
		qm.material = mm
		ps.mesh = qm
		ps.color = cols3[i]
		var gr := Gradient.new()
		gr.set_color(0, ps.color)
		gr.set_color(1, Color(ps.color.r, ps.color.g, ps.color.b, 0.0))
		ps.color_ramp = gr
		em.add_child(ps)
	var tw := sw.create_tween().set_loops()
	tw.tween_property(sw, "rotation:z", TAU, 1.0 / Data.NUKE_SWIRL_HZ).from(0.0)

var _fx_lights := 0
static var _puff_texture: ImageTexture
## v11.67: a soft, lumpy puff (radial fade x noise) for the fireball, the smoke and the burning trails.
func _fire_puff_tex() -> ImageTexture:
	if _puff_texture != null: return _puff_texture
	var sz := 64
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.frequency = 0.09
	nz.fractal_octaves = 3
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var d := Vector2(x - sz / 2.0 + 0.5, y - sz / 2.0 + 0.5).length() / (sz / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.5) * clampf(0.55 + nz.get_noise_2d(x, y) * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a * 1.4, 0.0, 1.0)))
	_puff_texture = ImageTexture.create_from_image(img)
	return _puff_texture

## v11.67 (owner, Freelancer: "the fighters need really good explosions"): the ship breaks apart. Its own pieces (or
## chunks of it, for a one-piece model) fly off tumbling, each trailing fire and black smoke, then pop and are gone.
## false = too far away / nothing to break (the old shrink is used).
var breakups := 0   # (tests)
func _breakup(e: Dictionary) -> bool:
	var n: Node3D = e["node"]
	if not is_instance_valid(n) or not is_instance_valid(player) or n.global_position.distance_to(player.global_position) > Data.FX_BURST_RANGE: return false
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false).filter(func(m): return (m as MeshInstance3D).mesh != null and (m as MeshInstance3D).is_visible_in_tree())
	if meshes.is_empty(): return false
	meshes.sort_custom(func(a, b): return (a as MeshInstance3D).get_aabb().get_volume() > (b as MeshInstance3D).get_aabb().get_volume())
	var c := n.global_position
	var r: float = maxf(float(n.get_meta("radius", 7.0)), 3.0)
	var v0: Vector3 = e.get("vel", Vector3.ZERO) if e.get("vel", Vector3.ZERO) is Vector3 else Vector3.ZERO
	var pieces: Array = []
	if meshes.size() >= 3:   # its own parts: the biggest few
		for m in meshes.slice(0, Data.FX_PIECES): pieces.append([m, (m as MeshInstance3D).global_transform])
	else:   # one-piece model: the same hull, broken into smaller chunks
		var m0: MeshInstance3D = meshes[0]
		for i in Data.FX_PIECES:
			var off := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized() * r * 0.3
			var xf: Transform3D = m0.global_transform
			xf.basis = xf.basis.scaled(Vector3.ONE * _rng.randf_range(0.32, 0.5))
			xf.origin += off
			pieces.append([m0, xf])
	breakups += 1
	for pc in pieces:
		var src: MeshInstance3D = pc[0]
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		for si in src.get_surface_override_material_count(): mi.set_surface_override_material(si, src.get_surface_override_material(si))
		mi.material_override = src.material_override
		var burnt := StandardMaterial3D.new()   # (scorched: a dark overlay)
		burnt.albedo_color = Color(0.05, 0.03, 0.02, 0.45)
		burnt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_overlay = burnt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = pc[1]
		var out := (mi.global_position - c)
		out = out.normalized() if out.length() > 0.3 else Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.5), _rng.randfn(0, 1)).normalized()
		var vel := v0 * 0.6 + out * _rng.randf_range(12.0, 30.0) * clampf(r / 7.0, 1.0, 4.0)
		var spin := Vector3(_rng.randfn(0, 1), _rng.randfn(0, 1), _rng.randfn(0, 1)) * _rng.randf_range(1.5, 4.0)
		# the trail: fire at the piece, smoke left behind it (world space, so it streams out behind)
		var tq := QuadMesh.new()
		tq.size = Vector2.ONE * clampf(r * 0.8, 3.5, 22.0)
		var fire := _fx_parts(28, 0.5, 0.0, 3.0, 0.0, tq, _fx_mat("trail_fire"), _fx_grad([Color(1.0, 0.9, 0.5, 1), Color(1.0, 0.5, 0.12, 0.9), Color(0.5, 0.1, 0.03, 0)]))
		fire.one_shot = false
		fire.explosiveness = 0.0
		fire.local_coords = false
		mi.add_child(fire)
		var tq2 := QuadMesh.new()
		tq2.size = Vector2.ONE * clampf(r * 1.1, 5.0, 30.0)
		var smoke := _fx_parts(22, 1.6, 0.0, 2.0, 0.0, tq2, _fx_mat("trail_smoke"), _fx_grad([Color(0.3, 0.27, 0.25, 0.0), Color(0.18, 0.16, 0.16, 0.6), Color(0.1, 0.1, 0.1, 0)]))
		smoke.one_shot = false
		smoke.explosiveness = 0.0
		smoke.local_coords = false
		var sg := Curve.new()
		sg.add_point(Vector2(0, 0.5))
		sg.add_point(Vector2(1, 2.0))
		smoke.scale_amount_curve = sg
		mi.add_child(smoke)
		var life := _rng.randf_range(Data.FX_PIECE_LIFE[0], Data.FX_PIECE_LIFE[1])
		_pieces.append({"node": mi, "vel": vel, "spin": spin, "life": life, "fire": fire, "smoke": smoke, "r": r})
	return true

var _pieces: Array = []
func _update_pieces(dt: float) -> void:
	for i in range(_pieces.size() - 1, -1, -1):
		var p: Dictionary = _pieces[i]
		var mi: MeshInstance3D = p["node"]
		if not is_instance_valid(mi):
			_pieces.remove_at(i)
			continue
		p["life"] = float(p["life"]) - dt
		p["vel"] = (p["vel"] as Vector3) * (1.0 - 0.25 * dt)
		mi.global_position += (p["vel"] as Vector3) * dt
		var sp: Vector3 = p["spin"]
		mi.rotate(sp.normalized(), sp.length() * dt)
		if float(p["life"]) <= 0.0:   # it burns out with a last small pop; its smoke lingers a moment
			_spark(mi.global_position, Color(1.0, 0.7, 0.3), float(p["r"]) * 1.6, 0.35)
			(p["fire"] as CPUParticles3D).emitting = false
			(p["smoke"] as CPUParticles3D).emitting = false
			mi.visible = false
			get_tree().create_timer(1.7).timeout.connect(mi.queue_free)
			_pieces.remove_at(i)

var waypoint: Node3D = null   # the player's own map waypoint (radar map -> tap anywhere -> SET COURSE)

## Put the custom waypoint at a point in this system (one at a time) and return it.
func waypoint_at(p: Vector3) -> Node3D:
	if not is_instance_valid(waypoint):
		waypoint = Node3D.new()
		waypoint.name = "Waypoint"
		waypoint.set_meta("kind", "waypoint")
		waypoint.set_meta("radius", 30.0)
		add_child(waypoint)
	if waypoint.has_meta("lane_mouth"): waypoint.remove_meta("lane_mouth")   # (one shared marker: only a lane pick sets it)
	waypoint.global_position = p
	return waypoint

var corner_haze := 0.0   # 0..1 inside the wrap-corner cloud bank

## EXPERIMENT (v1.5v, changed v1.9b): the mech meets a block wall ahead (higher than a step). It can't walk into the
## wall, and (v1.9b) pushing no longer digs it. Before v1.9b the push dug it by the same rules as a shot: sand and dirt give way steadily (it plows on), stone breaks
## a hit at a time and shoves the mech back each push, obsidian doesn't break and just bounces it off. No damage, ever.
var _lava_t := 0.0
var _dig_cd := 0.0
var dig_log := {"soft": 0, "stone": 0, "bounce": 0, "blocked": 0}   # (tests)
var _foot_free := Vector3.INF   # v13.301: the last spot a person on foot stood in the open
func _mech_dig(dt: float) -> void:
	_dig_cd = maxf(0.0, _dig_cd - dt)
	if not is_instance_valid(player): return
	var hv := Vector3(vel.x, 0.0, vel.z)
	if hv.length() < 2.0: return
	var dir := hv.normalized()
	var p := player.global_position
	var person := on_foot or escape_pilot   # v13.301 (owner: "I can't fit into the door of the building"): on foot you're people-sized, not mech-sized
	var q := p + dir * (maxf(Data.FOOT_WALL_REACH, hv.length() * dt * 1.5 + 0.5) if person else Data.MECH_DIG_REACH)   # (a person: at least this frame's step ahead, so a quick step never jumps a wall)
	var bf := _block_field_at(q.x, q.z)   # (v1.7a: the region ahead)
	if bf == null: return
	var feet := p.y - 6.0   # (the ground keeps the player 6 m up)
	if person:
		var here := _block_field_at(p.x, p.z)
		if here != null and not (here.is_solid(p.x, feet + Data.FOOT_MID, p.z) and here.is_solid(p.x, feet + Data.MECH_DIG_STEP + 0.5, p.z)): _foot_free = p
	var body := feet + Data.MECH_DIG_STEP + 0.5
	if person:   # a wall stops you only where it's solid at your middle AND over a step's height: a door (open at your middle, the
		# floor slab over it) lets you through; a block step (solid low, open above) you walk up as before
		if not (bf.is_solid(q.x, feet + Data.FOOT_MID, q.z) and bf.is_solid(q.x, body, q.z)): return
	elif not (bf.is_solid(q.x, body, q.z) or bf.is_solid(q.x, p.y + 1.0, q.z)): return   # open ahead, or a step it walks up
	var into := hv.dot(dir)
	vel -= dir * into   # it can't walk into the wall
	if bf.is_solid(p.x, body, p.z) and (not person or bf.is_solid(p.x, feet + Data.FOOT_MID, p.z)):
		if person and _foot_free != Vector3.INF and _foot_free.distance_to(p) < 30.0: player.global_position = Vector3(_foot_free.x, p.y, _foot_free.z)   # (a person: back to the last open spot)
		else: player.global_position -= dir * (into * dt + 0.5)   # already in it this frame: step back out
	# v1.9b (owner: "I'm just walking and breaking through the floor"): walking never breaks blocks any more. The wall
	# just stops you; the only way to break blocks is shooting them.
	if _dig_cd <= 0.0:
		dig_log["blocked"] = int(dig_log.get("blocked", 0)) + 1
		_dig_cd = Data.MECH_DIG_STONE_TICK

## EXPERIMENT: the block ground patch on this tile, if there is one (the route test's old 800 m patch).
func _block_field() -> BlockField:
	return tile_root.get_node_or_null("BlockField") as BlockField if is_instance_valid(tile_root) else null

## Every block field standing on this tile: the test patch, or (v1.7a) the regions built round you.
func _fields() -> Array:
	var out: Array = []
	if not is_instance_valid(tile_root): return out
	var tp := _block_field()
	if tp: out.append(tp)
	for r in _regions:
		var f: BlockField = _regions[r]
		if is_instance_valid(f): out.append(f)
	return out

## The block field under a tile-local point (null where the ground is the smooth sheet).
func _block_field_at(x: float, z: float) -> BlockField:
	if not is_instance_valid(tile_root): return null
	var tp := _block_field()
	if tp and tp.covers(x, z): return tp
	var f: BlockField = _regions.get(_region_key_at(x, z))
	return f if is_instance_valid(f) and f.covers(x, z) else null

## v1.7d: regions are keyed by which tile they belong to (relative to this one: -1, 0, 1 each way) and which square of
## it, so the blocks run on across a tile border: a neighbour's regions are built in this tile's frame.
func _region_key_at(x: float, z: float) -> Vector4i:
	var tdx := clampi(floori((x + Surface.EDGE) / Surface.TILE), -1, 1)
	var tdz := clampi(floori((z + Surface.EDGE) / Surface.TILE), -1, 1)
	var r := BlockField.region_of(x - tdx * Surface.TILE, z - tdz * Surface.TILE)
	return Vector4i(tdx, tdz, r.x, r.y)

func _key_tile(k: Vector4i) -> int:
	return tile if k.x == 0 and k.y == 0 else Surface.neighbour(planet_id, tile, Vector2i(k.x, k.y))

func _key_centre(k: Vector4i) -> Vector2:
	return BlockField.region_centre(Vector2i(k.z, k.w)) + Vector2(k.x, k.y) * Surface.TILE

## Where a shot from a to b first meets block ground: [field, point] ([null, INF] if it doesn't).
func _ray_blocks(a: Vector3, b: Vector3) -> Array:
	var best: BlockField = null
	var at := Vector3.INF
	var bd := INF
	for f in _fields():
		var hp: Vector3 = (f as BlockField).ray_hit(a, b)
		if hp != Vector3.INF and a.distance_to(hp) < bd:
			bd = a.distance_to(hp)
			best = f
			at = hp
	return [best, at]

## v1.7d: a blast digs every region it reaches (one right on a region edge digs both sides). Returns what the region
## that was hit broke (for sparks and sounds).
## v13.355: a blast near the block ground (a mine, a nuke going off in the air close over it) digs where it is.
func _ground_dig(at: Vector3, kind: String) -> void:
	if not surface_mode or boarding: return
	var bf := _block_field_at(at.x, at.z)
	if bf == null: return
	var r: float = (Data.BLOCK_BLAST.get(kind, Data.BLOCK_BLAST["gun"]) as Array)[0]
	var gy: float = bf.ground_for(at.x, at.y, at.z) if bf.has_method("ground_for") else -INF
	if gy == -INF or at.y - gy > r: return   # (too high over it to reach it)
	_blast_blocks(Vector3(at.x, minf(at.y, gy + 1.0), at.z), kind, bf)

func _blast_blocks(at: Vector3, kind: String, hit: BlockField) -> Dictionary:
	var res: Dictionary = hit.blast(at, kind)
	if wildlife != null and is_instance_valid(wildlife): wildlife.on_blast(at, kind)   # (v12.41) shots hurt / scare the animals
	var r: float = (Data.BLOCK_BLAST.get(kind, Data.BLOCK_BLAST["gun"]) as Array)[0]
	for f in _fields():
		var bf: BlockField = f
		if bf == hit: continue
		var half := bf.cols * Data.BLOCK_BIG * 0.5
		if absf(at.x - bf.center.x) < half + r and absf(at.z - bf.center.y) < half + r: bf.blast(at, kind)
	return res

func _over_blocks() -> bool:
	return is_instance_valid(player) and _block_field_at(player.global_position.x, player.global_position.z) != null

## v1.7a, step 9: the whole planet is blocks. The 500 m regions round you are built from the seed as you fly (the
## nearest missing one each frame) and freed once you are well away; the smooth sheet is cut out under each one, so
## from far off you see the smooth ground and close up you stand on blocks. Blasts and digging are kept per region.
var _regions := {}       # Vector4i(tile dx, tile dz, rx, rz) -> BlockField
## v1.7m underground light: the ship's flashlight (on under cover) and a few real lights at the nearest glowing things.
var flashlight: SpotLight3D
var flare: MeshInstance3D = null   # v1.8j: the lamp's glare
var underwater := false            # v1.8j: the camera is in water
var glow_lights: Array = []   # OmniLight3D pool
var _glow_t := 0.0
func _update_light(dt: float, bf: BlockField, p: Vector3) -> void:
	if flashlight == null and is_instance_valid(player):
		flashlight = SpotLight3D.new()
		flashlight.name = "Flashlight"
		var fl: Array = Data.FLASHLIGHT
		flashlight.light_color = fl[0]
		flashlight.light_energy = fl[1]
		flashlight.spot_range = fl[2]
		flashlight.spot_angle = fl[3]
		flashlight.shadow_enabled = false
		flashlight.visible = false
		player.add_child(flashlight)
		flashlight.position = Vector3(0, 0, -3)
	if flashlight:
		# v1.8j: under water (the camera in the blocks' water, or below the sea) the lamp is on, sea-green and shorter
		var cp: Vector3 = cam.global_position if is_instance_valid(cam) else p
		var cbf: BlockField = _block_field_at(cp.x, cp.z)
		underwater = (cbf != null and cbf.fluid_at(cp.x, cp.y, cp.z) == "water") or (_water and cp.y < -1.0 and Surface.height(planet_id, tile, cp.x, cp.z) < cp.y and (cbf == null or cbf.top_at(cp.x, cp.z) < cp.y))
		var fl: Array = Data.FLASHLIGHT_WATER if underwater else Data.FLASHLIGHT
		flashlight.light_color = fl[0]
		flashlight.light_energy = fl[1]
		flashlight.spot_range = fl[2]
		flashlight.spot_angle = fl[3]
		flashlight.visible = underwater or (bf != null and bf.ceiling_above(p.x, p.y - 6.0, p.z) < INF)   # under a roof: it comes on
		if flare == null:   # the glare at the lamp
			flare = MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2.ONE * float(Data.FLASHLIGHT_FLARE[1])
			flare.mesh = q
			var fm := _glow_mat(Data.FLASHLIGHT_FLARE[0]).duplicate() as StandardMaterial3D
			fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			flare.material_override = fm
			flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flashlight.add_child(flare)
			flare.position = Vector3(0, 0, -0.6)
		flare.visible = flashlight.visible and not (GS.view == "cockpit")
	_glow_t -= dt
	if _glow_t > 0.0: return
	_glow_t = 0.3
	var pts: Array = []
	for f in _fields():
		var bfg: BlockField = f
		if Vector2(bfg.center.x - p.x, bfg.center.y - p.z).length() > Data.GLOW_REACH + Data.BLOCK_REGION: continue   # (v1.7q: only the near ones)
		pts.append_array(bfg.glow_points(p, Data.GLOW_REACH))
	pts.sort_custom(func(a, b): return p.distance_squared_to(a[0]) < p.distance_squared_to(b[0]))
	while glow_lights.size() < Data.GLOW_LIGHTS and not pts.is_empty():
		var ol := OmniLight3D.new()
		ol.shadow_enabled = false
		ol.visible = false
		add_child(ol)
		glow_lights.append(ol)
	for i in glow_lights.size():
		var ol: OmniLight3D = glow_lights[i]
		if i >= pts.size():
			ol.visible = false
			continue
		var spec: Array = Data.GLOW_LIGHT.get(str(pts[i][1]), Data.GLOW_LIGHT["lava"])
		ol.global_position = pts[i][0]
		ol.light_color = spec[0]
		ol.light_energy = spec[1]
		ol.omni_range = spec[2]
		ol.set_meta("kind", pts[i][1])
		ol.visible = true
var regions_pending := true   # v12.52: block ground still being built round you
## v12.52: the block ground right round you (your region and the four beside it) is built
func ground_ready() -> bool:
	if not BlockField.regions_on() or sun_surface or not is_instance_valid(player) or not is_instance_valid(tile_root): return true
	var p := player.global_position
	for o in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var k := _region_key_at(p.x + o.x * Data.BLOCK_REGION, p.z + o.y * Data.BLOCK_REGION)
		if not _regions.has(k) and _region_wanted(k): return false
	return true
var region_ms := 0.0     # how long the last region took to build (ms, tests)
var regions_built := 0   # (tests)
var _building: BlockField = null   # the region being built now (outside the tree until it's done)
var _building_key := Vector4i.ZERO
var _build_t0 := 0
func _update_regions() -> void:
	if not BlockField.regions_on() or sun_surface or not is_instance_valid(tile_root) or not is_instance_valid(player):
		regions_pending = false
		return
	var p := player.global_position
	var pp := Vector2(p.x, p.z)
	var changed := false
	var reach := (Data.BLOCK_REGION_KEEP + 0.5) * Data.BLOCK_REGION
	for k in _regions.keys():
		var c := _key_centre(k)
		if maxf(absf(c.x - pp.x), absf(c.y - pp.y)) > reach or not is_instance_valid(_regions[k]):
			if is_instance_valid(_regions[k]): (_regions[k] as Node).queue_free()
			_regions.erase(k)
			changed = true
	var best := Vector4i.ZERO
	var found := false
	var bd := 1e18
	for dz in range(-Data.BLOCK_REGION_REACH, Data.BLOCK_REGION_REACH + 1):
		for dx in range(-Data.BLOCK_REGION_REACH, Data.BLOCK_REGION_REACH + 1):
			var k := _region_key_at(p.x + dx * Data.BLOCK_REGION, p.z + dz * Data.BLOCK_REGION)
			if _regions.has(k) or not _region_wanted(k): continue
			var d := _key_centre(k).distance_squared_to(pp)
			if d < bd:
				bd = d
				best = k
				found = true
	if Surface.botw(planet_id) and _botw_ground(pp, reach): changed = true
	regions_pending = found or _building != null   # v12.52: (the landing waits for this)
	if _building != null:   # one region at a time, built a little each frame
		if _building.built:
			tile_root.add_child(_building)
			_building.mined.connect(_on_mined)
			_regions[_building_key] = _building
			region_ms = (Time.get_ticks_usec() - _build_t0) / 1000.0
			regions_built += 1
			_building = null
			changed = true
	elif found:
		_building = BlockField.new()
		_building_key = best
		_build_t0 = Time.get_ticks_usec()
		_building.build(planet_id, _key_tile(best), Vector2i(best.z, best.w), true, Vector2(best.x, best.y) * Surface.TILE)
	if changed: _set_cuts()

## v13.366: the fine smooth ground round you on a Breath of the Wild test world (BotwGround): the same 3 x 3 regions the
## block ground used, outside the city; one built a few rows a frame, dropped once you're well away. True when the set
## of standing ones changed (the coarse sheet's cut-outs follow).
var _smooth := {}            # Vector4i -> BotwGround
var _smooth_building: BotwGround = null
var _smooth_key := Vector4i.ZERO
func _botw_ground(pp: Vector2, reach: float) -> bool:
	var changed := false
	for k in _smooth.keys():
		var c := _key_centre(k)
		if maxf(absf(c.x - pp.x), absf(c.y - pp.y)) > reach or not is_instance_valid(_smooth[k]):
			if is_instance_valid(_smooth[k]): (_smooth[k] as Node).queue_free()
			_smooth.erase(k)
			changed = true
	if _smooth_building != null:
		if _smooth_building.step(12):
			tile_root.add_child(_smooth_building)
			_smooth[_smooth_key] = _smooth_building
			_smooth_building = null
			changed = true
		return changed
	var best := Vector4i.ZERO
	var bd := 1e18
	var found := false
	for dz in range(-Data.BLOCK_REGION_REACH, Data.BLOCK_REGION_REACH + 1):
		for dx in range(-Data.BLOCK_REGION_REACH, Data.BLOCK_REGION_REACH + 1):
			var k := _region_key_at(pp.x + dx * Data.BLOCK_REGION, pp.y + dz * Data.BLOCK_REGION)
			if _smooth.has(k) or _region_wanted(k): continue
			var d := _key_centre(k).distance_squared_to(pp)
			if d < bd:
				bd = d
				best = k
				found = true
	if found:
		_smooth_building = BotwGround.new()
		_smooth_building.name = "BotwGround_%d_%d_%d_%d" % [best.x, best.y, best.z, best.w]
		var c2 := _key_centre(best)
		_smooth_building.start(planet_id, _key_tile(best), Vector2i(best.z, best.w), c2 - Vector2.ONE * Data.BLOCK_REGION * 0.5, Vector2(best.x, best.y) * Surface.TILE)
		_smooth_key = best
	return changed

## v13.366: on a Breath of the Wild test world the block ground is shelved: only a city's blocks are built (its
## buildings, streets and floors are blocks); everywhere else is the smooth generated land.
func _region_wanted(k: Vector4i) -> bool:
	if not Surface.botw(planet_id): return true
	return CityPlan.is_city_region(planet_id, _key_tile(k), Vector2i(k.z, k.w))

## Build one of this tile's regions now, all at once (tests).
func _build_region(r: Vector2i) -> BlockField:
	var t0 := Time.get_ticks_usec()
	var bf := BlockField.new()
	bf.build(planet_id, tile, r)
	tile_root.add_child(bf)
	bf.mined.connect(_on_mined)
	_regions[Vector4i(0, 0, r.x, r.y)] = bf
	region_ms = (Time.get_ticks_usec() - t0) / 1000.0
	regions_built += 1
	return bf

## Tell the tile's smooth ground where not to draw (under every region standing now): a small mask, one texel per
## 500 m region over this tile and its eight neighbours (v1.7q).
var cut_count := 0   # (tests)
func _set_cuts() -> void:
	var terr := tile_root.get_node_or_null("Terrain") as MeshInstance3D if is_instance_valid(tile_root) else null
	var sm := terr.material_override as ShaderMaterial if terr else null
	if sm == null: return
	var nr := int(round(Surface.TILE / Data.BLOCK_REGION))
	var side := nr * 3
	var img := Image.create(side, side, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	cut_count = 0
	for k in _regions:
		if not is_instance_valid(_regions[k]): continue
		var kv: Vector4i = k
		img.set_pixel((kv.x + 1) * nr + kv.z, (kv.y + 1) * nr + kv.w, Color(1, 1, 1))
		cut_count += 1
	for k in _smooth:   # v13.366: the fine smooth ground stands in for the coarse sheet there too
		if not is_instance_valid(_smooth[k]): continue
		var kv2: Vector4i = k
		img.set_pixel((kv2.x + 1) * nr + kv2.z, (kv2.y + 1) * nr + kv2.w, Color(1, 1, 1))
	sm.set_shader_parameter("cut_mask", ImageTexture.create_from_image(img))
	for cn in tile_root.get_children():   # v13.272: a city block's far skyline hides once its real blocks stand
		if not str(cn.name).begins_with("City_"): continue
		var parts := str(cn.name).split("_")
		var rk := Vector4i(0, 0, int(parts[1]), int(parts[2]))
		(cn as Node3D).visible = not (_regions.has(rk) and is_instance_valid(_regions[rk]))
	sm.set_shader_parameter("cut_area", Vector4(-Surface.EDGE - Surface.TILE, -Surface.EDGE - Surface.TILE, Data.BLOCK_REGION, side))

func _ground(x: float, z: float) -> float:
	if boarding: return Boarding.floor_at(Vector3(x, 0.0, z))   # v11.71: the battleship's decks (ramps, the belly lower)
	var h := Surface.height(planet_id, tile, x, z)
	if _water: h = maxf(h, 0.0)
	var bf := _block_field_at(x, z)
	if bf: h = bf.top_at(x, z)
	var isl := Surface.island_at(planet_id, tile, x, z)   # v1.7c: the floating pad island
	if not isl.is_empty(): h = maxf(h, float(isl[0]))   # EXPERIMENT: the big blocks are the ground there
	return h

## Ground contact, tile edges (wrap to the next tile) and the ceiling (back to orbit).
## v12.28: the wildlife on this tile's grass (made with the tile, gone with it).
var wildlife: Wildlife
var wild_park := false   # (v12.41) the wildlife test area: every species at fixed spots (?wildtest / HL_WILDTEST)
## v13.276 (owner: "populate the city with people"): a city tile's people (scripts/city_life.gd).
var city_life: CityLife
var city_traffic: CityTraffic   # v13.282: the hover traffic
## v13.283 (owner: "stealing cars"): on foot by a hover car, bus or truck in a city, STEAL takes it: you drive it
## low over the streets (EJECT to get out; it stays where you leave it and you can take it again)
var driving := false
var car: Node3D = null
var cars_stolen := 0     # (tests; the police chase reads it)
var last_crime := ""     # what you last did that the law cares about ("car_theft" ...)
var last_crime_at := Vector3.ZERO

## v13.325 (owner: "cars are solids, people are solids, so you can't just walk through them"): you're pushed out of
## the street traffic (each car its own box, turned the way it drives) and out of the people round you (each a post
## as wide as a person). Only near the street, and never out of the car you're driving.
var solid_hits := 0   # (checks)
func _city_solids() -> void:
	if not is_instance_valid(player): return
	if not ride.is_empty():   # v13.350: in your seat on the bus
		_ride_stick()
		return
	var pp := player.global_position
	var me_r: float = float(Data.CITY_SOLID_PAD["foot" if on_foot and not driving else ("car" if driving else ("mech" if GS.form == "mech" else "ship"))])
	var feet := pp.y - (Data.PILOT_FEET_BELOW if on_foot else me_r)
	var head := pp.y + me_r
	if city_traffic != null and is_instance_valid(city_traffic):
		for q in city_traffic.pool:
			if q["state"] == "off": continue
			var nd: Node3D = q["node"]
			if nd == car or not nd.visible or bool(q.get("ridden", false)): continue
			var np := nd.global_position
			if absf(np.x - pp.x) > 40.0 or absf(np.z - pp.z) > 40.0: continue
			var dims: Vector3 = Data.TRAFFIC_SIZE.get(str(q["kind"]), Vector3(4.6, 3.2, 10.0))
			if feet > np.y + dims.y or head < np.y - 0.5: continue
			var lq: Vector3 = nd.global_transform.affine_inverse() * pp
			var hx := dims.x * 0.5 + me_r
			var hz := dims.z * 0.5 + me_r
			if absf(lq.x) >= hx or absf(lq.z) >= hz: continue
			if hx - absf(lq.x) < hz - absf(lq.z): lq.x = signf(lq.x if lq.x != 0.0 else 1.0) * hx
			else: lq.z = signf(lq.z if lq.z != 0.0 else 1.0) * hz
			var out := nd.global_transform * lq
			player.global_position = Vector3(out.x, pp.y, out.z)
			pp = player.global_position
			var nrm := Vector3(player.global_position.x - np.x, 0.0, player.global_position.z - np.z).normalized()
			if vel.dot(nrm) < 0.0: vel -= nrm * vel.dot(nrm)
			solid_hits += 1
	if city_life != null and is_instance_valid(city_life):
		var pr: float = Data.CITY_PED_RADIUS + me_r
		for q in city_life.pool:
			if q["state"] == "off" or q["state"] == "in": continue
			var nd2: Node3D = q["node"]
			if not nd2.visible: continue
			var np2 := nd2.global_position
			if feet > np2.y + 4.0 or head < np2.y - 0.5: continue
			var d := Vector2(pp.x - np2.x, pp.z - np2.z)
			if d.length() >= pr: continue
			if d.length() < 0.01: d = Vector2(1, 0)
			var o := Vector2(np2.x, np2.z) + d.normalized() * pr
			player.global_position = Vector3(o.x, pp.y, o.y)
			pp = player.global_position
			var n2 := Vector3(d.x, 0.0, d.y).normalized()
			if vel.dot(n2) < 0.0: vel -= n2 * vel.dot(n2)
			solid_hits += 1

## v13.332 (owner: "those roads need to be solid, with protective walls so cars don't fall off"): the interchange
## ramps' decks hold you up (you land, walk and drive on them; from underneath you bump your head), and their walls
## keep you on: crossing a wall's line low enough, you're put back on the side you came from.
var _ramp_segs: Array = []      # [a (deck top), b, half width, walls] for this tile
var _ramp_key := ""
var ramp_hits := 0              # (checks)
var _ramp_last := Vector3.INF
func _ramp_solids() -> void:
	if not surface_mode or boarding or not is_instance_valid(player): return
	var key := "%s|%d" % [planet_id, tile]
	if key != _ramp_key:
		_ramp_key = key
		_ramp_segs = []
		for prt in CityTowers.interchange_parts(planet_id, tile) + CityTowers.walk_parts(planet_id, tile) + Highways.parts(planet_id, tile):   # (v13.337: and the footbridges; v13.345: the highways)
			if str(prt.get("k", "")) != "ribbon" or not bool(prt.get("rail", false)): continue
			var pts: PackedVector3Array = prt["pts"]
			for i in pts.size() - 1: _ramp_segs.append([pts[i], pts[i + 1], float(prt["w"]) * 0.5, true])
	if _ramp_segs.is_empty(): return
	var pp := player.global_position
	var me_r: float = float(Data.CITY_SOLID_PAD["foot" if on_foot and not driving else ("car" if driving else ("mech" if GS.form == "mech" else "ship"))])
	var below: float = Data.PILOT_FEET_BELOW if on_foot else me_r
	var last := _ramp_last if _ramp_last != Vector3.INF else pp
	for sg in _ramp_segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		if absf(pp.x - a.x) > 60.0 or absf(pp.z - a.z) > 60.0: continue
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var L := ab.length()
		if L < 0.01: continue
		var dir := ab / L
		var rel := Vector2(pp.x - a.x, pp.z - a.z)
		var s2 := rel.dot(dir)
		if s2 < -0.5 or s2 > L + 0.5: continue
		var lat := rel.x * dir.y - rel.y * dir.x
		var hw: float = sg[2]
		var top := lerpf(a.y, b.y, clampf(s2 / L, 0.0, 1.0))
		var feet := pp.y - below
		var head := pp.y + me_r
		if absf(lat) <= hw:   # over the deck: stand on it (or, coming up from under it, stay under)
			if feet < top and head > top - 1.6:
				var was_above := last.y - below >= top - 1.0
				if was_above:
					player.global_position.y = top + below
					if vel.y < 0.0: vel.y = 0.0
					grounded = true
				else:
					player.global_position.y = top - 1.6 - me_r
					if vel.y > 0.0: vel.y = 0.0
				pp = player.global_position
				ramp_hits += 1
		if bool(sg[3]) and absf(lat) > hw - me_r - Data.RAMP_WALL_T and absf(lat) < hw + me_r + Data.RAMP_WALL_T and feet < top + Data.RAMP_WALL_H and head > top - 1.6:
			var rl := Vector2(last.x - a.x, last.z - a.z)
			var lat0 := rl.x * dir.y - rl.y * dir.x
			var inside := absf(lat0) < hw
			var want := (hw - me_r - Data.RAMP_WALL_T) if inside else (hw + me_r + Data.RAMP_WALL_T)
			var sgn := signf(lat if lat != 0.0 else 1.0)
			var nlat := sgn * want
			var perp := Vector2(dir.y, -dir.x)
			var q := Vector2(a.x, a.z) + dir * s2 + perp * nlat
			player.global_position = Vector3(q.x, pp.y, q.y)
			var n3 := Vector3(perp.x, 0.0, perp.y) * (-sgn if inside else sgn)
			if vel.dot(n3) < 0.0: vel -= n3 * vel.dot(n3)
			pp = player.global_position
			ramp_hits += 1
	_ramp_last = player.global_position

## v13.350 (owner: "I want to ride the bus: it rides and you can get out; the vehicles go round the whole city"): walk
## up to a bus and RIDE: you sit in it while it drives its loop round the city (it keeps its own route, stops at the
## lights), the camera with you; GET OFF puts you on the street beside it. No crime: it's a bus.
var ride := {}   # the bus you are riding (its traffic entry), {} = none
var rides := 0   # (checks)
func bus_candidate() -> Dictionary:
	var q := car_candidate()
	return q if not q.is_empty() and str(q.get("kind", "")) == "bus" and not bool(q.get("parked", false)) else {}

func ride_bus() -> bool:
	var q := bus_candidate()
	if q.is_empty(): return false
	ride = q
	q["ridden"] = true
	rides += 1
	if is_instance_valid(model): model.visible = false
	vel = Vector3.ZERO
	_ride_stick()
	_update_camera(1.0, true)
	Sfx.play("button", -2.0, 0.8)
	message.emit("You're on the bus. It goes round the whole city. GET OFF wherever you like.")
	return true

func riding() -> bool:
	return not ride.is_empty() and str(ride.get("state", "")) != "off" and is_instance_valid(ride.get("node"))

## Keeps you in your seat (each physics step, after everything else moved you).
func _ride_stick() -> void:
	if ride.is_empty(): return
	if not riding():   # the bus went away (out of range): you're on the street
		get_off_bus()
		return
	var nd: Node3D = ride["node"]
	player.global_position = nd.global_position + nd.global_basis * Data.BUS_SEAT
	vel = Vector3.ZERO

func get_off_bus() -> String:
	if ride.is_empty(): return ""
	var nd = ride.get("node")
	ride.erase("ridden")
	ride = {}
	if is_instance_valid(model): model.visible = true
	if nd != null and is_instance_valid(nd):
		var side: Vector3 = (nd as Node3D).global_basis.x.normalized()
		var dims: Vector3 = Data.TRAFFIC_SIZE["bus"]
		var g := CityPlan.ground(planet_id, tile) if CityPlan.is_city_tile(planet_id, tile) else (nd as Node3D).global_position.y
		var at: Vector3 = (nd as Node3D).global_position + side * (dims.x * 0.5 + Data.CITY_SOLID_PAD["foot"] + 1.5)
		player.global_position = Vector3(at.x, maxf(g, (nd as Node3D).global_position.y - Data.TRAFFIC_HOVER) + Data.PILOT_FEET_BELOW + 0.2, at.z)
	vel = Vector3.ZERO
	_update_camera(1.0, true)
	message.emit("Off the bus.")
	return "off"

## The vehicle you could take right now ({} if none).
func car_candidate() -> Dictionary:
	if not on_foot or driving or city_traffic == null or not is_instance_valid(city_traffic) or not is_instance_valid(player): return {}
	var feet := player.global_position + Vector3(0, -Data.PILOT_FEET_BELOW + Data.PILOT_H * 0.5, 0)
	return city_traffic.nearest(feet, Data.STEAL_REACH)

func steal_car() -> bool:
	var q := car_candidate()
	if q.is_empty(): return false
	var nd: Node3D = city_traffic.take(q)
	_drive(nd)
	cars_stolen += 1
	last_crime = "car_theft"
	last_crime_at = player.global_position
	crime("car_theft", Data.HEAT_CAR_THEFT)   # v13.284
	Sfx.play("button", -2.0, 0.6)
	message.emit("You took the %s. Drive it low through the streets. EJECT to get out." % str(nd.get_meta("kind", "car")))
	return true

## Get in a vehicle and drive it (it hangs on you).
func _drive(nd: Node3D) -> void:
	var at := nd.global_transform
	if nd.get_parent() != null: nd.get_parent().remove_child(nd)
	nd.visible = true
	player.global_position = at.origin + Vector3(0, Data.PILOT_FEET_BELOW - Data.TRAFFIC_HOVER, 0)
	_face(-at.basis.z)
	player.add_child(nd)
	nd.position = Vector3(0, -Data.PILOT_FEET_BELOW + Data.TRAFFIC_HOVER, 0)
	nd.rotation = Vector3.ZERO
	car = nd
	driving = true
	ground_mode = true
	sprint = false
	speed_k = 0.0
	vel = Vector3.ZERO
	if is_instance_valid(model): model.visible = false

# ---------------------------------------------------------------- v13.284: the police chase
## Owner: "a police chase with a heat bar in the faction's colour (not GTA stars). It follows you into space and onto
## planets. Endless reinforcements in the faction's and its allies' space. In enemy space only the ships already
## chasing you can follow. Neutral systems and nebulae let you escape."
var police_spawned := 0   # (tests)
var _heat_key := ""
var _heat_wave_t := 0.0
var _heat_cool_t := 0.0

## Whose law runs here (the system's owner; "" = nobody's).
func police_here() -> String:
	return Factions.owner_of(sys.get("station", {}), sys) if not sys.is_empty() else ""

## How this place stands to the faction after you: "home" (theirs or an ally's: backup keeps coming), "enemy" (their
## enemies' space: only the ships already on you), "neutral" (nobody's, someone else's, or inside a nebula: you get away).
func heat_zone() -> String:
	var f := GS.heat_fac
	var o := police_here()
	if in_nebula > 0.5: return "neutral"
	if o == f or (Data.FACTION_ALLIES.get(f, []) as Array).has(o): return "home"
	if o == "" or not Factions.has(o): return "neutral"
	if Factions.rival(f) == o or not Factions.normal(o) or (Data.FACTION_ALLIES.get(Factions.rival(f), []) as Array).has(o): return "enemy"
	return "neutral"

## Something the law here cares about: the heat goes up (with the police of this place).
func crime(kind: String, amount: float) -> void:
	var f := police_here()
	if f == "" or not Factions.has(f): return
	if GS.heat <= 0.0 or GS.heat_fac == "": GS.heat_fac = f
	elif GS.heat_fac != f: return   # (already wanted by someone else: they keep you)
	var was := int(ceil(GS.heat))
	GS.heat = minf(Data.HEAT_MAX, GS.heat + amount)
	_heat_cool_t = 0.0
	last_crime = kind
	if is_instance_valid(player): last_crime_at = player.global_position
	if int(ceil(GS.heat)) > was: message.emit("WANTED by the %s: heat %d." % [Factions.def(f).get("display_name", f), int(ceil(GS.heat))])
	_heat_wave_t = minf(_heat_wave_t, 1.0)

func police_ships() -> Array:
	return enemies.filter(func(e): return bool(e.get("police", false)) and is_instance_valid(e.get("node")))

func _spawn_police(count: int) -> Array:
	if count <= 0 or GS.heat_fac == "" or not is_instance_valid(player): return []
	var fwd := -player.global_basis.z
	var at := player.global_position - fwd * 650.0 + Vector3(0, 90, 0)
	if surface_mode: at.y = maxf(at.y, _ground(at.x, at.z) + 120.0)
	var g := spawn_mission_group(at, GS.heat_fac, count, 2, "", -9)
	for e in g:
		e["police"] = true
		e["aggro"] = true
		e["provoked"] = true
		(e["node"] as Node3D).name = "%s Police %d" % [Factions.def(GS.heat_fac).get("display_name", GS.heat_fac), police_spawned + 1]
		police_spawned += 1
	return g

func _update_heat(dt: float) -> void:
	if GS.heat <= 0.0:
		GS.heat = 0.0
		GS.heat_follow = 0
		return
	var cops := police_ships()
	var key := "%s|%s|%s|%d" % [sys_id, str(surface_mode), planet_id, tile]
	if key != _heat_key:   # a new place: the ships that were on your tail come through after you (not into neutral space)
		_heat_key = key
		if heat_zone() != "neutral": _spawn_police(mini(Data.HEAT_FOLLOW_MAX, GS.heat_follow) - cops.size())
		cops = police_ships()
		_heat_wave_t = Data.HEAT_WAVE_EVERY
	var zone := heat_zone()
	if zone == "neutral":   # you got away: the bar drains and they break off
		GS.heat = maxf(0.0, GS.heat - dt * Data.HEAT_ESCAPE_RATE)
		for e in cops:
			e["aggro"] = false
			e["provoked"] = false
		if GS.heat <= 0.0:
			message.emit("You lost them.")
			GS.heat_follow = 0
			GS.heat_fac = ""
		return
	var seen := false
	for e in cops:
		if (e["node"] as Node3D).global_position.distance_to(player.global_position) < Data.HEAT_SIGHT: seen = true
	if seen: _heat_cool_t = 0.0
	else:
		_heat_cool_t += dt
		if _heat_cool_t >= Data.HEAT_COOL:
			_heat_cool_t = 0.0
			GS.heat = maxf(0.0, ceil(GS.heat) - 1.0)
			if GS.heat <= 0.0:
				message.emit("The %s gave up looking for you." % Factions.def(GS.heat_fac).get("display_name", GS.heat_fac))
				GS.heat_fac = ""
				GS.heat_follow = 0
				return
	if zone == "home":   # their space (or an ally's): backup keeps coming
		_heat_wave_t -= dt
		var want := int(ceil(GS.heat)) * Data.HEAT_COPS_PER_LEVEL
		if _heat_wave_t <= 0.0 and cops.size() < want:
			_heat_wave_t = Data.HEAT_WAVE_EVERY
			_spawn_police(mini(Data.HEAT_WAVE_MAX, want - cops.size()))
			cops = police_ships()
	GS.heat_follow = cops.size()

# ---------------------------------------------------------------- v13.287: gangs and phone jobs
var city_gangs: CityGangs
var _gang_wing_t := 0.0
var gang_wings := 0    # (tests)

func gang_rep(g: String) -> float: return float(GS.gang_rep.get(g, Data.GANG_START_REP))
func _gang_adjust(g: String, d: float) -> void: GS.gang_rep[g] = clampf(gang_rep(g) + d, -100.0, 100.0)

## In a city (on foot or in a car, low over the streets): the phone works.
func phone_ok() -> bool:
	return surface_mode and (on_foot or driving) and CityPlan.is_city_tile(planet_id, tile) and is_instance_valid(player) and altitude < Data.TRAFFIC_ALT

func _gang_named(n: String) -> Dictionary:
	for g in CityGangs.gangs(planet_id, tile):
		if g["name"] == n: return g
	return {}

## PHONE: a job from one of the city's gangs (or, with one on, where it stands).
func phone() -> String:
	if not phone_ok(): return ""
	if not GS.phone_job.is_empty():
		message.emit("PHONE: %s" % str(GS.phone_job.get("text", "")))
		return "busy"
	var gs := CityGangs.gangs(planet_id, tile)
	if gs.is_empty(): return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%d|job" % [planet_id, tile, GS.gang_jobs_done])
	var giver: Dictionary = gs[rng.randi() % gs.size()]
	if gang_rep(giver["name"]) < Data.GANG_HOSTILE: giver = gs[(gs.find(giver) + 1) % gs.size()]
	var other: Dictionary = gs[(gs.find(giver) + 1) % gs.size()]
	var kinds := ["boost", "courier", "hit"] if not (other["turf"] as Array).is_empty() else ["boost", "courier"]
	var kind: String = kinds[rng.randi() % kinds.size()]
	if OS.get_environment("HL_JOB") != "": kind = OS.get_environment("HL_JOB")
	var spot := CityGangs.turf_spot(planet_id, tile, giver, rng.randi() % 12)
	var job := {"kind": kind, "gang": giver["name"], "where": "%s|%d" % [planet_id, tile], "at": spot, "pay": int(Data.GANG_JOB_PAY[kind])}
	match kind:
		"boost":
			var want: String = ["car", "bus", "truck"][rng.randi() % 3]
			job["want"] = want
			job["text"] = "%s: \"Get us a %s. Bring it to our drop.\" ($%d)" % [giver["name"], want, job["pay"]]
		"courier":
			job["t"] = Data.GANG_COURIER_TIME
			job["text"] = "%s: \"Package for our door. You've got %d seconds.\" ($%d)" % [giver["name"], int(Data.GANG_COURIER_TIME), job["pay"]]
		"hit":
			job["at"] = CityGangs.turf_spot(planet_id, tile, other, rng.randi() % 12)
			job["rival"] = other["name"]
			job["text"] = "%s: \"The %s are getting loud. Take out their crew.\" ($%d)" % [giver["name"], other["name"], job["pay"]]
	GS.phone_job = job
	if kind == "hit": _gang_wing(other, Vector3((job["at"] as Vector2).x, 0, (job["at"] as Vector2).y), true)
	_job_marker()
	Sfx.play("button", -2.0, 1.3)
	message.emit("PHONE: " + str(job["text"]))
	return kind

func _job_marker() -> void:
	if city_gangs == null or not is_instance_valid(city_gangs): return
	var job := GS.phone_job
	if job.is_empty():
		city_gangs.clear_target()
		return
	var g := _gang_named(str(job.get("rival", job["gang"])) if str(job["kind"]) == "hit" else str(job["gang"]))
	var col: Color = g.get("color", Color.WHITE)
	var words: String = {"boost": "DROP · %s" % str(job.get("want", "")).to_upper(), "courier": "DELIVER", "hit": "HIT · %s" % str(job.get("rival", "")).to_upper()}.get(str(job["kind"]), "JOB")
	city_gangs.show_target(job["at"], col, words)

## A wing of a gang's enforcer gunships, low over the streets near `near` (hit = a job's target).
func _gang_wing(g: Dictionary, near: Vector3, hit := false) -> Array:
	var gy := CityPlan.ground(planet_id, tile)
	var at := Vector3(near.x, gy + 60.0, near.z)
	if not hit and is_instance_valid(player): at = player.global_position - player.global_basis.z * 300.0 + Vector3(0, 40.0, 0)
	var grp := spawn_mission_group(at, Data.GANG_FACTION, Data.GANG_WING, 1, "", -10)
	for i in grp.size():
		var e: Dictionary = grp[i]
		e["gang"] = g["name"]
		e["faction"] = ""
		e["aggro"] = not hit
		e["provoked"] = true
		e["gang_hit"] = hit
		(e["node"] as Node3D).name = "%s %s %d" % [g["name"], "crew" if hit else "enforcer", i + 1]
	gang_wings += 1
	return grp

func gang_ships(n := "") -> Array:
	return enemies.filter(func(e): return str(e.get("gang", "")) != "" and (n == "" or str(e["gang"]) == n) and is_instance_valid(e.get("node")))

func _update_gangs(dt: float) -> void:
	if not is_instance_valid(player): return
	# hostile turf: their enforcers come
	_gang_wing_t = maxf(0.0, _gang_wing_t - dt)
	if (on_foot or driving) and altitude < Data.TRAFFIC_ALT:
		var g := CityGangs.turf_at(planet_id, tile, Vector2(player.global_position.x, player.global_position.z))
		if not g.is_empty() and gang_rep(g["name"]) < Data.GANG_HOSTILE and _gang_wing_t <= 0.0 and gang_ships(g["name"]).filter(func(e): return not bool(e.get("gang_hit", false))).is_empty():
			_gang_wing_t = Data.GANG_WING_EVERY
			_gang_wing(g, player.global_position)
			message.emit("You're on %s turf. They know your face." % g["name"])
	# the job
	var job := GS.phone_job
	if job.is_empty() or str(job.get("where", "")) != "%s|%d" % [planet_id, tile]: return
	var at: Vector2 = job["at"]
	var me := Vector2(player.global_position.x, player.global_position.z)
	match str(job["kind"]):
		"boost":
			if driving and is_instance_valid(car) and str(car.get_meta("kind", "")) == str(job["want"]) and me.distance_to(at) < Data.GANG_DROP_R + 6.0:
				car.queue_free()
				car = null
				driving = false
				vel = Vector3.ZERO
				if is_instance_valid(model): model.visible = true
				_job_done("They take the %s off your hands." % str(job["want"]))
		"courier":
			job["t"] = float(job["t"]) - dt
			if me.distance_to(at) < Data.GANG_DROP_R:
				_job_done("Package delivered.")
			elif float(job["t"]) <= 0.0:
				_job_failed("Too slow. The package is worthless now.")
		"hit":
			if gang_ships(str(job["rival"])).filter(func(e): return bool(e.get("gang_hit", false))).is_empty():
				_gang_adjust(str(job["rival"]), -Data.GANG_JOB_REP)
				_job_done("The %s crew is down." % str(job["rival"]))

func _job_done(why: String) -> void:
	var job := GS.phone_job
	GS.credits += int(job["pay"])
	_gang_adjust(str(job["gang"]), Data.GANG_JOB_REP)
	GS.gang_jobs_done += 1
	GS.phone_job = {}
	_job_marker()
	Sfx.play("button", 0.0, 1.5)
	message.emit("PHONE: %s %s: +$%d. The %s like you more." % [why, "Job done", int(job["pay"]), str(job["gang"])])

func _job_failed(why: String) -> void:
	var job := GS.phone_job
	_gang_adjust(str(job["gang"]), -Data.GANG_JOB_REP * 0.5)
	GS.phone_job = {}
	_job_marker()
	message.emit("PHONE: %s The %s aren't happy." % [why, str(job["gang"])])

# ---------------------------------------------------------------- v13.285: the safehouse and its garage
var safehouse: CitySafehouse

func _feet() -> Vector3: return player.global_position - Vector3(0, Data.PILOT_FEET_BELOW, 0)

func at_safehouse() -> bool:
	return on_foot and not driving and safehouse != null and is_instance_valid(safehouse) and safehouse.near_door(_feet())

func at_garage() -> bool:
	return on_foot and safehouse != null and is_instance_valid(safehouse) and safehouse.near_garage(_feet())

## REST at the safehouse: if no police can see you go in, the heat is gone, you're patched up, the game is saved.
func rest() -> String:
	if not at_safehouse(): return ""
	for e in police_ships():
		if (e["node"] as Node3D).global_position.distance_to(player.global_position) < Data.HEAT_SIGHT:
			message.emit("They saw you go in. Lose them first.")
			return "seen"
	for e in police_ships():
		enemies.erase(e)
		(e["node"] as Node3D).queue_free()
	GS.heat = 0.0
	GS.heat_fac = ""
	GS.heat_follow = 0
	GS.hull = GS.max_hull()
	GS.rests += 1
	GS.save_game()
	message.emit("Safehouse: you lie low. The heat's off, you're patched up, and the game is saved.")
	return "rested"

## Drive the car you're in into the garage (kept for later).
func store_car() -> String:
	if not driving or not is_instance_valid(car) or not at_garage(): return ""
	if GS.garage.size() >= Data.GARAGE_MAX:
		message.emit("The garage is full (%d)." % Data.GARAGE_MAX)
		return "full"
	GS.garage.append("%s:%s" % [str(car.get_meta("kind", "car")), str(car.get_meta("model", ""))])   # v13.292: the same drawn car comes back out
	car.queue_free()
	car = null
	driving = false
	vel = Vector3.ZERO
	if is_instance_valid(model): model.visible = true
	var ex: Array = safehouse.exit_point()
	player.global_position = Vector3((ex[0] as Vector2).x, player.global_position.y, (ex[0] as Vector2).y) + Vector3((ex[1] as Vector2).y, 0, -(ex[1] as Vector2).x) * 10.0
	_update_camera(1.0, true)
	message.emit("Stored in the garage (%d of %d)." % [GS.garage.size(), Data.GARAGE_MAX])
	return "stored"

## Take a car out of the garage and drive it (it's yours: no crime).
func take_car() -> String:
	if driving or GS.garage.is_empty() or not at_garage() or city_traffic == null or not is_instance_valid(city_traffic): return ""
	var entry := str(GS.garage.pop_front()).split(":")
	var kind := entry[0]
	var nd := city_traffic.make_vehicle(kind, entry[1] if entry.size() > 1 else "")
	var ex: Array = safehouse.exit_point()
	var at2: Vector2 = ex[0]
	var dir: Vector2 = ex[1]
	add_child(nd)
	nd.global_position = Vector3(at2.x, CityPlan.ground(planet_id, tile) + Data.TRAFFIC_HOVER, at2.y)
	nd.global_rotation = Vector3(0, atan2(-dir.x, -dir.y), 0)
	_drive(nd)
	message.emit("Out of the garage in your %s." % kind)
	return "out"

func exit_car() -> String:
	if not driving or not is_instance_valid(car): return ""
	var at := car.global_transform
	if is_instance_valid(city_traffic): city_traffic.leave(car)
	else: car.queue_free()
	car.global_transform = at
	car = null
	driving = false
	vel = Vector3.ZERO
	if is_instance_valid(model): model.visible = true
	player.global_position += player.global_basis.x * (Data.TRAFFIC_SIZE["bus"] as Vector3).x
	_update_camera(1.0, true)
	message.emit("Out of the car.")
	return "out"
func _update_city_life(dt: float) -> void:
	if not Data.CITIES or not is_instance_valid(tile_root) or not CityPlan.is_city_tile(planet_id, tile) or not BlockField.regions_on():
		return
	if city_life == null or not is_instance_valid(city_life) or city_life.get_parent() != tile_root:
		city_life = CityLife.new()
		city_life.setup(self, planet_id, tile)
		tile_root.add_child(city_life)
	city_life.tick(dt)
	if city_traffic == null or not is_instance_valid(city_traffic) or city_traffic.get_parent() != tile_root:   # v13.282
		city_traffic = CityTraffic.new()
		city_traffic.setup(self, planet_id, tile)
		tile_root.add_child(city_traffic)
	city_traffic.tick(dt)
	if city_gangs == null or not is_instance_valid(city_gangs) or city_gangs.get_parent() != tile_root:   # v13.287
		city_gangs = CityGangs.new()
		city_gangs.setup(self, planet_id, tile)
		tile_root.add_child(city_gangs)
		if not GS.phone_job.is_empty() and str(GS.phone_job.get("where", "")) == "%s|%d" % [planet_id, tile]: _job_marker()
	_update_gangs(dt)
	if safehouse == null or not is_instance_valid(safehouse) or safehouse.get_parent() != tile_root:   # v13.285
		safehouse = CitySafehouse.new()
		safehouse.setup(self, planet_id, tile)
		tile_root.add_child(safehouse)

func _update_wildlife(dt: float) -> void:
	if not is_instance_valid(tile_root) or not BlockField.regions_on() or sun_surface: return
	if wildlife == null or not is_instance_valid(wildlife) or wildlife.get_parent() != tile_root:
		wildlife = Wildlife.new()
		wildlife.space = self
		wildlife.test_park = wild_park
		tile_root.add_child(wildlife)
	var kind: String = Surface.PLANETS[planet_id]["tiles"][tile] if Surface.PLANETS.has(planet_id) else ""
	wildlife.tick(dt, player.global_position, kind)

func _surface_update(_dt: float) -> void:
	if boarding:
		_board_update(_dt)
		return
	_place_surface_goal()   # v1.8y
	if not _fac_pending.is_empty() and GS.form == "mech" and transform_t <= 0.0:   # (ENTER pressed as a ship: in once the mech is out)
		var fp := _fac_pending
		_fac_pending = {}
		facility_request.emit(fp)
	if GS.form == "mech": _mech_dig(_dt)   # EXPERIMENT (v1.5v): the mech digs into block walls by pushing
	var p := player.global_position
	_update_regions()
	_update_wildlife(_dt)
	_update_city_life(_dt)   # v13.276
	_update_parked(_dt)   # v13.299: the parked ship / mech: its beam, Evee, CALL
	var bfp := _block_field_at(p.x, p.z)
	var on_blocks := bfp != null
	var floor_y := (bfp.ground_for(p.x, p.y - 6.0, p.z) if on_blocks else _ground(p.x, p.z)) + 6.0   # v1.5y: tunnel floors
	var isl := Surface.island_at(planet_id, tile, p.x, p.z)   # v1.7c: land on the pad island from above; under it, it's a roof
	if not isl.is_empty():
		if p.y - 6.0 > (float(isl[0]) + float(isl[1])) * 0.5: floor_y = maxf(floor_y, float(isl[0]) + 6.0)
		elif p.y > float(isl[1]) - 1.5:
			player.global_position.y = float(isl[1]) - 1.5
			p = player.global_position
			if vel.y > 0.0: vel.y = 0.0
	altitude = p.y - floor_y + 6.0
	if ground_mode and grounded and vel.y <= 0.5 and p.y > floor_y and p.y - floor_y < Data.GROUND_STICK:   # v1.8r: walking downhill it keeps its feet on the ground
		player.global_position.y = floor_y
		p = player.global_position
		vel.y = 0.0
	grounded = ground_mode and p.y <= floor_y + 0.6 and vel.y <= 0.5   # v1.8r
	if p.y < floor_y - Data.MECH_DIG_STEP - 1.0 and on_foot and ground_mode and _foot_free != Vector3.INF and _foot_free.distance_to(p) < 30.0:   # v13.301: a person never pops up onto a roof: that's a wall
		player.global_position = Vector3(_foot_free.x, p.y, _foot_free.z)
		vel = Vector3(0.0, vel.y, 0.0)
		p = player.global_position
		floor_y = (bfp.ground_for(p.x, p.y - 6.0, p.z) if bfp != null else _ground(p.x, p.z)) + 6.0
	if p.y < floor_y:
		var impact := -vel.y
		player.global_position.y = floor_y
		if vel.y < 0.0: vel.y = 0.0
		if not ground_mode: collision_damage("ground", impact)   # Job L (was: > 20 m/s, 0.25 x impact through the shields); v1.8r: GROUND mode lands without a scratch
	for bx: Array in surf_boxes:   # v1.9q: the faction buildings are solid
		if is_instance_valid(bx[0]): _surf_push(bx)
	_tower_push(_dt)   # v13.302: the city's megatowers are solid
	_city_solids()   # v13.325: so are the cars and the people
	_ramp_solids()   # v13.332: and the spiral ramps' decks and walls
	_hull_prev = player.global_position
	for fl in _fields(): (fl as BlockField).fluid_update(_dt, player.global_position)   # v1.6b: water and lava move near you
	_update_light(_dt, bfp, p)   # v1.7m
	if bfp:   # lava burns
		if on_blocks and controls and bfp.fluid_at(p.x, p.y, p.z) == "lava":
			_lava_t += _dt
			if _lava_t >= 0.5:
				_lava_t = 0.0
				_player_hit(Data.LAVA_DPS * 0.5, p)
				message.emit("LAVA! Get out!")
	if on_blocks and controls and bfp.touches_kill(player.global_position - Vector3(0, 6.0, 0)):   # v1.6d: the kill floor
		message.emit("You touched the kill floor.")
		GS.hull = 0.0
		_explode(player.global_position)
		controls = false
		_die()
		return
	if on_blocks:   # v1.5y: the roof of a tunnel or cave holds you down
		var roof := bfp.ceiling_above(p.x, player.global_position.y - 6.0, p.z)
		if player.global_position.y > roof - 1.5:
			player.global_position.y = maxf(floor_y, roof - 1.5)
			if vel.y > 0.0: vel.y = 0.0
	for e in enemies:
		if e.get("walker", false): continue   # v1.8n: mechs on foot keep to the ground themselves
		var n: Node3D = e["node"]
		var ef := _ground(n.global_position.x, n.global_position.z) + 30.0
		if n.global_position.y < ef: n.global_position.y = ef
	# build the sector(s) ahead a few rows per frame, so crossing the border needs no loading pause
	var ahead: Array = []
	if p.x > Surface.EDGE - 1600.0: ahead.append(Vector2i(1, 0))
	if p.x < -Surface.EDGE + 1600.0: ahead.append(Vector2i(-1, 0))
	if p.z > Surface.EDGE - 1600.0: ahead.append(Vector2i(0, 1))
	if p.z < -Surface.EDGE + 1600.0: ahead.append(Vector2i(0, -1))
	if ahead.size() == 2: ahead.append(ahead[0] + ahead[1])
	for d in ahead:
		var nt := Surface.neighbour(planet_id, tile, d)
		if not _prepared.get(nt, false):
			_prepared[nt] = Surface.prepare(planet_id, nt, 6)
			break   # one sector's rows per frame
	# the wrap-corner cloud bank: haze when you fly into it
	corner_haze = 0.0
	for c in _corners:
		corner_haze = maxf(corner_haze, clampf((1100.0 - Vector2(p.x, p.z).distance_to(c)) / 600.0, 0.0, 1.0))
	if surf_busy or not controls: return
	if p.x > Surface.EDGE: tile_edge.emit(Vector2i(1, 0))
	elif p.x < -Surface.EDGE: tile_edge.emit(Vector2i(-1, 0))
	elif p.z > Surface.EDGE: tile_edge.emit(Vector2i(0, 1))
	elif p.z < -Surface.EDGE: tile_edge.emit(Vector2i(0, -1))
	elif p.y > Surface.CEILING: leave_atmosphere.emit()

## Cross into the neighbouring tile and move the player to the opposite edge, keeping heading and speed. The ground
## is continuous across borders, so with the next sector already built this is seamless: nearby ships, shots and
## loot come along, and the camera moves with the player instead of jumping.
func shift_tile(dir: Vector2i) -> void:
	var t := Surface.neighbour(planet_id, tile, dir)
	var off := Vector3(dir.x, 0, dir.y) * Surface.TILE
	load_tile(t, off)
	player.global_position -= off
	cam.global_position -= off

func pulse_lights(t: float) -> void:
	pass

# ---------------------------------------------------------------- v1.9n SILVER: the enemy faction's fleet invasion
## Owner: "it should feel like an actual war, where players need allies and coordinated attacks to win." Solo for now
## with AI allies (no game server yet); built so other players' ships could later join as more allies.
var allies: Array = []        # {node, model, hp, max, vel, cd, kind ("fighter"/"frigate"), hit_r, foe (enemy dict), strafe}
var _inv_wave_t := 0.0
var inv_here := false         # the fleet was brought in in THIS system visit
var inv_log: Array = []       # (tests) what the invasion did: "spawn", "wave", "station_down", "won"

## The enemy pieces of the invasion still flying, by role ("battleship", "warship", "destroyer", "command", "fighter").
func invasion_units(role := "") -> Array:
	return enemies.filter(func(o): return o.get("invasion", false) and is_instance_valid(o["node"]) and (role == "" or str(o.get("inv_role", "")) == role))

## Bring the fleet in at `at`: the big ships spread round the point, the station behind them, the first fighters, and
## your allies beside you. `left` = how many battleships are still to kill (a fleet you flew away from comes back as it was).
func spawn_invasion(at: Vector3, faction: String, left: int, station_up: bool) -> void:
	var cfg: Dictionary = Data.ARMADA if str(GS.mission.get("kind", "")) == "mothership" else Data.INVASION
	var spread: float = cfg["spread"]
	var roles: Array = []
	for i in left: roles.append(["battleship", "inv_battleship"])
	for i in int(cfg["warships"]): roles.append(["warship", "inv_warship"])
	for i in int(cfg["destroyers"]): roles.append(["destroyer", "inv_destroyer"])
	var k := 0
	for r in roles:
		var ang := TAU * float(k) / float(roles.size())
		var p: Vector3 = at + Vector3(cos(ang) * spread * (0.5 if r[0] == "battleship" else 0.9), _rng.randf_range(-80, 80), sin(ang) * spread * (0.5 if r[0] == "battleship" else 0.9))
		_spawn_capital(r[1], r[0], p, at, faction)
		k += 1
	if str(GS.mission.get("kind", "")) == "mothership":   # v12.58 / v12.89 (owner): battleships carry 75 Level 2 fighters each
		for c in carriers:
			var r9: String = str((c["ent"] as Dictionary).get("inv_role", ""))
			if r9 == "battleship":
				c["left"] = int(Data.ARMADA["bs_hangar"])
				c["mix"] = Data.ARMADA["bs_mix"]
			elif r9 == "warship": c["left"] = int(Data.ARMADA["ws_hangar"])
	if station_up:
		var cmd := _spawn_capital("inv_command", "command", at + (at - player.global_position).normalized() * spread * 1.3, at, faction)
		if str(GS.mission.get("kind", "")) == "mothership" and not cmd.is_empty():   # v12.58: the MOTHERSHIP (a station stands in), shielded till the battleships are down
			cmd["mothership"] = true
			cmd["locked"] = true
			(cmd["node"] as Node3D).name = "%s Mothership" % faction
			var st3: String = "HL_Station_%s_Military_retopo" % faction
			if Packs.is_ready(st3):
				var hold3 := station3d(st3, Data.MOTHERSHIP_SCALE)
				if hold3 != null:
					for c3 in (cmd["model"] as Node3D).get_children(): if c3 is Node3D: (c3 as Node3D).visible = false
					(cmd["model"] as Node3D).add_child(hold3)
			else: Packs.request(st3)
			var flm: Dictionary = Data.FACTION_FLEET.get(faction, {})   # v12.89 (owner): the mothership launches 200 Level 3 fighters
			var fk3 := str(flm.get("starfighter", ""))
			if fk3 != "":
				carriers.append({"ent": cmd, "left": int(Data.ARMADA["ms_hangar"]), "out": int(Data.ARMADA["ms_out"]), "kids": [], "cd": 1.0, "woke": false, "fighter": fk3,
					"lineup": [fk3, str(flm.get("fighter_l2", fk3)), str(flm.get("fighter_l3", fk3))], "mix": Data.ARMADA["ms_mix"]})
	_inv_fighters(at, faction, int(cfg["fighters"]))
	_spawn_allies(faction)
	_inv_wave_t = float(cfg["wave_every"])
	inv_here = true
	inv_log.append("spawn")

## v12.56 (owner: "intercept their transportation going to their facility"): the enemy transport (a frigate hull,
## flown by the job toward the facility)
func spawn_transport(at: Vector3, to: Vector3, faction: String) -> Dictionary:
	var e := _spawn_capital("inv_destroyer", "destroyer", at, to, faction)
	if e.is_empty(): return e
	e["transport"] = true
	e["mission"] = 0
	e["boardable"] = false
	e["invasion"] = false
	(e["node"] as Node3D).name = "%s Transport" % faction
	face(e["node"], to - at)
	return e

## v12.56 (owner: "a planetary invasion: battleships coming into the planet already that you've got to destroy in the
## atmosphere"): one of their battleships low over a sector, counted as part of the job's wave
func spawn_planet_capital(at: Vector3, faction: String, stage: int) -> Dictionary:
	var e := _spawn_capital("inv_battleship", "battleship", at, at, faction)
	if e.is_empty(): return e
	e["mission"] = stage
	e["planet_invader"] = true   # v12.58: board it to destroy it (its shield down, dock)
	for c in carriers:   # v13.384 (owner: "too many red targets ... lag"): over a world it sends out only a few fighters at a time
		if c["ent"] == e: c["out"] = mini(int(c["out"]), Data.PLANET_CARRIER_OUT)
	return e

func _spawn_capital(kind: String, role: String, p: Vector3, home: Vector3, faction: String) -> Dictionary:
	var d: Dictionary = Data.ENEMIES[kind]
	var model := str(d["model"])
	var sc := float(d.get("scale", 1.0))
	# v11.32: a faction with its own fleet brings it (battleship / cruiser / frigate) instead of the stand-in models
	var fl: Dictionary = Data.FACTION_FLEET.get(faction, {})
	var own := str(fl.get({"battleship": "battleship", "flagship": "battleship", "warship": "cruiser", "destroyer": "frigate"}.get(role, ""), ""))
	if own == "" and role == "destroyer": own = str(fl.get("cruiser", ""))
	if own != "" and ShipFactory.has_real_model(own):
		kind = own   # v11.33: the fleet ship's own record (its true size, hit box, hangar and nuke rule)
		d = Data.ENEMIES[kind]
		model = own
		sc = 1.0
	var e := spawn_unit(kind, p, home, model, sc)
	_make_carrier(e)
	e["invasion"] = true
	e["inv_role"] = role
	e["provoked"] = true
	e["aggro"] = true
	e["l"] = 0.0   # (no wing sections: a hit goes to the hull)
	e["r"] = 0.0
	e["node"].name = ("%s %d" % [d["name"], _enemy_serial]) if faction != "" and str(d["name"]).begins_with(faction) else "%s %s %d" % [faction if faction != "" else "Enemy", d["name"], _enemy_serial]   # (v11.70: no "Unity Unity Battleship")
	face(e["node"], home - p + Vector3(0.01, 0, 0))
	if faction != "": e["faction"] = faction
	_light_model(e["model"], Data.INVASION_DRAW["capital"], Data.INVASION_DRAW["capital_lod_bias"])
	if role in ["battleship", "flagship"]: _boardable(e)   # v11.66 (owner: "can't board the battleship on the mission"): mission / invasion battleships too
	return e

## v1.9n (phones): a war has many ships. No shadows from them, and small ships are not drawn far away (a dot you
## could not see anyway); the big ones carry further.
func _light_model(m: Node, draw_to: float, bias := -1.0) -> void:
	for c in m.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = draw_to
		g.lod_bias = Data.INVASION_DRAW["lod_bias"] if bias < 0.0 else bias

func _inv_fighters(at: Vector3, faction: String, count: int) -> void:
	if count <= 0: return
	for e in spawn_mission_group(at, faction, count, Data.PATROL_MAX_SLOT, "", -9):
		e["invasion"] = true
		e["inv_role"] = "fighter"
		e["aggro"] = true
		_light_model(e["model"], Data.INVASION_DRAW["fighter"])

## Your side: the giver's faction's fighters and a frigate, flying with you.
func _spawn_allies(enemy_faction: String) -> void:
	for a in allies:
		if is_instance_valid(a["node"]): a["node"].queue_free()
	allies = []
	var own: String = str(Data.SYSTEMS[str(GS.mission.get("giver_sys", sys_id))].get("faction", sys.get("faction", "")))
	var armada: bool = str(GS.mission.get("kind", "")) == "mothership"
	if armada:   # v12.62 (owner: "the alliance has a battleship and fighters helping against the threat"): the planet's own side
		var gid := str(GS.mission.get("giver", ""))
		for l in Surface.PLANETS.get(str(GS.mission.get("planet", "")), {}).get("locations", []):
			if str(l.get("id", "")) == gid and Factions.has(str(l.get("faction", ""))): own = str(l["faction"])
	var cfg2: Dictionary = Data.ARMADA if armada else Data.INVASION
	var pool: Array = Factions.DEFS.get(own, {}).get("fighter_pool", [])
	var fk: String = str(Data.ENEMIES.get(str(pool[0]) if not pool.is_empty() else "", {}).get("model", "enemy"))
	if armada: ally_hangar = maxi(0, int(Data.ARMADA["ally_hangar"]) - int(cfg2["ally_fighters"]))   # v12.89: the first ones came out of its 50
	for i in int(cfg2["ally_fighters"]):
		_spawn_ally("fighter", fk, player.global_position + player.global_basis.x * (40.0 + 25.0 * i) * (1.0 if i % 2 == 0 else -1.0) + player.global_basis.z * 30.0 - player.global_basis.z * (300.0 * (i / 4) if armada else 0.0), own)
	for i in int(cfg2["ally_frigates"]):
		_spawn_ally("frigate", "carrier", player.global_position + player.global_basis.z * 260.0 + Vector3(0, 60, 0), own)
	if armada:
		var bk := str(Data.FACTION_FLEET.get(own, {}).get("battleship", ""))
		for i in int(Data.ARMADA["ally_battleships"]):
			_spawn_ally("frigate", bk if bk != "" and ShipFactory.has_real_model(bk) else "carrier", player.global_position - player.global_basis.z * 700.0 + player.global_basis.x * 500.0 + Vector3(0, 80, 0), own)
			var ab: Dictionary = allies[-1]
			ab["hp"] = float(Data.ALLY_FRIGATE["hull"]) * Data.ALLY_BATTLESHIP_K
			ab["max"] = ab["hp"]
			ab["battleship"] = true
			(ab["node"] as Node3D).name = "%s Battleship" % own

func _spawn_ally(kind: String, model_key: String, p: Vector3, faction: String) -> void:
	var cfg: Dictionary = Data.ALLY_FIGHTER if kind == "fighter" else Data.ALLY_FRIGATE
	var node := Node3D.new()
	node.name = "%s %s %d" % [faction if faction != "" else "Allied", "fighter" if kind == "fighter" else "frigate", allies.size() + 1]
	var mdl := ShipFactory.build(model_key if ShipFactory.has_real_model(model_key) else "enemy")
	node.add_child(mdl)
	_light_model(mdl, Data.INVASION_DRAW["fighter" if kind == "fighter" else "capital"])
	node.set_meta("kind", "ally")
	node.set_meta("radius", float(cfg["hit_r"]))
	add_child(node)
	node.global_position = p
	face(node, -player.global_basis.z)
	allies.append({"node": node, "model": mdl, "hp": float(cfg["hull"]), "max": float(cfg["hull"]), "vel": Vector3.ZERO, "cd": _rng.randf_range(0.3, 1.5),
		"kind": kind, "hit_r": float(cfg["hit_r"]), "foe": {}, "strafe": _rng.randf_range(-1, 1), "re_t": 0.0})

## v13.526 (owner: "hire a team to go with you"): the escort you hired in the lounge forms up on your wing once you're
## out flying (not aboard, not on the ground), and fights whatever comes at you. It stays until you dock or go down.
var escort_spawned := false
var _escort_backup := false
func _escort_tick() -> void:
	if escort_spawned or GS.escort.is_empty() or boarding or surface_mode or not controls or not is_instance_valid(player): return
	escort_spawned = true
	var kind := str(GS.escort["kind"])
	var f := str(GS.escort.get("faction", ""))
	for i in int(Data.ESCORTS[kind]["n"]):
		var side := 1.0 if i % 2 == 0 else -1.0
		_spawn_escort_ship(kind, f, player.global_position + player.global_basis.x * side * (60.0 + 30.0 * (i / 2)) + player.global_basis.z * (40.0 + 25.0 * i))
	message.emit("%s forms up on your wing." % GS.escort_name())

func _spawn_escort_ship(kind: String, f: String, at: Vector3) -> void:
	var own := f
	if kind == "police" and own == "": own = str(sys.get("faction", ""))
	var pool: Array = Factions.DEFS.get(own, {}).get("fighter_pool", [])
	var fk: String = str(Data.ENEMIES.get(str(pool[0]) if not pool.is_empty() else "", {}).get("model", "enemy"))
	_spawn_ally("fighter", fk, at, own)
	var a: Dictionary = allies[-1]
	var E: Dictionary = Data.ESCORTS[kind]
	a["hp"] = float(Data.ALLY_FIGHTER["hull"]) * float(E["hull_k"])
	a["max"] = a["hp"]
	a["dmg_k"] = float(E["dmg_k"])
	a["escort"] = kind
	a["faction"] = own
	(a["node"] as Node3D).name = "%s %d" % [{"police": "Police", "merc": "Merc", "faction": str(Factions.def(own).get("display_name", own)) + " guard"}[kind], allies.size()]

func _damage_ally(a: Dictionary, dmg: float) -> void:
	a["hp"] = float(a["hp"]) - dmg
	if str(a.get("escort", "")) != "" and not _escort_backup and int(Data.ESCORTS[str(a["escort"])].get("backup", 0)) > 0:   # v13.526: shoot at the law, the law comes
		_escort_backup = true
		for i in int(Data.ESCORTS[str(a["escort"])]["backup"]): _spawn_escort_ship(str(a["escort"]), str(a.get("faction", "")), (a["node"] as Node3D).global_position + Vector3(_rng.randf_range(-200, 200), _rng.randf_range(-40, 60), _rng.randf_range(-200, 200)))
		message.emit("POLICE: \"Shots fired on an escort! Backup inbound.\"")
	_spark(a["node"].global_position, Color(1.0, 0.6, 0.25), 3.0, 0.25)
	if float(a["hp"]) <= 0.0:
		_explode(a["node"].global_position)
		message.emit("%s is down." % a["node"].name)
		a["node"].queue_free()
		allies.erase(a)

## An enemy fighter's foe: the nearest ally when one is clearly nearer than you (re-picked about once a second).
func _enemy_foe(e: Dictionary, dt: float) -> Dictionary:
	if e.get("war", false) and not e.get("recall", false):   # v11.41: a fighter in a fleet battle goes for the rival's ships
		var wf := _war_foe(e, dt)
		if not wf.is_empty(): return wf
	if allies.is_empty(): return {}
	e["foe_t"] = float(e.get("foe_t", 0.0)) - dt
	var cur = e.get("foe_ally", {})
	if float(e["foe_t"]) > 0.0 and cur is Dictionary and not cur.is_empty() and allies.has(cur) and is_instance_valid(cur["node"]): return cur
	e["foe_t"] = _rng.randf_range(0.8, 1.4)
	var p: Vector3 = e["node"].global_position
	var best: Dictionary = {}
	var bd: float = p.distance_to(player.global_position) * 0.8
	for a in allies:
		if not is_instance_valid(a["node"]): continue
		var dd: float = p.distance_to(a["node"].global_position)
		if dd < bd:
			bd = dd
			best = a
	e["foe_ally"] = best
	return best

## A capital ship: drifts slowly round the fleet's point and fires its turrets at whoever is in range (you or allies).
func _update_capital(e: Dictionary, dt: float) -> void:
	var n: Node3D = e["node"]
	var d: Dictionary = e["def"]
	if e.has("part_of"):   # v11.45: a battleship part: angry when its ship is (and the other way round)
		var par: Dictionary = e["part_of"]
		if not enemies.has(par): return
		if par.get("provoked", false): e["provoked"] = true
		elif e.get("provoked", false): par["provoked"] = true
	var peaceful := fleet_peaceful(e)   # v11.38: a patrol that leaves you alone
	if e.get("fleet_patrol", false):
		n.set_meta("kind", "patrol" if peaceful else "enemy")
		e["aggro"] = not peaceful
	var foe: Dictionary = e.get("war_foe", {})
	var at_war: bool = not foe.is_empty() and enemies.has(foe) and is_instance_valid(foe["node"]) and clash_watched(e)
	if at_war:   # v11.41: a fleet battle: close on the rival battleship, then hold there trading fire
		var tw: Vector3 = foe["node"].global_position - n.global_position
		if tw.length() > Data.FLEET_CLASH_RANGE:
			var nf2 := (-n.global_basis.z).slerp(tw.normalized(), minf(1.0, dt * float(d["turn"])))
			if nf2.length() > 0.01: face(n, nf2)
			n.global_position += -n.global_basis.z * float(d["speed"]) * Data.FLEET_CLASH_SPEED_K * dt
		e["war_cd"] = float(e.get("war_cd", 0.0)) - dt
		if float(e["war_cd"]) <= 0.0:
			e["war_cd"] = 1.0 / float(d["rate"]) * _rng.randf_range(0.7, 1.3)
			var hr0: float = float(d.get("hit_r", 30.0))
			var f0: Vector3 = n.global_position + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.6), _rng.randf_range(-1, 1)) * hr0 * 0.7
			var to0: Vector3 = foe["node"].global_position + Vector3(_rng.randfn(0, 1), _rng.randfn(0, 0.4), _rng.randfn(0, 1)) * float(foe["def"].get("hit_r", 30.0)) * 0.5
			_spawn_bolt(f0, (to0 - f0).normalized() * 320.0, 0.0, Color(1.0, 0.45, 0.2), "fx", f0.distance_to(to0) / 320.0)
			_npc_hit(foe, float(d["damage"]) * Data.FLEET_CLASH_DMG_K)
	elif float(d["speed"]) > 0.0 and not e.get("engines_out", false):   # (v11.45: its bridge shot off: it stops)
		var lr: float = float(e.get("loop_r", Data.INVASION["spread"] * 0.6))
		e["orbit"] = float(e["orbit"]) + dt * float(d["speed"]) / maxf(lr, 1.0) * (1.0 if e.has("loop_r") else 0.0) + (0.0 if e.has("loop_r") else dt * 0.02)
		var goal: Vector3 = (e["home"] as Vector3) + Vector3(cos(e["orbit"]), 0.0, sin(e["orbit"])) * lr
		var want := (goal - n.global_position)
		if want.length() > 20.0:
			var fwd := -n.global_basis.z
			var nf := fwd.slerp(want.normalized(), minf(1.0, dt * float(d["turn"])))
			if nf.length() > 0.01: face(n, nf)
			n.global_position += -n.global_basis.z * float(d["speed"]) * dt
	e["cd"] = float(e["cd"]) - dt
	if float(e["cd"]) > 0.0 or not controls or peaceful or float(d["damage"]) <= 0.0 or e.get("guns_out", false): return   # (v11.45: no guns / turrets shot off)
	e["cd"] = 1.0 / float(d["rate"]) * _rng.randf_range(0.7, 1.3)
	var rng_m: float = d["range"]
	var cands: Array = [] if cloaked else [[player.global_position, vel]]   # v11.25 (owner): cloaked, the big ships can't see you either
	for a in allies:
		if is_instance_valid(a["node"]): cands.append([a["node"].global_position, a["vel"]])
	var pick: Array = []
	var best := rng_m
	for c in cands:
		var dd: float = n.global_position.distance_to(c[0])
		if dd < best:
			best = dd
			pick = c
	if pick.is_empty(): return
	var hr: float = float(d.get("hit_r", 30.0))
	var from: Vector3 = n.global_position + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.6), _rng.randf_range(-1, 1)) * hr * 0.7
	var lead: Vector3 = (pick[0] as Vector3) + (pick[1] as Vector3) * (best / 320.0) + Vector3(_rng.randfn(0, 6), _rng.randfn(0, 6), _rng.randfn(0, 6))
	_spawn_bolt(from, (lead - from).normalized() * 320.0, float(d["damage"]) * float(e.get("dmg_k", 1.0)), Color(1.0, 0.3, 0.2), "enemy", best / 300.0 + 0.6)
	if best < 600.0: Sfx.play("laser_enemy", -14.0 - best / 80.0, 0.6)

## Allies: each fighter takes the nearest enemy fighter (the frigate the nearest big ship), makes attack runs and
## fires; with nothing in reach they form up on you.
## v12.89 (owner: "your alliance should have only 10 fighters; their battleship has a total of fifty"): the alliance
## battleship keeps up to ARMADA.ally_out fighters out from its hangar of ARMADA.ally_hangar (the first ones count).
var ally_hangar := 0
var _ally_launch_t := 0.0
func _ally_refill(dt: float) -> void:
	if str(GS.mission.get("kind", "")) != "mothership" or ally_hangar <= 0: return
	var bsl: Array = allies.filter(func(a): return a.get("battleship", false) and is_instance_valid(a["node"]))
	if bsl.is_empty(): return
	_ally_launch_t -= dt
	if _ally_launch_t > 0.0: return
	_ally_launch_t = float(Data.ARMADA["ally_launch_every"])
	var out := allies.filter(func(a): return a["kind"] == "fighter" and is_instance_valid(a["node"])).size()
	if out >= int(Data.ARMADA["ally_out"]): return
	var bn: Node3D = bsl[0]["node"]
	var own: String = str(bn.name).trim_suffix(" Battleship")
	var pool: Array = Factions.DEFS.get(own, {}).get("fighter_pool", [])
	var fk: String = str(Data.ENEMIES.get(str(pool[0]) if not pool.is_empty() else "", {}).get("model", "enemy"))
	_spawn_ally("fighter", fk, bn.global_position + Vector3(_rng.randf_range(-60, 60), -40, _rng.randf_range(-60, 60)), own)
	ally_hangar -= 1

func _update_allies(dt: float) -> void:
	_ally_refill(dt)
	for i in range(allies.size() - 1, -1, -1):
		var a: Dictionary = allies[i]
		var n: Node3D = a["node"]
		if not is_instance_valid(n):
			allies.remove_at(i)
			continue
		var cfg: Dictionary = Data.ALLY_FIGHTER if a["kind"] == "fighter" else Data.ALLY_FRIGATE
		a["re_t"] = float(a["re_t"]) - dt
		var foe = a["foe"]
		if float(a["re_t"]) <= 0.0 or not (foe is Dictionary) or foe.is_empty() or not enemies.has(foe) or not is_instance_valid(foe["node"]):
			a["re_t"] = _rng.randf_range(1.0, 2.0)
			a["foe"] = _ally_pick(a)
			foe = a["foe"]
		var goal: Vector3
		var tp := Vector3.INF
		if not foe.is_empty():
			tp = foe["node"].global_position
			var to: Vector3 = tp - n.global_position
			var side: Vector3 = n.global_basis.x * float(a["strafe"]) * 80.0
			var keep: float = float(foe["def"].get("hit_r", 7.5)) + (140.0 if a["kind"] == "fighter" else 600.0)
			goal = tp + side if to.length() > keep else n.global_position - to.normalized() * 220.0 + side
		else:
			goal = player.global_position + player.global_basis.x * (60.0 * float(a["strafe"])) + player.global_basis.z * 50.0
		var want := goal - n.global_position
		if want.length() > 5.0 and float(cfg["speed"]) > 0.0:
			var fwd := -n.global_basis.z
			var nf := fwd.slerp(want.normalized(), minf(1.0, dt * float(cfg.get("turn", 0.3))))
			if nf.length() > 0.01: face(n, nf)
		var sp: float = float(cfg["speed"]) * (1.0 if not foe.is_empty() or want.length() > 120.0 else 0.4)
		a["vel"] = (a["vel"] as Vector3).lerp(-n.global_basis.z * sp, minf(1.0, dt * 1.5))
		n.global_position += a["vel"] * dt
		if tp == Vector3.INF or not controls: continue
		a["cd"] = float(a["cd"]) - dt
		var dist: float = n.global_position.distance_to(tp)
		if float(a["cd"]) > 0.0 or dist > float(cfg["range"]) + float(foe["def"].get("hit_r", 7.5)): continue
		var facing: bool = a["kind"] == "frigate" or (-n.global_basis.z).dot((tp - n.global_position).normalized()) > 0.97
		if not facing: continue
		a["cd"] = 1.0 / float(cfg["rate"]) * _rng.randf_range(0.8, 1.2)
		var from: Vector3 = n.global_position - n.global_basis.z * (5.0 if a["kind"] == "fighter" else 40.0)
		var lead: Vector3 = tp + (foe["vel"] as Vector3) * (dist / 300.0) + Vector3(_rng.randfn(0, 3), _rng.randfn(0, 3), _rng.randfn(0, 3))
		_spawn_bolt(from, (lead - from).normalized() * 300.0, float(cfg["damage"]) * float(a.get("dmg_k", 1.0)), Color(0.35, 0.8, 1.0), "ally", dist / 280.0 + 0.5)

func _ally_pick(a: Dictionary) -> Dictionary:
	var p: Vector3 = a["node"].global_position
	var best: Dictionary = {}
	var bd := 3000.0
	for e in enemies:
		if not is_instance_valid(e["node"]) or not (e.get("aggro", false) or e.get("invasion", false)): continue
		var cap: bool = e["def"].get("capital", false)
		var dd: float = p.distance_to(e["node"].global_position) * (1.0 if (a["kind"] == "frigate") == cap else 3.0)   # fighters take fighters first, the frigate the big ships
		if dd < bd:
			bd = dd
			best = e
	return best

## The invasion, every frame (from Missions.tick): bring it in when you arrive, keep its fighters topped up from the
## command station (slowly once it is down), and win when the last battleship goes.
func invasion_tick(dt: float, m: Dictionary) -> void:
	var at := Missions.point_pos(self, 0)
	if at == Vector3.INF: return
	var cfg: Dictionary = Data.ARMADA if str(m.get("kind", "")) == "mothership" else Data.INVASION
	if int(m.get("spawned", -1)) < 0:
		if player.global_position.distance_to(at) < float(cfg["arrive"]):
			if str(m.get("kind", "")) == "mothership": m["armada_at"] = at   # (it holds there once it's come)
			spawn_invasion(at, str(m["faction"]), mini(int(m.get("left", cfg["battleships"])), int(cfg["battleships"])), not bool(m.get("station_down", false)))   # (v12.89: a job taken before keeps to the new count)
			m["spawned"] = 0
			if str(m.get("kind", "")) == "mothership": message.emit("FINAL: the %s armada. Two battleships guard the MOTHERSHIP: destroy both and its shield drops." % str(m["faction"]))
			else: message.emit("SILVER: the %s fleet is here. Destroy the three battleships; your wing is with you." % (str(m["faction"]) if str(m["faction"]) != "" else "enemy"))
		return
	if not inv_here:
		m["spawned"] = -1   # (the fleet was left behind when you went: it is back, as it was, when you return)
		return
	var bs := invasion_units("battleship").size()
	m["left"] = bs
	if bs == 0 and str(m.get("kind", "")) == "mothership":   # v12.58: the mothership's shield drops: dock with it
		for ms in enemies:
			if ms.get("mothership", false) and ms.get("locked", false):
				ms["locked"] = false   # (the shield's down: board it; from outside it still can't be broken)
				ms["outside_proof"] = true
				ms["sh"] = 0.0
				ms["shield_broken"] = true
				_boardable(ms)
				if not ms.get("boardable", false):   # (no hull box: dock anywhere close)
					ms["boardable"] = true
					ms["bay_node"] = ms["node"]
				message.emit("The battleships are down: the MOTHERSHIP's shield is gone. Fly close and BOARD it: you go in with your ship.")
		_inv_wave_t -= dt   # (its fighters keep coming)
		if _inv_wave_t <= 0.0:
			_inv_wave_t = float(Data.ARMADA["wave_every"])
			var msl: Array = enemies.filter(func(x): return x.get("mothership", false))
			var ms_carrier: bool = not msl.is_empty() and carriers.any(func(c): return c["ent"] == msl[0])   # v12.89: it launches its own (200, Level 3)
			if not msl.is_empty() and not ms_carrier and invasion_units("fighter").size() < int(Data.ARMADA["fighters_max"]): _inv_fighters((msl[0]["node"] as Node3D).global_position, str(m["faction"]), int(Data.ARMADA["wave"]))
		return
	if bs == 0:
		inv_log.append("won")
		for e in invasion_units():   # what is left of the fleet jumps out
			if e["def"].get("capital", false):
				_spark(e["node"].global_position, Color(0.7, 0.85, 1.0), 60.0, 0.5)
				e["node"].queue_free()
				enemies.erase(e)
			else: e["retreat"] = 30.0
		for a in allies:
			if is_instance_valid(a["node"]): a["node"].queue_free()
		allies = []
		Missions._pay(self, "SILVER: the invasion is broken: the last battleship is down. %s pays %d cr." % [Missions.giver_name(m), int(m["pay"])])
		return
	if not bool(m.get("station_down", false)) and invasion_units("command").is_empty():
		m["station_down"] = true
		inv_log.append("station_down")
		message.emit("The Star Command Station is down: their fighters come slower now.")
	_inv_wave_t -= dt
	if _inv_wave_t <= 0.0:
		_inv_wave_t = float(cfg["wave_every"]) * (float(cfg["station_down_slow"]) if bool(m.get("station_down", false)) else 1.0)
		var room: int = int(cfg["fighters"]) - invasion_units("fighter").size()
		var n: int = mini(room, int(cfg["wave"]))
		if _fleet_carrying(): n = 0   # v11.33: the faction's battleship launches its own fighters instead
		if n > 0:
			var st: Array = invasion_units("command")
			var from: Vector3 = (st[0]["node"].global_position if not st.is_empty() else invasion_units("battleship")[0]["node"].global_position)
			_inv_fighters(from, str(m["faction"]), n)
			inv_log.append("wave")


## v11.26 (owner): INVESTIGATE ENEMY DISTURBANCE. In the cloud: the hidden battleship (or station) and its fighters,
## always topped back up to their number until the big one is destroyed; then the rest run and the job pays.
var _dist_t := 0.0
var dist_log: Array = []   # (tests) "spawn", "refill", "won"
func disturbance_tick(dt: float, m: Dictionary) -> void:
	var at := Missions.point_pos(self, 0)
	if at == Vector3.INF: return
	var cfg: Dictionary = Data.DISTURBANCE
	var dc: Dictionary = cfg[str(m.get("target", "ship"))]
	if bool(m.get("boarded", false)): return   # v11.70: you blew it up from inside; the wave outside settles the job
	if int(m.get("spawned", -1)) < 0 or not inv_here:
		if player.global_position.distance_to(at) < float(cfg["arrive"]):
			_spawn_capital(str(dc["capital"]), str(dc["role"]), at, at + Vector3(0, 0, 400), str(m["faction"]))
			if dc.has("escort"): _spawn_capital(str(dc["escort"]), "warship", at + Vector3(420, 60, -300), at, str(m["faction"]))   # v11.31: the cruiser escort
			_inv_fighters(at, str(m["faction"]), int(dc["fighters"]))
			inv_here = true
			m["spawned"] = 0
			_dist_t = float(cfg["refill_every"])
			dist_log.append("spawn")
			message.emit("DISTURBANCE: %s in the cloud! Their fighters keep coming until %s." % (["a hidden battleship", "it is destroyed"] if str(m["target"]) == "ship" else ["a flagship with a cruiser escort", "both are destroyed"]))
		else: m["spawned"] = -1
		return
	if invasion_units(str(dc["role"])).is_empty() and (not dc.has("escort") or invasion_units("warship").is_empty()):
		# v11.30 (owner): with the big one down no more fighters come; clear the ones left, then you are paid
		if not bool(m.get("big_down", false)):
			m["big_down"] = true
			dist_log.append("big_down")
			message.emit("GREAT JOB! The %s is destroyed: no more fighters are coming. Finish the rest for your reward." % ("battleship" if str(m["target"]) == "ship" else "flagship and its cruiser"))
		var left := invasion_units().filter(func(o): return float(o.get("retreat", 0.0)) <= 0.0).size()
		if left > 0: return
		dist_log.append("won")
		Missions._pay(self, "DISTURBANCE: the area is clear. %s pays %d cr." % [Missions.giver_name(m), int(m["pay"])])
		return
	_dist_t -= dt
	if _dist_t <= 0.0:   # their fighters, topped back up (no end to them while the big one stands)
		_dist_t = float(cfg["refill_every"])
		var n: int = mini(int(dc["fighters"]) - invasion_units("fighter").size(), int(cfg["wave"]))
		if _fleet_carrying(): n = 0   # v11.33: the faction's own battleship / cruiser launch from their hangars instead
		if n > 0:
			var src: Array = invasion_units(str(dc["role"])) + invasion_units("warship")
			_inv_fighters(src[0]["node"].global_position, str(m["faction"]), n)
			dist_log.append("refill")

## v1.9o: a prisoner freed by their own people comes after you on launch, with a wing.
func spawn_chaser(id: String) -> Array:
	var p: Dictionary = Data.roster_pilot(id)
	if p.is_empty() or not is_instance_valid(player): return []
	var at: Vector3 = player.global_position + player.global_basis.z * 700.0 + Vector3(0, 80, 0)
	var grp := spawn_mission_group(at, str(p["faction"]), Data.CHASER_WING, int(p.get("slot", 2)), "", -8)
	if grp.is_empty(): return grp
	assign_roster(grp[0], p)
	for e in grp:
		e["aggro"] = true
		e["provoked"] = true
	grp[0]["node"].name = "%s (freed)" % str(p["name"])
	message.emit("%s is free and coming for you, with a wing." % str(p["name"]))
	return grp


# v11.73 (owner: trade lane too close to the planet): is this lane end a planet (main, extra, or its lane marker)?
func _is_planet_end(n: Node3D) -> bool:
	return n == planet or bool(n.get_meta("planet_end", false)) or (str(n.get_meta("kind", "")) == "landmark" and n.get_meta("info", {}).has("radius"))


static func lane_planet_end(radius: float) -> float:
	return radius * Data.ATMO_OUTER + Data.LANE_PLANET_STANDOFF


# ---------------------------------------------------------------- v12.97: the faction fleet rosters (FleetCatalog)
## Owner brief: friendly faction ships appear in their own faction's systems as patrols, a screen near the station,
## docked visitors and lane traffic. Peaceful, not targets. There are no 3D models of these ships yet, so each is a
## PLACEHOLDER: a plain grey prism (pointing nose-first, sized by class) with the ship's own top-down token from the
## roster sheet laid on its deck and a "(PLACEHOLDER)" name tag.
func _spawn_fleet_catalog() -> void:
	for v in fleet_visitors:
		if is_instance_valid(v["node"]): v["node"].queue_free()
	fleet_visitors = []
	if surface_mode or not is_instance_valid(station): return
	var fac := str(sys.get("faction", ""))
	if not fac in FleetCatalog.FACTIONS and FleetCatalog.holder(sys) != "": fac = FleetCatalog.holder(sys)   # v13.381: a hostile faction's own fleet (v13.383: any batch-2 holder)
	if not fac in FleetCatalog.FACTIONS and not fac in FleetCatalog.HOSTILE_FACTIONS: return
	if FleetCatalog.has_model(FleetCatalog.id_of(fac, "Capital")) and not Packs.is_ready(FleetCatalog.pack_of(fac)):   # v13.140: the models come in the fleet pack: re-spawn when it lands (v13.383: the faction's own pack)
		Packs.request(FleetCatalog.pack_of(fac))
		if not Packs.pack_ready.is_connected(_on_fleet_cat_pack): Packs.pack_ready.connect(_on_fleet_cat_pack)
	var c0: Vector3 = station.global_position
	var a0 := float(absi(hash(sys_id + "_fleetcat")) % 628) / 100.0
	var i := 0
	for e in FleetCatalog.of_faction(fac):
		var n := _fleet_standin(e)
		add_child(n)
		var st: Dictionary = e["stats"]
		var v := {"id": e["id"], "node": n, "mode": "orbit", "speed": float(st["speed"]), "ang": a0 + float(i) * 0.7, "cls": str(e["class"])}
		_fleet_route_plan(v, i)
		fleet_visitors.append(v)
		i += 1
	_update_fleet_visitors(0.0)

static func _fleet_standin(e: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "%s (PLACEHOLDER)" % str(e["name"])
	n.set_meta("kind", "fleet_visitor")
	n.set_meta("fleet_id", e["id"])
	var ln := float(Data.SHIP_CLASS_LEN.get(str(e["class"]), float(e["stats"]["len"])))   # v13.169: the universal class length (every faction the same)
	var owner_len: bool = str(e["faction"]) in Data.FLEET9_OWNER_FACTIONS and FleetCatalog.model_ready(str(e["id"]))
	# v13.567 (owner: "the ship was small when I got there and then it grew to size making me stuck inside"): the
	# stand-in is the ship's TRUE length from the first frame, before its model has arrived (it was the smaller class length)
	if str(e["faction"]) in Data.FLEET9_OWNER_FACTIONS and FleetCatalog.has_model(str(e["id"])) and Data.FLEET9_OWNER_LEN.has(str(e["class"])): ln = float(Data.FLEET9_OWNER_LEN[str(e["class"])])
	if owner_len: ln = float(Data.FLEET9_OWNER_LEN[str(e["class"])])   # v13.360: the owner's nose-to-tail length
	n.set_meta("radius", ln * 0.4)
	var tex: Texture2D = load(str(e["token"])) if ResourceLoader.exists(str(e["token"])) else null
	var aspect := 0.6
	if tex: aspect = float(tex.get_width()) / float(tex.get_height())
	var w := ln * aspect
	var thick := ln * 0.1
	n.set_meta("hit_half", Vector3(w * 0.375, maxf(thick * 0.5, 15.0), ln * 0.5))   # v13.10: the hull's box (shots, boarding)
	if FleetCatalog.model_ready(str(e["id"])):   # v13.140 (owner: "swap out the ships for its placeholder"): the Tripo model
		n.name = str(e["name"])
		var m := ShipFactory.build(FleetCatalog.model_key(str(e["id"])))
		m.name = "FleetModel"
		m.scale = Vector3.ONE * (ln / Data.FLEET9_FIT_LEN)
		n.add_child(m)
		if owner_len:   # v13.360: measured nose to tail (Z), not by the wingspan, for the wide ones too
			var zb := ShipFactory._aabb(m, Transform3D.IDENTITY)
			if zb.size.z > 0.0: m.scale *= ln / zb.size.z
		var mb := ShipFactory._aabb(m, Transform3D.IDENTITY)   # v13.143 (owner: "I could go through it"): the hull box is the model's own
		if mb.size != Vector3.ZERO: n.set_meta("hit_half", mb.size * 0.5)
		n.set_meta("placeholder", false)
		var tg := Label3D.new()
		tg.name = "Tag"
		tg.text = str(e["name"])
		tg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tg.fixed_size = true
		tg.pixel_size = 0.0011
		tg.font_size = 26
		tg.outline_size = 8
		tg.modulate = Color(0.75, 0.9, 1.0, 0.85)
		tg.position.y = thick + ln * 0.08
		tg.visibility_range_end = maxf(ln * 14.0, 1500.0)
		n.add_child(tg)
		return n
	n.set_meta("placeholder", true)
	var hb := FleetCatalog.hull_box(str(e["id"]))   # v13.569: the real hull's box from the first frame (the flat picture was far thinner and narrower than the ship that then landed round you)
	if hb != Vector3.ZERO and Data.STANDIN_REAL_BOX: n.set_meta("hit_half", Vector3(maxf(hb.x, w * 0.375), maxf(hb.y, maxf(thick * 0.5, 15.0)), maxf(hb.z, ln * 0.5)))
	var real := FleetCatalog.map_sprite(str(e["id"]))
	if real != "":   # v13.358 (owner brief "ALL FACTION FLEETS - MAP SPRITES", step 4): the faction's real top-down ship
		# from its fleet sheet replaces the grey prism and old token; id, place, flight, hull box and tag stay as they were
		var rt: Texture2D = load(real)
		var rs := Sprite3D.new()
		rs.name = "FleetSprite"
		rs.texture = rt
		rs.axis = Vector3.AXIS_Y   # lying flat, the picture's top (the nose) is the bow, -Z
		rs.pixel_size = ln / float(rt.get_height())
		rs.double_sided = true
		rs.shaded = false
		rs.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		n.add_child(rs)
		n.set_meta("sprite", real)
	var hull := MeshInstance3D.new()
	hull.name = "PlaceholderPrism"
	var pm := PrismMesh.new()
	pm.size = Vector3(w * 0.75, ln, thick)
	hull.mesh = pm
	hull.rotation_degrees.x = -90.0   # the prism's point is the bow (-Z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.36, 0.44)
	mat.roughness = 0.7
	hull.material_override = mat
	if real == "": n.add_child(hull)
	else: hull.free()
	if tex and real == "":
		var sp := Sprite3D.new()
		sp.name = "Token"
		sp.texture = tex
		sp.axis = Vector3.AXIS_Y   # (lying flat the sheet's top is the bow, -Z: checked from straight above, HL_FLEETCAT fleet_topdown_check)
		sp.pixel_size = ln / float(tex.get_height())
		sp.double_sided = true
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.position.y = thick * 0.5 + ln * 0.004
		n.add_child(sp)
	var lb := Label3D.new()
	lb.name = "Tag"
	lb.text = "%s (PLACEHOLDER)" % str(e["name"])
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.fixed_size = true
	lb.pixel_size = 0.0011
	lb.font_size = 26
	lb.outline_size = 8
	lb.modulate = Color(0.75, 0.9, 1.0, 0.85)
	lb.position.y = thick + ln * 0.08
	lb.visibility_range_end = maxf(ln * 14.0, 1500.0)
	n.add_child(lb)
	return n

func _on_fleet_cat_pack(pk: String) -> void:
	if not (pk == "faction_fleet" or pk.begins_with("hostile_") or pk.begins_with("fleet_")) or not is_inside_tree(): return   # v13.567: the per-faction packs (fleet_<faction>, v13.535) were not listened for, so the real models swapped in late
	Packs.pack_ready.disconnect(_on_fleet_cat_pack)
	if not fleet_visitors.is_empty():
		_spawn_fleet_catalog()
		_fleet_unstick()

## v13.567: after the fleet's models swap in, a player caught inside a hull's box is set down just outside it
func _fleet_unstick() -> void:
	if not is_instance_valid(player) or boarding: return
	for v in fleet_visitors:
		var n: Node3D = v["node"]
		if not is_instance_valid(n) or not n.has_meta("hit_half"): continue
		var hh: Vector3 = n.get_meta("hit_half")
		var lp: Vector3 = n.global_transform.affine_inverse() * player.global_position
		if absf(lp.x) < hh.x + 20.0 and absf(lp.y) < hh.y + 20.0 and absf(lp.z) < hh.z + 20.0:
			lp.y = (hh.y + Data.FLEET_UNSTICK_GAP) * (1.0 if lp.y >= 0.0 else -1.0)   # out through the nearer of top / bottom (the short way)
			player.global_position = n.global_transform * lp
			if "velocity" in player: player.velocity = Vector3.ZERO

## v13.189 (owner: "nine ships crowded in front of the station: scatter them round the whole system, 9 different areas,
## each its own flight routine - round a planet, the station, along the trade lane - no two the same; one of each"):
## where each class flies. Places are names ("station", "planet", "gate", "far:<n>") looked up each frame.
func _fleet_route_plan(v: Dictionary, i: int) -> void:
	var cls := str(v["cls"])
	var ln := float(Data.SHIP_CLASS_LEN.get(cls, 200.0))
	var spots := _fleet_spots()
	var far1: String = spots[2] if spots.size() > 2 else "gate"
	var far2: String = spots[3] if spots.size() > 3 else ("gate" if far1 != "gate" else "planet")
	v["dir"] = 1.0
	v["y"] = 0.0
	match cls:
		"Capital":   # slow and wide round the planet, high over it
			v.merge({"mode": "orbit", "at": "planet", "r": _fleet_anchor_r("planet") + 9000.0, "y": 2500.0, "dir": 1.0, "bob": 300.0}, true)
		"Cruiser":   # a figure-eight between the station and the planet
			v.merge({"mode": "eight", "at": "station", "to": "planet", "y": -1500.0}, true)
		"Destroyer":   # guards the jump gate, the other way round
			v.merge({"mode": "orbit", "at": "gate", "r": 7000.0, "y": 600.0, "dir": -1.0, "squash": 0.7}, true)
		"Resupply":   # the trade lane: station to planet and back, on its own side
			v.merge({"mode": "lane", "at": "station", "to": "planet", "t": 0.3, "side": 2500.0, "y": 400.0}, true)
		"TroopTransport":   # its own run, out to a far place
			v.merge({"mode": "lane", "at": "station", "to": far1, "t": 0.6, "side": -3000.0, "y": -800.0}, true)
		"Frigate":   # round the station, well clear of it
			v.merge({"mode": "orbit", "at": "station", "r": 9000.0 + ln, "y": 1200.0, "dir": -1.0, "squash": 0.8}, true)
		"Escort":   # on the resupply ship's wing
			v.merge({"mode": "escort", "lead": "Resupply", "off": Vector3(1400.0, 300.0, 600.0)}, true)
		"Scout":   # the long tour of the whole system
			v.merge({"mode": "tour", "pts": ["station", "planet", far1, "gate", far2], "k": i % 3, "y": 1800.0}, true)
		"Bomber":   # its own beat round a far place
			v.merge({"mode": "orbit", "at": far2, "r": _fleet_anchor_r(far2) + 4000.0, "y": -600.0, "dir": 1.0}, true)
	var c0 := _fleet_anchor(str(v.get("at", "station")))
	(v["node"] as Node3D).global_position = c0 + Vector3(cos(float(v["ang"])), 0, sin(float(v["ang"]))) * float(v.get("r", 4000.0))

## the places in this system the fleet uses: "station", "planet", then the other worlds / landmarks with a size ("far:<i>")
func _fleet_spots() -> Array:
	var out: Array = ["station", "planet"]
	for k in extras.size():
		var x = extras[k]
		if is_instance_valid(x) and ((x as Node3D).get_meta("info", {}) as Dictionary).has("radius"): out.append("far:%d" % k)
	return out

func _fleet_anchor(nm: String) -> Vector3:
	var n := _fleet_anchor_node(nm)
	return n.global_position if n != null else (station.global_position if is_instance_valid(station) else Vector3.ZERO)

func _fleet_anchor_node(nm: String) -> Node3D:
	if nm == "station": return station if is_instance_valid(station) else null
	if nm == "planet": return planet if is_instance_valid(planet) else (station if is_instance_valid(station) else null)
	if nm == "gate": return gate if is_instance_valid(gate) else (planet if is_instance_valid(planet) else null)
	if nm.begins_with("far:"):
		var k := int(nm.substr(4))
		if k < extras.size() and is_instance_valid(extras[k]): return extras[k]
	return null

func _fleet_anchor_r(nm: String) -> float:
	var n := _fleet_anchor_node(nm)
	if n == null: return 2000.0
	if n.has_meta("radius"): return float(n.get_meta("radius")) * 1.4
	return float((n.get_meta("info", {}) as Dictionary).get("radius", 1500.0)) * 1.4

func _update_fleet_visitors(dt: float) -> void:
	for v in fleet_visitors:
		var n: Node3D = v["node"]
		if not is_instance_valid(n): continue
		var pos := n.global_position
		var want := pos
		match str(v["mode"]):
			"orbit":   # round its own place, its own height and way round
				var c: Vector3 = _fleet_anchor(str(v["at"]))
				v["ang"] = float(v["ang"]) + dt * float(v["speed"]) * float(v["dir"]) / float(v["r"])
				var a := float(v["ang"])
				want = c + Vector3(cos(a) * float(v["r"]), float(v["y"]) + sin(a * 0.5) * float(v.get("bob", 0.0)), sin(a) * float(v["r"]) * float(v.get("squash", 1.0)))
			"eight":   # a figure-eight between two places
				var ca: Vector3 = _fleet_anchor(str(v["at"]))
				var cb: Vector3 = _fleet_anchor(str(v["to"]))
				var mid := (ca + cb) * 0.5
				var half := maxf(ca.distance_to(cb) * 0.5, 1.0)
				var ax := (cb - ca).normalized()
				var side := ax.cross(Vector3.UP).normalized()
				v["ang"] = float(v["ang"]) + dt * float(v["speed"]) / (half * 1.6)
				var a2 := float(v["ang"])
				want = mid + ax * sin(a2) * half * 0.8 + side * sin(a2 * 2.0) * half * 0.18 + Vector3(0, float(v["y"]), 0)
			"lane":   # up and down a run between two places, keeping to its own side
				var pa := _fleet_anchor(str(v["at"]))
				var pb := _fleet_anchor(str(v["to"]))
				var L := maxf(pa.distance_to(pb), 1.0)
				v["t"] = float(v["t"]) + dt * float(v["speed"]) / L * float(v["dir"])
				if float(v["t"]) > 0.92 or float(v["t"]) < 0.08:
					v["dir"] = -float(v["dir"])
					v["t"] = clampf(float(v["t"]), 0.08, 0.92)
				var sd := (pb - pa).normalized().cross(Vector3.UP).normalized() * float(v["side"]) * float(v["dir"])
				want = pa.lerp(pb, float(v["t"])) + sd + Vector3(0, float(v["y"]), 0)
			"tour":   # the long way round: place to place across the whole system
				var pts: Array = v["pts"]
				var tgt: Vector3 = _fleet_anchor(str(pts[int(v["k"]) % pts.size()])) + Vector3(0, float(v["y"]), 6000.0)
				if pos.distance_to(tgt) < 3000.0: v["k"] = int(v["k"]) + 1
				want = pos + (tgt - pos).normalized() * minf(pos.distance_to(tgt), float(v["speed"]) * dt * 4.0)
			"escort":   # on the wing of another fleet ship
				var lead: Array = fleet_visitors.filter(func(o): return str(o.get("cls", "")) == str(v["lead"]))
				if lead.is_empty() or not is_instance_valid(lead[0]["node"]): continue
				var ldn: Node3D = lead[0]["node"]
				want = ldn.global_position + ldn.global_basis.orthonormalized() * (v["off"] as Vector3)
				if dt > 0.0: want = pos.lerp(want, minf(1.0, dt * 0.8))
		var mv := want - pos
		if mv.length() > 0.5: face(n, mv.normalized())
		n.global_position = want

# ---------------------------------------------------------------- v13.522: the looping sound beds
## (owner: "hook up the other 47" ElevenLabs sounds) What should be looping under the scene right now: the place or
## weather ("world"), a second layer like engines, traffic or vents ("room"), an alarm ("alarm") and a lit blade
## ("blade"). main feeds this to Sfx.bed() every frame; a "" fades that channel out.
const BIOME_BEDS := {
	"ocean": ["hl2_ocean_waves", -16.0], "coast": ["hl2_ocean_waves", -17.0], "forest": ["wind_breeze", -20.0],
	"barren": ["hl2_open_wind", -18.0], "crystal": ["wind_breeze", -18.0], "canyon": ["wind_gusts", -18.0],
	"mountains": ["wind_gusts", -16.0], "wasteland": ["wind_gusts", -18.0], "industrial": ["wind_gusts", -20.0],
	"desert": ["hl2_sandstorm", -16.0], "ice": ["snow_blizzard", -16.0], "jungle": ["rain_light", -16.0],
	"toxic": ["rain_light", -18.0], "volcanic": ["volcanic_rumble", -14.0], "clouds": ["thunder_lightning", -16.0],
	"machine": ["generator_room", -20.0], "sun": ["star_heat_roar", -12.0], "city": ["city_traffic", -18.0],
}
## the second layer a biome adds on the ground
const BIOME_ROOM := {"ice": ["ice_cracking", -20.0], "volcanic": ["volcanic_lava", -18.0], "ocean": ["rain_heavy_metal", -30.0]}

var _ab_was := false   # v13.534: was the boost lit last frame (for the afterburner kick)
func ambience() -> Dictionary:
	var out := {"world": ["", 0.0], "room": ["", 0.0], "alarm": ["", 0.0], "blade": ["", 0.0]}
	if not is_instance_valid(player): return out
	var flying_ship: bool = GS.form != "mech" and not on_foot and not driving and not escape_pilot and not boarding
	if boarding:   # inside a battleship / fleet ship / station
		var room := str(board.get("room", ""))
		out["world"] = ["corridor_vents", -18.0]
		out["room"] = ["ship_engine_drone", -22.0]
		if room.contains("reactor") or room.contains("engine"): out["room"] = ["engine_room_roar", -14.0]
		elif room.contains("gen") or room.contains("core") or room.contains("power"): out["room"] = ["generator_room", -14.0]
		var ph := str(board.get("phase", ""))
		if ph == "escape" and float(board.get("escape", -1.0)) > 0.0 and float(board.get("escape", -1.0)) < INF:
			out["alarm"] = ["alarm_self_destruct", -14.0]   # the clock is running: the ship is going up
		elif stealth == "alert" or bool(board.get("alerted", false)):   # they know you're aboard
			out["alarm"] = ["hl2_lockdown_siren", -15.0] if bool(Boarding.INFO.get("station", false)) and Sfx.streams.get("hl2_lockdown_siren") != null else ["alarm_intruder", -16.0]   # v13.534: a station's lockdown siren
		elif ph == "escape": out["alarm"] = ["alarm_red_alert", -16.0]
	elif surface_mode:
		var kind := ""
		if Surface.PLANETS.has(planet_id): kind = str(Surface.PLANETS[planet_id]["tiles"][tile])
		if sun_surface: kind = "sun"
		if CityPlan.is_city_tile(planet_id, tile): kind = "city"
		var w: Array = BIOME_BEDS.get(kind, ["wind_breeze", -20.0])
		out["world"] = w
		if kind == "city":
			out["room"] = ["city_crowd", -18.0] if on_foot or escape_pilot else ["city_traffic", -20.0]
			if GS.heat > 0.0: out["alarm"] = ["city_sirens", -14.0]   # the police are after you
		elif BIOME_ROOM.has(kind): out["room"] = BIOME_ROOM[kind]
		if flying_ship and not engine_kill and altitude > 30.0: out["room"] = ["engine_hum", -20.0]
	else:   # open space
		out["world"] = ["space_ambience", -18.0]
		if in_nebula > 0.3: out["world"] = ["nebula_crackle", -16.0]
		if flying_ship and not engine_kill: out["room"] = ["engine_hum", -22.0]
	# v13.523 (owner: "when I do the boosting for warp speed I should hear the humming of the thrusters"): the
	# thrusters' hum swells as the warp spools (rising in pitch), roars steady at warp, and lifts on a boost
	if not boarding and not on_foot and not escape_pilot:
		if warp_state == "charging":
			var wk := clampf(warp_t / maxf(0.01, Data.WARP_CHARGE), 0.0, 1.0)
			out["room"] = ["engine_hum", lerpf(-14.0, -5.0, wk), lerpf(1.0, 1.35, wk)]
		elif warp_state == "on":
			out["room"] = ["hl2_warp_tunnel", -7.0] if Sfx.streams.get("hl2_warp_tunnel") != null else ["engine_hum", -5.0, 1.3]   # v13.534: the warp tunnel's roar
		elif boosting:
			out["room"] = ["hl2_thruster_roar", -9.0] if Sfx.streams.get("hl2_thruster_roar") != null else ["engine_hum", -9.0, 1.18]   # v13.534 (owner: "does that thrust really sound like a thrust?")
	# v13.534: the afterburner kick the moment the boost lights
	if boosting and not _ab_was and not boarding and warp_state == "off": Sfx.play("hl2_afterburner", -6.0)
	_ab_was = boosting
	if GS.form == "mech" and not on_foot and not escape_pilot and ground_mode and grounded and Vector2(vel.x, vel.z).length() > 6.0:
		out["room"] = ["mech_footsteps", -10.0]   # the mech walking
	if not boarding and GS.hull < GS.max_hull() * 0.25 and GS.hull > 0.0 and not on_foot: out["alarm"] = ["alarm_hull_breach", -16.0]
	if not boarding and stealth == "alert": out["alarm"] = ["alarm_red_alert", -16.0]
	if laser_shield or ram_shield or sword_held: out["blade"] = ["saber_idle", -16.0]
	return out
