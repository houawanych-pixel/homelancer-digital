class_name Imp2Rooms
## v13.524 (owner, Dec 18: "we got to make the boarding ship itself. We had a map for it"): the Imperium Capital v2
## decks (traced from the owner's colour deck sheet, Dec 13) shown as the 163 kit rooms built in Blender
## (tools/kit/imperium_kit_room.py -> assets/ships/imperium_capital_v2/<deck>/<room>.glb). The engine plays the deck as
## box pieces (tools/trace/fleet_imperium_capital/decks_v2/to_board.py); each room's main piece carries its GLB, placed
## here in place of the bare panels. The GLBs come without pictures: the trim sheet, the floor tiles and the hazard
## stripes are put on here by material name. Each deck's rooms are their own pack (imp2_<deck>): a deck whose pack has
## not landed yet is played on its plain collision and dressed the moment the pack arrives.

const S := 170.0 / 32.0          # game units per plan metre (the decks' 32 m spacing = the engine's 170 u)
const TEX := "res://assets/ships/imperium_capital_v2/tex/"
const DECK_OF := {"u2_": "upper2", "u_": "upper", "l2_": "lower2", "l_": "lower"}

static var _mats := {}
static var _pending: Array = []    # [root, key, R] waiting for their deck's pack
static var _hooked := false
static var placed := 0             # (tests)
static var _solid = null           # v13.543: model name -> its big props' boxes (kit units), from solid_props.json
static var late_boxes: Array = []  # v13.543: [node, AABB] of props placed after the build (space folds them in)
static var _warm := {}             # v13.538: path -> the room's scene, loaded in the background while you fly there
static var _warm_q: Array = []     # paths asked for, not in yet
static var warmed := 0             # (tests)

## v13.538 (owner: "when I accept that mission it's going to take me a while to travel there; it needs to already be
## developing, so when I get there it's already built"): load a deck's room models on background threads, a few at a
## time, while you fly; place() then takes them from here instead of loading on the spot. Call warm_tick() each frame.
static func warm(deck: String) -> void:
	if not ResourceLoader.exists("res://assets/ships/imperium_capital_v2/manifest.json"): return
	var man = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ships/imperium_capital_v2/manifest.json"))
	if not (man is Dictionary): return
	for r in ((man as Dictionary).get("decks", {}) as Dictionary).get(deck, []):
		var path := "res://" + str((r as Dictionary).get("glb", ""))
		if _warm.has(path) or _warm_q.has(path) or not ResourceLoader.exists(path): continue
		_warm_q.append(path)

static func warm_tick() -> void:
	var asked := 0
	for path in _warm_q.duplicate():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if asked >= Data.IMP2_WARM_AT_ONCE: continue
			ResourceLoader.load_threaded_request(path)
			asked += 1
		elif st == ResourceLoader.THREAD_LOAD_LOADED:
			_warm[path] = ResourceLoader.load_threaded_get(path)
			_warm_q.erase(path)
			warmed += 1
		elif st == ResourceLoader.THREAD_LOAD_FAILED:
			_warm_q.erase(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: asked += 1
		if asked >= Data.IMP2_WARM_AT_ONCE: break

static func warm_done(deck: String) -> bool:
	for path in _warm_q:
		if str(path).find("/" + deck + "/") >= 0: return false
	return true

static func unwarm() -> void:
	_warm = {}
	_warm_q = []

static func deck_of(key: String) -> String:
	for p in ["u2_", "l2_", "u_", "l_"]:
		if key.begins_with(p): return DECK_OF[p]
	return "main"

static func pack_of(key: String) -> String:
	return "imp2_" + deck_of(key)

## where the GLB sits: its plan metres (x, up, z = aft) to the deck's game units
static func xform(R: Dictionary) -> Transform3D:
	var cz := float(Boarding.INFO.get("v2_cz", 0.0))
	return Transform3D(Basis.IDENTITY.scaled(Vector3(S, S, S)), Vector3(0.0, minf(float(R["y"][0]), float(R["y"][1])), -cz * S))

static func place(root: Node3D, key: String, R: Dictionary) -> void:
	var path := str(R["glb"])
	if not ResourceLoader.exists(path):
		_pending.append([root, key, R])
		if not _hooked:
			_hooked = true
			Packs.pack_ready.connect(_on_pack)
		Packs.request(pack_of(key))
		return
	var ps = _warm[path] if _warm.has(path) else load(path)   # v13.538: built while you flew there
	if not (ps is PackedScene): return
	var n: Node3D = (ps as PackedScene).instantiate()
	n.transform = xform(R)
	n.name = "Room_" + key
	n.set_meta("room", key)
	_dress(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):   # v13.541 (owner: "wall panels no good. Use this panels")
		var nm := str(mi.name).to_lower()
		if nm.begins_with("walls"):   # v13.542: his panel piece; v13.543: one panel floor to ceiling
			var wb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb() if (mi as Node3D).is_inside_tree() else n.transform * (mi as MeshInstance3D).get_aabb()
			var wh := Data.PILOT_CEIL_H if bool(R.get("low_ceil", false)) else wb.size.y
			(mi as MeshInstance3D).material_override = Boarding.piece_mat("wall" if bool(R.get("low_ceil", false)) else "wall_uv", maxf(wh, 6.0))
		elif nm.begins_with("doors"):   # v13.543 (owner: "don't we have door images?"): the hatch, one per door height
			var db: AABB = n.transform * (mi as MeshInstance3D).get_aabb()
			(mi as MeshInstance3D).material_override = _frame_mat()   # v13.557 (owner: doors "the color of the wall"): a dark frame round every doorway
		elif nm.begins_with("floor"): (mi as MeshInstance3D).material_override = Boarding.piece_mat("floor")   # v13.542 (owner: "the floor continually disappears": it was near-black tiles)
		elif (nm.begins_with("beams") or nm.begins_with("lights")) and bool(R.get("low_ceil", false)): (mi as Node3D).visible = false   # v13.551: the high ceiling's beams go with it
		elif nm.begins_with("ribs"): (mi as MeshInstance3D).material_override = _rib_mat()   # v13.566: hall ribs, gunmetal
		elif nm.begins_with("bridgewall"): (mi as MeshInstance3D).material_override = _art_mat(Data.BRIDGE_WALL, 0.35)   # v13.562: the owner's bridge art
		elif nm.begins_with("dome"): (mi as MeshInstance3D).material_override = _art_mat(Data.BRIDGE_CEIL, 0.6)
		elif nm.begins_with("carpet"): (mi as MeshInstance3D).material_override = _art_mat(Data.BRIDGE_FLOOR, 0.0)
		elif nm.begins_with("viewscreen"): (mi as MeshInstance3D).material_override = _view_mat()   # v13.560: the bridge's window on space
		elif nm.begins_with("beams"): (mi as MeshInstance3D).material_override = _beam_mat(false)   # v13.551: light grey metal, never a black bar
		elif nm.begins_with("lights"): (mi as MeshInstance3D).material_override = _beam_mat(true)
		elif nm.begins_with("ceiling"):
			if bool(R.get("low_ceil", false)): (mi as Node3D).visible = false   # (the people-height ceiling replaces it)
			else: (mi as MeshInstance3D).material_override = Boarding.piece_mat("ceiling")
	root.add_child(n)
	# v13.543 (owner: the reactor pillar "seems to be not an object, I'm able to walk through it"): the model's big
	# props are solid (worked out offline by tools: assets/ships/imperium_capital_v2/solid_props.json)
	if _solid == null:
		_solid = {}
		var sp := "res://assets/ships/imperium_capital_v2/solid_props.json"
		if FileAccess.file_exists(sp):
			var js = JSON.parse_string(FileAccess.get_file_as_string(sp))
			if js is Dictionary: _solid = js
	var gname := str(R["glb"]).get_file().get_basename()
	for b in (_solid as Dictionary).get(gname, []):
		var y0 := float(b[0][1]) - 30.0   # (run it below the deck: you're pushed out sideways, never down through the floor)
		var ab := AABB(Vector3(float(b[0][0]), y0, float(b[0][2])), Vector3(float(b[1][0]) - float(b[0][0]), float(b[1][1]) - y0, float(b[1][2]) - float(b[0][2])))
		late_boxes.append([n, ab])
	placed += 1

static func _on_pack(_name: String) -> void:
	var still: Array = []
	for it in _pending:
		var root = it[0]
		if not is_instance_valid(root): continue
		if not ResourceLoader.exists(str((it[2] as Dictionary)["glb"])):
			still.append(it)
			continue
		place(root, str(it[1]), it[2])
		var n := (root as Node3D).get_node_or_null("Room_" + str(it[1]))
		if n != null: n.set_meta("room", str(it[1]))
	_pending = still

static func reset() -> void:
	_pending = []

## the materials the GLBs name but carry no pictures for
static func _dress(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for si in m3.mesh.get_surface_count():
			var sm := m3.mesh.surface_get_material(si)
			if sm == null: continue
			var nm := sm.resource_name
			var rep := _mat(nm)
			if rep != null: m3.set_surface_override_material(si, rep)

static func _mat(nm: String) -> Material:
	if _mats.has(nm): return _mats[nm]
	var m: StandardMaterial3D = null
	match nm:
		"imperium_trim":
			m = StandardMaterial3D.new()
			if ResourceLoader.exists(TEX + "trim_color.jpg"): m.albedo_texture = load(TEX + "trim_color.jpg")
			if ResourceLoader.exists(TEX + "trim_normal.jpg"):
				m.normal_enabled = true
				m.normal_texture = load(TEX + "trim_normal.jpg")
			m.metallic = 0.55
			m.roughness = 0.42
		"floor_tiles":
			m = StandardMaterial3D.new()
			m.albedo_texture = _tiles()
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(1.0 / (2.0 * S), 1.0 / (2.0 * S), 1.0 / (2.0 * S))   # (one 2 m tile)
			m.metallic = 0.5
			m.roughness = 0.16
		"hazard":
			m = StandardMaterial3D.new()
			m.albedo_texture = _stripes()
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.9 / S, 0.9 / S, 0.9 / S)
			m.roughness = 0.4
		# v13.568 (owner: "once I pass the door I get a blackout, everything's black": the generator's huge base and column
		# were near-black shiny metal with white-hot bands; walking in, it filled the screen): the generator reads as a
		# machine: lit steel, a glowing amber column, bands that glow without burning out
		"gunmetal":
			m = StandardMaterial3D.new()
			m.albedo_color = Data.KIT_STEEL_COL
			m.metallic = 0.25
			m.roughness = 0.55
		"reactor_glass":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.75, 0.32, 0.08)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.45, 0.1)
			m.emission_energy_multiplier = Data.REACTOR_GLOW[0]
			m.roughness = 0.3
		"reactor_glow":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.75, 0.4)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.7, 0.35)
			m.emission_energy_multiplier = Data.REACTOR_GLOW[1]
	_mats[nm] = m
	return m

static func _tiles() -> ImageTexture:
	var im := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var mortar := x < 1 or y < 1
			var c := Color(0.11, 0.11, 0.12) if mortar else (Color(0.03, 0.03, 0.035) if ((x / 32) + (y / 32)) % 2 == 0 else Color(0.045, 0.045, 0.05))
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func _stripes() -> ImageTexture:
	var im := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			im.set_pixel(x, y, Color(0.85, 0.55, 0.02) if ((x + y) / 16) % 2 == 0 else Color(0.02, 0.02, 0.02))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static var _beam_mats := {}
## v13.551: the ceiling beams (pale metal that keeps a little light of its own) and the panels between (a soft glow)
static func _beam_mat(light: bool) -> Material:
	if not _beam_mats.has(light):
		var m := StandardMaterial3D.new()
		if light:
			m.albedo_color = Color(0.86, 0.92, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.8, 0.88, 1.0)
			m.emission_energy_multiplier = Data.CEIL_LIGHT_GLOW
		else:
			m.albedo_color = Data.CEIL_BEAM_COL
			m.albedo_texture = load(str(Data.PANEL_CEIL_ATLAS[0]))   # v13.551 (owner: "that gets paneled out"): his ceiling panels on the beams
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * Data.CEIL_BEAM_TEX_K
			m.metallic = 0.45
			m.roughness = 0.5
			m.emission_enabled = true
			m.emission = Data.CEIL_BEAM_COL * 0.6
			m.emission_energy_multiplier = 0.2
		_beam_mats[light] = m
	return _beam_mats[light]

static var _fmat: Material = null
static func _frame_mat() -> Material:
	if _fmat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Data.DOOR_FRAME_COL
		m.metallic = 0.6
		m.roughness = 0.4
		_fmat = m
	return _fmat

static var _vmat: Material = null
static func _view_mat() -> Material:
	if _vmat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = load(Data.BRIDGE_VIEW)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 160.0
		_vmat = m
	return _vmat

static var _arts := {}
## v13.562: a picture laid on a part by its own UV (the bridge's ring wall); glow > 0 lets its screens light up
static func _art_mat(path: String, glow: float) -> Material:
	if not _arts.has(path):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(path)
		m.roughness = 0.5
		m.metallic = 0.25
		if glow > 0.0:
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission_energy_multiplier = glow
		_arts[path] = m
	return _arts[path]

static var _ribm: Material = null
## v13.566 (docs/INTERIOR_STYLE_GUIDE.md): the hall ribs and wall-foot equipment: dark gunmetal that still reads in a dim hall
static func _rib_mat() -> Material:
	if _ribm == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Data.RIB_COL
		m.metallic = 0.65
		m.roughness = 0.42
		m.emission_enabled = true
		m.emission = Data.RIB_COL
		m.emission_energy_multiplier = 0.25
		_ribm = m
	return _ribm
