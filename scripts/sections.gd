class_name Sections
extends RefCounted
## Three-part units: LEFT · CORE · RIGHT.
## Ships: each mesh is split ONCE per model type (cached) into three index sets by which side of the hull a triangle
## sits on, so a destroyed wing is simply hidden (visible = false). Nothing is cut or rebuilt at runtime.
## Mechs: the skinned model is untouched; a destroyed arm is hidden by scaling its UpperArm bone to zero
## (the whole arm and anything in its hand collapse into the shoulder). Arms also swing back with thrust.

const WING_CUT := 0.3 # fraction of the half-width: outside this band a triangle belongs to a wing

static var _split_cache := {} # mesh instance id -> [core, left, right] ArrayMesh

## Prepare a unit's visuals. Returns the handle used by hide/show/point/pose.
static func setup(model: Node3D, is_mech: bool) -> Dictionary:
	if is_mech:
		var sk := _find_skeleton(model)
		if sk:
			var v := {"mech": true, "skel": sk}
			for n in ["LeftUpperArm", "RightUpperArm", "LeftShoulder", "RightShoulder", "UpperChest", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Spine"]:
				v[n] = sk.find_bone(n)
			if v["LeftUpperArm"] >= 0 and v["RightUpperArm"] >= 0:
				v["arm_l"] = 0.0
				v["arm_r"] = 0.0
				return v
	return _split_ship(model)

static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s: return s
	return null

# ---------------------------------------------------------------- ships
static func _split_ship(root: Node3D) -> Dictionary:
	var mis: Array = []
	_collect(root, Transform3D.IDENTITY, mis)
	var box := ShipFactory._aabb(root, Transform3D.IDENTITY)
	var cx := box.get_center().x
	var cut := box.size.x * 0.5 * WING_CUT
	var v := {"mech": false, "l": [], "r": [], "lp": Vector3(cx - box.size.x * 0.36, box.get_center().y, box.get_center().z),
		"rp": Vector3(cx + box.size.x * 0.36, box.get_center().y, box.get_center().z), "half": box.size.x * 0.5,
		"hl": Vector3(cx - cut, box.get_center().y, box.get_center().z), "hr": Vector3(cx + cut, box.get_center().y, box.get_center().z)}   # v13.388: the wing hinges
	for pair in mis:
		var mi: MeshInstance3D = pair[0]
		var xf: Transform3D = pair[1]
		if mi.skin != null: continue
		var key := "%d|%.3f|%.3f" % [mi.mesh.get_instance_id(), cx, cut]
		var parts: Array = _split_cache.get(key, [])
		if parts.is_empty():
			parts = _split_mesh(mi.mesh, xf, cx, cut)
			_split_cache[key] = parts
		if parts[1] == null and parts[2] == null: continue
		mi.mesh = parts[0]
		for k in [1, 2]:
			if parts[k] == null: continue
			var w := MeshInstance3D.new()
			w.mesh = parts[k]
			w.transform = mi.transform
			w.material_override = mi.material_override
			w.cast_shadow = mi.cast_shadow
			w.name = "Wing" + ("L" if k == 1 else "R")
			if str(mi.name).begins_with("Nacelle"):   # v9.8: a tilting engine keeps its pieces on itself so they turn with it
				w.transform = Transform3D.IDENTITY
				mi.add_child(w)
			else:
				mi.get_parent().add_child(w)
			(v["l"] if k == 1 else v["r"]).append(w)
	return v

static func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	if n is Node3D: xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh: out.append([n, xf])
	for c in n.get_children(): _collect(c, xf, out)

## One-time split of a mesh into [core, left, right] by triangle centre (in model space). Vertex arrays are shared
## per section mesh; only the index lists differ.
static func _split_mesh(mesh: ArrayMesh, xf: Transform3D, cx: float, cut: float) -> Array:
	var out := [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	var used := [false, false, false]
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for i in verts.size(): idx[i] = i
		var sets := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for t in range(0, idx.size() - 2, 3):
			var c: Vector3 = xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)
			var k := 0
			if c.x < cx - cut: k = 1
			elif c.x > cx + cut: k = 2
			sets[k].append(idx[t])
			sets[k].append(idx[t + 1])
			sets[k].append(idx[t + 2])
		for k in 3:
			if sets[k].is_empty(): continue
			var a2 := arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = sets[k]
			(out[k] as ArrayMesh).add_surface_from_arrays(mesh.surface_get_primitive_type(s), a2)
			(out[k] as ArrayMesh).surface_set_material((out[k] as ArrayMesh).get_surface_count() - 1, mesh.surface_get_material(s))
			used[k] = true
	for k in 3:
		if not used[k]: out[k] = null
	if out[0] == null: out[0] = ArrayMesh.new()
	return out

# ---------------------------------------------------------------- shared
## Hide (destroyed) or show (repaired) one side: "l" or "r".
static func set_side_visible(v: Dictionary, side: String, on: bool) -> void:
	if v.is_empty() or not v.has("mech"): return
	if v["mech"]:
		var sk: Skeleton3D = v["skel"]
		var b: int = v["LeftUpperArm" if side == "l" else "RightUpperArm"]
		if is_instance_valid(sk) and b >= 0: sk.set_bone_pose_scale(b, Vector3.ONE if on else Vector3.ONE * 0.0001)
		v["gone_" + side] = not on
		return
	for w in v[side]:
		if is_instance_valid(w): (w as Node3D).visible = on

## World position of a side (arm/shoulder or wing middle), for explosions and sparks.
static func side_point(v: Dictionary, side: String, model: Node3D) -> Vector3:
	if v.is_empty() or not v.has("mech"): return model.global_position   # (v13.597: the pilot on foot has no wings or arms to spark)
	if v["mech"]:
		var sk: Skeleton3D = v["skel"]
		var b: int = v["LeftShoulder" if side == "l" else "RightShoulder"]
		if b < 0: b = v["LeftUpperArm" if side == "l" else "RightUpperArm"]
		return sk.global_transform * sk.get_bone_global_pose(b).origin
	return model.global_transform * (v["lp"] if side == "l" else v["rp"])

## Which section a hit lands on, from the hit point: "l", "r" or "core".
static func side_of_hit(v: Dictionary, unit: Node3D, hit: Vector3, radius: float) -> String:
	var lx := unit.to_local(hit).x
	var band := radius * 0.22
	if lx < -band: return "l"
	if lx > band: return "r"
	return "core"

## Mech flight posture: arms swing back with speed/boost/warp (degrees), returning smoothly to neutral.
## tuck 0..1 folds the mech into a compact block (arms forward over the chest, knees up) for the transformation.
static func pose_mech(v: Dictionary, back_deg: float, dt: float, tuck := 0.0, arms_only := false) -> void:
	if v.is_empty() or not v.get("mech", false): return
	if v.get("anim_hold", false): return   # v13.158: a sword move is playing on the body (space.gd _animate_moves)
	var sk: Skeleton3D = v["skel"]
	if not is_instance_valid(sk): return
	for side in ["l", "r"]:
		var cur: float = v["arm_" + side]
		cur = lerpf(cur, back_deg, minf(1.0, dt * 2.2))   # heavy: eases in and out
		v["arm_" + side] = cur
		var pre := "Left" if side == "l" else "Right"
		_bend(sk, v[pre + "UpperArm"], cur - tuck * 95.0)                 # tuck: arms fold forward over the chest
		if arms_only: continue   # (v13.373: the legs are walking a real clip)
		_bend(sk, v.get(pre + "UpperLeg", -1), -tuck * 85.0)             # knees up
		_bend(sk, v.get(pre + "LowerLeg", -1), tuck * 110.0)             # shins fold back
	if not arms_only: _bend(sk, v.get("Spine", -1), -tuck * 25.0)        # hunch

## v13.373 (owner: "every animation that you manually prompting needs to go"): a mech on its feet walks, runs and
## stands with real animator-made clips (AnimLib: a heavy walk, the run, the idle), the phase following the ground it
## covers so the feet don't slide; scaled from the mech's own height. False when its skeleton can't take the clips
## (then the old stride stays). `speed` in m/s.
static func walk_mech(v: Dictionary, dt: float, speed: float) -> bool:
	if v.is_empty() or not v.get("mech", false): return false
	if v.get("anim_hold", false): return true
	var sk: Skeleton3D = v.get("skel")
	if sk == null or not is_instance_valid(sk): return false
	if not v.has("walk_drv") or v.get("walk_skel") != sk:
		var drv = AnimLib.Driver.new()
		v["walk_drv"] = drv if (drv.setup(sk) and AnimLib.has(Data.MECH_WALK_CLIP)) else false
		v["walk_skel"] = sk
		v["walk_state"] = {}
	var d = v["walk_drv"]
	if not (d is RefCounted): return false
	var hip_world: float = d.hip_h * sk.global_transform.basis.get_scale().y
	var human: float = speed * 0.95 / maxf(hip_world, 0.1)   # (as fast as a person with 0.95 m legs would be going)
	var pose := AnimLib.locomotion(v["walk_state"], dt, human, 0.95, Data.MECH_WALK_CLIP, Data.MECH_RUN_CLIP, Data.MECH_IDLE_CLIP)
	d.apply(pose, dt, 10.0)
	return true

## v13.387 (owner, Dec 2: "Robotech Battlecry ... good movement with the mech, good aiming ... he comes in at a silly
## pose ... hold his weapon correctly ... fly correctly"): the player's mech is two layers of real animator-made clips
## (Quaternius UAL 1 & 2, CC0, baked into AnimLib), the way shooters do it:
##   legs: on the ground the walk / run / idle by speed with the side-step strafe blended in by how much you go sideways;
##         in the air the airborne hover (knees bent), the strafe-in-air lean from the dodge clips when you boost aside.
##   upper body: the two-handed gun hold (both hands on the rifle), the shot clip while firing, the whole torso and both
##         arms turned toward the target or the crosshair (an "aim offset": yaw over the waist and spine, pitch with it).
## `aim` = Vector2(yaw, pitch) in radians, relative to the mech's own front. False if its skeleton can't take clips.
static func mech_layers(v: Dictionary, dt: float, speed: float, side: float, grounded: bool, aim: Vector2, firing: bool) -> bool:
	if v.is_empty() or not v.get("mech", false): return false
	if v.get("anim_hold", false): return true
	var sk: Skeleton3D = v.get("skel")
	if sk == null or not is_instance_valid(sk): return false
	if not v.has("walk_drv") or v.get("walk_skel") != sk:
		var drv = AnimLib.Driver.new()
		v["walk_drv"] = drv if (drv.setup(sk) and AnimLib.has(Data.MECH_WALK_CLIP)) else false
		v["walk_skel"] = sk
		v["walk_state"] = {}
	var d = v["walk_drv"]
	if not (d is RefCounted) or not AnimLib.has(Data.MECH_GUN_HOLD_CLIP): return false
	var st: Dictionary = v["walk_state"]
	st["lt"] = float(st.get("lt", 0.0)) + dt
	var t: float = st["lt"]
	var legs: Dictionary
	if grounded:
		var hip_world: float = d.hip_h * sk.global_transform.basis.get_scale().y
		var human: float = speed * 0.95 / maxf(hip_world, 0.1)
		legs = AnimLib.locomotion(st, dt, human, 0.95, Data.MECH_WALK_CLIP, Data.MECH_RUN_CLIP, Data.MECH_IDLE_CLIP)
		var sk_k := clampf(absf(side) / maxf(0.5, speed), 0.0, 1.0) * clampf(speed / 2.0, 0.0, 1.0)
		if sk_k > 0.05:   # side-stepping: the strafe clip, its phase from the walk's
			var sc: String = Data.MECH_STRAFE_R_CLIP if side > 0.0 else Data.MECH_STRAFE_L_CLIP
			legs = AnimLib.mix(legs, AnimLib.sample(sc, float(st.get("ph", 0.0)) * AnimLib.length(sc)), sk_k)
	else:
		legs = face_forward(AnimLib.sample(Data.MECH_AIR_CLIP, t))   # v13.392: the hover clip flies turned ~76 deg; straightened
		var sd := clampf(side / 30.0, -1.0, 1.0)   # boosting aside: the body leans into the dodge
		if absf(sd) > 0.05:
			var dc: String = Data.MECH_DODGE_R_CLIP if sd > 0.0 else Data.MECH_DODGE_L_CLIP
			legs = AnimLib.mix(legs, AnimLib.sample(dc, AnimLib.length(dc) * 0.35), absf(sd) * 0.6)
	var upper := AnimLib.sample(Data.MECH_GUN_SHOOT_CLIP if firing else Data.MECH_GUN_HOLD_CLIP, t)
	var pose := legs.duplicate()
	for k in ["Waist", "Spine01", "Spine02", "Head", "L_Upperarm", "L_Forearm", "R_Upperarm", "R_Forearm"]:
		if upper.has(k): pose[k] = upper[k]
	# the aim offset, eased so the torso swings like something heavy
	var cur: Vector2 = v.get("aim_cur", Vector2.ZERO)
	var want := Vector2(clampf(aim.x, -Data.MECH_AIM_YAW_MAX, Data.MECH_AIM_YAW_MAX), clampf(aim.y, -Data.MECH_AIM_PITCH_MAX, Data.MECH_AIM_PITCH_MAX))
	cur = cur.lerp(want, minf(1.0, dt * Data.MECH_AIM_RATE))
	v["aim_cur"] = cur
	var Q := Quaternion(Vector3.UP, cur.x) * Quaternion(Vector3(0, 0, 1), cur.y)   # (character axes: +X forward, +Y up, +Z right)
	if Data.MECH_AIM_ARMS:
		for k in ["L_Upperarm", "L_Forearm", "R_Upperarm", "R_Forearm"]:
			if pose.has(k): pose[k] = (Q * (pose[k] as Vector3)).normalized()
	var share := {"Waist": 0.35, "Spine01": 0.35, "Spine02": 0.3}
	for k in share:
		pose[k] = Quaternion().slerp(Q, share[k]) * (pose.get(k, Quaternion()) as Quaternion)
	d.apply(pose, dt, Data.MECH_ANIM_RATE)
	hold_rifle(v, sk, true)
	return true

## v13.393 (owner: "it needs to hold the rifle"): the owner's mech gun (the one the cockpit view shows) in the mech's
## hands: its grip in the right hand, the barrel running out past the left hand (both placed by the clip).
static func hold_rifle(v: Dictionary, sk: Skeleton3D, on: bool) -> void:
	var g: Node3D = v.get("rifle")
	if g == null or not is_instance_valid(g):
		if not on or not ResourceLoader.exists(Data.FPV_GUN_MODEL): return
		var ps := load(Data.FPV_GUN_MODEL) as PackedScene
		if ps == null: return
		g = Node3D.new()
		g.name = "MechRifle"
		var inst: Node3D = ps.instantiate()
		g.add_child(inst)
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		inst.rotation.y = deg_to_rad(Data.FPV_GUN_YAW)   # (barrel along -Z)
		inst.position = -(Basis(Vector3.UP, deg_to_rad(Data.FPV_GUN_YAW)) * box.get_center())
		g.set_meta("length", maxf(maxf(box.size.z, box.size.x), 0.01))   # v13.578: its long side, whichever axis the model lies along
		g.top_level = true
		g.set_meta("no_box", true)
		sk.add_child(g)
		v["rifle"] = g
	g.visible = on
	if not on:
		_arm_ik_clear(v, sk)
		return
	var hr := sk.find_bone("RightHand")
	var hl := sk.find_bone("LeftHand")
	var ur := sk.find_bone("RightUpperArm")
	var ul := sk.find_bone("LeftUpperArm")
	if hr < 0 or hl < 0 or ur < 0 or ul < 0: return
	# v13.578 (owner: "I don't think I've even seen its weapons ... it should be holding a rifle. Correctly."): the clip
	# brings both arms up, but a mech's shoulders are far wider than a person's, so the hands stayed a shoulder-width
	# apart with a small gun riding on one of them. Now the rifle is sized to the mech and carried at its right side,
	# and each arm is bent (shoulder, elbow) so the right hand is on the grip and the left hand on the fore-end.
	var G: Transform3D = sk.global_transform
	var sr: Vector3 = G * sk.get_bone_global_pose_no_override(ur).origin
	var sl: Vector3 = G * sk.get_bone_global_pose_no_override(ul).origin
	var up: Vector3 = sk.global_basis.y.normalized()
	var side: Vector3 = sr - sl
	var W: float = side.length()
	if W < 0.01: return
	side = (side - up * side.dot(up)).normalized()   # the mech's right
	var fwd: Vector3 = up.cross(side).normalized()    # its front
	var ac: Vector2 = v.get("aim_cur", Vector2.ZERO)
	var dir := fwd.rotated(up, ac.x)
	var rgt := dir.cross(up)
	if rgt.length() > 0.01: dir = dir.rotated(rgt.normalized(), ac.y)
	dir = dir.normalized()
	var hip := sk.find_bone("Hips")
	var head := sk.find_bone("Head")
	var tall := 2.0
	if hip >= 0 and head >= 0:   # (the mech's height in the world: hips to head x 2.2; with feet, the real foot-to-head height)
		tall = ((G * sk.get_bone_global_rest(head).origin) - (G * sk.get_bone_global_rest(hip).origin)).length() * 2.2
		var ft := sk.find_bone("LeftFoot")
		if ft >= 0: tall = maxf(tall, ((G * sk.get_bone_global_rest(head).origin) - (G * sk.get_bone_global_rest(ft).origin)).dot(up) * 1.12)
	var L: float = tall * Data.MECH_RIFLE_LEN_K
	var k: float = L / float(g.get_meta("length"))
	var lr := sk.find_bone("RightLowerArm")
	var ll := sk.find_bone("LeftLowerArm")
	var arm := W
	if lr >= 0: arm = ((sk.get_bone_global_rest(lr).origin - sk.get_bone_global_rest(ur).origin).length() + (sk.get_bone_global_rest(hr).origin - sk.get_bone_global_rest(lr).origin).length()) * G.basis.get_scale().x
	var mid: Vector3 = (sr + sl) * 0.5
	var grip: Vector3 = mid + side * W * Data.MECH_RIFLE_SIDE_K - up * W * Data.MECH_RIFLE_DROP_K + dir * arm * Data.MECH_RIFLE_REACH_K
	var centre: Vector3 = grip + dir * L * Data.MECH_RIFLE_GRIP_K
	g.global_transform = Transform3D(Basis.looking_at(dir, up).scaled(Vector3.ONE * k), centre)
	# the left hand on the fore-end, as far forward as that arm can reach
	var fore: Vector3 = grip + dir * L * Data.MECH_RIFLE_FORE_K
	var step := 0
	while (fore - sl).length() > arm * 0.97 and step < 8:
		fore -= dir * L * 0.05
		step += 1
	g.set_meta("dbg", [tall, L, W, arm, step])
	g.set_meta("grip", grip)
	g.set_meta("fore", fore)
	g.set_meta("muzzle", centre + dir * L * 0.5)
	if lr >= 0 and ll >= 0:
		_arm_ik(v, sk, ur, lr, hr, grip, -up + side * 0.6)
		_arm_ik(v, sk, ul, ll, hl, fore, -up - side * 0.6)

## Bend one arm (shoulder, elbow) so its hand is at `target` (world), the elbow leaning toward `pole`.
static func _arm_ik(v: Dictionary, sk: Skeleton3D, a: int, b: int, c: int, target: Vector3, pole: Vector3) -> void:
	var Gi: Transform3D = sk.global_transform.affine_inverse()
	var ta: Transform3D = sk.get_bone_global_pose_no_override(a)
	var tb: Transform3D = sk.get_bone_global_pose_no_override(b)
	var tc: Transform3D = sk.get_bone_global_pose_no_override(c)
	var t: Vector3 = Gi * target
	var pl: Vector3 = (Gi.basis * pole).normalized()
	var l1: float = (tb.origin - ta.origin).length()
	var l2: float = (tc.origin - tb.origin).length()
	var to: Vector3 = t - ta.origin
	var dist: float = clampf(to.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.999)
	var n: Vector3 = to.normalized()
	var x: float = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)   # how far along the reach the elbow sits
	var h: float = sqrt(maxf(l1 * l1 - x * x, 0.0))
	var pp: Vector3 = pl - n * pl.dot(n)
	if pp.length() < 0.001: pp = n.cross(Vector3.RIGHT)
	var elbow: Vector3 = ta.origin + n * x + pp.normalized() * h
	var hand: Vector3 = ta.origin + n * dist
	var q1 := Quaternion((tb.origin - ta.origin).normalized(), (elbow - ta.origin).normalized())
	var na := Transform3D(Basis(q1) * ta.basis, ta.origin)
	var tb1 := Transform3D(Basis(q1) * tb.basis, elbow)
	var c1: Vector3 = elbow + Basis(q1) * (tc.origin - tb.origin)
	var q2 := Quaternion((c1 - elbow).normalized(), (hand - elbow).normalized())
	var nb := Transform3D(Basis(q2) * tb1.basis, elbow)
	var nc := Transform3D(Basis(q2) * Basis(q1) * tc.basis, hand)
	sk.set_bone_global_pose_override(a, na, 1.0, true)
	sk.set_bone_global_pose_override(b, nb, 1.0, true)
	sk.set_bone_global_pose_override(c, nc, 1.0, true)
	v["arm_ik"] = true

static func _arm_ik_clear(v: Dictionary, sk: Skeleton3D) -> void:
	if not v.get("arm_ik", false) or sk == null or not is_instance_valid(sk): return
	for n in ["RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand"]:
		var i := sk.find_bone(n)
		if i >= 0: sk.set_bone_global_pose_override(i, Transform3D.IDENTITY, 0.0, false)
	v["arm_ik"] = false

## v13.392 (owner's picture: the mech flew side-on): take a clip's turn about the up axis out of its hips, and turn
## every limb back with it, so the body faces the way the mech flies (lean and roll kept).
static func face_forward(pose: Dictionary) -> Dictionary:
	if not pose.has("Hip"): return pose
	var q: Quaternion = pose["Hip"]
	var tw := Quaternion(0.0, q.y, 0.0, q.w)
	if tw.length_squared() < 1e-8: return pose
	tw = tw.normalized()
	var inv := tw.inverse()
	var out := pose.duplicate()
	out["Hip"] = (inv * q).normalized()
	for k in out:
		if out[k] is Vector3: out[k] = inv * (out[k] as Vector3)
	return out

## v13.388 (owner: "real animation transformation, not just barrel roll ... wings folding inward"): each wing swings
## on its hinge where the wing meets the body: swept back, then folded up and over the body. k 0 = flight, 1 = folded.
static func fold_wings(v: Dictionary, model: Node3D, k: float) -> void:
	if v.is_empty() or v.get("mech", true) or not is_instance_valid(model): return
	if not v.has("wing_rest"):
		var rest := {}
		for side in ["l", "r"]:
			for w in v[side]:
				if is_instance_valid(w): rest[w.get_instance_id()] = (w as Node3D).transform
		v["wing_rest"] = rest
	var rest: Dictionary = v["wing_rest"]
	var inv := model.global_transform.affine_inverse()
	for side in ["l", "r"]:
		var sg := -1.0 if side == "l" else 1.0
		var h: Vector3 = v.get("h" + side, Vector3.ZERO)
		var R := Basis(Vector3(0, 0, 1), sg * deg_to_rad(Data.TRANSFORM_WING_FOLD_DEG) * k) * Basis(Vector3.UP, -sg * deg_to_rad(Data.TRANSFORM_WING_SWEEP_DEG) * k)
		var H := Transform3D(Basis(), h) * Transform3D(R, Vector3.ZERO) * Transform3D(Basis(), -h)
		for w in v[side]:
			if not is_instance_valid(w) or not rest.has(w.get_instance_id()): continue
			var P: Transform3D = inv * (w.get_parent() as Node3D).global_transform
			(w as Node3D).transform = P.affine_inverse() * H * P * (rest[w.get_instance_id()] as Transform3D)

## v13.388: the mech folds for the change: legs tucked (the CC0 tuck clip), arms folded in across the chest (the CC0
## fold-arms clip). k 0 = its flying pose with the rifle up, 1 = folded tight.
static func mech_fold(v: Dictionary, dt: float, k: float) -> bool:
	if v.is_empty() or not v.get("mech", false): return false
	if not mech_layers(v, 0.0, 0.0, 0.0, false, Vector2.ZERO, false): return false   # (sets up the driver)
	var d = v["walk_drv"]
	if not AnimLib.has(Data.MECH_FOLD_LEG_CLIP) or not AnimLib.has(Data.MECH_FOLD_ARM_CLIP): return false
	var open := face_forward(AnimLib.sample(Data.MECH_AIR_CLIP, 0.0))
	var hold := AnimLib.sample(Data.MECH_GUN_HOLD_CLIP, 0.0)
	for b in ["Waist", "Spine01", "Spine02", "Head", "L_Upperarm", "L_Forearm", "R_Upperarm", "R_Forearm"]:
		if hold.has(b): open[b] = hold[b]
	var shut := face_forward(AnimLib.sample(Data.MECH_FOLD_LEG_CLIP, AnimLib.length(Data.MECH_FOLD_LEG_CLIP) * 0.5))
	var arms := AnimLib.sample(Data.MECH_FOLD_ARM_CLIP, AnimLib.length(Data.MECH_FOLD_ARM_CLIP) * 0.7)
	for b in ["L_Upperarm", "L_Forearm", "R_Upperarm", "R_Forearm", "Head"]:
		if arms.has(b): shut[b] = arms[b]
	d.apply(AnimLib.mix(open, shut, clampf(k, 0.0, 1.0)), dt, 40.0)
	hold_rifle(v, v.get("walk_skel"), k < 0.5)   # v13.393: the rifle stows as it folds
	return true

## v1.8n: a walking stride: the legs swing opposite ways by `deg` (0 = standing).
static func stride(v: Dictionary, deg: float) -> void:
	if v.is_empty() or not v.get("mech", false): return
	if v.get("anim_hold", false): return
	var sk: Skeleton3D = v["skel"]
	if not is_instance_valid(sk): return
	_bend(sk, v.get("LeftUpperLeg", -1), deg)
	_bend(sk, v.get("RightUpperLeg", -1), -deg)
	_bend(sk, v.get("LeftLowerLeg", -1), maxf(0.0, -deg) * 0.8)
	_bend(sk, v.get("RightLowerLeg", -1), maxf(0.0, deg) * 0.8)

## Rotate a bone about the skeleton's sideways axis (positive = toward the back), relative to its rest pose.
static func _bend(sk: Skeleton3D, b: int, deg: float) -> void:
	if b < 0: return
	var rest := sk.get_bone_rest(b)
	var grest := sk.get_bone_global_rest(b)
	var axis := (grest.basis.inverse() * Vector3.RIGHT).normalized()
	sk.set_bone_pose_rotation(b, rest.basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad(deg)))
