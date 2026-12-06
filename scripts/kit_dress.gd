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
	if not sloped:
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
	var runs := Boarding.wall_runs(R, dl)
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
		if hall or L < T * 2.5: continue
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
	if not hall and float(r2[1]) - float(r2[0]) > gx * 1.6 and float(r2[3]) - float(r2[2]) > gx * 1.6:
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
