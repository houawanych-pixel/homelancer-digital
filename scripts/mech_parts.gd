class_name MechParts
extends RefCounted
## v1.9i (owner: "mechs have arms, the core, which is the upper body, and the legs, which is the lower part"):
## every rigged mech shares the same 22-bone humanoid skeleton, so one mech can wear another's arms or legs.
## Each skinned mesh is CUT once per mech type (cached) into three meshes, with clean straight cuts (owner: "the whole
## arm cut off from the body as a vertical cut; the bottom torso cut off by the waist like a belt, horizontally"):
##   arms = everything outside a VERTICAL plane at each shoulder (between the Shoulder and UpperArm joints), above the
##          waist, plus the hands / forearms that hang below it. Both sides: always a matched pair.
##   legs = everything under a HORIZONTAL plane at the waist (between the Hips and Spine joints), but the hands.
##   core = the rest: the upper body with its head and anything locked to it.
## Triangles crossing a cut are sliced on the plane, so the edge is straight. A built mech keeps its own skeleton (the
## core's); the borrowed parts are skinned to it by bone NAME, so they sit on its shoulders and hips and follow its poses.

const PARTS := ["arms", "core", "legs"]
const ARM_CUT := 0.4     # the shoulder plane sits this far from the Shoulder joint towards the UpperArm joint
const WAIST_CUT := 0.5   # the belt sits this far from the Hips joint towards the Spine joint

static var _split_cache := {}   # mesh instance id -> {"arms": ArrayMesh or null, "core": ..., "legs": ...}

static func part_of_bone(n: String) -> String:
	if n.contains("Shoulder") or n.contains("Arm") or n.contains("Hand"): return "arms"
	if n == "Hips" or n.contains("Leg") or n.contains("Foot") or n.contains("Toes"): return "legs"
	return "core"

static func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var s := find_skeleton(c)
		if s: return s
	return null

static func skinned_meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D and (n as MeshInstance3D).skin != null and (n as MeshInstance3D).mesh != null: out.append(n)
	for c in n.get_children(): skinned_meshes(c, out)
	return out

# A joint's position in the mesh's own space (the inverse of its bind pose).
static func _joint(skin: Skin, names: Array, nm: String, fallback: Vector3) -> Vector3:
	var b := names.find(nm)
	return skin.get_bind_pose(b).affine_inverse().origin if b >= 0 else fallback

## Cut one skinned mesh into its three part meshes (cached by the mesh resource).
static func split(mi: MeshInstance3D, skel: Skeleton3D) -> Dictionary:
	var key := mi.mesh.get_instance_id()
	if _split_cache.has(key): return _split_cache[key]
	var skin := mi.skin
	var names: Array = []
	var bind_arm := PackedByteArray()
	for b in skin.get_bind_count():
		var nm := str(skin.get_bind_name(b))
		if nm == "" and skel != null and skin.get_bind_bone(b) >= 0: nm = skel.get_bone_name(skin.get_bind_bone(b))
		names.append(nm)
		bind_arm.append(1 if part_of_bone(nm) == "arms" else 0)
	# the cut planes, from the joints
	var hips := _joint(skin, names, "Hips", Vector3.ZERO)
	var spine := _joint(skin, names, "Spine", hips + Vector3.UP)
	var waist: float = lerpf(hips.y, spine.y, WAIST_CUT)
	var cut_l: float = lerpf(_joint(skin, names, "LeftShoulder", hips).x, _joint(skin, names, "LeftUpperArm", hips + Vector3.RIGHT).x, ARM_CUT)
	var cut_r: float = lerpf(_joint(skin, names, "RightShoulder", hips).x, _joint(skin, names, "RightUpperArm", hips + Vector3.LEFT).x, ARM_CUT)
	var lo_x := minf(cut_l, cut_r)
	var hi_x := maxf(cut_l, cut_r)
	var out := {"arms": ArrayMesh.new(), "core": ArrayMesh.new(), "legs": ArrayMesh.new()}
	var used := {"arms": false, "core": false, "legs": false}
	var src: Mesh = mi.mesh
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var nv := verts.size()
		if nv == 0 or bones.size() == 0: continue
		var nb := bones.size() / nv
		# is each corner moved mostly by an arm bone? (hands hanging below the belt stay arms)
		var varm := PackedByteArray()
		varm.resize(nv)
		for v in nv:
			var best := 0
			var bw := -1.0
			for j in nb:
				var w := wts[v * nb + j]
				if w > bw:
					bw = w
					best = bones[v * nb + j]
			varm[v] = bind_arm[best] if best < bind_arm.size() else 0
		if idx.size() == 0:
			idx.resize(nv)
			for v in nv: idx[v] = v
		var ed := _Edit.new(arr, nb)
		var lists := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for t in idx.size() / 3:
			var tri := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]]
			var parts := []
			var below := 0
			for v in tri:
				var pv: Vector3 = verts[v]
				if pv.y < waist: below += 1
				parts.append(_region(pv, varm[v], waist, lo_x, hi_x))
			if parts[0] == parts[1] and parts[1] == parts[2]:
				lists[parts[0]].append_array(tri)
				continue
			# a triangle across a cut: slice it on the plane between its corners' parts
			var set := {}
			for q in parts: set[q] = true
			var plane := Plane()
			if set.has(2) and below > 0 and below < 3: plane = Plane(Vector3.UP, waist)          # the belt
			elif set.has(0) and set.has(1) and below == 0:                                           # a shoulder
				var tx: float = (verts[tri[0]].x + verts[tri[1]].x + verts[tri[2]].x) / 3.0
				plane = Plane(Vector3.RIGHT, cut_l if absf(tx - cut_l) < absf(tx - cut_r) else cut_r)
			else:   # (an arm / leg corner pair: no plane between them; the majority takes it)
				var maj: int = parts[0] if (parts[0] == parts[1] or parts[0] == parts[2]) else parts[1]
				lists[maj].append_array(tri)
				continue
			var tarm: int = 1 if varm[tri[0]] + varm[tri[1]] + varm[tri[2]] >= 2 else 0
			for piece in ed.clip(tri, plane):
				var c := (ed.pos(piece[0]) + ed.pos(piece[1]) + ed.pos(piece[2])) / 3.0
				lists[_region(c, tarm, waist, lo_x, hi_x)].append_array(piece)
		var a_all: Array = ed.arrays()
		var flags: int = (src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) if src is ArrayMesh else 0
		var mat := mi.get_surface_override_material(s)
		if mat == null: mat = src.surface_get_material(s)
		for k in 3:
			if lists[k].is_empty(): continue
			var a2 := a_all.duplicate()
			a2[Mesh.ARRAY_INDEX] = lists[k]
			var m: ArrayMesh = out[PARTS[k]]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2, [], {}, flags)
			m.surface_set_material(m.get_surface_count() - 1, mat)
			used[PARTS[k]] = true
	for p in PARTS:
		if not used[p]: out[p] = null
	_split_cache[key] = out
	return out

# 0 arms, 1 core, 2 legs
static func _region(p: Vector3, arm_bone: int, waist: float, lo_x: float, hi_x: float) -> int:
	if p.y >= waist: return 0 if (p.x > hi_x or p.x < lo_x) else 1
	return 0 if arm_bone == 1 else 2

## Vertex arrays that can grow: a triangle sliced on a plane gets new corners with blended attributes.
class _Edit:
	var a: Array
	var nb: int
	var v: PackedVector3Array
	var n: PackedVector3Array
	var tg: PackedFloat32Array
	var uv: PackedVector2Array
	var uv2: PackedVector2Array
	var col: PackedColorArray
	var bo: PackedInt32Array
	var we: PackedFloat32Array
	func _init(arr: Array, bones_per: int) -> void:
		a = arr
		nb = bones_per
		v = arr[Mesh.ARRAY_VERTEX]
		n = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		tg = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		uv = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		uv2 = arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		col = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		bo = arr[Mesh.ARRAY_BONES]
		we = arr[Mesh.ARRAY_WEIGHTS]
	func pos(i: int) -> Vector3: return v[i]
	# a new corner between i and j at t (skin weights from the nearer one)
	func mid(i: int, j: int, t: float) -> int:
		var k := v.size()
		v.append(v[i].lerp(v[j], t))
		if n.size() > 0: n.append(n[i].lerp(n[j], t).normalized())
		if tg.size() > 0:
			for c in 4: tg.append(lerpf(tg[i * 4 + c], tg[j * 4 + c], t))
		if uv.size() > 0: uv.append(uv[i].lerp(uv[j], t))
		if uv2.size() > 0: uv2.append(uv2[i].lerp(uv2[j], t))
		if col.size() > 0: col.append(col[i].lerp(col[j], t))
		var src := i if t < 0.5 else j
		for c in nb:
			bo.append(bo[src * nb + c])
			we.append(we[src * nb + c])
		return k
	# slice a triangle on a plane: the pieces on both sides, as corner triples
	func clip(tri: Array, pl: Plane) -> Array:
		var pieces: Array = []
		for side in [1.0, -1.0]:
			var poly: Array = []
			for e in 3:
				var i: int = tri[e]
				var j: int = tri[(e + 1) % 3]
				var di: float = pl.distance_to(v[i]) * side
				var dj: float = pl.distance_to(v[j]) * side
				if di >= 0.0: poly.append(i)
				if (di >= 0.0) != (dj >= 0.0):
					var t := di / (di - dj)
					poly.append(mid(i, j, clampf(t, 0.0, 1.0)))
			for f in range(1, poly.size() - 1): pieces.append([poly[0], poly[f], poly[f + 1]])
		return pieces
	func arrays() -> Array:
		var out := a.duplicate()
		out[Mesh.ARRAY_VERTEX] = v
		if n.size() > 0: out[Mesh.ARRAY_NORMAL] = n
		if tg.size() > 0: out[Mesh.ARRAY_TANGENT] = tg
		if uv.size() > 0: out[Mesh.ARRAY_TEX_UV] = uv
		if uv2.size() > 0: out[Mesh.ARRAY_TEX_UV2] = uv2
		if col.size() > 0: out[Mesh.ARRAY_COLOR] = col
		out[Mesh.ARRAY_BONES] = bo
		out[Mesh.ARRAY_WEIGHTS] = we
		return out

## Turn a built mech model (ShipFactory.build of the core's key) into a mech wearing `arms_src`' arms and
## `legs_src`' legs (each an unfitted instance of that mech's scene, or null to keep its own). The mech scenes come
## PRE-CUT (tools/shipkit/mech_bake.gd: Part_arms / Part_core / Part_legs), so this only swaps nodes: no mesh work
## while you play. An uncut model falls back to cutting here (once per mech type, cached).
static func assemble(model: Node3D, arms_src: Node3D, legs_src: Node3D) -> Dictionary:
	var skel := find_skeleton(model)
	var info := {"arms": 0, "core": 0, "legs": 0}
	if skel == null: return info
	var give := {"arms": arms_src, "legs": legs_src}
	for p in ["arms", "legs"]:
		var src: Node3D = give[p]
		if src == null: continue
		var src_skel := find_skeleton(src)
		var k := fit_k(model, src)
		var mine: Array = part_nodes(model, p)
		if mine.is_empty() and part_nodes(model, "core").is_empty():   # (an uncut model: cut its meshes now)
			for mi in skinned_meshes(model): _set_part(mi, skel, p, false)
		for n: Node in mine:
			n.get_parent().remove_child(n)
			n.free()
		var theirs: Array = part_nodes(src, p)
		if theirs.is_empty():
			for omi in skinned_meshes(src):
				var cut := split(omi, src_skel)
				if cut[p] != null: theirs.append([cut[p], omi.skin])
		else:
			theirs = theirs.map(func(m): return [m.mesh, m.skin])
		for pair in theirs:
			var n := MeshInstance3D.new()
			n.name = "Part_" + p
			n.mesh = pair[0]
			n.skin = _named_skin(pair[1], src_skel, k)
			skel.add_child(n)
			n.skeleton = n.get_path_to(skel)
			info[p] += 1
	info["core"] = maxi(1, part_nodes(model, "core").size())
	model.set_meta("mech_parts", info)
	return info

## v13.266 (owner: "switch out the mech's head too"): a core mesh cut once more, at the neck: a HORIZONTAL plane a
## little above the Neck joint (towards the Head joint). [the core without its head, the head] (cached; null when the
## mesh has no part above the neck).
const NECK_CUT := 0.3
## v13.529: a swapped head takes only a column round the neck (a share of the mech's height) instead of a flat cut
## across the whole body; the new head's column is wider and starts lower down its neck so it overlaps the collar.
const HEAD_COL_BODY := 0.09
const HEAD_COL_NEW := 0.13
const NECK_CUT_NEW := -0.6
static var _head_cache := {}
static func split_head(mi: MeshInstance3D, skel: Skeleton3D, mode := 0) -> Array:
	var key := "%d_%d" % [mi.mesh.get_instance_id(), mode]
	if _head_cache.has(key): return _head_cache[key]
	var skin := mi.skin
	var names: Array = []
	for b in skin.get_bind_count():
		var nm := str(skin.get_bind_name(b))
		if nm == "" and skel != null and skin.get_bind_bone(b) >= 0: nm = skel.get_bone_name(skin.get_bind_bone(b))
		names.append(nm)
	var neck := _joint(skin, names, "Neck", Vector3(0, 1e9, 0))
	var headj := _joint(skin, names, "Head", neck + Vector3.UP)
	var cut_y: float = lerpf(neck.y, headj.y, NECK_CUT_NEW if mode == 2 else NECK_CUT)
	var outs := [ArrayMesh.new(), ArrayMesh.new()]
	var used := [false, false]
	var src: Mesh = mi.mesh
	if neck.y > 1e8:
		_head_cache[key] = [null, null]
		return [null, null]
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones = arr[Mesh.ARRAY_BONES]
		var nv := verts.size()
		if nv == 0 or bones == null or (bones as PackedInt32Array).size() == 0: continue
		var nb: int = (bones as PackedInt32Array).size() / nv
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if idx.size() == 0:
			idx.resize(nv)
			for v in nv: idx[v] = v
		var ed := _Edit.new(arr, nb)
		var lists := [PackedInt32Array(), PackedInt32Array()]
		var pl := Plane(Vector3.UP, cut_y)
		# v13.529 (owner: "the mech objects cut opening like under the head"): mode 1 (the body) loses only a column round
		# its neck, mode 2 (the new head) brings a column cut lower down its own neck, so it reaches into the collar.
		var rad: float = 1e9
		if mode == 1: rad = HEAD_COL_BODY * maxf(headj.y, _top_y(verts))
		elif mode == 2: rad = HEAD_COL_NEW * maxf(headj.y, _top_y(verts))
		var nxz := Vector2(neck.x, neck.z)
		if mode > 0:
			for t in idx.size() / 3:
				var tri := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]]
				var cen: Vector3 = (verts[tri[0]] + verts[tri[1]] + verts[tri[2]]) / 3.0
				if Vector2(cen.x, cen.z).distance_to(nxz) > rad:
					lists[0].append_array(tri)
					continue
				var up := 0
				for v in tri: if verts[v].y >= cut_y: up += 1
				if up == 0: lists[0].append_array(tri)
				elif up == 3: lists[1].append_array(tri)
				else:
					for piece in ed.clip(tri, pl):
						var c := (ed.pos(piece[0]) + ed.pos(piece[1]) + ed.pos(piece[2])) / 3.0
						lists[1 if c.y >= cut_y else 0].append_array(piece)
		else:
			for t in idx.size() / 3:
				var tri := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]]
				var up := 0
				for v in tri: if verts[v].y >= cut_y: up += 1
				if up == 0: lists[0].append_array(tri)
				elif up == 3: lists[1].append_array(tri)
				else:
					for piece in ed.clip(tri, pl):
						var c := (ed.pos(piece[0]) + ed.pos(piece[1]) + ed.pos(piece[2])) / 3.0
						lists[1 if c.y >= cut_y else 0].append_array(piece)
		var a_all: Array = ed.arrays()
		var flags: int = (src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) if src is ArrayMesh else 0
		var mat := mi.get_surface_override_material(s)
		if mat == null: mat = src.surface_get_material(s)
		for k in 2:
			if lists[k].is_empty(): continue
			var a2 := a_all.duplicate()
			a2[Mesh.ARRAY_INDEX] = lists[k]
			(outs[k] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2, [], {}, flags)
			(outs[k] as ArrayMesh).surface_set_material((outs[k] as ArrayMesh).get_surface_count() - 1, mat)
			used[k] = true
	var res := [outs[0] if used[0] else null, outs[1] if used[1] else null]
	_head_cache[key] = res
	return res

## v13.529: a dark collar plate over the body's neck cut (the convex outline of the body where the cut runs), riding
## the Neck bone, so no hole into the hollow body shows round the new head.
static func _neck_cap(mi: MeshInstance3D, skel: Skeleton3D) -> MeshInstance3D:
	var skin := mi.skin
	var names: Array = []
	for b in skin.get_bind_count():
		var nm := str(skin.get_bind_name(b))
		if nm == "" and skel != null and skin.get_bind_bone(b) >= 0: nm = skel.get_bone_name(skin.get_bind_bone(b))
		names.append(nm)
	var nb_i := names.find("Neck")
	if nb_i < 0: return null
	var neck := _joint(skin, names, "Neck", Vector3.ZERO)
	var headj := _joint(skin, names, "Head", neck + Vector3.UP)
	var cut_y: float = lerpf(neck.y, headj.y, NECK_CUT)
	var pts := PackedVector2Array()
	var top := 0.0
	for si in mi.mesh.get_surface_count():
		var vv: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		top = maxf(top, _top_y(vv))
	var rad: float = HEAD_COL_BODY * maxf(headj.y, top)
	var band: float = 0.03 * maxf(headj.y, top)
	for si in mi.mesh.get_surface_count():
		var vv: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for p in vv:
			if absf(p.y - cut_y) < band and Vector2(p.x - neck.x, p.z - neck.z).length() < rad: pts.append(Vector2(p.x, p.z))
	if pts.size() < 3: return null
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() < 4: return null
	var cy := cut_y - band * 0.3
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var c := Vector2.ZERO
	for h in hull: c += h
	c /= hull.size()
	for i in hull.size() - 1:
		for q in [c, hull[i], hull[i + 1]]:
			v.append(Vector3(q.x, cy, q.y))
			n.append(Vector3.UP)
			bo.append_array([nb_i, 0, 0, 0])
			we.append_array([1.0, 0.0, 0.0, 0.0])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.09, 0.1)
	mat.metallic = 0.6
	mat.roughness = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	am.surface_set_material(0, mat)
	var cap := MeshInstance3D.new()
	cap.name = "Part_neckcap"
	cap.mesh = am
	cap.skin = _named_skin(skin, skel, 1.0)
	return cap

static var _two := {}
static func _two_sided(m: Material) -> Material:
	if not (m is BaseMaterial3D): return null
	var key := m.get_instance_id()
	if not _two.has(key):
		var m2 := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
		m2.cull_mode = BaseMaterial3D.CULL_DISABLED
		_two[key] = m2
	return _two[key]

static func _top_y(v: PackedVector3Array) -> float:
	var hi := -1e9
	for p in v: hi = maxf(hi, p.y)
	return hi

## the side-to-side width of the triangles a mesh actually uses
static func _used_width(m: ArrayMesh) -> float:
	var lo := 1e9
	var hi := -1e9
	for si in m.get_surface_count():
		var aa := m.surface_get_arrays(si)
		var vv: PackedVector3Array = aa[Mesh.ARRAY_VERTEX]
		for q in (aa[Mesh.ARRAY_INDEX] as PackedInt32Array):
			lo = minf(lo, vv[q].x)
			hi = maxf(hi, vv[q].x)
	return hi - lo if hi > lo else 0.0

## Put another mech's head on this mech: the core's own head is cut off, the other's head (skinned by bone name to this
## skeleton) goes on.
static func swap_head(model: Node3D, head_src: Node3D) -> bool:
	var skel := find_skeleton(model)
	var src_skel := find_skeleton(head_src)
	if skel == null or src_skel == null: return false
	var cores: Array = part_nodes(model, "core")
	if cores.is_empty(): cores = skinned_meshes(model).filter(func(m): return not str(m.name).begins_with("Part_"))
	var old_w := 0.0
	for mi: MeshInstance3D in cores:
		var cut := split_head(mi, skel, 1)
		if cut[1] == null: continue
		var cap := _neck_cap(mi, skel)
		if cap != null:
			skel.add_child(cap)
			cap.skeleton = cap.get_path_to(skel)
		old_w = maxf(old_w, _used_width(cut[1]))
		if cut[0] == null: mi.visible = false
		else:
			mi.mesh = cut[0]
			# (v13.529: both sides drawn, so any edge left open by the cut shows the dark inside, not a see-through hole)
			for s in (cut[0] as ArrayMesh).get_surface_count(): mi.set_surface_override_material(s, _two_sided(cut[0].surface_get_material(s)))
	var k := fit_k(model, head_src)
	var theirs: Array = part_nodes(head_src, "core")
	if theirs.is_empty(): theirs = skinned_meshes(head_src)
	var n_on := 0
	# v13.529: the new head is sized to the one it replaces (by width, kept between 0.85x and 1.6x), so a small head
	# does not sit lost on a big collar with open space round it
	var new_w := 0.0
	for omi: MeshInstance3D in theirs:
		var hc0 := split_head(omi, src_skel, 2)
		if hc0[1] != null: new_w = maxf(new_w, _used_width(hc0[1]))
	var hk := 1.0
	if old_w > 0.0 and new_w > 0.0: hk = clampf(old_w / (new_w * k), 0.85, 1.6)
	for omi: MeshInstance3D in theirs:
		var hc := split_head(omi, src_skel, 2)
		if hc[1] == null: continue
		var n := MeshInstance3D.new()
		n.name = "Part_head"
		n.mesh = hc[1]
		n.skin = _named_skin(omi.skin, src_skel, k * hk)
		skel.add_child(n)
		n.skeleton = n.get_path_to(skel)
		n_on += 1
	return n_on > 0

## The pre-cut part nodes of one part in a mech model.
static func part_nodes(n: Node, part: String, out: Array = []) -> Array:
	if n is MeshInstance3D and str(n.name).begins_with("Part_" + part): out.append(n)
	for c in n.get_children(): part_nodes(c, part, out)
	return out

# Hide one part of the core's own meshes by swapping in the mesh without it.
static func _set_part(mi: MeshInstance3D, skel: Skeleton3D, part: String, keep: bool) -> void:
	if keep: return
	if not mi.has_meta("orig_parts"): mi.set_meta("orig_parts", split(mi, skel))   # (split the ORIGINAL mesh once)
	var parts: Dictionary = mi.get_meta("orig_parts")
	var drop: Array = mi.get_meta("dropped", [])
	if part in drop: return
	drop.append(part)
	mi.set_meta("dropped", drop)
	var keep_parts: Array = PARTS.filter(func(x): return not (x in drop))
	var m := ArrayMesh.new()
	for p in keep_parts:
		var pm: ArrayMesh = parts[p]
		if pm == null: continue
		for s in pm.get_surface_count():
			var flags: int = pm.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.surface_get_arrays(s), [], {}, flags)
			m.surface_set_material(m.get_surface_count() - 1, pm.surface_get_material(s))
	mi.mesh = m
	for s in m.get_surface_count(): mi.set_surface_override_material(s, null)

# A copy of a skin whose binds all carry bone names (so they find the same bones on another mech's skeleton).
## v13.525 (owner: "the head is not fit and the arms gap ... they need to mount better"): frames are modelled at
## different sizes, so a borrowed part is scaled to the body it goes on: every bind is pre-scaled by k (the ratio of
## the two bodies' hips-to-neck spans), so the part's shape round each bone grows or shrinks with the body. k = 1 keeps
## the old behaviour.
static var _named := {}   # [skin id, k] -> its copy with bone names
static func _named_skin(skin: Skin, skel: Skeleton3D, k := 1.0) -> Skin:
	var key := "%d_%.4f" % [skin.get_instance_id(), k]
	if _named.has(key): return _named[key]
	var s2 := Skin.new()
	_named[key] = s2
	var sc := Transform3D(Basis.IDENTITY.scaled(Vector3(k, k, k)), Vector3.ZERO)
	for b in skin.get_bind_count():
		var nm := str(skin.get_bind_name(b))
		if nm == "" and skel != null and skin.get_bind_bone(b) >= 0: nm = skel.get_bone_name(skin.get_bind_bone(b))
		s2.add_named_bind(nm, sc * skin.get_bind_pose(b))
	return s2

## a body's size: its hips-to-neck span in its mesh's own space (0 when the skin lacks the bones)
static func span(mi: MeshInstance3D, skel: Skeleton3D) -> float:
	if mi == null or mi.skin == null: return 0.0
	var names: Array = []
	for b in mi.skin.get_bind_count():
		var nm := str(mi.skin.get_bind_name(b))
		if nm == "" and skel != null and mi.skin.get_bind_bone(b) >= 0: nm = skel.get_bone_name(mi.skin.get_bind_bone(b))
		names.append(nm)
	var hips := _joint(mi.skin, names, "Hips", Vector3.INF)
	var neck := _joint(mi.skin, names, "Neck", Vector3.INF)
	if hips == Vector3.INF or neck == Vector3.INF: return 0.0
	return hips.distance_to(neck)

## the scale for parts from `src` going on `model` (1 when either can't be measured)
static func fit_k(model: Node3D, src: Node3D) -> float:
	var a: Array = skinned_meshes(model)
	var b: Array = skinned_meshes(src)
	if a.is_empty() or b.is_empty(): return 1.0
	var st := span(a[0], find_skeleton(model))
	var ss := span(b[0], find_skeleton(src))
	if st <= 0.0 or ss <= 0.0: return 1.0
	return clampf(st / ss, 0.25, 4.0)
