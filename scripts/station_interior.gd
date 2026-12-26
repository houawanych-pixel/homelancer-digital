class_name StationInterior
extends Control
## v13.01 station rebuild, first station: VERANTHOS (owner: "Replace the old Zelda-style station layouts ... built to
## the matching exterior silhouettes and new blueprint concepts ... Start with Veranthos ... plain working doors and
## lifts first. No new combat, quests or yellow-to-purple lock system in this pass").
## A station's inside, on foot, at the exterior model's own game scale. The deck outlines are MEASURED from the model
## (tools/stations/build_<id>.py -> assets/stations_int/<id>.json, in metres from the station's axis); the room names
## follow the owner's blueprint concept; decks the concept does not show are marked as designed additions on screen.
##   - walls: the traced outlines, tall, with the slanted corner panels (eight-sided passages, the owner's rule)
##   - doors: every doorway is a plain sliding door that opens as you walk up
##   - lifts: the same four shafts on every deck; stand on a pad for the UP / DOWN buttons
##   - the deck's map (top right) is your GPS; the red dot is you
## Separate from ShipInterior (fleet ships), Boarding (battleships), StationEscape (alarm) and the hub rooms: none of
## those are touched. Not wired into docking yet: opened from the Station Viewer (WALK INSIDE) while it is reviewed.
## Keys: WASD move, Shift run, drag the right side to look. Touch: left side walks, right side looks.

signal left
signal service(screen: String)   # v13.02: a station service asked for from the room it lives in ("launch" = your ship)

const DIR := "res://assets/stations_int/"
const WALL_H := 18.0
const CHAMFER_LO := 1.2
const CHAMFER_HI := 3.0
const DOOR_H := 8.0
const WALK_SPEED := 4.6      # (the same as every on-foot stage)
const RUN_SPEED := 7.2
const GRAV := 18.0
const FOV := 68.0
const SHOULDER := Vector3(0.7, 0.2, 2.9)
const PILOT_GLB := "res://assets/pilot/hl_hova.glb"

var station_id := ""
var data := {}
var world: Node3D
var vp: SubViewport
var cam: Camera3D
var body: CharacterBody3D
## v13.02 (owner: "go" on connecting docking and services to the rebuilt stations): while you are DOCKED, the rooms
## are the station's services. Stand in a room whose name holds one of these words and its button comes up. The old
## station pages still do the work (nothing is removed); this is the way to them on foot.
const SERVICES := [["Docking", "launch", "LAUNCH (your ship)"], ["Hangar", "launch", "LAUNCH (your ship)"], ["Freighter Docks", "launch", "LAUNCH (your ship)"],
	["Mission", "board", "MISSION BOARD"], ["Briefing", "board", "MISSION BOARD"], ["Terminal Hall", "board", "MISSION BOARD"],
	["Medbay", "repair", "MEDICAL BAY"], ["Triage", "repair", "MEDICAL BAY"], ["Ward", "repair", "MEDICAL BAY"], ["Treatment", "repair", "MEDICAL BAY"], ["Pharmacy", "repair", "MEDICAL BAY"],
	["Mech Dealer", "mechs", "MECH DEALER"], ["Weapons", "equipment", "WEAPONS DEALER"],
	["Market", "supplies", "SUPPLIES"], ["Supplies", "supplies", "SUPPLIES"], ["Trade Floor", "supplies", "SUPPLIES"],
	["Cantina", "lounge", "LOUNGE"], ["Lounge", "lounge", "LOUNGE"],
	["Command", "command", "COMMAND"], ["Embassy", "faction", "FACTION"], ["Quarters", "ship", "MY QUARTERS"]]
var services_on := false      # true while docked here (main sets it)
var service_now: Array = []   # the SERVICES row of the room you stand in ([] = none)
var _svc_btn: Button

## The service a room offers ([] = none).
static func service_of(room: String) -> Array:
	if room.containsn("Wardroom"): return []
	for sv in SERVICES:
		if room.containsn(str(sv[0])): return sv
	return []

## Where you come aboard: a docking bay on the start deck (else the start point).
func arrival() -> Vector3:
	var lid := str(data["start"]["level"])
	for lv in data["levels"]:
		if str(lv["id"]) != lid: continue
		for want in ["Docking Bay", "Docking Approach", "Docking Arm", "Freighter Docks", "Hangar"]:
			for r in lv["rooms"]:
				if str(r["name"]).containsn(want): return Vector3(float(r["x"]), float(lv["y"]), float(r["z"]))
	return Vector3.INF

var level_i := 0             # index into data["levels"] (0 = the top deck)
var gates: Array = []        # {pos, level, a, b, shape, slide, wide, k, open}
var lift_pads: Array = []    # {pos, level, xz}
var at_lift := {}
var room_now := ""
var move_override := Vector2.ZERO
var yaw := 0.0
var pitch := -0.1
var _stick_id := -1
var _stick_from := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var _top: Label
var _room: Label
var _lift_box: HBoxContainer
var _fade: ColorRect
var minimap: TextureRect
var dot: ColorRect
var _maps := {}
var _grid_tex: Texture2D

static func path_of(id: String) -> String: return DIR + id + ".json"
static func can_open(id: String) -> bool: return FileAccess.file_exists(path_of(id))
## The rebuilt station that stands for a 3D station model key ("" = none yet).
static func for_model(key: String) -> String:
	if key != "" and can_open("deck_" + key): return "deck_" + key   # v13.x: the five-deck plans (tools/trace/station_to_int.py) come first
	return old_build(key)
## The first rebuilt stations (v13.01, tools/stations/build_*.py), kept for their tests.
static func old_build(key: String) -> String:
	return str({"st3d_veranthos_senate": "veranthos", "st3d_aurelion_citadel": "aurelion", "HL_Station_Solarion_Capital_retopo": "synthari_capital",
		"HL_Station_Covenant_Capital_retopo": "sepheron", "HL_Station_Savagers_Capital_retopo": "raptian_major", "HL_Station_Imperium_Capital_retopo": "malachar",
		"st3d_veranthos_summit": "dreadholm", "HL_Station_Liberator_Capital_retopo": "vantara"}.get(key, ""))

static func create(id: String) -> StationInterior:
	if not can_open(id): return null
	var f := FileAccess.open(path_of(id), FileAccess.READ)
	if f == null: return null
	var s := StationInterior.new()
	s.station_id = id
	s.data = JSON.parse_string(f.get_as_text())
	s.name = "StationInterior"
	s._build()
	return s

func level() -> Dictionary: return data["levels"][level_i]
func level_y(i: int) -> float: return float(data["levels"][i]["y"])
func find_level(lid: String) -> int:
	for i in (data["levels"] as Array).size():
		if str(data["levels"][i]["id"]) == lid: return i
	return 0

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	world = Node3D.new()
	world.name = "Station"
	vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.035, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.65, 0.72)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.1, 0.12, 0.16)
	e.fog_density = 0.0016          # (rooms hundreds of metres across: the far wall fades, it does not vanish)
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 35, 0)
	sun.light_energy = 0.55
	world.add_child(sun)
	_grid_tex = ShipInterior._make_grid()
	for i in (data["levels"] as Array).size(): _deck(i)
	_player()
	_ui()

func _mat(col: Color, scale := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _grid_tex
	m.albedo_color = col
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale      # 10 m tiles: the grid a person reads the size of the place by
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void:
	for v in [p0, p1, p2, p0, p2, p3]:
		st.set_normal(n)
		st.add_vertex(v)

func _deck(i: int) -> void:
	var lv: Dictionary = data["levels"][i]
	var y0 := float(lv["y"])
	var wh := float(lv.get("h", WALL_H))   # v13.05 (owner: "each layer should be like 2 stories high ... some 3 to 4 floors"): a layer has its own height
	var ext := float(data["extent_m"])
	var tag := "_" + str(lv["id"])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)     # walls
	var ch := SurfaceTool.new(); ch.begin(Mesh.PRIMITIVE_TRIANGLES)     # slanted corner panels
	var lo := SurfaceTool.new(); lo.begin(Mesh.PRIMITIVE_TRIANGLES)     # cyan line at the foot
	var hi := SurfaceTool.new(); hi.begin(Mesh.PRIMITIVE_TRIANGLES)     # light strip under the ceiling
	var faces := PackedVector3Array()
	var up := Vector3.UP
	for poly in lv["walls"]:
		var n := int((poly as Array).size() / 2)
		for k in n:
			var a := Vector3(float(poly[k * 2]), y0, float(poly[k * 2 + 1]))
			var k2 := (k + 1) % n
			var b := Vector3(float(poly[k2 * 2]), y0, float(poly[k2 * 2 + 1]))
			var e := b - a
			if e.length() < 0.05: continue
			var nrm := Vector3(e.z, 0, -e.x).normalized()   # the walkable side (the builder keeps it on the left)
			_quad(st, a, b, b + up * wh, a + up * wh, nrm)
			faces.append_array([a, b, b + up * wh, a, b + up * wh, a + up * wh])
			var slant := e.length() >= 6.0
			var off: float = CHAMFER_LO + 0.03 if slant else 0.03
			_quad(lo, a + nrm * off, b + nrm * off, b + nrm * off + up * 0.18, a + nrm * off + up * 0.18, nrm)
			if slant:
				_quad(ch, a + nrm * CHAMFER_LO, b + nrm * CHAMFER_LO, b + up * CHAMFER_LO, a + up * CHAMFER_LO, (nrm + up).normalized())
				_quad(ch, a + up * (wh - CHAMFER_HI), b + up * (wh - CHAMFER_HI), b + nrm * CHAMFER_HI + up * wh, a + nrm * CHAMFER_HI + up * wh, (nrm - up).normalized())
			var hy: float = wh - (CHAMFER_HI + 0.4 if slant else 1.0)
			_quad(hi, a + nrm * 0.03 + up * hy, b + nrm * 0.03 + up * hy, b + nrm * 0.03 + up * (hy + 0.16), a + nrm * 0.03 + up * (hy + 0.16), nrm)
	# v13.05 (owner: "we don't want just one floor, they need to be like two or even three floors"; the 360 hub pictures
	# show balcony levels round a tall hall): floors INSIDE a tall layer. Each piece is a ring sector between two radii
	# and two bearings (degrees clockwise from north); h0 == h1 is a balcony, h0 != h1 a ramp that climbs along the arc.
	var bk := SurfaceTool.new(); bk.begin(Mesh.PRIMITIVE_TRIANGLES)     # balcony / ramp decks
	var rl := SurfaceTool.new(); rl.begin(Mesh.PRIMITIVE_TRIANGLES)     # their rails
	for pc in lv.get("decks_in", []):
		var pr0 := float(pc["r0"]); var pr1 := float(pc["r1"])
		var pa0 := float(pc["a0"]); var pa1 := float(pc["a1"])
		var ph0 := float(pc["h0"]); var ph1 := float(pc["h1"])
		var nseg := maxi(1, int(ceil(absf(pa1 - pa0) / 3.0)))
		var gaps: Array = pc.get("gaps", [])
		for k in nseg:
			var t0 := float(k) / float(nseg); var t1 := float(k + 1) / float(nseg)
			var b0 := deg_to_rad(lerpf(pa0, pa1, t0)); var b1 := deg_to_rad(lerpf(pa0, pa1, t1))
			var e0 := y0 + lerpf(ph0, ph1, t0); var e1 := y0 + lerpf(ph0, ph1, t1)
			var q00 := Vector3(pr0 * sin(b0), e0, -pr0 * cos(b0)); var q10 := Vector3(pr1 * sin(b0), e0, -pr1 * cos(b0))
			var q11 := Vector3(pr1 * sin(b1), e1, -pr1 * cos(b1)); var q01 := Vector3(pr0 * sin(b1), e1, -pr0 * cos(b1))
			_quad(bk, q00, q10, q11, q01, Vector3.UP)
			faces.append_array([q00, q10, q11, q00, q11, q01])
			var mid := fposmod(rad_to_deg((b0 + b1) * 0.5), 360.0)
			var open := false
			for gp in gaps:
				if mid >= float(gp[0]) and mid <= float(gp[1]): open = true
			for side in [["rail_in", q00, q01], ["rail_out", q10, q11]]:
				if not bool(pc.get(side[0], false)) or (open and side[0] == "rail_in"): continue
				var ra: Vector3 = side[1]; var rb: Vector3 = side[2]
				_quad(rl, ra, rb, rb + up * 1.4, ra + up * 1.4, Vector3.UP)
				faces.append_array([ra, rb, rb + up * 1.4, ra, rb + up * 1.4, ra + up * 1.4])
	for pair in [[st, "Walls", _mat(Color(0.6, 0.68, 0.8))], [ch, "Chamfers", _mat(Color(0.47, 0.54, 0.66))], [bk, "Balconies", _mat(Color(0.5, 0.58, 0.72))], [rl, "Rails", _glow(Color(0.25, 0.8, 0.95))],
			[lo, "Trim", _glow(Color(0.25, 0.8, 0.95))], [hi, "LightStrip", _glow(Color(0.75, 0.95, 1.0))]]:
		var made: ArrayMesh = (pair[0] as SurfaceTool).commit()
		if made == null or made.get_surface_count() == 0: continue
		var mi := MeshInstance3D.new()
		mi.name = str(pair[1]) + tag
		mi.mesh = made
		mi.material_override = pair[2]
		world.add_child(mi)
	var sb := StaticBody3D.new()
	sb.name = "WallBody" + tag
	var cs := CollisionShape3D.new()
	var shp := ConcavePolygonShape3D.new()
	shp.backface_collision = true
	shp.set_faces(faces)
	cs.shape = shp
	sb.add_child(cs)
	world.add_child(sb)
	for part in [["Floor", y0 - 0.25, 0.5, Color(0.42, 0.47, 0.56)], ["Ceiling", y0 + wh + 0.25, 0.5, Color(0.3, 0.34, 0.42)]]:
		var mi2 := MeshInstance3D.new()
		mi2.name = str(part[0]) + tag
		var bm := BoxMesh.new()
		bm.size = Vector3(ext, float(part[2]), ext)
		mi2.mesh = bm
		mi2.position.y = float(part[1])
		mi2.material_override = _mat(part[3])
		world.add_child(mi2)
		if str(part[0]) == "Floor":
			var fb := StaticBody3D.new()
			fb.name = "FloorBody" + tag
			var fcs := CollisionShape3D.new()
			var fbs := BoxShape3D.new()
			fbs.size = bm.size
			fcs.shape = fbs
			fcs.position.y = float(part[1])
			fb.add_child(fcs)
			world.add_child(fb)
	# rooms: a name sign each
	for r in lv["rooms"]:
		var rn := Node3D.new()
		rn.name = "Room%s_%s" % [tag, str(r["name"]).validate_node_name().replace(" ", "_")]
		rn.position = Vector3(float(r["x"]), y0, float(r["z"]))
		world.add_child(rn)
		var lb := Label3D.new()
		lb.text = str(r["name"]).to_upper()
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.font_size = 64
		lb.outline_size = 12
		lb.pixel_size = 0.03
		lb.modulate = Color(0.85, 1.0, 1.0)
		lb.position.y = 9.0
		rn.add_child(lb)
	# doors: built when you are on this deck (v13.07: a station can have over a thousand doorways; only the deck you
	# stand on has door nodes, which keeps a phone light)
	_door_specs[i] = {"doors": lv["doors"], "y0": y0, "wh": wh, "tag": tag}
	# lift pads
	var n_l := 0
	for l in lv["lifts"]:
		n_l += 1
		var pos := Vector3(float(l[0]), y0, float(l[1]))
		lift_pads.append({"pos": pos, "level": i, "xz": Vector2(float(l[0]), float(l[1]))})
		var pad := MeshInstance3D.new()
		pad.name = "LiftPad%s_%d" % [tag, n_l]
		var tm := TorusMesh.new()
		tm.inner_radius = 3.4
		tm.outer_radius = 4.0
		tm.rings = 32
		tm.ring_segments = 6
		pad.mesh = tm
		pad.scale.y = 0.12
		pad.material_override = _glow(Color(0.3, 0.95, 1.0))
		pad.position = pos + Vector3(0, 0.06, 0)
		world.add_child(pad)
		var lb2 := Label3D.new()
		lb2.text = "LIFT"
		lb2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb2.font_size = 64
		lb2.pixel_size = 0.02
		lb2.outline_size = 10
		lb2.position = pos + Vector3(0, 6.0, 0)
		world.add_child(lb2)

func _player() -> void:
	body = CharacterBody3D.new()
	body.name = "Player"
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "StandIn"
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.75
	mi.mesh = cm
	mi.position.y = 0.9
	body.add_child(mi)
	world.add_child(body)
	var stt: Dictionary = data["start"]
	level_i = find_level(str(stt["level"]))
	body.position = Vector3(float(stt["x"]), level_y(level_i) + 0.1, float(stt["z"]))
	yaw = atan2(-body.position.x, -body.position.z) + PI    # (look in toward the hub)
	yaw = atan2(body.position.x, body.position.z)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.far = 3000.0
	cam.current = true
	world.add_child(cam)
	if ResourceLoader.exists(PILOT_GLB): call_deferred("_pilot")

func _pilot() -> void:
	if not is_instance_valid(body): return
	var inst: Node3D = (load(PILOT_GLB) as PackedScene).instantiate()
	var bb := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var x := mi.transform
		var par := mi.get_parent()
		while par != null and par != inst and par is Node3D:
			x = (par as Node3D).transform * x
			par = par.get_parent()
		var a := x * mi.get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	if first: return
	var k := 1.8 / maxf(0.01, bb.size.y)
	inst.scale = Vector3.ONE * k
	inst.rotation.y = PI / 2 if bb.size.z > bb.size.x * 1.3 else PI
	inst.position = Vector3(0, -bb.position.y * k, 0)
	body.add_child(inst)
	(body.get_node("StandIn") as Node3D).visible = false

func _ready() -> void:
	_cam()

func _cam() -> void:
	var pivot := body.global_position + Vector3(0, 1.55, 0)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var want := pivot + b * SHOULDER
	var q := PhysicsRayQueryParameters3D.create(pivot, want)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): want = pivot + (hit["position"] - pivot) * 0.86
	cam.global_position = want
	cam.global_transform.basis = b

func look(d: Vector2) -> void:
	yaw -= d.x * 0.006
	pitch = clampf(pitch - d.y * 0.005, -0.9, 0.7)

func _ui() -> void:
	_top = Label.new()
	_top.name = "Title"
	_top.position = Vector2(20, 14)
	_top.add_theme_font_size_override("font_size", 20)
	_top.add_theme_color_override("font_color", Color(0.7, 0.95, 1.0))
	_top.add_theme_constant_override("outline_size", 6)
	_top.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	add_child(_top)
	_room = Label.new()
	_room.name = "RoomName"
	_room.position = Vector2(20, 44)
	_room.add_theme_font_size_override("font_size", 30)
	_room.add_theme_constant_override("outline_size", 8)
	_room.add_theme_color_override("font_outline_color", Color(0, 0.1, 0.2))
	add_child(_room)
	var hint := Label.new()
	hint.text = "WASD walk · Shift run · drag right side to look  |  touch: left side walks, right side looks"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(20, -40)
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 0.85))
	add_child(hint)
	minimap = TextureRect.new()
	minimap.name = "Minimap"
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.stretch_mode = TextureRect.STRETCH_SCALE
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.size = Vector2(270, 270)
	minimap.position = Vector2(-286, 14)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(minimap)
	dot = ColorRect.new()
	dot.color = Color(1.0, 0.25, 0.2)
	dot.size = Vector2(9, 9)
	minimap.add_child(dot)
	_lift_box = HBoxContainer.new()
	_lift_box.name = "LiftButtons"
	_lift_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lift_box.position = Vector2(-240, -150)
	_lift_box.custom_minimum_size = Vector2(480, 64)
	_lift_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_lift_box.add_theme_constant_override("separation", 18)
	_lift_box.visible = false
	add_child(_lift_box)
	for dir in [-1, 1]:      # (-1 = one deck up: the list runs top deck first)
		var b := Button.new()
		b.name = "Up" if dir == -1 else "Down"
		b.custom_minimum_size = Vector2(230, 64)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(ride.bind(dir))
		_lift_box.add_child(b)
	_svc_btn = Button.new()
	_svc_btn.name = "Service"
	_svc_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_svc_btn.custom_minimum_size = Vector2(380, 64)
	_svc_btn.position = Vector2(-190, -230)
	_svc_btn.add_theme_font_size_override("font_size", 22)
	_svc_btn.visible = false
	_svc_btn.pressed.connect(func(): if not service_now.is_empty(): service.emit(str(service_now[1])))
	add_child(_svc_btn)
	var leave := Button.new()
	leave.name = "Leave"
	leave.text = "LEAVE STATION"
	leave.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	leave.custom_minimum_size = Vector2(190, 56)
	leave.position = Vector2(-210, -76)
	leave.add_theme_font_size_override("font_size", 20)
	leave.pressed.connect(close)
	add_child(leave)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_show_level()

## v13.07: the sliding doors of deck i, made when you arrive on it (and those of the deck you left freed). Meshes and
## materials are shared by every door of the same width.
var _door_specs := {}
var _doors_built := -1
var _door_res := {}
func _door_res_of(wide: float, hh: float) -> Array:
	var key := "%d_%d" % [int(round(wide * 10.0)), int(round(hh * 10.0))]
	if _door_res.has(key): return _door_res[key]
	if not _door_res.has("mats"): _door_res["mats"] = [_mat(Color(0.26, 0.3, 0.38), 0.25), _mat(Color(0.36, 0.4, 0.48), 0.25), _glow(Color(0.25, 1.0, 0.4))]
	var bm2 := BoxMesh.new(); bm2.size = Vector3(wide * 0.5, DOOR_H, 0.8)
	var sm := BoxMesh.new(); sm.size = Vector3(wide * 0.5 - 0.6, 1.4, 0.86)
	var hm := BoxMesh.new(); hm.size = Vector3(wide, maxf(0.5, hh - DOOR_H), 1.4)
	var gbs := BoxShape3D.new(); gbs.size = Vector3(wide, DOOR_H, 1.0)
	_door_res[key] = [bm2, sm, hm, gbs]
	return _door_res[key]
## The door's light strip shows the card it needs (the ships' map colours): open green, yellow, orange, red, purple.
const KEY_COLS := [Color(0.25, 1.0, 0.4), Color(1.0, 0.9, 0.2), Color(1.0, 0.55, 0.1), Color(1.0, 0.22, 0.2), Color(0.8, 0.3, 0.9)]
func _key_glow(k: int) -> StandardMaterial3D:
	var kk := "key_%d" % clampi(k, 0, 4)
	if not _door_res.has(kk): _door_res[kk] = _glow(KEY_COLS[clampi(k, 0, 4)])
	return _door_res[kk]
func _build_doors(i: int) -> void:
	if _doors_built == i or not _door_specs.has(i): return
	for g0 in gates:
		if is_instance_valid(g0["node"]): (g0["node"] as Node).queue_free()
		for x in g0.get("extra", []): if is_instance_valid(x): (x as Node).queue_free()
	kp_gate = {}
	if is_instance_valid(_kp_panel): _kp_panel.queue_free()
	gates = []
	_doors_built = i
	var sp: Dictionary = _door_specs[i]
	var y0: float = sp["y0"]; var wh: float = sp["wh"]; var tag: String = sp["tag"]
	if not _door_res.has("mats"): _door_res_of(1.0, wh)
	var mats: Array = _door_res["mats"]
	for d in sp["doors"]:
		var wide := float(d["w"]) + 1.2
		var res: Array = _door_res_of(wide, wh)
		var g := Node3D.new()
		g.name = "Gate%s_%d" % [tag, gates.size()]
		g.position = Vector3(float(d["x"]), y0, float(d["z"]))
		g.rotation.y = -deg_to_rad(float(d["yaw"]))     # yaw: the way you walk through, clockwise from the front (-Z)
		world.add_child(g)
		var leaves := []
		for sgn in [-1.0, 1.0]:
			var leaf := MeshInstance3D.new()
			leaf.mesh = res[0]
			leaf.material_override = mats[0]
			leaf.position = Vector3(sgn * wide * 0.25, DOOR_H * 0.5, 0)
			g.add_child(leaf)
			var stripe := MeshInstance3D.new()
			stripe.mesh = res[1]
			stripe.material_override = _key_glow(int(d.get("key", 0)))
			stripe.position.y = -1.0
			leaf.add_child(stripe)
			leaves.append(leaf)
		var head := MeshInstance3D.new()
		head.mesh = res[2]
		head.material_override = mats[1]
		head.position.y = DOOR_H + (wh - DOOR_H) * 0.5
		g.add_child(head)
		var gb := StaticBody3D.new()
		var gcs := CollisionShape3D.new()
		gcs.shape = res[3]
		gcs.position.y = DOOR_H * 0.5
		gb.add_child(gcs)
		g.add_child(gb)
		var gk := int(d.get("key", 0)) if carded() else 0
		var gate := {"node": g, "pos": g.position, "level": i, "a": leaves[0], "b": leaves[1], "shape": gcs, "wide": wide, "k": 0.0, "open": false, "key": gk}
		if gk > 0: _keypad_spot(g, gate, wide, gk)
		gates.append(gate)

func _show_level() -> void:
	_build_doors(level_i)
	var lv := level()
	_top.text = "%s  ·  %s %s  ·  graybox  ·  %s" % [str(data["name"]).to_upper(), str(lv["id"]), str(lv["name"]),
		"DESIGNED ADDITION (not on the blueprint)" if bool(lv["proposed"]) else "rooms from the blueprint concept"]
	var mp := DIR + str(lv["map"])
	if ResourceLoader.exists(mp):
		if not _maps.has(mp): _maps[mp] = load(mp)
		minimap.texture = _maps[mp]

func close() -> void:
	left.emit()
	queue_free()

## The pad on the deck above (dir -1) or below (dir +1) in the same shaft, or {}.
func lift_stop(pad: Dictionary, dir: int) -> Dictionary:
	# (a shaft may pass a deck without stopping: the next deck this shaft serves in that direction)
	var best := {}
	for p in lift_pads:
		var dl: int = (int(p["level"]) - int(pad["level"])) * dir
		if dl >= 1 and (p["xz"] as Vector2).distance_to(pad["xz"]) < 0.5 and (best.is_empty() or dl < (int(best["level"]) - int(pad["level"])) * dir): best = p
	return best

func ride(dir: int) -> bool:
	if at_lift.is_empty(): return false
	var to := lift_stop(at_lift, dir)
	if to.is_empty(): return false
	if carded() and str(data["levels"][int(to["level"])]["id"]) == "D5" and cards < 3:   # v13.169: the main lift takes you to COMMAND with the RED card
		toast("COMMAND DECK · the lift needs the RED card", 2.5)
		return false
	body.global_position = (to["pos"] as Vector3) + Vector3(0, 0.1, 0)
	body.velocity = Vector3.ZERO
	level_i = int(to["level"])
	_show_level()
	if is_instance_valid(_fade):
		_fade.color = Color(0, 0, 0, 1)
		create_tween().tween_property(_fade, "color", Color(0, 0, 0, 0), 0.45)
	return true

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var pressed: bool = ev.pressed
		var idx: int = ev.index if ev is InputEventScreenTouch else 0
		var left_side: bool = ev.position.x < size.x * 0.5
		if pressed and tap_computer(ev.position): return
		if pressed:
			if left_side and _stick_id == -1: _stick_id = idx; _stick_from = ev.position
			elif not left_side and _look_id == -1: _look_id = idx; _look_last = ev.position
		else:
			if idx == _stick_id: _stick_id = -1; move_override = Vector2.ZERO
			if idx == _look_id: _look_id = -1
	elif ev is InputEventScreenDrag or ev is InputEventMouseMotion:
		var idx2: int = ev.index if ev is InputEventScreenDrag else (_stick_id if _stick_id != -1 else _look_id)
		if idx2 == _stick_id and _stick_id != -1:
			var d: Vector2 = (ev.position - _stick_from) / 70.0
			move_override = Vector2(clampf(d.x, -1, 1), clampf(-d.y, -1, 1))
		elif idx2 == _look_id and _look_id != -1:
			look(ev.position - _look_last)
			_look_last = ev.position

func _physics_process(dt: float) -> void:
	if not is_instance_valid(body): return
	var v := move_override
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y -= 1
	if v.length() > 1.0: v = v.normalized()
	var sp := RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	var dir := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, -v.y)
	body.velocity.x = dir.x * sp
	body.velocity.z = dir.z * sp
	body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - GRAV * dt
	if dir.length() > 0.1: body.rotation.y = lerp_angle(body.rotation.y, atan2(-dir.x, -dir.z), clampf(dt * 12.0, 0.0, 1.0))
	else: body.rotation.y = lerp_angle(body.rotation.y, yaw, clampf(dt * 10.0, 0.0, 1.0))
	body.move_and_slide()
	_cam()
	var me := body.global_position
	# doors of this deck open as you come up to them
	for g in gates:
		if int(g["level"]) != level_i: continue
		var d := Vector2(me.x - (g["pos"] as Vector3).x, me.z - (g["pos"] as Vector3).z).length()
		var want: bool = d < float(g["wide"]) * 0.5 + 5.0
		if want and not may_pass(g):   # v13.169: a card door stays shut until you hold its card (or punched in its password)
			want = false
			if d < float(g["wide"]) * 0.5 + 3.0 and kp_gate.is_empty() and _toast_t <= 0.2: toast("%s DOOR · needs the %s card%s" % [KEY_WORD[int(g["key"])], KEY_WORD[int(g["key"])].to_lower(), " (or the password at the door computer)" if DOOR_CODES.has(int(g["key"])) else ""], 1.2)
		if want != bool(g["open"]):
			g["open"] = want
			(g["shape"] as CollisionShape3D).disabled = want
		var k: float = move_toward(float(g["k"]), 1.0 if want else 0.0, dt * 2.4)
		if k != float(g["k"]):
			g["k"] = k
			var w: float = float(g["wide"])
			(g["a"] as Node3D).position.x = -(w * 0.25 + k * w * 0.5)
			(g["b"] as Node3D).position.x = w * 0.25 + k * w * 0.5
	at_lift = {}
	for p in lift_pads:
		if int(p["level"]) == level_i and Vector2(me.x, me.z).distance_to(p["xz"]) < 4.5: at_lift = p
	_lift_box.visible = not at_lift.is_empty()
	if not at_lift.is_empty():
		for dir2 in [-1, 1]:
			var b: Button = _lift_box.get_node("Up" if dir2 == -1 else "Down")
			var to := lift_stop(at_lift, dir2)
			b.visible = not to.is_empty()
			if not to.is_empty():
				var tl: Dictionary = data["levels"][int(to["level"])]
				b.text = "%s  %s %s" % ["▲" if dir2 == -1 else "▼", str(tl["id"]), str(tl["name"])]
	room_now = room_at(me)
	_room.text = room_now if room_now != "" else "Concourse"
	if carded(): _cards_tick(me)
	service_now = service_of(room_now) if services_on else []
	_svc_btn.visible = not service_now.is_empty()
	if not service_now.is_empty(): _svc_btn.text = "OPEN  " + str(service_now[2])
	var ext := float(level().get("map_extent_m", data["extent_m"]))   # (a deck's map may be cropped to the station)
	dot.position = Vector2((me.x / ext + 0.5) * minimap.size.x, (me.z / ext + 0.5) * minimap.size.y) - dot.size * 0.5

# ---------------------------------------------------------------- v13.169 the cards (the five-deck plans)
## Owner: "do the card locks ... tap the computer screen or step on the pressure pad to enter the password ... moving
## off takes you off the menu ... a wrong one tells you ... when you get the keys Aurora says good job". A plan from
## tools/trace/station_to_int.py (it has a "chain") has card doors: YELLOW 1, ORANGE 2, RED 3, PURPLE 4. A card lies in
## its room (walk in: it's yours); a higher card opens the lower doors too. Every card door has a floor pad and a
## computer beside it on the way side: stand on the pad, or tap the computer and walk up to it, and the keypad comes up.
const KEY_WORD := ["OPEN", "YELLOW", "ORANGE", "RED", "PURPLE"]
const KEY_COLS2 := [Color(0.25, 1.0, 0.4), Color(1.0, 0.9, 0.2), Color(1.0, 0.55, 0.1), Color(1.0, 0.22, 0.2), Color(0.8, 0.3, 0.9)]
const DOOR_CODES := {1: true, 2: true, 3: true}   # the levels a password opens (the owner's codes, Data.DOOR_MASTER); PURPLE: the card only
const PAD_R := 1.6           # m: standing on the pad
const COMPUTER_REACH := 4.5  # m: near enough to the tapped computer
var cards := 0               # the highest card you hold
var codes_ok := {}           # gate key (its position) -> the password was right
var objective_done := false
var kp_gate := {}            # the gate the keypad is up for ({} = none)
var kp_target: Node3D = null # the computer you tapped
var kp_used := {}            # answered / closed: not again until you step away
var kp_code := ""
var kp_wrong := 0            # (tests)
var _kp_panel: PanelContainer
var _toast: Label
var _toast_t := 0.0
var _evee: PanelContainer
var _evee_t := 0.0
var evee_said: Array = []    # (tests) what Aurora said

func carded() -> bool: return data.has("chain")
func _gkey(g: Dictionary) -> String: return "%d_%.1f_%.1f" % [int(g["level"]), (g["pos"] as Vector3).x, (g["pos"] as Vector3).z]
func may_pass(g: Dictionary) -> bool:
	var k := int(g.get("key", 0))
	return k <= 0 or cards >= k or codes_ok.has(_gkey(g))

## The pad and the computer by a card door, on the side you come from (the way).
func _keypad_spot(g: Node3D, gate: Dictionary, wide: float, k: int) -> void:
	var fwd := -g.global_basis.z     # the way you walk through (from the way into the room)
	var side := g.global_basis.x
	var pad := MeshInstance3D.new()
	pad.name = "KeypadPad"
	var pm := CylinderMesh.new()
	pm.top_radius = PAD_R; pm.bottom_radius = PAD_R; pm.height = 0.08
	pad.mesh = pm
	pad.material_override = _glow(KEY_COLS2[k])
	world.add_child(pad)
	pad.global_position = g.global_position - fwd * 3.2 + side * (wide * 0.5 + 1.6) + Vector3(0, 0.05, 0)
	var post := MeshInstance3D.new()
	post.name = "DoorComputer"
	var bm := BoxMesh.new(); bm.size = Vector3(1.0, 1.6, 0.35)
	post.mesh = bm
	post.material_override = _mat(Color(0.18, 0.22, 0.28), 0.25)
	var scr := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(0.8, 0.55, 0.05)
	scr.mesh = sm
	scr.material_override = _glow(KEY_COLS2[k])
	scr.position = Vector3(0, 0.35, -0.2)
	post.add_child(scr)
	world.add_child(post)
	post.global_position = g.global_position - fwd * 0.9 + side * (wide * 0.5 + 1.0) + Vector3(0, 1.2, 0)
	post.look_at(post.global_position - fwd, Vector3.UP)
	gate["pad"] = pad.global_position
	gate["computer"] = post
	gate["extra"] = [pad, post]

## A tap on a door computer on screen picks it (true = the tap was on one).
func tap_computer(at: Vector2) -> bool:
	if not carded() or not is_instance_valid(cam): return false
	var best: Node3D = null
	var bd := 80.0
	for g in gates:
		if int(g["level"]) != level_i or may_pass(g) or not g.has("computer"): continue
		var c: Node3D = g["computer"]
		if not is_instance_valid(c) or cam.is_position_behind(c.global_position) or c.global_position.distance_to(body.global_position) > 30.0: continue
		var dd := cam.unproject_position(c.global_position).distance_to(at)
		if dd < bd: bd = dd; best = c
	if best == null: return false
	kp_target = best
	if best.global_position.distance_to(body.global_position) > COMPUTER_REACH: toast("DOOR COMPUTER · walk up to it", 2.0)
	return true

func _cards_tick(me: Vector3) -> void:
	# a card in the room you walked into
	for r in level()["rooms"]:
		if str(r["name"]) != room_now: continue
		var ck := int(r.get("card", 0))
		if ck > cards:
			cards = ck
			Sfx.play("pickup", -4.0)
			toast("%s CARD TAKEN · level %d access" % [KEY_WORD[ck], ck], 3.0)
			evee("Good job! Now you've got the level %d access key, the %s card. The %s doors open for you." % [ck, KEY_WORD[ck].to_lower(), KEY_WORD[ck].to_lower()])
		if bool(r.get("objective", false)) and not objective_done:
			objective_done = true
			Sfx.play("pickup", -2.0, 0.8)
			toast("OBJECTIVE · %s reached" % str(r["name"]).to_upper(), 4.0)
			evee("You made it to the %s. That's the job done here." % str(r["name"]))
	# the keypad: on a pad, or near the computer you tapped
	var on := {}
	for g in gates:
		if int(g["level"]) != level_i or may_pass(g) or not g.has("pad"): continue
		if Vector2(me.x - (g["pad"] as Vector3).x, me.z - (g["pad"] as Vector3).z).length() < PAD_R: on = g
		elif kp_target != null and g.get("computer") == kp_target and kp_target.global_position.distance_to(me) < COMPUTER_REACH: on = g
	if on.is_empty():
		kp_used = {}
		if not kp_gate.is_empty(): keypad_close(false)
		if kp_target != null and is_instance_valid(kp_target) and kp_target.global_position.distance_to(me) > 30.0: kp_target = null
	elif kp_gate.is_empty() and not kp_used.has(_gkey(on)):
		_keypad_open(on)
	elif not kp_gate.is_empty() and _gkey(kp_gate) != _gkey(on):
		keypad_close(false)
	if _toast_t > 0.0:
		_toast_t -= get_physics_process_delta_time()
		if _toast_t <= 0.0: _toast.visible = false
	if _evee_t > 0.0:
		_evee_t -= get_physics_process_delta_time()
		if _evee_t <= 0.0: _evee.visible = false

func toast(t: String, sec := 2.0) -> void:
	if not is_instance_valid(_toast):
		_toast = Label.new()
		_toast.name = "Toast"
		_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_toast.position = Vector2(-400, 210)
		_toast.custom_minimum_size = Vector2(800, 0)
		_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast.add_theme_font_size_override("font_size", 24)
		_toast.add_theme_constant_override("outline_size", 8)
		_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		_toast.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		add_child(_toast)
	_toast.text = t
	_toast.visible = true
	_toast_t = sec

## Aurora, on the comms (her face and the line), for a few seconds.
func evee(line: String) -> void:
	evee_said.append(line)
	if not is_instance_valid(_evee):
		_evee = PanelContainer.new()
		_evee.name = "Aurora"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.06, 0.1, 0.9)
		sb.border_color = Color(1.0, 0.82, 0.25)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		_evee.add_theme_stylebox_override("panel", sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		_evee.add_child(hb)
		var face := TextureRect.new()
		face.custom_minimum_size = Vector2(84, 84)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if ResourceLoader.exists("res://assets/portraits/evee_normal.png"): face.texture = load("res://assets/portraits/evee_normal.png")
		hb.add_child(face)
		var lb := Label.new()
		lb.name = "Line"
		lb.custom_minimum_size = Vector2(440, 0)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 19)
		hb.add_child(lb)
		_evee.position = Vector2(20, 90)
		add_child(_evee)
	(_evee.find_child("Line", true, false) as Label).text = "AURORA: " + line
	_evee.visible = true
	_evee_t = 6.0

func _keypad_open(g: Dictionary) -> void:
	kp_gate = g
	kp_code = ""
	var k := int(g["key"])
	if is_instance_valid(_kp_panel): _kp_panel.queue_free()
	_kp_panel = PanelContainer.new()
	_kp_panel.name = "Keypad"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.1, 0.94)
	sb.border_color = KEY_COLS2[k]
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	_kp_panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	_kp_panel.add_child(v)
	var title := Label.new()
	title.text = "%s DOOR · PUNCH IN THE PASSWORD" % KEY_WORD[k] if DOOR_CODES.has(k) else "%s DOOR · CARD ONLY" % KEY_WORD[k]
	title.add_theme_font_size_override("font_size", 16)
	v.add_child(title)
	var disp := Label.new()
	disp.name = "Display"
	disp.text = "_ _ _ _"
	disp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disp.add_theme_font_size_override("font_size", 32)
	v.add_child(disp)
	var gr := GridContainer.new()
	gr.columns = 3
	v.add_child(gr)
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "OK"]:
		var b := Button.new()
		b.name = "Key_" + key
		b.text = key
		b.custom_minimum_size = Vector2(72, 52)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(keypad_press.bind(key))
		gr.add_child(b)
	var cb := Button.new()
	cb.name = "KeypadClose"
	cb.text = "CLOSE"
	cb.custom_minimum_size = Vector2(0, 44)
	cb.pressed.connect(keypad_close.bind(true))
	v.add_child(cb)
	add_child(_kp_panel)
	_kp_panel.set_anchors_preset(Control.PRESET_CENTER)
	_kp_panel.position = Vector2(size.x * 0.5 - 125.0, size.y * 0.5 - 220.0)

func keypad_press(key: String) -> void:
	if kp_gate.is_empty(): return
	Sfx.play("button", -10.0)
	if key == "CLR": kp_code = ""
	elif key == "OK":
		keypad_enter(kp_code)
		return
	elif kp_code.length() < 4: kp_code += key
	_kp_show("")

func _kp_show(msg: String) -> void:
	if not is_instance_valid(_kp_panel): return
	var disp := _kp_panel.find_child("Display", true, false) as Label
	var shown := ""
	for i in 4: shown += ("*" if i < kp_code.length() else "_") + (" " if i < 3 else "")
	if disp: disp.text = msg if msg != "" else shown

## The password typed: right, the door opens for good; wrong, it says so and stays up to try again.
func keypad_enter(code: String) -> bool:
	if kp_gate.is_empty(): return false
	var k := int(kp_gate["key"])
	kp_code = ""
	if DOOR_CODES.has(k) and code == str(Data.DOOR_MASTER.get(k, "")):
		codes_ok[_gkey(kp_gate)] = true
		Sfx.play("pickup", -6.0)
		toast("ACCESS GRANTED", 2.0)
		keypad_close(true)
		return true
	kp_wrong += 1
	Sfx.play("hull_hit", -8.0, 0.6)
	toast("WRONG PASSWORD · ACCESS DENIED", 2.0)
	_kp_show("WRONG")
	return false

func keypad_close(answered: bool) -> void:
	if answered and not kp_gate.is_empty(): kp_used[_gkey(kp_gate)] = true
	kp_gate = {}
	if is_instance_valid(_kp_panel): _kp_panel.queue_free()
	_kp_panel = null

## The room you are deepest inside on this deck ("" = a passage).
func room_at(p: Vector3) -> String:
	var best := ""
	var best_k := 1.0
	for r in level()["rooms"]:
		var kk := Vector2(p.x - float(r["x"]), p.z - float(r["z"])).length() / maxf(1.0, float(r["rad"]))
		if kk <= best_k:
			best_k = kk
			best = str(r["name"])
	return best

## Where a room's sign stands on a deck (tests).
func room_point(lid: String, nm: String) -> Vector3:
	var i := find_level(lid)
	for r in data["levels"][i]["rooms"]:
		if str(r["name"]) == nm: return Vector3(float(r["x"]), level_y(i), float(r["z"]))
	return Vector3.INF

## Put yourself on a deck at a point (tests and the lift).
func place(lid: String, at: Vector3) -> void:
	level_i = find_level(lid)
	body.global_position = Vector3(at.x, level_y(level_i) + 0.1, at.z)
	body.velocity = Vector3.ZERO
	_show_level()
