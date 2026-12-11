extends Node3D
# Haven (Solara's ice world) rebuilt with Terrain3D from the game's own terrain: the 5 km tile's heights and colours
# exported from scripts/surface.gd (Surface.sample, planet solara_haven). Takes screenshots and quits.
const SIZE := 5000.0
var shots := [
	["haven_overview", Vector3(-2600, 2200, 2600), Vector3(0, 0, 0)],
	["haven_low", Vector3(-900, 420, 900), Vector3(300, 150, -300)],
	["haven_ridge", Vector3(1200, 900, 1700), Vector3(0, 300, 0)],
]
var t: Terrain3D
var cam: Camera3D
func _ready():
	var env := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(0.35, 0.5, 0.75); ps.sky_horizon_color = Color(0.75, 0.82, 0.9); ps.ground_horizon_color = Color(0.75, 0.82, 0.9)
	sky.sky_material = ps; e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.fog_enabled = true; e.fog_light_color = Color(0.8, 0.86, 0.92); e.fog_density = 0.00012
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 40, 0); sun.light_energy = 1.2; add_child(sun)
	t = Terrain3D.new()
	t.region_size = 1024
	t.vertex_spacing = SIZE / 1024.0
	t.assets = load("res://demo/data/assets.tres")
	add_child(t)
	var h := Image.load_from_file("res://haven_height.exr")
	var c := Image.load_from_file("res://haven_color.png"); c.convert(Image.FORMAT_RGBA8)
	h.resize(1024, 1024); c.resize(1024, 1024)
	t.data.import_images([h, null, c], Vector3(-SIZE / 2, 0, -SIZE / 2), 0.0, 1.0)
	print("HAVEN imported, height range ", t.data.get_height_range())
	cam = Camera3D.new(); cam.far = 20000; add_child(cam); cam.current = true
	_shoot()
func _shoot():
	for s in shots:
		cam.global_position = s[1]; cam.look_at(s[2])
		for i in 30: await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://shots/%s.png" % s[0]); print("shot ", s[0])
	get_tree().quit()
