extends Node3D
## Homelancer Terrain3D test: Haven (the ice world south in Solara) built with Terrain3D 1.0.2.
## Separate Godot 4.6 project; the main game (Godot 4.3) is not touched.
##   --bake      : read Haven's heights/colours exported from the game (res://src/) and save Terrain3D region files to res://data
##   (default)   : load res://data, fly a scripted route fast and low, then high, and report FPS / load time
## Env: HL_SHOT_DIR=/dir saves screenshots; on the web, ?autotest runs the flight and writes window.__t3d.

const SNOW := Color(0.9, 0.94, 1.0)
const ROCK := Color(0.74, 0.79, 0.86)   # icy grey rock, not blue: dark blue read as water
const FOG := Color(0.86, 0.9, 0.96)
const SKY_TOP := Color(0.5, 0.65, 0.9)
const SKY_HORIZON := Color(0.88, 0.92, 0.98)
const SPEED := 260.0          # m/s, a ship at cruise near the ground

var terrain: Terrain3D
var cam: Camera3D
var info := {}
var t_start := 0
var frames: PackedFloat32Array = []
var shot_dir := ""
var report := {}

func _ready() -> void:
	t_start = Time.get_ticks_msec()
	info = JSON.parse_string(FileAccess.get_file_as_string("res://src/haven.json"))
	shot_dir = OS.get_environment("HL_SHOT_DIR")
	var bake := "--bake" in OS.get_cmdline_user_args()
	_world()
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.mesh_size = 48          # near ring size in vertices
	terrain.mesh_lods = 7           # each ring out is half the detail: far ground low, near ground full
	if "--carve" in OS.get_cmdline_user_args():
		# Step 1 of 3: the game's Haven heights + the canyon cut, written raw for the erosion step (tools/erode.py)
		var h0 := Image.load_from_file("res://src/haven_height.exr")
		h0.convert(Image.FORMAT_RF)
		HavenCanyon.carve(h0, float(info["span_m"]) / float(info["px"]))
		var f := FileAccess.open("res://src/haven_carved.f32", FileAccess.WRITE)
		f.store_buffer(h0.get_data())
		f.close()
		print("CARVED ", h0.get_size())
		get_tree().quit()
		return
	var hi: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/haven_hi.json"))
	terrain.vertex_spacing = float(info["span_m"]) / float(hi["px"])
	if bake:
		# Step 3 of 3: eroded high-detail heights + colour into Terrain3D's own data files
		terrain.data_directory = ""
		add_child(terrain)
		await _look()
		var N := int(hi["px"])
		var h := Image.create_from_data(N, N, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes("res://src/haven_hi.f32"))
		var c := Image.load_from_file("res://src/haven_hi_color.png")
		c.convert(Image.FORMAT_RGBA8)
		var span := float(info["span_m"])
		terrain.region_size = Terrain3D.SIZE_1024
		terrain.data.import_images([h, null, c], Vector3.ZERO, 0.0, 1.0)   # Haven fills 0..span; the planet centre is (span/2, span/2)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
		terrain.data.save_directory(ProjectSettings.globalize_path("res://data"))
		var mid := terrain.data.get_height(Vector3(span * 0.5, 0, span * 0.5))
		print("BAKE regions=", terrain.data.get_region_count(), " spacing=", terrain.vertex_spacing, " h(mid)=", mid)
		get_tree().quit()
		return
	terrain.data_directory = "res://data"
	add_child(terrain)
	await _look()
	add_child(HavenCanyon.build_rocks())   # spires and rock bridges (own models: they overhang)
	if terrain.collision: terrain.collision.mode = Terrain3DCollision.DYNAMIC_GAME   # only near the player, for ground fights
	if info.get("sea") != null:   # Haven's sea at height 0, as in the game (ice biome colour)
		var wm := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(float(info["span_m"]) * 2.5, float(info["span_m"]) * 2.5)
		wm.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.4, 0.55)
		mat.roughness = 0.15
		mat.metallic = 0.3
		wm.material_override = mat
		wm.position = Vector3(float(info["span_m"]) * 0.5, float(info["sea"]), float(info["span_m"]) * 0.5)
		add_child(wm)
	cam = Camera3D.new()
	cam.far = 12000.0
	cam.fov = 70.0
	add_child(cam)
	terrain.set_camera(cam)
	_fly()

## Ice look (owner Dec 11: "is that water?"): the flat plain is land, so make it read as ice, not sea.
## - colour: the game's tint pulled most of the way to snow white (blue only stays on the real water plane)
## - pressure ridges: low cracked ridges (up to ~7 m) on the flats above sea level, none on slopes or below the sea
func _ice_up(h: Image, c: Image) -> void:
	var cell := FastNoiseLite.new()
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cell.frequency = 0.012
	cell.seed = 11
	var W := h.get_width()
	var src: Image = h.duplicate()
	for y in W:
		for x in W:
			var v := src.get_pixel(x, y).r
			var col := c.get_pixel(x, y)
			col = col.lerp(Color(0.95, 0.97, 1.0), 0.7)
			c.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0))
			if v <= 2.0 or x == 0 or y == 0 or x == W - 1 or y == W - 1: continue
			var sl := absf(src.get_pixel(x + 1, y).r - src.get_pixel(x - 1, y).r) + absf(src.get_pixel(x, y + 1).r - src.get_pixel(x, y - 1).r)
			var flat := clampf(1.0 - sl / 6.0, 0.0, 1.0)          # only on flat ground
			var edge := 1.0 - clampf(cell.get_noise_2d(x, y) * 4.0 + 0.5, 0.0, 1.0)   # 1 along cell edges
			h.set_pixel(x, y, Color(v + pow(edge, 3.0) * 7.0 * flat, 0, 0))

func _look() -> void:   # material and textures exist only once the terrain is in the tree
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.set("auto_shader", true)     # rock on slopes, snow on flats, no painting needed
	terrain.material.set_shader_param("auto_slope", 2.2)
	terrain.material.set_shader_param("auto_height_reduction", 0.0)
	terrain.material.set_shader_param("blend_sharpness", 0.75)
	# Real scanned materials (ambientCG, CC0): snow from Ground037's surface detail, cliff rock from Rock023
	terrain.assets.set_texture(0, _scan("Snow", "haven_snow", 0.06))
	terrain.assets.set_texture(1, _scan("Rock", "haven_rock", 0.035))

func _img(path: String) -> Image:
	var t: Texture2D = load(path)
	var im := t.get_image()
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	im.generate_mipmaps()
	return im

func _scan(n: String, base: String, uv: float) -> Terrain3DTextureAsset:
	var ta := Terrain3DTextureAsset.new()
	ta.name = n
	ta.albedo_texture = ImageTexture.create_from_image(_img("res://textures/%s_alb_ht.png" % base))
	ta.normal_texture = ImageTexture.create_from_image(_img("res://textures/%s_nrm_rgh.png" % base))
	ta.uv_scale = uv
	ta.detiling_rotation = 0.3     # breaks up visible repeats over big areas
	return ta

func _world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = SKY_TOP
	sm.sky_horizon_color = SKY_HORIZON
	sm.ground_horizon_color = SKY_HORIZON
	sm.ground_bottom_color = FOG
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55   # less flat light so snow keeps its shading
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.78   # snow was blowing out to flat white
	env.tonemap_white = 1.6
	# Haze hides where the terrain ends and where far rings go coarse
	env.fog_enabled = true
	env.fog_light_color = FOG
	env.fog_density = 0.00018
	env.fog_sky_affect = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -35, 0)   # lower sun: longer shading across cracks and ridges
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 2500.0
	sun.shadow_blur = 1.5
	add_child(sun)

func _tex(n: String, a: Color, b: Color, uv: float, cracks := false) -> Terrain3DTextureAsset:
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.01
	fnl.fractal_octaves = 5
	# Built synchronously (NoiseTexture2D's threaded "changed" signal can be missed and hang)
	var S := 512
	var hm := fnl.get_seamless_image(S, S)
	if cracks:   # thin dark cracks (cell edges) cut into bright packed snow
		var cn := FastNoiseLite.new()
		cn.noise_type = FastNoiseLite.TYPE_CELLULAR
		cn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		cn.frequency = 0.02
		var ci := cn.get_seamless_image(S, S)
		for y in S:
			for x in S:
				var e := clampf(ci.get_pixel(x, y).r * 6.0, 0.0, 1.0)   # 0 on a crack
				var v := hm.get_pixel(x, y).r * 0.35 + 0.65
				hm.set_pixel(x, y, Color(v * lerpf(0.25, 1.0, e), 0, 0))
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var ni := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var v := hm.get_pixel(x, y).r
			var px := b.lerp(a, v); px.a = (v * 0.4 + 0.6) if cracks else (v * 0.4)   # ice sits "higher" so it wins the blend on flat ground; rock shows only on slopes
			img.set_pixel(x, y, px)
			var dx := (hm.get_pixel((x + 1) % S, y).r - hm.get_pixel((x + S - 1) % S, y).r) * 4.0
			var dy := (hm.get_pixel(x, (y + 1) % S).r - hm.get_pixel(x, (y + S - 1) % S).r) * 4.0
			var nrm := Vector3(-dx, -dy, 1.0).normalized()
			ni.set_pixel(x, y, Color(nrm.x * 0.5 + 0.5, nrm.y * 0.5 + 0.5, nrm.z * 0.5 + 0.5, 0.75))
	img.generate_mipmaps()
	ni.generate_mipmaps()
	var ta := Terrain3DTextureAsset.new()
	ta.name = n
	ta.albedo_texture = ImageTexture.create_from_image(img)
	ta.normal_texture = ImageTexture.create_from_image(ni)
	ta.uv_scale = uv
	return ta

func _ground(p: Vector3) -> float:
	var h := terrain.data.get_height(p)
	return 0.0 if is_nan(h) else h

## The route: a fast low run across the tile, a very low pass, then a climb to look out over it.
func _fly() -> void:
	var span := float(info["span_m"])
	var o := Vector3(span * 0.5, 0, span * 0.5)
	var legs := [
		{"name": "low_fast", "from": Vector3(-span * 0.42, 0, -span * 0.3), "to": Vector3(span * 0.42, 0, span * 0.25), "agl": 120.0},
		{"name": "very_low", "from": Vector3(span * 0.3, 0, span * 0.4), "to": Vector3(-span * 0.3, 0, -span * 0.1), "agl": 35.0},
		{"name": "high", "from": Vector3(-span * 0.2, 0, span * 0.42), "to": Vector3(span * 0.2, 0, -span * 0.4), "agl": 1500.0},
	]
	if OS.get_environment("HL_ONLY_CANYON") != "": legs = []   # quick look at the canyon only
	await get_tree().process_frame
	await get_tree().process_frame
	report["load_ms"] = Time.get_ticks_msec() - t_start
	report["vertex_spacing_m"] = terrain.vertex_spacing
	report["legs"] = {}
	for leg in legs:
		var a: Vector3 = leg["from"] + o; var b: Vector3 = leg["to"] + o
		var dist := a.distance_to(b)
		var t := 0.0
		var ft: PackedFloat32Array = []
		var shots := 0
		var y := _ground(a) + float(leg["agl"])
		while t < dist:
			var dt := get_process_delta_time()
			if dt <= 0.0: dt = 1.0 / 60.0
			ft.append(dt)
			t += SPEED * minf(dt, 0.1)
			var p := a.lerp(b, clampf(t / dist, 0.0, 1.0))
			var ahead := a.lerp(b, clampf((t + 300.0) / dist, 0.0, 1.0))
			var want := maxf(_ground(p), _ground(ahead)) + float(leg["agl"])
			y = lerpf(y, want, minf(1.0, dt * 2.0))
			p.y = y
			var look := ahead; look.y = y - float(leg["agl"]) * 0.35 - 40.0
			cam.global_position = p
			if p.distance_to(look) > 1.0: cam.look_at(look)
			if shot_dir != "" and shots < 2 and t > dist * (0.35 + 0.35 * shots):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/haven_t3d_%s_%d.png" % [shot_dir, leg["name"], shots])
				shots += 1
			await get_tree().process_frame
		report["legs"][leg["name"]] = _stats(ft)
	report["legs"]["canyon"] = await _canyon_run()
	report["done"] = true
	print("T3D_RESULT ", JSON.stringify(report))
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__t3d = " + JSON.stringify(report) + ";")
	if "--quit-after-test" in OS.get_cmdline_user_args(): get_tree().quit()

## Down in the canyon: below the rim, between the spires and under the bridges, then a look from above.
func _canyon_run() -> Dictionary:
	var ft: PackedFloat32Array = []
	var along := 0.02
	var y := HavenCanyon.floor_y() + 95.0
	var shots := 0
	while along < 0.97:
		var dt := get_process_delta_time()
		if dt <= 0.0: dt = 1.0 / 60.0
		ft.append(dt)
		along += 160.0 * minf(dt, 0.1) / 5200.0
		var a: Array = HavenCanyon.at(along)
		var b: Array = HavenCanyon.at(along + 0.05)
		cam.global_position = Vector3(a[0].x, y, a[0].y)
		cam.look_at(Vector3(b[0].x, y + 10.0, b[0].y))
		if shot_dir != "" and shots < 4 and along > 0.1 + 0.2 * shots:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/haven_t3d_canyon_%d.png" % [shot_dir, shots])
			shots += 1
		await get_tree().process_frame
	if shot_dir != "":
		var mid: Array = HavenCanyon.at(0.45)
		cam.global_position = Vector3(mid[0].x - 900.0, 720.0, mid[0].y + 1100.0)
		cam.look_at(Vector3(mid[0].x, HavenCanyon.floor_y(), mid[0].y))
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/haven_t3d_canyon_above.png" % shot_dir)
	return _stats(ft)

func _stats(ft: PackedFloat32Array) -> Dictionary:
	if ft.is_empty(): return {}
	var s := ft.duplicate(); s.sort()
	var tot := 0.0
	for v in s: tot += v
	var worst := s.slice(int(s.size() * 0.99))
	var wt := 0.0
	for v in worst: wt += v
	return {"frames": s.size(), "avg_fps": snappedf(s.size() / tot, 0.1), "low1_fps": snappedf(worst.size() / maxf(wt, 0.0001), 0.1), "worst_ms": snappedf(s[s.size() - 1] * 1000.0, 0.1)}
