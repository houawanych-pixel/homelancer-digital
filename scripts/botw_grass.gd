extends Node3D
class_name BotwGrass
## v13.366 (owner: "I want it to look like Breath of the Wild: the wild grass, the terrain, the mountains"): on a test
## world (Data.BOTW_PLANETS) fields of grass grow round you on the smooth land: tall leaning clumps in cells
## (Data.BOTW_GRASS_CELL) out to Data.BOTW_GRASS_R, grown a few cells a frame as you move and dropped behind you.
## The wind rolls across them in gusts (bands of stronger sway moving along Data.BOTW_WIND); the colour runs from a
## dark root to light tips and drifts in patches. None on water, cliffs, city squares or bare land.

const SHADER := """shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform vec3 root_col = vec3(0.18, 0.42, 0.14);
uniform vec3 tip_col = vec3(0.78, 0.93, 0.42);
uniform vec2 wind = vec2(0.8, 0.6);
varying vec3 wcell;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	wcell = o;
	float k = UV.y * UV.y;
	// a gust: a wide band of stronger wind sweeping across the field, then the small flutter on top
	float gust = 0.35 + 0.65 * smoothstep(0.2, 1.0, sin(dot(o.xz, normalize(wind)) * 0.045 - TIME * 1.6) * 0.5 + 0.5);
	float t = TIME * 2.2 + o.x * 0.05 + o.z * 0.04;
	vec2 push = normalize(wind) * gust * 0.28 + vec2(sin(t), cos(t * 0.8)) * 0.05;
	VERTEX.x += push.x * k;
	VERTEX.z += push.y * k;
	VERTEX.y -= length(push) * 0.12 * k;
}
void fragment() {
	float patch = 0.5 + 0.3 * sin(wcell.x * 0.021 + 1.3) * sin(wcell.z * 0.017) + 0.2 * sin(wcell.x * 0.007 - wcell.z * 0.009);
	vec3 base = mix(root_col * 0.85, root_col * 1.2 + vec3(0.04, 0.05, 0.0), patch);
	vec3 tip = mix(tip_col * vec3(0.92, 1.0, 0.9), tip_col * vec3(1.08, 1.0, 0.7), patch);
	vec3 c = mix(base, tip, smoothstep(0.05, 1.0, UV.y)) * (0.85 + 0.25 * UV.x);
	ALBEDO = c;
	BACKLIGHT = c * 0.45;
	ROUGHNESS = 0.85;
	RIM = 0.3;      // v13.372: the bright edge where light catches the blades
	RIM_TINT = 0.6;
}
"""

var space: Node
var cells := {}        # Vector2i -> MultiMeshInstance3D
var _mat: ShaderMaterial
var _fmat: ShaderMaterial
var built := 0         # (tests)
var flowers := 0       # (tests)

## v13.367: wild flowers in the grass (white, yellow, blue, pink, by patch), swaying with it.
const FLOWER_SHADER := """shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform vec2 wind = vec2(0.8, 0.6);
uniform vec3 stem_col = vec3(0.25, 0.5, 0.18);
varying float petal;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	petal = UV.x;
	float k = UV.y * UV.y;
	float gust = 0.35 + 0.65 * smoothstep(0.2, 1.0, sin(dot(o.xz, normalize(wind)) * 0.045 - TIME * 1.6) * 0.5 + 0.5);
	vec2 push = normalize(wind) * gust * 0.2 + vec2(sin(TIME * 2.6 + o.x), cos(TIME * 2.1 + o.z)) * 0.04;
	VERTEX.x += push.x * k;
	VERTEX.z += push.y * k;
}
void fragment() {
	vec3 c = mix(stem_col, COLOR.rgb, petal);
	ALBEDO = c;
	BACKLIGHT = c * 0.4;
	ROUGHNESS = 0.8;
}
"""

func setup(sp: Node) -> void:
	space = sp
	for k in cells.keys():
		if is_instance_valid(cells[k]): (cells[k] as Node).queue_free()
	cells.clear()
	if _mat == null:
		_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SHADER
		_mat.shader = sh
		_mat.set_shader_parameter("root_col", Vector3(Data.BOTW_GRASS_ROOT.r, Data.BOTW_GRASS_ROOT.g, Data.BOTW_GRASS_ROOT.b))
		_mat.set_shader_parameter("tip_col", Vector3(Data.BOTW_GRASS_TIP.r, Data.BOTW_GRASS_TIP.g, Data.BOTW_GRASS_TIP.b))
		_mat.set_shader_parameter("wind", Data.BOTW_WIND)
	if _fmat == null:
		_fmat = ShaderMaterial.new()
		var fs := Shader.new()
		fs.code = FLOWER_SHADER
		_fmat.shader = fs
		_fmat.set_shader_parameter("wind", Data.BOTW_WIND)

func _process(_dt: float) -> void:
	if space == null or not is_instance_valid(space) or not is_instance_valid(space.player): return
	var p: Vector3 = space.player.global_position
	var C: float = Data.BOTW_GRASS_CELL
	var R: float = Data.BOTW_GRASS_R
	var c0 := Vector2i(floori(p.x / C), floori(p.z / C))
	var n := int(ceil(R / C))
	for k in cells.keys():   # drop the cells behind you
		var kc: Vector2i = k
		if Vector2(kc - c0).length() * C > R + C * 1.5:
			if is_instance_valid(cells[k]): (cells[k] as Node).queue_free()
			cells.erase(k)
	if absf(p.y - float(space._ground(p.x, p.z))) > 900.0: return   # (high in the sky: no new grass)
	var made := 0
	var want: Array = []
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var k := c0 + Vector2i(dx, dz)
			if cells.has(k) or Vector2(dx, dz).length() * C > R: continue
			want.append(k)
	want.sort_custom(func(a, b): return Vector2(a - c0).length_squared() < Vector2(b - c0).length_squared())
	for k in want:
		if made >= 4: break
		cells[k] = _grow(k)
		made += 1

func _green(t: int) -> float:
	var kind := str(Surface.PLANETS[space.planet_id]["tiles"][t])
	if Data.CITY_LAND.has(kind): return 1.0
	return float(Data.GRASS_COVER.get(kind, 0.0)) * 1.5

func _grow(k: Vector2i) -> MultiMeshInstance3D:
	var C: float = Data.BOTW_GRASS_CELL
	var mi := MultiMeshInstance3D.new()
	mi.name = "Grass_%d_%d" % [k.x, k.y]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = clump_mesh()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, hash(space.planet_id)))
	var pid: String = space.planet_id
	var t: int = space.tile
	var p0: Vector3 = space.player.global_position
	var dc := Vector2((k.x + 0.5) * C - p0.x, (k.y + 0.5) * C - p0.z).length()
	var dens := clampf(_green(t), 0.0, 1.0) * lerpf(1.0, 0.35, clampf(dc / Data.BOTW_GRASS_R, 0.0, 1.0))   # (thinner far out: the painted ground carries it)
	var xf: Array = []
	var tries := int(Data.BOTW_GRASS_PER_CELL * dens)
	for i in tries:
		var x := (k.x + rng.randf()) * C
		var z := (k.y + rng.randf()) * C
		if absf(x) > Surface.EDGE or absf(z) > Surface.EDGE: continue   # (this tile's land)
		var h: float = space._ground(x, z)
		if Surface.has_water(pid, t) and h < 0.6: continue
		if absf(float(space._ground(x + 1.5, z)) - h) > 1.7 or absf(float(space._ground(x, z + 1.5)) - h) > 1.7: continue   # cliffs stay bare
		if CityPlan.in_city(pid, t, Vector2(x, z), 25.0): continue
		var patch := sin(x * 0.013 + 0.7) * sin(z * 0.011) * 0.5 + 0.5   # meadows and thinner ground
		if rng.randf() > 0.6 + 0.4 * patch: continue
		var w := rng.randf_range(Data.BOTW_GRASS_SIZE.x * 0.7, Data.BOTW_GRASS_SIZE.x * 1.2)
		var ht := rng.randf_range(Data.BOTW_GRASS_SIZE.y * 0.6, Data.BOTW_GRASS_SIZE.y) * (0.75 + 0.5 * patch)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, ht, w)), Vector3(x, h - 0.15, z)))
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	mi.multimesh = mm
	add_child(mi)
	# flowers: a few patches of one colour in the cell, close to you only
	var fl: Array = []
	var fc: Array = []
	if dc < Data.BOTW_FLOWER_R and xf.size() > 20:
		for pch in rng.randi_range(0, 3):
			var c0: Transform3D = xf[rng.randi() % xf.size()]
			var col: Color = Data.BOTW_FLOWER_COLS[rng.randi() % Data.BOTW_FLOWER_COLS.size()]
			for i in rng.randi_range(6, Data.BOTW_FLOWERS_PER_PATCH):
				var x := c0.origin.x + rng.randf_range(-3.5, 3.5)
				var z := c0.origin.z + rng.randf_range(-3.5, 3.5)
				if absf(x) > Surface.EDGE or absf(z) > Surface.EDGE: continue
				var h: float = space._ground(x, z)
				if Surface.has_water(pid, t) and h < 0.6: continue
				var s := rng.randf_range(0.8, 1.3)
				fl.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.4), s)), Vector3(x, h - 0.05, z)))
				fc.append(col.lerp(Color.WHITE, rng.randf() * 0.2))
	if not fl.is_empty():
		var fi := MultiMeshInstance3D.new()
		fi.name = "Flowers"
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fi.material_override = _fmat
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.use_colors = true
		fm.mesh = flower_mesh()
		fm.instance_count = fl.size()
		for i in fl.size():
			fm.set_instance_transform(i, fl[i])
			fm.set_instance_color(i, fc[i])
		fi.multimesh = fm
		mi.add_child(fi)
		fi.top_level = true
		flowers += fl.size()
	built += 1
	return mi

## One clump: nine tall tapered blades leaning out from a small patch, curved, two shades (UV.x) and up (UV.y). 54 faces.
static var _clump: ArrayMesh
static func clump_mesh() -> ArrayMesh:
	if _clump != null: return _clump
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	for b in 9:
		var ang := rng.randf() * TAU
		var base := Vector3(cos(ang), 0, sin(ang)) * sqrt(rng.randf()) * 0.32
		var dir := Vector3(cos(ang + rng.randf_range(-0.6, 0.6)), 0, sin(ang + rng.randf_range(-0.6, 0.6)))
		var side := Vector3(-dir.z, 0, dir.x)
		var tall := rng.randf_range(0.55, 1.0)
		var lean := rng.randf_range(0.15, 0.4)
		var w := rng.randf_range(0.06, 0.1)
		var shade := rng.randf()
		var pl := base - side * w * 0.5
		var pr := base + side * w * 0.5
		for i in 3:
			var t := float(i + 1) / 3.0
			var mid := base + dir * lean * t * t + Vector3(0, tall * t, 0)
			var ww := w * (1.0 - t) * 0.5
			var l := mid - side * ww
			var r := mid + side * ww
			var v0 := float(i) / 3.0
			for v in [[pl, v0], [pr, v0], [r, t], [pl, v0], [r, t], [l, t]]:
				st.set_normal((Vector3.UP + dir * 0.5).normalized())
				st.set_uv(Vector2(shade, v[1]))
				st.add_vertex(v[0])
			pl = l
			pr = r
	_clump = st.commit()
	return _clump

## One flower: a thin stem and a five-petal star facing up with a raised middle (UV.x 1 = petal, coloured per
## flower; 0 = the green stem).
static var _flower: ArrayMesh
static func flower_mesh() -> ArrayMesh:
	if _flower != null: return _flower
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := 0.55
	for e in [[Vector3(-0.02, 0, 0), 0.0], [Vector3(0.02, 0, 0), 0.0], [Vector3(0.015, top, 0.01), 1.0], [Vector3(-0.02, 0, 0), 0.0], [Vector3(0.015, top, 0.01), 1.0], [Vector3(-0.015, top, 0.0), 1.0]]:
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.0, e[1]))
		st.add_vertex(e[0])
	var mid := Vector3(0, top + 0.04, 0)
	for k in 5:
		var a0 := TAU * k / 5.0
		var a1 := a0 + TAU / 10.0
		var a2 := a0 + TAU / 5.0
		var p0 := Vector3(cos(a0) * 0.06, top, sin(a0) * 0.06)
		var p1 := Vector3(cos(a1) * 0.13, top + 0.02, sin(a1) * 0.13)
		var p2 := Vector3(cos(a2) * 0.06, top, sin(a2) * 0.06)
		for q in [mid, p0, p1, mid, p1, p2]:
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(q)
	_flower = st.commit()
	return _flower

func blades() -> int:
	var n := 0
	for k in cells: if is_instance_valid(cells[k]): n += (cells[k] as MultiMeshInstance3D).multimesh.instance_count
	return n
