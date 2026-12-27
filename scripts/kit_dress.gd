class_name KitDress
## v13.398 (owner: our ship insides "look like a bunch of cardboard boxes put together"; "use Kenney's kit"):
## dresses one boarding room with the Kenney Space Station Kit (CC0, kenney.nl; assets/kit/kenney_station).
## The deck plan stays the truth: walls go exactly along the walls the ship map draws (Boarding.wall_runs),
## the old collision boxes stay, doors and keys are untouched. Only what you SEE changes:
##   floor tiles over the room, kit wall pieces stacked in rows up the wall, props along the walls by room type.
## Each piece type is one MultiMesh per room, drawn only near you (phones).

const DIR := "res://assets/kit/kenney_station/"

static var _cache := {}   # piece name -> [[Mesh, Transform3D (normalised to a 1 x 1 x 1 box at its own scale)], AABB]

## a kit piece's meshes, and its bounds
static func piece(name: String) -> Array:
	if _cache.has(name): return _cache[name]
	var out: Array = [[], AABB()]
	var ps = load(DIR + name + ".glb")
	if ps is PackedScene:
		var inst: Node = (ps as PackedScene).instantiate()
		var first := true
		var bb := AABB()
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var xf := Transform3D()
			var p: Node = mi
			while p != null and p != inst:   # (its transform inside the piece)
				if p is Node3D: xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var mesh: Mesh = mi.mesh.duplicate()   # (the kit ships fully metallic: with no reflections to show, it read black)
			for si in mesh.get_surface_count():
				var mt := mesh.surface_get_material(si)
				if mt is StandardMaterial3D:
					var m2 := (mt as StandardMaterial3D).duplicate() as StandardMaterial3D
					m2.metallic = Data.KIT_METALLIC
					m2.roughness = Data.KIT_ROUGH
					if name.begins_with("floor"):   # v13.399 (the Odyssey 2 look): a dark, shiny deck
						m2.albedo_color = m2.albedo_color * Data.ODY_FLOOR_DARK
						m2.albedo_color.a = 1.0
						m2.roughness = Data.ODY_FLOOR_ROUGH
						m2.metallic = Data.ODY_FLOOR_METAL
						_sheet_on(m2, skin() + "_floor" if skin() != "grime" else "floor", Data.FLOOR_SHEET_M * (2.0 if skin() != "grime" else 1.0), Color(1, 1, 1) if skin() != "grime" else Data.FLOOR_TINT)   # v13.403: the owner's deck plates
					elif name.begins_with("wall"):   # clean white panels
						m2.albedo_color = m2.albedo_color.lerp(Color.WHITE, Data.ODY_WALL_WHITE)
						m2.roughness = Data.ODY_WALL_ROUGH
					mesh.surface_set_material(si, m2)
			(out[0] as Array).append([mesh, xf])
			var b := xf * mi.mesh.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		out[1] = bb
		inst.free()
	_cache[name] = out
	return out

## per room: piece name -> Array[Transform3D] (each places the piece's unit box)
static func _put(bag: Dictionary, name: String, xf: Transform3D) -> void:
	if not bag.has(name): bag[name] = []
	(bag[name] as Array).append(xf)

## a transform that fits piece `name` into a box size (w along +x, h up, d along +z) at `at`, turned `yaw`
static func _fit(name: String, at: Vector3, yaw: float, size: Vector3) -> Transform3D:
	var bb: AABB = piece(name)[1]
	var s := Vector3(size.x / maxf(bb.size.x, 0.001), size.y / maxf(bb.size.y, 0.001), size.z / maxf(bb.size.z, 0.001))
	var centre := Vector3(bb.position.x + bb.size.x * 0.5, bb.position.y, bb.position.z + bb.size.z * 0.5)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(s)
	return Transform3D(basis, at - basis * centre)

## the same, keeping the piece's own proportions (props): `w` = its width along x
static func _fit_k(name: String, at: Vector3, yaw: float, w: float) -> Transform3D:
	var bb: AABB = piece(name)[1]
	var k := w / maxf(bb.size.x, 0.001)
	return _fit(name, at, yaw, bb.size * k)

const PROPS := {
	"command": ["computer-system", "computer-wide", "table-display", "display-wall-wide", "computer-screen"],
	"quarters": ["bed-single-cover", "bed-double-cover", "container-tall", "desk_computer"],
	"cargo": ["container", "container-wide", "container-tall", "barrels", "container-flat"],
	"engine": ["machine_generatorLarge", "machine_barrelLarge", "machine_generator", "machine_wireless", "barrels"],
	"medical": ["bed-single", "table-display-small", "computer", "container-tall"],
	"mess": ["table-large", "table", "chair-cushion", "computer-screen"],
	"armory": ["container-wide", "container-tall", "computer", "barrels"],
	"hangar": ["container-wide", "machine_generator", "container", "barrels", "container-flat"],
	"other": ["computer-system", "container", "machine_generator", "computer-wide", "barrels"],
}

static func room_type(label: String) -> String:
	var l := label.to_lower()
	for pair in [["bridge", "command"], ["cic", "command"], ["sensor", "command"], ["briefing", "command"], ["weapon control", "command"], ["command", "command"],
			["quarter", "quarters"], ["barrack", "quarters"], ["bunk", "quarters"], ["cargo", "cargo"], ["hold", "cargo"], ["store", "cargo"], ["locker", "armory"],
			["engineer", "engine"], ["reactor", "engine"], ["engine", "engine"], ["coolant", "engine"], ["power", "engine"], ["med", "medical"],
			["galley", "mess"], ["mess", "mess"], ["armory", "armory"], ["hangar", "hangar"], ["vehicle", "hangar"], ["bay", "hangar"]]:
		if l.contains(pair[0]): return pair[1]
	return "other"

static func dress(root: Node3D, boxes: Array, k: String, R: Dictionary, dl: Array) -> void:
	var pilot: bool = str(R.get("kind", "")) == "pilot"
	var hall: bool = R.has("flow")
	var T: float = Data.KIT_TILE_PILOT if pilot else Data.KIT_TILE_MECH
	var h: float = R["h"]
	var sloped: bool = absf(float(R["y"][0]) - float(R["y"][1])) > 0.5
	var bag := {}
	var ol := Boarding.outline_of(R)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(k)
	# --- the floor: big kit tiles over the room (the old deck stays under them, so the outline's edges are never open)
	if not sloped and not (skin() == "imperial" and not pilot):   # (v13.410: a mech-size Imperial deck shows the owner's own deck sheet, no kit tiles over it)
		var F: float = T * Data.KIT_FLOOR_K
		var r: Array = R["r"]
		var y0: float = minf(float(R["y"][0]), float(R["y"][1]))
		var nx := int(floor((float(r[1]) - float(r[0])) / F))
		var nz := int(floor((float(r[3]) - float(r[2])) / F))
		var ox: float = (float(r[0]) + float(r[1])) * 0.5 - nx * F * 0.5
		var oz: float = (float(r[2]) + float(r[3])) * 0.5 - nz * F * 0.5
		for ix in nx:
			for iz in nz:
				var c := Vector2(ox + (ix + 0.5) * F, oz + (iz + 0.5) * F)
				var inside := true
				for q in [Vector2(-0.48, -0.48), Vector2(0.48, -0.48), Vector2(0.48, 0.48), Vector2(-0.48, 0.48)]:
					if not Geometry2D.is_point_in_polygon(c + q * F, ol): inside = false
				if not inside: continue
				var nm := "floor-panel" if hall else ("floor-detail" if rnd.randf() < 0.12 else ("floor-panel" if (ix + iz) % 3 == 0 else "floor"))
				_put(bag, nm, _fit(nm, Vector3(c.x, y0 - 0.05, c.y), PI * 0.5 * (rnd.randi() % 4) if nm != "floor-panel" else (0.0 if absf(float(r[1]) - float(r[0])) < absf(float(r[3]) - float(r[2])) else PI * 0.5), Vector3(F, 0.6, F)))
	# --- the walls: kit pieces along the map's own wall lines, in rows up to the roof
	var rows := maxi(1, int(round(h / T)))
	var rh: float = h / rows
	var D: float = T * (Data.KIT_HALL_DEPTH_K if hall else Data.KIT_WALL_DEPTH_K)
	if Data.PROFILE_WALLS: D = T * (Data.PROFILE_DEPTH_HALL if hall else Data.PROFILE_DEPTH)
	var runs := Boarding.wall_runs(R, dl)
	if Data.PROFILE_WALLS: _profile_walls(root, k, R, runs, T, D, h, ol)
	if pilot and Data.SYN_PIPES: _pipes(root, k, R, runs, T, D, h, ol, hall)   # v13.404: the Syndrome look in pilot spaces
	var gi := 0
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var L := a.distance_to(b)
		var n := maxi(1, int(round(L / T)))
		var w := L / n
		var dir := (b - a) / L
		var nrm := Vector2(-dir.y, dir.x)   # (which side is the room?)
		var mid := (a + b) * 0.5
		if not Geometry2D.is_point_in_polygon(mid + nrm * 2.0, ol): nrm = -nrm
		var yaw := atan2(nrm.x, nrm.y)   # the piece's +z (its face) toward the room
		for i in n:
			if Data.PROFILE_WALLS: break   # (v13.399: the extruded walls instead of the kit's wall pieces)
			var p := a + dir * w * (i + 0.5)
			var fy := Boarding.floor_of(k, p.x, p.y)
			gi += 1
			for row in rows:
				var nm := "wall"
				if row == 0:
					if hall: nm = "wall-pillar" if i % 4 == 0 else "wall-detail"
					elif i % 5 == 2: nm = "wall-switch"
					elif i % 4 == 0: nm = "wall-pillar"
					elif rnd.randf() < 0.25: nm = "wall-detail"
				elif row == rows - 1 and rows > 1: nm = "wall-pillar" if i % 4 == 0 else "wall"
				elif not hall and i % 3 == 1: nm = "wall-window-frame"
				_put(bag, nm, _fit(nm, Vector3(p.x, fy + row * rh, p.y), yaw, Vector3(w, rh, D)))
		# --- props along this wall, facing into the room (rooms only: halls stay clear for the mech)
		if hall or L < T * 2.5 or not Data.KIT_PROPS: continue
		var list: Array = PROPS[room_type(str(R.get("label", "")))]
		var clear: float = T * Data.KIT_DOOR_CLEAR_K
		var step := T * Data.KIT_PROP_EVERY
		var m := int(floor((L - clear * 2.0) / step))
		for j in maxi(0, m + 1):
			var s := clear + j * step + rnd.randf_range(-0.2, 0.2) * T
			if s < clear or s > L - clear: continue
			var nm: String = list[rnd.randi() % list.size()]
			var bb: AABB = piece(nm)[1]
			var pw: float = T * (1.2 if pilot else Data.KIT_PROP_W)
			var kk := pw / maxf(bb.size.x, 0.001)
			var depth := bb.size.z * kk
			var hgt := bb.size.y * kk
			if hgt > h * 0.8: continue
			var p := a + dir * s + nrm * (D * 0.5 + depth * 0.5 + 0.3)
			var fy := Boarding.floor_of(k, p.x, p.y)
			if not Geometry2D.is_point_in_polygon(p + nrm * depth * 0.5, ol): continue
			_put(bag, nm, _fit_k(nm, Vector3(p.x, fy, p.y), yaw, pw))
			if not pilot and hgt > 4.0:   # (big props are solid for the mech)
				var hx := absf(dir.x) * pw * 0.5 + absf(nrm.x) * depth * 0.5
				var hz := absf(dir.y) * pw * 0.5 + absf(nrm.y) * depth * 0.5
				boxes.append([root, AABB(Vector3(p.x - hx, fy, p.y - hz), Vector3(hx * 2.0, hgt, hz * 2.0))])
	# --- islands out on the floor of a big room (owner: "big rooms ... no good design work"): consoles, crates, machines
	#     in clusters on a grid, aisles of several tiles between them and the doorways kept clear
	var r2: Array = R["r"]
	var gx: float = T * Data.KIT_ISLAND_EVERY
	if Data.KIT_PROPS and not hall and float(r2[1]) - float(r2[0]) > gx * 1.6 and float(r2[3]) - float(r2[2]) > gx * 1.6:
		var list2: Array = PROPS[room_type(str(R.get("label", "")))]
		var nx2 := int(floor((float(r2[1]) - float(r2[0])) / gx))
		var nz2 := int(floor((float(r2[3]) - float(r2[2])) / gx))
		var ox2: float = (float(r2[0]) + float(r2[1])) * 0.5 - (nx2 - 1) * gx * 0.5
		var oz2: float = (float(r2[2]) + float(r2[3])) * 0.5 - (nz2 - 1) * gx * 0.5
		var mids: Array = []
		for d in dl:
			var dm := (float(d["lo"]) + float(d["hi"])) * 0.5
			mids.append(Vector2(float(d["at"]), dm) if str(d["axis"]) == "x" else Vector2(dm, float(d["at"])))
		for ix in nx2:
			for iz in nz2:
				var c := Vector2(ox2 + ix * gx, oz2 + iz * gx)
				var ok := true
				for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					if not Geometry2D.is_point_in_polygon(c + q * T * Data.KIT_ISLAND_WALL, ol): ok = false
				for dm in mids:
					if c.distance_to(dm) < T * Data.KIT_ISLAND_DOOR: ok = false
				if not ok or rnd.randf() < 0.2: continue
				var nm: String = list2[rnd.randi() % list2.size()]
				var pw: float = T * Data.KIT_ISLAND_W
				var bb: AABB = piece(nm)[1]
				var kk := pw / maxf(bb.size.x, 0.001)
				var hgt := bb.size.y * kk
				var dep := bb.size.z * kk
				if hgt > h * 0.85: continue
				var yaw0 := PI * 0.5 * (rnd.randi() % 4)
				var fy := Boarding.floor_of(k, c.x, c.y)
				# a back-to-back pair (the second faces the other way), so a cluster reads as a station, not a lone box
				for side in [-1.0, 1.0]:
					var off: Vector2 = Vector2(sin(yaw0), cos(yaw0)) * (dep * 0.5 + 0.2) * float(side)
					_put(bag, nm, _fit_k(nm, Vector3(c.x + off.x, fy, c.y + off.y), yaw0 + (0.0 if float(side) > 0.0 else PI), pw))
				if not pilot and hgt > 4.0:
					var ext := maxf(pw, dep * 2.0 + 0.4) * 0.5
					boxes.append([root, AABB(Vector3(c.x - ext, fy, c.y - ext), Vector3(ext * 2.0, hgt, ext * 2.0))])
	_odyssey(root, k, R, dl, runs, T, D, h, hall, pilot, sloped)
	# --- one MultiMesh per piece mesh
	var view: float = Data.KIT_VIEW_PILOT if pilot else Data.KIT_VIEW_MECH
	var c3 := Vector3((float(R["r"][0]) + float(R["r"][1])) * 0.5, float(R["y"][0]), (float(R["r"][2]) + float(R["r"][3])) * 0.5)
	for nm in bag:
		var xs: Array = bag[nm]
		for part in (piece(nm)[0] as Array):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xs.size()
			for i in xs.size():
				var xf: Transform3D = xs[i] * (part[1] as Transform3D)
				xf.origin -= c3
				mm.set_instance_transform(i, xf)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = c3
			mmi.name = "kit_" + nm
			mmi.visibility_range_end = view + maxf(float(R["r"][1]) - float(R["r"][0]), float(R["r"][3]) - float(R["r"][2])) * 0.5
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.set_meta("kit", true)
			root.add_child(mmi)


## v13.399 (owner: "that purple don't look like no space station ... Odyssey 2 does"): the Odyssey 2 hall's look on the
## kit decks: glowing strips down the floor along every wall and along the ceiling, light bars across the roof,
## yellow-and-black striped frames on every doorway with a light over it. Plain boxes with shared glow materials:
## the level merge folds them into a handful of meshes (no big model like the Odyssey 2's own 4 MB file).
static var _mats := {}
## v13.406 (owner: "Unity should look more like this" - his clean white and blue sheets; the grimy ones are "like a
## facility ... a scary one"): the faction of the ship being built picks its skin (Data.SHIP_SKIN). "grime" = the
## Syndrome-style sheets, "clean" = the white-and-blue ones.
static var FACTION := ""
static func skin() -> String:
	return str(Data.SHIP_SKIN.get(FACTION.to_lower(), Data.SHIP_SKIN_DEFAULT))
static func mat(kind: String) -> StandardMaterial3D:
	var ck := kind + "|" + skin()
	if _mats.has(ck): return _mats[ck]
	var clean := skin() != "grime"   # (v13.408: any bright skin: clean or imperial)
	var sp: String = skin() + "_" if skin() != "grime" else ""
	var m := StandardMaterial3D.new()
	match kind:
		"glow":
			m.albedo_color = Data.ODY_GLOW
			m.emission_enabled = true
			m.emission = Data.ODY_GLOW
			m.emission_energy_multiplier = Data.ODY_GLOW_ENERGY
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"dim":
			m.albedo_color = Data.CLEAN_LAMP if clean else Data.SYN_DIM
			m.emission_enabled = true
			m.emission = Data.CLEAN_LAMP if clean else Data.SYN_DIM
			m.emission_energy_multiplier = Data.SYN_DIM_ENERGY
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"pipe":
			m.albedo_color = Data.SYN_PIPE
			m.metallic = 0.7
			m.roughness = 0.35
		"pipe2":
			m.albedo_color = Data.SYN_PIPE2
			m.metallic = 0.8
			m.roughness = 0.3
		"clamp":
			m.albedo_color = Data.SYN_CLAMP
			m.metallic = 0.5
			m.roughness = 0.5
		"syn_wall":
			m.albedo_texture = load("res://assets/kit/walls/%s.jpg" % (sp + "wall" if clean else "syn_wall"))
			m.albedo_color = Color(1, 1, 1) if clean else Data.SYN_WALL_TINT
			m.roughness = 0.6
			m.metallic = 0.3
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"syn_ceil":
			_sheet_on(m, sp + "ceiling" if clean else "syn_ceiling", 12.0, Color(1, 1, 1) if clean else Color(0.85, 0.85, 0.85))
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"syn_floor":
			_sheet_on(m, sp + "floor" if clean else "syn_floor", 10.0, Color(1, 1, 1) if clean else Color(0.9, 0.88, 0.85))
			m.roughness = 0.5
			m.metallic = 0.4
		"glass":
			m.albedo_color = Data.SYN_GLASS
			m.emission_enabled = true
			m.emission = Data.SYN_GLASS
			m.emission_energy_multiplier = 0.35
			m.metallic = 0.9
			m.roughness = 0.08
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"frame":
			m.albedo_color = Data.FRAME_CLEAN if clean else Data.FRAME_GRIME
			m.metallic = 0.6
			m.roughness = 0.35
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"red":
			m.albedo_color = Color(1.0, 0.15, 0.1)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.15, 0.1)
			m.emission_energy_multiplier = 2.5
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"warm":
			m.albedo_color = Data.ODY_WARM
			m.emission_enabled = true
			m.emission = Data.ODY_WARM
			m.emission_energy_multiplier = Data.ODY_GLOW_ENERGY
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"hazard":
			var S := 64
			var img := Image.create(S, S, true, Image.FORMAT_RGB8)
			for y in S:
				for x in S:
					img.set_pixel(x, y, Color(0.95, 0.72, 0.08) if ((x + y) / 16) % 2 == 0 else Color(0.06, 0.06, 0.07))
			img.generate_mipmaps()
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE / Data.ODY_HAZARD_M
			m.roughness = 0.5
		"deck_mech":   # v13.410: the owner's mech-size Imperial deck (pad frames, grates, plates), four tiles as one sheet
			m.roughness = 0.5
			m.metallic = 0.3
			_sheet_on(m, "imperial_mech_floor", Data.IMPERIAL_MECH_TILE * 2.0, Color(1, 1, 1))
		"ceil_mech":
			m.roughness = 0.6
			_sheet_on(m, "imperial_mech_ceiling", Data.IMPERIAL_MECH_TILE * 2.0, Color(1, 1, 1))
		"deck":
			m.albedo_color = Data.ODY_DECK
			m.roughness = Data.ODY_FLOOR_ROUGH
			m.metallic = Data.ODY_FLOOR_METAL
			_sheet_on(m, sp + "floor" if clean else "floor", Data.FLOOR_SHEET_M * (2.0 if clean else 1.0), Color(1, 1, 1) if clean else Data.FLOOR_TINT)   # v13.403
		"ceil":
			m.albedo_color = Data.ODY_CEIL
			m.roughness = 0.6
			_sheet_on(m, sp + "ceiling" if clean else "ceiling", Data.CEIL_SHEET_M * (3.0 if clean else 1.0), Color(1, 1, 1) if clean else Data.CEIL_TINT)   # v13.403: dark panelled roof, not a white sheet
		"panel", "rib":   # the extruded wall: white panels with dark seams a tile apart (the ribs a darker grey)
			var S := 128
			var img := Image.create(S, S, true, Image.FORMAT_RGB8)
			for y in S:
				for x in S:
					var v := 1.0
					if x < 2 or y < 2: v = 0.35
					elif (x > 10 and x < 118) and (y == 10 or y == 117): v = 0.82
					img.set_pixel(x, y, Color(v, v, v))
			img.generate_mipmaps()
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.albedo_color = Data.PROFILE_WHITE if kind == "panel" else Data.PROFILE_RIB_COL
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE / Data.PROFILE_PANEL_M
			m.roughness = 0.35
			m.metallic = 0.1
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[ck] = m
	return m

## v13.402 (owner: "I don't feel like I'm inside a space station or a battleship"): the extruded walls wear the owner's
## own station panel art (his nine texture sheets cut into tiles: hull, hangar, engineering, bridge, security, quarters,
## medbay, hydroponics, station), one panel sheet per room type, mostly plain panels with a few vents, pipes and screens.
## One row of the sheet is one wall panel, Data.WALL_PANEL_K tiles high, mapped in world space so every room lines up.
## v13.403 (owner: the hold and hangar shots "bad" - black floor, white roof, wallpaper walls): the floor and the roof
## wear the owner's dark deck-plate and roof panels too, mapped in world space.
static func _sheet_on(m: StandardMaterial3D, sheet: String, metres: float, tint: Color) -> void:
	var path := "res://assets/kit/walls/%s.jpg" % sheet
	if not ResourceLoader.exists(path): return
	m.albedo_texture = load(path)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / metres
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func wall_mat(t: String, T: float, h := 0.0, fy := 0.0) -> Material:
	if skin() == "imperial" and h > 1.0 and T > Data.KIT_TILE_PILOT:   # v13.410: a mech-size room gets the owner's MECH-size Imperial wall (red frames), one tile up the whole wall
		var mt := t if Data.IMPERIAL_MECH.has(t) else "other"
		var mk := "impmech:%s:%d:%d" % [mt, int(h * 10.0), int(fy * 10.0)]
		if _mats.has(mk): return _mats[mk]
		var mm := StandardMaterial3D.new()
		mm.albedo_texture = load("res://assets/kit/walls/imperial_mech_%s.jpg" % mt)
		mm.uv1_triplanar = true
		mm.uv1_world_triplanar = true
		var ma: float = Data.IMPERIAL_MECH[mt]
		mm.uv1_scale = Vector3(1.0 / (h * ma), 1.0 / h, 1.0 / (h * ma))
		mm.uv1_offset = Vector3(0, fy / h, 0)
		mm.roughness = 0.55
		mm.metallic = 0.25
		mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[mk] = mm
		return mm
	if skin() == "imperial" and h > 1.0:   # v13.409: the owner's Imperial wall strips (grey, red stripe), one per room type, one strip up the whole wall
		var tt := t if Data.IMPERIAL_STRIP.has(t) else "other"
		var ik := "impstrip:%s:%d:%d" % [tt, int(h * 10.0), int(fy * 10.0)]
		if _mats.has(ik): return _mats[ik]
		var im := StandardMaterial3D.new()
		im.albedo_texture = load("res://assets/kit/walls/imperial_%s.jpg" % tt)
		im.uv1_triplanar = true
		im.uv1_world_triplanar = true
		var asp: float = Data.IMPERIAL_STRIP[tt]
		im.uv1_scale = Vector3(1.0 / (h * asp), 1.0 / h, 1.0 / (h * asp))
		im.uv1_offset = Vector3(0, fy / h, 0)
		im.roughness = 0.5
		im.metallic = 0.25
		im.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		im.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[ik] = im
		return im
	if skin() != "grime" and h > 1.0 and T > Data.KIT_TILE_PILOT:   # v13.407: a big clean room's wall is ONE row of full-height bays
		var sk := "wallstrip:%d:%d:%s" % [int(h * 10.0), int(fy * 10.0), skin()]
		if _mats.has(sk): return _mats[sk]
		var ms := StandardMaterial3D.new()
		ms.albedo_texture = load("res://assets/kit/walls/%s_wall.jpg" % skin())
		ms.uv1_triplanar = true
		ms.uv1_world_triplanar = true
		var bh: float = h * Data.CLEAN_BAY_H   # (one strip of bays fills this much of the wall's height, from the floor)
		ms.uv1_scale = Vector3(1.0 / (bh * 4.0), 1.0 / bh, 1.0 / (bh * 4.0))
		ms.uv1_offset = Vector3(0, fy / bh, 0)
		ms.roughness = 0.4
		ms.metallic = 0.2
		ms.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		ms.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[sk] = ms
		return ms
	var key := "wall:%s:%d:%s" % [t, int(T), skin()]
	if _mats.has(key): return _mats[key]
	var path := "res://assets/kit/walls/%s.jpg" % (skin() if skin() != "grime" else t)
	if not ResourceLoader.exists(path): path = "res://assets/kit/walls/other.jpg"
	if not ResourceLoader.exists(path): return mat("panel")
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.albedo_color = Color(1, 1, 1) if skin() != "grime" else (Data.WALL_TINT_PILOT if T <= Data.KIT_TILE_PILOT else Data.WALL_TINT)   # (v13.404: pilot spaces darker; v13.406: clean ships bright)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / (T * Data.WALL_PANEL_K * 4.0)   # (4 panel rows to a sheet)
	m.roughness = 0.45
	m.metallic = 0.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func _box(root: Node3D, c: Vector3, size: Vector3, yaw: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = c
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

static func _odyssey(root: Node3D, k: String, R: Dictionary, dl: Array, runs: Array, T: float, D: float, h: float, hall: bool, pilot: bool, sloped: bool) -> void:
	var ol := Boarding.outline_of(R)
	var glow := mat("dim") if pilot else mat("glow")   # v13.404 (Syndrome): pilot spaces are dim
	var sw: float = T * Data.ODY_STRIP_W
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var L := a.distance_to(b)
		if L < T * 0.8: continue
		var dir := (b - a) / L
		var nrm := Vector2(-dir.y, dir.x)
		var mid := (a + b) * 0.5
		if not Geometry2D.is_point_in_polygon(mid + nrm * 2.0, ol): nrm = -nrm
		var yaw := -atan2(dir.y, dir.x)
		var fy := Boarding.floor_of(k, mid.x, mid.y)
		if not sloped and not pilot:   # the floor strip, just off the wall's foot (none in a dim pilot space)
			var p := mid + nrm * (D * 0.5 + T * Data.ODY_FLOOR_IN)
			_box(root, Vector3(p.x, fy + sw * 0.25, p.y), Vector3(L - T * 0.2, sw * 0.5, sw), yaw, glow)
		var q := mid + nrm * (D * 0.5 + T * Data.ODY_CEIL_IN)   # the ceiling strip, where the wall meets the roof
		_box(root, Vector3(q.x, fy + h - sw, q.y), Vector3(L - T * 0.2, sw * 0.6, sw * 1.4), yaw, glow)
	# light bars across the roof: down the middle of a hall, on a grid over a room
	var r: Array = R["r"]
	var x0: float = r[0]
	var x1: float = r[1]
	var z0: float = r[2]
	var z1: float = r[3]
	var step: float = T * (Data.ODY_BAR_EVERY_HALL if hall else Data.ODY_BAR_EVERY_ROOM)
	if pilot: step *= Data.SYN_LIGHT_SPREAD
	var along_z := (z1 - z0) >= (x1 - x0)
	if hall:
		var n := maxi(1, int(floor(((z1 - z0) if along_z else (x1 - x0)) / step)))
		var wid: float = ((x1 - x0) if along_z else (z1 - z0)) * Data.ODY_BAR_HALL_W
		for i in n:
			var t := (i + 0.5) / n
			var c := Vector2((x0 + x1) * 0.5, lerpf(z0, z1, t)) if along_z else Vector2(lerpf(x0, x1, t), (z0 + z1) * 0.5)
			if not Geometry2D.is_point_in_polygon(c, ol): continue
			var fy := Boarding.floor_of(k, c.x, c.y)
			_box(root, Vector3(c.x, fy + h - sw * 0.5, c.y), Vector3(wid, sw * 0.5, sw * 2.0) if along_z else Vector3(sw * 2.0, sw * 0.5, wid), 0.0, glow)
	else:
		var nx := maxi(1, int(floor((x1 - x0) / step)))
		var nz := maxi(1, int(floor((z1 - z0) / step)))
		for ix in nx:
			for iz in nz:
				var c := Vector2(lerpf(x0, x1, (ix + 0.5) / nx), lerpf(z0, z1, (iz + 0.5) / nz))
				if not Geometry2D.is_point_in_polygon(c, ol): continue
				var fy := Boarding.floor_of(k, c.x, c.y)
				_box(root, Vector3(c.x, fy + h - sw * 0.5, c.y), Vector3(T * Data.ODY_PANEL_K, sw * 0.5, T * Data.ODY_PANEL_K * 0.3) if along_z else Vector3(T * Data.ODY_PANEL_K * 0.3, sw * 0.5, T * Data.ODY_PANEL_K), 0.0, glow)
	# striped frames on the doorways (each door once: by its first room), a warm light over each
	var hz := mat("hazard")
	for d in dl:
		if str(d["rooms"][0]) != k or Boarding.open_joint(d): continue
		var jw: float = T * Data.ODY_JAMB_W
		var dh: float = float(d["h"])
		var base: float = d["base"]
		var at: float = d["at"]
		var lo: float = d["lo"]
		var hi: float = d["hi"]
		var thick: float = D + 2.0
		for e in [lo - jw * 0.5, hi + jw * 0.5]:
			var c := Vector3(at, base + dh * 0.5, e) if str(d["axis"]) == "x" else Vector3(e, base + dh * 0.5, at)
			_box(root, c, Vector3(thick, dh, jw) if str(d["axis"]) == "x" else Vector3(jw, dh, thick), 0.0, hz)
		var cm := (lo + hi) * 0.5
		var top := Vector3(at, base + dh + sw * 0.5, cm) if str(d["axis"]) == "x" else Vector3(cm, base + dh + sw * 0.5, at)
		_box(root, top, Vector3(thick, sw, hi - lo + jw * 2.0) if str(d["axis"]) == "x" else Vector3(hi - lo + jw * 2.0, sw, thick), 0.0, mat("warm"))


## v13.399 (owner: "remember how I taught you how to extrude walls? ... a line that comes down, moves to the side a little,
## comes down again, comes at an angle like stairs, comes down, slopes back, then comes down ... extrude something like
## that as a wall"): every wall run of the map gets that cross-section swept along it (Data.PROFILE, from the roof down
## to the deck), with ribs between the bays and light lines tucked under its steps. One mesh per room.
static func _profile_walls(root: Node3D, k: String, R: Dictionary, runs: Array, T: float, Dp: float, h: float, ol: PackedVector2Array) -> void:
	var prof: Array = Data.PROFILE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ribs := SurfaceTool.new()
	ribs.begin(Mesh.PRIMITIVE_TRIANGLES)
	ribs.set_smooth_group(-1)
	var glow := mat("glow")
	var sw: float = T * Data.ODY_STRIP_W
	var any := false
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var L := a.distance_to(b)
		if L < 0.5: continue
		var dir := (b - a) / L
		var nrm := Vector2(-dir.y, dir.x)
		var mid := (a + b) * 0.5
		if not Geometry2D.is_point_in_polygon(mid + nrm * 2.0, ol): nrm = -nrm
		var n := maxi(1, int(ceil(L / T)))   # (cut into tile lengths so a sloping deck carries the wall with it)
		var pts: Array = []   # per station along the run: [Vector2 xz, floor y]
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			pts.append([p, Boarding.floor_of(k, p.x, p.y)])
		var at := func(i: int, j: int) -> Vector3:   # profile point j at station i
			var q: Vector2 = pts[i][0] + nrm * float(prof[j][0]) * Dp
			return Vector3(q.x, float(pts[i][1]) + float(prof[j][1]) * h, q.y)
		for i in n:
			for j in prof.size() - 1:
				var p00: Vector3 = at.call(i, j)
				var p10: Vector3 = at.call(i + 1, j)
				var p01: Vector3 = at.call(i, j + 1)
				var p11: Vector3 = at.call(i + 1, j + 1)
				_quad(st, p00, p10, p11, p01, Vector3(nrm.x, 0, nrm.y))
		for e in [0, n]:   # end caps (at a doorway the profile shows as a solid edge)
			var poly := PackedVector2Array()
			for j in prof.size(): poly.append(Vector2(float(prof[j][0]), float(prof[j][1])))
			poly.append(Vector2(0, 0))
			var tri := Geometry2D.triangulate_polygon(poly)
			var outw := -dir if e == 0 else dir
			for t in range(0, tri.size(), 3):
				var v: Array = []
				for c in 3:
					var pp: Vector2 = poly[tri[t + c]]
					var q: Vector2 = pts[e][0] + nrm * pp.x * Dp
					v.append(Vector3(q.x, float(pts[e][1]) + pp.y * h, q.y))
				_tri(st, v[0], v[1], v[2], Vector3(outw.x, 0, outw.y))
		# light lines under the steps (Data.PROFILE_LIGHTS: the profile points whose ledge gets a strip)
		var fy := Boarding.floor_of(k, mid.x, mid.y)
		for j in Data.PROFILE_LIGHTS:
			var q := mid + nrm * float(prof[j][0]) * Dp * 0.5
			_box(root, Vector3(q.x, fy + float(prof[j][1]) * h - sw * 0.3, q.y), Vector3(L - T * 0.2, sw * 0.5, float(prof[j][0]) * Dp * 0.8), -atan2(dir.y, dir.x), glow)
		# ribs between the bays: a darker upright standing proud of the deepest part of the profile
		var every: float = T * Data.PROFILE_RIB_EVERY
		var nr := int(floor((L - T * 0.6) / every))
		for i in nr:
			var s := (L - nr * every) * 0.5 + (i + 0.5) * every
			var c := a + dir * s
			var cfy := Boarding.floor_of(k, c.x, c.y)
			var rw: float = T * Data.PROFILE_RIB_W
			var rd: float = Dp * Data.PROFILE_RIB_OUT
			var rt: float = h * Data.PROFILE_RIB_TOP
			var o := Vector3(c.x, cfy, c.y)
			var ax := Vector3(dir.x, 0, dir.y) * rw * 0.5
			var nx := Vector3(nrm.x, 0, nrm.y)
			var cs := [o - ax, o + ax, o + ax + nx * rd, o - ax + nx * rd]
			var up := Vector3(0, rt, 0)
			_quad(ribs, cs[3], cs[2], cs[2] + up, cs[3] + up, nx)                      # face
			_quad(ribs, cs[0], cs[3], cs[3] + up, cs[0] + up, -Vector3(dir.x, 0, dir.y))   # sides
			_quad(ribs, cs[2], cs[1], cs[1] + up, cs[2] + up, Vector3(dir.x, 0, dir.y))
			_quad(ribs, cs[3] + up, cs[2] + up, cs[1] + up, cs[0] + up, Vector3.UP)         # top
			_box(root, o + nx * (rd + sw * 0.3) + Vector3(0, rt * 0.5, 0), Vector3(sw * 0.6, rt * 0.7, sw * 0.6), -atan2(dir.y, dir.x), glow)   # a light line up its face
		any = true
	if not any: return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var rt := room_type(str(R.get("label", "")))
	if T <= Data.KIT_TILE_PILOT and rt == "other": rt = "pilot"   # v13.404: pilot halls/rooms: pipes, cables, vents
	mi.material_override = wall_mat(rt, T, h, Boarding.floor_of(k, (float(R["r"][0]) + float(R["r"][1])) * 0.5, (float(R["r"][2]) + float(R["r"][3])) * 0.5))   # v13.402: the owner's own panel art
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "kitwall_" + k
	root.add_child(mi)
	var rm := MeshInstance3D.new()
	rm.mesh = ribs.commit()
	rm.material_override = mat("rib")
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rm)

## v13.404 (owner: "Syndrome game use reference"): pilot halls and rooms get the tight ship look - bundles of pipes
## running along every wall under the roof ledge, held by clamps, plus a run down the roof of a hall. Each pipe is an
## eight-sided tube swept along the wall run; one mesh per material per room so it stays light on phones.
static func _pipes(root: Node3D, k: String, R: Dictionary, runs: Array, T: float, Dp: float, h: float, ol: PackedVector2Array, hall: bool) -> void:
	var sts := {"pipe": SurfaceTool.new(), "pipe2": SurfaceTool.new(), "clamp": SurfaceTool.new()}
	for key in sts:
		(sts[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		(sts[key] as SurfaceTool).set_smooth_group(0)
	var shelf: float = float(Data.PROFILE[2][0]) * Dp   # (the roof ledge the bundle tucks under)
	var any := false
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var L := a.distance_to(b)
		if L < T * 0.6: continue
		var dir := (b - a) / L
		var nrm := Vector2(-dir.y, dir.x)
		var mid := (a + b) * 0.5
		if not Geometry2D.is_point_in_polygon(mid + nrm * 2.0, ol): nrm = -nrm
		var fy := Boarding.floor_of(k, mid.x, mid.y)
		var a2 := a + dir * T * 0.15
		var b2 := b - dir * T * 0.15
		var i := 0
		for pp in Data.SYN_BUNDLE:   # [height share, radius in tiles, out from the shelf in tiles, material]
			var r: float = float(pp[1]) * T
			var o := nrm * (shelf + float(pp[2]) * T + r)
			var y := fy + float(pp[0]) * h
			_tube(sts[str(pp[3])], Vector3(a2.x + o.x, y, a2.y + o.y), Vector3(b2.x + o.x, y, b2.y + o.y), r)
			i += 1
		var every: float = T * Data.SYN_CLAMP_EVERY
		var nc := int(floor(L / every))
		for c in nc:
			var cp := a + dir * ((L - (nc - 1) * every) * 0.5 + c * every)
			var top: float = float(Data.SYN_BUNDLE[0][0]) * h
			var bot: float = float(Data.SYN_BUNDLE[Data.SYN_BUNDLE.size() - 1][0]) * h
			var depth: float = T * Data.SYN_CLAMP_D
			var q := cp + nrm * (shelf + depth * 0.5)
			_boxq(sts["clamp"], Vector3(q.x, fy + (top + bot) * 0.5, q.y), Vector3(T * 0.06, top - bot + T * 0.16, depth), dir, nrm)
		any = true
	if hall:   # a big run down the middle of a hall's roof
		var rr: Array = R["r"]
		var along_z := (float(rr[3]) - float(rr[2])) >= (float(rr[1]) - float(rr[0]))
		var cx := (float(rr[0]) + float(rr[1])) * 0.5
		var cz := (float(rr[2]) + float(rr[3])) * 0.5
		var p0 := Vector2(cx, float(rr[2]) + T * 0.2) if along_z else Vector2(float(rr[0]) + T * 0.2, cz)
		var p1 := Vector2(cx, float(rr[3]) - T * 0.2) if along_z else Vector2(float(rr[1]) - T * 0.2, cz)
		if Geometry2D.is_point_in_polygon(p0, ol) and Geometry2D.is_point_in_polygon(p1, ol):
			var fy := Boarding.floor_of(k, cx, cz)
			var off := Vector2(T * 0.18, 0) if along_z else Vector2(0, T * 0.18)
			for s in [-1.0, 1.0]:
				var o: Vector2 = off * s
				_tube(sts["pipe"], Vector3(p0.x + o.x, fy + h - T * 0.12, p0.y + o.y), Vector3(p1.x + o.x, fy + h - T * 0.12, p1.y + o.y), T * 0.06)
			any = true
	if not any: return
	for key in sts:
		var mi := MeshInstance3D.new()
		mi.mesh = (sts[key] as SurfaceTool).commit()
		mi.material_override = mat(key)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "kit_" + key + "_" + k
		root.add_child(mi)

## v13.405 (owner: "Yes pilots room shrink", with his Syndrome-style texture sheets): a pilot room bigger than
## Data.SYN_ROOM becomes a Syndrome-sized space inside its old footprint - a small room in the middle, narrow halls
## (Data.SYN_HALL wide) from each of its doors to it, a low roof (Data.SYN_CEIL) over all of it, and the rest solid
## bulkhead (collision boxes) wearing his grimy wall strip. Room centres stay open (guards, keyholders and crew are
## put at a room's centre), so nothing spawns inside the solid.
static func shrink(root: Node3D, boxes: Array, k: String, R: Dictionary, dl: Array) -> bool:
	if str(R.get("kind", "")) != "pilot" or R.has("lift") or R.has("flow"): return false
	if absf(float(R["y"][0]) - float(R["y"][1])) > 0.5: return false
	# v13.595: a ship built from the board game's room cards has its people rooms at people size already (owner: "not a
	# little small bedroom, but as a facility standard"; two people side by side): no small room inside the room
	if Boarding.INFO.has("setmap"): return false
	var r: Array = R["r"]
	var x0: float = r[0]
	var x1: float = r[1]
	var z0: float = r[2]
	var z1: float = r[3]
	if minf(x1 - x0, z1 - z0) < Data.SYN_ROOM + Data.SYN_HALL * 2.0: return false
	var ol := Boarding.outline_of(R)
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var fy := Boarding.floor_of(k, cx, cz)
	var hw: float = Data.SYN_HALL * 0.5
	var ix := minf(Data.SYN_ROOM, x1 - x0 - Data.SYN_HALL * 2.0) * 0.5
	var iz := minf(Data.SYN_ROOM * Data.SYN_ROOM_ASPECT if (z1 - z0) > (x1 - x0) else Data.SYN_ROOM, z1 - z0 - Data.SYN_HALL * 2.0) * 0.5
	var open: Array = [Rect2(cx - ix, cz - iz, ix * 2.0, iz * 2.0)]   # the room itself
	var ceil_h: float = Data.SYN_CEIL
	for d in dl:
		if not (d["rooms"] as Array).has(k): continue
		ceil_h = maxf(ceil_h, float(d["h"]) + 0.6)
		var at: float = d["at"]
		var m: float = (float(d["lo"]) + float(d["hi"])) * 0.5
		var w := maxf(hw, minf(hw * 1.6, (float(d["hi"]) - float(d["lo"])) * 0.5))
		if str(d["axis"]) == "x":   # a door in a wall at x = at: in along x to the middle, then along z to the room
			var xa := minf(at, cx)
			open.append(Rect2(xa - 1.0, m - w, absf(at - cx) + 2.0, w * 2.0))
			if absf(m - cz) > iz: open.append(Rect2(cx - hw, minf(m, cz) - w, hw * 2.0, absf(m - cz) + w * 2.0))
		else:
			var za := minf(at, cz)
			open.append(Rect2(m - w, za - 1.0, w * 2.0, absf(at - cz) + 2.0))
			if absf(m - cx) > ix: open.append(Rect2(minf(m, cx) - w, cz - hw, absf(m - cx) + w * 2.0, hw * 2.0))
	for p in [Boarding.START_AT, Boarding.CORE_AT, Boarding.BOSS_AT]:   # (anything the mission puts here stays reachable)
		var q := Vector2((p as Vector3).x, (p as Vector3).z)
		if q.x > x0 and q.x < x1 and q.y > z0 and q.y < z1:
			open.append(Rect2(q.x - 8.0, q.y - 8.0, 16.0, 16.0))
			open.append(Rect2(minf(q.x, cx) - hw, q.y - hw, absf(q.x - cx) + hw * 2.0, hw * 2.0))
			open.append(Rect2(cx - hw, minf(q.y, cz) - hw, hw * 2.0, absf(q.y - cz) + hw * 2.0))
	# the solid: every cell of the grid the open rects cut the footprint into, that is in the room and not open
	var xs: Array = [x0, x1]
	var zs: Array = [z0, z1]
	for o in open:
		var rc: Rect2 = o
		for v in [rc.position.x, rc.end.x]: if v > x0 and v < x1: xs.append(v)
		for v in [rc.position.y, rc.end.y]: if v > z0 and v < z1: zs.append(v)
	xs.sort()
	zs.sort()
	var is_open := func(p: Vector2) -> bool:
		for o in open: if (o as Rect2).has_point(p): return true
		return false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := ceil_h
	for j in zs.size() - 1:
		var za: float = zs[j]
		var zb: float = zs[j + 1]
		if zb - za < 0.05: continue
		var run_a := INF
		for i in xs.size():
			var solid := false
			if i < xs.size() - 1 and float(xs[i + 1]) - float(xs[i]) > 0.05:
				var c := Vector2((float(xs[i]) + float(xs[i + 1])) * 0.5, (za + zb) * 0.5)
				solid = Geometry2D.is_point_in_polygon(c, ol) and not is_open.call(c)
			elif i < xs.size() - 1: continue
			if solid and run_a == INF: run_a = xs[i]
			if (not solid or i == xs.size() - 1) and run_a != INF:
				var xb: float = xs[i]
				if xb - run_a > 0.05:
					_block(st, Vector3(run_a, fy, za), Vector3(xb, fy + H, zb))
					boxes.append([root, AABB(Vector3(run_a, fy, za), Vector3(xb - run_a, H, zb - za))])
				run_a = INF
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat("syn_wall")
	if skin() == "imperial":   # v13.409: the room's own Imperial strip on the shrunk room's walls too
		var srt := room_type(str(R.get("label", "")))
		mi.material_override = wall_mat(srt, Data.KIT_TILE_PILOT, H, fy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "syn_" + k
	root.add_child(mi)
	# the low roof over the open part, dim strips down the halls, a red lamp by each door
	for o in open:
		var rc: Rect2 = (o as Rect2).intersection(Rect2(x0, z0, x1 - x0, z1 - z0))
		if rc.size.x < 0.5 or rc.size.y < 0.5: continue
		_box(root, Vector3(rc.get_center().x, fy + H + 0.2, rc.get_center().y), Vector3(rc.size.x, 0.4, rc.size.y), 0.0, mat("syn_ceil"))
		_box(root, Vector3(rc.get_center().x, fy + 0.6, rc.get_center().y), Vector3(rc.size.x, 0.06, rc.size.y), 0.0, mat("syn_floor"))   # (his grimy deck plates)
		var along_x := rc.size.x >= rc.size.y
		var L := rc.size.x if along_x else rc.size.y
		var n := maxi(1, int(L / Data.SYN_LAMP_EVERY))
		for li in n:
			var t := (li + 0.5) / n
			var c := Vector2(lerpf(rc.position.x, rc.end.x, t), rc.get_center().y) if along_x else Vector2(rc.get_center().x, lerpf(rc.position.y, rc.end.y, t))
			_box(root, Vector3(c.x, fy + H - 0.05, c.y), Vector3(2.4, 0.12, 0.35) if along_x else Vector3(0.35, 0.12, 2.4), 0.0, mat("dim"))
	for d in dl:
		if not (d["rooms"] as Array).has(k): continue
		var m: float = (float(d["lo"]) + float(d["hi"])) * 0.5
		var top: float = float(d["base"]) + float(d["h"]) + 0.3
		var at: float = d["at"]
		var p := Vector3(at, top, m) if str(d["axis"]) == "x" else Vector3(m, top, at)
		_box(root, p, Vector3(0.5, 0.25, 0.5), 0.0, mat("red"))
	_hall_shape(root, open, Rect2(x0, z0, x1 - x0, z1 - z0), fy, H, ol)
	return true

## v13.408 (owner, on Syndrome: "they're not square ... look how unique the shape is ... the way it lines up to the
## glass"): the halls and the little room get an angled section - a slanted kick panel along the floor, a slanted
## upper wall that holds a strip of glass every so often, and heavy angled frames across the halls - wherever the
## side is solid (never across a doorway or a junction).
static func _hall_shape(root: Node3D, open: Array, room: Rect2, fy: float, H: float, ol: PackedVector2Array) -> void:
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frames := SurfaceTool.new()
	frames.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cb: float = Data.HALL_KICK
	var ct: float = Data.HALL_SLANT
	var openp := func(p: Vector2) -> bool:
		if not room.has_point(p) or not Geometry2D.is_point_in_polygon(p, ol): return true   # (outside the room: a door)
		for o in open: if (o as Rect2).has_point(p): return true
		return false
	var any_g := false
	for o in open:
		var rc: Rect2 = (o as Rect2).intersection(room)
		if rc.size.x < 1.0 or rc.size.y < 1.0: continue
		var along_x := rc.size.x >= rc.size.y
		var L := rc.size.x if along_x else rc.size.y
		var W := rc.size.y if along_x else rc.size.x
		var hall := W < Data.SYN_HALL * 1.7
		var a0: float = rc.position.x if along_x else rc.position.y
		var c0: float = rc.position.y if along_x else rc.position.x
		var P := func(t: float, u: float, y: float) -> Vector3:   # along, across, up
			return Vector3(t, fy + y, u) if along_x else Vector3(u, fy + y, t)
		var step := 0.5
		for side in [0, 1]:
			var u_w: float = c0 if side == 0 else c0 + W
			var inward: float = 1.0 if side == 0 else -1.0
			var run_s := INF
			var n := int(ceil(L / step))
			var seg := 0
			for i in n + 1:
				var t := a0 + minf(i * step, L)
				var q := Vector2(t, u_w - inward * 0.3) if along_x else Vector2(u_w - inward * 0.3, t)
				var solid: bool = i < n and not openp.call(q)
				if solid and run_s == INF: run_s = t
				if (not solid or i == n) and run_s != INF:
					var t1 := t
					if t1 - run_s > 1.0:
						var ub := u_w + inward * cb
						var ut := u_w + inward * ct
						# kick panel: from the wall foot up and in
						_quad4(walls, P.call(run_s, ub, 0.0), P.call(t1, ub, 0.0), P.call(t1, u_w, cb), P.call(run_s, u_w, cb))
						# upper slant: from the wall up near the roof, in to the roof; glass panes set in it
						var gl := 0.0
						var tt := run_s
						while tt < t1 - 0.1:
							var te := minf(tt + Data.HALL_PANE, t1)
							var is_glass := (seg % Data.HALL_GLASS_EVERY) == 1 and te - tt > Data.HALL_PANE * 0.8
							_quad4(glass if is_glass else walls, P.call(tt, u_w, H - ct), P.call(te, u_w, H - ct), P.call(te, ut, H), P.call(tt, ut, H))
							if is_glass: any_g = true
							seg += 1
							tt = te
					run_s = INF
		if hall:   # heavy angled frames across the hall
			var k := Data.HALL_FRAME_EVERY
			var nf := int(floor(L / k))
			for fi in nf:
				var t := a0 + (L - (nf - 1) * k) * 0.5 + fi * k
				var ql := Vector2(t, c0 - 0.3) if along_x else Vector2(c0 - 0.3, t)
				var qr := Vector2(t, c0 + W + 0.3) if along_x else Vector2(c0 + W + 0.3, t)
				if openp.call(ql) or openp.call(qr): continue
				var d: float = Data.HALL_FRAME_D * 0.5
				var s0 := Data.HALL_FRAME_S
				var inner := [Vector2(c0 + s0, 0.0), Vector2(c0 + s0, cb + s0), Vector2(c0 + s0, H - ct - s0 * 0.5), Vector2(c0 + ct + s0, H - s0),
					Vector2(c0 + W - ct - s0, H - s0), Vector2(c0 + W - s0, H - ct - s0 * 0.5), Vector2(c0 + W - s0, cb + s0), Vector2(c0 + W - s0, 0.0)]
				var outer := [Vector2(c0, 0.0), Vector2(c0, cb), Vector2(c0, H - ct), Vector2(c0 + ct, H), Vector2(c0 + W - ct, H), Vector2(c0 + W, H - ct), Vector2(c0 + W, cb), Vector2(c0 + W, 0.0)]
				for j in inner.size() - 1:
					var oa: Vector2 = outer[j]
					var ob: Vector2 = outer[j + 1]
					var ia: Vector2 = inner[j]
					var ib: Vector2 = inner[j + 1]
					for f in [-d, d]:
						_quad4(frames, P.call(t + f, oa.x, oa.y), P.call(t + f, ob.x, ob.y), P.call(t + f, ib.x, ib.y), P.call(t + f, ia.x, ia.y))
					_quad4(frames, P.call(t - d, ia.x, ia.y), P.call(t - d, ib.x, ib.y), P.call(t + d, ib.x, ib.y), P.call(t + d, ia.x, ia.y))
	for pair in [[walls, wall_mat("pilot", Data.KIT_TILE_PILOT)], [frames, mat("frame")], [glass, mat("glass")]]:
		if pair[0] == glass and not any_g: continue
		var st: SurfaceTool = pair[0]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

static func _quad4(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]: st.add_vertex(v)

## A bulkhead block with its own UVs: the wall strip's height is the room's roof, its length repeats every
## Data.SYN_STRIP_M metres, so every face shows bays at the bottom and vents and pipes at the top.
static func _block(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var L: float = Data.SYN_STRIP_M
	var faces := [
		[Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(0, 0, -1)],
		[Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3(0, 0, 1)],
		[Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z), Vector3(-1, 0, 0)],
		[Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(1, 0, 0)]]
	var h := b.y - a.y
	for f in faces:
		var p0: Vector3 = f[0]
		var p1: Vector3 = f[1]
		var n: Vector3 = f[2]
		var u0 := (p0.x + p0.z) / L
		var u1 := u0 + p0.distance_to(p1) / L
		var up := Vector3(0, h, 0)
		for v in [[p0, Vector2(u0, 1)], [p1 + up, Vector2(u1, 0)], [p1, Vector2(u1, 1)], [p0, Vector2(u0, 1)], [p0 + up, Vector2(u0, 0)], [p1 + up, Vector2(u1, 0)]]:
			st.set_normal(n)
			st.set_uv(v[1])
			st.add_vertex(v[0])

static func _tube(st: SurfaceTool, p0: Vector3, p1: Vector3, r: float) -> void:
	var ax := (p1 - p0).normalized()
	var u := ax.cross(Vector3.UP)
	if u.length() < 0.01: u = ax.cross(Vector3.RIGHT)
	u = u.normalized()
	var v := ax.cross(u).normalized()
	var N := 8
	for i in N:
		var a0 := TAU * i / N
		var a1 := TAU * (i + 1) / N
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		st.set_normal(d0); st.add_vertex(p0 + d0 * r)
		st.set_normal(d1); st.add_vertex(p1 + d1 * r)
		st.set_normal(d0); st.add_vertex(p1 + d0 * r)
		st.set_normal(d0); st.add_vertex(p0 + d0 * r)
		st.set_normal(d1); st.add_vertex(p0 + d1 * r)
		st.set_normal(d1); st.add_vertex(p1 + d1 * r)

static func _boxq(st: SurfaceTool, c: Vector3, size: Vector3, dir: Vector2, nrm: Vector2) -> void:
	var X := Vector3(dir.x, 0, dir.y) * size.x * 0.5
	var Y := Vector3(0, size.y * 0.5, 0)
	var Z := Vector3(nrm.x, 0, nrm.y) * size.z * 0.5
	for f in [[X, Y, Z], [-X, Y, -Z], [Z, Y, -X], [-Z, Y, X], [Y, Z, X], [-Y, Z, -X]]:
		var n: Vector3 = f[0]
		var p: Vector3 = f[1]
		var q: Vector3 = f[2]
		var o := c + n
		var w := n.normalized()
		for vv in [o - p - q, o + p - q, o + p + q, o - p - q, o + p + q, o - p + q]:
			st.set_normal(w); st.add_vertex(vv)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, want: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-6: return
	n = n.normalized()
	if n.dot(want) < 0.0:   # (wind it to face the room)
		var t := b
		b = c
		c = t
		n = -n
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, want: Vector3) -> void:
	var n := (b - a).cross(d - a)
	if n.length() < 1e-6: n = (c - b).cross(d - b)
	var face := want
	if n.length() > 1e-6 and absf(n.normalized().dot(want)) < 0.2: face = n.normalized() * signf(n.normalized().dot(Vector3(want.x, 0.0, want.z)) + 1e-4)   # (a ledge: up or down, toward the room's side)
	_tri(st, a, b, c, face)
	_tri(st, a, c, d, face)
