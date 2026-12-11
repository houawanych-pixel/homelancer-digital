class_name HavenCanyon
extends RefCounted
## Haven canyon (owner Dec 11: "a canyon, but then rocks piercing through it, to connect bridges").
## Same split big open-world games use (Horizon, Ghost of Tsushima):
##  - the GROUND (Terrain3D heightmap) carries the canyon: a winding cut through the ice plain with terraced walls;
##  - things that overhang (spires that lean out, natural rock bridges across the gap) are their own rock MODELS,
##    sunk into the ground so the joins don't show.
## Rocks are built from noise-warped, leaning, ledged profiles, never plain cylinders or boxes.

const PATH := [Vector2(520, 980), Vector2(1350, 1420), Vector2(2150, 1250), Vector2(2900, 1900), Vector2(3550, 2550), Vector2(4150, 2950)]
const RIM := 237.0          # the ice plain's height in the game
const DEPTH := 175.0        # canyon floor ~62 m, still above Haven's sea (0)
const FLOOR_HALF := 150.0   # half width of the flat floor (m)
const RIM_HALF := 330.0      # half width at the rim (m)

static func floor_y() -> float: return RIM - DEPTH

## Closest point on the canyon line: [distance, along (0..1), point, direction]
static func nearest(p: Vector2) -> Array:
	var best := [1e9, 0.0, Vector2.ZERO, Vector2.RIGHT]
	var total := 0.0
	var lens := []
	for i in PATH.size() - 1:
		var l: float = (PATH[i + 1] - PATH[i]).length(); lens.append(l); total += l
	var acc := 0.0
	for i in PATH.size() - 1:
		var a: Vector2 = PATH[i]; var b: Vector2 = PATH[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_to(q)
		if d < best[0]: best = [d, (acc + t * float(lens[i])) / total, q, ab.normalized()]
		acc += float(lens[i])
	return best

## Point and direction at `along` (0..1) on the canyon line.
static func at(along: float) -> Array:
	var total := 0.0
	for i in PATH.size() - 1: total += (PATH[i + 1] - PATH[i]).length()
	var want := clampf(along, 0.0, 1.0) * total
	for i in PATH.size() - 1:
		var l: float = (PATH[i + 1] - PATH[i]).length()
		if want <= l or i == PATH.size() - 2:
			var t := clampf(want / l, 0.0, 1.0)
			return [PATH[i].lerp(PATH[i + 1], t), (PATH[i + 1] - PATH[i]).normalized()]
		want -= l
	return [PATH[0], Vector2.RIGHT]

## Carve the canyon into the height image (metres per pixel = sp). Terraced walls: three ledges, noisy edges.
static func carve(h: Image, sp: float) -> void:
	var wob := FastNoiseLite.new(); wob.seed = 5; wob.frequency = 0.004
	var ledge := FastNoiseLite.new(); ledge.seed = 9; ledge.frequency = 0.02
	var W := h.get_width()
	var x0 := int(300 / sp); var x1 := int(4400 / sp)
	for py in W:
		for px in range(x0, mini(x1, W)):
			var p := Vector2(px * sp, py * sp)
			var n := nearest(p)
			var d: float = n[0] + wob.get_noise_2d(p.x, p.y) * 38.0        # wandering walls, not a ruler line
			if d > RIM_HALF + 30.0: continue
			var v := h.get_pixel(px, py).r
			if v < RIM - 40.0: continue                                       # only cut the plain
			var target: float
			if d <= FLOOR_HALF:
				target = floor_y() + ledge.get_noise_2d(p.x, p.y) * 4.0      # frozen river bed
			elif d <= RIM_HALF:
				var t := (d - FLOOR_HALF) / (RIM_HALF - FLOOR_HALF)         # 0 floor .. 1 rim
				var steps := 3.0
				var s := floorf(t * steps); var f := t * steps - s
				var tt := (s + smoothstep(0.55, 1.0, f)) / steps              # flat ledges, steep risers
				target = floor_y() + DEPTH * tt + ledge.get_noise_2d(p.x * 2.0, p.y * 2.0) * 6.0
			else:
				target = v - (RIM_HALF + 30.0 - d) / 30.0 * 4.0                # soft lip
			h.set_pixel(px, py, Color(minf(v, target), 0, 0))

## Rock spires and natural bridges, placed along the canyon. Returns the node holding them.
static func build_rocks() -> Node3D:
	var root := Node3D.new(); root.name = "CanyonRocks"
	var mat := rock_material()
	var rng := RandomNumberGenerator.new(); rng.seed = 2026
	# Spires piercing up out of the canyon floor, some taller than the rim, some leaning over the gap
	# [along, side (-1..1 of the floor half; |0.6+| keeps a flight lane open), height]
	var spires := [[0.1, -0.7, 380.0], [0.17, 0.75, 300.0], [0.3, -0.65, 430.0], [0.38, 0.8, 340.0], [0.47, -0.75, 300.0],
		[0.6, 0.7, 410.0], [0.68, -0.8, 330.0], [0.76, 0.65, 360.0], [0.92, -0.7, 400.0]]
	for s in spires:
		var a := at(float(s[0]))
		var side := Vector2(-a[1].y, a[1].x)
		var base: Vector2 = a[0] + side * float(s[1]) * FLOOR_HALF
		var lean := Vector3(side.x, 0, side.y) * -float(s[1]) * 0.18 + Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		var mi := MeshInstance3D.new()
		mi.mesh = spire_mesh(float(s[2]), rng.randf_range(60, 85), lean, rng.randi())
		mi.material_override = mat
		mi.position = Vector3(base.x, floor_y() - 25.0, base.y)
		root.add_child(mi)
		_collide(mi)
	# Natural rock bridges from rim to rim (and one from a spire shoulder), arched, thick in the middle
	for b in [0.2, 0.52, 0.84]:
		var a := at(b)
		var side := Vector2(-a[1].y, a[1].x)
		var p0: Vector2 = a[0] - side * (RIM_HALF + 40.0)
		var p1: Vector2 = a[0] + side * (RIM_HALF + 40.0)
		var mi := MeshInstance3D.new()
		mi.mesh = bridge_mesh(Vector3(p0.x, RIM - 15.0, p0.y), Vector3(p1.x, RIM - 15.0, p1.y), rng.randf_range(55, 75), rng.randi())
		mi.material_override = mat
		root.add_child(mi)
		_collide(mi)
	return root

static func _collide(mi: MeshInstance3D) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	sb.add_child(cs)
	mi.add_child(sb)

## A spire: rings of noise-warped radius stacked up, tapering, leaning, with strata ledges and a broken crown.
static func spire_mesh(height: float, radius: float, lean: Vector3, seed: int) -> ArrayMesh:
	var n := FastNoiseLite.new(); n.seed = seed; n.frequency = 1.6; n.fractal_octaves = 4
	var ns := FastNoiseLite.new(); ns.seed = seed + 1; ns.frequency = 0.035
	var RINGS := 48; var SEG := 24
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for r in RINGS + 1:
		var t := float(r) / RINGS
		var y := t * height
		var taper := lerpf(1.15, 0.42, pow(t, 0.8)) * (1.0 + 0.25 * sin(t * 11.0 + seed))   # bulges
		var strata := 1.0 + 0.09 * signf(sin(y * 0.11)) * absf(ns.get_noise_1d(y))        # ledges
		var ring := []
		for s in SEG:
			var ang := TAU * s / SEG
			var rr := radius * taper * strata * (1.0 + 0.42 * n.get_noise_2d(cos(ang) * 2.0 + y * 0.02, sin(ang) * 2.0 + y * 0.02))
			if t > 0.92: rr *= lerpf(1.0, 0.25, (t - 0.92) / 0.08) * (1.0 + 0.4 * n.get_noise_1d(ang * 5.0))   # broken crown
			ring.append(Vector3(cos(ang) * rr, y, sin(ang) * rr) + lean * y)
		rings.append(ring)
	for r in RINGS:
		for s in SEG:
			var a: Vector3 = rings[r][s]; var b: Vector3 = rings[r][(s + 1) % SEG]
			var c: Vector3 = rings[r + 1][(s + 1) % SEG]; var d: Vector3 = rings[r + 1][s]
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	var top: Vector3 = Vector3(0, height * 1.01, 0) + lean * height
	for s in SEG:
		st.add_vertex(rings[RINGS][s]); st.add_vertex(top); st.add_vertex(rings[RINGS][(s + 1) % SEG])
	st.generate_normals()
	return st.commit()

## A natural bridge: a warped slab swept along a shallow arch, thick at the ends where it grows out of the rim.
static func bridge_mesh(p0: Vector3, p1: Vector3, thick: float, seed: int) -> ArrayMesh:
	var n := FastNoiseLite.new(); n.seed = seed; n.frequency = 0.05
	var STEPS := 40; var SEG := 16
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := p0.distance_to(p1)
	var fwd := (p1 - p0).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var rings := []
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var c := p0.lerp(p1, t) + Vector3.UP * (sin(t * PI) * span * 0.09 + 20.0)        # arches up over the gap
		var ends := 1.0 + 1.6 * pow(absf(t - 0.5) * 2.0, 3.0)                            # grows out of the walls
		var w := thick * 1.5 * ends * (1.0 + 0.25 * n.get_noise_1d(t * 60.0))
		var hgt := thick * ends * (1.0 + 0.3 * n.get_noise_1d(t * 60.0 + 100.0))
		var ring := []
		for s in SEG:
			var ang := TAU * s / SEG
			var wob := 1.0 + 0.22 * n.get_noise_2d(t * 40.0, ang * 3.0)
			var off := side * cos(ang) * w * 0.5 * wob + Vector3.UP * sin(ang) * hgt * 0.5 * wob
			if sin(ang) > 0.0: off.y *= 0.55                                              # flatter, walkable top
			ring.append(c + off)
		rings.append(ring)
	for r in STEPS:
		for s in SEG:
			var a: Vector3 = rings[r][s]; var b: Vector3 = rings[r][(s + 1) % SEG]
			var c: Vector3 = rings[r + 1][(s + 1) % SEG]; var d: Vector3 = rings[r + 1][s]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	return st.commit()

## Grey layered rock, snow settling on anything facing up (ledges, bridge tops, spire crowns).
static func rock_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 wpos;
varying vec3 wnrm;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float band = vn(vec2(wpos.y * 0.09, (wpos.x + wpos.z) * 0.004));
	float grain = vn(wpos.xz * 0.15 + wpos.y * 0.07);
	vec3 rock = mix(vec3(0.36, 0.39, 0.45), vec3(0.62, 0.65, 0.7), band * 0.7 + grain * 0.3);
	float snow = smoothstep(0.45, 0.75, wnrm.y + (grain - 0.5) * 0.35);
	ALBEDO = mix(rock, vec3(0.94, 0.96, 1.0), snow);
	ROUGHNESS = mix(0.9, 0.7, snow);
}
"""
	var m := ShaderMaterial.new(); m.shader = sh
	return m
