class_name ShipMap3D
extends SubViewport
## v13.129 (owner: "not just a top down map: rotate it, zoom in and out, know where you're at in the ship; the rooms you
## have been through fog of war style; every section its own object; the locked doors in their colour (yellow, red);
## the floor red or blue, mechs or pilots; and the elevation of rooms on the same floor"). A small 3D model of the
## deck you are on, drawn in its own world: every room, hall and doorway a slab at its own height (ramps tilted), red
## for mech space, blue for pilot space, yellow lifts. Places you have been are solid; the rest is a faint ghost. Card
## doors show in their colour once you have seen them. You are the white arrow, the next place to go the gold one.
## Drag turns it, pinch / wheel zooms (hud.gd feeds yaw, pitch and zoom).

const COL := {"mech": Color(0.95, 0.22, 0.2), "pilot": Color(0.25, 0.55, 1.0), "lift": Color(1.0, 0.85, 0.15)}
const FOG := Color(0.55, 0.65, 0.8)
const SLAB := 3.0
var cam: Camera3D
var world_root: Node3D
var slabs := {}          # room key -> MeshInstance3D
var door_nodes: Array = []   # [MeshInstance3D, door dict]
var you: MeshInstance3D
var goal: MeshInstance3D
var center := Vector3.ZERO
var radius := 500.0
var _seen_n := -1
var adj := {}            # room key -> [neighbour keys] (rooms whose rects touch: walkable joins)
var route_root: Node3D
var _route_key := ""
var lit := {}            # v13.138: the rooms Aurora lights up (yellow) on the way to her waypoint
var _state := ""
var plan_mi: MeshInstance3D
var _plan_shown := ""
var mapped := {}         # v13.536: deck name -> true once its map room was reached (the whole deck shows)
var map_rooms := {}      # v13.536: deck name -> its map room's key (always shown, green)
var _piece_box := {}     # v13.535: room key -> the box round all its pieces
var plan_decks := {}     # deck name -> its plan picture (the next deck's plan when you go up or down)
var _route_t := 0.0
var foot := Rect2()      # v13.382: the ship's footprint (x, z) for the lettered grid
const GRID_N := 10
var fit_r := 0.0          # v13.382: the radius the camera must show whole (0: the ship's own)

func setup(rooms: Dictionary, doors: Array, plan_tex: Texture2D = null, pm: Dictionary = {}, decks: Dictionary = {}) -> void:
	plan_decks = decks
	own_world_3d = true
	transparent_bg = true
	size = Vector2i(720, 720)
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	world_root = Node3D.new()
	add_child(world_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	world_root.add_child(env)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	# v13.136 (owner: "use the overhead map as well, laid on the 3D"): the ship's deck plan picture under the model,
	# the rooms' slabs standing on it (plan px -> world: (px - ax) * scale, (py - cy) * scale)
	if Data.SHIP_MAP_PLAN_PIC and plan_tex != null and not pm.is_empty():   # (v13.395: off: it never matched the decks you walk)
		var sc := float(pm["scale"])
		var pw := float(pm["w"]) * sc
		var ph := float(pm["h"]) * sc
		var pl := MeshInstance3D.new()
		var plm := PlaneMesh.new()
		plm.size = Vector2(pw, ph)
		pl.mesh = plm
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_texture = plan_tex
		mm.albedo_color = Color(1, 1, 1, 0.55)   # v13.141: dimmer, so the room cubes read on it
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pl.material_override = mm
		pl.position = Vector3((float(pm["w"]) * 0.5 - float(pm["ax"])) * sc, -SLAB * 2.0, (float(pm["h"]) * 0.5 - float(pm["cy"])) * sc)
		pl.name = "PlanPicture"
		world_root.add_child(pl)
		plan_mi = pl
		plan_decks["MAIN DECK"] = plan_tex
	var blo := Vector2(INF, INF)
	var bhi := -blo
	for k in rooms:
		blo = blo.min(Vector2(float(rooms[k]["r"][0]), float(rooms[k]["r"][2])))
		bhi = bhi.max(Vector2(float(rooms[k]["r"][1]), float(rooms[k]["r"][3])))
	var reps := ShipMap3D.room_reps(rooms)   # v13.535
	_wall_w = clampf((bhi - blo).length() * Data.SHIP_MAP_WALL_K, 2.0, 30.0)   # v13.395: wall lines a few pixels wide at any ship size
	for k in rooms:
		var R: Dictionary = rooms[k]
		var r: Array = R["r"]
		var y0 := float(R["y"][0])
		var y1 := float(R["y"][1])
		var sx := float(r[1]) - float(r[0])
		var sz := float(r[3]) - float(r[2])
		# v13.395 (owner: "the ship map is just a bunch of squares and blocks ... the blueprint isn't accurate to the
		# gameplay map; a map like that kit's, rooms and passageways"): each room drawn as the floor you really walk (its
		# own outline and its doorway lanes, from the same data the deck is built from), filled in its colour, with a
		# bright wall line that breaks at every doorway. Halls and doorways are the passages between.
		var mi := MeshInstance3D.new()
		var fy := minf(y0, y1)
		mi.mesh = _room_fill(k, R)
		mi.position = Vector3(0, fy, 0)
		mi.material_override = _mat(FOG, 0.10)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mi)
		slabs[k] = mi
		mi.set_meta("label", str(R.get("label", k)))   # v13.380: the room's name, written on the map
		mi.set_meta("deck", Boarding.deck_name(fy))   # v13.536
		mi.set_meta("flow", bool(R.get("flow", false)) or bool(R.get("conn", false)))
		mi.set_meta("mid", Vector3((float(r[0]) + float(r[1])) * 0.5, fy, (float(r[2]) + float(r[3])) * 0.5))
		var kd := str(R.get("kind", "mech"))
		if not COL.has(kd): kd = "mech"
		mi.set_meta("col", COL[kd])
		if not bool(R.get("flow", false)) and not bool(R.get("conn", false)): mi.set_meta("cube", true)   # (a room, not a passage)
		var base := ShipMap3D.room_base(k)   # v13.535 (owner: "look at map": 780 rooms): a room cut into box pieces is ONE room
		if reps.has(base) and not bool(R.get("flow", false)) and not bool(R.get("conn", false)):
			if str(reps[base]) != k: mi.set_meta("piece", true)
			if not _piece_box.has(base): _piece_box[base] = Rect2(float(r[0]), float(r[2]), sx, sz)
			else: _piece_box[base] = (_piece_box[base] as Rect2).merge(Rect2(float(r[0]), float(r[2]), sx, sz))
		var ed := MeshInstance3D.new()
		ed.name = "Edges"
		ed.mesh = _room_walls(k, R, doors)
		ed.position = Vector3(0, 1.5, 0)
		ed.material_override = _mat(COL[kd], 0.0)
		mi.add_child(ed)
		if ShipMap3D.wire:
			var wf := MeshInstance3D.new()
			wf.name = "Wire"
			wf.mesh = _room_wire()
			wf.material_override = _mat(COL[kd], 0.0)
			mi.add_child(wf)
			mi.set_meta("wire", true)
		lo = lo.min(Vector3(float(r[0]), minf(y0, y1), float(r[2])))
		hi = hi.max(Vector3(float(r[1]), maxf(y0, y1), float(r[3])))
	for b in _piece_box:   # v13.535: the room's name sits in the middle of all its pieces
		var rk := str(reps[b])
		if not slabs.has(rk): continue
		var R0: Dictionary = rooms[rk]
		var c0: Vector2 = (_piece_box[b] as Rect2).get_center()
		(slabs[rk] as Node).set_meta("mid", Vector3(c0.x, minf(float(R0["y"][0]), float(R0["y"][1])), c0.y))
	for d in doors:
		if int(d.get("key", 0)) <= 0 or not d.has("center"): continue
		var dm := MeshInstance3D.new()
		var db := BoxMesh.new()
		var dw: float = float(d.get("hi", 0.0)) - float(d.get("lo", 0.0))
		db.size = Vector3(Data.SHIP_MAP_DOOR_BAR, 2.0, maxf(dw, 8.0)) if str(d.get("axis", "x")) == "x" else Vector3(maxf(dw, 8.0), 2.0, Data.SHIP_MAP_DOOR_BAR)   # v13.395: a bar across the doorway in its card colour
		dm.mesh = db
		dm.position = (d["center"] as Vector3) + Vector3(0, 3, 0)
		dm.material_override = _mat(ShipInterior.KEY_COL[int(d["key"])], 0.95)
		dm.visible = false
		world_root.add_child(dm)
		door_nodes.append([dm, d])
	you = MeshInstance3D.new()
	var prm := PrismMesh.new()
	prm.size = Vector3(60, 90, 12)
	you.mesh = prm
	you.material_override = _mat(Color(1, 1, 1), 1.0)
	world_root.add_child(you)
	goal = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 26.0
	gm.height = 52.0
	goal.mesh = gm
	goal.material_override = _mat(Color(1.0, 0.82, 0.25), 1.0)
	goal.visible = false
	world_root.add_child(goal)
	for a in rooms: adj[a] = []
	var ks: Array = rooms.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			if not Boarding.joint(ks[i], ks[j]).is_empty():
				adj[ks[i]].append(ks[j])
				adj[ks[j]].append(ks[i])
	route_root = Node3D.new()
	world_root.add_child(route_root)
	center = (lo + hi) * 0.5
	radius = maxf(200.0, (hi - lo).length() * 0.5)
	foot = Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z)
	you.scale = Vector3.ONE * clampf(radius / 1500.0, 0.35, 1.2)   # v13.141 (owner: "arrow marker too big")
	goal.scale = Vector3.ONE * clampf(radius / 1500.0, 0.35, 1.2)
	for dn in door_nodes: (dn[0] as MeshInstance3D).scale = Vector3(1, 1, 1)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.near = 5.0
	cam.far = radius * 12.0
	world_root.add_child(cam)
	cam.current = true

func _edges(sz: Vector3) -> ArrayMesh:
	var h := sz * 0.5
	var v := PackedVector3Array()
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			v.append_array([Vector3(-h.x, a * h.y, b * h.z), Vector3(h.x, a * h.y, b * h.z)])
			v.append_array([Vector3(a * h.x, -h.y, b * h.z), Vector3(a * h.x, h.y, b * h.z)])
			v.append_array([Vector3(a * h.x, b * h.y, -h.z), Vector3(a * h.x, b * h.y, h.z)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return m

## v13.395: a room's real floor, world x/z (its outline, plus a clear lane in from each doorway), as a flat mesh.
func _room_fill(k: String, R: Dictionary) -> ArrayMesh:
	var r: Array = R["r"]
	var polys: Array = [_room_outline(R)]
	for ln: Rect2 in Boarding.door_lanes(R, _room_doors(k)):
		polys.append(PackedVector2Array([ln.position, Vector2(ln.end.x, ln.position.y), ln.end, Vector2(ln.position.x, ln.end.y)]))
	var v := PackedVector3Array()
	for pl: PackedVector2Array in polys:
		var tri := Geometry2D.triangulate_polygon(pl)
		for i in tri: v.append(Vector3(pl[i].x, 0.0, pl[i].y))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _room_outline(R: Dictionary) -> PackedVector2Array:
	var r: Array = R["r"]
	if not R.has("poly"): return PackedVector2Array([Vector2(r[0], r[2]), Vector2(r[1], r[2]), Vector2(r[1], r[3]), Vector2(r[0], r[3])])
	var c := Vector2((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	var hs := Vector2((float(r[1]) - float(r[0])) * 0.5, (float(r[3]) - float(r[2])) * 0.5)
	var out := PackedVector2Array()
	for q in (R["poly"] as PackedVector2Array): out.append(c + q * hs)
	return out

var _doors_of := {}
var _wall_w := 6.0
func _room_doors(k: String) -> Array:
	if _doors_of.is_empty():
		for d in Boarding.doors():
			for rk in d["rooms"]:
				if not _doors_of.has(rk): _doors_of[rk] = []
				_doors_of[rk].append(d)
		_doors_of["_"] = []
	return _doors_of.get(k, [])

## v13.395: the room's wall line: its outline, broken where a doorway (or a passage running on) opens.
## v13.582 (owner: "can we do a wire frame top down 3d map"): the same wall runs (doorways left open) as a wire frame:
## a line along the floor, one along the top of the wall, and an upright at each end.
static var wire := false
const WIRE_H := 26.0
var _segs_out: Array = []
func _room_wire() -> ArrayMesh:
	var v := PackedVector3Array()
	for sg in _segs_out:
		var p0: Vector2 = sg[0]
		var p1: Vector2 = sg[1]
		var a0 := Vector3(p0.x, 0, p0.y)
		var a1 := Vector3(p1.x, 0, p1.y)
		var up := Vector3(0, WIRE_H, 0)
		for ln in [[a0, a1], [a0 + up, a1 + up], [a0, a0 + up], [a1, a1 + up]]:
			v.append(ln[0])
			v.append(ln[1])
		var n := int((p0.distance_to(p1)) / 40.0)   # (ribs along a long wall, so its height reads)
		for i in range(1, n):
			var q := a0.lerp(a1, float(i) / float(n))
			v.append(q)
			v.append(q + up)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return m

func _room_walls(k: String, R: Dictionary, _doors: Array) -> ArrayMesh:
	_segs_out = []
	var ol := _room_outline(R)
	var dl := _room_doors(k)
	var lanes := Boarding.door_lanes(R, dl)
	var v := PackedVector3Array()
	var n := ol.size()
	for i in n:
		var a: Vector2 = ol[i]
		var b: Vector2 = ol[(i + 1) % n]
		var segs: Array = [[0.0, 1.0]]
		for d in dl:   # cut out the doorway spans lying on this edge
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
		if not lanes.is_empty() and Boarding._seg_hits_lanes(a, b, lanes): continue   # (the game leaves that wall out too)
		for sg in segs:
			var p0 := a.lerp(b, float(sg[0]))
			var p1 := a.lerp(b, float(sg[1]))
			if p0.distance_to(p1) < 0.5: continue
			_segs_out.append([p0, p1])
			var dv := (p1 - p0).normalized()
			var nv := Vector2(-dv.y, dv.x) * _wall_w * 0.5
			p0 -= dv * _wall_w * 0.5   # (a little past each end, so the corners close)
			p1 += dv * _wall_w * 0.5
			var q := [p0 - nv, p1 - nv, p1 + nv, p0 + nv]
			for t in [0, 1, 2, 0, 2, 3]: v.append(Vector3(q[t].x, 0, q[t].y))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _mat(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, a)
	if a < 0.99: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m

## Every frame the map is open. seen: room keys you have stood in.
var pan := Vector3.ZERO   # v13.170 (owner: "if I pinch and move with the pinch it should pan"): the view moved over the ship (world)
## Move the view by a screen drag of d pixels on a map drawn side pixels wide.
func pan_by(d: Vector2, side: float, yaw: float, zoom: float) -> void:
	var k := radius * 2.6 / maxf(0.5, zoom) / maxf(1.0, side) * 1.1
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := -Vector3(sin(yaw), 0, cos(yaw))
	pan += (-right * d.x + fwd * d.y) * k
	pan = pan.limit_length(radius * 1.5)

func refresh(seen: Dictionary, deck_y: float, ppos: Vector3, pfwd: Vector3, goal_at, yaw: float, pitch: float, zoom: float, on_foot := false) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var st := "%d|%s|%d|%d" % [seen.size(), str(on_foot), lit.hash(), mapped.size()]
	if st != _state:
		_state = st
		for k in slabs:
			var mi: MeshInstance3D = slabs[k]
			mi.set_meta("known", known(k, seen))
			var col: Color = mi.get_meta("col")
			var mine: bool = (col == COL["pilot"]) == on_foot or col == COL["lift"]   # (on foot: the pilot rooms; in the mech: the mech's)
			var a: float
			if not mi.has_meta("cube"): a = 0.75 if seen.has(k) else 0.45   # (halls and doorways: the passages)
			elif seen.has(k): a = 0.92 if mine else 0.65   # the rooms you were in stand out
			else: a = 0.55 if mine else 0.4   # (the whole layout reads; where you haven't been is dimmer)
			var c := col if mine or seen.has(k) else col.lerp(FOG, 0.5)
			if lit.has(k):
				c = Color(1.0, 0.85, 0.2)
				a = 0.62
			if mi.has_meta("wire"): a *= 0.22   # (wire frame: the floor is only a faint tint, the lines carry the shape)
			(mi.material_override as StandardMaterial3D).albedo_color = Color(c, a)
			var wfm := mi.get_node_or_null("Wire") as MeshInstance3D
			if wfm: (wfm.material_override as StandardMaterial3D).albedo_color = Color(c.lightened(0.7), 1.0)
			var ed := mi.get_node_or_null("Edges") as MeshInstance3D
			if ed:   # v13.395: the wall lines always show (faint where you haven't been), bright where you have
				ed.visible = not mi.has_meta("wire")
				(ed.material_override as StandardMaterial3D).albedo_color = Color(c.lightened(0.6), 1.0 if (seen.has(k) or lit.has(k)) else 0.8)
		for dn in door_nodes:
			var d: Dictionary = dn[1]
			var near := false
			for rk in d.get("rooms", []): near = near or seen.has(str(rk))
			(dn[0] as MeshInstance3D).visible = near
	var dk := Boarding.deck_name(deck_y)   # the plan of the deck you are on
	if plan_mi != null and plan_decks.has(dk) and _plan_shown != dk:   # v13.345: one deck's plan in memory at a time (a path is loaded now)
		_plan_shown = dk
		var tx = plan_decks[dk]
		if tx is String: tx = load(str(tx)) if ResourceLoader.exists(str(tx)) else null
		if tx != null: (plan_mi.material_override as StandardMaterial3D).albedo_texture = tx
	if plan_mi != null: plan_mi.position.y = deck_y - SLAB * 2.0
	for k in slabs:   # only this deck (the others would hide it); v13.536: and only what you know of it (fog of war)
		var mi: MeshInstance3D = slabs[k]
		mi.visible = absf(mi.position.y - deck_y) < 60.0 and bool(mi.get_meta("known", true))
	you.position = ppos + Vector3(0, 60, 0)
	var f := Vector2(pfwd.x, pfwd.z)
	you.rotation = Vector3(-PI / 2, 0, 0)
	if f.length() > 0.01: you.rotation.y = atan2(-f.x, -f.y)
	if goal_at != null:
		goal.visible = true
		goal.position = (goal_at as Vector3) + Vector3(0, 40, 0)
	else: goal.visible = false
	you.scale = Vector3.ONE * clampf(radius / 1500.0, 0.35, 1.2) / pow(maxf(1.0, zoom), 0.8)   # v13.582: zoomed in, the "you" arrow shrinks with the view (it filled the screen)
	var dist := maxf(radius * 2.6, fit_r / sin(deg_to_rad(cam.fov * 0.5)) * 1.02) / maxf(0.5, zoom)   # v13.382: the full-screen map fits the lettered grid
	var look := center.lerp(ppos, clampf((zoom - 1.0) / 2.0, 0.0, 1.0)) + pan   # zoomed in, it closes on you (v13.170: plus the two-finger pan)
	look.y = deck_y
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = look + dir * dist
	cam.look_at(look, Vector3.UP)

## The way, room by room (shortest by room centres), from p to q.
func _path(p: Vector3, q: Vector3) -> PackedVector3Array:
	var a := Boarding.room_at(p, 6.0)
	var b := Boarding.room_at(q, 6.0)
	var out := PackedVector3Array([p])
	if a == "" or b == "" or a == b:
		out.append(q)
		return out
	var cen := func(k: String) -> Vector3:
		var r: Array = Boarding.ROOMS[k]["r"]
		var x := (float(r[0]) + float(r[1])) * 0.5
		var z := (float(r[2]) + float(r[3])) * 0.5
		return Vector3(x, Boarding.floor_of(k, x, z), z)
	var dist := {a: 0.0}
	var prev := {}
	var open := [a]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if float(dist[open[i]]) < float(dist[open[bi]]): bi = i
		var u: String = open[bi]
		open.remove_at(bi)
		if u == b: break
		for v in adj.get(u, []):
			var nd := float(dist[u]) + (cen.call(u) as Vector3).distance_to(cen.call(v))
			if not dist.has(v) or nd < float(dist[v]):
				dist[v] = nd
				prev[v] = u
				if not open.has(v): open.append(v)
	if not prev.has(b):
		out.append(q)
		return out
	var chain: Array = []
	var c: String = b
	while c != a:
		chain.push_front(c)
		c = prev[c]
	for k in chain:
		if k != b: out.append(cen.call(k))
	out.append(q)
	return out

## v13.129 (owner: "plot the movement: point A to B to C to D ... to the objective"): the job's steps in order,
## lettered A, B, C ..., joined by the way through the ship (a gold line).
func set_route(from: Vector3, steps: Array) -> void:
	var key := "%d|%d" % [steps.size(), int(Boarding.room_at(from, 6.0).hash())]
	_route_t -= get_process_delta_time()
	if key == _route_key and _route_t > 0.0: return
	_route_key = key
	_route_t = 0.5
	for c in route_root.get_children(): c.queue_free()
	var w := clampf(radius / 140.0, 4.0, 30.0)
	var at := from
	var lit2 := {}
	for i in steps.size():
		var st: Dictionary = steps[i]
		var pts := _path(at, st["at"])
		for q in pts:   # v13.138 (owner: "ask Aurora lights up the cubes in yellow"): the rooms on her way, lit yellow
			var rk := Boarding.room_at(q, 6.0)
			if rk != "": lit2[rk] = true
		for j in range(pts.size() - 1):   # (and the halls between them)
			for t in [0.25, 0.5, 0.75]:
				var rk2 := Boarding.room_at((pts[j] as Vector3).lerp(pts[j + 1], t), 6.0)
				if rk2 != "": lit2[rk2] = true
		var lb := Label3D.new()
		lb.text = "%s  %s" % [char(65 + i), str(st["label"])]
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.font_size = 96
		lb.outline_size = 18
		lb.pixel_size = radius / 2600.0
		lb.modulate = st.get("col", Color(1, 1, 1))
		route_root.add_child(lb)
		lb.position = (st["at"] as Vector3) + Vector3(0, radius * 0.06, 0)
		var dot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = w * 1.8
		sm.height = w * 3.6
		dot.mesh = sm
		dot.material_override = _mat(st.get("col", Color(1, 1, 1)), 1.0)
		route_root.add_child(dot)
		dot.position = (st["at"] as Vector3) + Vector3(0, 10, 0)
		at = st["at"]
	lit = lit2

func pause() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED

## v13.222: a flat slab in a room's outline (poly in -1..1 of its box, half sizes hx, hz)
static func _poly_slab(poly, hx: float, hz: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	for q in poly: pts.append(Vector2(float(q.x) * hx, float(q.y) * hz))
	var tri := Geometry2D.triangulate_polygon(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yy in [SLAB * 0.5, -SLAB * 0.5]:
		for i in range(0, tri.size(), 3):
			for j in ([0, 1, 2] if yy > 0 else [0, 2, 1]):
				var v: Vector2 = pts[tri[i + j]]
				st.add_vertex(Vector3(v.x, yy, v.y))
	return st.commit()

## v13.380 (owner: "one map interface like the star system map: the letters, zoom in and out ... click a room and it
## should navigate you to that place"): where each room on your deck sits on the map picture (720 x 720 px), for
## its name and for tapping it. Halls and doorways are left out. [{key, label, at: Vector2, seen}]
## v13.535: "r_main_0_p7" -> "r_main_0" (the v2 kit rooms are cut into box pieces; only the room itself is named)
static func room_base(k: String) -> String:
	var i := k.rfind("_p")
	if i > 0 and k.substr(i + 2).is_valid_int(): return k.substr(0, i)
	return k

## v13.535: base -> the one piece that carries the room's name (the base itself, else the piece with the room's GLB,
## else the lowest-numbered piece). Rooms that were never cut are their own.
static func room_reps(rooms: Dictionary) -> Dictionary:
	var out := {}
	for k in rooms:
		var b := room_base(str(k))
		var R: Dictionary = rooms[k]
		if bool(R.get("flow", false)) or bool(R.get("conn", false)) or bool(R.get("hex", false)): continue
		if not out.has(b): out[b] = str(k)
		elif str(k) == b: out[b] = str(k)
		elif str(out[b]) != b and R.has("glb") and not (rooms[out[b]] as Dictionary).has("glb"): out[b] = str(k)
		elif str(out[b]) != b and not (rooms[out[b]] as Dictionary).has("glb") and str(k).naturalnocasecmp_to(str(out[b])) < 0: out[b] = str(k)
	return out

## True for a box piece that is not its room's name holder
static func is_piece(k: String, reps: Dictionary) -> bool:
	var b := room_base(k)
	return reps.has(b) and str(reps[b]) != k

## v13.536: is this room on your map: fog off, you were in it, its deck's map was downloaded, or it is a map room
func known(k: String, seen: Dictionary) -> bool:
	if not Data.SHIP_MAP_FOG: return true
	if seen.has(k) or seen.has(room_base(k)): return true
	var mi: MeshInstance3D = slabs.get(k)
	if mi == null: return true
	var dn := str(mi.get_meta("deck", ""))
	if mapped.has(dn): return true
	return map_rooms.has(dn) and room_base(str(map_rooms[dn])) == room_base(k)

func room_spots(seen: Dictionary) -> Array:
	var out: Array = []
	if cam == null: return out
	for k in slabs:
		var mi: MeshInstance3D = slabs[k]
		if not mi.visible or bool(mi.get_meta("flow", false)) or bool(mi.get_meta("piece", false)): continue
		var top: Vector3 = (mi.get_meta("mid", mi.position) as Vector3) + Vector3(0, 6, 0)
		if cam.is_position_behind(top): continue
		var is_map := map_rooms.has(str(mi.get_meta("deck", ""))) and room_base(str(map_rooms[str(mi.get_meta("deck", ""))])) == room_base(k)
		out.append({"key": k, "label": "MAP DATA" if is_map and not mapped.has(str(mi.get_meta("deck", ""))) else str(mi.get_meta("label", k)), "at": cam.unproject_position(top), "seen": seen.has(k) or seen.has(room_base(k)), "map": is_map})
	return out

## The room nearest a point on the map picture (within `reach` px), or "".
func room_at(px: Vector2, seen: Dictionary, reach := 48.0) -> String:
	var best := ""
	var bd := reach
	for sp in room_spots(seen):
		var d: float = (sp["at"] as Vector2).distance_to(px)
		if d < bd:
			bd = d
			best = str(sp["key"])
	return best

## v13.382 (owner: "it should have all the letters so you can pinpoint exactly where you're at on the grid"): the
## map's grid is a square over the ship, A-J across (x) and 1-10 down (z), like the system map.
func grid_square() -> Rect2:
	var side := maxf(foot.size.x, foot.size.y) * 1.06
	return Rect2(foot.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))

## The square's name at a world point ("C4"), or "" off the grid.
func grid_cell(p: Vector3) -> String:
	var g := grid_square()
	if g.size.x <= 0.0: return ""
	var c := int(floor((p.x - g.position.x) / g.size.x * GRID_N))
	var r := int(floor((p.z - g.position.y) / g.size.y * GRID_N))
	if c < 0 or r < 0 or c >= GRID_N or r >= GRID_N: return ""
	return "ABCDEFGHIJ"[c] + str(r + 1)

## A world point at deck height on the map picture (720 px), or null behind the camera.
func on_pic(x: float, z: float, y: float):
	var w := Vector3(x, y, z)
	if cam == null or cam.is_position_behind(w): return null
	return cam.unproject_position(w)
