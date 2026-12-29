class_name CardRooms
## v13.597 (owner, Dec 27 2026: "put your 3D rooms into the real game"): a ship made of the Homelancer Tabletop's own finished
## rooms (docs/HANDOFF_TABLETOP_ROOMS.md). tools/shipgen/from_tabletop.py lays the cards out and tools/shipgen/tabletop_pieces.gd
## makes the light meshes. The boarding engine still runs the ship (rooms, doors, lifts, guards, map); this file shows a room's
## piece in place of the engine's own walls and makes it solid: its outline is a line you can't cross, and the furniture and
## everything outside the walls are boxes (they stop shots too). The light is baked into the pieces, so they cost no lamps.

static var _mats := {}
static var _pending: Array = []   # [node, path] waiting for the pack
static var _hooked := false
static var placed := 0            # (tests)

static func pack_of(R: Dictionary) -> String: return str(R["glb"]).get_base_dir().get_file()

static func build(root: Node3D, boxes: Array, segs: Array, k: String, R: Dictionary) -> void:
	var y := float(R["y"][0])
	var n := MeshInstance3D.new()
	n.name = "Card_" + k
	n.position = Vector3(float(R["at"][0]), y, float(R["at"][1]))
	n.rotation.y = -PI * 0.5 * float(R.get("turn", 0))
	var g := GiantDeck.k()   # v13.649: 1, or a machine faction's size
	n.scale = Vector3.ONE * g
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("room", k)
	n.set_meta("card", str(R["card"]))
	root.add_child(n)
	_show(n, str(R["glb"]))
	for d in R.get("cdoors", []): _frame_light(root, k, d, y)
	for d in R.get("plugs", []): _plug(root, boxes, k, d, y)
	# solid: every edge of the outline but the doorways, then the boxes
	var ol := Boarding.outline(k)
	for i in ol.size():
		var a := ol[i]
		var b := ol[(i + 1) % ol.size()]
		if _is_door(R, a, b): continue
		segs.append([root, a, b, y - 2.0, y + maxf(60.0, float(R["h"]) + 4.0)])
	close_gaps(R)
	var deep := 4.0 if g <= 1.0 else 80.0   # (machine size: a truck is so wide that the nearest way out of its box was down through the floor, and a mech knocked into one stayed in it)
	for s in R.get("solid", []):
		# [what holds it, the box you can't walk through (always tall: he stands with his middle 6 m up), its real top: a shot, a look and the camera go over a low table]
		boxes.append([root, AABB(Vector3(float(s[0]), y - deep, float(s[2])), Vector3(float(s[1]) - float(s[0]), deep - 4.0 + (maxf(64.0, float(R["h"]) + 8.0) if float(s[4]) > 20.0 * g else 40.0 if g <= 1.0 else float(s[4]) + 4.0), float(s[3]) - float(s[2]))), y + (float(s[4]) if g <= 1.0 else minf(float(s[4]), float(R["h"]) + 4.0))])   # (grown, a wall reached up into the next floor: an unseen wall that ate your shots there)

static func _is_door(R: Dictionary, a: Vector2, b: Vector2) -> bool:
	for d in R.get("cdoors", []):
		var at := float(d[1])
		var lo := float(d[2]) - 0.3 * GiantDeck.k()
		var hi := float(d[3]) + 0.3 * GiantDeck.k()
		if str(d[0]) == "x" and absf(a.x - at) < 0.3 and absf(b.x - at) < 0.3 and minf(a.y, b.y) >= lo and maxf(a.y, b.y) <= hi: return true
		if str(d[0]) == "z" and absf(a.y - at) < 0.3 and absf(b.y - at) < 0.3 and minf(a.x, b.x) >= lo and maxf(a.x, b.x) <= hi: return true
	return false

static func _show(n: MeshInstance3D, path: String) -> void:
	if not ResourceLoader.exists(path):   # (the pack isn't down yet: the room appears the moment it lands)
		_pending.append([n, path])
		if not _hooked:
			_hooked = true
			Packs.pack_ready.connect(_on_pack)
		Packs.request(path.get_base_dir().get_file())
		return
	var mesh = load(path)
	if not (mesh is ArrayMesh): return
	n.mesh = mesh
	var look := str(Boarding.INFO.get("look", ""))
	if Data.CARD_LOOKS.has(look) and path.get_file().begins_with("S04"): _own_fighters(n, look)
	for s in (mesh as ArrayMesh).get_surface_count():
		if Data.CARD_LOOKS.has(look) and (mesh as ArrayMesh).surface_get_name(s) in IMPERIUM_FIGHTERS and n.get_child_count() > 0:
			n.set_surface_override_material(s, _nothing())
			continue
		n.set_surface_override_material(s, _mat(path.get_base_dir(), (mesh as ArrayMesh).surface_get_name(s), "" if path.get_file().begins_with("S27") else str(Boarding.INFO.get("look", ""))))   # (the red card's hall stays red)
	placed += 1

## v13.609: the hangar card is painted with two Imperium fighters: in another faction's hangar its own Level 2 and 3 stand in their places
const IMPERIUM_FIGHTERS := ["x19ed77fab1.webp", "x443768dcc3.webp"]
const FIGHTER_SPOTS := [[-18.0, -14.2, "L2"], [18.0, -14.2, "L3"]]   # m from the card's middle (18.8 m across)
static func _own_fighters(n: MeshInstance3D, look: String) -> void:
	for f in FIGHTER_SPOTS:
		var p := "res://assets/ships/fighters/HL_%s_Fighter_%s.glb" % [look.capitalize(), f[2]]
		if not ResourceLoader.exists(p): return   # (its pack comes with the escort outside: it is here by the time you board)
	for f in FIGHTER_SPOTS:
		var inst: Node3D = (load("res://assets/ships/fighters/HL_%s_Fighter_%s.glb" % [look.capitalize(), f[2]]) as PackedScene).instantiate()
		var bb := PilotRig._aabb(inst)
		var k := 18.8 / maxf(0.01, maxf(bb.size.x, bb.size.z))
		inst.scale = Vector3.ONE * k
		inst.position = Vector3(float(f[0]) - bb.get_center().x * k, 1.2 - bb.position.y * k, float(f[1]) - bb.get_center().z * k)
		n.add_child(inst)
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var src = mi.mesh.surface_get_material(s)
				if src is BaseMaterial3D:   # (the rooms have no lamps: it carries its own light, like them)
					var m := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					m.albedo_color = Color(0.85, 0.85, 0.85)
					mi.set_surface_override_material(s, m)

static func _nothing() -> Material:
	if not _mats.has("none"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.albedo_color = Color(0, 0, 0, 0)
		_mats["none"] = m
	return _mats["none"]

static func _on_pack(_name: String) -> void:
	var still: Array = []
	for it in _pending:
		if not is_instance_valid(it[0]): continue
		if ResourceLoader.exists(str(it[1])): _show(it[0], str(it[1]))
		else: still.append(it)
	_pending = still

static func reset() -> void: _pending = []

## the picture times the light baked on the corners; "flat" has its colours on the corners as well
static func _mat(dir: String, pic: String, look := "") -> Material:
	if not Data.CARD_LOOKS.has(look): look = ""
	var key := pic + "|" + look
	if _mats.has(key): return _mats[key]
	if look != "":
		if _look_shader == null:
			_look_shader = Shader.new()
			_look_shader.code = LOOK
		var sm := ShaderMaterial.new()
		sm.shader = _look_shader
		sm.set_shader_parameter("room_light", Data.CARD_ROOM_LIGHT.r)
		sm.set_shader_parameter("accent", Vector3(Data.CARD_LOOKS[look][0].r, Data.CARD_LOOKS[look][0].g, Data.CARD_LOOKS[look][0].b))
		sm.set_shader_parameter("metal", Vector3(Data.CARD_LOOKS[look][1].r, Data.CARD_LOOKS[look][1].g, Data.CARD_LOOKS[look][1].b))
		sm.set_shader_parameter("tech", 1.0 if GiantDeck.is_giant(look) else 0.0)
		sm.set_shader_parameter("has_pic", pic != "flat")
		if pic != "flat": sm.set_shader_parameter("pic", load(dir + "/tex/" + pic))
		_mats[key] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Data.CARD_ROOM_LIGHT
	if pic != "flat":
		m.albedo_texture = load(dir + "/tex/" + pic)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

## v13.609: the same room in another faction's colours: what is red (stripes, lamps, red light) turns into its colour, the bare metal takes its tone.
## Orange, yellow, green and the screens stay as they are. No pictures of its own, so it costs no download.
static var _look_shader: Shader
const LOOK := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_pic = true;
uniform float room_light = 1.0;
uniform vec3 accent = vec3(1.0, 0.1, 0.1);
uniform vec3 metal = vec3(1.0);
uniform float tech = 0.0;   // v13.649: a machine faction: polished dark plates with running lines of light
varying vec3 wp;
varying vec3 wn;
float redness(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float d = mx - min(c.r, min(c.g, c.b));
	return smoothstep(0.45, 0.72, d / max(mx, 0.0001)) * step(mx - 0.0001, c.r) * (1.0 - smoothstep(0.12, 0.34, abs(c.g - c.b) / max(d, 0.0001)));
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec3 c = COLOR.rgb * room_light;
	float red = 0.0;
	if (has_pic) {
		vec3 t = texture(pic, UV).rgb;
		red = redness(t);   // (red paint, whatever light is on it)
		c *= t;
	}
	red = max(red, redness(c));   // (and red light)
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.0001);
	ALBEDO = mix(c * mix(vec3(1.0), metal, 1.0 - smoothstep(0.3, 0.7, sat)), accent * mx * 1.15 + vec3(mn * 0.5), red);
	if (tech > 0.0) {
		float l = dot(ALBEDO, vec3(0.3, 0.55, 0.15));
		ALBEDO = mix(ALBEDO, vec3(mix(l, l * l * 1.6, 0.55) * 1.15 + 0.03) * metal, (1.0 - red) * (1.0 - smoothstep(0.45, 0.85, sat)));   // (bare metal: darker darks, brighter edges)
		vec3 an = abs(wn);
		vec2 q = (an.y > 0.6) ? wp.xz : ((an.x > an.z) ? wp.zy : wp.xy);   // (the plates of the wall you look at)
		vec2 cell = floor(q / 14.0);
		vec2 f = fract(q / 14.0);
		float r = hash(cell);
		float across = (r < 0.5) ? f.y : f.x;
		float along = (r < 0.5) ? q.x : q.y;
		float w = max(fwidth(q.x) + fwidth(q.y), 0.02) / 14.0;
		float line = step(0.62, hash(cell + 7.0)) * (1.0 - smoothstep(0.012, 0.012 + w * 1.5, abs(across - 0.5)));
		float seam = 1.0 - smoothstep(0.006, 0.006 + w * 1.5, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		float near = 1.0 - smoothstep(0.1, 0.5, w * 10.0);
		float run = 0.35 + 0.9 * pow(0.5 + 0.5 * sin(along * 0.12 - TIME * 3.0 + r * 40.0), 6.0);
		ALBEDO *= 1.0 - 0.45 * seam * near;
		ALBEDO += accent * line * run * near;
	}
}
"""

## the light strips on a door's frame: green is open to everyone, else the colour of the card it needs
static func _frame_light(root: Node3D, k: String, d: Array, y: float) -> void:
	var need := int(d[6])
	var col: Color = ShipInterior.KEY_COL[need] if need > 0 else Color(0.62, 0.77, 0.91)
	var ax: bool = str(d[0]) == "x"
	var r: Array = Boarding.ROOMS[k]["r"]
	var c := (float(r[0]) + float(r[1])) * 0.5 if ax else (float(r[2]) + float(r[3])) * 0.5
	var g := GiantDeck.k()
	var face := float(d[1]) + (2.92 if c > float(d[1]) else -2.92) * g   # (just proud of the frame, on this room's side)
	var lo := float(d[2])
	var hi := float(d[3])
	var h := float(d[4])
	for q in [[lo + 0.14 * g, h * 0.5, 0.26 * g, h * 0.78], [hi - 0.14 * g, h * 0.5, 0.26 * g, h * 0.78], [(lo + hi) * 0.5, h + 0.42 * g, (hi - lo) * 0.5, 0.24 * g]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, float(q[3]), float(q[2])) if ax else Vector3(float(q[2]), float(q[3]), 0.12)
		mi.mesh = bm
		mi.material_override = ShipFactory.mat(col, true)
		mi.position = Vector3(face, y + float(q[1]), float(q[0])) if ax else Vector3(float(q[0]), y + float(q[1]), face)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("room", k)
		root.add_child(mi)

## a doorway of the card that leads nowhere on this ship: shut for good (the door picture, no light: it never opens)
static func _plug(root: Node3D, boxes: Array, k: String, d: Array, y: float) -> void:
	var ax: bool = str(d[0]) == "x"
	var lo := float(d[2])
	var hi := float(d[3])
	var h := float(d[4])
	for side in 2:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, h + 0.4, (hi - lo) * 0.5) if ax else Vector3((hi - lo) * 0.5, h + 0.4, 1.2)
		mi.mesh = bm
		mi.material_override = Boarding.door_hatch(side)
		var u := lerpf(lo, hi, 0.25 + 0.5 * side)
		mi.position = Vector3(float(d[1]), y + h * 0.5, u) if ax else Vector3(u, y + h * 0.5, float(d[1]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("room", k)
		root.add_child(mi)
	boxes.append([root, AABB(Vector3(float(d[1]) - 0.8, y - 2.0, lo - 1.0), Vector3(1.6, 60.0, hi - lo + 2.0)) if ax else AABB(Vector3(lo - 1.0, y - 2.0, float(d[1]) - 0.8), Vector3(hi - lo + 2.0, 60.0, 1.6))])

## v13.602 (owner, on his phone, with a picture: stuck between the reactor and a console, "I was able to do like a jumping
## slash to get through it"): a slot between two solid things (or one and the wall) that the pilot can get his shoulder
## into but not through is closed, so he slides along one face instead of wedging between two.
static func close_gaps(R: Dictionary) -> void:
	if R.has("gaps_closed") or not R.has("solid"): return
	R["gaps_closed"] = true
	var sol: Array = R["solid"]
	var n := sol.size()
	var add: Array = []
	for i in n:
		for j in range(i + 1, n):
			var a: Array = sol[i]
			var b: Array = sol[j]
			for ax in 2:   # 0: side by side along x, 1: along z
				var lo := maxf(float(a[2 - ax * 2]), float(b[2 - ax * 2]))   # their overlap on the other axis
				var hi := minf(float(a[3 - ax * 2]), float(b[3 - ax * 2]))
				if hi - lo < 0.4: continue
				var g0 := minf(float(a[1 + ax * 2]), float(b[1 + ax * 2]))
				var g1 := maxf(float(a[ax * 2]), float(b[ax * 2]))
				if g1 - g0 < 0.05 or g1 - g0 > Data.CARD_GAP_MIN * GiantDeck.k(): continue
				var top := minf(float(a[4]), float(b[4]))
				add.append([g0, g1, lo, hi, top] if ax == 0 else [lo, hi, g0, g1, top])
	sol.append_array(add)
	R["gaps_added"] = add.size()

## A place to stand in a card room, clear of its walls, furniture and doorways: the one nearest its middle, or any of them.
static func spot(k: String, rng: RandomNumberGenerator = null) -> Vector3:
	var R: Dictionary = Boarding.ROOMS[k]
	var fr: Array = R["free"]
	var p: Array = fr[0] if rng == null else fr[rng.randi() % fr.size()]
	return Vector3(float(p[0]), float(R["y"][0]), float(p[1]))

## how far (0..1) a camera can go from the pilot's shoulders along `seg` before a wall, a shut door, furniture or the ceiling
static func cam_free(from: Vector3, seg: Vector3, boxes: Array) -> float:
	const N := 24
	var pad := 0.45 * GiantDeck.k()
	var room := Boarding.room_at(from)
	if room == "": return 0.0
	var near: Array = []
	var span := AABB(from, Vector3.ZERO).expand(from + seg).grow(pad)
	for b in boxes:
		if is_instance_valid(b[0]) and (b[1] as AABB).intersects(span): near.append(real_box(b).grow(pad))
	for i in range(1, N + 1):
		var p := from + seg * (float(i) / N)
		var stop := false
		var k := Boarding.room_at(p)
		if k == "" or not Boarding.ROOMS[k].has("card"): stop = true
		elif p.y > float(Boarding.ROOMS[k]["y"][0]) + float(Boarding.ROOMS[k]["h"]) - 0.7 * GiantDeck.k() or p.y < float(Boarding.ROOMS[k]["y"][0]) + 0.5: stop = true
		elif k != room and p.y > float(Boarding.ROOMS[k]["y"][0]) + 5.0 * GiantDeck.k(): stop = true   # (through a doorway only as high as the doorway)
		else:
			for b in near:
				if b.has_point(p) and not b.has_point(from): stop = true; break
		if stop: return float(i - 1) / N
	return 1.0

## the big thing in a room's middle (the reactor): x, z and its half width
static func centrepiece(k: String, near: Vector3) -> Vector3:
	var out := Vector3(near.x, near.z, 8.0 * GiantDeck.k())
	var best := 0.0
	for b in Boarding.ROOMS[k]["solid"]:
		if float(b[4]) > 20.0 * GiantDeck.k(): continue
		var w := minf(float(b[1]) - float(b[0]), float(b[3]) - float(b[2]))
		if w > best:
			best = w
			out = Vector3((float(b[0]) + float(b[1])) * 0.5, (float(b[2]) + float(b[3])) * 0.5, w * 0.5)
	return out

## open floor about `far` metres from a point, on the given side if there is room there
static func beside(k: String, at: Vector3, side: Vector3, far: float) -> Vector3:
	var want := at + side * far
	var best := Vector3(at.x, 0, at.z)
	var bd := INF
	for f in Boarding.ROOMS[k]["free"]:
		var p := Vector3(float(f[0]), at.y, float(f[1]))
		var d := p.distance_to(want) + maxf(0.0, 8.0 - p.distance_to(at)) * 4.0
		if d < bd: bd = d; best = p
	return best

## a solid as high as it really is (see build)
static func real_box(b: Array) -> AABB:
	var bb: AABB = b[1]
	if b.size() > 2: bb.size.y = float(b[2]) - bb.position.y
	return bb

## can somebody `pad` m round stand here? (inside the room's real walls, not in its furniture)
static func stands(p: Vector3, pad: float) -> bool:
	var k := Boarding.room_at(p)
	if k == "" or not Boarding.ROOMS[k].has("card"): return false
	var q := Vector2(p.x, p.z)
	if not Geometry2D.is_point_in_polygon(q, Boarding.outline(k)): return false
	for b in Boarding.ROOMS[k]["solid"]:
		if q.x > float(b[0]) - pad and q.x < float(b[1]) + pad and q.y > float(b[2]) - pad and q.y < float(b[3]) + pad: return false
	return true

## A guard's step, kept on open floor: he slides along a wall or a table, and never ends up in a corner you can't get to.
static func guard_step(e: Dictionary, to: Vector3) -> Vector3:
	var pad := (1.9 if bool(e.get("soldier", false)) else 2.5) * GiantDeck.k()   # (no closer than the pilot himself can get: a gap he does not fit through is a hiding place nobody can reach)
	if stands(to, pad):
		e["card_ok"] = to
		return to
	var ok = e.get("card_ok")
	if not (ok is Vector3) or absf((ok as Vector3).y - to.y) > 60.0:
		var k := Boarding.room_at(to)
		if k == "" or not Boarding.ROOMS[k].has("card"): return to
		var best := spot(k)
		for f in Boarding.ROOMS[k]["free"]:
			if Vector2(f[0], f[1]).distance_to(Vector2(to.x, to.z)) < Vector2(best.x, best.z).distance_to(Vector2(to.x, to.z)): best = Vector3(float(f[0]), to.y, float(f[1]))
		e["card_ok"] = Vector3(best.x, to.y, best.z)
		return e["card_ok"]
	for q: Vector3 in [Vector3(to.x, to.y, ok.z), Vector3(ok.x, to.y, to.z)]:
		if stands(q, pad):
			e["card_ok"] = q
			return q
	return Vector3(ok.x, to.y, ok.z)
