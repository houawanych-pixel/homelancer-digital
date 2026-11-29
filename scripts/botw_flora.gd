extends Node3D
class_name BotwFlora
## v13.367 (owner: "we're not just making terrain and grass. We gotta make the water, the trees, everything ... whatever
## they got"): the rest of the Breath of the Wild land on a test world (Data.BOTW_PLANETS), grown round you like the
## grass, out to Data.BOTW_TREE_R in cells of Data.BOTW_TREE_CELL:
##  - trees: round soft broadleaf crowns (a few lumpy blobs on a bent trunk) and tiered firs, in groves and woods with
##    clearings between, a few lone trees in the meadows; firs on the high ground. Crowns sway in the same wind gusts
##    as the grass and their leaves flutter. Near cells draw the full tree, far ones a light copy (visibility ranges).
##  - rocks: lumpy stones and the odd big boulder, moss on their tops.
##  - campfires (Data.BOTW_CAMPFIRES a tile): a ring of stones, crossed logs, flames, sparks, smoke and a flickering light.
##  - drifting leaves and pollen in the wind round you.
## Nothing on water, cliffs or city squares.

const SHADER := """shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, world_vertex_coords;
uniform vec2 wind = vec2(0.8, 0.6);
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
varying float leafy;
varying float card;
varying vec3 tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	leafy = min(UV.x, 1.0);
	card = step(1.5, UV.x);
	float r = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = mix(vec3(0.86, 0.9, 0.84), vec3(1.12, 1.08, 0.92), r);
	vec2 wd = normalize(wind);
	float gust = 0.35 + 0.65 * smoothstep(0.2, 1.0, sin(dot(o.xz, wd) * 0.02 - TIME * 1.1) * 0.5 + 0.5);
	float s = sin(TIME * 1.3 + o.x * 0.07 + o.z * 0.05);
	vec2 w = wd * (gust * 0.55 + s * 0.2) * h * h;
	w += vec2(sin(TIME * 5.0 + VERTEX.y * 1.7 + o.x), cos(TIME * 4.3 + VERTEX.x * 1.9 + o.z)) * 0.07 * leafy;
	VERTEX += vec3(w.x, 0.0, w.y);   // (v13.376: world coordinates: no matrix inverse, which phone browsers got wrong)
}
void fragment() {
	vec4 t = card > 0.5 ? texture(leaf_tex, UV2) : vec4(1.0);
	vec3 c = COLOR.rgb * t.rgb * mix(vec3(1.0), tint, leafy);
	ALBEDO = c;
	BACKLIGHT = c * 0.45 * leafy;
	ROUGHNESS = 0.9;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""

## v13.370 (owner: "everywhere in Breath of the Wild looks amazing, here looks cheap"): near you the trees, bushes,
## rocks and flowers are artist-made stylized models (Quaternius Ultimate Stylized Nature, CC0; assets/nature,
## CREDITS.md) with their painted textures, swaying in the same wind; the light card trees stay only far away.
const ASSET_SHADER := """shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec2 wind = vec2(0.8, 0.6);
uniform float tall = 6.0;
uniform float leaf = 0.0;
uniform float sway = 1.0;
uniform float rim = 0.35;
varying vec3 tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = clamp(VERTEX.y / tall, 0.0, 1.4);
	float r = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = mix(vec3(0.88, 0.92, 0.86), vec3(1.1, 1.06, 0.94), r);
	vec2 wd = normalize(wind);
	float gust = 0.35 + 0.65 * smoothstep(0.2, 1.0, sin(dot(o.xz, wd) * 0.02 - TIME * 1.1) * 0.5 + 0.5);
	float s = sin(TIME * 1.3 + o.x * 0.07 + o.z * 0.05);
	vec2 w = wd * (gust * 0.09 + s * 0.035) * h * h * tall * sway;
	w += vec2(sin(TIME * 5.0 + VERTEX.y * 3.7 + o.x), cos(TIME * 4.3 + VERTEX.x * 3.9 + o.z)) * 0.025 * leaf * sway;
	VERTEX.xz += w;
	// leaves lit as one soft round crown (Breath of the Wild's look), not as many flat cards
	vec3 out_dir = VERTEX - vec3(0.0, tall * 0.62, 0.0);
	if (leaf > 0.5 && dot(out_dir, out_dir) > 0.0001) NORMAL = normalize(mix(NORMAL, normalize(out_dir) + vec3(0.0, 0.35, 0.0), 0.75));
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = t.rgb * mix(vec3(1.0), tint, max(leaf, 0.35));
	ALBEDO = c;
	BACKLIGHT = c * 0.45 * leaf;
	ROUGHNESS = 0.9;
	RIM = rim * leaf;
	RIM_TINT = 0.6;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
static var _assets := {}   # name -> {"parts": [[Mesh, Transform3D], ...], "size": Vector3}
static var _asset_shader: Shader
## One model of the kit: each of its meshes as it came (v13.376: used directly, not copied into a new mesh: in phone
## browsers the copy came out wrong and covered the whole view in white), with the wind material on each surface and
## the part's place in the model kept to apply per instance.
static func asset(nm: String) -> Dictionary:
	if _assets.has(nm): return _assets[nm]
	var path := "res://assets/nature/%s.glb" % nm
	if not ResourceLoader.exists(path): return {}
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var parts: Array = []
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != inst:
			if nd is Node3D: xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		parts.append([mi.mesh.duplicate(), xf])
		var b := xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	inst.free()
	if _asset_shader == null:
		_asset_shader = Shader.new()
		_asset_shader.code = ASSET_SHADER
	var rock := nm.begins_with("rock")
	for pt in parts:
		var mesh: Mesh = pt[0]
		for si in mesh.get_surface_count():
			var mt := mesh.surface_get_material(si)
			var tn: String = str(mt.resource_name if mt else "").strip_edges().trim_prefix("tex_")
			var m := ShaderMaterial.new()
			m.shader = _asset_shader
			var tp := "res://assets/nature/tex/%s.png" % tn
			if ResourceLoader.exists(tp): m.set_shader_parameter("tex", load(tp))
			m.set_shader_parameter("wind", Data.BOTW_WIND)
			m.set_shader_parameter("tall", maxf(box.end.y, 0.5))
			m.set_shader_parameter("leaf", 1.0 if (tn.contains("Leaves") or tn.contains("Flowers")) else 0.0)
			m.set_shader_parameter("sway", 0.0 if rock else 1.0)
			m.set_shader_parameter("rim", Data.BOTW_RIM)
			mesh.surface_set_material(si, m)
	_assets[nm] = {"parts": parts, "size": box.size}
	return _assets[nm]

## Pick a model name from a weighted list [[name, weight], ...].
static func _pick(list: Array, rng: RandomNumberGenerator) -> String:
	var tot := 0.0
	for e in list: tot += float(e[1])
	var r := rng.randf() * tot
	for e in list:
		r -= float(e[1])
		if r <= 0.0: return str(e[0])
	return str(list[-1][0])

const FLAME_TEX_SIZE := 64

var space: Node
var cells := {}          # Vector2i -> Node3D (the cell's tree / rock instances)
var campfires: Array = []
var _mat: ShaderMaterial
var _leaves: CPUParticles3D
var trees := 0           # (tests)
var rocks := 0

func setup(sp: Node) -> void:
	space = sp
	for k in cells.keys():
		if is_instance_valid(cells[k]): (cells[k] as Node).queue_free()
	cells.clear()
	trees = 0
	rocks = 0
	for f in campfires: if is_instance_valid(f): (f as Node).queue_free()
	campfires.clear()
	if _mat == null:
		_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SHADER
		_mat.shader = sh
		_mat.set_shader_parameter("wind", Data.BOTW_WIND)
		_mat.set_shader_parameter("leaf_tex", leaf_texture())
	_campfires()
	if not is_instance_valid(_leaves): _make_leaves()

func _process(_dt: float) -> void:
	if space == null or not is_instance_valid(space) or not is_instance_valid(space.player): return
	var p: Vector3 = space.player.global_position
	# v13.375 (owner's picture: New Terra all white from 1.2 km up): the haze thins out the higher you fly, so the
	# land below stays in view; on the ground it is the soft Breath of the Wild haze as before.
	if is_instance_valid(space.env) and space.env.environment:
		var e: Environment = space.env.environment
		var alt := maxf(0.0, p.y - float(space._ground(p.x, p.z)))
		e.fog_depth_begin = Data.BOTW_FOG.x + alt * Data.BOTW_FOG_ALT.x
		e.fog_depth_end = Data.BOTW_FOG.y + alt * Data.BOTW_FOG_ALT.y
	if is_instance_valid(_leaves): _leaves.global_position = p + Vector3(0, 6.0, 0)
	var tm := Time.get_ticks_msec() * 0.001
	for f in campfires:   # the fire light flickers
		if is_instance_valid(f): (f.get_node("Glow") as OmniLight3D).light_energy = 2.8 + 0.5 * sin(tm * 17.0 + f.position.x) + 0.3 * sin(tm * 29.0)
	var C: float = Data.BOTW_TREE_CELL
	var R: float = Data.BOTW_TREE_R
	var c0 := Vector2i(floori(p.x / C), floori(p.z / C))
	var n := int(ceil(R / C))
	for k in cells.keys():
		var kc: Vector2i = k
		if Vector2(kc - c0).length() * C > R + C * 1.5:
			if is_instance_valid(cells[k]): (cells[k] as Node).queue_free()
			cells.erase(k)
	if absf(p.y - float(space._ground(p.x, p.z))) > 1500.0: return
	var want: Array = []
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var k := c0 + Vector2i(dx, dz)
			if cells.has(k) or Vector2(dx, dz).length() * C > R: continue
			want.append(k)
	want.sort_custom(func(a, b): return Vector2(a - c0).length_squared() < Vector2(b - c0).length_squared())
	var made := 0
	for k in want:
		if made >= 2: break
		cells[k] = _grow(k)
		made += 1

func _kind() -> String:
	return str(Surface.PLANETS[space.planet_id]["tiles"][space.tile])

## Trees per hectare here: the land's own wood (Data.BOTW_TREES) in groves (big soft patches), clearings between,
## and a few lone trees anywhere green.
func _wood(x: float, z: float) -> float:
	var f := 0.5 + 0.32 * sin(x * 0.0042 + 1.1) * sin(z * 0.0036 - 0.4) + 0.18 * sin(x * 0.011 - z * 0.009 + 2.0)
	return float(Data.BOTW_TREES.get(_kind(), 0.0)) * (smoothstep(0.42, 0.72, f) + 0.06)

func _ok(x: float, z: float) -> float:
	## the ground height if a tree or rock may stand here, else NAN
	if absf(x) > Surface.EDGE or absf(z) > Surface.EDGE: return NAN
	var pid: String = space.planet_id
	var t: int = space.tile
	var h := Surface.height(pid, t, x, z)
	if Surface.has_water(pid, t) and h < 1.5: return NAN
	if absf(Surface.height(pid, t, x + 3.0, z) - h) > 2.4 or absf(Surface.height(pid, t, x, z + 3.0) - h) > 2.4: return NAN
	if CityPlan.in_city(pid, t, Vector2(x, z), 30.0): return NAN
	return float(space._ground(x, z))

func _grow(k: Vector2i) -> Node3D:
	var C: float = Data.BOTW_TREE_CELL
	var root := Node3D.new()
	root.name = "Flora_%d_%d" % [k.x, k.y]
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, hash(str(space.planet_id) + "flora")))
	var cx := (k.x + 0.5) * C
	var cz := (k.y + 0.5) * C
	var ha := C * C / 10000.0
	var tries := int(round(_wood(cx, cz) * ha))
	var broad: Array = []
	var fir: Array = []
	var high: float = Data.BOTW_FIR_HEIGHT
	for i in tries:
		var x := (k.x + rng.randf()) * C
		var z := (k.y + rng.randf()) * C
		if rng.randf() > _wood(x, z) / maxf(_wood(cx, cz), 0.01) * 1.0: continue
		var h := _ok(x, z)
		if is_nan(h): continue
		var is_fir := rng.randf() < clampf(0.25 + (h - high) / 250.0, 0.1, 0.92)
		var s := rng.randf_range(0.75, 1.35)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.9, 1.1), s, s * rng.randf_range(0.9, 1.1))), Vector3(x, h - 0.4, z))
		(fir if is_fir else broad).append(xf)
	var stones: Array = []
	for i in int(round(Data.BOTW_ROCKS * ha * (0.5 + rng.randf()))):
		var x := (k.x + rng.randf()) * C
		var z := (k.y + rng.randf()) * C
		var h := _ok(x, z)
		if is_nan(h): continue
		var s := rng.randf_range(0.5, 2.2) if rng.randf() > 0.08 else rng.randf_range(4.0, 8.0)
		stones.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.8, 1.3), s, s)), Vector3(x, h - s * 0.3, z)))
	var near: float = Data.BOTW_TREE_NEAR
	if Data.BOTW_KIT and not OS.has_feature("web"):   # (v13.376: not in browsers: phone browsers whited the whole view with them) v13.370: the artist models near you, the light card trees far away
		var by := {}   # model name -> transforms
		var big: float = Data.BOTW_KIT_SCALE
		for xf: Transform3D in broad: _put(by, _pick(Data.BOTW_KIT_BROAD, rng), xf.scaled_local(Vector3.ONE * big))
		for xf: Transform3D in fir: _put(by, _pick(Data.BOTW_KIT_FIR, rng), xf.scaled_local(Vector3.ONE * big))
		for xf: Transform3D in stones: _put(by, _pick(Data.BOTW_KIT_ROCK, rng), xf.scaled_local(Vector3.ONE * 1.6))
		# bushes at the woods' edges and in the meadows; flowers and leafy plants close by
		for i in int(round((_wood(cx, cz) * 0.6 + Data.BOTW_BUSHES) * ha)):
			var x := (k.x + rng.randf()) * C
			var z := (k.y + rng.randf()) * C
			var h := _ok(x, z)
			if is_nan(h): continue
			var sb := rng.randf_range(1.6, 3.0)
			_put(by, _pick(Data.BOTW_KIT_BUSH, rng), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sb), Vector3(x, h - 0.15, z)))
		for i in int(round(Data.BOTW_PLANTS * ha)):
			var x := (k.x + rng.randf()) * C
			var z := (k.y + rng.randf()) * C
			var h := _ok(x, z)
			if is_nan(h): continue
			var sp := rng.randf_range(1.5, 2.6)
			_put(by, _pick(Data.BOTW_KIT_PLANT, rng), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sp), Vector3(x, h - 0.05, z)))
		for nmk in by:
			var nm: String = nmk
			var a := asset(nm)
			if a.is_empty(): continue
			var small := nm.begins_with("flower") or nm.begins_with("plant")
			var pi := 0
			for pt in a["parts"]:   # each part of the model, placed where it sits in the model, on every instance
				var pxf: Transform3D = pt[1]
				var xfs: Array = (by[nm] as Array).map(func(x: Transform3D): return x * pxf)
				_mm(root, "%s_%d" % [nm, pi], xfs, pt[0], 0.0, Data.BOTW_KIT_NEAR * (0.35 if small else (0.6 if nm.begins_with("bush") else 1.0)), false)
				pi += 1
		_mm(root, "BroadFar", broad, broad_mesh(true), Data.BOTW_KIT_NEAR, 0.0)
		_mm(root, "FirFar", fir, fir_mesh(true), Data.BOTW_KIT_NEAR, 0.0)
	else:
		_mm(root, "Broad", broad, broad_mesh(false), 0.0, near)
		_mm(root, "BroadFar", broad, broad_mesh(true), near, 0.0)
		_mm(root, "Fir", fir, fir_mesh(false), 0.0, near)
		_mm(root, "FirFar", fir, fir_mesh(true), near, 0.0)
		_mm(root, "Rocks", stones, rock_mesh(), 0.0, near * 2.0)
	trees += broad.size() + fir.size()
	rocks += stones.size()
	return root

static func _put(by: Dictionary, nm: String, xf: Transform3D) -> void:
	if not by.has(nm): by[nm] = []
	(by[nm] as Array).append(xf)

func _mm(root: Node3D, nm: String, xf: Array, mesh: Mesh, vis_begin: float, vis_end: float, own_mat := true) -> void:
	if xf.is_empty(): return
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	if own_mat: mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	mi.multimesh = mm
	mi.visibility_range_begin = vis_begin
	mi.visibility_range_end = vis_end
	root.add_child(mi)

# ---------------------------------------------------------------- the meshes (built once, by hand, from shapes)

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, uv: Vector2, tuv := Vector2.ZERO) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.set_uv(uv)
	st.set_uv2(tuv)
	st.add_vertex(p)

## v13.369 (owner: "that tree doesn't look like Breath of the Wild"): the painted leaf cluster on every crown card. A
## ragged clump of small pointed leaves (soft light and dark), cut out by its alpha, made once.
static var _leaf_tex: ImageTexture
static func leaf_texture() -> ImageTexture:
	if _leaf_tex != null: return _leaf_tex
	var N := 256
	var img := Image.create(N, N, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 420:
		# leaves fill a round clump, thicker in the middle, a few poking out at the edge
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * N * 0.42
		var cx := N * 0.5 + cos(a) * r
		var cy := N * 0.5 + sin(a) * r * 0.9
		var ang := a + rng.randf_range(-0.8, 0.8)
		var ln := rng.randf_range(13.0, 22.0)
		var wd := ln * rng.randf_range(0.35, 0.5)
		var shade := rng.randf_range(0.62, 1.0) * lerpf(1.0, 0.8, r / (N * 0.42))
		var col := Color(shade * rng.randf_range(0.92, 1.05), shade, shade * rng.randf_range(0.85, 1.0), 1.0)
		var ca := cos(ang)
		var sa := sin(ang)
		for yy in range(int(cy - ln), int(cy + ln) + 1):
			for xx in range(int(cx - ln), int(cx + ln) + 1):
				if xx < 0 or yy < 0 or xx >= N or yy >= N: continue
				var dx := xx - cx
				var dy := yy - cy
				var u := (dx * ca + dy * sa) / ln          # along the leaf, -1..1
				var v := (-dx * sa + dy * ca) / wd         # across
				var half := 1.0 - u * u                     # pointed at both ends
				if absf(u) < 1.0 and absf(v) < half * (1.0 - 0.25 * u):
					var vein := 0.9 + 0.1 * smoothstep(0.0, 0.3, absf(v) / maxf(half, 0.01))
					img.set_pixel(xx, yy, Color(col.r * vein, col.g * vein, col.b * vein, 1.0))
	img.generate_mipmaps()
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex

## Leaf cards over a crown blob: square cards of the leaf clump laid on the blob's surface, turned outward with a
## random twist; their normals point out from the crown's middle (cen), so the whole crown is lit soft and round.
static func _cards(st: SurfaceTool, c: Vector3, r: Vector3, n: int, size: Vector2, cen: Vector3, top: Color, bot: Color, tall: float, rng: RandomNumberGenerator) -> void:
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.55, 1.0), rng.randf_range(-1, 1)).normalized()
		var p := c + Vector3(d.x * r.x, d.y * r.y, d.z * r.z) * rng.randf_range(0.85, 1.08)
		var out := (d + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.5), rng.randf_range(-0.4, 0.4))).normalized()
		var side := out.cross(Vector3.UP if absf(out.y) < 0.95 else Vector3.RIGHT).normalized().rotated(out, rng.randf() * TAU)
		var up := side.cross(out).normalized()
		var sz := rng.randf_range(size.x, size.y)
		var corners := [p - side * sz - up * sz, p + side * sz - up * sz, p + side * sz + up * sz, p - side * sz + up * sz]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			var q: Vector3 = corners[k]
			var nn := ((q - cen).normalized() + Vector3.UP * 0.35).normalized()
			var kk := clampf((q.y - (cen.y - r.y * 1.4)) / (r.y * 2.6), 0.0, 1.0)
			_v(st, q, nn, bot.lerp(top, kk), Vector2(2.0, q.y / tall), uvs[k])

## A lumpy crown blob: a sphere pushed in and out by waves, its bottom flattened, darker underneath. Soft normals
## (half from the centre, half up) give the painted, rounded light of Breath of the Wild's trees.
static func _blob(st: SurfaceTool, c: Vector3, r: Vector3, ph: float, top: Color, bot: Color, tall: float, rings: int, segs: int, lump: float, leaf := 1.0) -> void:
	var pts: Array = []
	for i in rings + 1:
		var th := PI * float(i) / rings
		var row: Array = []
		for j in segs:
			var a := TAU * float(j) / segs
			var d := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
			var b := 1.0 + lump * sin(a * 3.0 + ph) * sin(th * 2.0 + ph) + lump * 0.6 * sin(a * 5.0 - ph * 2.0) * sin(th * 3.0)
			if d.y < 0.0: d.y *= 0.55
			row.append(c + Vector3(d.x * r.x, d.y * r.y, d.z * r.z) * b)
		pts.append(row)
	for i in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			for p in [pts[i][j], pts[i][j2], pts[i + 1][j2], pts[i][j], pts[i + 1][j2], pts[i + 1][j]]:
				var q: Vector3 = p
				var n := ((q - c).normalized() + Vector3.UP * 0.6).normalized()
				var k := clampf((q.y - (c.y - r.y * 0.55)) / (r.y * 1.55), 0.0, 1.0)
				_v(st, q, n, bot.lerp(top, k), Vector2(leaf, q.y / tall))

## A tapered, slightly bent trunk or branch from a to b.
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, bark: Color, tall: float) -> void:
	var ax := (b - a).normalized()
	var s1 := ax.cross(Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := ax.cross(s1).normalized()
	var segs := 3
	var rows: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var mid := a.lerp(b, t) + s1 * sin(t * PI) * 0.25
		var r := lerpf(r0, r1, t)
		var row: Array = []
		for j in sides:
			var an := TAU * float(j) / sides
			row.append([mid + (s1 * cos(an) + s2 * sin(an)) * r, (s1 * cos(an) + s2 * sin(an))])
		rows.append(row)
	for i in segs:
		for j in sides:
			var j2 := (j + 1) % sides
			for e in [rows[i][j], rows[i][j2], rows[i + 1][j2], rows[i][j], rows[i + 1][j2], rows[i + 1][j]]:
				var p: Vector3 = e[0]
				var dark := 0.8 + 0.2 * clampf(p.y / tall, 0.0, 1.0)
				_v(st, p, e[1], Color(bark.r * dark, bark.g * dark, bark.b * dark), Vector2(0.0, p.y / tall))

static var _broad := {}
## v13.369: a Breath of the Wild broadleaf: a short thick trunk that forks into a few limbs, under a big low crown of
## overlapping lumps; each lump a darker core with leaf cards over it (ragged painted edges against the sky).
static func broad_mesh(far: bool) -> ArrayMesh:
	if _broad.has(far): return _broad[far]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var tall := 13.0
	var bark := Color(0.38, 0.29, 0.2)
	var top: Color = Data.BOTW_LEAF_TOP
	var bot: Color = Data.BOTW_LEAF_BOTTOM
	var core_top := top.darkened(0.35)
	var core_bot := bot.darkened(0.2)
	var cen := Vector3(0, 8.2, 0)
	var lumps := [[Vector3(0, 8.6, 0), Vector3(4.6, 3.6, 4.6)], [Vector3(3.0, 7.4, 1.0), Vector3(3.2, 2.7, 3.1)],
		[Vector3(-2.7, 7.6, -1.4), Vector3(3.1, 2.7, 3.2)], [Vector3(-0.8, 7.2, 2.9), Vector3(3.0, 2.5, 2.8)],
		[Vector3(1.2, 7.0, -2.8), Vector3(2.9, 2.4, 2.8)], [Vector3(0.4, 10.6, -0.3), Vector3(3.0, 2.3, 3.0)]]
	if far:
		_limb(st, Vector3.ZERO, Vector3(0, 5.5, 0), 0.7, 0.45, 4, bark, tall)
		_blob(st, Vector3(0, 8.4, 0), Vector3(5.8, 4.2, 5.8), 0.7, core_top, core_bot, tall, 4, 7, 0.12)
		_cards(st, Vector3(0, 8.4, 0), Vector3(5.8, 4.2, 5.8), 40, Vector2(1.6, 2.4), cen, top, bot, tall, rng)
	else:
		_limb(st, Vector3.ZERO, Vector3(0.2, 5.2, 0.1), 0.75, 0.48, 8, bark, tall)
		_limb(st, Vector3(0.1, 0.0, 0.1), Vector3(0.9, -0.3, 0.6), 0.5, 0.2, 5, bark, tall)       # roots
		_limb(st, Vector3(-0.1, 0.0, 0.0), Vector3(-0.9, -0.3, 0.3), 0.5, 0.2, 5, bark, tall)
		_limb(st, Vector3(0.1, 0.0, -0.1), Vector3(0.2, -0.3, -1.0), 0.5, 0.2, 5, bark, tall)
		_limb(st, Vector3(0.2, 4.8, 0.1), Vector3(2.6, 7.6, 0.9), 0.4, 0.15, 6, bark, tall)
		_limb(st, Vector3(0.2, 4.9, 0.1), Vector3(-2.3, 7.8, -1.2), 0.38, 0.14, 6, bark, tall)
		_limb(st, Vector3(0.2, 5.0, 0.1), Vector3(-0.6, 8.0, 2.4), 0.34, 0.12, 6, bark, tall)
		_limb(st, Vector3(0.2, 5.0, 0.1), Vector3(0.5, 9.5, -0.4), 0.36, 0.14, 6, bark, tall)
		var ph := 0.3
		for l in lumps:
			_blob(st, l[0], (l[1] as Vector3) * 0.86, ph, core_top, core_bot, tall, 5, 8, 0.15)
			ph += 1.3
		for l in lumps:
			var r: Vector3 = l[1]
			_cards(st, l[0], r, int(18.0 * r.x), Vector2(1.1, 1.7), cen, top, bot, tall, rng)
	_broad[far] = st.commit()
	return _broad[far]

static var _fir := {}
## A fir: a straight trunk and stacked drooping skirts with ragged edges, narrower towards the tip.
static func fir_mesh(far: bool) -> ArrayMesh:
	if _fir.has(far): return _fir[far]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := 20.0
	var bark := Color(0.32, 0.24, 0.18)
	var top: Color = Data.BOTW_FIR_TOP
	var bot: Color = Data.BOTW_FIR_BOTTOM
	_limb(st, Vector3.ZERO, Vector3(0, 18.5, 0), 0.45, 0.08, 4 if far else 6, bark, tall)
	var tiers := 3 if far else 5
	var pts := 8 if far else 14
	for k in tiers:
		var f := float(k) / tiers
		var yb := 3.2 + f * 13.0
		var rad := 4.6 * (1.0 - f * 0.82)
		var th := 4.8 * (1.0 - f * 0.35) * (5.0 / tiers if far else 1.0)
		var tip := Vector3(0, yb + th, 0)
		var under := Vector3(0, yb + th * 0.3, 0)
		var ring: Array = []
		for j in pts:
			var a := TAU * float(j) / pts + k * 0.4
			var rr := rad * (1.0 if j % 2 == 0 else 0.78)
			ring.append(Vector3(cos(a) * rr, yb - (0.0 if j % 2 == 0 else -0.5), sin(a) * rr))
		for j in pts:
			var p0: Vector3 = ring[j]
			var p1: Vector3 = ring[(j + 1) % pts]
			for e in [[tip, top], [p0, bot.lerp(top, 0.35)], [p1, bot.lerp(top, 0.35)]]:
				var q: Vector3 = e[0]
				var n := (Vector3(q.x, 0, q.z).normalized() * 0.6 + Vector3.UP).normalized() if q != tip else Vector3.UP
				_v(st, q, n, e[1], Vector2(1.0, q.y / tall))
			for e in [[under, bot * 0.7], [p1, bot], [p0, bot]]:
				var q: Vector3 = e[0]
				_v(st, q, Vector3.DOWN.lerp(Vector3(q.x, 0, q.z).normalized(), 0.5).normalized(), e[1], Vector2(1.0, q.y / tall))
	if not far:   # v13.369: needle cards hang round each tier's rim (a ragged edge, not a smooth cone)
		var rng := RandomNumberGenerator.new()
		rng.seed = 91
		for k in tiers:
			var f := float(k) / tiers
			var yb := 3.2 + f * 13.0
			var rad := 4.6 * (1.0 - f * 0.82)
			_cards(st, Vector3(0, yb + 1.2, 0), Vector3(rad * 0.85, 1.6, rad * 0.85), int(10 + rad * 4.0), Vector2(0.8, 1.2), Vector3(0, yb + 3.0, 0), top, bot, tall, rng)
	_fir[far] = st.commit()
	return _fir[far]

static var _rock: ArrayMesh
## A stone: a squashed lumpy blob, grey, moss on the top faces (UV.y 0: it never sways).
static func rock_mesh() -> ArrayMesh:
	if _rock != null: return _rock
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	var rings := 5
	var segs := 8
	for i in rings + 1:
		var th := PI * float(i) / rings
		var row: Array = []
		for j in segs:
			var a := TAU * float(j) / segs
			var b := 1.0 + 0.22 * sin(a * 2.0 + 0.6) * sin(th * 2.0 + 0.3) + 0.12 * sin(a * 5.0) * sin(th * 3.0 + 1.0)
			row.append(Vector3(sin(th) * cos(a) * b, cos(th) * b * 0.62, sin(th) * sin(a) * b * 0.85))
		pts.append(row)
	for i in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			var q0: Vector3 = pts[i][j]
			var q1: Vector3 = pts[i][j2]
			var q2: Vector3 = pts[i + 1][j2]
			var q3: Vector3 = pts[i + 1][j]
			for tri in [[q0, q1, q2], [q0, q2, q3]]:
				var fn: Vector3 = ((tri[1] - tri[0]).cross(tri[2] - tri[0])).normalized()
				if fn.dot((tri[0] + tri[1] + tri[2]) / 3.0) < 0.0: fn = -fn
				var moss := smoothstep(0.45, 0.8, fn.y)
				var c := Color(0.5, 0.49, 0.45).lerp(Color(0.36, 0.46, 0.2), moss)
				for q in tri: _v(st, q, fn, c, Vector2(0.0, 0.0))
	_rock = st.commit()
	return _rock

# ---------------------------------------------------------------- campfires

## Data.BOTW_CAMPFIRES fires on flat green ground of this tile (the same spots every visit).
func _campfires() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(space.planet_id) + str(space.tile) + "fires")
	var tries := 0
	while campfires.size() < Data.BOTW_CAMPFIRES and tries < 200:
		tries += 1
		var x := rng.randf_range(-Surface.EDGE * 0.8, Surface.EDGE * 0.8)
		var z := rng.randf_range(-Surface.EDGE * 0.8, Surface.EDGE * 0.8)
		var h := _ok(x, z)
		if is_nan(h): continue
		if absf(Surface.height(space.planet_id, space.tile, x + 6.0, z) - Surface.height(space.planet_id, space.tile, x, z)) > 1.0: continue
		var f := campfire()
		add_child(f)
		f.global_position = Vector3(x, h, z)
		campfires.append(f)

static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = FLAME_TEX_SIZE
	t.height = FLAME_TEX_SIZE
	return t

static func _puffs(n: int, life: float, add: bool, size: float, ramp: Gradient, up: float, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.no_depth_test = false
	q.material = m
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(Data.BOTW_WIND.x * 0.4, up, Data.BOTW_WIND.y * 0.4)
	p.initial_velocity_min = up * 0.3
	p.initial_velocity_max = up * 0.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.25 if add else 1.8))
	p.scale_amount_curve = sc
	p.color_ramp = ramp
	return p

## A campfire: stones round it, two crossed logs, flames, sparks, smoke and a flickering orange light.
static func campfire() -> Node3D:
	var f := Node3D.new()
	f.name = "Campfire"
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	m.shader = sh
	var stones := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rock_mesh()
	mm.instance_count = 9
	for i in 9:
		var a := TAU * i / 9.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3(0.38, 0.32, 0.34)), Vector3(cos(a) * 1.15, 0.05, sin(a) * 1.15)))
	stones.multimesh = mm
	stones.material_override = m
	f.add_child(stones)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(st, Vector3(-0.9, 0.15, -0.3), Vector3(0.9, 0.35, 0.3), 0.16, 0.13, 6, Color(0.3, 0.2, 0.13), 100.0)
	_limb(st, Vector3(-0.3, 0.3, 0.9), Vector3(0.3, 0.2, -0.9), 0.15, 0.12, 6, Color(0.28, 0.19, 0.12), 100.0)
	_limb(st, Vector3(0.7, 0.1, -0.7), Vector3(-0.1, 0.6, 0.1), 0.12, 0.09, 6, Color(0.22, 0.15, 0.1), 100.0)
	var logs := MeshInstance3D.new()
	logs.mesh = st.commit()
	logs.material_override = m
	f.add_child(logs)
	var fr := Gradient.new()
	fr.set_color(0, Color(1.0, 0.85, 0.45, 0.55))
	fr.add_point(0.35, Color(1.0, 0.45, 0.08, 0.5))
	fr.set_color(fr.get_point_count() - 1, Color(0.7, 0.12, 0.02, 0.0))
	var flames := _puffs(26, 0.7, true, 0.55, fr, 1.5, 0.35)
	flames.name = "Flames"
	flames.position.y = 0.3
	f.add_child(flames)
	var sk := Gradient.new()
	sk.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	sk.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	var sparks := _puffs(14, 1.8, true, 0.1, sk, 3.5, 0.3)
	sparks.name = "Sparks"
	sparks.position.y = 0.6
	sparks.spread = 30.0
	f.add_child(sparks)
	var sm := Gradient.new()
	sm.set_color(0, Color(0.35, 0.33, 0.32, 0.0))
	sm.add_point(0.2, Color(0.45, 0.43, 0.42, 0.35))
	sm.set_color(sm.get_point_count() - 1, Color(0.7, 0.7, 0.72, 0.0))
	var smoke := _puffs(24, 5.0, false, 1.6, sm, 1.2, 0.3)
	smoke.name = "Smoke"
	smoke.position.y = 1.6
	f.add_child(smoke)
	var l := OmniLight3D.new()
	l.name = "Glow"
	l.light_color = Color(1.0, 0.58, 0.22)
	l.light_energy = 3.0
	l.omni_range = 14.0
	l.position.y = 1.0
	l.shadow_enabled = false
	f.add_child(l)
	return f

# ---------------------------------------------------------------- wind-blown leaves and pollen

func _make_leaves() -> void:
	var lr := Gradient.new()
	lr.set_color(0, Color(0.85, 0.95, 0.55, 0.0))
	lr.add_point(0.15, Color(0.85, 0.95, 0.55, 0.9))
	lr.add_point(0.85, Color(1.0, 0.95, 0.7, 0.8))
	lr.set_color(lr.get_point_count() - 1, Color(1.0, 0.95, 0.7, 0.0))
	_leaves = _puffs(Data.BOTW_LEAVES, 9.0, false, 0.22, lr, -0.15, 1.0)
	_leaves.name = "WindLeaves"
	_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaves.emission_box_extents = Vector3(70, 14, 70)
	_leaves.direction = Vector3(Data.BOTW_WIND.x, 0.1, Data.BOTW_WIND.y)
	_leaves.spread = 25.0
	_leaves.initial_velocity_min = 2.5
	_leaves.initial_velocity_max = 5.0
	_leaves.gravity = Vector3(Data.BOTW_WIND.x * 0.6, -0.1, Data.BOTW_WIND.y * 0.6)
	_leaves.angular_velocity_min = -180.0
	_leaves.angular_velocity_max = 180.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 1))
	_leaves.scale_amount_curve = sc
	add_child(_leaves)
