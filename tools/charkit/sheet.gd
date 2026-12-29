extends SceneTree
# renders every GLB in a folder: rest, Idle and two Walk frames, front and back
func _init():
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]; var out: String = args[1]; var mode: String = args[2] if args.size() > 2 else "walk"
	var root := Node3D.new(); get_root().add_child(root)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.32, 0.34, 0.38)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.9
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 150, 0); sun.light_energy = 0.8; root.add_child(sun)
	var files := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".glb"): files.append(f)
	files.sort()
	var cols := 4; var k := 0; var players := []
	for f in files:
		var ps: PackedScene = load(dir + "/" + f)
		if ps == null: print("FAIL load ", f); continue
		var inst: Node3D = ps.instantiate()
		inst.position = Vector3((k % cols) * 1.5, -(k / cols) * 2.1, 0)
		if mode == "back": inst.rotation.y = PI
		if mode == "side": inst.rotation.y = PI / 2
		root.add_child(inst)
		for ap in inst.find_children("*", "AnimationPlayer", true, false):
			players.append(ap)
			if k == 0: print("anims ", (ap as AnimationPlayer).get_animation_list())
		k += 1
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var rows := int(ceil(k / float(cols)))
	cam.size = rows * 2.1 + 0.1; if mode != "walk": cam.size = rows * 2.1 + 0.1
	cam.position = Vector3((cols - 1) * 0.75, -(rows - 1) * 1.05 + 0.95, 10)
	root.add_child(cam); cam.current = true
	var shots := {"rest": ["", 0.0], "idle": ["Idle", 2.0], "walk1": ["Walk", 0.25], "walk2": ["Walk", 0.75]}
	if mode != "walk": shots = {mode: ["Walk", 0.25]}
	for s in shots:
		for ap in players:
			var p := ap as AnimationPlayer
			if shots[s][0] != "":
				p.play(shots[s][0]); p.seek(shots[s][1], true); p.pause()
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out + "_" + s + ".png")
	quit()
