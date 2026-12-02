extends SceneTree
## Renders the player's mech in each animation clip (side and three-quarter views) into a contact sheet folder.
## godot --path . --script tools/anim/mech_clip_sheet.gd -- OUTDIR clip1 clip2 ...
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(480, 480)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.18, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 0.95)
	e.ambient_light_energy = 1.6
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.light_energy = 2.2
	vp.add_child(sun)
	var m: Node3D = (load("res://assets/mechs/black_gold_mecha.scn") as PackedScene).instantiate()
	vp.add_child(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var drv = AnimLib.Driver.new()
	print("setup ", drv.setup(sk))
	var cam := Camera3D.new()
	vp.add_child(cam)
	var bx := ShipFactory._aabb(m, Transform3D.IDENTITY)
	var c := bx.get_center()
	var r := bx.get_longest_axis_size()
	for clip in args.slice(1):
		for view in ["side", "q"]:
			var t := AnimLib.length(clip) * 0.4
			drv.apply(AnimLib.sample(clip, t), 0.0, 1000.0)
			var fwd: Vector3 = (drv.M * Vector3(1, 0, 0)).normalized()
			var rt: Vector3 = (drv.M * Vector3(0, 0, 1)).normalized()
			var dirv: Vector3 = rt if view == "side" else (rt + fwd).normalized()
			cam.global_position = c + dirv * r * 0.95 + Vector3.UP * r * 0.1
			cam.look_at(c)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, clip, view])
	quit()
