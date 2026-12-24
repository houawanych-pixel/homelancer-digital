class_name SmokeFx
extends Node3D
## v13.576 (owner: "the explosions and particles in the RTS ... we need to bring that into Homelancer ... inside a
## battleship it's not dirt, more of a white and grey smoke ... there were actually flames inside ... they should
## slowly expand and fade out, not just disappear so quickly").
## Rolling smoke with fire inside it, drawn from the Global Mecha Strike flipbooks (assets/fx/smoke_fire.png and
## smoke_puff.png: 8 x 8 frames; red and green = how lit the smoke is, blue = flame, alpha = shape).
## One camera-facing card per puff: it plays its frames once, keeps growing the whole time, and thins out as it grows.

const SHADER := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D book : filter_linear;
uniform float prog = 0.0;
uniform float fade = 1.0;
uniform float heat = 1.0;
uniform float roll = 0.0;
uniform vec3 lit : source_color = vec3(0.9);
uniform vec3 dark : source_color = vec3(0.3);
uniform vec3 flame : source_color = vec3(1.0, 0.55, 0.15);
void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float c = cos(roll); float s = sin(roll);
	vec2 p = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c) * sx;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(p, 0.0);
}
vec4 cell(float f, vec2 uv) {
	float i = clamp(f, 0.0, 63.0);
	return texture(book, (uv + vec2(mod(i, 8.0), floor(i / 8.0))) / 8.0);
}
void fragment() {
	float f = prog * 63.0;
	vec2 uv = clamp(UV, 0.01, 0.99);
	vec4 a = cell(floor(f), uv);
	vec4 b = cell(floor(f) + 1.0, uv);
	vec4 t = mix(a, b, fract(f));
	vec3 col = mix(dark, lit, smoothstep(0.35, 1.0, t.r));
	col += flame * t.b * heat * 2.5;
	ALBEDO = col;
	ALPHA = clamp(t.a * 1.5, 0.0, 1.0) * fade;
}"

static var _shader: Shader
static var _quad: QuadMesh
static var _books := {}
var puffs: Array = []      # {node, mat, t, life, size, grow, vel, heat, hold}
var _pool: Array = []
var made := 0              # (checks) puffs started
var _rng := RandomNumberGenerator.new()

static func book(name: String) -> Texture2D:
	if not _books.has(name): _books[name] = load("res://assets/fx/smoke_%s.png" % name)
	return _books[name]

## One puff. look: {"lit", "dark", "flame": Color}; heat 0 = plain smoke.
func puff(at: Vector3, size: float, life: float, name: String, look: Dictionary, heat := 0.0, vel := Vector3.ZERO, grow := Data.SMOKE_GROW) -> void:
	if puffs.size() >= Data.SMOKE_MAX:   # the oldest gives way
		var old: Dictionary = puffs.pop_front()
		_retire(old)
	var mi: MeshInstance3D
	var m: ShaderMaterial
	if not _pool.is_empty():
		mi = _pool.pop_back()
		m = mi.material_override
		mi.visible = true
	else:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SHADER
			_quad = QuadMesh.new()
			_quad.size = Vector2.ONE
		mi = MeshInstance3D.new()
		mi.mesh = _quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		m = ShaderMaterial.new()
		m.shader = _shader
		mi.material_override = m
		add_child(mi)
	m.set_shader_parameter("book", book(name))
	m.set_shader_parameter("lit", look.get("lit", Color(0.9, 0.9, 0.92)))
	m.set_shader_parameter("dark", look.get("dark", Color(0.3, 0.3, 0.33)))
	m.set_shader_parameter("flame", look.get("flame", Color(1.0, 0.55, 0.15)))
	m.set_shader_parameter("roll", _rng.randf_range(-PI, PI))
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("prog", 0.0)
	m.set_shader_parameter("fade", 0.0)
	mi.global_position = at
	mi.scale = Vector3.ONE * size
	made += 1
	puffs.append({"node": mi, "mat": m, "t": 0.0, "life": life, "size": size, "grow": grow, "vel": vel, "heat": heat})

## An explosion indoors (a ship's deck): a fireball that turns to smoke, then white and grey smoke that rolls out,
## rises a little, keeps widening and thins away.
func ship_blast(at: Vector3, size: float) -> void:
	var s := clampf(size, Data.SMOKE_SHIP_SIZE[0], Data.SMOKE_SHIP_SIZE[1])
	puff(at, s * 1.15, Data.SMOKE_FIRE_LIFE, "fire", Data.SMOKE_LOOK_SHIP, 1.0, Vector3(0, s * 0.05, 0))
	for i in Data.SMOKE_SHIP_FIRES:   # smaller fires round it, each a beat later in its frames
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 0.6), _rng.randf_range(-1, 1)).normalized()
		puff(at + d * s * 0.3, s * _rng.randf_range(0.55, 0.8), Data.SMOKE_FIRE_LIFE * _rng.randf_range(0.85, 1.2), "fire", Data.SMOKE_LOOK_SHIP, 0.85, d * s * 0.12)
	for i in Data.SMOKE_SHIP_PUFFS:
		var d2 := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.0, 0.7), _rng.randf_range(-1, 1)).normalized()
		puff(at + d2 * s * 0.25, s * _rng.randf_range(0.7, 1.0), Data.SMOKE_LIFE * _rng.randf_range(0.8, 1.25), "puff", Data.SMOKE_LOOK_SHIP, 0.0, d2 * s * 0.1 + Vector3(0, s * Data.SMOKE_RISE, 0))

func _retire(f: Dictionary) -> void:
	var n: MeshInstance3D = f["node"]
	n.visible = false
	_pool.append(n)

func _process(dt: float) -> void:
	for i in range(puffs.size() - 1, -1, -1):
		var f: Dictionary = puffs[i]
		f["t"] = float(f["t"]) + dt
		var k: float = clampf(float(f["t"]) / float(f["life"]), 0.0, 1.0)
		var n: MeshInstance3D = f["node"]
		var m: ShaderMaterial = f["mat"]
		f["vel"] = (f["vel"] as Vector3) * maxf(0.0, 1.0 - dt * Data.SMOKE_DRAG)
		n.global_position += (f["vel"] as Vector3) * dt
		# grows fast at first, then keeps widening slowly right to the end (never stops, never pops out)
		n.scale = Vector3.ONE * float(f["size"]) * (0.45 + 0.55 * (1.0 - pow(1.0 - minf(k * 4.0, 1.0), 2.0)) + float(f["grow"]) * k)
		m.set_shader_parameter("prog", pow(k, Data.SMOKE_FRAME_EASE))   # its frames run quickly early (the fire), slowly late (the drift)
		m.set_shader_parameter("fade", minf(k * 12.0, 1.0) * (1.0 - smoothstep(Data.SMOKE_HOLD, 1.0, k)))   # full, then thins away over the rest of its life as it widens
		if k >= 1.0:
			puffs.remove_at(i)
			_retire(f)
